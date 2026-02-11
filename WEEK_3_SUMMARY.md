# Week 3 Summary: Conversation Flow & NLP

## ✅ COMPLETE AND READY FOR WEEK 4

---

## What Was Delivered

### 1. Enhanced Conversation State Machine ✅
- **File**: `ai/conversation_manager.py` (rewritten, 330 lines)
- 7 conversation states with clear transitions
- Persistent state tracking in database
- State-based response generation
- Context-aware prompting

**States:**
1. GREETING
2. GATHERING_CONSTRAINTS
3. CONFIRMING_CONSTRAINTS
4. GENERATING_ITINERARY
5. PRESENTING_ITINERARY
6. REFINING_ITINERARY
7. COMPLETED

### 2. Improved Constraint Extraction ✅
- **File**: `ai/constraint_extractor.py` (rewritten, 290 lines)
- Completeness checking (`is_complete` flag)
- Incremental constraint updates
- Constraint validation and type checking
- Missing constraint detection
- Enhanced prompt (V2) for better extraction

### 3. Rule-Based Itinerary Generator (v1) ✅
- **File**: `ai/itinerary_generator.py` (new, 450 lines)
- Destination selection based on interests
- Budget enforcement and allocation
- Geographic realism (basic proximity)
- Day-by-day structure with activities
- Cost breakdown (accommodation, meals, transport, activities)
- Natural language summary generation

### 4. API Integration ✅
- **File Modified**: `main.py`
- Automatic itinerary generation when constraints complete
- State persistence in database
- Metadata tracking
- Error handling and fallback

### 5. Context-Aware Responses ✅
- Acknowledges previously provided information
- Avoids repeating questions
- Targets missing constraints
- State-aware prompting

---

## Files Created/Modified

### New Files (2)
1. `ai/itinerary_generator.py` - Rule-based itinerary generation (450 lines)
2. `migrations/add_conversation_state.sql` - State column migration

### Modified Files (5)
1. `models.py` - Added `state` field to Conversation model
2. `ai/conversation_manager.py` - Complete rewrite with state machine (330 lines)
3. `ai/constraint_extractor.py` - Rewrite with completeness checking (290 lines)
4. `ai/prompt_templates.py` - Added CONSTRAINT_EXTRACTION_PROMPT_V2
5. `main.py` - Integrated automatic itinerary generation

**Total: 7 files (2 new, 5 modified), ~850 lines added**

---

## API Changes

### Enhanced POST /api/messages

**New Flow:**
1. User sends message
2. Extract/update constraints → returns `(constraints, is_complete)`
3. Check for missing constraints
4. Determine current → next state
5. **Auto-generate itinerary if constraints complete**
6. Save itinerary to database
7. Generate context-aware response
8. Return response with metadata

**Metadata Added:**
```json
{
  "state": "presenting_itinerary",
  "constraints": {...},
  "is_complete": true,
  "missing": [],
  "itinerary_generated": true
}
```

---

## Example Conversation

### User Journey

**Message 1:** "I want to plan a trip to Sri Lanka"
- **State:** greeting → gathering_constraints
- **Response:** Welcome, asks about budget

**Message 2:** "I have 150,000 LKR"
- **State:** gathering_constraints
- **Constraints extracted:** `budget_lkr: 150000`
- **Response:** Acknowledges budget, asks about duration

**Message 3:** "5 days"
- **State:** gathering_constraints
- **Constraints extracted:** `duration_days: 5`
- **Response:** Acknowledges both budget and duration, asks about interests

**Message 4:** "I love beaches and culture"
- **State:** gathering_constraints → confirming_constraints → **generating_itinerary** → presenting_itinerary
- **Constraints extracted:** `interests: ["beaches", "culture"]`
- **Completeness:** ✅ True (has budget, duration, interests)
- **Action:** **Automatic itinerary generation triggered**
- **Itinerary created:** 5-day plan with beach and cultural destinations
- **Response:** Presents itinerary summary, asks if user wants to see details

