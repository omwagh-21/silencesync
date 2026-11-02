"""
Vision service for SilenceSync — integrates with Ollama's LLaVA model
for image understanding, visual Q&A, and timetable/schedule analysis.

100% free, local, open-source. No cloud AI services.
"""

import base64
import logging
from typing import Optional

import httpx

from ..config import settings

logger = logging.getLogger(__name__)

# Default vision model — LLaVA 7B via Ollama
_DEFAULT_VISION_MODEL = "llava:7b"


class VisionService:
    """
    Provides multimodal (image + text) inference using Ollama's LLaVA model.
    All processing happens locally via the Ollama daemon.
    """

    def __init__(
        self,
        model: Optional[str] = None,
        ollama_base_url: Optional[str] = None,
        timeout: Optional[float] = None,
    ):
        self.model = model or getattr(settings, "OLLAMA_VISION_MODEL", _DEFAULT_VISION_MODEL)
        self.base_url = (ollama_base_url or settings.OLLAMA_BASE_URL).rstrip("/")
        self.timeout = timeout or getattr(settings, "OLLAMA_VISION_TIMEOUT_SECONDS", 120.0)
        self._generate_url = f"{self.base_url}/api/generate"
        self._tags_url = f"{self.base_url}/api/tags"

    # ── System prompt ────────────────────────────────────────────────
    SYSTEM_PROMPT = (
        "You are SilenceSync Vision, an AI assistant specialised in reading "
        "timetables, class schedules, calendars, and routine images. "
        "When analysing an image:\n"
        "  • Identify every subject/event, its day-of-week, start time, and end time.\n"
        "  • Use 24-hour time format (e.g. 09:00–10:30).\n"
        "  • Preserve the exact text visible in the image.\n"
        "  • If the image is NOT a timetable, describe its contents accurately.\n"
        "Be concise and structured."
    )

    # ── Internal helpers ─────────────────────────────────────────────

    @staticmethod
    def _encode_image(image_bytes: bytes) -> str:
        """Convert raw image bytes to a base64-encoded string."""
        return base64.b64encode(image_bytes).decode("utf-8")

    async def _infer(
        self,
        image_bytes: bytes,
        prompt: str,
        system: Optional[str] = None,
    ) -> str:
        """
        Send a vision request to Ollama ``/api/generate`` and return the
        model's text response.
        """
        b64_image = self._encode_image(image_bytes)
        payload = {
            "model": self.model,
            "prompt": prompt,
            "images": [b64_image],
            "stream": False,
            "options": {
                "temperature": 0.2,
                "top_p": 0.9,
            },
        }
        if system:
            payload["system"] = system

        try:
            async with httpx.AsyncClient(timeout=self.timeout) as client:
                response = await client.post(self._generate_url, json=payload)

            if response.status_code == 200:
                data = response.json()
                text = data.get("response", "").strip()
                logger.debug(
                    "Vision inference OK — model=%s, response_length=%d",
                    self.model,
                    len(text),
                )
                return text

            logger.warning(
                "Ollama vision returned status %d: %s",
                response.status_code,
                response.text[:300],
            )
            return ""

        except httpx.TimeoutException:
            logger.error(
                "Vision inference timed out after %.0fs (model=%s)",
                self.timeout,
                self.model,
            )
            return ""
        except httpx.ConnectError:
            logger.error(
                "Cannot connect to Ollama at %s — is the daemon running?",
                self.base_url,
            )
            return ""
        except Exception as exc:
            logger.exception("Unexpected error during vision inference: %s", exc)
            return ""

    # ── Public API ───────────────────────────────────────────────────

    async def describe_image(self, image_bytes: bytes) -> str:
        """Generate a natural-language description of the image."""
        logger.info("describe_image — sending image (%d bytes) to %s", len(image_bytes), self.model)
        return await self._infer(
            image_bytes,
            prompt="Describe this image in detail.",
            system=self.SYSTEM_PROMPT,
        )

    async def ask_about_image(self, image_bytes: bytes, question: str) -> str:
        """Visual question-answering: ask a free-form question about the image."""
        logger.info(
            "ask_about_image — question=%r, image=%d bytes",
            question[:80],
            len(image_bytes),
        )
        return await self._infer(
            image_bytes,
            prompt=question,
            system=self.SYSTEM_PROMPT,
        )

    async def analyze_for_schedules(self, image_bytes: bytes) -> str:
        """
        Analyse an image specifically for timetable / schedule content.

        The prompt instructs the model to extract every class entry with
        day, time range, and subject name so downstream services can parse
        the structured output.
        """
        logger.info(
            "analyze_for_schedules — image=%d bytes, model=%s",
            len(image_bytes),
            self.model,
        )
        schedule_prompt = (
            "This image contains a class timetable or weekly schedule. "
            "Extract ALL entries. For each entry list:\n"
            "  • Day of week\n"
            "  • Start time (24-hour)\n"
            "  • End time (24-hour)\n"
            "  • Subject / event name\n"
            "  • Room or location (if visible)\n"
            "Present the result as a structured list grouped by day. "
            "If this is NOT a timetable, say so and describe what the image shows instead."
        )
        return await self._infer(
            image_bytes,
            prompt=schedule_prompt,
            system=self.SYSTEM_PROMPT,
        )

    async def is_vision_model_available(self) -> bool:
        """Check whether the configured LLaVA model is pulled in Ollama."""
        try:
            async with httpx.AsyncClient(timeout=5.0) as client:
                response = await client.get(self._tags_url)

            if response.status_code != 200:
                logger.warning(
                    "Ollama /api/tags returned status %d", response.status_code
                )
                return False

            data = response.json()
            models = data.get("models", [])
            available_names = [m.get("name", "") for m in models]

            # Ollama may store names like "llava:7b" or "llava:7b-v1.6-…"
            found = any(
                name == self.model or name.startswith(self.model.split(":")[0] + ":")
                for name in available_names
            )
            logger.info(
                "Vision model check: model=%s, available=%s, all_models=%s",
                self.model,
                found,
                available_names,
            )
            return found

        except httpx.ConnectError:
            logger.error(
                "Cannot connect to Ollama at %s — is the daemon running?",
                self.base_url,
            )
            return False
        except Exception as exc:
            logger.exception("Error checking vision model availability: %s", exc)
            return False


# ── Singleton instance ───────────────────────────────────────────────
vision_service = VisionService()
