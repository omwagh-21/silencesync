"""
OCR service for SilenceSync — extracts text from images using Tesseract
with OpenCV-based preprocessing for improved accuracy.

100% free, local, open-source. No cloud AI services.
"""

import io
import logging
from typing import Any, Dict, List, Optional

import cv2
import numpy as np
import pytesseract
from PIL import Image

from ..config import settings

logger = logging.getLogger(__name__)


class OcrService:
    """
    Handles text extraction from images with intelligent preprocessing.
    Uses OpenCV for image enhancement and pytesseract for OCR.
    """

    # Page-segmentation modes to attempt (in priority order):
    #   PSM 6 — Assume a single uniform block of text
    #   PSM 4 — Assume a single column of text of variable sizes
    #   PSM 3 — Fully automatic page segmentation (default)
    _PSM_MODES = [6, 4, 3]

    def __init__(self, tesseract_cmd: Optional[str] = None):
        cmd = tesseract_cmd or settings.TESSERACT_CMD
        if cmd:
            pytesseract.pytesseract.tesseract_cmd = cmd
        logger.info("OcrService initialised — tesseract_cmd=%s", cmd)

    # ── Image decoding helpers ───────────────────────────────────────

    @staticmethod
    def _bytes_to_cv2(image_bytes: bytes) -> np.ndarray:
        """Decode raw bytes into an OpenCV BGR ndarray."""
        arr = np.frombuffer(image_bytes, dtype=np.uint8)
        img = cv2.imdecode(arr, cv2.IMREAD_COLOR)
        if img is None:
            raise ValueError("Failed to decode image bytes with OpenCV")
        return img

    @staticmethod
    def _bytes_to_pil(image_bytes: bytes) -> Image.Image:
        """Decode raw bytes into a Pillow Image."""
        return Image.open(io.BytesIO(image_bytes))

    @staticmethod
    def _cv2_to_pil(img: np.ndarray) -> Image.Image:
        """Convert an OpenCV BGR/grayscale ndarray to a Pillow Image."""
        if len(img.shape) == 2:
            # Grayscale
            return Image.fromarray(img)
        return Image.fromarray(cv2.cvtColor(img, cv2.COLOR_BGR2RGB))

    # ── Preprocessing pipeline ───────────────────────────────────────

    def preprocess_for_ocr(self, image_bytes: bytes) -> np.ndarray:
        """
        Full preprocessing pipeline optimised for OCR quality.

        Steps:
          1. Decode raw bytes → OpenCV image
          2. Convert to grayscale
          3. Resize small images so text is large enough for Tesseract
          4. Denoise with non-local means
          5. Adaptive threshold → binary image
        """
        img = self._bytes_to_cv2(image_bytes)
        logger.debug("preprocess_for_ocr — input shape=%s", img.shape)

        # 1. Grayscale
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)

        # 2. Resize if the shorter side is below 800px
        h, w = gray.shape[:2]
        min_dim = min(h, w)
        if min_dim < 800:
            scale = 800.0 / min_dim
            new_w, new_h = int(w * scale), int(h * scale)
            gray = cv2.resize(gray, (new_w, new_h), interpolation=cv2.INTER_CUBIC)
            logger.debug("Resized from (%d,%d) to (%d,%d)", w, h, new_w, new_h)

        # 3. Denoise
        denoised = cv2.fastNlMeansDenoising(gray, h=10)

        # 4. Adaptive thresholding
        binary = cv2.adaptiveThreshold(
            denoised,
            maxValue=255,
            adaptiveMethod=cv2.ADAPTIVE_THRESH_GAUSSIAN_C,
            thresholdType=cv2.THRESH_BINARY,
            blockSize=15,
            C=8,
        )

        logger.debug("preprocess_for_ocr — output shape=%s", binary.shape)
        return binary

    # ── Confidence scoring ───────────────────────────────────────────

    @staticmethod
    def _compute_confidence(data: Dict[str, Any]) -> float:
        """
        Compute average word-level confidence from ``image_to_data`` output.
        Only considers entries with a numeric confidence ≥ 0.
        """
        confidences = [
            int(c)
            for c in data.get("conf", [])
            if str(c).lstrip("-").isdigit() and int(c) >= 0
        ]
        if not confidences:
            return 0.0
        return round(sum(confidences) / len(confidences), 2)

    # ── Core OCR with PSM fallback ───────────────────────────────────

    def _ocr_with_fallback(
        self, pil_img: Image.Image, lang: str = "eng"
    ) -> Dict[str, Any]:
        """
        Attempt OCR with multiple PSM modes and return the best result
        (highest average confidence).
        """
        best: Optional[Dict[str, Any]] = None
        best_conf = -1.0

        for psm in self._PSM_MODES:
            config = f"--psm {psm}"
            try:
                data = pytesseract.image_to_data(
                    pil_img,
                    lang=lang,
                    config=config,
                    output_type=pytesseract.Output.DICT,
                )
                text = pytesseract.image_to_string(
                    pil_img, lang=lang, config=config
                ).strip()
                conf = self._compute_confidence(data)

                logger.debug("PSM %d — confidence=%.1f, chars=%d", psm, conf, len(text))

                if conf > best_conf:
                    best_conf = conf
                    best = {
                        "text": text,
                        "confidence": conf,
                        "language": lang,
                        "psm": psm,
                        "data": data,
                    }
            except pytesseract.TesseractError as exc:
                logger.warning("Tesseract PSM %d failed: %s", psm, exc)
                continue

        if best is None:
            logger.error("All PSM modes failed for OCR")
            return {
                "text": "",
                "confidence": 0.0,
                "language": lang,
                "psm": None,
                "data": {},
            }
        return best

    # ── Public API ───────────────────────────────────────────────────

    def extract_text(self, image_bytes: bytes) -> Dict[str, Any]:
        """
        Extract text from an image with preprocessing and PSM fallback.

        Returns::

            {
                "text": "...",
                "confidence": 87.5,
                "language": "eng"
            }
        """
        logger.info("extract_text — image=%d bytes", len(image_bytes))

        preprocessed = self.preprocess_for_ocr(image_bytes)
        pil_img = self._cv2_to_pil(preprocessed)

        result = self._ocr_with_fallback(pil_img)
        return {
            "text": result["text"],
            "confidence": result["confidence"],
            "language": result["language"],
        }

    def extract_text_string(self, image_bytes: bytes) -> str:
        """Extract clean text string from image bytes."""
        res = self.extract_text(image_bytes)
        return res.get("text", "").strip() if isinstance(res, dict) else str(res).strip()

    def extract_text_with_layout(self, image_bytes: bytes) -> Dict[str, Any]:
        """
        Extract text together with bounding-box layout data for each word.

        Returns::

            {
                "text": "...",
                "confidence": 87.5,
                "language": "eng",
                "words": [
                    {
                        "text": "Math",
                        "left": 100,
                        "top": 50,
                        "width": 80,
                        "height": 20,
                        "conf": 92,
                        "block_num": 1,
                        "line_num": 1,
                        "word_num": 1,
                    },
                    ...
                ]
            }
        """
        logger.info("extract_text_with_layout — image=%d bytes", len(image_bytes))

        preprocessed = self.preprocess_for_ocr(image_bytes)
        pil_img = self._cv2_to_pil(preprocessed)

        result = self._ocr_with_fallback(pil_img)
        data = result.get("data", {})

        # Build per-word bounding-box records
        words: List[Dict[str, Any]] = []
        n_entries = len(data.get("text", []))
        for i in range(n_entries):
            word_text = str(data["text"][i]).strip()
            if not word_text:
                continue
            conf_val = int(data["conf"][i]) if str(data["conf"][i]).lstrip("-").isdigit() else -1
            if conf_val < 0:
                continue
            words.append(
                {
                    "text": word_text,
                    "left": int(data["left"][i]),
                    "top": int(data["top"][i]),
                    "width": int(data["width"][i]),
                    "height": int(data["height"][i]),
                    "conf": conf_val,
                    "block_num": int(data["block_num"][i]),
                    "line_num": int(data["line_num"][i]),
                    "word_num": int(data["word_num"][i]),
                }
            )

        logger.info("extract_text_with_layout — found %d words", len(words))
        return {
            "text": result["text"],
            "confidence": result["confidence"],
            "language": result["language"],
            "words": words,
        }

    def detect_table_structure(self, image_bytes: bytes) -> List[Dict[str, Any]]:
        """
        Detect table / grid structures in the image using morphological
        operations and contour detection.

        Returns a list of detected table regions::

            [
                {
                    "x": 10, "y": 20,
                    "width": 600, "height": 400,
                    "rows_estimated": 7,
                    "cols_estimated": 5,
                },
                ...
            ]
        """
        logger.info("detect_table_structure — image=%d bytes", len(image_bytes))

        img = self._bytes_to_cv2(image_bytes)
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)

        # Binary inverse threshold
        _, binary = cv2.threshold(gray, 200, 255, cv2.THRESH_BINARY_INV)

        # ── Detect horizontal lines ──────────────────────────────────
        h_kernel_len = max(gray.shape[1] // 30, 15)
        h_kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (h_kernel_len, 1))
        h_lines = cv2.morphologyEx(binary, cv2.MORPH_OPEN, h_kernel, iterations=2)

        # ── Detect vertical lines ────────────────────────────────────
        v_kernel_len = max(gray.shape[0] // 30, 15)
        v_kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (1, v_kernel_len))
        v_lines = cv2.morphologyEx(binary, cv2.MORPH_OPEN, v_kernel, iterations=2)

        # Combine horizontal + vertical line masks
        grid_mask = cv2.add(h_lines, v_lines)

        # Dilate to close small gaps
        dilate_kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (3, 3))
        grid_mask = cv2.dilate(grid_mask, dilate_kernel, iterations=2)

        # Find contours of table regions
        contours, _ = cv2.findContours(
            grid_mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE
        )

        img_area = gray.shape[0] * gray.shape[1]
        min_table_area = img_area * 0.02  # ignore tiny regions

        tables: List[Dict[str, Any]] = []
        for cnt in contours:
            x, y, w, h = cv2.boundingRect(cnt)
            area = w * h
            if area < min_table_area:
                continue

            # Estimate rows / cols by counting lines within the bounding box
            roi_h = h_lines[y : y + h, x : x + w]
            roi_v = v_lines[y : y + h, x : x + w]

            h_contours, _ = cv2.findContours(
                roi_h, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE
            )
            v_contours, _ = cv2.findContours(
                roi_v, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE
            )

            rows_est = max(len(h_contours) - 1, 1)
            cols_est = max(len(v_contours) - 1, 1)

            tables.append(
                {
                    "x": int(x),
                    "y": int(y),
                    "width": int(w),
                    "height": int(h),
                    "rows_estimated": rows_est,
                    "cols_estimated": cols_est,
                }
            )

        # Sort by area descending (largest table first)
        tables.sort(key=lambda t: t["width"] * t["height"], reverse=True)

        logger.info("detect_table_structure — found %d table region(s)", len(tables))
        return tables


# ── Singleton instance ───────────────────────────────────────────────
ocr_service = OcrService()
