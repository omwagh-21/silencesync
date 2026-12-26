from fastapi import APIRouter, UploadFile, File, HTTPException
from ..models.schedule_models import TimetableAnalysisResponse
from ..services.timetable_service import timetable_service

router = APIRouter(prefix="", tags=["Timetable"])

@router.post("/analyze-timetable", response_model=TimetableAnalysisResponse)
async def analyze_timetable_endpoint(file: UploadFile = File(...)):
    """
    Image AI endpoint for extracting schedules from timetable photos and documents.
    Uses OpenCV preprocessing, Tesseract OCR, and local Ollama LLM for structured routine extraction.
    """
    if not file.content_type or not file.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="Uploaded file must be a valid image (PNG, JPEG, etc.).")

    try:
        image_bytes = await file.read()
        if len(image_bytes) == 0:
            raise HTTPException(status_code=400, detail="Uploaded file is empty.")
            
        result = await timetable_service.analyze_timetable(image_bytes)
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Timetable analysis failed: {str(e)}")
