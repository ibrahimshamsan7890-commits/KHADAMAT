"""Apple web callback -> Android plugin deep link.

Uses a fixed Android package ID supplied by server settings, and a one-time
preissued challenge state. It never accepts an arbitrary redirect URL.
The returned ID token is STILL verified by the existing /apple/ endpoint.
Requires HTTPS in front of Django for public traffic.
"""
from urllib.parse import urlencode
from uuid import UUID

from django.apps import apps
from django.conf import settings
from django.http import HttpResponse
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_POST


def _active_challenge(value):
    try:
        challenge_id = UUID(value)
        model = apps.get_model('accounts', 'AppleSignInChallenge')
        names = {f.name for f in model._meta.fields}
        # Fail closed rather than accidentally accepting untracked states.
        if not {'consumed_at', 'expires_at'}.issubset(names):
            return False
        return model.objects.filter(
            pk=challenge_id, consumed_at__isnull=True,
            expires_at__gt=timezone.now(),
        ).exists()
    except (ValueError, TypeError, LookupError):
        return False


@csrf_exempt  # Apple's servers POST from outside our CSRF origin.
@require_POST
def apple_android_callback(request):
    package = getattr(settings, 'KHADAMAT_ANDROID_PACKAGE_ID', '')
    if not package or not all(c.isalnum() or c in '._' for c in package):
        return HttpResponse('Callback not configured', status=503)

    state = request.POST.get('state', '')
    token = request.POST.get('id_token', '')
    code = request.POST.get('code', '')
    if (len(state) > 64 or len(token) > 8192 or len(code) > 4096
            or not state or not token or not code
            or not _active_challenge(state)):
        return HttpResponse('Invalid or expired callback', status=400)

    query = urlencode({'state': state, 'id_token': token, 'code': code})
    target = (
        f'intent://callback?{query}#Intent;package={package};'
        'scheme=signinwithapple;end'
    )
    response = HttpResponse(status=302)
    response['Location'] = target
    response['Cache-Control'] = 'no-store'
    response['Referrer-Policy'] = 'no-referrer'
    return response
