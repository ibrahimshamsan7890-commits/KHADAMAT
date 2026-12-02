from django.contrib import admin, messages
from django.core.exceptions import ValidationError

from .models import FormTemplate, FormVersion, FormSection, FormField


@admin.register(FormTemplate)
class FormTemplateAdmin(admin.ModelAdmin):
    list_display = ("id", "service", "name", "is_active", "updated_at")
    list_filter = ("is_active",)
    search_fields = ("name", "service__name")
    autocomplete_fields = ("service",)


@admin.action(description="نشر نسخ النماذج المحددة (المسودات فقط)")
def publish_drafts(modeladmin, request, queryset):
    published = 0
    errors = 0
    for version in queryset:
        try:
            version.publish()
            published += 1
        except ValidationError:
            errors += 1
    if published:
        modeladmin.message_user(request, f"تم نشر {published} نسخة.", messages.SUCCESS)
    if errors:
        modeladmin.message_user(request, f"تعذر نشر {errors} نسخة غير جاهزة.", messages.WARNING)


@admin.register(FormVersion)
class FormVersionAdmin(admin.ModelAdmin):
    list_display = ("id", "template", "number", "title", "status", "published_at")
    list_filter = ("status",)
    search_fields = ("title", "template__name")
    autocomplete_fields = ("template",)
    actions = (publish_drafts,)

    def get_actions(self, request):
        actions = super().get_actions(request)
        actions.pop("delete_selected", None)
        return actions
    readonly_fields = ("status", "published_at", "created_at", "updated_at")

    def get_readonly_fields(self, request, obj=None):
        fields = list(super().get_readonly_fields(request, obj))
        if obj and obj.status != FormVersion.Status.DRAFT:
            fields.extend(("template", "number", "title"))
        return fields

    def has_delete_permission(self, request, obj=None):
        if obj and obj.status != FormVersion.Status.DRAFT:
            return False
        return super().has_delete_permission(request, obj)


@admin.register(FormSection)
class FormSectionAdmin(admin.ModelAdmin):
    list_display = ("id", "title", "version", "sort_order")
    list_select_related = ("version",)
    search_fields = ("title", "version__title")
    autocomplete_fields = ("version",)

    def get_actions(self, request):
        actions = super().get_actions(request)
        actions.pop("delete_selected", None)
        return actions

    def get_readonly_fields(self, request, obj=None):
        if obj and obj.version.status != FormVersion.Status.DRAFT:
            return ("version", "title", "description", "sort_order")
        return ()

    def has_delete_permission(self, request, obj=None):
        if obj and obj.version.status != FormVersion.Status.DRAFT:
            return False
        return super().has_delete_permission(request, obj)


@admin.register(FormField)
class FormFieldAdmin(admin.ModelAdmin):
    list_display = ("id", "key", "label", "field_type", "section", "required")
    list_select_related = ("section",)
    autocomplete_fields = ("section",)

    def get_actions(self, request):
        actions = super().get_actions(request)
        actions.pop("delete_selected", None)
        return actions

    def get_readonly_fields(self, request, obj=None):
        if obj and obj.section.version.status != FormVersion.Status.DRAFT:
            return (
                "section", "key", "label", "field_type", "required", "help_text",
                "placeholder", "options", "validation", "sort_order",
            )
        return ()

    def has_delete_permission(self, request, obj=None):
        if obj and obj.section.version.status != FormVersion.Status.DRAFT:
            return False
        return super().has_delete_permission(request, obj)
