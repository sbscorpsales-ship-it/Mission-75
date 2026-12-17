"""Loopback-only, authenticated facade for the existing GATIVX OpenVoice clone."""
from __future__ import annotations

import os
import threading
import tempfile
import time
import uuid
import wave
from pathlib import Path

os.environ.setdefault("CUDA_VISIBLE_DEVICES", "")
os.environ.setdefault("TOKENIZERS_PARALLELISM", "false")

from fastapi import Depends, FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, Field
from starlette.background import BackgroundTask

VOICE_HOME = Path(os.environ.get("GATIVX_VOICE_HOME", r"H:\GATIVX-Voice\OpenVoice-Voice-Cloner"))
SUPABASE_URL = os.environ.get("GATIVX_SUPABASE_URL", "https://crarbbsvcczwmtvxyrxo.supabase.co").rstrip("/")
JWT_ISSUER = SUPABASE_URL + "/auth/v1"
JWT_SECRET = os.environ.get("GATIVX_SUPABASE_JWT_SECRET", "")
ORIGINS = [v.strip() for v in os.environ.get("GATIVX_VOICE_ALLOWED_ORIGINS", "http://localhost:3000,http://127.0.0.1:3000").split(",") if v.strip()]
ASR_LANGUAGES = {"auto", "en", "hi", "mr", "kn"}
bearer = HTTPBearer(auto_error=False)
app = FastAPI(title="GATIVX Local Voice", version="0.1.0", docs_url=None, redoc_url=None)
app.add_middleware(CORSMiddleware, allow_origins=ORIGINS, allow_credentials=False, allow_methods=["GET", "POST"], allow_headers=["Authorization", "Content-Type"])


class SpeechRequest(BaseModel):
    text: str = Field(min_length=1, max_length=600)
    language: str = Field(default="en-IN", pattern="^en-IN$")
    speed: float = Field(default=0.98, ge=0.85, le=1.15)
    conversation_id: str | None = Field(default=None, max_length=80)


def require_user(credentials: HTTPAuthorizationCredentials | None = Depends(bearer)) -> str:
    if not credentials or credentials.scheme.lower() != "bearer":
        raise HTTPException(401, "Sign in to GATIVX first")
    try:
        import jwt
        token = credentials.credentials
        if JWT_SECRET:
            claims = jwt.decode(token, JWT_SECRET, algorithms=["HS256"], audience="authenticated", issuer=JWT_ISSUER, options={"require": ["exp", "sub", "iss", "aud"]})
        else:
            jwks = jwt.PyJWKClient(SUPABASE_URL + "/auth/v1/.well-known/jwks.json", cache_jwk_set=True, lifespan=300)
            key = jwks.get_signing_key_from_jwt(token)
            claims = jwt.decode(token, key.key, algorithms=["ES256", "RS256", "EdDSA"], audience="authenticated", issuer=JWT_ISSUER, options={"require": ["exp", "sub", "iss", "aud"]})
        subject = claims.get("sub")
        if not isinstance(subject, str) or not subject:
            raise ValueError("missing subject")
        return subject
    except Exception as exc:
        raise HTTPException(401, "GATIVX sign-in token is invalid or expired") from exc


