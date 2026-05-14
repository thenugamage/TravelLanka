from __future__ import annotations

import json
import concurrent.futures
import logging
from typing import List, Optional, Dict, Any, Callable, TypeVar
from pydantic import BaseModel, Field
from google import genai
from app.core.config import GEMINI_API_KEY, GEMINI_MODEL
from app.schemas.itinerary import UserProfile
from app.services.weather_service import is_outdoor_friendly

logger = logging.getLogger(__name__)

# Per-call timeout so slow models don't freeze the whole request.
_GEMINI_TIMEOUT = 12  # seconds

T = TypeVar("T")


def _gemini(fn: Callable[[], T], default: T, timeout: int = _GEMINI_TIMEOUT) -> T:
    """Call fn() with a hard timeout; return default on timeout or error."""
    with concurrent.futures.ThreadPoolExecutor(max_workers=1) as ex:
        future = ex.submit(fn)
        try:
            return future.result(timeout=timeout)
        except concurrent.futures.TimeoutError:
            logger.warning("Gemini call timed out after %ds — using fallback", timeout)
            return default
        except Exception as e:
            logger.warning("Gemini call failed: %s — using fallback", e)
            return default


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
            "'modify_days' (change the number of trip days — e.g. make it shorter, add days, change to N days), "
            "'ask_question' (user is asking for info, no change needed), "
            "'confirm' (user is happy with the plan), "
            "'other'."
        )
    )
    preference: Optional[str] = Field(None, description="Semantic preference string if modifying hotel/activities.")
    new_destination: Optional[str] = Field(None, description="New destination city name if the intent is modify_destination.")
    new_budget_lkr: Optional[float] = Field(None, description="New total budget in LKR if the intent is change_budget.")
    new_days: Optional[int] = Field(None, description="New absolute number of trip days if the intent is modify_days. Infer from context (e.g. 'make it shorter' → current days minus 1, 'add 2 days' → current plus 2). Must be between 1 and 14.")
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
        "3. Once ALL CORE fields are collected, you MUST collect PREFERENCES in this order:\n"
        "   a. travel_interests (e.g. beach, culture, wildlife, adventure)\n"
        "   b. transport_preferences (e.g. bus, train, private vehicle)\n"
        "   c. accommodation_type (budget, mid-range, or luxury)\n"
        "   d. food_preferences: ask what kinds of food they enjoy in Sri Lanka "
        "(e.g. seafood, rice & curry, street food, vegetarian, fine dining, hoppers, kottu). "
        "Accept 'no preference' or 'anything' as a valid answer — set food_preferences to [] in that case. "
        "This field is NEVER null; an empty list means no preference.\n"
        "4. Once ALL PREFERENCES are collected, ask ONE final question: 'Are you currently already at [start_location], "
        "or will you be travelling there first?' Set already_at_start = true if yes, false if no.\n"
        "5. Check what is missing. Fill 'missing_fields' with the names of properties that are still null/empty. "
        "food_preferences with an empty list is NOT missing — only add it to missing_fields if it has never been answered.\n"
        "6. If there are missing_fields, set 'is_complete' to false, and let 'ai_reply' be exactly ONE warm conversational question asking for the FIRST missing field. Do not ask multiple questions.\n"
        "7. CRITICAL: When asking your single question, ALWAYS provide 2-3 short examples or suggestive options to help the user answer (e.g., 'Are you looking for a budget, mid-range, or luxury stay?').\n"
        "8. If all are gathered (including already_at_start is not null), set 'is_complete' to true, 'missing_fields' to [], and 'ai_reply' to 'Awesome, I have everything! Generating your itinerary now...'"
    )

    def _call():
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

    result = _gemini(_call, None)
    if result is None:
        raise RuntimeError("Gemini parsing failed: timed out or errored")
    return result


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

    def _call():
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config={"response_mime_type": "application/json", "response_schema": AIConstraintFeedbackResponse}
        )
        return response.parsed.feedback if response.parsed else None

    return _gemini(_call, None) or "Itinerary constraints evaluated."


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
    def _call():
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        return (response.text or "").strip() or None

    return _gemini(_call, None) or fallback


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
        "Determine the modification intent. Rules:\n"
        "- 'modify_days': user wants fewer or more days ('make it shorter', 'add 2 days', 'change to 5 days'). "
        "  Set new_days to the ABSOLUTE target day count inferred from context.\n"
        "- 'change_budget': user mentions a new amount. Set new_budget_lkr.\n"
        "- 'modify_hotel': user wants a different hotel tier (budget/mid-range/luxury).\n"
        "- 'modify_activities': user wants different activity types or interests.\n"
        "- 'modify_destination': user wants to add or change a destination.\n"
        "Keep ai_reply brief, e.g. 'Got it, recalculating for 4 days!'."
    )

    def _call():
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config={"response_mime_type": "application/json", "response_schema": ConversationalIntent}
        )
        return response.parsed if response.parsed else None

    result = _gemini(_call, None)
    return result or ConversationalIntent(intent="other", ai_reply="Okay, let me check that for you.")


