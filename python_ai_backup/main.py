import os
import uvicorn
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from .config import settings
from .api.chat import router as chat_router
from .api.timetable import router as timetable_router
from .api.image import router as image_router
from .services.llm_service import llm_service
from .services.vision_service import vision_service

app = FastAPI(
    title=settings.APP_NAME,
    version=settings.APP_VERSION,
    description="Completely free, open-source offline Python AI backend for Smart Phone Silencer app using Ollama (Llama 3.2, LLaVA), OpenCV, and Tesseract OCR.",
)

# Enable CORS for Flutter mobile, emulator, and web connections
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Register API routes
app.include_router(chat_router)
app.include_router(timetable_router)
app.include_router(image_router)

@app.get("/")
def root():
    return {
        "app": settings.APP_NAME,
        "version": settings.APP_VERSION,
        "status": "online",
        "docs": "/docs"
    }

@app.get("/health")
async def health_check():
    """System health check: verifies Ollama local LLM, LLaVA vision, and Tesseract OCR availability."""
    ollama_ok = await llm_service.is_available()
    vision_ok = await vision_service.is_vision_model_available()
    tesseract_exists = os.path.exists(settings.TESSERACT_CMD)
    
    return {
        "status": "healthy",
        "timezone": settings.TIMEZONE,
        "ollama": {
            "status": "connected" if ollama_ok else "offline_or_not_started",
            "model": settings.OLLAMA_MODEL,
            "url": settings.OLLAMA_BASE_URL,
        },
        "vision": {
            "status": "available" if vision_ok else "model_not_pulled_or_offline",
            "model": settings.OLLAMA_VISION_MODEL,
        },
        "ocr": {
            "tesseract_installed": tesseract_exists,
            "binary_path": settings.TESSERACT_CMD,
        },
        "engine": "Hybrid (Rule-Based NLP + Local Ollama Llama 3.2 + LLaVA Vision + Tesseract OCR)",
    }

if __name__ == "__main__":
    uvicorn.run(
        "python_ai.main:app",
        host=settings.HOST,
        port=settings.PORT,
        reload=settings.DEBUG,
    )
