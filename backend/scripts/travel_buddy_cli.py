#!/usr/bin/env python3
"""
travel_buddy_cli.py
────────────────────
A terminal-based conversational interface for the TravelLanka AI guide.
Talks to the local FastAPI backend via /itinerary/chat.

Usage:
    python scripts/travel_buddy_cli.py

Make sure the backend is running:
    docker compose up -d
"""

import json
import sys
import textwrap
import requests

BASE_URL = "http://localhost:8000"
CHAT_ENDPOINT = f"{BASE_URL}/itinerary/chat"

# ── ANSI colours ──────────────────────────────────────────────────────────────
RESET   = "\033[0m"
BOLD    = "\033[1m"
CYAN    = "\033[96m"
GREEN   = "\033[92m"
YELLOW  = "\033[93m"
MAGENTA = "\033[95m"
RED     = "\033[91m"
DIM     = "\033[2m"


def banner():
    print(f"""
{CYAN}{BOLD}
 ████████╗██████╗  █████╗ ██╗   ██╗███████╗██╗
    ██╔══╝██╔══██╗██╔══██╗██║   ██║██╔════╝██║
    ██║   ██████╔╝███████║██║   ██║█████╗  ██║
    ██║   ██╔══██╗██╔══██║╚██╗ ██╔╝██╔══╝  ██║
    ██║   ██║  ██║██║  ██║ ╚████╔╝ ███████╗███████╗
    ╚═╝   ╚═╝  ╚═╝╚═╝  ╚═╝  ╚═══╝  ╚══════╝╚══════╝
            L A N K A   —   A I   G U I D E
{RESET}""")
    print(f"{DIM}  Type your trip description to get started.")
    print(f"  Type 'quit' or 'exit' to stop. Type 'itinerary' to see the current plan.{RESET}\n")


def print_buddy(text: str):
    """Print the AI guide's message in a branded style."""
    prefix = f"{CYAN}{BOLD}🌴 Travel Buddy:{RESET} "
    wrapped = textwrap.fill(text, width=80, subsequent_indent="                 ")
    print(f"\n{prefix}{wrapped}\n")


def print_itinerary(itinerary: dict):
    """Pretty-print the current itinerary in the terminal."""
    if not itinerary:
        print(f"{YELLOW}  (No itinerary generated yet){RESET}\n")
        return

    total = itinerary.get("total_cost_lkr", 0)
    remaining = itinerary.get("remaining_budget_lkr", 0)
    bd = itinerary.get("cost_breakdown", {})

    print(f"\n{GREEN}{BOLD}{'─'*60}")
    print(f"  📋  CURRENT ITINERARY")
    print(f"{'─'*60}{RESET}")
    print(f"  {BOLD}Total Cost  :{RESET} {total:,.0f} LKR")
    print(f"  {BOLD}Remaining   :{RESET} {remaining:,.0f} LKR")
    print(f"  {BOLD}Breakdown   :{RESET} 🏨 {bd.get('hotel_lkr', 0):,.0f}  🍛 {bd.get('food_lkr', 0):,.0f}  🎟 {bd.get('activities_lkr', 0):,.0f}  🚌 {bd.get('transport_lkr', 0):,.0f}")

    print(f"\n{GREEN}  📅 DAILY PLAN{RESET}")
    for d in itinerary.get("days", []):
        hotel = d.get("hotel")
        hotel_str = f"{hotel['name']}  ({hotel.get('price_per_night_lkr', '?'):,.0f} LKR/night)" if hotel else "No hotel assigned"
        atts = [a["name"] for a in (d.get("morning", []) + d.get("afternoon", []))]
        atts_str = ", ".join(atts) if atts else "Local exploration"

        print(f"\n  {BOLD}Day {d['day']} · {d['base']}{RESET}")
        print(f"    🏨  {hotel_str}")
        print(f"    📸  {atts_str}")
        print(f"    💸  Daily cost: {d.get('day_cost_lkr', 0):,.0f} LKR")

    legs = itinerary.get("legs", [])
    if legs:
        print(f"\n  {GREEN}🚌 TRANSPORT LEGS{RESET}")
        for leg in legs:
            print(f"    {leg['from_place']} → {leg['to_place']}  [{leg['transport_type'].upper()} · {leg['duration_hours']}h · {leg['cost_lkr']:,.0f} LKR]")

    print(f"\n{GREEN}{'─'*60}{RESET}\n")


def call_chat(message: str, history: list, current_itinerary: dict | None, user_profile: dict | None) -> dict:
    payload = {
        "message": message,
        "history": history,
        "current_itinerary": current_itinerary,
        "user_profile": user_profile
    }
    try:
        resp = requests.post(CHAT_ENDPOINT, json=payload, timeout=120)
        resp.raise_for_status()
        return resp.json()
    except requests.exceptions.ConnectionError:
        print(f"\n{RED}  ❌ Cannot connect to backend at {BASE_URL}.")
        print(f"     Make sure Docker is running: docker compose up -d{RESET}\n")
        sys.exit(1)
    except requests.exceptions.HTTPError as e:
        print(f"\n{RED}  ❌ Backend error: {e.response.status_code} — {e.response.text[:300]}{RESET}\n")
        return {"reply": "I had a small hiccup on my end. Try again!", "itinerary": None, "updated": False}


def main():
    banner()

    history = []
    current_itinerary = None
    user_profile = None

    # Opening line from the guide
    print_buddy(
        "Hey there! 👋 I'm your TravelLanka guide — think of me as a local friend "
        "who knows Sri Lanka inside out. Tell me about your dream trip! "
        "What city are you thinking? How long? Any budget in mind? 🌊🏔️"
    )

    while True:
        try:
            user_input = input(f"{MAGENTA}{BOLD}  You: {RESET}").strip()
        except (EOFError, KeyboardInterrupt):
            print(f"\n{CYAN}  Safe travels! See you next time! 🌴{RESET}\n")
            break

        if not user_input:
            continue

        if user_input.lower() in ("quit", "exit", "bye", "q"):
            print_buddy("Have an amazing trip! Sri Lanka is waiting for you! 🌺 Safe travels! 🛫")
            break

        if user_input.lower() in ("itinerary", "show", "plan", "show itinerary"):
            print_itinerary(current_itinerary)
            continue

        # Add to history
        history.append({"role": "user", "content": user_input})

        print(f"\n{DIM}  ⏳ Thinking...{RESET}", flush=True)

        result = call_chat(user_input, history, current_itinerary, user_profile)

        reply = result.get("reply", "")
        updated = result.get("updated", False)
        new_itinerary = result.get("itinerary")
        user_profile = result.get("user_profile") or user_profile

        print_buddy(reply)

        if updated and new_itinerary:
            current_itinerary = new_itinerary
            print_itinerary(current_itinerary)

        # Store assistant reply in history
        history.append({"role": "assistant", "content": reply})


if __name__ == "__main__":
    main()