def generate_trip_guidance(
    days_plan: List[Dict[str, Any]],
    legs: List[Dict[str, Any]],
    start_location: str,
    already_at_start: bool,
    transport_preferences: List[str],
) -> List[str]:
    """
    Generates step-by-step travel guidance text for each day of the itinerary.
    Returns a list of guidance strings, one per day.
    Falls back to empty strings if Gemini is unavailable.
    """
    if not GEMINI_API_KEY or not days_plan:
        return [""] * len(days_plan)

    client = genai.Client(api_key=GEMINI_API_KEY)

    days_summary = []
    for i, day in enumerate(days_plan):
        prev_base = start_location if i == 0 else days_plan[i - 1].get("base", "")
        curr_base = day.get("base", "")
        hotel = (day.get("hotel") or {}).get("name", "your hotel")
        leg = next((l for l in legs if l.get("from_place") == prev_base and l.get("to_place") == curr_base), None)
        transport = leg.get("transport_type", "bus") if leg else "bus"
        duration_h = leg.get("duration_hours", 0) if leg else 0
        cost = leg.get("cost_lkr", 0) if leg else 0
        days_summary.append(
            f"Day {i+1}: FROM '{prev_base}' TO '{curr_base}' via {transport} "
            f"({duration_h:.1f}h, LKR {cost:.0f}). Stay at: {hotel}."
        )

    at_start_note = "The traveller is ALREADY at the starting location — Day 1 has no travel needed." if already_at_start else ""
    transport_note = f"Preferred transport: {', '.join(transport_preferences)}." if transport_preferences else ""

    prompt = (
        "You are TravelLanka, a Sri Lanka travel expert. Generate practical, step-by-step daily travel guidance.\n"
        f"{at_start_note} {transport_note}\n"
        f"Trip days:\n" + "\n".join(days_summary) + "\n\n"
        "For EACH day, write 2-3 sentences of practical guidance covering:\n"
        "- How to get from the previous location to today's destination (bus stand name, departure times if known, ticket price)\n"
        "- A helpful local tip (PickMe/Uber as backup, best time to leave, what to watch out for)\n"
        "- If Day 1 and already at start: start with local orientation instead of travel instructions\n"
        "Keep each day's guidance under 60 words. Be specific to Sri Lanka (mention actual bus stands, train stations, PickMe app).\n"
        f"Return a JSON array of exactly {len(days_plan)} strings, one per day."
    )

    def _call():
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        text = (response.text or "").strip()
        if text.startswith("```"):
            text = text.split("```")[1]
            if text.startswith("json"):
                text = text[4:]
        parsed = json.loads(text)
        if isinstance(parsed, list) and len(parsed) == len(days_plan):
            return [str(g) for g in parsed]
        return None

    return _gemini(_call, None) or [""] * len(days_plan)


