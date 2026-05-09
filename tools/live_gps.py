#!/usr/bin/env python3
"""
TravelLanka Live GPS Bridge
============================
Reads your laptop's real location and streams it into the Android emulator
continuously via `adb emu geo fix`, so the Flutter app behaves as if the
emulator is a real phone moving with you.

Location methods (tried in order):
  1. Windows Location API  — uses WiFi triangulation, ~30–100 m accuracy.
                             Requires: Windows 10/11, Location Services ON,
                             WiFi connected.
  2. IP geolocation        — city-level only (~1–5 km), no extra dependencies.
                             Useful as a fallback to at least get the right city.

Requirements
------------
  pip install requests      ← only needed for method 2 (IP fallback)
  Windows 10/11 with Location Services enabled (Settings → Privacy &
  Security → Location → On)

Quick start
-----------
  python tools/live_gps.py              # auto-detect emulator, update every 5 s
  python tools/live_gps.py --interval 3 # faster updates
  python tools/live_gps.py --once        # send one fix then exit
  python tools/live_gps.py --method ip   # force IP fallback (city-level)

Enabling Windows Location Services
------------------------------------
  Start → Settings → Privacy & Security → Location
    ✓ "Location services"  → On
    ✓ "Let apps access your location" → On
  Reconnect WiFi if it was off — WiFi is the primary source for positioning.

Verifying the fix reached the emulator
---------------------------------------
  Option A: Emulator extended controls  →  ⋮  →  Location tab
  Option B: Flutter app → Nearby Places — should show your real city
  Option C: adb shell dumpsys location | grep -i fused
"""

import subprocess
import time
import sys
import json
import argparse
from typing import Optional, Tuple

# ── Windows Location API (PowerShell / WinRT) ─────────────────────────────────

# Runs inside PowerShell using the built-in Windows.Devices.Geolocation WinRT
# class. No pip install needed. Works on Windows 10 / 11.
_WINRT_SCRIPT = r"""
try {
    Add-Type -AssemblyName System.Runtime.WindowsRuntime | Out-Null

    $null = [Windows.Devices.Geolocation.Geolocator,
             Windows.Devices.Geolocation,
             ContentType=WindowsRuntime]

    $gl = New-Object Windows.Devices.Geolocation.Geolocator
    $gl.DesiredAccuracy = [Windows.Devices.Geolocation.PositionAccuracy]::High

    # GetGeopositionAsync returns an IAsyncOperation — poll until done
    $task    = $gl.GetGeopositionAsync()
    $timeout = (Get-Date).AddSeconds(12)
    while ($task.Status -notin @('RanToCompletion','Faulted','Canceled')) {
        if ((Get-Date) -gt $timeout) { throw 'GPS timeout after 12 s' }
        Start-Sleep -Milliseconds 250
    }
    if ($task.Status -ne 'RanToCompletion') {
        throw "Task ended with status: $($task.Status)"
    }

    $pos = $task.Result
    $lat = $pos.Coordinate.Point.Position.Latitude
    $lng = $pos.Coordinate.Point.Position.Longitude
    $acc = [math]::Round($pos.Coordinate.Accuracy, 1)
    Write-Output "OK $lat $lng $acc"

} catch {
    Write-Output "ERR $_"
}
"""


def _get_location_windows() -> Optional[Tuple[float, float, float]]:
    """
    Use the Windows Location API (WinRT Geolocator) via PowerShell.
    Returns (lat, lng, accuracy_m) or None on failure.
    """
    try:
        result = subprocess.run(
            ["powershell", "-NoProfile", "-NonInteractive",
             "-ExecutionPolicy", "Bypass", "-Command", _WINRT_SCRIPT],
            capture_output=True, text=True, timeout=20,
        )
        output = result.stdout.strip()
        if output.startswith("OK"):
            parts = output.split()
            return float(parts[1]), float(parts[2]), float(parts[3])
        # Print the PowerShell error so the user can diagnose
        err_detail = output.replace("ERR ", "", 1) or result.stderr.strip()
        print(f"  [windows api] {err_detail}")
    except subprocess.TimeoutExpired:
        print("  [windows api] timed out waiting for GPS fix")
    except Exception as e:
        print(f"  [windows api] unexpected error: {e}")
    return None


# ── IP Geolocation fallback ───────────────────────────────────────────────────

def _get_location_ip() -> Optional[Tuple[float, float, float]]:
    """
    City-level location from ip-api.com (free, no key needed).
    Returns (lat, lng, accuracy_m) where accuracy is a rough estimate.
    """
    try:
        import urllib.request
        with urllib.request.urlopen("http://ip-api.com/json/", timeout=8) as r:
            data = json.loads(r.read().decode())
        if data.get("status") == "success":
            lat = float(data["lat"])
            lng = float(data["lon"])
            city = data.get("city", "unknown")
            print(f"  [ip fallback] city: {city} — accuracy is city-level only (~1–5 km)")
            return lat, lng, 2000.0  # accuracy estimate for IP-based fix
    except Exception as e:
        print(f"  [ip fallback] failed: {e}")
    return None


