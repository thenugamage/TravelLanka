#!/usr/bin/env python3
"""
TravelLanka GPS Movement Simulator
===================================
Simulates real-time device movement inside the Android emulator by sending
GPS coordinates periodically via `adb emu geo fix`.

Quick start
-----------
1. Start your Android emulator in Android Studio / AVD Manager.
2. Run Flutter app:  flutter run
3. In a separate terminal: python tools/gps_simulator.py --list
4. Pick a route:     python tools/gps_simulator.py --route colombo_city

Usage
-----
  python tools/gps_simulator.py                          List available routes
  python tools/gps_simulator.py --route <name>           Run a named route once
  python tools/gps_simulator.py --route <name> --loop    Loop the route forever
  python tools/gps_simulator.py --route <name> --interval 2  Set update interval (sec)
  python tools/gps_simulator.py --lat 6.9271 --lng 79.8612   Send a single fix
  python tools/gps_simulator.py --route <name> --speed 2.0   2× faster playback

Press Ctrl+C at any time to stop.

Verifying GPS updates in the emulator
--------------------------------------
  Option A — Extended controls: emulator → ⋮ → Location — you'll see the
             coordinates update as the script runs.
  Option B — In the Flutter app open the Nearby Places screen; the location
             label at the top should change as the simulated device moves.
  Option C — adb shell dumpsys location  (shows last known fix in the shell)

Notes
-----
  adb emu geo fix <longitude> <latitude>   ← longitude comes FIRST
  Altitude defaults to 0 m (sea level).
  Requires ADB in PATH (comes with Android SDK platform-tools).
"""

import subprocess
import time
import sys
import math
import argparse
from dataclasses import dataclass, field
from typing import Optional

# ── Data types ────────────────────────────────────────────────────────────────

@dataclass
class Waypoint:
    lat: float
    lng: float
    label: str = ""


# ── Sri Lanka routes ──────────────────────────────────────────────────────────

ROUTES: dict[str, dict] = {
    "colombo_city": {
        "name": "Colombo City Tour",
        "description": "Loop around central Colombo landmarks (~12 km)",
        "waypoints": [
            Waypoint(6.9271, 79.8612, "Colombo Fort"),
            Waypoint(6.9319, 79.8478, "Pettah Market"),
            Waypoint(6.9223, 79.8431, "Slave Island"),
            Waypoint(6.9100, 79.8478, "Galle Face Green"),
            Waypoint(6.8935, 79.8564, "Bambalapitiya"),
            Waypoint(6.8741, 79.8588, "Wellawatta"),
            Waypoint(6.8962, 79.8735, "Nugegoda"),
            Waypoint(6.9020, 79.8760, "Borella"),
            Waypoint(6.9148, 79.8711, "Maradana"),
            Waypoint(6.9271, 79.8612, "Colombo Fort"),  # close the loop
        ],
    },
    "colombo_to_kandy": {
        "name": "Colombo → Kandy (A1 Highway)",
        "description": "113 km drive along the main highway through the hill country",
        "waypoints": [
            Waypoint(6.9271, 79.8612, "Colombo Fort"),
            Waypoint(6.9744, 79.8996, "Rajagiriya"),
            Waypoint(7.0733, 79.9997, "Kadawatha"),
            Waypoint(7.0978, 80.0561, "Nittambuwa"),
            Waypoint(7.1647, 80.1373, "Veyangoda"),
            Waypoint(7.1882, 80.1495, "Kegalle"),
            Waypoint(7.2511, 80.3607, "Mawanella"),
            Waypoint(7.2693, 80.4773, "Peradeniya Junction"),
            Waypoint(7.2906, 80.6337, "Kandy City"),
        ],
    },
    "galle_coast": {
        "name": "Southern Coastal Route",
        "description": "Colombo → Galle along the Indian Ocean coast (~116 km)",
        "waypoints": [
            Waypoint(6.9271, 79.8612, "Colombo"),
            Waypoint(6.8200, 79.9113, "Dehiwala"),
            Waypoint(6.7741, 79.9729, "Moratuwa"),
            Waypoint(6.5992, 79.9738, "Panadura"),
            Waypoint(6.4269, 80.0036, "Kalutara"),
            Waypoint(6.2281, 80.0576, "Beruwala"),
            Waypoint(6.1147, 80.1321, "Aluthgama"),
            Waypoint(6.0535, 80.2210, "Galle Fort"),
        ],
    },
    "kandy_city": {
        "name": "Kandy City Loop",
        "description": "Temple of the Tooth, Kandy Lake and surroundings (~5 km)",
        "waypoints": [
            Waypoint(7.2906, 80.6337, "Kandy City Centre"),
            Waypoint(7.2960, 80.6413, "Temple of the Tooth"),
            Waypoint(7.2994, 80.6480, "Kandy Lake North"),
            Waypoint(7.2948, 80.6530, "Royal Palace Park"),
            Waypoint(7.2848, 80.6409, "Kandy Lake South"),
            Waypoint(7.2820, 80.6330, "Dalada Veediya"),
            Waypoint(7.2836, 80.6284, "Kandy Bus Station"),
            Waypoint(7.2906, 80.6337, "Kandy City Centre"),  # close the loop
        ],
    },
    "negombo_beach": {
        "name": "Negombo Beach Strip",
        "description": "Along Negombo beach and lagoon (~8 km)",
        "waypoints": [
            Waypoint(7.2083, 79.8358, "Negombo Town"),
            Waypoint(7.2183, 79.8290, "Negombo Beach"),
            Waypoint(7.2295, 79.8247, "Lewis Place"),
            Waypoint(7.2476, 79.8162, "Lagoon View"),
            Waypoint(7.2620, 79.8090, "Negombo North"),
            Waypoint(7.2476, 79.8162, "Lagoon View"),
            Waypoint(7.2083, 79.8358, "Negombo Town"),  # close the loop
        ],
    },
    "sigiriya_triangle": {
        "name": "Sigiriya Cultural Triangle",
        "description": "Sigiriya → Polonnaruwa → Anuradhapura → Dambulla loop (~220 km)",
        "waypoints": [
            Waypoint(7.9570, 80.7603, "Sigiriya Rock"),
            Waypoint(7.9403, 81.0188, "Polonnaruwa"),
            Waypoint(8.0789, 80.7419, "Habarana"),
            Waypoint(8.3114, 80.4037, "Anuradhapura"),
            Waypoint(8.0151, 80.5093, "Kekirawa"),
            Waypoint(7.8742, 80.6516, "Dambulla"),
            Waypoint(7.9570, 80.7603, "Sigiriya Rock"),  # close the loop
        ],
    },
    "ella_highlands": {
        "name": "Ella Hill Country",
        "description": "Scenic highland route through tea country (~40 km)",
        "waypoints": [
            Waypoint(6.8667, 81.0466, "Ella"),
            Waypoint(6.9068, 80.9521, "Bandarawela"),
            Waypoint(6.9497, 80.7891, "Nuwara Eliya"),
            Waypoint(6.9068, 80.9521, "Bandarawela"),
            Waypoint(6.8667, 81.0466, "Ella"),
        ],
    },
    "mirissa_whale_watch": {
        "name": "Mirissa & South Coast",
        "description": "Mirissa → Weligama → Matara (~20 km)",
        "waypoints": [
            Waypoint(5.9490, 80.4716, "Mirissa Beach"),
            Waypoint(5.9720, 80.4310, "Weligama"),
            Waypoint(5.9734, 80.4123, "Weligama Bay"),
            Waypoint(5.9549, 80.5550, "Matara"),
            Waypoint(5.9490, 80.4716, "Mirissa Beach"),
        ],
    },
}


