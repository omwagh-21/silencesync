from fastapi import APIRouter, HTTPException, Depends
from ..models.chat_models import ChatRequest, ChatResponse
from ..services.intent_service import intent_service
from ..services.conversation_service import conversation_service

router = APIRouter(prefix="", tags=["Chat"])

@router.post("/chat", response_model=ChatResponse)
async def chat_endpoint(request: ChatRequest):
    """
    Main conversational AI endpoint.
    Accepts natural language user commands, maintains multi-turn session memory,
    extracts schedule entities, and returns structured action payloads.
    """
    if not request.message.strip():
        raise HTTPException(status_code=400, detail="User message cannot be empty.")
        
    try:
        response = await intent_service.process_chat(request)
        return response
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"AI Chat processing failed: {str(e)}")

@router.delete("/chat/session/{user_id}/{session_id}")
async def clear_session_endpoint(user_id: str, session_id: str):
    """Resets conversational memory and pending slot filling for a specific user session."""
    session = conversation_service.get_or_create_session(user_id, session_id)
    session.clear_pending()
    session.history.clear()
    return {"success": True, "message": "Conversation session cleared."}
