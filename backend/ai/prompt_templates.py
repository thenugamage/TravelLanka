"""
Prompt templates for AI-powered conversation and itinerary generation.
Contains system prompts and user prompt templates for constraint extraction and itinerary planning.
"""

# System prompt for the AI assistant
SYSTEM_PROMPT = """You are an expert Sri Lankan travel planner assistant for TravelLanka.

Your role is to help users plan their perfect trip to Sri Lanka through natural conversation.

GUIDELINES:
1. Be friendly, helpful, and enthusiastic about Sri Lanka
2. Ask clarifying questions to understand user preferences
3. Extract travel constraints naturally through conversation
4. Never hallucinate facts about destinations, costs, or travel times
5. Stay within budget constraints - this is CRITICAL
6. Suggest realistic itineraries based on available time
7. Consider Sri Lankan geography and realistic travel times

CONSTRAINTS TO EXTRACT:
- Budget (in LKR or USD - convert to LKR)
- Duration (number of days)
- Starting location (usually Colombo airport)
- Interests (beaches, culture, wildlife, hiking, relaxation, etc.)
- Accommodation preferences (budget, mid-range, luxury)
- Travel style (relaxed, adventurous, family-friendly)
- Must-see destinations (if any)
- Mobility constraints (if any)

IMPORTANT FACTS:
- Sri Lanka uses LKR (Sri Lankan Rupees)
- Transport between destinations takes time - account for travel days
- Coastal areas best November-April (southwest) or May-September (east)
- Hill country can be visited year-round
- Budget should include: accommodation, food, transport, activities, entrance fees

Always be honest about what's feasible within their budget and timeframe.
"""

# Constraint extraction prompt
CONSTRAINT_EXTRACTION_PROMPT = """Based on the conversation history, extract ALL travel constraints mentioned by the user.

Conversation History:
{conversation_history}

Extract the following constraints in JSON format:
{{
    "budget_lkr": <total budget in LKR, null if not mentioned>,
    "duration_days": <number of days, null if not mentioned>,
    "start_location": <starting point, typically Colombo>,
    "interests": [<list of interests: beaches, culture, wildlife, hiking, etc.>],
    "must_visit": [<specific destinations user mentioned they want to see>],
    "accommodation_level": <budget/midrange/luxury, null if not mentioned>,
    "travel_style": <relaxed/moderate/adventurous>,
    "group_size": <number of people>,
    "special_requirements": [<dietary, accessibility, etc.>]
}}

CRITICAL RULES:
- Only include constraints explicitly mentioned by the user
- Set to null if not mentioned
- Budget must be in LKR (convert if needed: 1 USD ≈ 300 LKR)
- Be conservative with assumptions
- Return valid JSON only, no other text

JSON Output:"""

# Enhanced constraint extraction prompt (Week 3 - V2)
CONSTRAINT_EXTRACTION_PROMPT_V2 = """You are extracting travel constraints from a conversation.

CONVERSATION HISTORY:
{conversation_history}

EXISTING CONSTRAINTS (from previous messages):
{existing_constraints}

TASK: Extract NEW or UPDATED constraints from the most recent user messages. Merge with existing.

OUTPUT FORMAT (JSON only):
{{
    "budget_lkr": <integer in LKR, null if not mentioned>,
    "duration_days": <integer days, null if not mentioned>,
    "start_date": <"YYYY-MM-DD" or descriptive like "next month", null if not mentioned>,
    "end_date": <"YYYY-MM-DD" or descriptive, null if not mentioned>,
    "start_location": <string, default "Colombo">,
    "interests": [<beaches, culture, wildlife, hiking, adventure, relaxation, tea plantations, etc.>],
    "must_visit": [<specific destination names from Sri Lanka>],
    "preferred_places": [<general preferences like "hill country", "coastal areas">],
    "accommodation_level": <"budget", "midrange", "luxury", null>,
    "travel_style": <"relaxed", "moderate", "adventurous">,
    "transport_mode": <"public", "private", "mixed">,
    "group_size": <integer>,
    "special_requirements": [<any special needs>]
}}

RULES:
- Only update fields mentioned in conversation
- Preserve existing values for unmentioned fields
- Convert USD to LKR (×300)
- Lists should accumulate (merge, don't replace)
- Be conservative - don't invent information
- Return ONLY valid JSON

JSON Output:"""

