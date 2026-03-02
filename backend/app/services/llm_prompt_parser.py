from __future__ import annotations

from typing import List
from pydantic import BaseModel, Field
from openai import OpenAI

from app.core.config import OPENAI_API_KEY, OPENAI_MODEL


class ParsedItineraryPrompt(BaseModel):
    days: int = Field(ge=1, le=14)
    budget_lkr: float = Field(gt=0)
    group_size: int = Field(ge=1, le=20)
    interests: List[str] = Field(default_factory=list)
    start_location: str = Field(min_length=2)


def parse_prompt_with_llm(text: str) -> ParsedItineraryPrompt:
    if not OPENAI_API_KEY:
        raise RuntimeError("OPENAI_API_KEY not set")

    client = OpenAI(api_key=OPENAI_API_KEY)

    # ✅ Structured outputs via chat.completions.parse (official docs pattern)
    completion = client.chat.completions.parse(
        model=OPENAI_MODEL,
        messages=[
            {
                "role": "system",
                "content": (
                    "You are a travel request parser for Sri Lanka. "
                    "Return ONLY JSON that matches the schema. "
                    "If missing values: days=3, group_size=1, budget_lkr=50000, "
                    "start_location='Colombo', interests=[]."
                ),
            },
            {"role": "user", "content": text},
        ],
        response_format=ParsedItineraryPrompt,
    )

    parsed = completion.choices[0].message.parsed
    if not parsed:
        raise RuntimeError("LLM parsing failed")
    return parsed