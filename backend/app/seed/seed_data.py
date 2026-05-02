from datetime import date
from sqlalchemy.orm import Session
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge
from app.models.hotel import Hotel
from app.models.event import Event
from app.models.climate_monthly import ClimateMonthly

# 40 major Sri Lanka destinations with accurate coordinates and tags
SEED_DESTINATIONS = [
    # Western Province
    {"name": "Colombo",       "region": "Western",      "lat": 6.9271,  "lng": 79.8612, "tags": "city,food,shopping,culture"},
    {"name": "Negombo",       "region": "Western",      "lat": 7.2081,  "lng": 79.8358, "tags": "beach,fishing,colonial"},
    {"name": "Mount Lavinia", "region": "Western",      "lat": 6.8390,  "lng": 79.8653, "tags": "beach,food,sunset"},
    {"name": "Beruwala",      "region": "Western",      "lat": 6.4781,  "lng": 79.9831, "tags": "beach,resort,watersports"},
    {"name": "Kalutara",      "region": "Western",      "lat": 6.5854,  "lng": 79.9607, "tags": "beach,temple,relaxation"},
    # Southern Province
    {"name": "Galle",         "region": "Southern",     "lat": 6.0535,  "lng": 80.2210, "tags": "beach,history,colonial,fort"},
    {"name": "Mirissa",       "region": "Southern",     "lat": 5.9483,  "lng": 80.4716, "tags": "beach,whale watching,nightlife"},
    {"name": "Yala",          "region": "Southern",     "lat": 6.3674,  "lng": 81.5203, "tags": "wildlife,safari,leopard"},
    {"name": "Hikkaduwa",     "region": "Southern",     "lat": 6.1395,  "lng": 80.1007, "tags": "beach,surfing,coral,diving"},
    {"name": "Unawatuna",     "region": "Southern",     "lat": 6.0110,  "lng": 80.2497, "tags": "beach,snorkeling,relaxation"},
    {"name": "Weligama",      "region": "Southern",     "lat": 5.9730,  "lng": 80.4292, "tags": "beach,surfing,stilt fishermen"},
    {"name": "Matara",        "region": "Southern",     "lat": 5.9549,  "lng": 80.5550, "tags": "beach,fort,culture"},
    {"name": "Tangalle",      "region": "Southern",     "lat": 6.0248,  "lng": 80.7968, "tags": "beach,turtles,lagoon"},
    {"name": "Hambantota",    "region": "Southern",     "lat": 6.1241,  "lng": 81.1185, "tags": "port,wildlife,safari"},
    {"name": "Udawalawe",     "region": "Southern",     "lat": 6.4390,  "lng": 80.8995, "tags": "wildlife,elephants,safari"},
    {"name": "Kataragama",    "region": "Southern",     "lat": 6.4148,  "lng": 81.3374, "tags": "temple,pilgrimage,culture"},
    {"name": "Dikwella",      "region": "Southern",     "lat": 5.9717,  "lng": 80.6961, "tags": "beach,surfing,blowhole"},
    {"name": "Hiriketiya",    "region": "Southern",     "lat": 5.9610,  "lng": 80.6330, "tags": "beach,surfing,yoga"},
    # Central Province
    {"name": "Kandy",         "region": "Central",      "lat": 7.2906,  "lng": 80.6337, "tags": "culture,temple,tea,history"},
    {"name": "Nuwara Eliya",  "region": "Central",      "lat": 6.9497,  "lng": 80.7891, "tags": "tea,nature,colonial,hiking"},
    {"name": "Sigiriya",      "region": "Central",      "lat": 7.9569,  "lng": 80.7603, "tags": "culture,history,rock fortress"},
    {"name": "Dambulla",      "region": "Central",      "lat": 7.8731,  "lng": 80.6517, "tags": "culture,caves,temple,history"},
    {"name": "Habarana",      "region": "Central",      "lat": 8.0496,  "lng": 80.7490, "tags": "wildlife,safari,nature"},
    {"name": "Pinnawala",     "region": "Central",      "lat": 7.3000,  "lng": 80.3836, "tags": "elephants,nature,family"},
    {"name": "Kitulgala",     "region": "Central",      "lat": 6.9888,  "lng": 80.4151, "tags": "adventure,rafting,nature"},
    {"name": "Adams Peak",    "region": "Central",      "lat": 6.8097,  "lng": 80.4994, "tags": "hiking,pilgrimage,nature,sunrise"},
    {"name": "Matale",        "region": "Central",      "lat": 7.4675,  "lng": 80.6234, "tags": "spices,culture,nature"},
    # Uva Province
    {"name": "Ella",          "region": "Uva",          "lat": 6.8721,  "lng": 81.0460, "tags": "nature,hiking,tea,viewpoint"},
    {"name": "Haputale",      "region": "Uva",          "lat": 6.7668,  "lng": 80.9568, "tags": "tea,viewpoint,nature,cool"},
    {"name": "Badulla",       "region": "Uva",          "lat": 6.9895,  "lng": 81.0557, "tags": "nature,waterfalls,culture"},
    {"name": "Bandarawela",   "region": "Uva",          "lat": 6.8305,  "lng": 80.9900, "tags": "nature,cool climate,tea"},
    # North Central Province
    {"name": "Anuradhapura",  "region": "North Central","lat": 8.3114,  "lng": 80.4037, "tags": "history,ruins,culture,UNESCO"},
    {"name": "Polonnaruwa",   "region": "North Central","lat": 7.9403,  "lng": 81.0188, "tags": "history,ruins,culture,UNESCO"},
    # Eastern Province
    {"name": "Arugam Bay",    "region": "Eastern",      "lat": 6.8412,  "lng": 81.8361, "tags": "beach,surfing,backpacker"},
    {"name": "Trincomalee",   "region": "Eastern",      "lat": 8.5874,  "lng": 81.2152, "tags": "beach,diving,history,whale watching"},
    {"name": "Pasikudah",     "region": "Eastern",      "lat": 7.9280,  "lng": 81.5528, "tags": "beach,snorkeling,resort,calm water"},
    {"name": "Batticaloa",    "region": "Eastern",      "lat": 7.7171,  "lng": 81.6999, "tags": "beach,lagoon,culture"},
    {"name": "Nilaveli",      "region": "Eastern",      "lat": 8.7147,  "lng": 81.2113, "tags": "beach,diving,pigeon island"},
    # Northern Province
    {"name": "Jaffna",        "region": "Northern",     "lat": 9.6615,  "lng": 80.0255, "tags": "culture,history,Tamil heritage,food"},
    # Sabaragamuwa Province
    {"name": "Sinharaja",     "region": "Sabaragamuwa", "lat": 6.3957,  "lng": 80.4980, "tags": "rainforest,UNESCO,birdwatching,nature"},
]