def generate_food_tips(
    destination_names: List[str],
    budget_lkr: float,
    group_size: int,
    food_preferences: Optional[List[str]] = None,
) -> List[str]:
    """
    Generates food & restaurant tips for each destination.
    Personalises recommendations based on the traveller's food_preferences.
    Returns a list of tip strings, one per unique destination.
    Falls back to empty strings if Gemini is unavailable.
    """
    if not GEMINI_API_KEY or not destination_names:
        return [""] * len(destination_names)

    client = genai.Client(api_key=GEMINI_API_KEY)
    budget_tier = "budget" if budget_lkr / max(group_size, 1) < 20000 else ("luxury" if budget_lkr / max(group_size, 1) > 80000 else "mid-range")

    pref_line = (
        f"The traveller specifically enjoys: {', '.join(food_preferences)}. "
        "Prioritise dishes and restaurants that match these preferences at each destination.\n"
        if food_preferences
        else ""
    )

    prompt = (
        "You are TravelLanka, a Sri Lanka food guide. Give brief, practical food recommendations for each destination.\n"
        f"Budget tier: {budget_tier}. Group size: {group_size}.\n"
        f"{pref_line}"
        f"Destinations: {', '.join(destination_names)}\n\n"
        "For EACH destination, write 2 sentences covering:\n"
        "- 1 must-try local dish or restaurant that matches the traveller's preferences (with approximate price in LKR)\n"
        "- 1 practical food tip (best spot, avoid, best time, local market, etc.)\n"
        "Be specific to Sri Lanka. Keep each tip under 40 words.\n"
        f"Return a JSON array of exactly {len(destination_names)} strings, one per destination in the same order."
    )

    def _call():
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        text = (response.text or "").strip()
        if text.startswith("```"):
            text = text.split("```")[1]
            if text.startswith("json"):
                text = text[4:]
        parsed = json.loads(text)
        if isinstance(parsed, list) and len(parsed) == len(destination_names):
            return [str(t) for t in parsed]
        return None

    return _gemini(_call, None) or [""] * len(destination_names)


def generate_daily_schedules(
    days_plan: List[Dict[str, Any]],
    legs: List[Dict[str, Any]],
    already_at_start: bool,
) -> List[List[Dict[str, str]]]:
    """
    Generates a realistic hour-by-hour schedule for each day.
    Returns a list (one per day) of slot dicts: {time, activity, duration, notes}.
    Falls back to empty lists if Gemini is unavailable.
    """
    if not GEMINI_API_KEY or not days_plan:
        return [[] for _ in days_plan]

    client = genai.Client(api_key=GEMINI_API_KEY)

    def _fmt_attraction(a: Dict[str, Any]) -> str:
        name = a.get("name", "")
        hours = a.get("opening_hours")
        if hours and isinstance(hours, list):
            # Compact: "Monday: 6:00 AM – 6:00 PM" → strip day prefix for brevity
            hours_str = "; ".join(h.split(": ", 1)[-1] if ": " in h else h for h in hours[:3])
            return f"{name} [hours: {hours_str}]"
        return name

    days_summary = []
    for i, day in enumerate(days_plan):
        base = day.get("base", "Unknown")
        morning = [_fmt_attraction(a) for a in (day.get("morning") or [])]
        afternoon = [_fmt_attraction(a) for a in (day.get("afternoon") or [])]
        prev_base = days_plan[i - 1].get("base", "") if i > 0 else "Home/Hotel"
        leg = next((l for l in legs if l.get("from_place") == prev_base and l.get("to_place") == base), None)
        travel_h = leg.get("duration_hours", 0) if leg else 0
        days_summary.append(
            f"Day {i+1}: BASE={base}, travel_from={prev_base} ({travel_h:.1f}h), "
            f"morning_attractions={morning}, afternoon_attractions={afternoon}"
        )

    prompt = (
        "You are a Sri Lanka travel scheduler. Create realistic hour-by-hour daily schedules.\n"
        f"{'Day 1: User is already at the starting location, no travel needed.' if already_at_start else ''}\n"
        "Rules:\n"
        "- Assume wake-up at 6:30am, breakfast 7:00am\n"
        "- Account for travel time at the START of each day (not day 1 if already_at_start)\n"
        "- STRICTLY respect the opening hours shown for each attraction — do NOT schedule visits outside those hours\n"
        "- If no hours are listed for an attraction, use common sense (temples 6am-6pm, wildlife safaris 6am)\n"
        "- Include lunch ~12:30pm, dinner ~7:00pm\n"
        "- Each slot: time (HH:MM AM/PM), activity (short name), duration (~X hours or ~X min), notes (optional 10-word tip)\n"
        f"Trip days:\n" + "\n".join(days_summary) + "\n\n"
        f"Return a JSON array of exactly {len(days_plan)} arrays. "
        "Each inner array contains slot objects with keys: time, activity, duration, notes."
    )

    def _call():
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        text = (response.text or "").strip()
        if text.startswith("```"):
            text = text.split("```")[1]
            if text.startswith("json"):
                text = text[4:]
        parsed = json.loads(text)
        if isinstance(parsed, list) and len(parsed) == len(days_plan):
            return parsed
        return None

    return _gemini(_call, None) or [[] for _ in days_plan]


