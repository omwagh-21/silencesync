import re
from typing import Dict, Any, List, Optional, Tuple
from ..utils.date_time_parser import (
    parse_time_range,
    parse_days_and_repeat,
    parse_sound_mode,
    parse_relative_extension_minutes,
    parse_meeting_date_and_time,
    get_now_ist,
)
from ..utils.validators import format_time_12h, format_days_label

class RuleBasedNlpService:
    def __init__(self):
        pass

    def classify_intent(self, text: str) -> str:
        """Classifies the primary intent of the user message using high-confidence patterns."""
        lower = text.lower().strip()

        # 1. Greetings
        if lower in ["hi", "hello", "hey", "good morning", "good evening", "namaste"] or \
           lower.startswith("hi ") or lower.startswith("hello ") or lower.startswith("hey "):
            return "greeting"

        # 2. Help & Capabilities
        if lower in ["help", "commands", "what can you do", "features"] or \
           "who are you" in lower or "how do you work" in lower:
            return "help"

        # 3. Timetable / Syllabus Analysis
        if "timetable" in lower or "syllabus" in lower:
            if "schedule" in lower or "import" in lower or "parse" in lower or "upload" in lower or "auto" in lower:
                return "timetable_analysis"

        # 4. Next schedule / Next class query
        if "next" in lower and ("lecture" in lower or "class" in lower or "schedule" in lower or "routine" in lower or "event" in lower):
            return "next_schedule"

        # 5. Delete / Remove schedule
        if any(w in lower for w in ["delete", "remove", "cancel"]) and \
           any(w in lower for w in ["schedule", "routine", "silent", "lecture", "class"]):
            return "delete_schedule"

        # 6. Update / Change existing schedule
        if any(w in lower for w in ["change", "update", "extend", "modify", "shift"]) and \
           ("to" in lower or "by" in lower or "schedule" in lower):
            return "update_schedule"

        # 7. View / List schedules
        if any(w in lower for w in ["show", "view", "what is", "list", "check", "display", "get"]) and \
           any(w in lower for w in ["schedule", "routines", "upcoming", "today", "tomorrow", "calendar", "lectures"]):
            return "view_schedule"

        # 8. Immediate Sound Mode Change
        if any(w in lower for w in ["turn", "set", "switch", "put", "make"]) and \
           any(w in lower for w in ["vibrate", "silent", "normal", "dnd", "mute", "unmute"]) and \
           not ("from" in lower or "between" in lower or "tomorrow" in lower or "every" in lower or "location" in lower):
            return "change_mode"

        # 9. Select or Set Location / Geofence
        if any(w in lower for w in ["select location", "set location", "choose location", "change location", "location to", "at library", "at office"]):
            return "select_location"
        if ("select" in lower or "set" in lower or "switch" in lower) and "location" in lower:
            return "select_location"

        # 10. Create Calendar Meeting
        if any(w in lower for w in ["meeting", "meet", "appointment", "discussion", "interview", "sync", "standup", "doctor"]):
            return "create_meeting"

        # 11. Create Routine Schedule
        if any(w in lower for w in ["make my phone silent", "silence my phone", "mute my phone", "create schedule", "add schedule", "keep my phone on"]):
            return "create_schedule"

        # If it has time range and mentions quiet/mute/silent/schedule
        if parse_time_range(lower) is not None:
            return "create_schedule"

        return "unknown"

    def extract_schedule_entities(self, text: str) -> Dict[str, Any]:
        """Extracts date, day, repeat, times, sound mode, and subject title."""
        entities: Dict[str, Any] = {}
        lower = text.lower()

        # 1. Sound mode
        entities["mode"] = parse_sound_mode(text)

        # 2. Time Range
        time_range = parse_time_range(text)
        if time_range:
            start_h, start_m, end_h, end_m = time_range
            entities["startHour"] = start_h
            entities["startMinute"] = start_m
            entities["endHour"] = end_h
            entities["endMinute"] = end_m
            entities["startTime"] = f"{start_h:02d}:{start_m:02d}"
            entities["endTime"] = f"{end_h:02d}:{end_m:02d}"

        # 3. Days & Repeat
        repeat_days, repeat_type, relative_tag = parse_days_and_repeat(text)
        entities["repeatDays"] = repeat_days
        entities["repeat"] = repeat_type
        if relative_tag:
            entities["day"] = relative_tag.capitalize()
        else:
            entities["day"] = format_days_label(repeat_days)

        # 4. Title Extraction
        title = "Quiet Routine"
        title_match = re.search(r'(?:called|named|for|during)\s+([a-zA-Z0-9\s]{2,20})', text, re.IGNORECASE)
        if title_match:
            candidate = title_match.group(1).strip()
            # Clean common trailing stop words
            candidate = re.sub(r'\b(from|at|on|tomorrow|today|every)\b.*', '', candidate, flags=re.IGNORECASE).strip()
            if candidate and len(candidate) > 1:
                title = candidate.title()
        elif "lecture" in lower or "class" in lower:
            title = "Class Lecture"
        elif "study" in lower:
            title = "Study Time"
        elif "sleep" in lower or "night" in lower:
            title = "Night Sleep"
        elif "meeting" in lower or "work" in lower:
            title = "Work Meeting"

        entities["title"] = title
        return entities

    def extract_meeting_entities(self, text: str) -> Dict[str, Any]:
        """Extracts meeting title, exact date, time, and location."""
        lower = text.lower()
        date_time_info = parse_meeting_date_and_time(text)

        title = "Calendar Meeting"
        title_match = re.search(r'(?:meeting\s+(?:with|for|called|named)?\s+)([a-zA-Z0-9\s]{2,25})', text, re.IGNORECASE)
        if title_match:
            candidate = title_match.group(1).strip()
            candidate = re.sub(r'\b(from|at|on|tomorrow|today|in|silent|vibrate)\b.*', '', candidate, flags=re.IGNORECASE).strip()
            if candidate and len(candidate) > 1:
                title = candidate.title()
        elif "doctor" in lower or "dentist" in lower:
            title = "Doctor Appointment"
        elif "interview" in lower:
            title = "Job Interview"
        elif "sync" in lower or "standup" in lower:
            title = "Team Sync"
        elif "presentation" in lower:
            title = "Project Presentation"

        mode = parse_sound_mode(text)
        location = "Google Meet" if any(w in lower for w in ["online", "virtual", "meet", "zoom", "teams"]) else "Conference Room"

        return {
            "title": title,
            "year": date_time_info["year"],
            "month": date_time_info["month"],
            "day": date_time_info["day"],
            "startHour": date_time_info["startHour"],
            "startMinute": date_time_info["startMinute"],
            "endHour": date_time_info["endHour"],
            "endMinute": date_time_info["endMinute"],
            "hasExplicitDate": date_time_info["hasExplicitDate"],
            "startTimeIso": date_time_info["startTimeIso"],
            "endTimeIso": date_time_info["endTimeIso"],
            "formattedDate": date_time_info["formattedDate"],
            "location": location,
            "mode": mode,
        }

    def extract_location_entities(self, text: str) -> Dict[str, Any]:
        """Extracts location/geofence name and target silence mode."""
        lower = text.lower()
        mode = parse_sound_mode(text)
        loc_name = "Library"
        name_match = re.search(r'(?:location\s+(?:to\s+)?|select\s+(?:location\s+)?|set\s+(?:location\s+)?)([a-zA-Z0-9\s]{2,25})', text, re.IGNORECASE)
        if name_match:
            cand = name_match.group(1).strip()
            cand = re.sub(r'\b(to|for|in|at|silent|vibrate|now|please)\b', '', cand, flags=re.IGNORECASE).strip()
            if cand and len(cand) > 1:
                loc_name = cand.title()
        return {
            "name": loc_name,
            "mode": mode,
            "radiusMeters": 150.0,
        }

nlp_service = RuleBasedNlpService()
