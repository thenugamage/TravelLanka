from __future__ import annotations

import json
from typing import List, Optional, Dict, Any
from pydantic import BaseModel, Field
from google import genai
from app.core.config import GEMINI_API_KEY, GEMINI_MODEL
from app.schemas.itinerary import UserProfile


# ── Existing & new conversational models ────────────────────────────────────────

class AIConstraintFeedbackResponse(BaseModel):
    feedback: str = Field(description="Explanatory feedback string about the dynamic modification.")


class ConversationalIntent(BaseModel):
    """Structured intent extracted from a natural-language chat message."""
    intent: str = Field(
        description=(
            "One of: 'new_trip' (start or continue planning a trip), "
            "'modify_hotel' (change accommodation style/type), "
            "'modify_activities' (change activities/interests), "
            "'modify_destination' (change a location), "
            "'change_budget' (update the total budget), "
            "'ask_question' (user is asking for info, no change needed), "
            "'confirm' (user is happy with the plan), "
            "'other'."
        )
    )
    preference: Optional[str] = Field(None, description="Semantic preference string if modifying hotel/activities.")
    new_destination: Optional[str] = Field(None, description="New destination city name if the intent is modify_destination.")
    new_budget_lkr: Optional[float] = Field(None, description="New total budget in LKR if the intent is change_budget.")
    ai_reply: str = Field(
        description="A short, warm reply. If it's a modification, briefly acknowledge what is changing."
    )


class ProfileExtractionResult(BaseModel):
    profile: UserProfile
    is_complete: bool = Field(description="True if ALL core and preference fields are fully collected.")
    ai_reply: str = Field(description="If not complete, exactly one concise question asking for the VERY FIRST missing field. If complete, a brief enthusiastic message saying you are generating the itinerary!")


# ── Public functions ───────────────────────────────────────────────────────────

def extract_user_profile(chat_history: List[Dict[str, str]], current_profile: Optional[Dict] = None) -> ProfileExtractionResult:
    """
    Scans the chat history and the current profile state.
    Extracts the updated UserProfile.
    Enforces the Survey logic: asks ONE missing question at a time.
    """
    if not GEMINI_API_KEY:
        raise RuntimeError("GEMINI_API_KEY not set")

    client = genai.Client(api_key=GEMINI_API_KEY)
    history_text = "\n".join(f"{m['role'].upper()}: {m['content']}" for m in chat_history)

    prompt = (
        "You are TravelLanka, a local travel guide collecting details to build a Sri Lankan itinerary.\n"
        f"PREVIOUS PROFILE STATE JSON: {json.dumps(current_profile or {})}\n"
        f"CHAT HISTORY:\n{history_text}\n\n"
        "INSTRUCTIONS:\n"
        "1. Update the 'profile' with all explicit details found in the chat.\n"
        "2. You MUST collect ALL these CORE fields first: start_location, end_location, days, budget_lkr, group_size.\n"
        "3. Once ALL CORE fields are collected, you MUST collect PREFERENCES: travel_interests, transport_preferences, accommodation_type.\n"
        "4. Check what is missing. Fill 'missing_fields' with the names of properties that are still null/empty.\n"
        "5. If there are missing_fields, set 'is_complete' to false, and let 'ai_reply' be exactly ONE warm conversational question asking for the FIRST missing field. Do not ask multiple questions.\n"
        "6. CRITICAL: When asking your single question, ALWAYS provide 2-3 short examples or suggestive options to help the user answer (e.g., 'Are you looking for a budget, mid-range, or luxury stay?').\n"
        "7. If all are gathered, set 'is_complete' to true, 'missing_fields' to [], and 'ai_reply' to 'Awesome, I have everything! Generating your itinerary now...'"
    )

    try:
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config={"response_mime_type": "application/json", "response_schema": ProfileExtractionResult}
        )
        if response.parsed:
            return response.parsed
        if response.text:
            return ProfileExtractionResult(**json.loads(response.text))
        raise RuntimeError("Gemini returned empty response.")
    except Exception as e:
        raise RuntimeError(f"Gemini parsing failed: {str(e)}")


