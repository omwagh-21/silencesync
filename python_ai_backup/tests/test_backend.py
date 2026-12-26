import io
import pytest
from PIL import Image, ImageDraw

from ..utils.date_time_parser import parse_time_range, parse_days_and_repeat, parse_sound_mode
from ..services.nlp_service import nlp_service
from ..services.intent_service import intent_service
from ..services.image_service import image_service
from ..services.ocr_service import ocr_service
from ..services.timetable_service import timetable_service
from ..config import settings
from ..models.chat_models import ChatRequest
from ..models.schedule_models import TimeScheduleDto


def _create_test_image_bytes(text: str = "Test Timetable", width: int = 400, height: int = 200) -> bytes:
    """Helper to generate in-memory synthetic PNG bytes with text for testing."""
    img = Image.new("RGB", (width, height), color=(255, 255, 255))
    draw = ImageDraw.Draw(img)
    draw.text((20, 20), text, fill=(0, 0, 0))
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


def test_parse_time_range():
    # 10 AM to 12 PM
    res = parse_time_range("Make my phone silent tomorrow from 10 AM to 12 PM")
    assert res == (10, 0, 12, 0)

    # 9 to 1 PM
    res2 = parse_time_range("every Monday from 9 AM to 1 PM")
    assert res2 == (9, 0, 13, 0)

    # 14:00 to 16:30
    res3 = parse_time_range("Study routine 14:00 to 16:30")
    assert res3 == (14, 0, 16, 30)


def test_parse_days_and_repeat():
    # Weekdays
    days, repeat, tag = parse_days_and_repeat("Make my phone silent every weekday")
    assert days == [1, 2, 3, 4, 5]
    assert repeat == "weekdays"

    # Every Monday
    days2, repeat2, tag2 = parse_days_and_repeat("every Monday from 9 AM to 1 PM")
    assert days2 == [1]
    assert repeat2 == "weekly"

    # Tomorrow
    days3, repeat3, tag3 = parse_days_and_repeat("silence phone tomorrow")
    assert tag3 == "tomorrow"


def test_parse_sound_mode():
    assert parse_sound_mode("Keep my phone on vibrate during lectures") == "VIBRATE"
    assert parse_sound_mode("Make my phone silent") == "SILENT"
    assert parse_sound_mode("Switch to normal mode") == "NORMAL"
    assert parse_sound_mode("Turn on dnd") == "DND"


def test_nlp_intent_classification():
    assert nlp_service.classify_intent("Make my phone silent tomorrow from 10 AM to 12 PM") == "create_schedule"
    assert nlp_service.classify_intent("Show my upcoming schedules") == "view_schedule"
    assert nlp_service.classify_intent("What is my next lecture?") == "next_schedule"
    assert nlp_service.classify_intent("Change Monday's schedule to 10 AM to 2 PM") == "update_schedule"
    assert nlp_service.classify_intent("Delete Monday's schedule") == "delete_schedule"
    assert nlp_service.classify_intent("Change silent mode to vibrate") == "update_schedule"


@pytest.mark.asyncio
async def test_conversational_slot_filling():
    user_id = "test_user_1"
    session_id = "test_session_1"

    # Step 1: User gives incomplete instruction
    req1 = ChatRequest(
        userId=user_id,
        sessionId=session_id,
        message="Make my phone silent tomorrow."
    )
    res1 = await intent_service.process_chat(req1)
    assert res1.intent == "create_schedule"
    assert "start_time" in res1.missingInformation
    assert "from what time" in res1.botResponse.lower()

    # Step 2: User provides missing time
    req2 = ChatRequest(
        userId=user_id,
        sessionId=session_id,
        message="10 AM to 12 PM."
    )
    res2 = await intent_service.process_chat(req2)
    assert res2.confirmationRequired is True
    assert "confirm" in res2.botResponse.lower()
    assert res2.structuredJson.get("startHour") == 10
    assert res2.structuredJson.get("endHour") == 12

    # Step 3: User confirms
    req3 = ChatRequest(
        userId=user_id,
        sessionId=session_id,
        message="Yes."
    )
    res3 = await intent_service.process_chat(req3)
    assert res3.action is not None
    assert res3.action.type == "create_schedule"
    assert res3.action.data["startHour"] == 10
    assert res3.action.data["endHour"] == 12


