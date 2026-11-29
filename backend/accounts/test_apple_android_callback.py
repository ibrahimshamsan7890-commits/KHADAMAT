from unittest.mock import patch
from django.test import RequestFactory, SimpleTestCase, override_settings
from .apple_android_callback import apple_android_callback


@override_settings(KHADAMAT_ANDROID_PACKAGE_ID='com.example.khadamat_mobile')
class AppleAndroidCallbackTests(SimpleTestCase):
    def setUp(self):
        self.factory = RequestFactory()

    def test_no_state_rejected(self):
        response = apple_android_callback(self.factory.post(
            '/api/accounts/apple/android/callback/',
            {'id_token': 'abc', 'code': 'def'},
        ))
        self.assertEqual(response.status_code, 400)

    @patch('accounts.apple_android_callback._active_challenge', return_value=True)
    def test_fixed_app_redirect_only(self, mock_active):
        response = apple_android_callback(self.factory.post(
            '/api/accounts/apple/android/callback/',
            {'id_token': 'sample-token', 'code': 'sample-code',
             'state': '123e4567-e89b-12d3-a456-426614174000'},
        ))
        self.assertEqual(response.status_code, 302)
        self.assertIn('scheme=signinwithapple;end', response['Location'])
        self.assertIn('package=com.example.khadamat_mobile;', response['Location'])
        self.assertEqual(response['Cache-Control'], 'no-store')
        self.assertTrue(mock_active.called)