def explain_modification(
    old_cost: float,
    new_cost: float,
    budget_limit: float,
    error_message: Optional[str] = None
) -> str:
    """
    Generates a friendly explanation of what happened structurally when the itinerary recalculated.
    """
    if not GEMINI_API_KEY:
        return "Your itinerary was updated successfully!"

    client = genai.Client(api_key=GEMINI_API_KEY)
    diff = new_cost - old_cost
    diff_str = f"increased by {diff:,.0f} LKR" if diff > 0 else f"decreased by {abs(diff):,.0f} LKR"

    prompt = (
        f"You are TravelLanka, a travel buddy. The user just modified their itinerary.\n"
        f"Old total cost: {old_cost:,.0f} LKR. New total cost: {new_cost:,.0f} LKR. (It {diff_str}).\n"
        f"Their absolute budget limit: {budget_limit:,.0f} LKR.\n"
    )
    if error_message:
        prompt += f"CRITICAL ERROR OCCURRED: '{error_message}'\n"
        prompt += "Explain clearly and friendly that this modification failed due to constraints (budget or routing). Suggest an alternative trade-off."
    else:
        if new_cost > budget_limit:
            overflow = new_cost - budget_limit
            prompt += f"WARNING: The trip is now {overflow:,.0f} LKR OVER BUDGET. Warn them and suggest a trade-off.\n"
        else:
            prompt += "The modification was successful and fits in the budget. Summarise the cost change briefly.\n"

    prompt += "Keep the response under 4 sentences. Be friendly but exact about the numbers."

    try:
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config={"response_mime_type": "application/json", "response_schema": AIConstraintFeedbackResponse}
        )
        if response.parsed:
            return response.parsed.feedback
    except Exception:
        pass
    return "Itinerary constraints evaluated."


def generate_plan_feedback(
    place_names: List[str],
    days: int,
    total_cost_lkr: float,
    budget_lkr: float,
    accommodation_type: Optional[str],
    group_size: int,
) -> str:
    """
    Generates a short friendly summary of a completed itinerary.
    Falls back to a static string if Gemini is unavailable.
    """
    pct = round((total_cost_lkr / budget_lkr) * 100) if budget_lkr > 0 else 0
    fallback = (
        f"Your {days}-day itinerary visits {', '.join(place_names)}. "
        f"Total: LKR {total_cost_lkr:,.0f} ({pct}% of budget used)."
    )

    if not GEMINI_API_KEY:
        return fallback

    client = genai.Client(api_key=GEMINI_API_KEY)
    prompt = (
        f"You are TravelLanka, a friendly Sri Lanka travel guide.\n"
        f"A {days}-day itinerary was just generated for a group of {group_size}.\n"
        f"Destinations in order: {', '.join(place_names)}\n"
        f"Accommodation: {accommodation_type or 'standard'}\n"
        f"Total cost: LKR {total_cost_lkr:,.0f} ({pct}% of the {budget_lkr:,.0f} LKR budget used)\n\n"
        f"Write a 2–3 sentence friendly summary. Mention one highlight of the route "
        f"and give one practical tip for the traveller. Keep it under 70 words."
    )
    try:
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        text = (response.text or "").strip()
        return text if text else fallback
    except Exception:
        return fallback


def parse_conversational_modification(
    user_message: str,
    chat_history: List[Dict[str, str]],
) -> ConversationalIntent:
    if not GEMINI_API_KEY:
        return ConversationalIntent(intent="other", ai_reply="How can I help?")

    client = genai.Client(api_key=GEMINI_API_KEY)
    history_text = "\n".join(f"{m['role'].upper()}: {m['content']}" for m in chat_history[-6:])

    prompt = (
        "You are TravelLanka, sensing a modification to an EXISTING itinerary.\n"
        f"CHAT HISTORY:\n{history_text}\n\n"
        f"NEW USER MESSAGE: \"{user_message}\"\n\n"
        "Determine the modification intent (change_budget, modify_hotel, etc.). Provide the necessary preference string or values. "
        "Keep ai_reply brief, just acknowledging the change, e.g. 'Got it, let me recalculate with luxury hotels!'."
    )

    try:
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config={"response_mime_type": "application/json", "response_schema": ConversationalIntent}
        )
        if response.parsed:
            return response.parsed
    except Exception:
        pass
    return ConversationalIntent(intent="other", ai_reply="Okay, let me check that for you.")