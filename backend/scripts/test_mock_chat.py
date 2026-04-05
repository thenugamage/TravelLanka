import requests
import json

BASE_URL = "http://localhost:8000/itinerary/chat"

print("--- TEST 1: Initial Prompt ---")
payload = {
    "message": "I want to go to Nuwara Eliya for 3 days with 4 people, budget 70000, starting from Hambantota",
    "history": [],
    "current_itinerary": None,
    "user_profile": None
}
resp = requests.post(BASE_URL, json=payload)
data = resp.json()
print("REPLY:", data.get("reply"))
print("PROFILE:", data.get("user_profile"))
prof = data.get("user_profile")

if not data.get("itinerary"):
    print("--- TEST 2: Fulfilling Preferences ---")
    payload2 = {
        "message": "We like relaxing nature spots, prefer budget hotels, and will take the bus.",
        "history": [
            {"role": "user", "content": payload["message"]},
            {"role": "assistant", "content": data.get("reply")}
        ],
        "current_itinerary": None,
        "user_profile": prof
    }
    resp2 = requests.post(BASE_URL, json=payload2)
    data = resp2.json()
    print("REPLY:", data.get("reply"))
    print("PROFILE:", data.get("user_profile"))
    if data.get("itinerary"):
        print("Total Cost:", data.get("itinerary").get("total_cost_lkr"))
        print("Destination path:", [d["base"] for d in data.get("itinerary").get("days")])

print("--- TEST 3: Modification Overflow ---")
payload3 = {
    "message": "Actually, upgrade our hotel to luxury.",
    "history": [],
    "current_itinerary": data.get("itinerary"),
    "user_profile": data.get("user_profile")
}
resp3 = requests.post(BASE_URL, json=payload3)
data3 = resp3.json()
print("REPLY:", data3.get("reply"))
print("Profile After:", data3.get("user_profile"))
if data3.get("itinerary"):
    print("New total cost:", data3.get("itinerary").get("total_cost_lkr"))
