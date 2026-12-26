import io
import logging
from typing import Tuple, Optional, Dict, Any, List
from PIL import Image, ImageOps, ImageFilter
import numpy as np
import cv2

from ..config import settings

logger = logging.getLogger(__name__)


class ImageService:
    """
    Handles image validation, OpenCV preprocessing, deskewing,
    contrast enhancement, table structure extraction, and Pillow operations.
    100% Free & Open-Source. Runs entirely offline.
    """

    def validate_image(self, image_bytes: bytes, filename: str = "") -> Tuple[bool, str]:
        """
        Validates an uploaded image for format and size limits.
        Returns (is_valid, error_message).
        """
        if len(image_bytes) > settings.MAX_IMAGE_SIZE_BYTES:
            size_mb = len(image_bytes) / (1024 * 1024)
            limit_mb = settings.MAX_IMAGE_SIZE_BYTES / (1024 * 1024)
            return False, f"Image too large ({size_mb:.1f} MB). Maximum allowed: {limit_mb:.0f} MB."

        if len(image_bytes) < 100:
            return False, "Image file is too small or empty."

        try:
            img = Image.open(io.BytesIO(image_bytes))
            img.verify()
            # Re-open after verify
            img = Image.open(io.BytesIO(image_bytes))
            fmt = img.format
            if fmt and fmt.upper() not in settings.SUPPORTED_IMAGE_FORMATS:
                return False, (
                    f"Unsupported image format: {fmt}. "
                    f"Supported formats: {', '.join(settings.SUPPORTED_IMAGE_FORMATS)}"
                )
        except Exception as e:
            logger.warning(f"Image validation failed: {e}")
            return False, f"Cannot open image file: {e}"

        return True, ""

    def resize_for_processing(self, image_bytes: bytes, max_dim: int = 0) -> bytes:
        """
        Resizes an image so its largest dimension does not exceed max_dim.
        Returns the resized image as PNG bytes.
        """
        if max_dim <= 0:
            max_dim = settings.MAX_IMAGE_DIMENSION

        try:
            img = Image.open(io.BytesIO(image_bytes))
            img = ImageOps.exif_transpose(img)  # Automatically handle orientation tags
            img = img.convert("RGB")

            w, h = img.size
            if w > max_dim or h > max_dim:
                ratio = min(max_dim / w, max_dim / h)
                new_w = int(w * ratio)
                new_h = int(h * ratio)
                img = img.resize((new_w, new_h), Image.LANCZOS)
                logger.info(f"Resized image from {w}x{h} to {new_w}x{new_h}")

            buf = io.BytesIO()
            img.save(buf, format="PNG")
            return buf.getvalue()
        except Exception as e:
            logger.warning(f"Image resize failed, returning original: {e}")
            return image_bytes

    def enhance_contrast_clahe(self, image_bytes: bytes) -> bytes:
        """
        Enhances contrast and removes uneven lighting using OpenCV CLAHE
        (Contrast Limited Adaptive Histogram Equalization).
        Excellent for camera photos of paper timetables and whiteboards.
        """
        try:
            nparr = np.frombuffer(image_bytes, np.uint8)
            img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
            if img is None:
                return image_bytes

            # Convert to LAB color space
            lab = cv2.cvtColor(img, cv2.COLOR_BGR2LAB)
            l_channel, a_channel, b_channel = cv2.split(lab)

            # Apply CLAHE to L-channel
            clahe = cv2.createCLAHE(clipLimit=2.0, tileGridSize=(8, 8))
            cl = clahe.apply(l_channel)

            # Merge channels and convert back to BGR
            enhanced_lab = cv2.merge((cl, a_channel, b_channel))
            enhanced_bgr = cv2.cvtColor(enhanced_lab, cv2.COLOR_LAB2BGR)

            success, encoded = cv2.imencode(".png", enhanced_bgr)
            if success:
                return encoded.tobytes()
        except Exception as e:
            logger.warning(f"CLAHE contrast enhancement failed: {e}")
        return image_bytes

    def deskew_image(self, image_bytes: bytes) -> bytes:
        """
        Detects text orientation angle in photos/scans and corrects skew angle up to ±45 degrees.
        """
        try:
            nparr = np.frombuffer(image_bytes, np.uint8)
            img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
            if img is None:
                return image_bytes

            gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
            # Threshold to get black text on white background or vice-versa
            thresh = cv2.threshold(gray, 0, 255, cv2.THRESH_BINARY_INV + cv2.THRESH_OTSU)[1]

            # Find all foreground pixels
            coords = np.column_stack(np.where(thresh > 0))
            if len(coords) < 100:
                return image_bytes

            angle = cv2.minAreaRect(coords)[-1]
            if angle < -45:
                angle = -(90 + angle)
            else:
                angle = -angle

            # Only rotate if skew is notable (> 0.5 degrees) and realistic (< 45 degrees)
            if 0.5 < abs(angle) < 45.0:
                (h, w) = img.shape[:2]
                center = (w // 2, h // 2)
                M = cv2.getRotationMatrix2D(center, angle, 1.0)
                rotated = cv2.warpAffine(img, M, (w, h), flags=cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE)
                success, encoded = cv2.imencode(".png", rotated)
                if success:
                    logger.info(f"Deskewed image by {angle:.2f} degrees")
                    return encoded.tobytes()
        except Exception as e:
            logger.warning(f"Deskew failed: {e}")
        return image_bytes

    def detect_table_grid_structure(self, image_bytes: bytes) -> Dict[str, Any]:
        """
        Uses OpenCV morphological operations to detect table grid lines and cells.
        Helps identify whether the image is a structured timetable matrix or freeform text.
        """
        try:
            nparr = np.frombuffer(image_bytes, np.uint8)
            img = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
            if img is None:
                return {"has_table": False, "cell_count": 0}

            gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
            thresh = cv2.adaptiveThreshold(
                gray, 255, cv2.ADAPTIVE_THRESH_GAUSSIAN_C, cv2.THRESH_BINARY_INV, 15, 2
            )

            # Detect horizontal lines
            h_kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (int(img.shape[1] / 30), 1))
            h_lines = cv2.morphologyEx(thresh, cv2.MORPH_OPEN, h_kernel)

            # Detect vertical lines
            v_kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (1, int(img.shape[0] / 30)))
            v_lines = cv2.morphologyEx(thresh, cv2.MORPH_OPEN, v_kernel)

            # Combine lines to get grid
            grid = cv2.add(h_lines, v_lines)
            contours, _ = cv2.findContours(grid, cv2.RETR_TREE, cv2.CHAIN_APPROX_SIMPLE)

            valid_cells = [c for c in contours if cv2.contourArea(c) > 500]
            has_table = len(valid_cells) >= 4

            return {
                "has_table": has_table,
                "cell_count": len(valid_cells),
                "horizontal_lines_detected": bool(cv2.countNonZero(h_lines) > 500),
                "vertical_lines_detected": bool(cv2.countNonZero(v_lines) > 500),
            }
        except Exception as e:
            logger.warning(f"Table grid detection error: {e}")
            return {"has_table": False, "cell_count": 0}

    def classify_image_type(self, image_bytes: bytes) -> str:
        """
        Classifies the image category:
        - "Smartphone Screenshot"
        - "Timetable / Class Schedule"
        - "Document / Syllabus"
        - "General Photo"
        """
        try:
            info = self.get_image_info(image_bytes)
            w, h = info["width"], info["height"]
            if w <= 0 or h <= 0:
                return "Image"

            aspect = max(w, h) / min(w, h)
            grid_info = self.detect_table_grid_structure(image_bytes)

            if grid_info.get("has_table", False):
                return "Timetable / Class Schedule"

            # Typical smartphone screen aspect ratios: 16:9 (1.77), 19.5:9 (2.16), 20:9 (2.22)
            if 1.70 <= aspect <= 2.35 and (w in [720, 1080, 1440, 1284, 1170] or h in [720, 1080, 1440, 1284, 1170]):
                return "Smartphone Screenshot"

            # Standard A4/Letter document aspect ratios: ~1.41
            if 1.25 <= aspect <= 1.55:
                return "Document / Syllabus"

            return "General Photo"
        except Exception:
            return "Image"

    def create_thumbnail(self, image_bytes: bytes, max_dim: int = 300) -> bytes:
        """Creates a compact thumbnail in PNG format."""
        try:
            img = Image.open(io.BytesIO(image_bytes))
            img = ImageOps.exif_transpose(img)
            img = img.convert("RGB")
            img.thumbnail((max_dim, max_dim), Image.LANCZOS)
            buf = io.BytesIO()
            img.save(buf, format="PNG")
            return buf.getvalue()
        except Exception:
            return image_bytes

    def get_image_info(self, image_bytes: bytes) -> dict:
        """Returns metadata about the image."""
        try:
            img = Image.open(io.BytesIO(image_bytes))
            return {
                "width": img.size[0],
                "height": img.size[1],
                "format": img.format or "UNKNOWN",
                "mode": img.mode,
                "size_bytes": len(image_bytes),
            }
        except Exception:
            return {
                "width": 0,
                "height": 0,
                "format": "UNKNOWN",
                "mode": "UNKNOWN",
                "size_bytes": len(image_bytes),
            }


image_service = ImageService()
