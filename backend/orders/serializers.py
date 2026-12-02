from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from urllib.parse import urlsplit

from rest_framework import serializers

from service_forms.models import FormField
from service_forms.serializers import PublishedFormSerializer
from .models import ServiceOrder


class ServiceOrderSerializer(serializers.ModelSerializer):
    schema = PublishedFormSerializer(source="form_version", read_only=True)
    form_version_id = serializers.IntegerField(read_only=True)
    service_id = serializers.IntegerField(read_only=True)

    class Meta:
        model = ServiceOrder
        fields = (
            "id", "service_id", "form_version_id", "status", "answers",
            "created_at", "updated_at", "schema",
        )
        read_only_fields = fields


class StartDraftSerializer(serializers.Serializer):
    service_id = serializers.IntegerField(min_value=1)


class SaveDraftSerializer(serializers.Serializer):
    answers = serializers.JSONField()

    def validate_answers(self, answers):
        if not isinstance(answers, dict):
            raise serializers.ValidationError("Answers must be an object.")
        if len(answers) > 150:
            raise serializers.ValidationError("Too many answer fields.")

        version = self.context["form_version"]
        fields = list(FormField.objects.filter(section__version=version).order_by("id"))
        available = {}
        for field in fields:
            if field.key in available:
                raise serializers.ValidationError(
                    f"Ambiguous repeated field key: {field.key}."
                )
            available[field.key] = field
        if set(answers).difference(available):
            raise serializers.ValidationError("Unknown answer field.")

        for key, value in answers.items():
            field = available[key]
            field_type = field.field_type
            if value is None:
                continue
            if field_type in ("text", "textarea", "url"):
                if not isinstance(value, str):
                    raise serializers.ValidationError(f"{key}: expected text.")
                limit = 20000 if field_type == "textarea" else 3000
                if len(value) > limit:
                    raise serializers.ValidationError(f"{key}: text too long.")
                if field_type == "url" and value:
                    try:
                        url = urlsplit(value)
                    except ValueError:
                        raise serializers.ValidationError(f"{key}: invalid URL.")
                    if url.scheme not in ("http", "https") or not url.netloc:
                        raise serializers.ValidationError(f"{key}: invalid URL.")
            elif field_type in ("number", "currency"):
                if isinstance(value, bool) or not isinstance(value, (str, int, float)):
                    raise serializers.ValidationError(f"{key}: invalid number.")
                if value != "":
                    try:
                        parsed = Decimal(str(value))
                    except (InvalidOperation, ValueError):
                        raise serializers.ValidationError(f"{key}: invalid number.")
                    if not parsed.is_finite():
                        raise serializers.ValidationError(f"{key}: invalid number.")
            elif field_type in ("select", "radio"):
                options = {option["value"] for option in field.options}
                if value != "" and (not isinstance(value, str) or value not in options):
                    raise serializers.ValidationError(f"{key}: invalid selection.")
            elif field_type == "multi_select":
                options = {option["value"] for option in field.options}
                if not isinstance(value, list) or len(value) != len(set(map(str, value))):
                    raise serializers.ValidationError(f"{key}: invalid choices.")
                if len(value) > 100 or any(not isinstance(item, str) or item not in options for item in value):
                    raise serializers.ValidationError(f"{key}: invalid choices.")
            elif field_type == "boolean":
                if not isinstance(value, bool):
                    raise serializers.ValidationError(f"{key}: expected true/false.")
            elif field_type == "date":
                if not isinstance(value, str):
                    raise serializers.ValidationError(f"{key}: expected date.")
                if value:
                    try:
                        date.fromisoformat(value)
                    except ValueError:
                        raise serializers.ValidationError(f"{key}: invalid date.")
            elif field_type == "datetime":
                if not isinstance(value, str):
                    raise serializers.ValidationError(f"{key}: expected date/time.")
                if value:
                    try:
                        datetime.fromisoformat(value.replace("Z", "+00:00"))
                    except ValueError:
                        raise serializers.ValidationError(f"{key}: invalid date/time.")
            else:
                raise serializers.ValidationError(f"{key}: this field cannot be saved yet.")
        return answers