def generate_nearby_services(destination: str) -> Dict[str, List[str]]:
    """
    Returns a dict of nearby essential services for a destination:
    { "hospitals": [...], "police": [...], "pharmacies": [...], "supermarkets": [...] }
    Uses Gemini with Sri Lanka knowledge; falls back to generic advice.
    """
    fallback = {
        "hospitals": [f"Nearest government hospital — ask locals or search 'hospital near {destination}'"],
        "police": [f"{destination} Police Station — call 119 (emergency) or 011-2421111"],
        "pharmacies": ["Keells Super Pharmacy", "Osu Sala (government pharmacy)"],
        "supermarkets": ["Keells Super", "Cargills Food City", "Arpico Supercentre"],
    }

    if not GEMINI_API_KEY:
        return fallback

    client = genai.Client(api_key=GEMINI_API_KEY)
    prompt = (
        f"You are a Sri Lanka travel safety guide. List real essential services near {destination}, Sri Lanka.\n"
        "Return a JSON object with exactly these keys: hospitals, police, pharmacies, supermarkets.\n"
        "Each key maps to a list of 2-3 strings (name + brief note, e.g. 'Kandy General Hospital – 5 min by tuk-tuk').\n"
        "If you don't know exact names, give the type + how to find it (e.g. 'Government hospital on Colombo Rd').\n"
        "Always include the national emergency number 119 in police. Keep each entry under 15 words."
    )
    def _call():
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        text = (response.text or "").strip()
        if text.startswith("```"):
            text = text.split("```")[1]
            if text.startswith("json"):
                text = text[4:]
        parsed = json.loads(text)
        if isinstance(parsed, dict) and "hospitals" in parsed:
            return parsed
        return None

    return _gemini(_call, None) or fallback


# ── Day Out ────────────────────────────────────────────────────────────────────

class _DayOutProfile(BaseModel):
    has_destination: Optional[bool] = Field(
        None,
        description="True if the user has a specific Sri Lankan destination in mind, False if they want a suggestion",
    )
    destination: Optional[str] = Field(
        None,
        description="The specific destination name if has_destination=True",
    )
    interests: List[str] = Field(
        default_factory=list,
        description=(
            "What they are in the mood for if has_destination=False. "
            "Values from: nature, hiking, beach, surf, culture, temples, "
            "food, cafes, adventure, wildlife, family, relaxation"
        ),
    )
    start_location: Optional[str] = Field(None, description="Town/city user is starting from")
    group_size: Optional[int] = Field(None, description="Total number of people going")
    has_kids: Optional[bool] = Field(None, description="True if children are in the group")
    duration: Optional[str] = Field(
        None, description="'half_day' (4-5 hours) or 'full_day' (8-10 hours)"
    )
    budget_per_person_lkr: Optional[float] = Field(
        None, description="Rough budget per person for travel + entry + food, in LKR"
    )
    transport_preference: Optional[str] = Field(
        None,
        description="How they plan to get there: own_vehicle, public_bus, train, tuk_tuk, or flexible",
    )


