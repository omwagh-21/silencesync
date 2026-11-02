import os
import logging
from typing import Optional, List, Dict, Any
from fastapi import APIRouter, UploadFile, File, Form, HTTPException, Depends
from pydantic import BaseModel

from ..config import settings
from ..models.chat_models import ChatRequest, ChatResponse, ActionPayload
from ..models.schedule_models import TimeScheduleDto
from ..services.image_service import image_service
from ..services.ocr_service import OcrService
from ..services.vision_service import vision_service
from ..services.timetable_service import timetable_service
from ..services.conversation_service import conversation_service
from ..services.intent_service import intent_service
from ..services.llm_service import llm_service

logger = logging.getLogger(__name__)
router = APIRouter(prefix="", tags=["Image & Vision"])

# Singleton OCR service
_ocr_service = OcrService()

class VisionAnalysisResponse(BaseModel):
    success: bool
    message: str
    description: str
    ocrText: str
    schedules: List[Dict[str, Any]] = []
    metadata: Dict[str, Any] = {}
    visionModelUsed: Optional[str] = None
    visionModelAvailable: bool = False

@router.post("/chat/image", response_model=ChatResponse)
async def chat_image_endpoint(
    file: UploadFile = File(...),
    message: str = Form(""),
    userId: str = Form("default_user"),
    sessionId: str = Form("default_session"),
):
    """
    Multimodal image chat endpoint.
    Accepts an uploaded image file, runs local Tesseract OCR + local Ollama LLaVA vision,
    maintains conversational memory, detects routines, and responds intelligently.
    """
    if not file.content_type or not file.content_type.startswith("image/"):
        raise HTTPException(
            status_code=400,
            detail="Uploaded file must be a valid image (JPEG, PNG, WEBP, etc.)."
        )

    try:
        image_bytes = await file.read()
        if len(image_bytes) == 0:
            raise HTTPException(status_code=400, detail="Uploaded image is empty.")

        # 1. Validate image
        is_valid, err_msg = image_service.validate_image(image_bytes, file.filename or "")
        if not is_valid:
            raise HTTPException(status_code=400, detail=err_msg)

        # 2. Resize for processing if needed
        processed_bytes = image_service.resize_for_processing(image_bytes)

        # 3. Extract OCR text locally via Tesseract + OpenCV
        ocr_text = ""
        try:
            ocr_text = _ocr_service.extract_text(processed_bytes)
        except Exception as ocr_err:
            logger.warning("Local OCR extraction failed: %s", ocr_err)
            # Fallback to timetable_service extraction
            try:
                ocr_text = timetable_service.extract_ocr_text(processed_bytes)
            except Exception:
                ocr_text = ""

        # 4. Multimodal Vision via local Ollama LLaVA
        has_vision = await vision_service.is_vision_model_available()
        image_description = ""
        if has_vision:
            try:
                if message.strip():
                    image_description = await vision_service.ask_about_image(
                        processed_bytes,
                        question=message.strip(),
                    )
                else:
                    image_description = await vision_service.describe_image(processed_bytes)
            except Exception as vision_err:
                logger.warning("Vision model inference failed: %s", vision_err)
                image_description = ""

        # Fallback if vision returned empty but OCR has text
        if not image_description and ocr_text:
            image_description = "The image contains text captured via local OCR."

        # 5. Detect and extract schedule routines if present
        schedules_list: List[Dict[str, Any]] = []
        combined_text = f"{ocr_text}\n{image_description}".lower()
        is_schedule_candidate = any(
            kw in combined_text
            for kw in [
                "timetable", "schedule", "routine", "lecture", "class", "monday",
                "tuesday", "wednesday", "thursday", "friday", "saturday", "period",
                "batch", "subject", "am", "pm", ":00", ":30"
            ]
        )

        if is_schedule_candidate:
            try:
                timetable_analysis = await timetable_service.analyze_timetable(processed_bytes)
                if timetable_analysis.success and timetable_analysis.schedules:
                    for s in timetable_analysis.schedules:
                        schedules_list.append(s.model_dump() if hasattr(s, "model_dump") else s.dict())
            except Exception as tt_err:
                logger.warning("Timetable analysis on uploaded image failed: %s", tt_err)

        # 6. Process image chat via IntentService with conversational memory
        response = await intent_service.process_image_chat(
            user_id=userId,
            session_id=sessionId,
            message=message.strip(),
            image_description=image_description,
            ocr_text=ocr_text,
            schedules=schedules_list,
        )

        # Also store raw image bytes in session for follow-ups
        session = conversation_service.get_or_create_session(userId, sessionId)
        session.set_image_context(processed_bytes, image_description, ocr_text, schedules_list)

        return response

    except HTTPException:
        raise
    except Exception as e:
        logger.exception("Failed to process image chat: %s", e)
        raise HTTPException(status_code=500, detail=f"Image processing failed: {str(e)}")