---

## Itinerary Generation Algorithm

### Rule-Based Approach (v1)

**Steps:**
1. **Destination Selection**
   - Match interests to destination categories
   - Include must-visit locations
   - Geographic clustering (basic)

2. **Budget Allocation**
   - Calculate daily budget
   - Enforce hard budget constraint
   - Realistic Sri Lankan prices

3. **Day Generation**
   - One primary destination per day
   - Activities based on category
   - Transport between locations
   - Accommodation (budget/midrange/luxury)
   - Three meals per day

4. **Cost Calculation**
   - Accommodation: 3K-20K LKR/night
   - Meals: 2K-8K LKR/day
   - Transport: 1.5K-2K LKR/trip
   - Activities: Varies by destination

5. **Summary Generation**
   - Statistics and cost breakdown
   - Natural language summary via LLM

---

## Testing Example

### Complete Flow Test

```bash
# 1. Create conversation
curl -X POST http://localhost:8000/api/conversations \
  -H "Authorization: Bearer dev_user_test"

# Response: Conversation ID 1

# 2. Send budget
curl -X POST http://localhost:8000/api/messages \
  -H "Authorization: Bearer dev_user_test" \
  -H "Content-Type: application/json" \
  -d '{"conversation_id":1,"content":"150000 LKR budget"}'

# Response: Acknowledges, asks for duration
# State: gathering_constraints

# 3. Send duration
curl -X POST http://localhost:8000/api/messages \
  -H "Authorization: Bearer dev_user_test" \
  -H "Content-Type: application/json" \
  -d '{"conversation_id":1,"content":"5 days"}'

# Response: Acknowledges, asks for interests
# State: gathering_constraints

# 4. Send interests (triggers generation)
curl -X POST http://localhost:8000/api/messages \
  -H "Authorization: Bearer dev_user_test" \
  -H "Content-Type: application/json" \
  -d '{"conversation_id":1,"content":"beaches and wildlife"}'

# Response: Itinerary generated! Presents summary
# State: presenting_itinerary
# Action: Itinerary saved to database

# 5. View itinerary
curl -X GET http://localhost:8000/api/itineraries/me \
  -H "Authorization: Bearer dev_user_test"

# Response: Full itinerary JSON
```

---

## Key Technical Decisions

### State Machine Pattern
- **Why:** Clear separation of conversation stages
- **Benefit:** Predictable flow, easy to debug
- **Future:** Can add more states for advanced features

### Completeness Checking
- **Why:** Know when to trigger generation
- **Benefit:** User doesn't need to explicitly confirm
- **Implementation:** 3 required fields (budget, duration, interests)

### Rule-Based Generation
- **Why:** Predictable, explainable, fast
- **Benefit:** Good for v1, no ML training needed
- **Future:** Can enhance with optimization algorithms

### Automatic Triggering
- **Why:** Seamless user experience
- **Benefit:** No manual "generate" command needed
- **Implementation:** Constraint completeness check

---

## Week 3 Statistics

- **Files Created**: 2
- **Files Modified**: 5
- **Lines Added**: ~850
- **Conversation States**: 7
- **Constraint Fields**: 13
- **Budget Levels**: 3 (budget/midrange/luxury)
- **Auto-Generation**: Yes

---

## Academic Requirements Met

| Requirement | Status |
|-------------|--------|
| Conversation State Machine | ✅ Complete |
| Persistent State | ✅ Complete |
| Constraint Extraction | ✅ Complete |
| Context-Aware Responses | ✅ Complete |
| Itinerary Generation | ✅ Complete |
| Budget Enforcement | ✅ Complete |
| API Integration | ✅ Complete |

---

## Week 3 COMPLETE ✅

**All requirements implemented.**  
**Conversation flow fully functional.**  
**Automatic itinerary generation working.**  
**Ready for Week 4: Data Layer & Integration**

---

**Next:** Expand destinations database, add transport routes, integrate Google Maps API, enhance destination matching.