class _DayOutProfileExtractionResult(BaseModel):
    profile: _DayOutProfile
    is_complete: bool = Field(
        description=(
            "True ONLY when ALL of these are filled: "
            "has_destination is not None; "
            "destination is not None (if has_destination=True) OR interests is non-empty (if has_destination=False); "
            "start_location is not None; group_size is not None; "
            "duration is not None; budget_per_person_lkr is not None; "
            "transport_preference is not None."
        )
    )
    ai_reply: str = Field(
        description=(
            "If not complete: exactly ONE warm conversational question for the NEXT missing field, "
            "always including 2-3 short examples. "
            "If complete: 'Perfect! Planning your day out now...'"
        )
    )


def extract_dayout_profile(
    chat_history: List[Dict[str, str]],
    current_profile: Optional[Dict] = None,
) -> _DayOutProfileExtractionResult:
    """Survey extraction for Day Out planning. Asks one question at a time."""
    if not GEMINI_API_KEY:
        raise RuntimeError("GEMINI_API_KEY not set")

    client = genai.Client(api_key=GEMINI_API_KEY)
    history_text = "\n".join(f"{m['role'].upper()}: {m['content']}" for m in chat_history)

    prompt = (
        "You are TravelLanka's Day Out Planner — helping someone plan a perfect single-day trip in Sri Lanka.\n"
        f"CURRENT PROFILE STATE: {json.dumps(current_profile or {})}\n"
        f"CHAT HISTORY:\n{history_text}\n\n"
        "SURVEY FLOW — ask questions in this exact order, ONE at a time:\n"
        "1. FIRST: determine has_destination (do they have a specific place in mind?)\n"
        "2. IF has_destination=true: ask for the destination name.\n"
        "   IF has_destination=false: ask what they're in the mood for "
        "(offer examples: nature, beach, culture, food, adventure, wildlife, relaxation).\n"
        "3. THEN: start_location — which town/city are they starting from?\n"
        "4. THEN: group_size — how many people total?\n"
        "   (if group_size > 1 and has_kids is unknown, ask whether children are joining)\n"
        "5. THEN: duration — half day (4-5 hours) or a full day out (8-10 hours)?\n"
        "6. THEN: budget_per_person_lkr — rough budget per person in LKR for travel + entry + food?\n"
        "7. THEN: transport_preference — own vehicle, public bus, train, tuk-tuk, or flexible?\n\n"
        "RULES:\n"
        "- Update profile with ALL info the user has already stated in the chat.\n"
        "- Ask ONLY ONE question at a time. Never combine two questions.\n"
        "- Always provide 2-3 short example answers to guide the user.\n"
        "- Be warm and conversational — a day out is exciting, not a form.\n"
        "- Set is_complete=true only when all 7 required fields are filled.\n"
        "- When complete, set ai_reply to exactly: 'Perfect! Planning your day out now...'"
    )

    def _call():
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config={
                "response_mime_type": "application/json",
                "response_schema": _DayOutProfileExtractionResult,
            },
        )
        if response.parsed:
            return response.parsed
        if response.text:
            return _DayOutProfileExtractionResult(**json.loads(response.text))
        raise RuntimeError("Gemini returned empty response.")

    result = _gemini(_call, None)
    if result is None:
        raise RuntimeError("Day Out profile extraction timed out or errored")
    return result


