"""Versioned service-form definitions.

This stage stores only form *definitions*. Customer answers, draft orders,
submissions, uploads and conditional rules execution are future stages.
"""

from django.core.exceptions import ValidationError
from django.core.validators import MinValueValidator, RegexValidator
from django.db import models, transaction
from django.utils import timezone


field_key_validator = RegexValidator(
    regex=r"^[A-Za-z][A-Za-z0-9_]*$",
    message="Field key must start with a letter and contain only Latin letters, digits and underscores.",
)


class FormTemplate(models.Model):
    """Each catalog service may have one form template."""

    service = models.OneToOneField(
        "catalog.Service", on_delete=models.PROTECT, related_name="form_template"
    )
    name = models.CharField(max_length=180)
    is_active = models.BooleanField(default=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("service_id",)

    def __str__(self):
        return f"{self.service_id}: {self.name}"


class FormVersion(models.Model):
    """Published form definitions are immutable; use a new draft to change them."""

    class Status(models.TextChoices):
        DRAFT = "draft", "Draft"
        PUBLISHED = "published", "Published"
        ARCHIVED = "archived", "Archived"

    template = models.ForeignKey(
        FormTemplate, on_delete=models.PROTECT, related_name="versions"
    )
    number = models.PositiveIntegerField(validators=[MinValueValidator(1)])
    title = models.CharField(max_length=180)
    status = models.CharField(
        max_length=12, choices=Status.choices, default=Status.DRAFT, editable=False
    )
    published_at = models.DateTimeField(null=True, blank=True, editable=False)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ("-number", "-id")
        constraints = [
            models.UniqueConstraint(
                fields=("template", "number"), name="forms_unique_template_version"
            ),
            models.UniqueConstraint(
                fields=("template",),
                condition=models.Q(status="published"),
                name="forms_one_published_per_template",
            ),
        ]

    def __str__(self):
        return f"{self.template_id} / v{self.number} ({self.status})"

    def save(self, *args, **kwargs):
        if self.pk:
            old = type(self).objects.filter(pk=self.pk).values(
                "status", "template_id", "number", "title", "published_at"
            ).first()
            if old and old["status"] != self.Status.DRAFT:
                # Archiving an already-published version is the only allowed edit.
                archive_only = (
                    old["status"] == self.Status.PUBLISHED
                    and self.status == self.Status.ARCHIVED
                    and self.template_id == old["template_id"]
                    and self.number == old["number"]
                    and self.title == old["title"]
                    and self.published_at == old["published_at"]
                )
                if not archive_only:
                    raise ValidationError("Published or archived form versions are immutable.")
            elif old and old["status"] == self.Status.DRAFT and self.status != self.Status.DRAFT:
                raise ValidationError("Use publish() to publish a draft version.")
        elif self.status != self.Status.DRAFT:
            raise ValidationError("New form versions must be created as drafts.")
        super().save(*args, **kwargs)

    def publish(self):
        """Atomically publish a complete draft, retaining previous versions.

        This is the only supported publication route in stage 1.
        """
        with transaction.atomic():
            # Lock the template so two concurrent publications serialize.
            FormTemplate.objects.select_for_update().get(pk=self.template_id)
            current = type(self).objects.select_for_update().get(pk=self.pk)
            if current.status != self.Status.DRAFT:
                raise ValidationError("Only draft versions can be published.")
            if not current.sections.filter(fields__isnull=False).exists():
                raise ValidationError("Add at least one section with one field before publishing.")
            # Preserve historical rows; do not delete them.
            type(self).objects.filter(
                template_id=self.template_id, status=self.Status.PUBLISHED
            ).update(status=self.Status.ARCHIVED, updated_at=timezone.now())
            current.status = self.Status.PUBLISHED
            current.published_at = timezone.now()
            # Bypass save() restriction for this controlled transition only.
            type(self).objects.filter(pk=current.pk).update(
                status=current.status,
                published_at=current.published_at,
                updated_at=timezone.now(),
            )
            self.status = current.status
            self.published_at = current.published_at


class FormSection(models.Model):
    version = models.ForeignKey(
        FormVersion, on_delete=models.PROTECT, related_name="sections"
    )
    title = models.CharField(max_length=180)
    description = models.TextField(blank=True)
    sort_order = models.PositiveIntegerField(default=0)

    class Meta:
        ordering = ("sort_order", "id")

    def clean(self):
        super().clean()
        old_status = (
            type(self).objects.filter(pk=self.pk).values_list("version__status", flat=True).first()
            if self.pk else None
        )
        if old_status not in (None, FormVersion.Status.DRAFT) or (
            self.version_id and self.version.status != FormVersion.Status.DRAFT
        ):
            raise ValidationError("Cannot edit sections of a published or archived version.")

    def save(self, *args, **kwargs):
        self.full_clean()
        super().save(*args, **kwargs)

    def delete(self, *args, **kwargs):
        old_status = type(self).objects.filter(pk=self.pk).values_list("version__status", flat=True).first()
        if old_status != FormVersion.Status.DRAFT:
            raise ValidationError("Cannot delete sections of a published or archived version.")
        return super().delete(*args, **kwargs)

    def __str__(self):
        return self.title


class FormField(models.Model):
    class FieldType(models.TextChoices):
        TEXT = "text", "Text"
        TEXTAREA = "textarea", "Textarea"
        NUMBER = "number", "Number"
        CURRENCY = "currency", "Currency"
        SELECT = "select", "Select"
        MULTI_SELECT = "multi_select", "Multi-select"
        RADIO = "radio", "Radio"
        BOOLEAN = "boolean", "Boolean"
        DATE = "date", "Date"
        DATETIME = "datetime", "DateTime"
        URL = "url", "URL"
        FILE = "file", "File"

    section = models.ForeignKey(
        FormSection, on_delete=models.PROTECT, related_name="fields"
    )
    key = models.CharField(max_length=80, validators=[field_key_validator])
    label = models.CharField(max_length=180)
    field_type = models.CharField(max_length=20, choices=FieldType.choices)
    required = models.BooleanField(default=False)
    help_text = models.CharField(max_length=500, blank=True)
    placeholder = models.CharField(max_length=180, blank=True)
    # For select/multi_select/radio: [{"value":"x","label":"..."}, ...]
    options = models.JSONField(default=list, blank=True)
    # Metadata only. Server-side answer validation will be added with Draft Orders.
    validation = models.JSONField(default=dict, blank=True)
    sort_order = models.PositiveIntegerField(default=0)

    class Meta:
        ordering = ("sort_order", "id")
        constraints = [
            models.UniqueConstraint(fields=("section", "key"), name="forms_unique_field_key_section")
        ]

    def clean(self):
        super().clean()
        old_status = (
            type(self).objects.filter(pk=self.pk).values_list("section__version__status", flat=True).first()
            if self.pk else None
        )
        if old_status not in (None, FormVersion.Status.DRAFT) or (
            self.section_id and self.section.version.status != FormVersion.Status.DRAFT
        ):
            raise ValidationError("Cannot edit fields of a published or archived version.")
        if not isinstance(self.options, list):
            raise ValidationError({"options": "Options must be a list."})
        if not isinstance(self.validation, dict):
            raise ValidationError({"validation": "Validation must be an object."})
        uses_choices = self.field_type in {
            self.FieldType.SELECT, self.FieldType.MULTI_SELECT, self.FieldType.RADIO
        }
        if uses_choices:
            if not self.options:
                raise ValidationError({"options": "Choice fields require options."})
            keys = []
            for option in self.options:
                if not isinstance(option, dict) or not isinstance(option.get("value"), str) or not isinstance(option.get("label"), str) or not option["value"] or not option["label"]:
                    raise ValidationError({"options": "Each option needs string value and label."})
                keys.append(option["value"])
            if len(set(keys)) != len(keys):
                raise ValidationError({"options": "Option values must be unique."})
        elif self.options:
            raise ValidationError({"options": "Options are supported only for choice fields."})

    def save(self, *args, **kwargs):
        self.full_clean()
        super().save(*args, **kwargs)

    def delete(self, *args, **kwargs):
        old_status = type(self).objects.filter(pk=self.pk).values_list("section__version__status", flat=True).first()
        if old_status != FormVersion.Status.DRAFT:
            raise ValidationError("Cannot delete fields of a published or archived version.")
        return super().delete(*args, **kwargs)

    def __str__(self):
        return f"{self.key}: {self.label}"
