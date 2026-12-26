import json
import logging
import httpx
from typing import Optional, Dict, Any, List
from ..config import settings

logger = logging.getLogger(__name__)


class LocalOfflineLlmService:
    """
    100% Free & Open-Source Offline LLM Service using local Ollama daemon.
    Zero cloud transmissions, zero external APIs, zero costs.
    Default Model: Llama 3.2 (3B or 1B).
    """

    def __init__(self):
        self.ollama_base_url = settings.OLLAMA_BASE_URL.rstrip('/')
        self.ollama_model = settings.OLLAMA_MODEL
        self.timeout = settings.OLLAMA_TIMEOUT_SECONDS

    async def is_available(self) -> bool:
        """Checks if local Ollama daemon is reachable and running."""
        try:
            async with httpx.AsyncClient(timeout=3.0) as client:
                res = await client.get(f"{self.ollama_base_url}/api/tags")
                return res.status_code == 200
        except Exception:
            return False

    async def generate(self, prompt: str, system: Optional[str] = None) -> Optional[str]:
        """Generates a text response purely via local Ollama LLM (Llama 3.2)."""
        payload: Dict[str, Any] = {
            "model": self.ollama_model,
            "prompt": prompt,
            "stream": False,
            "options": {
                "temperature": 0.1,
                "top_p": 0.9,
            }
        }
        if system:
            payload["system"] = system

        try:
            async with httpx.AsyncClient(timeout=self.timeout) as client:
                res = await client.post(f"{self.ollama_base_url}/api/generate", json=payload)
                if res.status_code == 200:
                    data = res.json()
                    return data.get("response", "").strip()
                logger.warning(f"Ollama returned status {res.status_code}: {res.text}")
        except Exception as e:
            logger.warning(f"Ollama local LLM connection failed: {e}")
        return None

    async def interpret_timetable_ocr(self, raw_ocr_text: str) -> List[Dict[str, Any]]:
        """
        Interprets messy OCR text from timetable image and extracts structured routines.
        Returns a list of dicts with title, dayNumber, startHour, startMinute, endHour, endMinute, mode.
        """
        system = """You are an expert timetable parser. 
Convert the following messy OCR timetable text into a strict JSON array of class routines.
Ground everything strictly in the text provided. Do NOT invent subjects, rooms, or times that are not present.
Each item in the JSON array must follow this schema:
{
  "title": "Subject name or Lecture name",
  "day": "Monday",
  "dayNumber": 1, // 1=Mon, 2=Tue, 3=Wed, 4=Thu, 5=Fri, 6=Sat, 7=Sun
  "startHour": 9, // 24-hour format (0-23)
  "startMinute": 0,
  "endHour": 10,
  "endMinute": 30,
  "classroom": "Room 301", // If visible, otherwise null
  "mode": "SILENT"
}
Output ONLY the JSON array inside ```json and ``` code blocks. Do not add conversational text."""

        prompt = f"Timetable OCR content:\n{raw_ocr_text}"
        response = await self.generate(prompt=prompt, system=system)
        
        if not response:
            return []

        try:
            # Extract JSON block
            clean = response
            if "```json" in clean:
                clean = clean.split("```json")[1].split("```")[0].strip()
            elif "```" in clean:
                clean = clean.split("```")[1].split("```")[0].strip()
            
            data = json.loads(clean)
            if isinstance(data, list):
                return data
        except Exception as e:
            logger.error(f"Failed to parse LLM timetable JSON: {e}")
            
        return []

    async def generate_with_image_context(
        self,
        prompt: str,
        image_description: str,
        ocr_text: str,
        document_type: str = "Image",
        system: Optional[str] = None
    ) -> Optional[str]:
        """
        Generate a response with full awareness of previously analyzed image content,
        OCR text, and visual scene analysis.
        Strictly prevents hallucinating information not in the image.
        """
        enhanced_system = (system or "") + f"""

You are SilentSync AI with local image understanding capabilities.
The user previously uploaded an image ({document_type}). Here is what was extracted locally:

DOCUMENT TYPE: {document_type}
VISUAL SCENE ANALYSIS: {image_description if image_description else "No visual description available."}
TEXT DETECTED VIA LOCAL OCR:
\"\"\"
{ocr_text if ocr_text else "No legible text detected."}
\"\"\"

INSTRUCTIONS:
1. Ground your answer strictly in the visual details and OCR text shown above.
2. If the user asks about a specific class, person, time, or text that is NOT in the image, state clearly and honestly: "I don't see that in the uploaded image."
3. Do NOT make up or hallucinate information.
4. Be concise, professional, and helpful."""
        
        return await self.generate(prompt=prompt, system=enhanced_system)


llm_service = LocalOfflineLlmService()
