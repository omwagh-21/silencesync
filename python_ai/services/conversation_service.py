import time
from typing import Dict, Any, Optional, List
from ..config import settings

class UserSession:
    def __init__(self, user_id: str, session_id: str):
        self.user_id = user_id
        self.session_id = session_id
        self.last_activity = time.time()
        self.history: List[Dict[str, Any]] = []
        self.pending_intent: Optional[str] = None
        self.pending_slots: Dict[str, Any] = {}
        self.waiting_for_confirmation: bool = False
        self.pending_action: Optional[Dict[str, Any]] = None
        self.image_context: Optional[Dict[str, Any]] = None  # Stores last analyzed image data
        self.image_bytes: Optional[bytes] = None  # Raw bytes of last uploaded image

    def touch(self):
        self.last_activity = time.time()

    def add_message(self, role: str, text: str):
        self.history.append({"role": role, "text": text, "timestamp": time.time()})
        if len(self.history) > 20:
            self.history = self.history[-20:]
        self.touch()

    def set_image_context(
        self,
        image_bytes: bytes,
        description: str,
        ocr_text: str,
        schedules: list = None,
        document_type: str = "Image",
        metadata: dict = None,
    ):
        """Store image analysis results for follow-up questions."""
        self.image_bytes = image_bytes
        self.image_context = {
            "description": description,
            "ocr_text": ocr_text,
            "schedules": schedules or [],
            "document_type": document_type,
            "metadata": metadata or {},
            "analyzed_at": time.time(),
        }
        self.touch()

    def has_image_context(self) -> bool:
        """Check if session has a recent image context (within 30 minutes)."""
        if self.image_context is None:
            return False
        age = time.time() - self.image_context.get("analyzed_at", 0)
        return age < 1800  # 30 minutes

    def clear_image_context(self):
        """Clear stored image data."""
        self.image_context = None
        self.image_bytes = None

    def clear_pending(self):
        """Clear pending intent/action state. Image context persists across actions."""
        self.pending_intent = None
        self.pending_slots = {}
        self.waiting_for_confirmation = False
        self.pending_action = None

    def is_expired(self, timeout_minutes: int) -> bool:
        return (time.time() - self.last_activity) > (timeout_minutes * 60)


class ConversationService:
    def __init__(self):
        self._sessions: Dict[str, UserSession] = {}

    def _get_key(self, user_id: str, session_id: str) -> str:
        return f"{user_id}::{session_id}"

    def get_or_create_session(self, user_id: str, session_id: str) -> UserSession:
        self.cleanup_expired()
        key = self._get_key(user_id, session_id)
        if key not in self._sessions:
            self._sessions[key] = UserSession(user_id, session_id)
        session = self._sessions[key]
        session.touch()
        return session

    def cleanup_expired(self):
        expired_keys = [
            k for k, v in self._sessions.items()
            if v.is_expired(settings.SESSION_TIMEOUT_MINUTES)
        ]
        for k in expired_keys:
            del self._sessions[k]

conversation_service = ConversationService()
