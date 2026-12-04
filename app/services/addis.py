import logging
from typing import Any

import httpx

from app.config import settings


logger = logging.getLogger(__name__)


class AddisServiceError(Exception):
    def __init__(self, message: str, status_code: int = 502):
        super().__init__(message)
        self.status_code = status_code


class AddisAIClient:
    def __init__(
        self,
        api_key: str | None = None,
        base_url: str | None = None,
        timeout: float | None = None,
        transport: httpx.AsyncBaseTransport | None = None,
    ):
        self.api_key = api_key if api_key is not None else settings.addis_api_key
        self.base_url = base_url or settings.addis_base_url
        self.timeout = timeout or settings.addis_timeout_seconds
        self.transport = transport

    def _headers(self) -> dict[str, str]:
        if not self.api_key:
            raise AddisServiceError("Addis AI is not configured.", status_code=503)
        return {"x-api-key": self.api_key}

    async def _request(
        self,
        method: str,
        path: str,
        *,
        json_body: dict[str, Any] | None = None,
        params: dict[str, str] | None = None,
        files: dict[str, tuple[str, bytes, str]] | None = None,
    ) -> httpx.Response:
        try:
            async with httpx.AsyncClient(
                timeout=self.timeout, transport=self.transport
            ) as client:
                response = await client.request(
                    method,
                    self.base_url + path,
                    headers=self._headers(),
                    json=json_body,
                    params=params,
                    files=files,
                )
                response.raise_for_status()
                return response
        except httpx.TimeoutException as exc:
            logger.warning("Addis AI request timed out: %s %s", method, path)
            raise AddisServiceError(
                "Addis AI request timed out.", status_code=504
            ) from exc
        except httpx.HTTPStatusError as exc:
            target_language = (
                json_body.get("target_language") if json_body is not None else None
            )
            logger.warning(
                "Addis AI request failed: %s %s (HTTP %d, target_language=%s)",
                method,
                path,
                exc.response.status_code,
                target_language or "unspecified",
            )
            raise AddisServiceError(
                "Addis AI returned an error.", status_code=502
            ) from exc
        except httpx.RequestError as exc:
            logger.warning(
                "Addis AI request could not be completed: %s %s (%s)",
                method,
                path,
                type(exc).__name__,
            )
            raise AddisServiceError(
                "Addis AI could not be reached.", status_code=502
            ) from exc

    async def generate(
        self,
        prompt: str,
        language: str,
        *,
        system: str | None = None,
        persona: str | None = None,
        conversation_history: list[dict[str, str]] | None = None,
    ) -> str:
        body: dict[str, Any] = {
            "prompt": prompt,
            "target_language": language,
            "generation_config": {
                "temperature": 0.3,
                "maxOutputTokens": 600,
            },
        }
        if system:
            body["system"] = system
        if persona:
            body["persona"] = persona
        if conversation_history:
            body["conversation_history"] = conversation_history
        response = await self._request(
            "POST",
            "/api/v1/chat_generate",
            json_body=body,
        )
        try:
            payload = response.json()
        except ValueError as exc:
            logger.warning(
                "Addis AI response was not JSON: POST /api/v1/chat_generate"
            )
            raise AddisServiceError("Addis AI returned an invalid response.") from exc
        if not isinstance(payload, dict):
            logger.warning(
                "Addis AI response had an invalid shape: POST /api/v1/chat_generate"
            )
            raise AddisServiceError("Addis AI returned an invalid response.")
        finish_reason = payload.get("finish_reason")
        if finish_reason == "content_filter":
            logger.warning(
                "Addis AI filtered a chat response: POST /api/v1/chat_generate"
            )
            raise AddisServiceError(
                "Addis AI could not generate a response to that message.",
                status_code=422,
            )

        result = payload.get("response_text")
        data = payload.get("data")
        if not isinstance(result, str) and isinstance(data, dict):
            result = data.get("response_text") or data.get("text")
        if not isinstance(result, str):
            result = payload.get("response")
        if not isinstance(result, str):
            choices = payload.get("choices")
            if isinstance(choices, list) and choices and isinstance(choices[0], dict):
                message = choices[0].get("message")
                result = (
                    message.get("content")
                    if isinstance(message, dict)
                    else choices[0].get("text")
                )
        if not isinstance(result, str) or not result.strip():
            fields = ",".join(
                sorted(key for key in payload if isinstance(key, str))
            )
            data_fields = (
                ",".join(sorted(key for key in data if isinstance(key, str)))
                if isinstance(data, dict)
                else "none"
            )
            known_finish_reasons = {
                "stop",
                "length",
                "content_filter",
                "tool_calls",
                "other",
            }
            safe_finish_reason = (
                finish_reason
                if isinstance(finish_reason, str)
                and finish_reason in known_finish_reasons
                else "unknown"
            )
            logger.warning(
                "Addis AI response had no usable text: POST /api/v1/chat_generate "
                "(fields=%s, data_fields=%s, finish_reason=%s)",
                fields,
                data_fields,
                safe_finish_reason,
            )
            raise AddisServiceError("Addis AI response did not contain text.")
        return result.strip()

    async def translate(self, text: str, source_language: str, target_language: str) -> str:
        response = await self._request(
            "POST",
            "/api/v1/translate",
            json_body={
                "text": text,
                "source_language": source_language,
                "target_language": target_language,
            },
        )
        try:
            payload = response.json()
        except ValueError as exc:
            raise AddisServiceError("Addis AI returned an invalid translation.") from exc
        data = payload.get("data") if isinstance(payload, dict) else None
        result = data.get("translation") if isinstance(data, dict) else None
        if not isinstance(result, str) or not result.strip():
            raise AddisServiceError("Addis AI response did not contain a translation.")
        return result.strip()

    async def transcribe(
        self, audio: bytes, filename: str, content_type: str, language: str
    ) -> str:
        import uuid

        response = await self._request(
            "POST",
            "/api/v1/scribe/transcribe",
            params={
                "backend": "turbo",
                "language": language,
                "request_id": str(uuid.uuid4()),
            },
            files={"audio": (filename, audio, content_type)},
        )
        try:
            payload = response.json()
        except ValueError as exc:
            raise AddisServiceError("Speech service returned an invalid response.") from exc
        if not isinstance(payload, dict):
            raise AddisServiceError("Speech service returned an invalid response.")
        data = payload.get("data", {})
        if not isinstance(data, dict):
            raise AddisServiceError("Speech service returned an invalid response.")
        text = data.get("text") or data.get("transcription")
        if not isinstance(text, str) or not text.strip():
            raise AddisServiceError("Speech service returned no transcript.")
        return text.strip()

    async def synthesize(self, text: str, language: str) -> dict[str, str]:
        catalog_response = await self._request(
            "GET", "/api/v1/voice/voices", params={"language": language}
        )
        try:
            catalog = catalog_response.json()
        except ValueError as exc:
            raise AddisServiceError("Voice catalog returned an invalid response.") from exc
        voices = catalog.get("data", catalog) if isinstance(catalog, dict) else catalog
        if isinstance(voices, dict):
            voices = voices.get("voices")
        if not isinstance(voices, list):
            raise AddisServiceError("Voice catalog returned an invalid response.")
        available = [
            voice
            for voice in voices
            if isinstance(voice, dict)
            and voice.get("is_available", voice.get("isAvailable", False))
        ]
        if not available:
            raise AddisServiceError("No voice is currently available for this language.")
        voice = next(
            (
                item
                for item in available
                if item.get("is_default", item.get("isDefault", False))
            ),
            available[0],
        )
        voice_id = voice.get("id")
        if not isinstance(voice_id, str) or not voice_id:
            raise AddisServiceError("Voice catalog did not identify an available voice.")
        generated = await self._request(
            "POST",
            "/api/v1/voice/generations",
            json_body={
                "voice_id": voice_id,
                "language": language,
                "text": text,
                "output_format": "mp3_44100",
            },
        )
        try:
            payload = generated.json()
        except ValueError as exc:
            raise AddisServiceError("Voice generation returned an invalid response.") from exc
        if not isinstance(payload, dict):
            raise AddisServiceError("Voice generation returned an invalid response.")
        data = payload.get("data", payload)
        if not isinstance(data, dict):
            raise AddisServiceError("Voice generation returned an invalid response.")
        audio_url = data.get("audio_url")
        if not isinstance(audio_url, str) or not audio_url.startswith("https://"):
            raise AddisServiceError("Voice generation did not return a usable audio URL.")
        return {"audio_url": audio_url, "format": "mp3_44100", "voice_id": voice_id}
