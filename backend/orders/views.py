from django.db import IntegrityError, transaction
from django.shortcuts import get_object_or_404
from rest_framework import permissions, status
from rest_framework.response import Response
from rest_framework.views import APIView

from catalog.models import Service
from service_forms.models import FormVersion
from .models import ServiceOrder
from .serializers import SaveDraftSerializer, ServiceOrderSerializer, StartDraftSerializer


class DraftListCreateView(APIView):
    permission_classes = (permissions.IsAuthenticated,)

    def get(self, request):
        drafts = ServiceOrder.objects.filter(
            customer=request.user, status=ServiceOrder.Status.DRAFT
        )
        service_id = request.query_params.get("service_id")
        if service_id is not None:
            if not service_id.isdigit() or int(service_id) < 1:
                return Response({"service_id": ["Invalid service ID."]}, status=400)
            drafts = drafts.filter(service_id=int(service_id))
        return Response(ServiceOrderSerializer(drafts[:100], many=True).data)

    def post(self, request):
        serializer = StartDraftSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        service_id = serializer.validated_data["service_id"]

        # Return the user's existing draft even when its form version is archived;
        # keeping the frozen definition protects already captured answers.
        existing = ServiceOrder.objects.filter(
            customer=request.user, service_id=service_id, status=ServiceOrder.Status.DRAFT
        ).first()
        if existing:
            return Response(ServiceOrderSerializer(existing).data, status=200)

        service = get_object_or_404(
            Service.objects.filter(is_active=True, sector__is_active=True), pk=service_id
        )
        version = get_object_or_404(
            FormVersion.objects.filter(
                template__service=service,
                template__is_active=True,
                status=FormVersion.Status.PUBLISHED,
            )
        )
        try:
            with transaction.atomic():
                draft, created = ServiceOrder.objects.get_or_create(
                    customer=request.user,
                    service=service,
                    status=ServiceOrder.Status.DRAFT,
                    defaults={"form_version": version},
                )
        except IntegrityError:
            draft = ServiceOrder.objects.get(
                customer=request.user, service=service, status=ServiceOrder.Status.DRAFT
            )
            created = False
        return Response(ServiceOrderSerializer(draft).data, status=201 if created else 200)


class DraftDetailView(APIView):
    permission_classes = (permissions.IsAuthenticated,)

    def _get_draft(self, request, draft_id):
        return get_object_or_404(
            ServiceOrder.objects.filter(
                customer=request.user, status=ServiceOrder.Status.DRAFT
            ),
            pk=draft_id,
        )

    def get(self, request, draft_id):
        draft = self._get_draft(request, draft_id)
        return Response(ServiceOrderSerializer(draft).data)

    def patch(self, request, draft_id):
        if set(request.data) != {"answers"}:
            return Response({"detail": "Only answers can be updated."}, status=400)
        with transaction.atomic():
            draft = get_object_or_404(
                ServiceOrder.objects.select_for_update().filter(
                    customer=request.user, status=ServiceOrder.Status.DRAFT
                ), pk=draft_id,
            )
            serializer = SaveDraftSerializer(
                data=request.data, context={"form_version": draft.form_version}
            )
            serializer.is_valid(raise_exception=True)
            draft.answers = serializer.validated_data["answers"]
            draft.save(update_fields=("answers", "updated_at"))
        return Response(ServiceOrderSerializer(draft).data)


class SubmitDraftView(APIView):
    """Submit a customer's own complete draft once, without side effects."""

    permission_classes = (permissions.IsAuthenticated,)

    def post(self, request, draft_id):
        if request.data:
            return Response({"detail": "No fields are accepted when submitting."}, status=400)

        with transaction.atomic():
            order = get_object_or_404(
                ServiceOrder.objects.select_for_update().filter(customer=request.user),
                pk=draft_id,
            )

            # A retry after a lost success response must not create a second order.
            if order.status == ServiceOrder.Status.SUBMITTED:
                return Response(ServiceOrderSerializer(order).data, status=200)

            if order.status != ServiceOrder.Status.DRAFT:
                return Response({"detail": "Order cannot be submitted."}, status=409)

            # Revalidate the persisted values, not arbitrary client-side data.
            validator = SaveDraftSerializer(
                data={"answers": order.answers},
                context={"form_version": order.form_version},
            )
            validator.is_valid(raise_exception=True)

            from service_forms.models import FormField

            required_fields = list(
                FormField.objects.filter(
                    section__version=order.form_version,
                    required=True,
                ).order_by("sort_order", "id")
            )
            missing = []
            for field in required_fields:
                value = order.answers.get(field.key)
                if value is None:
                    missing.append(field.key)
                elif field.field_type in ("text", "textarea", "url", "select", "radio"):
                    if not isinstance(value, str) or not value.strip():
                        missing.append(field.key)
                elif field.field_type == "multi_select":
                    if not isinstance(value, list) or not value:
                        missing.append(field.key)
                elif field.field_type == "boolean":
                    if value is not True:
                        missing.append(field.key)
                elif field.field_type in ("number", "currency", "date", "datetime"):
                    if value == "":
                        missing.append(field.key)
                elif field.field_type == "file":
                    # A file upload cannot be satisfied by a plain JSON answer.
                    missing.append(field.key)
            if missing:
                return Response(
                    {"detail": "Complete required fields before submitting.",
                     "missing_fields": missing},
                    status=400,
                )

            order.status = ServiceOrder.Status.SUBMITTED
            order.save(update_fields=("status", "updated_at"))
            return Response(ServiceOrderSerializer(order).data, status=200)


class SubmittedOrdersView(APIView):
    """Read-only order history scoped to the authenticated customer."""

    permission_classes = (permissions.IsAuthenticated,)

    def get(self, request):
        orders = ServiceOrder.objects.filter(
            customer=request.user, status=ServiceOrder.Status.SUBMITTED,
        ).select_related("service", "form_version")[:100]
        return Response(ServiceOrderSerializer(orders, many=True).data)
