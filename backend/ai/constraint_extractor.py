"""
Enhanced Constraint Extraction Module (Week 3).
Improved extraction with validation and completeness checking.
"""
import json
import re
from typing import Dict, Any, Optional, Tuple
from datetime import datetime, timedelta

from config import settings
from ai.prompt_templates import CONSTRAINT_EXTRACTION_PROMPT_V2


class ConstraintExtractor:
    """
    Enhanced constraint extractor with validation and completeness checking.
    Extracts structured travel constraints from natural conversation.
    """
    
    def __init__(self, ai_provider: str = None):
        """
        Initialize the constraint extractor.
        
        Args:
            ai_provider: 'openai' or 'gemini', defaults to config setting
        """
        self.ai_provider = ai_provider or settings.AI_PROVIDER
        self.client = None
        
        # Initialize the appropriate AI client
        if self.ai_provider == "openai":
            self._init_openai()
        elif self.ai_provider == "gemini":
            self._init_gemini()
        else:
            raise ValueError(f"Unsupported AI provider: {self.ai_provider}")
    
    def _init_openai(self):
        """Initialize OpenAI client."""
        try:
            import openai
            openai.api_key = settings.OPENAI_API_KEY
            self.client = openai
        except ImportError:
            raise ImportError("OpenAI package not installed. Run: pip install openai")
    
    def _init_gemini(self):
        """Initialize Google Gemini client."""
        try:
            import google.generativeai as genai
            genai.configure(api_key=settings.GEMINI_API_KEY)
            self.client = genai.GenerativeModel(settings.GEMINI_MODEL)
        except ImportError:
            raise ImportError("Google Generative AI package not installed. Run: pip install google-generativeai")
    
    def extract_constraints(
        self, 
        conversation_history: list[Dict[str, str]],
        existing_constraints: Dict[str, Any] = None
    ) -> Tuple[Dict[str, Any], bool]:
        """
        Extract travel constraints from conversation history.
        
        Args:
            conversation_history: List of message dicts with 'role' and 'content'
            existing_constraints: Previously extracted constraints to merge with
        
        Returns:
            Tuple of (constraints dict, is_complete boolean)
        
        ACADEMIC NOTE: This method now returns a completeness flag to indicate
        whether we have enough information to generate an itinerary.
        """
        # Format conversation history for prompt
        formatted_history = self._format_conversation(conversation_history)
        
        # Create the prompt
        prompt = CONSTRAINT_EXTRACTION_PROMPT_V2.format(
            conversation_history=formatted_history,
            existing_constraints=json.dumps(existing_constraints or {}, indent=2)
        )
        
        # Call AI to extract constraints
        response_text = self._call_ai(prompt)
        
        # Parse JSON response
        extracted = self._parse_json_response(response_text)
        
        # Merge with existing constraints
        if existing_constraints:
            constraints = self._merge_constraints(existing_constraints, extracted)
        else:
            constraints = extracted
        
        # Validate and clean constraints
        constraints = self._validate_constraints(constraints)
        
        # Check completeness
        is_complete = self._check_completeness(constraints)
        
        return constraints, is_complete
    
    def _format_conversation(self, messages: list[Dict[str, str]]) -> str:
        """Format conversation history for the prompt."""
        formatted = []
        for msg in messages:
            role = msg.get("role", "user")
            content = msg.get("content", "")
            formatted.append(f"{role.upper()}: {content}")
        return "\n".join(formatted)
    
    def _call_ai(self, prompt: str) -> str:
        """
        Call the AI provider to generate response.
        
        Args:
            prompt: The prompt to send to the AI
        
        Returns:
            AI response text
        """
        if self.ai_provider == "openai":
            response = self.client.chat.completions.create(
                model=settings.OPENAI_MODEL,
                messages=[
                    {"role": "system", "content": "You are a constraint extraction system. Return only valid JSON with extracted travel constraints."},
                    {"role": "user", "content": prompt}
                ],
                temperature=0.1,  # Low temperature for consistent extraction
                max_tokens=1500
            )
            return response.choices[0].message.content
        
        elif self.ai_provider == "gemini":
            response = self.client.generate_content(prompt)
            return response.text
        
        else:
            raise ValueError(f"Unsupported AI provider: {self.ai_provider}")
    
    def _parse_json_response(self, response: str) -> Dict[str, Any]:
        """
        Parse JSON from AI response.
        Handles cases where AI might include extra text.
        """
        # Try to find JSON in the response
        json_match = re.search(r'\{.*\}', response, re.DOTALL)
        if json_match:
            json_str = json_match.group(0)
            try:
                return json.loads(json_str)
            except json.JSONDecodeError as e:
                print(f"JSON decode error: {e}")
                return {}
        else:
            print("No JSON found in response")
            return {}
    
    def _merge_constraints(
        self, 
        existing: Dict[str, Any], 
        new: Dict[str, Any]
    ) -> Dict[str, Any]:
        """
        Merge existing and newly extracted constraints.
        New values override existing, but lists are merged.
        """
        merged = existing.copy()
        
        for key, value in new.items():
            if value is not None and value != "" and value != []:
                # For lists, merge and deduplicate
                if isinstance(value, list) and isinstance(merged.get(key), list):
                    merged[key] = list(set(merged[key] + value))
                else:
                    merged[key] = value
        
        return merged
    
    def _validate_constraints(self, constraints: Dict[str, Any]) -> Dict[str, Any]:
        """
        Validate and clean extracted constraints.
        Ensures data types are correct and values are reasonable.
        """
        validated = self._get_default_constraints()
        
        # Budget validation
        if constraints.get("budget_lkr"):
            budget = constraints["budget_lkr"]
            if isinstance(budget, (int, float)) and budget > 0:
                validated["budget_lkr"] = int(budget)
        
        # Duration validation
        if constraints.get("duration_days"):
            duration = constraints["duration_days"]
            if isinstance(duration, (int, float)) and 1 <= duration <= 60:
                validated["duration_days"] = int(duration)
        
        # Date validation
        for date_field in ["start_date", "end_date"]:
            if constraints.get(date_field):
                # Accept ISO format or parse common formats
                validated[date_field] = str(constraints[date_field])
        
        # String fields
        for field in ["start_location", "accommodation_level", "travel_style", "transport_mode"]:
            if constraints.get(field):
                validated[field] = str(constraints[field])
        
        # List fields
        for field in ["interests", "must_visit", "special_requirements", "preferred_places"]:
            if constraints.get(field) and isinstance(constraints[field], list):
                validated[field] = constraints[field]
        
        # Group size
        if constraints.get("group_size"):
            group_size = constraints["group_size"]
            if isinstance(group_size, (int, float)) and group_size > 0:
                validated["group_size"] = int(group_size)
        
        return validated
    
    def _check_completeness(self, constraints: Dict[str, Any]) -> bool:
        """
        Check if we have enough constraints to generate an itinerary.
        
        Required for itinerary generation:
        - budget_lkr
        - duration_days
        - At least one interest OR must_visit location
        
        Returns:
            True if constraints are sufficient for itinerary generation
        """
        has_budget = constraints.get("budget_lkr") is not None and constraints["budget_lkr"] > 0
        has_duration = constraints.get("duration_days") is not None and constraints["duration_days"] > 0
        has_interests = len(constraints.get("interests", [])) > 0 or len(constraints.get("must_visit", [])) > 0
        
        return has_budget and has_duration and has_interests
    
    def _get_default_constraints(self) -> Dict[str, Any]:
        """Return default constraint structure."""
        return {
            "budget_lkr": None,
            "duration_days": None,
            "start_date": None,
            "end_date": None,
            "start_location": "Colombo",
            "interests": [],
            "must_visit": [],
            "preferred_places": [],
            "accommodation_level": None,
            "travel_style": "moderate",
            "transport_mode": "mixed",
            "group_size": 1,
            "special_requirements": []
        }
    
    def get_missing_constraints(self, constraints: Dict[str, Any]) -> list[str]:
        """
        Get list of missing critical constraints.
        
        Args:
            constraints: Current constraints
        
        Returns:
            List of missing constraint names
        """
        missing = []
        
        if not constraints.get("budget_lkr"):
            missing.append("budget")
        if not constraints.get("duration_days"):
            missing.append("duration")
        if not constraints.get("interests") and not constraints.get("must_visit"):
            missing.append("interests or destinations")
        
        return missing
