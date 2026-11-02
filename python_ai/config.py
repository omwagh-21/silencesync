import os
import shutil
from typing import Optional, List
from pydantic_settings import BaseSettings

class Settings(BaseSettings):
    APP_NAME: str = "SilentSync Python AI Backend"
    APP_VERSION: str = "1.0.0"
    DEBUG: bool = True
    
    # Server network binding
    HOST: str = "0.0.0.0"
    PORT: int = 8000
    
    # Timezone settings (IST by default as per requirements)
    TIMEZONE: str = "Asia/Kolkata"
    
    # Ollama settings (100% Free, local open-source LLM)
    OLLAMA_BASE_URL: str = os.getenv("OLLAMA_BASE_URL", "http://localhost:11434")
    OLLAMA_MODEL: str = os.getenv("OLLAMA_MODEL", "llama3.2:3b")
    OLLAMA_TIMEOUT_SECONDS: float = 30.0

    # Ollama Vision settings (100% Free, local open-source Vision LLM)
    OLLAMA_VISION_MODEL: str = os.getenv("OLLAMA_VISION_MODEL", "llava:7b")
    OLLAMA_VISION_TIMEOUT_SECONDS: float = 120.0

    # Image processing limits
    MAX_IMAGE_SIZE_BYTES: int = 20 * 1024 * 1024  # 20 MB
    MAX_IMAGE_DIMENSION: int = 2048
    SUPPORTED_IMAGE_FORMATS: List[str] = ["JPEG", "JPG", "PNG", "WEBP", "BMP", "TIFF"]

    # Free Cloud LLM (Groq Free Tier: 14,400 free requests/day, zero PC install)
    GROQ_API_KEY: Optional[str] = os.getenv("GROQ_API_KEY", None)
    GROQ_MODEL: str = os.getenv("GROQ_MODEL", "llama-3.3-70b-versatile")
    
    # Tesseract OCR path (auto-detect or Windows standard path)
    TESSERACT_CMD: str = os.getenv(
        "TESSERACT_CMD",
        shutil.which("tesseract") or r"C:\Program Files\Tesseract-OCR\tesseract.exe"
    )
    
    # Conversation session expiration in minutes
    SESSION_TIMEOUT_MINUTES: int = 60

    class Config:
        env_file = ".env"
        extra = "ignore"

settings = Settings()
