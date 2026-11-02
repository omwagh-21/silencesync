from .chat import router as chat_router
from .timetable import router as timetable_router
from .image import router as image_router

__all__ = ["chat_router", "timetable_router", "image_router"]