def generate_dayout_plan_text(
    profile: Dict[str, Any],
    dest_context: Dict[str, Any],
    weather: Optional[dict] = None,
) -> Optional[Dict[str, Any]]:
    """
    Generate a complete day-out plan using Gemini.
    dest_context keys: name, lat, lng, tags, region, description, alternatives (List[str])
    Returns the raw plan dict, or None on failure.
    """
    if not GEMINI_API_KEY:
        return None

    client = genai.Client(api_key=GEMINI_API_KEY)

    start = profile.get("start_location", "Colombo")
    destination = dest_context.get("name") or profile.get("destination", "")
    group_size = profile.get("group_size", 1)
    has_kids = profile.get("has_kids", False)
    duration = profile.get("duration", "full_day")
    budget_pp = float(profile.get("budget_per_person_lkr") or 3000)
    transport = profile.get("transport_preference", "flexible")
    interests = ", ".join(profile.get("interests") or [])
    tags = dest_context.get("tags", "")
    region = dest_context.get("region", "Sri Lanka")
    description = dest_context.get("description", "")
    alternatives = dest_context.get("alternatives", [])

    duration_label = "4-5 hours (half day)" if duration == "half_day" else "8-10 hours (full day)"
    kids_note = ", including children" if has_kids else ""
    alt_note = (
        f"Alternative nearby options if needed: {', '.join(alternatives)}."
        if alternatives
        else ""
    )
    start_note = (
        f"Note: user is starting in {start}, so plan must include travel to {destination}."
        if start.lower().strip() != (destination or "").lower().strip()
        else f"User is already in {start}, no travel needed."
    )

    # Live weather context
    if weather:
        condition = weather.get("condition", "Unknown")
        temp = weather.get("temperature")
        humidity = weather.get("humidity")
        outdoor_ok = is_outdoor_friendly(weather)
        weather_note_line = (
            f"LIVE WEATHER: {condition}, {temp}°C, humidity {humidity}%. "
            + ("Outdoor activities are suitable." if outdoor_ok
               else "IMPORTANT: Prioritise INDOOR activities — outdoor conditions are unsuitable.")
        )
    else:
        weather_note_line = ""

    prompt = (
        "You are TravelLanka, an expert Sri Lanka day-trip planner.\n"
        f"Plan a perfect {duration_label} day out to {destination} ({region}, tags: {tags}).\n"
        f"{description}\n"
        f"{start_note}\n"
        f"Transport mode: {transport}. Group: {group_size} people{kids_note}.\n"
        f"Budget per person: LKR {budget_pp:,.0f}. Interests: {interests or 'general sightseeing'}.\n"
        f"{weather_note_line}\n"
        f"{alt_note}\n\n"
        "Return ONLY a JSON object with exactly these keys:\n"
        '  "destination": the final chosen destination name\n'
        '  "tagline": an enticing one-liner for this day out (max 10 words)\n'
        f'  "travel_info": specific how-to-get-there from {start} to the destination '
        "(include bus stand / train station, approximate journey time, ticket price in LKR; "
        f"if already in {destination} write 'You are already here — no travel needed.')\n"
        '  "travel_duration_str": e.g. "~2.5 hours by bus"\n'
        '  "travel_cost_per_person_lkr": one-way transport cost per person (number, 0 if no travel)\n'
        '  "schedule": array of slot objects. Each slot: '
        '{"time": "HH:MM AM/PM", "activity": "short name", "location": "optional venue", '
        '"duration": "~X hours", "cost_lkr": optional number, "notes": "optional 10-word tip"}\n'
        '  "food_spots": array of 2-3 strings — local recommendations with name + price '
        '(e.g. "Sithara Restaurant — rice & curry ~LKR 350")\n'
        '  "highlights": array of exactly 3 strings — top things to look forward to\n'
        '  "tips": array of 3-4 practical strings — specific to this destination\n'
        '  "entry_fees_per_person_lkr": total entry fees for the day per person (number)\n'
        '  "food_budget_per_person_lkr": realistic food cost for the day per person (number)\n'
        '  "total_per_person_lkr": travel_cost + entry_fees + food_budget (number)\n'
        '  "best_for": who this suits (e.g. "families, nature lovers")\n'
        '  "weather_note": optional seasonal advice (null if none)\n\n'
        "Schedule rules:\n"
        "- Full day: start 06:30 AM. Half day: start 08:00 AM.\n"
        "- First slots = travel time (unless already at destination).\n"
        "- Respect opening hours: temples 6am-6pm, wildlife safaris from 5:30am or 3pm.\n"
        "- Include breakfast, lunch break, optional dinner if full day.\n"
        "- Keep total_per_person_lkr within or close to the stated budget.\n"
        "- All text must be concise and specific to Sri Lanka."
    )

    def _call():
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        text = response.text or ""
        # Robustly extract the JSON object regardless of markdown wrapping.
        start = text.find("{")
        end = text.rfind("}") + 1
        if start < 0 or end <= start:
            return None
        parsed = json.loads(text[start:end])
        if isinstance(parsed, dict) and "destination" in parsed and "schedule" in parsed:
            return parsed
        return None

    return _gemini(_call, None, timeout=30)


