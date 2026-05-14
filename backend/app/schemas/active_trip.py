from typing import Any, Dict, List, Optional

from pydantic import BaseModel


class ActiveTripUpsertRequest(BaseModel):
    itinerary: Optional[Dict[str, Any]] = None
    user_profile: Optional[Dict[str, Any]] = None
    chat_history: Optional[List[Dict[str, Any]]] = None


class ActiveTripResponse(BaseModel):
    id: int
    itinerary: Optional[Dict[str, Any]] = None
    user_profile: Optional[Dict[str, Any]] = None
    chat_history: Optional[List[Dict[str, Any]]] = None
    created_at: str
    updated_at: str
