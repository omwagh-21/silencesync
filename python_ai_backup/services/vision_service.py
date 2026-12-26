"""
Vision service for SilentSync — integrates with Ollama's LLaVA or compatible local vision model
for image understanding, visual Q&A, screenshot analysis, and timetable recognition.

100% free, local, open-source. No cloud AI services. Zero data transmitted externally.
"""

import base64
import logging
from typing import Optional, List, Dict, Any

import httpx

from ..config import settings

logger = logging.getLogger(__name__)


class VisionService:
    """
    Provides multimodal (image + text) inference using Ollama's local vision models (LLaVA, BakLLaVA, etc.).
    All processing happens 100% offline via the local Ollama daemon.
    """

    def __init__(
        self,
        model: Optional[str] = None,
        ollama_base_url: Optional[str] = None,
        timeout: Optional[float] = None,
    ):
        self.model = model or getattr(settings, "OLLAMA_VISION_MODEL", "llava:7b")
        self.base_url = (ollama_base_url or settings.OLLAMA_BASE_URL).rstrip("/")
        self.timeout = timeout or getattr(settings, "OLLAMA_VISION_TIMEOUT_SECONDS", 120.0)
        self._generate_url = f"{self.base_url}/api/generate"
        self._tags_url = f"{self.base_url}/api/tags"
        self._detected_model: Optional[str] = None

    # ── Strict Truthful System Prompt ────────────────────────────────
    SYSTEM_PROMPT = (
        "You are SilentSync Vision, an offline AI assistant specialized in image understanding, "
        "document analysis, screenshots, and timetable recognition for smart sound automation.\n"
        "STRICT GROUNDING RULES:\n"
        "  1. Report ONLY what is clearly visible in the image.\n"
        "  2. Do NOT invent, assume, or hallucinate subjects, times, names, or text not present.\n"
        "  3. If text or details are blurry, cropped, ambiguous, or absent, explicitly inform the user.\n"
        "  4. When reading timetables or schedules, identify days of the week, start times, end times, "
        "and subject/lecture titles accurately in 24-hour format."
    )

    # ── Internal helpers ─────────────────────────────────────────────

    @staticmethod
    def _encode_image(image_bytes: bytes) -> str:
        """Convert raw image bytes to a base64-encoded string for Ollama."""
        return base64.b64encode(image_bytes).decode("utf-8")

    async def _infer(
        self,
        image_bytes: bytes,
        prompt: str,
        system: Optional[str] = None,
    ) -> str:
        """
        Send a vision request to local Ollama /api/generate and return the
        model's text response.
        """
        # Ensure we use an available vision model
        active_model = self._detected_model or self.model
        b64_image = self._encode_image(image_bytes)

        payload = {
            "model": active_model,
            "prompt": prompt,
            "images": [b64_image],
            "stream": False,
            "options": {
                "temperature": 0.1,  # Low temperature for factual precision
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
                    active_model,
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
            logger.error("Vision inference timed out after %.0fs (model=%s)", self.timeout, active_model)
            return ""
        except httpx.ConnectError:
            logger.error("Cannot connect to Ollama at %s — daemon not running.", self.base_url)
            return ""
        except Exception as exc:
            logger.exception("Unexpected error during vision inference: %s", exc)
            return ""

    # ── Public Capabilities ──────────────────────────────────────────

    async def describe_image(self, image_bytes: bytes) -> str:
        """Generate an honest, detailed natural-language description of what is in the image."""
        prompt = (
            "Describe this image thoroughly and objectively. "
            "Mention the main subject, visible text, layout, colors, and purpose. "
            "If it is a document, screenshot, or timetable, summarize its key sections."
        )
        return await self._infer(
            image_bytes,
            prompt=prompt,
            system=self.SYSTEM_PROMPT,
        )

    async def ask_about_image(self, image_bytes: bytes, question: str) -> str:
        """
        Visual Question-Answering (VQA): Answer the user's specific question about the image.
        Strictly grounds the answer on visible details without hallucinating.
        """
        logger.info("ask_about_image — question=%r, image_bytes=%d", question[:80], len(image_bytes))
        prompt = (
            f"Question: {question}\n\n"
            "Answer the question accurately based ONLY on the provided image. "
            "If the answer cannot be determined from the image, say 'The image does not show this clearly.'"
        )
        return await self._infer(
            image_bytes,
            prompt=prompt,
            system=self.SYSTEM_PROMPT,
        )

    async def analyze_document_or_screenshot(self, image_bytes: bytes) -> Dict[str, Any]:
        """
        Specialized analysis for screenshots, documents, forms, or notification screens.
        """
        prompt = (
            "Analyze this image. Determine:\n"
            "1. Type: (e.g. Android/iOS Screenshot, Timetable, Official Document, Receipt, Chat, or General Photo)\n"
            "2. Key Information: List all prominent titles, dates, times, sender names, or important data.\n"
            "3. Sound / Silence relevance: Does this document mention lectures, exams, meetings, or quiet hours?\n"
            "Format your answer clearly with sections."
        )
        description = await self._infer(
            image_bytes,
            prompt=prompt,
            system=self.SYSTEM_PROMPT,
        )
        return {
            "analysis": description,
            "model_used": self._detected_model or self.model,
        }

    async def analyze_timetable_visual(self, image_bytes: bytes) -> str:
        """
        Specialized vision extraction for class schedules, college timetables, and agendas.
        """
        schedule_prompt = (
            "This image is a class timetable, syllabus, or weekly routine. "
            "Extract every scheduled class or routine. For each item specify:\n"
            "- Day of the week (Monday, Tuesday, etc.)\n"
            "- Start time and End time in 24-hour format (e.g. 09:00 - 10:30)\n"
            "- Subject or event name\n"
            "- Classroom or lecture hall (if visible)\n"
            "If this image is NOT a timetable, describe what it actually shows instead."
        )
        return await self._infer(
            image_bytes,
            prompt=schedule_prompt,
            system=self.SYSTEM_PROMPT,
        )

    async def is_vision_model_available(self) -> bool:
        """
        Check whether an Ollama vision model (LLaVA, BakLLaVA, llama3.2-vision) is available locally.
        Automatically binds to the best available installed vision model.
        """
        try:
            async with httpx.AsyncClient(timeout=5.0) as client:
                response = await client.get(self._tags_url)

            if response.status_code != 200:
                logger.warning("Ollama /api/tags returned status %d", response.status_code)
                return False

            data = response.json()
            models = data.get("models", [])
            available_names = [m.get("name", "") for m in models]

            # 1. First check configured model
            for name in available_names:
                if name == self.model or name.startswith(self.model.split(":")[0] + ":"):
                    self._detected_model = name
                    logger.info("Found configured vision model: %s", name)
                    return True

            # 2. Check candidate vision models
            for candidate in settings.VISION_MODEL_CANDIDATES:
                for name in available_names:
                    if name == candidate or name.startswith(candidate.split(":")[0] + ":"):
                        self._detected_model = name
                        logger.info("Auto-selected available local vision model: %s", name)
                        return True

            logger.info("No vision model found among pulled models: %s", available_names)
            return False

        except httpx.ConnectError:
            logger.error("Cannot connect to Ollama at %s — daemon not running.", self.base_url)
            return False
        except Exception as exc:
            logger.exception("Error checking vision model availability: %s", exc)
            return False

    def get_active_model_name(self) -> str:
        """Returns the currently active model name."""
        return self._detected_model or self.model


vision_service = VisionService()