# ── ADB helpers ───────────────────────────────────────────────────────────────

def detect_emulator() -> Optional[str]:
    """Return the serial of the first running emulator, or None."""
    try:
        result = subprocess.run(
            ["adb", "devices"],
            capture_output=True, text=True, timeout=5,
        )
    except FileNotFoundError:
        print("[ERROR] 'adb' not found. Add Android SDK platform-tools to PATH.")
        print("        Typical path: C:\\Users\\<you>\\AppData\\Local\\Android\\Sdk\\platform-tools")
        sys.exit(1)
    except subprocess.TimeoutExpired:
        print("[ERROR] ADB timed out. Is the ADB server running?")
        return None

    for line in result.stdout.splitlines():
        parts = line.strip().split()
        if len(parts) >= 2 and parts[0].startswith("emulator") and parts[1] == "device":
            return parts[0]

    return None


def send_gps_fix(serial: str, lat: float, lng: float, altitude: float = 0.0) -> bool:
    """Send a single GPS fix to the emulator. Returns True on success."""
    try:
        result = subprocess.run(
            # Note: adb emu geo fix takes LONGITUDE first, then LATITUDE
            ["adb", "-s", serial, "emu", "geo", "fix",
             f"{lng:.6f}", f"{lat:.6f}", f"{altitude:.1f}"],
            capture_output=True, text=True, timeout=5,
        )
        return result.returncode == 0
    except subprocess.TimeoutExpired:
        return False
    except Exception as e:
        print(f"[WARN] ADB error: {e}")
        return False


# ── Interpolation ─────────────────────────────────────────────────────────────

def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    """Great-circle distance in kilometres between two lat/lng points."""
    r = 6371.0
    d_lat = math.radians(lat2 - lat1)
    d_lng = math.radians(lng2 - lng1)
    a = (math.sin(d_lat / 2) ** 2 +
         math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) *
         math.sin(d_lng / 2) ** 2)
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def interpolate_route(waypoints: list[Waypoint], step_km: float = 0.05) -> list[Waypoint]:
    """
    Expand a list of waypoints into a dense sequence of intermediate points
    spaced ~step_km apart. Labels are kept only at the original waypoints.
    """
    if len(waypoints) < 2:
        return waypoints

    dense: list[Waypoint] = []
    for i in range(len(waypoints) - 1):
        a, b = waypoints[i], waypoints[i + 1]
        dist = _haversine_km(a.lat, a.lng, b.lat, b.lng)
        steps = max(1, int(dist / step_km))

        for s in range(steps):
            t = s / steps
            lat = a.lat + t * (b.lat - a.lat)
            lng = a.lng + t * (b.lng - a.lng)
            label = a.label if s == 0 else ""
            dense.append(Waypoint(lat, lng, label))

    dense.append(waypoints[-1])  # include final waypoint
    return dense


