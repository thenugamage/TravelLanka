from typing import Any, Dict, List, Optional

from pydantic import BaseModel


class ActiveDayOutUpsertRequest(BaseModel):
    plan: Optional[Dict[str, Any]] = None
    profile: Optional[Dict[str, Any]] = None
    chat_history: Optional[List[Dict[str, Any]]] = None


class ActiveDayOutResponse(BaseModel):
    id: int
    plan: Optional[Dict[str, Any]] = None
    profile: Optional[Dict[str, Any]] = None
    chat_history: Optional[List[Dict[str, Any]]] = None
    created_at: str
    updated_at: str
