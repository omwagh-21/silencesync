import re
from datetime import datetime, timedelta
from typing import Tuple, List, Optional, Dict, Any
import pytz
import dateparser

IST_TIMEZONE = pytz.timezone("Asia/Kolkata")

DAY_MAP = {
    "monday": 1, "mon": 1,
    "tuesday": 2, "tue": 2,
    "wednesday": 3, "wed": 3,
    "thursday": 4, "thu": 4,
    "friday": 5, "fri": 5,
    "saturday": 6, "sat": 6,
    "sunday": 7, "sun": 7,
}

def get_now_ist() -> datetime:
    """Returns current datetime in Indian Standard Time (IST)."""
    return datetime.now(IST_TIMEZONE)

def parse_sound_mode(text: str) -> str:
    """Identifies sound mode from text."""
    lower = text.lower()
    if "vibrate" in lower or "vibration" in lower:
        return "VIBRATE"
    elif "dnd" in lower or "do not disturb" in lower:
        return "DND"
    elif "normal" in lower or "unmute" in lower or "ring" in lower:
        return "NORMAL"
    return "SILENT"

def parse_time_tokens(time_str: str, period_str: Optional[str] = None) -> Tuple[int, int]:
    """Converts hour and minute strings + AM/PM into 24-hour (hour, minute)."""
    parts = time_str.split(":")
    h = int(parts[0])
    m = int(parts[1]) if len(parts) > 1 else 0

    if period_str:
        p = period_str.strip().lower()
        if p == "pm" and h < 12:
            h += 12
        elif p == "am" and h == 12:
            h = 0
    return h, m

def parse_time_range(text: str) -> Optional[Tuple[int, int, int, int]]:
    """
    Extracts (start_hour, start_minute, end_hour, end_minute) in 24h format.
    Handles:
    - 'from 10 AM to 12 PM'
    - '10:00 to 12:00'
    - '9 AM - 1 PM'
    - 'between 2 PM and 4:30 PM'
    - '10 to 12'
    """
    cleaned = text.replace("–", "-").replace("—", "-")
    
    # Pattern: 10(:00)? (am/pm)? to/until/- 12(:00)? (am/pm)?
    pattern = re.compile(
        r'(?:from\s+|between\s+)?'
        r'(\d{1,2}(?::\d{2})?)\s*(am|pm)?'
        r'\s*(?:to|until|-|and)\s*'
        r'(\d{1,2}(?::\d{2})?)\s*(am|pm)?',
        re.IGNORECASE
    )
    
    match = pattern.search(cleaned)
    if match:
        t1, p1, t2, p2 = match.groups()
        # If first has no AM/PM, but second is PM (e.g. 10 to 12 PM or 9 to 1 PM):
        if not p1 and p2:
            # e.g., 9 to 1 PM -> 9 is likely AM, 1 is PM
            h1_temp, _ = parse_time_tokens(t1, None)
            h2_temp, _ = parse_time_tokens(t2, None)
            if h1_temp > h2_temp:
                p1 = "am"
            else:
                p1 = p2  # e.g. 1 to 3 PM -> both PM
        
        start_h, start_m = parse_time_tokens(t1, p1)
        end_h, end_m = parse_time_tokens(t2, p2)
        return (start_h, start_m, end_h, end_m)
        
    return None

def parse_days_and_repeat(text: str) -> Tuple[List[int], str, Optional[str]]:
    """
    Extracts repeated days list [1..7], repeat frequency string ('weekly', 'weekdays', 'daily', 'one-time'),
    and specific relative date tag ('today', 'tomorrow', None).
    """
    lower = text.lower()
    now = get_now_ist()
    
    # Weekdays check
    if "weekday" in lower or "working day" in lower:
        return ([1, 2, 3, 4, 5], "weekdays", None)
        
    # Weekends check
    if "weekend" in lower:
        return ([6, 7], "weekends", None)
        
    # Daily check
    if "every day" in lower or "daily" in lower:
        return ([1, 2, 3, 4, 5, 6, 7], "daily", None)

    # Relative days: tomorrow, today
    if "tomorrow" in lower:
        tomorrow_weekday = (now.weekday() + 1) % 7 + 1  # Python: 0=Mon, SilenceSync: 1=Mon
        return ([tomorrow_weekday], "one-time", "tomorrow")
        
    if "today" in lower:
        today_weekday = now.weekday() + 1
        return ([today_weekday], "one-time", "today")

    # Specific day names
    found_days = []
    is_every = "every" in lower or "each" in lower
    
    for word, day_num in DAY_MAP.items():
        # Match standalone word
        if re.search(r'\b' + word + r'\b', lower):
            if day_num not in found_days:
                found_days.append(day_num)
                
    if found_days:
        repeat_type = "weekly" if is_every else "one-time"
        return (sorted(found_days), repeat_type, None)

    # Default fallback: Weekdays
    return ([1, 2, 3, 4, 5], "weekdays", None)

def parse_relative_extension_minutes(text: str) -> Optional[int]:
    """Extracts extension minutes from commands like 'extend by 30 minutes'."""
    match = re.search(r'(?:extend|add|increase).*?(\d+)\s*(?:min|minute)', text.lower())
    if match:
        return int(match.group(1))
    return None