# ── Location dispatcher ───────────────────────────────────────────────────────

def get_laptop_location(method: str = "auto") -> Optional[Tuple[float, float, float]]:
    """
    Get current laptop location.
    method: "auto" | "windows" | "ip"
    Returns (lat, lng, accuracy_m) or None.
    """
    if method in ("auto", "windows"):
        fix = _get_location_windows()
        if fix:
            return fix
        if method == "windows":
            return None  # don't try IP if user explicitly chose windows

    # IP fallback
    return _get_location_ip()


# ── ADB helpers ───────────────────────────────────────────────────────────────

def detect_emulator() -> Optional[str]:
    """Return serial of the first connected emulator, or None."""
    try:
        result = subprocess.run(
            ["adb", "devices"],
            capture_output=True, text=True, timeout=5,
        )
    except FileNotFoundError:
        print("[ERROR] 'adb' not found. Add Android SDK platform-tools to PATH.")
        print("        C:\\Users\\<you>\\AppData\\Local\\Android\\Sdk\\platform-tools")
        sys.exit(1)

    for line in result.stdout.splitlines():
        parts = line.strip().split()
        if len(parts) >= 2 and parts[0].startswith("emulator") and parts[1] == "device":
            return parts[0]
    return None


def send_gps_fix(serial: str, lat: float, lng: float) -> bool:
    """Push a GPS fix to the emulator. Note: adb takes longitude first."""
    try:
        r = subprocess.run(
            ["adb", "-s", serial, "emu", "geo", "fix",
             f"{lng:.6f}", f"{lat:.6f}", "0"],
            capture_output=True, text=True, timeout=5,
        )
        return r.returncode == 0
    except Exception:
        return False


# ── Main loop ─────────────────────────────────────────────────────────────────

def run(args: argparse.Namespace) -> None:
    # ── Detect emulator ──────────────────────────────────────────────────────
    serial = args.serial or detect_emulator()
    if serial is None:
        print("[ERROR] No running emulator found.")
        print("        Start one via Android Studio → Device Manager.")
        sys.exit(1)
    print(f"[INFO]  Emulator : {serial}")
    print(f"[INFO]  Method   : {args.method}")
    print(f"[INFO]  Interval : {args.interval} s")
    print(f"[INFO]  Mode     : {'single fix' if args.once else 'continuous'}")
    print()

    iteration = 0
    try:
        while True:
            iteration += 1
            print(f"  [{iteration}] Getting laptop location…", end=" ", flush=True)

            fix = get_laptop_location(args.method)
            if fix is None:
                print("FAILED — will retry next interval.")
            else:
                lat, lng, acc = fix
                print(f"lat={lat:.5f}  lng={lng:.5f}  accuracy=±{acc:.0f} m", end=" ")

                ok = send_gps_fix(serial, lat, lng)
                print("✓ sent" if ok else "✗ adb failed")

            if args.once:
                break

            time.sleep(args.interval)

    except KeyboardInterrupt:
        print("\n\n[INFO]  Stopped.")


# ── Entry point ───────────────────────────────────────────────────────────────

def main() -> None:
    parser = argparse.ArgumentParser(
        prog="live_gps.py",
        description="Stream your laptop's real GPS/WiFi location into the Android emulator.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )
    parser.add_argument(
        "--method", choices=["auto", "windows", "ip"], default="auto",
        help="Location source: auto (try windows then ip), windows, or ip (default: auto)",
    )
    parser.add_argument(
        "--interval", type=float, default=5.0,
        help="Seconds between location updates (default: 5)",
    )
    parser.add_argument(
        "--once", action="store_true",
        help="Send a single fix then exit (useful for one-shot testing)",
    )
    parser.add_argument(
        "--serial", type=str, default=None,
        help="Emulator serial (auto-detected if omitted)",
    )

    args = parser.parse_args()

    if args.interval <= 0:
        print("[ERROR] --interval must be > 0")
        sys.exit(1)

    print("=" * 60)
    print("  TravelLanka Live GPS Bridge")
    print("=" * 60)
    print()
    print("  Before running, make sure:")
    print("  1. Windows Location Services are ON")
    print("     Settings → Privacy & Security → Location → On")
    print("  2. WiFi is connected (WiFi = main location source)")
    print("  3. Android emulator is running")
    print()

    run(args)


if __name__ == "__main__":
    main()