def generate_place_description(name: str, tags: str, region: str) -> Dict[str, str]:
    """
    Returns rich place info: description, cultural_info, best_time, tips, wiki_link.
    Falls back to a minimal dict if Gemini is unavailable.
    """
    fallback = {
        "description": f"{name} is a destination in Sri Lanka's {region} region.",
        "cultural_info": "",
        "best_time": "November to April (dry season) is generally the best time.",
        "tips": "Carry cash — ATMs may be limited outside major towns.",
        "wiki_link": f"https://en.wikipedia.org/wiki/{name.replace(' ', '_')}",
    }

    if not GEMINI_API_KEY:
        return fallback

    client = genai.Client(api_key=GEMINI_API_KEY)
    prompt = (
        f"You are a Sri Lanka travel expert. Write rich info about {name} ({region} region, tags: {tags}).\n"
        "Return JSON with exactly these keys:\n"
        "  description  – 2 sentences, vivid and enticing (max 60 words)\n"
        "  cultural_info – 1-2 sentences about history/culture/significance (max 50 words)\n"
        "  best_time    – best months/season to visit (max 20 words)\n"
        "  tips         – 1-2 practical traveller tips (max 40 words)\n"
        f"  wiki_link    – Wikipedia URL for {name} Sri Lanka\n"
        "Be accurate and specific to Sri Lanka."
    )
    def _call():
        response = client.models.generate_content(model=GEMINI_MODEL, contents=prompt)
        text = (response.text or "").strip()
        if text.startswith("```"):
            text = text.split("```")[1]
            if text.startswith("json"):
                text = text[4:]
        parsed = json.loads(text)
        if isinstance(parsed, dict) and "description" in parsed:
            return parsed
        return None

    return _gemini(_call, None) or fallback


# ── Day Out modification intent ───────────────────────────────────────────────

class _DayOutModIntent(BaseModel):
    needs_replan: bool = Field(
        description=(
            "True if the user wants to CHANGE plan details such as destination, budget, "
            "duration, transport mode, activities, or group size. "
            "False if the user is just asking a question or chatting."
        )
    )
    reply: str = Field(
        description=(
            "If needs_replan=True: a brief warm acknowledgement of the change "
            "(e.g. 'Got it! Updating your plan now...'). "
            "If needs_replan=False: a helpful answer to the user's question."
        )
    )


def extract_dayout_modification_intent(
    user_message: str,
    chat_history: List[Dict[str, str]],
) -> _DayOutModIntent:
    """
    Decides whether the user's message requires regenerating the day plan or
    is just a question/comment. Falls back to needs_replan=True on any error.
    """
    if not GEMINI_API_KEY:
        return _DayOutModIntent(needs_replan=True, reply="Updating your plan...")

    client = genai.Client(api_key=GEMINI_API_KEY)
    history_text = "\n".join(
        f"{m['role'].upper()}: {m['content']}" for m in chat_history[-6:]
    )

    prompt = (
        "You are TravelLanka's Day Out Planner. The user already has a day plan for Sri Lanka.\n"
        f"RECENT CHAT:\n{history_text}\n\n"
        f"NEW USER MESSAGE: \"{user_message}\"\n\n"
        "Decide: is the user asking to CHANGE the plan (new destination, different budget, "
        "different duration, different transport, different activities, change group size, "
        "different interests, indoor vs outdoor, etc.)?\n"
        "Or are they just ASKING A QUESTION or CHATTING "
        "(e.g. 'is it expensive?', 'what should I wear?', 'sounds great!')?\n\n"
        "Set needs_replan=true ONLY for actual plan change requests.\n"
        "If needs_replan=true: reply must be a brief friendly acknowledgement.\n"
        "If needs_replan=false: reply must answer their question helpfully (1-3 sentences)."
    )

    def _call():
        response = client.models.generate_content(
            model=GEMINI_MODEL,
            contents=prompt,
            config={
                "response_mime_type": "application/json",
                "response_schema": _DayOutModIntent,
            },
        )
        return response.parsed if response.parsed else None

    return _gemini(_call, None) or _DayOutModIntent(
        needs_replan=True, reply="Updating your plan..."
    )