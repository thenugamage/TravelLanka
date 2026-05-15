#!/usr/bin/env python3
"""
Set the active location override on the running TravelLanka Location Server.

Used as a lightweight preLaunchTask for each F5/debug launch.
Sends a single HTTP request and exits in under one second.
Does NOT start, stop, or restart the server — the server must already
be running (started by the "loc: server" VS Code task on folder open).

If the server is unreachable the warning is printed and the script exits 0
so the Flutter debug session still launches rather than being blocked.

Usage:
  python tools/set_location.py --city kandy
  python tools/set_location.py --lat 7.29 --lng 80.63
  python tools/set_location.py --real          # back to real GPS
  python tools/set_location.py                 # no change, just ping
"""

import argparse
import json
import sys
import urllib.error
import urllib.request

PORT = 8001
_BASE = f"http://localhost:{PORT}"


def _post(path: str, payload: dict | None = None) -> dict:
    data = json.dumps(payload).encode() if payload is not None else b""
    req = urllib.request.Request(
        f"{_BASE}{path}",
        data=data,
        method="POST",
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=3) as resp:
        return json.loads(resp.read())


def _get(path: str) -> dict:
    req = urllib.request.Request(f"{_BASE}{path}", method="GET")
    with urllib.request.urlopen(req, timeout=3) as resp:
        return json.loads(resp.read())


def main() -> None:
    p = argparse.ArgumentParser(description="Set TravelLanka location override.")
    group = p.add_mutually_exclusive_group()
    group.add_argument("--city",  default=None, help="Named Sri Lanka city")
    group.add_argument("--real",  action="store_true", help="Switch back to real GPS")
    p.add_argument("--lat", type=float, default=None)
    p.add_argument("--lng", type=float, default=None)
    args = p.parse_args()

    try:
        if args.real:
            result = _post("/reset")
            print(f"[loc-server] mode=real  (GPS / Windows Location Services)")

        elif args.city:
            result = _post("/override", {"city": args.city})
            print(f"[loc-server] mode=override  city={args.city}  "
                  f"({result.get('lat', '?')}, {result.get('lng', '?')})")

        elif args.lat is not None and args.lng is not None:
            result = _post("/override", {"lat": args.lat, "lng": args.lng})
            print(f"[loc-server] mode=override  "
                  f"lat={args.lat}  lng={args.lng}")

        else:
            # Just ping — no change
            result = _get("/status")
            mode  = result.get("mode", "?")
            label = result.get("label") or result.get("note", "")
            print(f"[loc-server] running  mode={mode}  {label}")

    except urllib.error.URLError:
        print(
            f"[loc-server] WARNING: server not reachable on port {PORT}.\n"
            f"  Start it via: Terminal › Run Task › loc: server\n"
            f"  Flutter will still launch — location features may be limited."
        )

    sys.exit(0)


if __name__ == "__main__":
    main()
