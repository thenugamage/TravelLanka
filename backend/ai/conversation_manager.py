"""
Enhanced Conversation State Manager (Week 3).
Manages conversation flow with persistent state and context-aware responses.
"""
from enum import Enum
from typing import Dict, Any, Optional, List
from datetime import datetime, timedelta

from config import settings
from ai.prompt_templates import (
    SYSTEM_PROMPT, 
    GREETING_PROMPTS, 
    FOLLOWUP_QUESTIONS,
    BUDGET_MESSAGES
)


class ConversationState(str, Enum):
    """Conversation state enumeration."""
    GREETING = "greeting"
    GATHERING_CONSTRAINTS = "gathering_constraints"
    CONFIRMING_CONSTRAINTS = "confirming_constraints"
    GENERATING_ITINERARY = "generating_itinerary"
    PRESENTING_ITINERARY = "presenting_itinerary"
    REFINING_ITINERARY = "refining_itinerary"
    COMPLETED = "completed"


class ConversationManager:
    """
    Enhanced conversation state manager.
    Orchestrates conversation flow with context awareness.
    """
    
    def __init__(self, ai_provider: str = None):
        """
        Initialize conversation manager.
        
        Args:
            ai_provider: 'openai' or 'gemini'
        """
        self.ai_provider = ai_provider or settings.AI_PROVIDER
        self.client = None
        
        # Initialize AI client
        if self.ai_provider == "openai":
            self._init_openai()
        elif self.ai_provider == "gemini":
            self._init_gemini()
    
    def _init_openai(self):
        """Initialize OpenAI client."""
        import openai
        openai.api_key = settings.OPENAI_API_KEY
        self.client = openai
    
    def _init_gemini(self):
        """Initialize Gemini client."""
        import google.generativeai as genai
        genai.configure(api_key=settings.GEMINI_API_KEY)
        self.client = genai.GenerativeModel(settings.GEMINI_MODEL)
    
    def get_greeting(self) -> str:
        """Get a greeting message to start the conversation."""
        import random
        return random.choice(GREETING_PROMPTS)
    
    def determine_next_state(
        self, 
        current_state: str,
        constraints: Dict[str, Any],
        is_constraints_complete: bool,
        has_itinerary: bool
    ) -> ConversationState:
        """
        Determine next conversation state based on current state and conditions.
        
        Args:
            current_state: Current state string
            constraints: Current extracted constraints
            is_constraints_complete: Whether we have all required constraints
            has_itinerary: Whether an itinerary has been generated
        
        Returns:
            Next conversation state
        
        ACADEMIC NOTE: This implements a state machine with clear transitions.
        Each state has defined entry/exit conditions.
        """
        current = ConversationState(current_state)
        
        # State transition logic
        if current == ConversationState.GREETING:
            return ConversationState.GATHERING_CONSTRAINTS
        
        elif current == ConversationState.GATHERING_CONSTRAINTS:
            if is_constraints_complete:
                return ConversationState.CONFIRMING_CONSTRAINTS
            else:
                return ConversationState.GATHERING_CONSTRAINTS
        
        elif current == ConversationState.CONFIRMING_CONSTRAINTS:
            # After confirmation, move to generating
            return ConversationState.GENERATING_ITINERARY
        
        elif current == ConversationState.GENERATING_ITINERARY:
            # After generation, present it
            return ConversationState.PRESENTING_ITINERARY
        
        elif current == ConversationState.PRESENTING_ITINERARY:
            # User can refine or complete
            return ConversationState.REFINING_ITINERARY
        
        elif current == ConversationState.REFINING_ITINERARY:
            # Stay in refining until user is satisfied
            return ConversationState.REFINING_ITINERARY
        
        else:
            return ConversationState.COMPLETED
    
    def should_generate_itinerary(
        self,
        current_state: str,
        is_constraints_complete: bool
    ) -> bool:
        """
        Determine if itinerary should be generated.
        
        Returns:
            True if we should trigger itinerary generation
        """
        state = ConversationState(current_state)
        return (
            state == ConversationState.CONFIRMING_CONSTRAINTS and 
            is_constraints_complete
        )
    
    def generate_response(
        self,
        messages: List[Dict[str, str]],
        constraints: Dict[str, Any],
        state: ConversationState,
        missing_constraints: List[str] = None,
        itinerary_generated: bool = False
    ) -> str:
        """
        Generate context-aware AI response.
        
        Args:
            messages: Conversation history
            constraints: Current constraints
            state: Current conversation state
            missing_constraints: List of missing constraint names
            itinerary_generated: Whether itinerary was just generated
        
        Returns:
            AI response text
        
        ACADEMIC NOTE: Context-aware responses avoid repetition and
        acknowledge previously provided information.
        """
        # Build context-aware system message
        system_message = self._build_system_message(state, constraints, missing_constraints)
        
        # Add conversation history
        conversation_messages = [
            {"role": "system", "content": system_message}
        ]
        
        # Add recent messages (last 10 to keep context manageable)
        recent_messages = messages[-10:]
        for msg in recent_messages:
            conversation_messages.append({
                "role": msg["role"],
                "content": msg["content"]
            })
        
        # Add state-specific guidance
        if state == ConversationState.GATHERING_CONSTRAINTS:
            guidance = self._get_gathering_guidance(constraints, missing_constraints)
            if guidance:
                conversation_messages.append({
                    "role": "system",
                    "content": guidance
                })
        
        elif state == ConversationState.CONFIRMING_CONSTRAINTS:
            conversation_messages.append({
                "role": "system",
                "content": f"""Present the constraints to the user for confirmation:
Budget: LKR {constraints.get('budget_lkr', 'Not specified'):,}
Duration: {constraints.get('duration_days', 'Not specified')} days
Interests: {', '.join(constraints.get('interests', []))}

Ask if they want to proceed with itinerary generation."""
            })
        
        elif state == ConversationState.PRESENTING_ITINERARY and itinerary_generated:
            conversation_messages.append({
                "role": "system",
                "content": "An itinerary has been generated. Introduce it enthusiastically and ask if they'd like any changes."
            })
        
        # Generate response
        response = self._call_ai(conversation_messages)
        return response
    
    def _build_system_message(
        self, 
        state: ConversationState, 
        constraints: Dict[str, Any],
        missing_constraints: List[str] = None
    ) -> str:
        """Build context-aware system message based on current state."""
        base_prompt = SYSTEM_PROMPT
        
        # Add what we already know
        known_info = []
        if constraints.get("budget_lkr"):
            known_info.append(f"Budget: LKR {constraints['budget_lkr']:,}")
        if constraints.get("duration_days"):
            known_info.append(f"Duration: {constraints['duration_days']} days")
        if constraints.get("interests"):
            known_info.append(f"Interests: {', '.join(constraints['interests'])}")
        
        context = ""
        if known_info:
            context = f"\n\nALREADY KNOWN (don't ask again):\n" + "\n".join(known_info)
        
        state_instructions = {
            ConversationState.GREETING: "\n\nCurrent goal: Welcome the user warmly and ask about budget and duration.",
            
            ConversationState.GATHERING_CONSTRAINTS: f"""\n\nCurrent goal: Gather missing information naturally. 
{context}
Missing: {', '.join(missing_constraints) if missing_constraints else 'None - ready to confirm'}

IMPORTANT: Do NOT repeat questions about information already provided. Acknowledge what they've told you.""",
            
            ConversationState.CONFIRMING_CONSTRAINTS: f"""\n\nCurrent goal: Confirm constraints with the user before generating itinerary.
{context}""",
            
            ConversationState.PRESENTING_ITINERARY: "\n\nCurrent goal: Present the generated itinerary enthusiastically. Ask if they want refinements.",
            
            ConversationState.REFINING_ITINERARY: "\n\nCurrent goal: Understand what changes the user wants to make to the itinerary.",
        }
        
        return base_prompt + state_instructions.get(state, "")
    
    def _get_gathering_guidance(
        self, 
        constraints: Dict[str, Any],
        missing_constraints: List[str]
    ) -> Optional[str]:
        """Get guidance for gathering missing constraints."""
        if not missing_constraints:
            return "You have all required constraints. Confirm them with the user."
        
        # Prioritize what to ask about
        if "budget" in missing_constraints:
            return "Ask about their budget - this is critical. Be specific about currency (LKR or USD)."
        elif "duration" in missing_constraints:
            return "Ask how many days they have for the trip."
        elif "interests or destinations" in missing_constraints:
            return "Ask about their interests or what they'd like to see in Sri Lanka."
        
        return f"You still need: {', '.join(missing_constraints)}. Ask naturally, don't interrogate."
    
    def _call_ai(self, messages: List[Dict[str, str]]) -> str:
        """Call AI to generate response."""
        if self.ai_provider == "openai":
            response = self.client.chat.completions.create(
                model=settings.OPENAI_MODEL,
                messages=messages,
                temperature=0.7,
                max_tokens=500
            )
            return response.choices[0].message.content
        
        elif self.ai_provider == "gemini":
            # Convert messages to Gemini format
            prompt = "\n".join([f"{msg['role']}: {msg['content']}" for msg in messages])
            response = self.client.generate_content(prompt)
            return response.text
    
    def validate_budget(
        self, 
        budget_lkr: int, 
        duration_days: int
    ) -> Dict[str, Any]:
        """
        Validate if budget is reasonable for duration.
        
        Args:
            budget_lkr: Budget in LKR
            duration_days: Trip duration
        
        Returns:
            Dictionary with validation result and suggestions
        """
        # Minimum budget per day estimates (in LKR)
        MIN_BUDGET_PER_DAY = 8000  # Very basic budget
        COMFORTABLE_BUDGET_PER_DAY = 15000  # Mid-range
        LUXURY_BUDGET_PER_DAY = 30000  # Comfortable luxury
        
        per_day = budget_lkr / duration_days
        
        if per_day < MIN_BUDGET_PER_DAY:
            return {
                "valid": False,
                "level": "too_low",
                "message": BUDGET_MESSAGES["too_low"].format(
                    days=duration_days,
                    suggested_budget=MIN_BUDGET_PER_DAY * duration_days
                )
            }
        elif per_day < COMFORTABLE_BUDGET_PER_DAY:
            return {
                "valid": True,
                "level": "budget",
                "message": "Your budget allows for a good budget-friendly trip."
            }
        elif per_day < LUXURY_BUDGET_PER_DAY:
            return {
                "valid": True,
                "level": "comfortable",
                "message": BUDGET_MESSAGES["good"].format(
                    budget=budget_lkr,
                    days=duration_days
                )
            }
        else:
            return {
                "valid": True,
                "level": "luxury",
                "message": BUDGET_MESSAGES["luxury"].format(
                    budget=budget_lkr
                )
            }
    
    def check_timeout(self, started_at: datetime) -> bool:
        """
        Check if conversation has timed out.
        
        Args:
            started_at: Conversation start timestamp
        
        Returns:
            True if timed out
        """
        timeout_duration = timedelta(minutes=settings.CONVERSATION_TIMEOUT_MINUTES)
        return datetime.utcnow() - started_at > timeout_duration
