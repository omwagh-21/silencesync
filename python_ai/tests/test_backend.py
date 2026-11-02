import pytest
from ..utils.date_time_parser import parse_time_range, parse_days_and_repeat, parse_sound_mode
from ..services.nlp_service import nlp_service
from ..services.intent_service import intent_service
from ..models.chat_models import ChatRequest
from ..models.schedule_models import TimeScheduleDto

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
