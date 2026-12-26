from typing import List, Optional
from ..models.schedule_models import TimeScheduleDto

VALID_MODES = {"NORMAL", "SILENT", "VIBRATE", "DND"}

def validate_time_schedule(
    start_hour: int,
    start_minute: int,
    end_hour: int,
    end_minute: int,
    mode: str,
    repeat_days: List[int]
) -> Optional[str]:
    """Returns an error message if invalid, or None if valid."""
    if not (0 <= start_hour <= 23):
        return f"Invalid start hour: {start_hour}. Must be between 0 and 23."
    if not (0 <= start_minute <= 59):
        return f"Invalid start minute: {start_minute}. Must be between 0 and 59."
    if not (0 <= end_hour <= 23):
        return f"Invalid end hour: {end_hour}. Must be between 0 and 23."
    if not (0 <= end_minute <= 59):
        return f"Invalid end minute: {end_minute}. Must be between 0 and 59."
        
    if mode.upper() not in VALID_MODES:
        return f"Invalid mode '{mode}'. Must be one of: NORMAL, SILENT, VIBRATE, DND."
        
    for d in repeat_days:
        if not (1 <= d <= 7):
            return f"Invalid day number '{d}'. Must be between 1 (Monday) and 7 (Sunday)."
            
    if start_hour == end_hour and start_minute == end_minute:
        return "Start time and end time cannot be identical."
        
    return None

def format_time_12h(hour: int, minute: int) -> str:
    """Formats 24h hour and minute to standard 12h display, e.g. 9:00 AM, 1:30 PM."""
    period = "PM" if hour >= 12 else "AM"
    std_h = 12 if hour % 12 == 0 else hour % 12
    return f"{std_h}:{minute:02d} {period}"

def format_days_label(days: List[int]) -> str:
    """Returns human-readable days label."""
    if not days:
        return "One-time"
    if len(days) == 7:
        return "Every day"
    if sorted(days) == [1, 2, 3, 4, 5]:
        return "Weekdays (Mon-Fri)"
    if sorted(days) == [6, 7]:
        return "Weekends (Sat-Sun)"
        
    day_names = {1: "Mon", 2: "Tue", 3: "Wed", 4: "Thu", 5: "Fri", 6: "Sat", 7: "Sun"}
    return ", ".join(day_names[d] for d in sorted(days) if d in day_names)