# ── Simulator ─────────────────────────────────────────────────────────────────

def run_route(
    serial: str,
    route_key: str,
    interval: float = 3.0,
    speed: float = 1.0,
    loop: bool = False,
) -> None:
    route = ROUTES[route_key]
    waypoints = route["waypoints"]

    # step_km: smaller = smoother movement; scale with speed so fast runs skip less
    step_km = 0.05 * speed
    points = interpolate_route(waypoints, step_km=step_km)
    effective_interval = interval / speed

    print(f"\n  Route   : {route['name']}")
    print(f"  Info    : {route['description']}")
    print(f"  Points  : {len(points)} GPS fixes")
    print(f"  Interval: {effective_interval:.1f}s per fix")
    print(f"  Loop    : {'yes' if loop else 'no'}")
    print(f"  Emulator: {serial}")
    print("\n  Press Ctrl+C to stop.\n")

    run_count = 0
    try:
        while True:
            run_count += 1
            if loop and run_count > 1:
                print(f"  [loop #{run_count}] Restarting route...\n")

            for idx, pt in enumerate(points):
                label_str = f"  → {pt.label}" if pt.label else ""
                print(
                    f"  [{idx + 1:>4}/{len(points)}] "
                    f"lat={pt.lat:.5f}  lng={pt.lng:.5f}{label_str}",
                    end="\r",
                    flush=True,
                )

                ok = send_gps_fix(serial, pt.lat, pt.lng)
                if not ok:
                    print(f"\n  [WARN] Fix #{idx + 1} failed — emulator still connected?")

                time.sleep(effective_interval)

            print(f"\n  Route complete.")
            if not loop:
                break

    except KeyboardInterrupt:
        print("\n\n  Stopped by user.")


def send_single_fix(serial: str, lat: float, lng: float) -> None:
    print(f"  Sending fix: lat={lat}  lng={lng}  → emulator {serial}")
    ok = send_gps_fix(serial, lat, lng)
    if ok:
        print("  Done.")
    else:
        print("  [ERROR] Fix failed.")


def list_routes() -> None:
    print("\n  Available routes:")
    print(f"  {'Key':<25} {'Name':<35} Description")
    print("  " + "-" * 95)
    for key, r in ROUTES.items():
        print(f"  {key:<25} {r['name']:<35} {r['description']}")
    print()


# ── Entry point ───────────────────────────────────────────────────────────────

def main() -> None:
    parser = argparse.ArgumentParser(
        prog="gps_simulator.py",
        description="Simulate GPS movement in the Android emulator for TravelLanka.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )
    parser.add_argument("--list",     action="store_true", help="List all available routes and exit.")
    parser.add_argument("--route",    type=str,   default=None,  help="Name of route to simulate.")
    parser.add_argument("--interval", type=float, default=3.0,   help="Seconds between GPS fixes (default: 3).")
    parser.add_argument("--speed",    type=float, default=1.0,   help="Playback speed multiplier (default: 1.0).")
    parser.add_argument("--loop",     action="store_true",        help="Repeat the route indefinitely.")
    parser.add_argument("--lat",      type=float, default=None,  help="Latitude for a one-shot GPS fix.")
    parser.add_argument("--lng",      type=float, default=None,  help="Longitude for a one-shot GPS fix.")
    parser.add_argument("--serial",   type=str,   default=None,  help="Emulator serial (auto-detected if omitted).")

    args = parser.parse_args()

    if args.list:
        list_routes()
        return

    # ── Detect emulator ──────────────────────────────────────────────────────
    serial = args.serial or detect_emulator()
    if serial is None:
        print("[ERROR] No running emulator found.")
        print("        Start one via Android Studio → Device Manager → Play button.")
        sys.exit(1)
    print(f"[INFO]  Emulator detected: {serial}")

    # ── Single fix mode ──────────────────────────────────────────────────────
    if args.lat is not None and args.lng is not None:
        send_single_fix(serial, args.lat, args.lng)
        return

    # ── Route mode ───────────────────────────────────────────────────────────
    if args.route is None:
        list_routes()
        parser.print_usage()
        print("\n  Tip: use --route <name> to start a simulation.")
        return

    if args.route not in ROUTES:
        print(f"[ERROR] Unknown route '{args.route}'. Run --list to see available routes.")
        sys.exit(1)

    if args.interval <= 0:
        print("[ERROR] --interval must be > 0.")
        sys.exit(1)

    if args.speed <= 0:
        print("[ERROR] --speed must be > 0.")
        sys.exit(1)

    run_route(
        serial=serial,
        route_key=args.route,
        interval=args.interval,
        speed=args.speed,
        loop=args.loop,
    )


if __name__ == "__main__":
    main()
