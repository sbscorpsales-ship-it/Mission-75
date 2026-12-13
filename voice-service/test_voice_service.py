import time
import unittest
from unittest.mock import patch

import jwt
from fastapi import HTTPException
from starlette.datastructures import UploadFile
from io import BytesIO

import gativx_voice_service as service


class VoiceServiceAuthTests(unittest.TestCase):
    def token(self, **overrides):
        claims = {
            "sub": "registered-member-1",
            "iss": service.JWT_ISSUER,
            "aud": "authenticated",
            "iat": int(time.time()),
            "exp": int(time.time()) + 300,
        }
        claims.update(overrides)
        return jwt.encode(claims, "unit-test-only-secret", algorithm="HS256")

    def test_missing_token_is_rejected(self):
        with self.assertRaises(HTTPException) as caught:
            service.require_user(None)
        self.assertEqual(caught.exception.status_code, 401)

    def test_valid_supabase_identity_is_taken_from_verified_subject(self):
        credentials = service.HTTPAuthorizationCredentials(scheme="Bearer", credentials=self.token())
        with patch.object(service, "JWT_SECRET", "unit-test-only-secret"):
            self.assertEqual(service.require_user(credentials), "registered-member-1")

    def test_expired_token_is_rejected(self):
        credentials = service.HTTPAuthorizationCredentials(scheme="Bearer", credentials=self.token(exp=1))
        with patch.object(service, "JWT_SECRET", "unit-test-only-secret"):
            with self.assertRaises(HTTPException) as caught:
                service.require_user(credentials)
        self.assertEqual(caught.exception.status_code, 401)

    def test_client_cannot_select_unsupported_languages(self):
        for language in ("hi-IN", "mr-IN", "kn-IN"):
            with self.assertRaises(Exception):
                service.SpeechRequest(text="test", language=language)

    def test_speech_input_only_advertises_requested_indic_languages(self):
        self.assertEqual(service.ASR_LANGUAGES, {"auto", "en", "hi", "mr", "kn"})
        audio = UploadFile(file=BytesIO(b"ignored"), filename="test.wav")
        with self.assertRaises(HTTPException) as caught:
            service.transcribe(audio=audio, language="fr", _user="unit-test-user")
        self.assertEqual(caught.exception.status_code, 422)


if __name__ == "__main__":
    unittest.main()
