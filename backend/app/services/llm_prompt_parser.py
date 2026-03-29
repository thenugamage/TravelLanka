from __future__ import annotations

from typing import List
from pydantic import BaseModel, Field
from google import genai

from app.core.config import GEMINI_API_KEY, GEMINI_MODEL

class ParsedItineraryPrompt(BaseModel):
    days: int = Field(description="Number of days for the trip, typically between 1 and 14.")
    budget_lkr: float = Field(description="Total budget for the trip in Sri Lankan Rupees (LKR).")
    group_size: int = Field(description="Number of people traveling, typically between 1 and 20.")
    interests: List[str] = Field(default_factory=list, description="List of user interests (e.g., beaches, culture, hiking).")
    start_location: str = Field(description="The starting city in Sri Lanka (e.g., Colombo, Kandy).")

def parse_prompt_with_llm(text: str) -> ParsedItineraryPrompt:
    if not GEMINI_API_KEY:
        raise RuntimeError("GEMINI_API_KEY not set")

    # Use the newer google-genai Client
    client = genai.Client(api_key=GEMINI_API_KEY)
    
    prompt = (
        f"You are a travel request parser for Sri Lanka.\n"
        f"Extract the following details from the user text: {text}\n"
        f"If missing values, use these defaults: days=3, group_size=1, budget_lkr=50000, "
        f"start_location='Colombo', interests=[]"
    )

    response = client.models.generate_content(
        model=GEMINI_MODEL,
        contents=prompt,
        config={
            "response_mime_type": "application/json",
            "response_schema": ParsedItineraryPrompt
        }
    )

    if response.parsed:
        return response.parsed
    else:
        raise RuntimeError("Gemini parsing failed to produce valid structured output.")