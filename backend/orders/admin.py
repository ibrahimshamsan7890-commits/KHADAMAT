"""Read-only administration of submitted service orders and their answers."""

from django.contrib import admin
from django.utils.html import format_html, format_html_join

from service_forms.models import FormField
from .models import ServiceOrder


_PLATFORM_LABELS = {
    "instagram": "Instagram", "facebook": "Facebook", "tiktok": "TikTok",
    "snapchat": "Snapchat", "youtube": "YouTube", "linkedin": "LinkedIn", "x": "X",
}


@admin.register(ServiceOrder)
class ServiceOrderAdmin(admin.ModelAdmin):
    list_display = ("id", "customer", "service", "status", "created_at", "updated_at")
    list_filter = ("status", "service")
    search_fields = ("=id", "customer__email", "service__name")
    readonly_fields = (
        "id", "customer", "service", "form_version", "status",
        "answers_readable", "answers", "created_at", "updated_at",
    )
    fieldsets = (
        ("بيانات الطلب", {"fields": (
            "id", "customer", "service", "form_version", "status", "created_at", "updated_at",
        )}),
        ("متطلبات العميل وإجاباته", {"fields": ("answers_readable",)}),
        ("البيانات الأصلية", {"fields": ("answers",), "classes": ("collapse",)}),
    )
    list_select_related = ("customer", "service", "form_version")
    actions = None

    @admin.display(description="إجابات العميل")
    def answers_readable(self, obj):
        if not obj or not obj.pk:
            return "—"
        answers = obj.answers or {}
        if not isinstance(answers, dict) or not answers:
            return "لم تُسجل إجابات"

        fields = FormField.objects.filter(
            section__version_id=obj.form_version_id,
        ).order_by("section__sort_order", "section_id", "sort_order", "id")
        labels = {field.key: field for field in fields}

        def display(key, value):
            field = labels.get(key)
            if value is None:
                return "—"
            if isinstance(value, bool):
                return "نعم" if value else "لا"
            option_labels = {}
            if field is not None and isinstance(field.options, list):
                for option in field.options:
                    if isinstance(option, dict) and isinstance(option.get("value"), str):
                        value_key = option["value"]
                        option_labels[value_key] = _PLATFORM_LABELS.get(
                            value_key, option.get("label", value_key),
                        )
            if isinstance(value, list):
                return "، ".join(str(option_labels.get(str(item), item)) for item in value) or "—"
            if isinstance(value, str):
                return str(option_labels.get(value, value)) or "—"
            return str(value)

        rows = (
            (labels[key].label if key in labels else key, display(key, value))
            for key, value in answers.items()
        )
        body = format_html_join(
            "",
            '<tr><th scope="row" style="padding:10px;text-align:right;vertical-align:top;border-bottom:1px solid #ddd;min-width:170px">{}</th>'
            '<td style="padding:10px;white-space:pre-wrap;overflow-wrap:anywhere;border-bottom:1px solid #ddd">{}</td></tr>',
            rows,
        )
        return format_html(
            '<table dir="rtl" style="width:100%;border-collapse:collapse;text-align:right">'
            '<tbody>{}</tbody></table>', body,
        )

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False
