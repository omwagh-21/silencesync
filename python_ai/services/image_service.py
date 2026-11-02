import io
import logging
from typing import Tuple, Optional
from PIL import Image
import numpy as np

from ..config import settings

logger = logging.getLogger(__name__)


class ImageService:
    """Handles image validation, resizing, and format conversion for the processing pipeline."""

    def validate_image(self, image_bytes: bytes, filename: str = "") -> Tuple[bool, str]:
        """
        Validates an uploaded image for format and size.
        Returns (is_valid, error_message).
        """
        # Check file size
        if len(image_bytes) > settings.MAX_IMAGE_SIZE_BYTES:
            size_mb = len(image_bytes) / (1024 * 1024)
            limit_mb = settings.MAX_IMAGE_SIZE_BYTES / (1024 * 1024)
            return False, f"Image too large ({size_mb:.1f} MB). Maximum allowed: {limit_mb:.0f} MB."

        if len(image_bytes) < 100:
            return False, "Image file is too small or empty."

        # Check format by opening with PIL
        try:
            img = Image.open(io.BytesIO(image_bytes))
            img.verify()  # Verify it's a valid image
            # Re-open after verify (verify closes the file)
            img = Image.open(io.BytesIO(image_bytes))
            fmt = img.format
            if fmt and fmt.upper() not in settings.SUPPORTED_IMAGE_FORMATS:
                return False, (
                    f"Unsupported image format: {fmt}. "
                    f"Supported: {', '.join(settings.SUPPORTED_IMAGE_FORMATS)}"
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
            img = img.convert("RGB")  # Normalize to RGB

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

    def get_image_info(self, image_bytes: bytes) -> dict:
        """Returns basic metadata about an image."""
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
