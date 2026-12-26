import io
import re
import os
import logging
from typing import List, Dict, Any, Optional
import numpy as np
from PIL import Image
import pytesseract
import cv2

from ..config import settings
from ..models.schedule_models import TimeScheduleDto, TimetableAnalysisResponse
from ..services.llm_service import llm_service
from ..utils.date_time_parser import parse_time_tokens

logger = logging.getLogger(__name__)

# Configure Tesseract binary path
if os.path.exists(settings.TESSERACT_CMD):
    pytesseract.pytesseract.tesseract_cmd = settings.TESSERACT_CMD

class TimetableService:
    def __init__(self):
        pass

    def preprocess_image(self, image_bytes: bytes) -> np.ndarray:
        """
        Enhances image for OCR:
        1. Decodes to OpenCV BGR
        2. Converts to Grayscale
        3. Denoises using Gaussian blur
        4. Applies adaptive / Otsu thresholding for crisp text
        """
        nparr = np.frombuffer(image_bytes, np.uint8)
        img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
        if img is None:
            # Fallback using PIL
            pil_img = Image.open(io.BytesIO(image_bytes)).convert("RGB")
            img = cv2.cvtColor(np.array(pil_img), cv2.COLOR_RGB2BGR)

        # Grayscale
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)

        # Rescale if image is too small (improves OCR accuracy dramatically)
        h, w = gray.shape
        if w < 1000:
            scale = 1000 / w
            gray = cv2.resize(gray, None, fx=scale, fy=scale, interpolation=cv2.INTER_CUBIC)

        # Denoise
        blurred = cv2.GaussianBlur(gray, (3, 3), 0)

        # Otsu thresholding
        _, thresh = cv2.threshold(blurred, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)

        return thresh

    def extract_ocr_text(self, image_bytes: bytes) -> str:
        """Runs Tesseract OCR on preprocessed image."""
        try:
            processed_img = self.preprocess_image(image_bytes)
            # PSM 6 = Assume a single uniform block of text
            custom_config = r'--oem 3 --psm 6'
            text = pytesseract.image_to_string(processed_img, config=custom_config)
            if not text.strip():
                # Retry with PSM 4 (single column of text of variable sizes)
                text = pytesseract.image_to_string(processed_img, config=r'--oem 3 --psm 4')
            return text.strip()
        except Exception as e:
            logger.error(f"Tesseract OCR failed: {e}")
            # Try plain PIL fallback
            try:
                pil_img = Image.open(io.BytesIO(image_bytes))
                return pytesseract.image_to_string(pil_img).strip()
            except Exception as e2:
                logger.error(f"Fallback PIL OCR also failed: {e2}")
                return ""

    def parse_schedules_rule_based(self, raw_text: str) -> List[TimeScheduleDto]:
        """
        Deterministic parser for lines formatted like:
        'Monday: Math 09:00 - 10:30, Physics 11:00 - 12:30'
        or table rows containing day and time intervals.
        """
        results: List[TimeScheduleDto] = []
        lines = raw_text.splitlines()

        day_names = {
            "mon": 1, "tue": 2, "wed": 3, "thu": 4, "fri": 5, "sat": 6, "sun": 7,
            "monday": 1, "tuesday": 2, "wednesday": 3, "thursday": 4,
            "friday": 5, "saturday": 6, "sunday": 7
        }

        current_day = 1
        for line in lines:
            trimmed = line.strip()
            if not trimmed:
                continue

            lower_line = trimmed.lower()
            # Detect day header
            for name, day_num in day_names.items():
                if name in lower_line.split() or lower_line.startswith(name):
                    current_day = day_num
                    break

            # Find time patterns e.g. 09:00 - 10:30 or 9:00 to 11:00 AM
            time_matches = list(re.finditer(
                r'(\d{1,2}(?::\d{2})?)\s*(am|pm)?\s*(?:-|–|to)\s*(\d{1,2}(?::\d{2})?)\s*(am|pm)?',
                trimmed,
                re.IGNORECASE
            ))

            for match in time_matches:
                t1, p1, t2, p2 = match.groups()
                start_h, start_m = parse_time_tokens(t1, p1)
                end_h, end_m = parse_time_tokens(t2, p2)

                # Clean title by removing time strings and day names
                title_clean = trimmed
                for d in day_names.keys():
                    title_clean = re.sub(r'\b' + d + r'\b', '', title_clean, flags=re.IGNORECASE)
                title_clean = re.sub(r'(\d{1,2}(?::\d{2})?)\s*(am|pm)?\s*(?:-|–|to)\s*(\d{1,2}(?::\d{2})?)\s*(am|pm)?', '', title_clean, flags=re.IGNORECASE)
                title_clean = re.sub(r'[:|,\-_]', ' ', title_clean).strip()
                if not title_clean or len(title_clean) < 2:
                    title_clean = "Class Lecture"

                results.append(TimeScheduleDto(
                    title=title_clean.title()[:30],
                    startHour=start_h,
                    startMinute=start_m,
                    endHour=end_h,
                    endMinute=end_m,
                    repeatDays=[current_day],
                    mode="SILENT",
                    isEnabled=True
                ))

        return results

    async def analyze_timetable(self, image_bytes: bytes) -> TimetableAnalysisResponse:
        """Full pipeline: Image -> OpenCV preprocessing -> Tesseract OCR -> LLM/Rule parsing."""
        raw_text = self.extract_ocr_text(image_bytes)
        if not raw_text:
            return TimetableAnalysisResponse(
                success=False,
                message="Could not detect readable text from image. Please ensure the timetable image is clear and well-lit.",
                rawText="",
                schedules=[],
                confidenceScore=0.0
            )

        # 1. First attempt: Ask local Ollama LLM to structure OCR text
        schedules: List[TimeScheduleDto] = []
        if await llm_service.is_available():
            llm_results = await llm_service.interpret_timetable_ocr(raw_text)
            for item in llm_results:
                try:
                    schedules.append(TimeScheduleDto(
                        title=item.get("title", "Lecture"),
                        startHour=int(item.get("startHour", 9)),
                        startMinute=int(item.get("startMinute", 0)),
                        endHour=int(item.get("endHour", 10)),
                        endMinute=int(item.get("endMinute", 0)),
                        repeatDays=[int(item.get("dayNumber", 1))],
                        mode=item.get("mode", "SILENT").upper(),
                        isEnabled=True
                    ))
                except Exception as e:
                    logger.warning(f"Error converting LLM item to schedule: {e}")

        # 2. Fallback to deterministic regex parser if LLM produced empty list
        if not schedules:
            schedules = self.parse_schedules_rule_based(raw_text)

        success = len(schedules) > 0
        message = (
            f"Successfully detected {len(schedules)} class routines from timetable!"
            if success
            else "Extracted text, but could not identify class intervals. Please review extracted text."
        )

        return TimetableAnalysisResponse(
            success=success,
            message=message,
            rawText=raw_text,
            schedules=schedules,
            confidenceScore=0.92 if success else 0.4
        )

timetable_service = TimetableService()
