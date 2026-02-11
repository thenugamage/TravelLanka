# TravelLanka Backend - Updated File Tree (Week 3)

```
backend/
├── auth/                           # Authentication Module (Week 2)
│   ├── __init__.py
│   ├── firebase.py                # Firebase Admin SDK integration
│   └── dependencies.py            # FastAPI auth dependencies
│
├── ai/                             # AI/NLP Components (Week 1 + Week 3)
│   ├── __init__.py
│   ├── prompt_templates.py        # LLM prompts + V2 extraction prompt
│   ├── constraint_extractor.py    # Enhanced with completeness checking
│   ├── conversation_manager.py    # State machine with 7 states
│   └── itinerary_generator.py     # NEW: Rule-based generation
│
├── migrations/                     # Database Migrations (Week 2 + Week 3)
│   ├── add_user_profile_fields.sql
│   └── add_conversation_state.sql  # NEW: State tracking
│
├── main.py                         # FastAPI Application (Modified Week 3)
├── models.py                       # Database Models (Modified Week 3)
├── config.py                       # Configuration Management
├── database.py                     # Database Connection
├── schema.sql                      # PostgreSQL Schema
├── requirements.txt                # Python Dependencies
├── .env.example                    # Environment Template
├── .gitignore                      # Git Ignore Rules
└── README.md                       # Backend Documentation
```

## Week 3 Changes

### New Files (2)
1. `ai/itinerary_generator.py` - Rule-based itinerary generation (450 lines)
2. `migrations/add_conversation_state.sql` - State column migration

### Modified Files (5)
1. `models.py` - Added `state` field to Conversation model
2. `ai/conversation_manager.py` - Complete rewrite with state machine
3. `ai/constraint_extractor.py` - Enhanced with completeness checking
4. `ai/prompt_templates.py` - Added V2 constraint extraction prompt
5. `main.py` - Integrated automatic itinerary generation

## Conversation States

1. **GREETING** - Initial welcome
2. **GATHERING_CONSTRAINTS** - Collecting requirements
3. **CONFIRMING_CONSTRAINTS** - Verifying user input
4. **GENERATING_ITINERARY** - Creating travel plan
5. **PRESENTING_ITINERARY** - Showing itinerary
6. **REFINING_ITINERARY** - Making adjustments
7. **COMPLETED** - Finalizing

## API Flow (POST /api/messages)

```
User Message
    ↓
Extract Constraints (with completeness check)
    ↓
Update Conversation State
    ↓
Constraints Complete? → YES → Generate Itinerary (automatic)
    ↓                            ↓
    NO                       Save to Database
    ↓                            ↓
Generate Context-Aware Response ←────┘
    ↓
Return Response + Metadata
```

## Itinerary Generation Trigger

Automatic generation occurs when:
- State = `confirming_constraints`
- Constraints complete = True
- Required fields present:
  - `budget_lkr` (integer > 0)
  - `duration_days` (integer > 0)
  - `interests` (list, length > 0) OR `must_visit` (list, length > 0)

## Statistics

### Cumulative (Weeks 1-3)
- **Total Files**: 21
- **Total Lines of Code**: ~2,793
- **AI Components**: 4 modules
- **Conversation States**: 7
- **API Endpoints**: 17
- **Database Tables**: 6

### Week 3 Additions
- **New Files**: 2
- **Modified Files**: 5
- **Lines Added**: ~850
- **Itinerary Auto-Generation**: Implemented
