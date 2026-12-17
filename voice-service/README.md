# GATIVX local cloned-voice bridge

This service calls the existing Windows OpenVoice V2 + MeloTTS installation. It is a local development bridge, not a production endpoint and not a conversational AI. Only the owner-reference clone is used; there is no generic-voice fallback.

## Local run

Use the existing `H:\GATIVX-Voice\openvoice-venv` environment. Install `PyJWT[crypto]` from this directory's `requirements.txt`, then set `GATIVX_VOICE_HOME` to the existing `H:\GATIVX-Voice\OpenVoice-Voice-Cloner` folder and run:

```powershell
$env:GATIVX_VOICE_HOME = 'H:\GATIVX-Voice\OpenVoice-Voice-Cloner'
$env:GATIVX_SUPABASE_URL = 'https://crarbbsvcczwmtvxyrxo.supabase.co'
python -m uvicorn gativx_voice_service:app --app-dir . --host 127.0.0.1 --port 8787
```

The process binds to loopback only. It loads the model at startup and can take several minutes on CPU. It does not accept a client-supplied user ID: `/v1/*` requests require a signed-in Supabase access token, whose signature, issuer, audience and expiry are checked against the project JWT signing keys. A legacy HS256 project must provide `GATIVX_SUPABASE_JWT_SECRET` through the process environment; never put it in source control or a client app. CORS defaults to localhost development origins and should be narrowed to the actual GATIVX origin.

## Endpoints

- `GET /healthz`: readiness only; no account data.
- `GET /v1/capabilities`: requires `Authorization: Bearer <Supabase access token>`; currently advertises cloned Indian English only.
- `POST /v1/tts`: same authorization, JSON `{ "text": "...", "language": "en-IN", "speed": 0.98 }`; returns a WAV and deletes the temporary output after sending it.
- `POST /v1/stt`: same authorization, multipart audio field and `language=auto|en|hi|mr|kn`; transcribes locally with Whisper base and deletes the temporary recording after recognition.

Prompts and audio are not written to service logs or retained by this bridge. STT uploads are held in a temporary file only while Whisper transcribes them; client apps must show recording state and obtain microphone permission. The English transcription endpoint was tested locally using the supplied recording; Hindi, Marathi and Kannada transcription modes are configured but not yet accuracy-tested. The current CPU TTS pipeline is synchronous and can be slow; clients need long timeouts and must preserve a text-only fallback. This service does not implement an LLM, conversation history, or account-memory storage. Those remain in GATIVX and must be provided by the authenticated app/backend. The current MeloTTS installation has not been shown to speak Hindi, Marathi or Kannada, so the bridge rejects those TTS languages rather than claiming coverage.

Loopback is intentional. Do not change the bind address to `0.0.0.0` or expose port 8787 to a LAN/public network. A phone cannot reach a laptop's loopback; remote-device testing will require a separately secured HTTPS tunnel or LAN design with TLS and explicit authentication review.