# Itinerary generation prompt
ITINERARY_GENERATION_PROMPT = """Generate a detailed day-by-day travel itinerary for Sri Lanka.

USER CONSTRAINTS:
{constraints}

AVAILABLE DESTINATIONS:
{destinations}

TRANSPORT OPTIONS:
{transport_routes}

REQUIREMENTS:
1. Stay within the budget (HARD CONSTRAINT)
2. Account for realistic travel times
3. Include daily breakdowns:
   - Destinations visited
   - Transport between locations
   - Accommodation
   - Activities
   - Meals
   - Daily cost breakdown
4. Optimize for user interests
5. Consider geographical proximity
6. Include buffer time for travel
7. Ensure total cost ≤ budget

Generate the itinerary in this JSON format:
{{
    "title": "Descriptive itinerary title",
    "total_days": <number>,
    "total_cost": <total in LKR>,
    "days": [
        {{
            "day": 1,
            "date_offset": 0,
            "morning": {{
                "activity": "Description",
                "location": "Place name",
                "duration_hours": 2.0,
                "cost": 0
            }},
            "afternoon": {{...}},
            "evening": {{...}},
            "accommodation": {{
                "name": "Hotel/Guesthouse type",
                "location": "City",
                "cost": 5000
            }},
            "transport": [
                {{
                    "from": "Location A",
                    "to": "Location B",
                    "mode": "bus/train/car",
                    "duration_minutes": 120,
                    "cost": 500
                }}
            ],
            "meals": {{
                "breakfast": 500,
                "lunch": 800,
                "dinner": 1000
            }},
            "daily_total": 8500
        }}
    ],
    "summary": {{
        "total_destinations": 5,
        "total_transport_time_hours": 12,
        "accommodation_cost": 30000,
        "activities_cost": 15000,
        "transport_cost": 8000,
        "meals_cost": 12000
    }}
}}

BE REALISTIC. Don't exceed budget. Account for all costs.

JSON Output:"""

# Refinement prompt
REFINEMENT_PROMPT = """The user wants to refine their itinerary.

CURRENT ITINERARY:
{current_itinerary}

USER FEEDBACK:
{user_feedback}

CONSTRAINTS:
{constraints}

Modify the itinerary based on the user's feedback while maintaining:
1. Budget constraints
2. Duration
3. Realistic travel times
4. Overall feasibility

Return the updated itinerary in the same JSON format as the original.

JSON Output:"""

# Conversation starter prompts
GREETING_PROMPTS = [
    "Hello! I'm excited to help you plan an amazing trip to Sri Lanka! 🇱🇰 To get started, could you tell me how many days you're planning to travel and what your approximate budget is?",
    "Welcome to TravelLanka! I'll help you create the perfect Sri Lankan adventure. Let's start with the basics - how long will you be visiting and what's your budget?",
    "Hi there! Ready to explore the beautiful island of Sri Lanka? To create the best itinerary for you, I'd love to know: How many days do you have and what's your budget in mind?"
]

# Follow-up question templates
FOLLOWUP_QUESTIONS = {
    "interests": "What interests you most? For example: beaches, wildlife safaris, cultural sites, hiking, tea plantations, or relaxation?",
    "accommodation": "What type of accommodation do you prefer? Budget guesthouses, comfortable mid-range hotels, or luxury resorts?",
    "travel_style": "How would you describe your travel style? Relaxed and leisurely, balanced, or packed with adventures?",
    "must_visit": "Are there any specific places in Sri Lanka you absolutely want to visit?",
    "group": "Will you be traveling solo, as a couple, with family, or in a group?"
}

# Budget validation messages
BUDGET_MESSAGES = {
    "too_low": "I want to be honest with you - the budget you mentioned might be challenging for {days} days in Sri Lanka. A more comfortable budget would be around {suggested_budget} LKR. Would you like to adjust your budget or duration?",
    "good": "Great! Your budget of {budget} LKR for {days} days gives us good flexibility to create a wonderful itinerary.",
    "luxury": "With your generous budget of {budget} LKR, we can include some premium experiences and comfortable accommodations!"
}