def test_image_service_validation():
    # Valid PNG image
    valid_bytes = _create_test_image_bytes("Valid timetable")
    is_valid, err = image_service.validate_image(valid_bytes, "timetable.png")
    assert is_valid is True
    assert err == ""

    # Tiny corrupt file
    is_valid_tiny, err_tiny = image_service.validate_image(b"not_an_image", "bad.png")
    assert is_valid_tiny is False
    assert "small" in err_tiny.lower() or "cannot open" in err_tiny.lower()


def test_image_service_clahe_and_resize():
    # Generate test image
    img_bytes = _create_test_image_bytes("High Contrast Text", width=600, height=300)

    # Test CLAHE contrast enhancement
    enhanced = image_service.enhance_contrast_clahe(img_bytes)
    assert len(enhanced) > 0

    # Test resize
    resized = image_service.resize_for_processing(img_bytes, max_dim=250)
    img = Image.open(io.BytesIO(resized))
    assert max(img.size) <= 250

    # Test thumbnail
    thumb = image_service.create_thumbnail(img_bytes, (120, 120))
    thumb_img = Image.open(io.BytesIO(thumb))
    assert thumb_img.size[0] <= 120 and thumb_img.size[1] <= 120


def test_image_classification():
    # Generate a screenshot-like test image
    screenshot_bytes = _create_test_image_bytes("Monday 09:00 Lecture Hall 101", width=1080, height=2400)
    info = image_service.classify_image_type(screenshot_bytes, "Screenshot_20261103.png")
    assert info["is_screenshot"] is True
    assert info["likely_type"] in ["mobile_screenshot", "document_scan", "regular_photo"]


def test_timetable_service_text_extraction():
    timetable_text = (
        "Monday: Data Structures 09:00 - 10:30, Discrete Math 13:00 - 14:30\n"
        "Tuesday: Operating Systems 11:00 - 12:30\n"
        "Wednesday: AI Lab 14:00 - 17:00\n"
        "Friday: Data Structures 09:00 - 10:30"
    )
    schedules = timetable_service.analyze_timetable(timetable_text)
    assert len(schedules) >= 4

    # Verify first extracted routine
    first = schedules[0]
    assert first.startHour == 9
    assert first.startMinute == 0
    assert first.endHour == 10
    assert first.endMinute == 30
    assert 1 in first.repeatDays  # Monday


def test_offline_guarantee_and_free_models():
    # STRICT REQUIREMENT: Ollama local daemon on localhost, zero paid APIs
    assert "localhost" in settings.OLLAMA_BASE_URL or "127.0.0.1" in settings.OLLAMA_BASE_URL
    assert settings.OLLAMA_BASE_URL == "http://localhost:11434"
    assert "llama3.2" in settings.OLLAMA_TEXT_MODEL
    assert any("llava" in m.lower() or "vision" in m.lower() for m in settings.OLLAMA_VISION_MODELS)

    # Assert no external cloud AI keys exist in config
    assert not hasattr(settings, "GEMINI_API_KEY")
    assert not hasattr(settings, "OPENAI_API_KEY")
    assert not hasattr(settings, "GROQ_API_KEY")


@pytest.mark.asyncio
async def test_image_chat_multiple_schedules_creation():
    user_id = "test_user_img"
    session_id = "test_session_img"
    timetable_text = (
        "Monday: Algorithms 10:00 - 11:30\n"
        "Wednesday: Networks 14:00 - 15:30"
    )
    img_bytes = _create_test_image_bytes(timetable_text)

    # Process image chat with mock extracted timetable
    res = await intent_service.process_image_chat(
        user_id=user_id,
        session_id=session_id,
        image_bytes=img_bytes,
        filename="college_schedule.png",
        message="Please convert this timetable to silent routines",
        ocr_text=timetable_text,
    )

    assert res.confirmationRequired is True
    assert res.action is not None
    assert res.action.type == "create_multiple_schedules"
    assert "schedules" in res.action.data
    assert len(res.action.data["schedules"]) >= 2
