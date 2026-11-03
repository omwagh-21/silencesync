import os
import shutil
from typing import Optional, List
from pydantic_settings import BaseSettings

class Settings(BaseSettings):
    """
    Configuration for 100% Free & Open-Source Offline Python AI Backend.
    Uses purely local Ollama (Llama 3.2 + LLaVA), local Tesseract OCR,
    OpenCV, and Pillow. Zero cloud transmissions or paid APIs.
    """
    APP_NAME: str = "SilentSync Offline Python AI Backend"
    APP_VERSION: str = "2.0.0"
    DEBUG: bool = True

    # Server network binding
    HOST: str = "0.0.0.0"
    PORT: int = 8000

    # Timezone settings (IST by default as per application requirements)
    TIMEZONE: str = "Asia/Kolkata"

    # Ollama Local LLM settings (100% Free, local open-source LLM for text)
    OLLAMA_BASE_URL: str = os.getenv("OLLAMA_BASE_URL", "http://localhost:11434")
    OLLAMA_MODEL: str = os.getenv("OLLAMA_MODEL", "llama3.2:3b")
    OLLAMA_TIMEOUT_SECONDS: float = 30.0

    # Ollama Local Vision settings (100% Free, local open-source Vision LLM for images)
    OLLAMA_VISION_MODEL: str = os.getenv("OLLAMA_VISION_MODEL", "llava:7b")
    OLLAMA_VISION_TIMEOUT_SECONDS: float = 120.0

    # Supported vision model fallback candidates (scanned automatically in local Ollama daemon)
    VISION_MODEL_CANDIDATES: List[str] = [
        "llava:7b",
        "llava:latest",
        "llava:13b",
        "bakllava:latest",
        "bakllava",
        "llama3.2-vision:11b",
        "llama3.2-vision",
        "moondream:latest",
        "moondream",
    ]

    # Image processing limits (OpenCV & Pillow)
    MAX_IMAGE_SIZE_BYTES: int = 25 * 1024 * 1024  # 25 MB
    MAX_IMAGE_DIMENSION: int = 2048
    SUPPORTED_IMAGE_FORMATS: List[str] = ["JPEG", "JPG", "PNG", "WEBP", "BMP", "TIFF"]

    # Tesseract OCR path (auto-detect on system PATH, Ubuntu/Mac paths, or standard Windows path)
    TESSERACT_CMD: str = os.getenv(
        "TESSERACT_CMD",
        shutil.which("tesseract")
        or (r"C:\Program Files\Tesseract-OCR\tesseract.exe" if os.path.exists(r"C:\Program Files\Tesseract-OCR\tesseract.exe") else "tesseract")
    )

    # Multi-turn conversation session expiration in minutes
    SESSION_TIMEOUT_MINUTES: int = 60

    class Config:
        env_file = ".env"
        extra = "ignore"

settings = Settings()
