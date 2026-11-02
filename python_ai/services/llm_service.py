import json
import logging
import httpx
from typing import Optional, Dict, Any, List
from ..config import settings

logger = logging.getLogger(__name__)

import json
import logging
import httpx
from typing import Optional, Dict, Any, List
from ..config import settings

logger = logging.getLogger(__name__)

class UnifiedFreeLlmService:
    """
    Unified LLM service supporting:
    1. Groq Free Cloud API (100% Free, 14,400 req/day, zero PC install, runs Llama 3.3 70B Versatile).
    2. Ollama Local Daemon (100% Free, runs offline on PC, Llama 3.2 3B or 1B).
    """
    def __init__(self):
        self.ollama_base_url = settings.OLLAMA_BASE_URL.rstrip('/')
        self.ollama_model = settings.OLLAMA_MODEL
        self.timeout = settings.OLLAMA_TIMEOUT_SECONDS
        self.groq_api_key = settings.GROQ_API_KEY
        self.groq_model = settings.GROQ_MODEL

    async def is_available(self) -> bool:
        """Checks if either free Groq Cloud API or local Ollama daemon is reachable."""
        if self.groq_api_key:
            return True
        try:
            async with httpx.AsyncClient(timeout=3.0) as client:
                res = await client.get(f"{self.ollama_base_url}/api/tags")
                return res.status_code == 200
        except Exception:
            return False

    async def generate(self, prompt: str, system: Optional[str] = None) -> Optional[str]:
        """Generates a response using Groq Cloud API if configured, otherwise local Ollama."""
        # 1. Try Free Groq Cloud LLM
        if self.groq_api_key:
            try:
                headers = {
                    "Authorization": f"Bearer {self.groq_api_key}",
                    "Content-Type": "application/json",
                }
                messages = []
                if system:
                    messages.append({"role": "system", "content": system})
                messages.append({"role": "user", "content": prompt})

                payload = {
                    "model": self.groq_model,
                    "messages": messages,
                    "temperature": 0.2,
                    "max_tokens": 1024,
                }
                async with httpx.AsyncClient(timeout=15.0) as client:
                    res = await client.post("https://api.groq.com/openai/v1/chat/completions", headers=headers, json=payload)
                    if res.status_code == 200:
                        data = res.json()
                        choices = data.get("choices", [])
                        if choices:
                            return choices[0].get("message", {}).get("content", "").strip()
                    logger.warning(f"Groq API returned status {res.status_code}: {res.text}")
            except Exception as e:
                logger.warning(f"Groq API call failed: {e}")

        # 2. Try Local Ollama LLM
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
        Returns a list of dicts with title, day, startHour, startMinute, endHour, endMinute, mode.
        """
        system = """You are an expert timetable parser. 
Convert the following messy OCR timetable text into a strict JSON array of class routines.
Each item in the JSON array must follow this schema:
{
  "title": "Subject name or Lecture name",
  "day": "Monday",
  "dayNumber": 1, // 1=Mon, 2=Tue, 3=Wed, 4=Thu, 5=Fri, 6=Sat, 7=Sun
  "startHour": 9, // 24-hour format (0-23)
  "startMinute": 0,
  "endHour": 10,
  "endMinute": 30,
  "mode": "SILENT"
}
Output ONLY the JSON array inside ```json and ``` code blocks. Do not add conversational text."""

        prompt = f"Timetable OCR content:\n{raw_ocr_text}"
        response = await self.generate(prompt=prompt, system=system)
        
        if not response:
            return []

        try:
            # Extract JSON block
            if "```json" in response:
                response = response.split("```json")[1].split("```")[0].strip()
            elif "```" in response:
                response = response.split("```")[1].split("```")[0].strip()
            
            data = json.loads(response)
            if isinstance(data, list):
                return data
        except Exception as e:
            logger.error(f"Failed to parse LLM timetable JSON: {e}")
            
        return []

    async def generate_with_image_context(self, prompt: str, image_description: str, ocr_text: str, system: Optional[str] = None) -> Optional[str]:
        """Generate a response with awareness of previously analyzed image content."""
        enhanced_system = (system or "") + f"""

You are SilentSync AI with image analysis capabilities.
The user previously uploaded an image. Here is what was found:

IMAGE DESCRIPTION: {image_description}

TEXT EXTRACTED (OCR): {ocr_text if ocr_text else "No readable text detected."}

Answer the user's follow-up question about this image accurately. 
If the information isn't visible in the description or OCR text, say so honestly.
Do NOT make up or hallucinate information that isn't in the image."""
        
        return await self.generate(prompt=prompt, system=enhanced_system)

llm_service = UnifiedFreeLlmService()
