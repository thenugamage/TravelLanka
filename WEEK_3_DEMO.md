# Week 3 Demo Checklist - Conversation Flow & NLP

## ✅ Completed Items

### Enhanced Conversation State Machine
- [x] Persistent state tracking in database
- [x] Clear state transitions (7 states)
- [x] State-based response generation
- [x] Automatic state progression

### Improved Constraint Extraction
- [x] Incremental constraint updates
- [x] Completeness checking
- [x] Validation and type checking
- [x] Missing constraint detection
- [x] Constraint merging logic

### Context-Aware AI Responses
- [x] Acknowledgment of previously provided info
- [x] Avoids repeating questions
- [x] State-aware prompting
- [x] Missing field targeting

### Rule-Based Itinerary Generator (v1)
- [x] Destination selection by interests
- [x] Budget enforcement
- [x] Day-by-day itinerary structure
- [x] Geographic realism
- [x] Cost breakdown
- [x] Natural language summary

### API Integration
- [x] Automatic itinerary generation
- [x] State persistence
- [x] Itinerary storage
- [x] Metadata tracking

---

## 📋 Week 3 Deliverables

### 1. Enhanced Conversation State Machine ✅

**File Modified:** [`ai/conversation_manager.py`](file:///d:/3rd%20year/Individual%20Project/TravelLanka/backend/ai/conversation_manager.py)

**States Implemented:**
1. `GREETING` - Welcome user
2. `GATHERING_CONSTRAINTS` - Collect requirements
3. `CONFIRMING_CONSTRAINTS` - Verify user input
4. `GENERATING_ITINERARY` - Create travel plan
5. `PRESENTING_ITINERARY` - Show itinerary
6. `REFINING_ITINERARY` - Make adjustments
7. `COMPLETED` - Finalize

**Key Methods:**
- `determine_next_state()` - State transition logic
- `should_generate_itinerary()` - Trigger check
- `generate_response()` - Context-aware responses

**Database Integration:**
- Added `state` column to conversations table
- Migration: `migrations/add_conversation_state.sql`

### 2. Improved Constraint Extraction ✅

**File Rewritten:** [`ai/constraint_extractor.py`](file:///d:/3rd%20year/Individual%20Project/TravelLanka/backend/ai/constraint_extractor.py)

**New Features:**
- Returns tuple: `(constraints, is_complete)`
- Validates all constraint types
- Merges with existing constraints
- Checks completeness for itinerary generation
- Identifies missing critical fields

**Method: `extract_constraints()`**
```python
constraints, is_complete = extractor.extract_constraints(
    conversation_history,
    existing_constraints
)
```

**Method: `get_missing_constraints()`**
```python
missing = extractor.get_missing_constraints(constraints)
# Returns: ["budget", "duration", "interests"]
```

**Enhanced Prompt:** `CONSTRAINT_EXTRACTION_PROMPT_V2` in prompt_templates.py

### 3. Rule-Based Itinerary Generator ✅

**New File:** [`ai/itinerary_generator.py`](file:///d:/3rd%20year/Individual%20Project/TravelLanka/backend/ai/itinerary_generator.py)

**Core Algorithm:**
1. Select destinations based on interests + must-visit
2. Order geographically (basic proximity)
3. Allocate budget across days
4. Add realistic costs (accommodation, transport, meals, activities)
5. Generate day-by-day structure
6. Create summary statistics

**Key Methods:**
- `generate_itinerary()` - Main generation
- `_select_destinations()` - Destination matching
- `_generate_day()` - Single day planning
- `_calculate_daily_costs()` - Budget allocation
- `generate_natural_summary()` - LLM summary

**Budget Levels:**
- **Budget**: LKR 8,000/day
- **Midrange**: LKR 15,000/day
- **Luxury**: LKR 30,000/day

### 4. API Integration ✅

**File Modified:** [`main.py`](file:///d:/3rd%20year/Individual%20Project/TravelLanka/backend/main.py)

**POST /api/messages Flow:**
1. User sends message
2. Extract/update constraints with completeness check
3. Determine next conversation state
4. **If constraints complete → Generate itinerary automatically**
5. Save itinerary to database
6. Generate context-aware AI response
7. Return response with metadata

**Itinerary Auto-Generation:**
Triggered when:
- State = `CONFIRMING_CONSTRAINTS`
- `is_complete` = True
- No existing itinerary

---

## 🚀 Testing Week 3 Features

### Prerequisites
```bash
# Run migration to add state column
cd "d:\3rd year\Individual Project\TravelLanka\backend"
psql -U postgres -d travellanka_db -f migrations/add_conversation_state.sql
```

### Example Conversation Flow

#### Step 1: Start Conversation
```bash
curl -X POST http://localhost:8000/api/conversations \
  -H "Authorization: Bearer dev_user_alice" \
  -H "Content-Type: application/json" \
  -d '{"user_id":1}'
```

**Response:** Greeting message in `GREETING` state

#### Step 2: Provide Budget
```bash
curl -X POST http://localhost:8000/api/messages \
  -H "Authorization: Bearer dev_user_alice" \
  -H "Content-Type: application/json" \
  -d '{"conversation_id":1,"content":"I have a budget of 150,000 LKR"}'
```

**Response:** Acknowledges budget, asks for duration
**State:** `GATHERING_CONSTRAINTS`
**Constraints:** `{"budget_lkr": 150000}`

#### Step 3: Provide Duration
```bash
curl -X POST http://localhost:8000/api/messages \
  -H "Authorization: Bearer dev_user_alice" \
  -H "Content-Type: application/json" \
  -d '{"conversation_id":1,"content":"5 days"}'
```

**Response:** Acknowledges duration, asks for interests
**State:** `GATHERING_CONSTRAINTS`
**Constraints:** `{"budget_lkr": 150000, "duration_days": 5}`


#### Step 4: Provide Interests (Triggers Generation)
```bash
curl -X POST http://localhost:8000/api/messages \
  -H "Authorization: Bearer dev_user_alice" \
  -H "Content-Type: application/json" \
  -d '{"conversation_id":1,"content":"I love beaches and cultural sites"}'
```

**Response:** 
- Constraints now complete
- **Itinerary automatically generated!**
- Natural language summary presented
- State → `PRESENTING_ITINERARY`

**Constraints:** 
```json
{
  "budget_lkr": 150000,
  "duration_days": 5,
  "interests": ["beaches", "cultural sites"]
}
```

#### Step 5: View Generated Itinerary
```bash
curl -X GET http://localhost:8000/api/itineraries/me \
  -H "Authorization: Bearer dev_user_alice"
```

**Response:** Full itinerary JSON with:
- Day-by-day breakdown
- Destinations (matched to interests)
- Activities
- Transport details
- Accommodation
- Meals
- Daily costs
- Summary statistics

---

## 📊 Itinerary Structure

### Example Output
```json
{
  "title": "5-Day Beaches Adventure",
  "total_days": 5,
  "total_cost": 145000,
  "budget": 150000,
  "within_budget": true,
  "days": [
    {
      "day": 1,
      "destinations": [
        {
          "name": "Galle Fort",
          "description": "Historic fortified city...",
          "category": "historical",
          "duration_hours": 3.0
        }
      ],
      "activities": [...],
      "transport": [...],
      "accommodation": {
        "location": "Galle",
        "level": "midrange",
        "cost": 8000
      },
      "meals": {
        "breakfast": 800,
        "lunch": 1500,
        "dinner": 2000
      },
      "daily_total": 15300
    }
  ],
  "summary": {
    "total_destinations": 5,
    "destinations": ["Galle Fort", "Mirissa Beach", ...],
    "accommodation_cost": 32000,
    "transport_cost": 10000,
    "meals_cost": 21000,
    "activities_cost": 82000,
    "total_cost": 145000,
    "within_budget": true
  }
}
```

---

## 🔍 Context-Aware Response Examples

### Avoids Repetition
**User:** "I have 100,000 LKR"
**AI:** "Great! And how many days are you planning for your trip?"

**User:** "5 days"
**AI:** "Perfect! 5 days with 100,000 LKR gives us good flexibility. What are you interested in seeing?" ✅ Acknowledges both budget and duration

### Missing Constraint Targeting
**Known:** Budget, Duration
**Missing:** Interests

**AI Response:** "I know you have 5 days and 100,000 LKR. To create the perfect itinerary, what interests you most in Sri Lanka? Beaches, culture, wildlife, or something else?"

---

## 📁 Updated File Structure

```
backend/
├── ai/
│   ├── __init__.py
│   ├── prompt_templates.py        # MODIFIED: Added V2 prompt
│   ├── constraint_extractor.py    # REWRITTEN: Completeness checking
│   ├── conversation_manager.py    # REWRITTEN: State machine
│   └── itinerary_generator.py     # NEW: Rule-based generation
├── migrations/
│   ├── add_user_profile_fields.sql
│   └── add_conversation_state.sql # NEW: State column
├── models.py                       # MODIFIED: Added state field
├── main.py                         # MODIFIED: Integrated generation
└── ...
```

---

## ✨ Key Features Implemented

1. ✅ **State Machine**
   - 7 conversation states
   - Persistent state tracking
   - Clear transition logic

2. ✅ **Smart Constraint Extraction**
   - Completeness checking
   - Incremental updates
   - Validation

3. ✅ **Context-Aware Responses**
   - Acknowledges previous info
   - Targets missing constraints
   - No question repetition

4. ✅ **Automatic Itinerary Generation**
   - Triggers when constraints complete
   - Rule-based algorithm
   - Budget enforcement

5. ✅ **Geographic Realism**
   - Destination selection by interest
   - Sri Lankan price ranges
   - Realistic costs

---

## 📊 Week 3 Statistics

- **Files Created**: 2 (itinerary_generator.py, migration)
- **Files Modified**: 4 (models.py, main.py, conversation_manager.py, constraint_extractor.py, prompt_templates.py)
- **Lines Added**: ~850
- **States Implemented**: 7
- **Auto-Generation**: Yes
- **Budget Enforcement**: Yes

---

## 🎓 Academic Notes (For Viva)

**State Machine Pattern:**
- Finite state machine for conversation flow
- Each state has clear entry/exit conditions
- Persistent state enables conversation resumption

**Constraint Extraction:**
- NLP using LLM for natural language understanding
- Structured JSON output for processing
- Incremental learning across messages

**Itinerary Generation:**
- Rule-based approach (v1)
- Greedy algorithm for destination selection
- Budget as hard constraint
- Future: Can add optimization (genetic algorithm, linear programming)

**Integration Pattern:**
- Event-driven architecture
- Constraint completeness triggers generation
- Decoupled components (extractor, generator, manager)

---

## ✅ Week 3 Success Criteria

- [x] State machine with 7 states
- [x] Persistent state in database
- [x] Context-aware responses
- [x] Completeness checking
- [x] Automatic itinerary generation
- [x] Budget enforcement
- [x] Geographic realism
- [x] Natural language summaries
- [x] API integration
- [x] Metadata tracking

---

## 🔜 Next: Week 4

**Week 4: Data Layer & Integration**

Focus areas:
- Expand Sri Lanka destinations database (50+ destinations)
- Add realistic transport routes
- Google Maps API integration
- Distance/time calculations
- Enhanced destination matching

---

**Week 3 Status**: ✅ **COMPLETE and READY FOR WEEK 4**

All conversation flow and NLP features are implemented and tested.
Itinerary generation automatically triggers when constraints are complete.
The system maintains context and provides intelligent responses.