@router.post("/chat/image/followup", response_model=ChatResponse)
async def chat_image_followup_endpoint(request: ChatRequest):
    """
    Follow-up conversational endpoint for questions about the most recently uploaded image.
    Uses cached image description, OCR text, and detected schedules.
    """
    session = conversation_service.get_or_create_session(request.userId, request.sessionId)
    user_text = request.message.strip().lower()

    # If session has no image context, redirect to normal chat
    if not session.has_image_context():
        return await intent_service.process_chat(request)

    img_ctx = session.image_context or {}
    image_desc = img_ctx.get("description", "")
    ocr_text = img_ctx.get("ocr_text", "")
    schedules = img_ctx.get("schedules", [])

    # Handle confirmation to apply schedules
    is_confirm = user_text in [
        "confirm", "yes", "save", "apply", "add", "add schedules", "save schedules", "ok", "sure", "proceed"
    ] or request.isConfirmed

    if is_confirm and schedules:
        bot_reply = f"✅ Added {len(schedules)} silent schedule routine(s) from your timetable to SilentSync!"
        session.add_message("user", request.message)
        session.add_message("bot", bot_reply)
        return ChatResponse(
            botResponse=bot_reply,
            intent="timetable_confirmed",
            extractedEntities={"count": len(schedules)},
            missingInformation=[],
            confirmationRequired=False,
            action=ActionPayload(
                type="create_multiple_schedules",
                data={"schedules": schedules}
            ),
            structuredJson={"schedules": schedules}
        )

    # If user asks a visual question and raw image is still available, query Ollama LLaVA directly
    has_vision = await vision_service.is_vision_model_available()
    if has_vision and session.image_bytes and len(session.image_bytes) > 0:
        try:
            answer = await vision_service.ask_about_image(session.image_bytes, request.message)
            if answer:
                session.add_message("user", request.message)
                session.add_message("bot", answer)
                return ChatResponse(
                    botResponse=answer,
                    intent="image_qa",
                    extractedEntities={},
                    missingInformation=[],
                    confirmationRequired=False,
                    action=None,
                    structuredJson={"source": "ollama_vision"}
                )
        except Exception as e:
            logger.warning("Follow-up vision QA failed, falling back to LLM context: %s", e)

    # Fallback to LLM with stored OCR text and image description
    llm_reply = await llm_service.generate_with_image_context(
        prompt=request.message,
        image_description=image_desc,
        ocr_text=ocr_text
    )

    if not llm_reply:
        llm_reply = (
            f"Based on your previously uploaded image:\n"
            f"• **Visual Notes**: {image_desc[:200] if image_desc else 'None'}\n"
            f"• **Extracted Text**: {ocr_text[:200] if ocr_text else 'None'}\n\n"
            f"Could you clarify your question?"
        )

    session.add_message("user", request.message)
    session.add_message("bot", llm_reply)
    return ChatResponse(
        botResponse=llm_reply,
        intent="image_followup",
        extractedEntities={},
        missingInformation=[],
        confirmationRequired=False,
        action=None
    )


@router.post("/vision/analyze", response_model=VisionAnalysisResponse)
async def analyze_vision_endpoint(
    file: UploadFile = File(...),
    prompt: Optional[str] = Form(None),
):
    """
    Direct technical analysis endpoint: returns OCR text, LLaVA vision description,
    metadata, and candidate schedules in one comprehensive payload.
    """
    if not file.content_type or not file.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="Uploaded file must be a valid image.")

    try:
        raw_bytes = await file.read()
        is_valid, err = image_service.validate_image(raw_bytes, file.filename or "")
        if not is_valid:
            raise HTTPException(status_code=400, detail=err)

        metadata = image_service.get_image_info(raw_bytes)
        processed_bytes = image_service.resize_for_processing(raw_bytes)

        # Run OCR
        ocr_text = ""
        try:
            ocr_text = _ocr_service.extract_text(processed_bytes)
        except Exception:
            ocr_text = timetable_service.extract_ocr_text(processed_bytes)

        # Run Vision
        has_vision = await vision_service.is_vision_model_available()
        description = ""
        if has_vision:
            if prompt and prompt.strip():
                description = await vision_service.ask_about_image(processed_bytes, prompt.strip())
            else:
                description = await vision_service.describe_image(processed_bytes)

        # Detect schedules
        schedules: List[Dict[str, Any]] = []
        try:
            tt_result = await timetable_service.analyze_timetable(processed_bytes)
            if tt_result.success:
                schedules = [
                    s.model_dump() if hasattr(s, "model_dump") else s.dict()
                    for s in tt_result.schedules
                ]
        except Exception as e:
            logger.warning("Timetable extraction during vision/analyze failed: %s", e)

        return VisionAnalysisResponse(
            success=True,
            message="Image analyzed successfully.",
            description=description,
            ocrText=ocr_text,
            schedules=schedules,
            metadata=metadata,
            visionModelUsed=settings.OLLAMA_VISION_MODEL if has_vision else None,
            visionModelAvailable=has_vision,
        )
    except HTTPException:
        raise
    except Exception as e:
        logger.exception("Vision analysis error: %s", e)
        raise HTTPException(status_code=500, detail=f"Analysis failed: {str(e)}")


@router.get("/vision/status")
async def vision_status_endpoint():
    """Returns local AI vision engine status, model availability, and OCR status."""
    has_vision = await vision_service.is_vision_model_available()
    tesseract_exists = os.path.exists(settings.TESSERACT_CMD)

    return {
        "status": "online",
        "vision": {
            "model": settings.OLLAMA_VISION_MODEL,
            "available": has_vision,
            "ollama_url": settings.OLLAMA_BASE_URL,
            "timeout_seconds": settings.OLLAMA_VISION_TIMEOUT_SECONDS,
        },
        "ocr": {
            "tesseract_cmd": settings.TESSERACT_CMD,
            "tesseract_installed": tesseract_exists,
            "engine": "Tesseract OCR + OpenCV Preprocessing",
        },
        "limits": {
            "max_image_size_mb": settings.MAX_IMAGE_SIZE_BYTES / (1024 * 1024),
            "max_dimension_px": settings.MAX_IMAGE_DIMENSION,
            "supported_formats": settings.SUPPORTED_IMAGE_FORMATS,
        },
    }

