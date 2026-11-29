
from datetime import timedelta

from django.core.management.base import BaseCommand
from django.utils import timezone

from accounts.models import AppleSignInChallenge


class Command(BaseCommand):
    help = "Remove old expired Apple sign-in challenges."

    def add_arguments(self, parser):
        parser.add_argument(
            "--dry-run",
            action="store_true",
            help="Preview cleanup without deleting records.",
        )

    def handle(self, *args, **options):
        cutoff = timezone.now() - timedelta(hours=24)

        old_challenges = (
            AppleSignInChallenge.objects.filter(
                expires_at__lt=cutoff
            )
        )

        if options["dry_run"]:
            count = old_challenges.count()
            self.stdout.write(
                f"Would delete {count} Apple challenges."
            )
            return

        deleted_count, _ = old_challenges.delete()

        self.stdout.write(
            self.style.SUCCESS(
                f"Deleted {deleted_count} Apple challenges."
            )
        )
