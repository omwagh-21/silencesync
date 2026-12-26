from typing import List, Optional, Dict, Any
from pydantic import BaseModel, Field
from .schedule_models import TimeScheduleDto

class ChatRequest(BaseModel):
    userId: str = Field(..., description="Authenticated Firebase UID or local identifier")
    sessionId: str = Field(..., description="Unique conversation session identifier")
    message: str = Field(..., description="User message text")
    existingSchedules: Optional[List[TimeScheduleDto]] = Field(default_factory=list, description="Live app schedules for context")
    isConfirmed: bool = Field(default=False, description="Whether the user pressed confirm on a pending action")

class ExtractedEntities(BaseModel):
    date: Optional[str] = None
    day: Optional[str] = None
    repeatDays: Optional[List[int]] = None
    startTime: Optional[str] = None
    endTime: Optional[str] = None
    startHour: Optional[int] = None
    startMinute: Optional[int] = None
    endHour: Optional[int] = None
    endMinute: Optional[int] = None
    mode: Optional[str] = None
    title: Optional[str] = None
    scheduleId: Optional[str] = None
    repeat: Optional[str] = None

class ActionPayload(BaseModel):
    type: str  # "create_schedule" | "update_schedule" | "delete_schedule" | "set_sound_mode" | "none"
    data: Optional[Dict[str, Any]] = None

class ChatResponse(BaseModel):
    botResponse: str
    intent: str
    extractedEntities: Dict[str, Any]
    missingInformation: List[str] = Field(default_factory=list)
    confirmationRequired: bool = False
    action: Optional[ActionPayload] = None
    structuredJson: Dict[str, Any] = Field(default_factory=dict)