# 65 transport edges covering the whole island (bidirectional where applicable)
SEED_TRANSPORT_BY_NAME = [
    # ── Western ──────────────────────────────────────────────────────────────
    {"from": "Colombo",      "to": "Negombo",       "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 150},
    {"from": "Colombo",      "to": "Mount Lavinia", "transport_type": "bus",   "duration_hours": 0.5,  "cost_lkr": 80},
    {"from": "Colombo",      "to": "Kalutara",      "transport_type": "bus",   "duration_hours": 1.5,  "cost_lkr": 200},
    {"from": "Colombo",      "to": "Beruwala",      "transport_type": "bus",   "duration_hours": 2.0,  "cost_lkr": 280},
    # ── Colombo → South ──────────────────────────────────────────────────────
    {"from": "Colombo",      "to": "Galle",         "transport_type": "train", "duration_hours": 2.5,  "cost_lkr": 450},
    {"from": "Colombo",      "to": "Galle",         "transport_type": "bus",   "duration_hours": 2.0,  "cost_lkr": 380},
    {"from": "Colombo",      "to": "Hikkaduwa",     "transport_type": "train", "duration_hours": 2.5,  "cost_lkr": 400},
    {"from": "Colombo",      "to": "Hambantota",    "transport_type": "bus",   "duration_hours": 3.5,  "cost_lkr": 550},
    {"from": "Colombo",      "to": "Matara",        "transport_type": "train", "duration_hours": 3.5,  "cost_lkr": 550},
    # ── Colombo → Central ────────────────────────────────────────────────────
    {"from": "Colombo",      "to": "Kandy",         "transport_type": "train", "duration_hours": 3.0,  "cost_lkr": 600},
    {"from": "Colombo",      "to": "Kandy",         "transport_type": "bus",   "duration_hours": 3.5,  "cost_lkr": 500},
    {"from": "Colombo",      "to": "Nuwara Eliya",  "transport_type": "bus",   "duration_hours": 4.5,  "cost_lkr": 700},
    {"from": "Colombo",      "to": "Dambulla",      "transport_type": "bus",   "duration_hours": 4.0,  "cost_lkr": 650},
    {"from": "Colombo",      "to": "Sigiriya",      "transport_type": "bus",   "duration_hours": 4.5,  "cost_lkr": 700},
    {"from": "Colombo",      "to": "Pinnawala",     "transport_type": "bus",   "duration_hours": 2.5,  "cost_lkr": 400},
    {"from": "Colombo",      "to": "Kitulgala",     "transport_type": "bus",   "duration_hours": 2.5,  "cost_lkr": 380},
    # ── Colombo → Uva ────────────────────────────────────────────────────────
    {"from": "Colombo",      "to": "Ella",          "transport_type": "train", "duration_hours": 7.0,  "cost_lkr": 900},
    # ── Colombo → North Central ──────────────────────────────────────────────
    {"from": "Colombo",      "to": "Anuradhapura",  "transport_type": "train", "duration_hours": 4.5,  "cost_lkr": 750},
    {"from": "Colombo",      "to": "Anuradhapura",  "transport_type": "bus",   "duration_hours": 5.0,  "cost_lkr": 700},
    {"from": "Colombo",      "to": "Polonnaruwa",   "transport_type": "bus",   "duration_hours": 5.5,  "cost_lkr": 800},
    # ── Colombo → North ──────────────────────────────────────────────────────
    {"from": "Colombo",      "to": "Jaffna",        "transport_type": "train", "duration_hours": 7.5,  "cost_lkr": 1200},
    {"from": "Colombo",      "to": "Jaffna",        "transport_type": "bus",   "duration_hours": 8.0,  "cost_lkr": 1100},
    # ── South Coast ──────────────────────────────────────────────────────────
    {"from": "Galle",        "to": "Hikkaduwa",     "transport_type": "bus",   "duration_hours": 0.5,  "cost_lkr": 100},
    {"from": "Galle",        "to": "Unawatuna",     "transport_type": "tuk_tuk","duration_hours": 0.2, "cost_lkr": 200},
    {"from": "Galle",        "to": "Mirissa",       "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 200},
    {"from": "Galle",        "to": "Weligama",      "transport_type": "bus",   "duration_hours": 0.7,  "cost_lkr": 150},
    {"from": "Galle",        "to": "Matara",        "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 200},
    {"from": "Galle",        "to": "Matara",        "transport_type": "train", "duration_hours": 1.0,  "cost_lkr": 180},
    {"from": "Mirissa",      "to": "Tangalle",      "transport_type": "bus",   "duration_hours": 1.5,  "cost_lkr": 250},
    {"from": "Tangalle",     "to": "Hambantota",    "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 200},
    {"from": "Hambantota",   "to": "Yala",          "transport_type": "bus",   "duration_hours": 1.5,  "cost_lkr": 300},
    {"from": "Hambantota",   "to": "Kataragama",    "transport_type": "bus",   "duration_hours": 1.5,  "cost_lkr": 250},
    {"from": "Tangalle",     "to": "Dikwella",      "transport_type": "bus",   "duration_hours": 0.5,  "cost_lkr": 100},
    {"from": "Matara",       "to": "Dikwella",      "transport_type": "bus",   "duration_hours": 0.8,  "cost_lkr": 150},
    {"from": "Matara",       "to": "Hiriketiya",    "transport_type": "bus",   "duration_hours": 0.8,  "cost_lkr": 150},
    {"from": "Kataragama",   "to": "Udawalawe",     "transport_type": "bus",   "duration_hours": 1.5,  "cost_lkr": 280},
    {"from": "Udawalawe",    "to": "Kandy",         "transport_type": "bus",   "duration_hours": 3.5,  "cost_lkr": 550},
    # ── Central ──────────────────────────────────────────────────────────────
    {"from": "Kandy",        "to": "Nuwara Eliya",  "transport_type": "train", "duration_hours": 3.0,  "cost_lkr": 500},
    {"from": "Kandy",        "to": "Nuwara Eliya",  "transport_type": "bus",   "duration_hours": 2.5,  "cost_lkr": 400},
    {"from": "Kandy",        "to": "Ella",          "transport_type": "train", "duration_hours": 6.0,  "cost_lkr": 800},
    {"from": "Kandy",        "to": "Dambulla",      "transport_type": "bus",   "duration_hours": 1.5,  "cost_lkr": 300},
    {"from": "Kandy",        "to": "Sigiriya",      "transport_type": "bus",   "duration_hours": 2.5,  "cost_lkr": 400},
    {"from": "Kandy",        "to": "Pinnawala",     "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 200},
    {"from": "Kandy",        "to": "Adams Peak",    "transport_type": "bus",   "duration_hours": 3.0,  "cost_lkr": 450},
    {"from": "Kandy",        "to": "Matale",        "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 150},
    {"from": "Dambulla",     "to": "Sigiriya",      "transport_type": "tuk_tuk","duration_hours": 0.5, "cost_lkr": 400},
    {"from": "Dambulla",     "to": "Habarana",      "transport_type": "bus",   "duration_hours": 0.5,  "cost_lkr": 150},
    {"from": "Dambulla",     "to": "Polonnaruwa",   "transport_type": "bus",   "duration_hours": 2.0,  "cost_lkr": 350},
    {"from": "Dambulla",     "to": "Anuradhapura",  "transport_type": "bus",   "duration_hours": 2.5,  "cost_lkr": 400},
    {"from": "Habarana",     "to": "Sigiriya",      "transport_type": "tuk_tuk","duration_hours": 0.5, "cost_lkr": 400},
    {"from": "Habarana",     "to": "Polonnaruwa",   "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 200},
    {"from": "Habarana",     "to": "Trincomalee",   "transport_type": "bus",   "duration_hours": 2.5,  "cost_lkr": 450},
    # ── Uva ──────────────────────────────────────────────────────────────────
    {"from": "Ella",         "to": "Nuwara Eliya",  "transport_type": "train", "duration_hours": 2.5,  "cost_lkr": 400},
    {"from": "Ella",         "to": "Haputale",      "transport_type": "train", "duration_hours": 1.0,  "cost_lkr": 150},
    {"from": "Ella",         "to": "Bandarawela",   "transport_type": "train", "duration_hours": 0.5,  "cost_lkr": 100},
    {"from": "Ella",         "to": "Badulla",       "transport_type": "train", "duration_hours": 1.0,  "cost_lkr": 180},
    {"from": "Ella",         "to": "Yala",          "transport_type": "bus",   "duration_hours": 3.5,  "cost_lkr": 600},
    {"from": "Haputale",     "to": "Bandarawela",   "transport_type": "train", "duration_hours": 0.5,  "cost_lkr": 80},
    # ── North Central ────────────────────────────────────────────────────────
    {"from": "Anuradhapura", "to": "Polonnaruwa",   "transport_type": "bus",   "duration_hours": 3.0,  "cost_lkr": 450},
    {"from": "Anuradhapura", "to": "Jaffna",        "transport_type": "bus",   "duration_hours": 4.0,  "cost_lkr": 650},
    {"from": "Anuradhapura", "to": "Trincomalee",   "transport_type": "bus",   "duration_hours": 3.0,  "cost_lkr": 500},
    # ── Eastern ──────────────────────────────────────────────────────────────
    {"from": "Trincomalee",  "to": "Nilaveli",      "transport_type": "tuk_tuk","duration_hours": 0.5, "cost_lkr": 350},
    {"from": "Trincomalee",  "to": "Batticaloa",    "transport_type": "bus",   "duration_hours": 3.0,  "cost_lkr": 500},
    {"from": "Trincomalee",  "to": "Pasikudah",     "transport_type": "bus",   "duration_hours": 2.5,  "cost_lkr": 450},
    {"from": "Batticaloa",   "to": "Pasikudah",     "transport_type": "bus",   "duration_hours": 1.0,  "cost_lkr": 200},
    {"from": "Batticaloa",   "to": "Arugam Bay",    "transport_type": "bus",   "duration_hours": 3.0,  "cost_lkr": 500},
    {"from": "Arugam Bay",   "to": "Yala",          "transport_type": "bus",   "duration_hours": 3.0,  "cost_lkr": 550},
    # ── Sabaragamuwa ────────────────────────────────────────────────────────
    {"from": "Colombo",      "to": "Sinharaja",     "transport_type": "bus",   "duration_hours": 3.5,  "cost_lkr": 550},
    {"from": "Galle",        "to": "Sinharaja",     "transport_type": "bus",   "duration_hours": 3.0,  "cost_lkr": 500},
]


# ── Hotels: 2-3 per destination across budget/mid/luxury tiers ────────────────
# price_level: 1=budget, 2=mid-range, 3=upscale, 4=luxury
SEED_HOTELS = [
    # Colombo
    {"dest": "Colombo", "name": "Havelock Place Bungalow", "address": "6 Havelock Pl, Colombo 5", "rating": 4.6, "price_level": 2, "price_per_night_lkr": 8500, "lat": 6.8939, "lng": 79.8601},
    {"dest": "Colombo", "name": "Cinnamon Grand Colombo", "address": "77 Galle Rd, Colombo 3", "rating": 4.5, "price_level": 4, "price_per_night_lkr": 32000, "lat": 6.9147, "lng": 79.8498},
    {"dest": "Colombo", "name": "Clock Inn Colombo", "address": "438 Galle Rd, Colombo 3", "rating": 4.1, "price_level": 1, "price_per_night_lkr": 3500, "lat": 6.9031, "lng": 79.8544},
    # Negombo
    {"dest": "Negombo", "name": "Goldi Sands Hotel", "address": "Ethukale, Negombo", "rating": 4.2, "price_level": 2, "price_per_night_lkr": 9000, "lat": 7.2210, "lng": 79.8280},
    {"dest": "Negombo", "name": "Jetwing Blue", "address": "Ethukale, Negombo", "rating": 4.6, "price_level": 3, "price_per_night_lkr": 22000, "lat": 7.2198, "lng": 79.8271},
    {"dest": "Negombo", "name": "Hotel Sea Sands", "address": "33 Poruthota Rd, Negombo", "rating": 3.9, "price_level": 1, "price_per_night_lkr": 4200, "lat": 7.2180, "lng": 79.8276},
    # Galle
    {"dest": "Galle", "name": "Amangalla", "address": "10 Church St, Galle Fort", "rating": 4.8, "price_level": 4, "price_per_night_lkr": 65000, "lat": 6.0280, "lng": 80.2168},
    {"dest": "Galle", "name": "Fort Bazaar", "address": "26 Church St, Galle Fort", "rating": 4.5, "price_level": 3, "price_per_night_lkr": 28000, "lat": 6.0271, "lng": 80.2172},
    {"dest": "Galle", "name": "Serendipity Arts Cafe & Guesthouse", "address": "66 Lighthouse St, Galle", "rating": 4.2, "price_level": 1, "price_per_night_lkr": 4800, "lat": 6.0301, "lng": 80.2185},
    # Mirissa
    {"dest": "Mirissa", "name": "Mirissa Hills", "address": "Udupila, Mirissa", "rating": 4.4, "price_level": 2, "price_per_night_lkr": 11000, "lat": 5.9490, "lng": 80.4572},
    {"dest": "Mirissa", "name": "The Wallawwa", "address": "Mirissa Beach", "rating": 4.3, "price_level": 3, "price_per_night_lkr": 19500, "lat": 5.9483, "lng": 80.4716},
    {"dest": "Mirissa", "name": "Galaxy Inn", "address": "Mirissa Beach Rd", "rating": 3.8, "price_level": 1, "price_per_night_lkr": 3800, "lat": 5.9480, "lng": 80.4710},
    # Kandy
    {"dest": "Kandy", "name": "Cinnamon Citadel Kandy", "address": "124 Srimath Kuda Ratwatte Mawatha, Kandy", "rating": 4.4, "price_level": 3, "price_per_night_lkr": 21000, "lat": 7.2956, "lng": 80.6408},
    {"dest": "Kandy", "name": "The Golden Crown Hotel", "address": "12 D.S. Senanayake Veediya, Kandy", "rating": 4.0, "price_level": 2, "price_per_night_lkr": 7500, "lat": 7.2957, "lng": 80.6346},
    {"dest": "Kandy", "name": "Lake Inn", "address": "27 Saranankara Rd, Kandy", "rating": 3.9, "price_level": 1, "price_per_night_lkr": 3200, "lat": 7.2912, "lng": 80.6398},
    # Ella
    {"dest": "Ella", "name": "98 Acres Resort & Spa", "address": "Upper Ella Gap, Ella", "rating": 4.7, "price_level": 4, "price_per_night_lkr": 48000, "lat": 6.8761, "lng": 81.0491},
    {"dest": "Ella", "name": "Zion View", "address": "Main St, Ella", "rating": 4.3, "price_level": 2, "price_per_night_lkr": 8000, "lat": 6.8720, "lng": 81.0462},
    {"dest": "Ella", "name": "Ella Flower Garden Resort", "address": "Ella Rd", "rating": 4.0, "price_level": 1, "price_per_night_lkr": 4500, "lat": 6.8718, "lng": 81.0458},
    # Sigiriya
    {"dest": "Sigiriya", "name": "Water Garden Sigiriya", "address": "Sigiriya Village", "rating": 4.7, "price_level": 4, "price_per_night_lkr": 55000, "lat": 7.9560, "lng": 80.7592},
    {"dest": "Sigiriya", "name": "Vil Uyana", "address": "Sigiriya", "rating": 4.6, "price_level": 3, "price_per_night_lkr": 38000, "lat": 7.9550, "lng": 80.7580},
    {"dest": "Sigiriya", "name": "Sigiriya Rest House", "address": "Sigiriya Rd", "rating": 3.7, "price_level": 1, "price_per_night_lkr": 5500, "lat": 7.9555, "lng": 80.7595},
    # Nuwara Eliya
    {"dest": "Nuwara Eliya", "name": "Grand Hotel Nuwara Eliya", "address": "Grand Hotel Rd, Nuwara Eliya", "rating": 4.3, "price_level": 3, "price_per_night_lkr": 24000, "lat": 6.9699, "lng": 80.7784},
    {"dest": "Nuwara Eliya", "name": "Araliya Green Hills Hotel", "address": "6 Park Rd, Nuwara Eliya", "rating": 4.2, "price_level": 2, "price_per_night_lkr": 12000, "lat": 6.9706, "lng": 80.7791},
    {"dest": "Nuwara Eliya", "name": "Alpine Hotel", "address": "5 Haddon Hill Rd, Nuwara Eliya", "rating": 3.8, "price_level": 1, "price_per_night_lkr": 5200, "lat": 6.9710, "lng": 80.7788},
    # Hikkaduwa
    {"dest": "Hikkaduwa", "name": "Citrus Hikkaduwa", "address": "387 Galle Rd, Hikkaduwa", "rating": 4.3, "price_level": 3, "price_per_night_lkr": 18000, "lat": 6.1390, "lng": 80.1010},
    {"dest": "Hikkaduwa", "name": "Coral Sands Hotel", "address": "326 Galle Rd, Hikkaduwa", "rating": 4.0, "price_level": 2, "price_per_night_lkr": 8800, "lat": 6.1388, "lng": 80.1006},
    {"dest": "Hikkaduwa", "name": "Refresh Guest House", "address": "Hikkaduwa Beach Rd", "rating": 3.8, "price_level": 1, "price_per_night_lkr": 3000, "lat": 6.1392, "lng": 80.1003},
    # Arugam Bay
    {"dest": "Arugam Bay", "name": "Stardust Hotel", "address": "Main St, Arugam Bay", "rating": 4.4, "price_level": 2, "price_per_night_lkr": 9500, "lat": 6.8418, "lng": 81.8355},
    {"dest": "Arugam Bay", "name": "Spice Trail Hotel", "address": "Arugam Bay", "rating": 4.1, "price_level": 2, "price_per_night_lkr": 7200, "lat": 6.8415, "lng": 81.8358},
    {"dest": "Arugam Bay", "name": "Surf n Sun", "address": "Beach Rd, Arugam Bay", "rating": 3.7, "price_level": 1, "price_per_night_lkr": 3200, "lat": 6.8410, "lng": 81.8362},
    # Trincomalee
    {"dest": "Trincomalee", "name": "Welcombe Hotel", "address": "Orr's Hill, Trincomalee", "rating": 4.2, "price_level": 2, "price_per_night_lkr": 10000, "lat": 8.5890, "lng": 81.2100},
    {"dest": "Trincomalee", "name": "Club Oceanic", "address": "Nilaveli Beach, Trincomalee", "rating": 4.0, "price_level": 3, "price_per_night_lkr": 17500, "lat": 8.5871, "lng": 81.2145},
    {"dest": "Trincomalee", "name": "Coconut Beach Lodge", "address": "Uppuveli Beach, Trincomalee", "rating": 3.9, "price_level": 1, "price_per_night_lkr": 4000, "lat": 8.5860, "lng": 81.2135},
    # Anuradhapura
    {"dest": "Anuradhapura", "name": "Palm Garden Village", "address": "Puttalam Rd, Anuradhapura", "rating": 4.3, "price_level": 3, "price_per_night_lkr": 20000, "lat": 8.3050, "lng": 80.3960},
    {"dest": "Anuradhapura", "name": "Tissawewa Rest House", "address": "Anuradhapura Sacred City", "rating": 3.9, "price_level": 2, "price_per_night_lkr": 9000, "lat": 8.3100, "lng": 80.4030},
    {"dest": "Anuradhapura", "name": "Randiya Hotel", "address": "Stage 1, Anuradhapura", "rating": 3.7, "price_level": 1, "price_per_night_lkr": 4500, "lat": 8.3115, "lng": 80.4040},
    # Jaffna
    {"dest": "Jaffna", "name": "Jetwing Jaffna", "address": "Old Park, Jaffna", "rating": 4.5, "price_level": 3, "price_per_night_lkr": 22000, "lat": 9.6620, "lng": 80.0260},
    {"dest": "Jaffna", "name": "Thalsevana Holiday Resort", "address": "Palaly Rd, Jaffna", "rating": 4.0, "price_level": 2, "price_per_night_lkr": 8800, "lat": 9.6610, "lng": 80.0255},
    {"dest": "Jaffna", "name": "Tilko City Hotel", "address": "Kandy Rd, Jaffna", "rating": 3.8, "price_level": 1, "price_per_night_lkr": 4000, "lat": 9.6605, "lng": 80.0250},
    # Tangalle
    {"dest": "Tangalle", "name": "Amanwella", "address": "Bodhi Mawatha, Tangalle", "rating": 4.8, "price_level": 4, "price_per_night_lkr": 72000, "lat": 6.0270, "lng": 80.8010},
    {"dest": "Tangalle", "name": "Buckingham Place", "address": "Tangalle Beach", "rating": 4.3, "price_level": 2, "price_per_night_lkr": 11000, "lat": 6.0255, "lng": 80.7980},
    {"dest": "Tangalle", "name": "Green Garden Guest House", "address": "Tangalle Rd", "rating": 3.8, "price_level": 1, "price_per_night_lkr": 3800, "lat": 6.0240, "lng": 80.7965},
    # Habarana
    {"dest": "Habarana", "name": "Cinnamon Lodge Habarana", "address": "Habarana", "rating": 4.5, "price_level": 3, "price_per_night_lkr": 28000, "lat": 8.0490, "lng": 80.7485},
    {"dest": "Habarana", "name": "Village Habarana", "address": "Habarana Village", "rating": 4.2, "price_level": 2, "price_per_night_lkr": 13000, "lat": 8.0495, "lng": 80.7490},
    {"dest": "Habarana", "name": "Habarana Inn", "address": "Habarana Rd", "rating": 3.7, "price_level": 1, "price_per_night_lkr": 5000, "lat": 8.0500, "lng": 80.7495},
    # Unawatuna
    {"dest": "Unawatuna", "name": "Cantaloupe Levels", "address": "Unawatuna Beach Rd", "rating": 4.4, "price_level": 3, "price_per_night_lkr": 18500, "lat": 6.0108, "lng": 80.2494},
    {"dest": "Unawatuna", "name": "Sun & Sea Hotel", "address": "Yaddehimulla Rd, Unawatuna", "rating": 4.0, "price_level": 2, "price_per_night_lkr": 9200, "lat": 6.0112, "lng": 80.2498},
    {"dest": "Unawatuna", "name": "Bedspace Kitchen & Guesthouse", "address": "Unawatuna", "rating": 3.9, "price_level": 1, "price_per_night_lkr": 3500, "lat": 6.0115, "lng": 80.2500},
    # Pasikudah
    {"dest": "Pasikudah", "name": "Uga Bay", "address": "Pasikudah Bay", "rating": 4.6, "price_level": 4, "price_per_night_lkr": 58000, "lat": 7.9285, "lng": 81.5525},
    {"dest": "Pasikudah", "name": "Mermaids Hotel", "address": "Pasikudah Bay", "rating": 4.1, "price_level": 2, "price_per_night_lkr": 10500, "lat": 7.9280, "lng": 81.5530},
    {"dest": "Pasikudah", "name": "Samudra Beach Cabanas", "address": "Pasikudah", "rating": 3.8, "price_level": 1, "price_per_night_lkr": 5000, "lat": 7.9275, "lng": 81.5535},
]

# ── Events: major Sri Lanka festivals & seasonal events ───────────────────────
SEED_EVENTS = [
    {"name": "Esala Perahera", "event_type": "religious", "dest": "Kandy",
     "start_date": date(2026, 8, 3), "end_date": date(2026, 8, 12),
     "expected_crowd_level": 5, "notes": "Grand Buddhist pageant — book accommodation 3+ months ahead."},
    {"name": "Duruthu Perahera", "event_type": "religious", "dest": "Colombo",
     "start_date": date(2026, 1, 11), "end_date": date(2026, 1, 12),
     "expected_crowd_level": 4, "notes": "Held at Kelaniya Raja Maha Vihara, January full moon."},
    {"name": "Thai Pongal", "event_type": "cultural", "dest": "Jaffna",
     "start_date": date(2026, 1, 14), "end_date": date(2026, 1, 14),
     "expected_crowd_level": 4, "notes": "Tamil harvest festival celebrated island-wide."},
    {"name": "Navam Perahera", "event_type": "religious", "dest": "Colombo",
     "start_date": date(2026, 2, 11), "end_date": date(2026, 2, 12),
     "expected_crowd_level": 3, "notes": "Held at Gangaramaya Temple, February full moon."},
    {"name": "Vesak Festival", "event_type": "religious", "dest": None,
     "start_date": date(2026, 5, 12), "end_date": date(2026, 5, 13),
     "expected_crowd_level": 5, "notes": "Island-wide celebration. Colombo & Kandy most spectacular — lanterns and dansalas everywhere."},
    {"name": "Poson Poya", "event_type": "religious", "dest": "Anuradhapura",
     "start_date": date(2026, 6, 10), "end_date": date(2026, 6, 11),
     "expected_crowd_level": 4, "notes": "Celebrates arrival of Buddhism. Massive pilgrimage to Anuradhapura and Mihintale."},
    {"name": "Galle Literary Festival", "event_type": "cultural", "dest": "Galle",
     "start_date": date(2026, 1, 22), "end_date": date(2026, 1, 25),
     "expected_crowd_level": 3, "notes": "International literary festival in the historic Galle Fort."},
    {"name": "Arugam Bay Surf Season", "event_type": "sport", "dest": "Arugam Bay",
     "start_date": date(2026, 4, 1), "end_date": date(2026, 10, 31),
     "expected_crowd_level": 3, "notes": "Peak surf season April–October. World-class right-hand point break."},
    {"name": "Yala Leopard Season", "event_type": "nature", "dest": "Yala",
     "start_date": date(2026, 2, 1), "end_date": date(2026, 7, 31),
     "expected_crowd_level": 4, "notes": "Dry season brings leopards to water holes. Best sightings Feb–June."},
    {"name": "Whale Watching Season (Mirissa)", "event_type": "nature", "dest": "Mirissa",
     "start_date": date(2026, 11, 1), "end_date": date(2027, 4, 30),
     "expected_crowd_level": 3, "notes": "Blue whale & sperm whale sightings Nov–April off Mirissa coast."},
    {"name": "Deepavali", "event_type": "cultural", "dest": "Jaffna",
     "start_date": date(2026, 10, 20), "end_date": date(2026, 10, 20),
     "expected_crowd_level": 4, "notes": "Festival of lights celebrated across Tamil communities. Jaffna most vibrant."},
    {"name": "Adam's Peak Pilgrimage Season", "event_type": "religious", "dest": "Adams Peak",
     "start_date": date(2025, 12, 1), "end_date": date(2026, 5, 31),
     "expected_crowd_level": 4, "notes": "Pilgrimage season Dec–May. Thousands climb nightly to see the sunrise."},
    {"name": "Colombo International Film Festival", "event_type": "cultural", "dest": "Colombo",
     "start_date": date(2026, 9, 1), "end_date": date(2026, 9, 8),
     "expected_crowd_level": 2, "notes": "Annual film festival held in Colombo cinemas."},
    {"name": "Udawalawe Elephant Gathering", "event_type": "nature", "dest": "Udawalawe",
     "start_date": date(2026, 6, 1), "end_date": date(2026, 9, 30),
     "expected_crowd_level": 3, "notes": "Dry season concentrates elephants around Udawalawe reservoir."},
]

# ── Climate: avg monthly data for key destinations ────────────────────────────
# avg_temp_c, rainfall_mm, humidity_pct — representative values
SEED_CLIMATE = {
    "Colombo":      [(28,89,79),(29,69,76),(30,120,77),(31,231,78),(30,371,82),(29,179,83),(29,135,83),(29,109,83),(29,160,82),(29,348,82),(28,315,82),(28,147,80)],
    "Galle":        [(27,59,80),(28,47,79),(29,82,80),(30,224,82),(29,386,84),(29,198,84),(29,154,84),(29,130,84),(29,197,83),(29,362,83),(28,304,83),(27,141,81)],
    "Kandy":        [(25,130,75),(25,99,73),(26,153,73),(27,218,75),(26,263,78),(25,163,79),(24,134,78),(24,119,78),(24,149,78),(24,270,78),(23,284,77),(24,182,76)],
    "Ella":         [(22,141,80),(22,99,77),(23,127,76),(24,193,78),(23,258,81),(22,174,82),(22,145,81),(22,126,81),(22,151,81),(22,263,81),(21,271,81),(22,186,80)],
    "Nuwara Eliya": [(17,121,81),(18,79,78),(19,108,77),(20,173,79),(19,218,82),(18,143,82),(17,118,82),(17,104,82),(17,129,82),(18,224,82),(17,229,82),(17,158,81)],
    "Sigiriya":     [(27,54,70),(28,57,67),(30,72,65),(31,143,70),(29,176,75),(28,98,76),(28,76,76),(28,67,76),(28,90,76),(27,192,76),(26,245,74),(26,120,72)],
    "Anuradhapura": [(27,43,70),(28,49,66),(30,67,63),(31,138,68),(29,170,73),(28,91,75),(27,67,74),(28,60,74),(28,88,74),(27,183,74),(26,237,73),(26,113,71)],
    "Trincomalee":  [(26,155,78),(27,79,75),(28,52,72),(30,55,71),(32,70,73),(32,44,73),(31,52,73),(31,55,74),(30,90,76),(28,198,78),(26,361,80),(25,290,80)],
    "Arugam Bay":   [(27,209,80),(27,126,77),(28,82,74),(30,81,73),(31,89,75),(30,48,75),(30,56,75),(30,56,76),(29,83,78),(28,195,80),(26,379,83),(26,324,82)],
    "Jaffna":       [(26,133,72),(27,67,68),(29,53,64),(31,73,64),(33,78,68),(33,47,69),(32,52,69),(32,52,69),(31,74,70),(29,195,72),(27,318,74),(26,213,74)],
    "Mirissa":      [(27,58,79),(28,46,78),(29,81,79),(30,228,81),(29,381,83),(29,196,83),(29,151,83),(29,126,83),(29,196,82),(29,361,82),(28,304,82),(27,140,80)],
    "Hikkaduwa":    [(27,56,79),(28,44,78),(29,79,79),(30,225,81),(29,378,83),(29,193,83),(29,148,83),(29,123,83),(29,193,82),(29,358,82),(28,300,82),(27,138,80)],
}


def seed_destinations(db: Session):
    for d in SEED_DESTINATIONS:
        exists = db.query(Destination).filter(Destination.name == d["name"]).first()
        if not exists:
            db.add(Destination(**d))
    db.commit()


def seed_transport(db: Session):
    rows = db.query(Destination).all()
    name_to_id = {r.name: r.id for r in rows}

    for t in SEED_TRANSPORT_BY_NAME:
        from_id = name_to_id.get(t["from"])
        to_id = name_to_id.get(t["to"])
        if not from_id or not to_id:
            continue

        exists = db.query(TransportEdge).filter(
            TransportEdge.from_destination_id == from_id,
            TransportEdge.to_destination_id == to_id,
            TransportEdge.transport_type == t["transport_type"],
        ).first()

        if not exists:
            db.add(TransportEdge(
                from_destination_id=from_id,
                to_destination_id=to_id,
                transport_type=t["transport_type"],
                duration_hours=t["duration_hours"],
                cost_lkr=t["cost_lkr"],
            ))

            # Also add the reverse direction (bidirectional routes)
            rev_exists = db.query(TransportEdge).filter(
                TransportEdge.from_destination_id == to_id,
                TransportEdge.to_destination_id == from_id,
                TransportEdge.transport_type == t["transport_type"],
            ).first()
            if not rev_exists:
                db.add(TransportEdge(
                    from_destination_id=to_id,
                    to_destination_id=from_id,
                    transport_type=t["transport_type"],
                    duration_hours=t["duration_hours"],
                    cost_lkr=t["cost_lkr"],
                ))

    db.commit()


def seed_hotels(db: Session):
    name_to_id = {r.name: r.id for r in db.query(Destination).all()}
    for h in SEED_HOTELS:
        dest_id = name_to_id.get(h["dest"])
        if not dest_id:
            continue
        exists = db.query(Hotel).filter(
            Hotel.destination_id == dest_id,
            Hotel.name == h["name"],
        ).first()
        if not exists:
            db.add(Hotel(
                destination_id=dest_id,
                name=h["name"],
                address=h.get("address"),
                rating=h.get("rating"),
                price_level=h.get("price_level"),
                price_per_night_lkr=h.get("price_per_night_lkr"),
                lat=h.get("lat"),
                lng=h.get("lng"),
            ))
    db.commit()


def seed_events(db: Session):
    name_to_id = {r.name: r.id for r in db.query(Destination).all()}
    for e in SEED_EVENTS:
        exists = db.query(Event).filter(Event.name == e["name"]).first()
        if not exists:
            dest_id = name_to_id.get(e["dest"]) if e.get("dest") else None
            db.add(Event(
                name=e["name"],
                event_type=e.get("event_type"),
                destination_id=dest_id,
                start_date=e.get("start_date"),
                end_date=e.get("end_date"),
                expected_crowd_level=e.get("expected_crowd_level"),
                notes=e.get("notes"),
            ))
    db.commit()


def seed_climate(db: Session):
    name_to_id = {r.name: r.id for r in db.query(Destination).all()}
    for dest_name, months in SEED_CLIMATE.items():
        dest_id = name_to_id.get(dest_name)
        if not dest_id:
            continue
        for month_idx, (temp, rain, humidity) in enumerate(months, start=1):
            exists = db.query(ClimateMonthly).filter(
                ClimateMonthly.destination_id == dest_id,
                ClimateMonthly.month == month_idx,
            ).first()
            if not exists:
                db.add(ClimateMonthly(
                    destination_id=dest_id,
                    month=month_idx,
                    avg_temp_c=temp,
                    rainfall_mm=rain,
                    humidity_pct=humidity,
                ))
    db.commit()
