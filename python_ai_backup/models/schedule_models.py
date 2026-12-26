from typing import List, Optional
from pydantic import BaseModel, Field

class TimeScheduleDto(BaseModel):
    id: Optional[str] = None
    title: str = "Quiet Routine"
    startHour: int = Field(ge=0, le=23, description="24-hour format start hour")
    startMinute: int = Field(ge=0, le=59, description="Start minute (0-59)")
    endHour: int = Field(ge=0, le=23, description="24-hour format end hour")
    endMinute: int = Field(ge=0, le=59, description="End minute (0-59)")
    repeatDays: List[int] = Field(default_factory=lambda: [1, 2, 3, 4, 5], description="1=Mon, 7=Sun")
    mode: str = Field(default="SILENT", description="NORMAL, SILENT, VIBRATE, DND")
    isEnabled: bool = True
    iconCode: int = 0

class TimetableSchedule(BaseModel):
    title: str
    day: str
    dayNumber: int
    startTime: str  # HH:MM
    endTime: str    # HH:MM
    startHour: int
    startMinute: int
    endHour: int
    endMinute: int
    mode: str = "SILENT"

class TimetableAnalysisResponse(BaseModel):
    success: bool
    message: str
    rawText: str
    schedules: List[TimeScheduleDto]
    confidenceScore: float = 0.95