class LocalClone:
    def __init__(self):
        self.ready = False
        self.lock = threading.Lock()

    def load(self):
        import torch
        from melo.api import TTS
        from openvoice import se_extractor
        from openvoice.api import ToneColorConverter
        ref = VOICE_HOME / "resources" / "GativX Recording.wav"
        config = VOICE_HOME / "checkpoints_v2" / "converter" / "config.json"
        ckpt = VOICE_HOME / "checkpoints_v2" / "converter" / "checkpoint.pth"
        source = VOICE_HOME / "checkpoints_v2" / "base_speakers" / "ses" / "en-india.pth"
        required = [ref, config, ckpt, source]
        missing = [p.name for p in required if not p.is_file()]
        if missing:
            raise RuntimeError("Required local voice files are missing: " + ", ".join(missing))
        torch.set_num_threads(max(1, min(4, os.cpu_count() or 1)))
        self.torch = torch
        self.converter = ToneColorConverter(str(config), device="cpu")
        self.converter.load_ckpt(str(ckpt))
        self.tts = TTS(language="EN", device="cpu")
        ids = self.tts.hps.data.spk2id
        self.speaker_id = ids.get("EN_INDIA") if isinstance(ids, dict) else getattr(ids, "EN_INDIA", None)
        if self.speaker_id is None:
            raise RuntimeError("MeloTTS EN_INDIA speaker is unavailable")
        self.source_se = torch.load(str(source), map_location="cpu")
        cache = VOICE_HOME / "outputs_gativx" / "target_voice_embedding.pt"
        try:
            self.target_se = torch.load(str(cache), map_location="cpu", weights_only=True)
        except TypeError:
            self.target_se = torch.load(str(cache), map_location="cpu")
        except FileNotFoundError:
            self.target_se, _ = se_extractor.get_se(str(ref), self.converter, target_dir=str(VOICE_HOME / "outputs_gativx" / "processed_reference"), vad=True)
            torch.save(self.target_se.detach().cpu(), str(cache))
        if not isinstance(self.target_se, torch.Tensor):
            self.target_se = se_extractor.get_se(str(ref), self.converter, target_dir=str(VOICE_HOME / "outputs_gativx" / "processed_reference"), vad=True)[0]
        self.ready = True

    def speak(self, text: str, speed: float) -> Path:
        if not self.ready:
            raise RuntimeError("The local voice model is not ready")
        outdir = VOICE_HOME / "outputs_gativx" / "service"
        outdir.mkdir(parents=True, exist_ok=True)
        stem = uuid.uuid4().hex
        base, out = outdir / (stem + "-base.wav"), outdir / (stem + ".wav")
        started = time.monotonic()
        with self.lock:
            try:
                self.tts.tts_to_file(text, self.speaker_id, str(base), speed=speed)
                self.converter.convert(audio_src_path=str(base), src_se=self.source_se, tgt_se=self.target_se, output_path=str(out), message="@GATIVX")
                with wave.open(str(out), "rb") as wav:
                    if wav.getnframes() <= 0 or wav.getframerate() < 8000:
                        raise RuntimeError("Generated WAV did not pass audio validation")
                print(f"Local cloned speech complete ({time.monotonic()-started:.1f}s); content excluded.", flush=True)
                return out
            except Exception:
                out.unlink(missing_ok=True)
                raise
            finally:
                base.unlink(missing_ok=True)


voice = LocalClone()
asr_model = None
asr_lock = threading.RLock()


def transcriber():
    global asr_model
    if asr_model is None:
        from faster_whisper import WhisperModel
        with asr_lock:
            if asr_model is None:
                asr_model = WhisperModel("base", device="cpu", compute_type="int8")
    return asr_model


@app.on_event("startup")
def load_voice():
    voice.load()


@app.get("/healthz")
def health():
    return {"service": "gativx-local-voice", "ready": voice.ready, "network_scope": "loopback"}


@app.get("/v1/capabilities")
def capabilities(_user: str = Depends(require_user)):
    return {"voice": "GATIVX owner reference clone", "output_language": {"en-IN": "available"}, "not_available": {"hi-IN": "no verified cloned TTS model in this installation", "mr-IN": "no verified cloned TTS model in this installation", "kn-IN": "no verified cloned TTS model in this installation"}, "speech_input": {"engine": "local Whisper base", "language_tags": ["en", "hi", "mr", "kn", "auto"], "only_tested_language": "en"}, "text_fallback": True}


@app.post("/v1/tts")
def synthesize(request: SpeechRequest, _user: str = Depends(require_user)):
    try:
        out = voice.speak(request.text.strip(), request.speed)
    except Exception as exc:
        raise HTTPException(503, "Local cloned voice unavailable; continue with text-only Guru") from exc
    return FileResponse(out, media_type="audio/wav", filename="gativx-guru-en-in.wav", background=BackgroundTask(out.unlink, missing_ok=True))


@app.post("/v1/stt")
def transcribe(audio: UploadFile = File(...), language: str = "auto", _user: str = Depends(require_user)):
    if language not in ASR_LANGUAGES:
        raise HTTPException(422, "Choose auto, en, hi, mr or kn")
    suffix = Path(audio.filename or "").suffix.lower()
    if suffix not in {".wav", ".m4a", ".mp3", ".ogg", ".webm", ".mp4", ".aac"}:
        suffix = ".audio"
    payload = audio.file.read(15 * 1024 * 1024 + 1)
    if not payload or len(payload) > 15 * 1024 * 1024:
        raise HTTPException(413, "Recording must be between 1 byte and 15 MiB")
    temp_path = None
    try:
        with tempfile.NamedTemporaryFile(prefix="gativx-stt-", suffix=suffix, delete=False) as handle:
            temp_path = Path(handle.name)
            handle.write(payload)
        with asr_lock:
            model = transcriber()
            segments, info = model.transcribe(str(temp_path), language=None if language == "auto" else language, vad_filter=True)
            text = " ".join(segment.text.strip() for segment in segments).strip()
        if not text:
            raise HTTPException(422, "No speech was recognized; try again or use text input")
        return {"text": text[:2000], "language": info.language, "language_probability": round(float(info.language_probability), 3), "audio_retained": False}
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(503, "Local speech recognition failed; use text input") from exc
    finally:
        if temp_path:
            temp_path.unlink(missing_ok=True)

