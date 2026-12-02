from rest_framework import serializers

from .models import FormField, FormSection, FormVersion


class FormFieldSerializer(serializers.ModelSerializer):
    type = serializers.CharField(source="field_type", read_only=True)

    class Meta:
        model = FormField
        fields = (
            "id", "key", "label", "type", "required", "help_text",
            "placeholder", "options", "validation", "sort_order",
        )
        read_only_fields = fields


class FormSectionSerializer(serializers.ModelSerializer):
    fields = FormFieldSerializer(many=True, read_only=True)

    class Meta:
        model = FormSection
        fields = ("id", "title", "description", "sort_order", "fields")
        read_only_fields = fields


class PublishedFormSerializer(serializers.ModelSerializer):
    template_id = serializers.IntegerField(read_only=True)
    service_id = serializers.IntegerField(source="template.service_id", read_only=True)
    version = serializers.IntegerField(source="number", read_only=True)
    sections = FormSectionSerializer(many=True, read_only=True)

    class Meta:
        model = FormVersion
        fields = (
            "id", "template_id", "service_id", "version", "title", "published_at", "sections"
        )
        read_only_fields = fields