MONTH_MAP = {
    "january": 1, "jan": 1,
    "february": 2, "feb": 2,
    "march": 3, "mar": 3,
    "april": 4, "apr": 4,
    "may": 5,
    "june": 6, "jun": 6,
    "july": 7, "jul": 7,
    "august": 8, "aug": 8,
    "september": 9, "sep": 9, "sept": 9,
    "october": 10, "oct": 10,
    "november": 11, "nov": 11,
    "december": 12, "dec": 12,
}

def parse_meeting_date_and_time(text: str) -> Dict[str, Any]:
    """
    Extracts specific date, start/end times, and formatted strings for a meeting.
    Handles '15 November', 'Nov 15th', '2026-11-20', 'tomorrow', 'next Monday', etc.
    """
    lower = text.lower().strip()
    now = get_now_ist()
    target_date = datetime(now.year, now.month, now.day)
    has_explicit_date = False

    # 1. ISO YYYY-MM-DD or YYYY/MM/DD
    iso_match = re.search(r'\b(20\d{2})[-/](\d{1,2})[-/](\d{1,2})\b', lower)
    if iso_match:
        y, m, d = int(iso_match.group(1)), int(iso_match.group(2)), int(iso_match.group(3))
        if 1 <= m <= 12 and 1 <= d <= 31:
            target_date = datetime(y, m, d)
            has_explicit_date = True

    # 2. DD-MM-YYYY or DD/MM/YYYY
    if not has_explicit_date:
        dmy_match = re.search(r'\b(\d{1,2})[-/](\d{1,2})[-/](20\d{2})\b', lower)
        if dmy_match:
            d, m, y = int(dmy_match.group(1)), int(dmy_match.group(2)), int(dmy_match.group(3))
            if 1 <= m <= 12 and 1 <= d <= 31:
                target_date = datetime(y, m, d)
                has_explicit_date = True

    # 3. Month Name + Day: e.g. "November 15", "Nov 15th", "Nov 15 2026"
    if not has_explicit_date:
        md_match = re.search(
            r'\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\s+(\d{1,2})(?:st|nd|rd|th)?(?:\s*,?\s*(20\d{2}))?\b',
            lower
        )
        if md_match:
            month_str = md_match.group(1)
            d = int(md_match.group(2))
            y = int(md_match.group(3)) if md_match.group(3) else now.year
            m = MONTH_MAP.get(month_str, now.month)
            candidate = datetime(y, m, d)
            if not md_match.group(3) and candidate < datetime(now.year, now.month, now.day):
                candidate = datetime(now.year + 1, m, d)
            target_date = candidate
            has_explicit_date = True

    # 4. Day + Month Name: e.g. "15 November", "15th Nov", "15th of Nov 2026"
    if not has_explicit_date:
        dm_match = re.search(
            r'\b(\d{1,2})(?:st|nd|rd|th)?\s+(?:of\s+)?(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:tember)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)(?:\s*,?\s*(20\d{2}))?\b',
            lower
        )
        if dm_match:
            d = int(dm_match.group(1))
            month_str = dm_match.group(2)
            y = int(dm_match.group(3)) if dm_match.group(3) else now.year
            m = MONTH_MAP.get(month_str, now.month)
            candidate = datetime(y, m, d)
            if not dm_match.group(3) and candidate < datetime(now.year, now.month, now.day):
                candidate = datetime(now.year + 1, m, d)
            target_date = candidate
            has_explicit_date = True

    # 5. Relative day tags
    if not has_explicit_date:
        if "day after tomorrow" in lower:
            target_date = now + timedelta(days=2)
            has_explicit_date = True
        elif "tomorrow" in lower:
            target_date = now + timedelta(days=1)
            has_explicit_date = True
        elif "today" in lower:
            target_date = now
            has_explicit_date = True

    # 6. Weekday names: e.g. "on Friday", "next Monday"
    if not has_explicit_date:
        for w_name, w_num in DAY_MAP.items():
            if re.search(r'\b(?:on\s+|this\s+|next\s+|coming\s+)?' + w_name + r'\b', lower):
                now_weekday = now.weekday() + 1
                days_ahead = w_num - now_weekday
                if days_ahead <= 0 or f"next {w_name}" in lower:
                    days_ahead += 7
                target_date = now + timedelta(days=days_ahead)
                has_explicit_date = True
                break

    # Extract time range or single time
    time_range = parse_time_range(text)
    if time_range:
        start_h, start_m, end_h, end_m = time_range
    else:
        single_match = re.search(r'\b(?:at|from|starts?\s+at)\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b', lower)
        if single_match:
            t_h = int(single_match.group(1))
            t_m = int(single_match.group(2)) if single_match.group(2) else 0
            p = single_match.group(3)
            start_h, start_m = parse_time_tokens(f"{t_h}:{t_m}", p)
            end_h = (start_h + 1) % 24
            end_m = start_m
        else:
            start_h, start_m, end_h, end_m = 10, 0, 11, 0

    start_dt = datetime(target_date.year, target_date.month, target_date.day, start_h, start_m)
    end_dt = datetime(target_date.year, target_date.month, target_date.day, end_h, end_m)
    if end_dt < start_dt:
        end_dt += timedelta(days=1)

    return {
        "year": target_date.year,
        "month": target_date.month,
        "day": target_date.day,
        "startHour": start_h,
        "startMinute": start_m,
        "endHour": end_h,
        "endMinute": end_m,
        "hasExplicitDate": has_explicit_date,
        "startTimeIso": start_dt.isoformat(),
        "endTimeIso": end_dt.isoformat(),
        "formattedDate": target_date.strftime("%a, %b %d, %Y"),
    }
