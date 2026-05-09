#!/usr/bin/env python3
"""
TravelLanka Host Location Server  —  port 8001
===============================================
Runs on the developer's Windows laptop.  The Android emulator reaches it
via the special loopback alias  10.0.2.2:8001.

Real-location mode (default):
  Detects the laptop's actual position via WiFi + Google API / Windows
  Location Services.  Same APIs used in production.

Override mode (evaluation / testing):
  Lock the server to any Sri Lanka city so the full stack (nearby places,
  weather, smart planner) is exercised with real API calls for that location.

  CLI:     python tools/location_server.py --city kandy
           python tools/location_server.py --lat 7.2906 --lng 80.6337
  Runtime: POST http://localhost:8001/override  {"city": "kandy"}
           POST http://localhost:8001/override  {"lat": 7.2906, "lng": 80.6337}
           POST http://localhost:8001/reset     (back to real location)
  Check:   GET  http://localhost:8001/status

Available --city names:
  colombo, kandy, galle, negombo, jaffna, anuradhapura, trincomalee,
  polonnaruwa, sigiriya, batticaloa, nuwara_eliya, ella, mirissa,
  unawatuna, dambulla, matara
"""

import argparse
import json
import os
import re
import socket
import subprocess
import urllib.request
import urllib.error
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path
from typing import Optional, Tuple

PORT = 8001

# ── Named Sri Lanka test locations ────────────────────────────────────────────

CITIES: dict[str, Tuple[float, float]] = {
    "colombo":      (6.9271,  79.8612),
    "kandy":        (7.2906,  80.6337),
    "galle":        (6.0535,  80.2210),
    "negombo":      (7.2083,  79.8358),
    "jaffna":       (9.6615,  80.0255),
    "anuradhapura": (8.3114,  80.4037),
    "trincomalee":  (8.5921,  81.2330),
    "polonnaruwa":  (7.9403,  81.0188),
    "sigiriya":     (7.9570,  80.7603),
    "batticaloa":   (7.7167,  81.7000),
    "nuwara_eliya": (6.9497,  80.7891),
    "ella":         (6.8667,  81.0466),
    "mirissa":      (5.9490,  80.4716),
    "unawatuna":    (6.0128,  80.2493),
    "dambulla":     (7.8742,  80.6516),
    "matara":       (5.9549,  80.5550),
}

# ── Global override (None = use real location detection) ─────────────────────
# Tuple: (lat, lng, accuracy, label)
_override: Optional[Tuple[float, float, float, str]] = None

# ── Load Google Maps API key from root .env ───────────────────────────────────

def _load_env_key() -> str:
    env_path = Path(__file__).parent.parent / ".env"
    if env_path.exists():
        for line in env_path.read_text(encoding="utf-8").splitlines():
            line = line.strip()
            if line.startswith("GOOGLE_MAP_BACKEND_KEY="):
                return line.split("=", 1)[1].strip().strip('"').strip("'")
    return os.getenv("GOOGLE_MAP_BACKEND_KEY", "")


API_KEY = _load_env_key()

# ── Method 1: WiFi scan (netsh) + Google Geolocation API ─────────────────────

def _wifi_google() -> Optional[Tuple[float, float, float, str]]:
    if not API_KEY:
        return None
    try:
        r = subprocess.run(
            ["netsh", "wlan", "show", "networks", "mode=bssid"],
            capture_output=True, text=True, timeout=10,
        )
        bssids  = re.findall(r"BSSID \d+\s*:\s*([\da-fA-F:]{17})", r.stdout)
        signals = re.findall(r"Signal\s*:\s*(\d+)%", r.stdout)
        if not bssids:
            return None

        networks = []
        for i, mac in enumerate(bssids[:20]):
            entry: dict = {"macAddress": mac}
            if i < len(signals):
                entry["signalStrength"] = int(int(signals[i]) / 2) - 100
            networks.append(entry)

        payload = json.dumps({
            "considerIp": False,
            "wifiAccessPoints": networks,
        }).encode()
        req = urllib.request.Request(
            f"https://www.googleapis.com/geolocation/v1/geolocate?key={API_KEY}",
            data=payload,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=10) as resp:
            data = json.loads(resp.read().decode())
        return (
            float(data["location"]["lat"]),
            float(data["location"]["lng"]),
            float(data.get("accuracy", 50.0)),
            "wifi_google",
        )
    except Exception:
        return None


# ── Method 2: Windows WinRT Geolocator (PowerShell) ──────────────────────────

_PS_WINRT = r"""
try {
    $null = [Windows.Devices.Geolocation.Geolocator,
             Windows.Devices.Geolocation,
             ContentType=WindowsRuntime]
    $gl = New-Object Windows.Devices.Geolocation.Geolocator
    $gl.DesiredAccuracy = [Windows.Devices.Geolocation.PositionAccuracy]::High
    $task     = $gl.GetGeopositionAsync()
    $deadline = (Get-Date).AddSeconds(10)
    while ($task.Status -notin @('RanToCompletion','Faulted','Canceled')) {
        if ((Get-Date) -gt $deadline) { throw 'timeout' }
        Start-Sleep -Milliseconds 200
    }
    if ($task.Status -ne 'RanToCompletion') { throw "task status: $($task.Status)" }
    $c = $task.Result.Coordinate
    Write-Output "OK $($c.Point.Position.Latitude) $($c.Point.Position.Longitude) $([math]::Round($c.Accuracy,1))"
} catch {
    Write-Output "ERR $_"
}
"""

# ── Method 3: Windows GeoCoordinateWatcher (.NET Framework) ──────────────────

_PS_DEVICE = r"""
try {
    Add-Type -AssemblyName System.Device
    $w = New-Object System.Device.Location.GeoCoordinateWatcher(
             [System.Device.Location.GeoPositionAccuracy]::High)
    $w.Start()
    $deadline = (Get-Date).AddSeconds(8)
    while ($w.Status -ne 'Ready' -and (Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 200
    }
    $loc = $w.Position.Location
    $w.Stop()
    if ($loc.IsUnknown) {
        Write-Output "ERR location unknown"
    } else {
        Write-Output "OK $($loc.Latitude) $($loc.Longitude) $($loc.HorizontalAccuracy)"
    }
} catch {
    Write-Output "ERR $_"
}
"""


def _run_ps(script: str, name: str) -> Optional[Tuple[float, float, float, str]]:
    try:
        r = subprocess.run(
            ["powershell", "-NoProfile", "-NonInteractive",
             "-ExecutionPolicy", "Bypass", "-Command", script],
            capture_output=True, text=True, timeout=20,
        )
        out = (r.stdout or "").strip()
        if out.startswith("OK"):
            parts = out.split()
            return float(parts[1]), float(parts[2]), float(parts[3]), name
    except Exception:
        pass
    return None


# ── Real-location resolver ────────────────────────────────────────────────────

def _detect_real_location() -> Tuple[float, float, float, str]:
    fix = _wifi_google()
    if fix:
        return fix

    fix = _run_ps(_PS_WINRT, "windows_winrt")
    if fix:
        return fix

    fix = _run_ps(_PS_DEVICE, "windows_device_api")
    if fix:
        return fix

    raise RuntimeError(
        "All location methods failed. "
        "Check: (1) WiFi is connected, "
        "(2) Geolocation API enabled on Google Cloud project, "
        "(3) Windows Location Services ON: "
        "Settings -> Privacy & Security -> Location -> On"
    )


# ── HTTP handler ──────────────────────────────────────────────────────────────

class LocationHandler(BaseHTTPRequestHandler):

    def do_GET(self):
        path = self.path.rstrip("/")

        if path == "/location":
            self._handle_location()
        elif path == "/status":
            self._handle_status()
        else:
            self._json(404, {"error": "Unknown endpoint. Use /location or /status"})

    def do_POST(self):
        path = self.path.rstrip("/")

        if path == "/override":
            self._handle_override()
        elif path == "/reset":
            self._handle_reset()
        else:
            self._json(404, {"error": "Unknown endpoint. Use /override or /reset"})

    def do_OPTIONS(self):
        self.send_response(200)
        self._cors()
        self.end_headers()

    # ── GET /location ─────────────────────────────────────────────────────────

    def _handle_location(self):
        global _override
        try:
            if _override is not None:
                lat, lng, acc, label = _override
                print(f"  GET /location  ->  lat={lat:.5f}  lng={lng:.5f}  "
                      f"acc={acc:.0f}m  [override:{label}]")
                self._json(200, {"lat": lat, "lng": lng, "accuracy": acc,
                                 "method": f"override:{label}"})
            else:
                lat, lng, acc, method = _detect_real_location()
                print(f"  GET /location  ->  lat={lat:.5f}  lng={lng:.5f}  "
                      f"acc={acc:.0f}m  [{method}]")
                self._json(200, {"lat": lat, "lng": lng, "accuracy": acc,
                                 "method": method})
        except Exception as exc:
            print(f"  GET /location  ->  ERROR: {exc}")
            self._json(503, {"error": str(exc)})

    # ── GET /status ───────────────────────────────────────────────────────────

    def _handle_status(self):
        global _override
        if _override is not None:
            lat, lng, acc, label = _override
            self._json(200, {
                "mode": "override",
                "label": label,
                "lat": lat,
                "lng": lng,
                "accuracy": acc,
                "available_cities": sorted(CITIES.keys()),
            })
        else:
            self._json(200, {
                "mode": "real",
                "note": "Using WiFi/Windows Location Services",
                "available_cities": sorted(CITIES.keys()),
            })

    # ── POST /override ────────────────────────────────────────────────────────

    def _handle_override(self):
        global _override
        try:
            length = int(self.headers.get("Content-Length", 0))
            body = json.loads(self.rfile.read(length).decode()) if length else {}
        except Exception:
            self._json(400, {"error": "Invalid JSON body"})
            return

        city = body.get("city", "").lower().replace(" ", "_")
        if city and city in CITIES:
            lat, lng = CITIES[city]
            _override = (lat, lng, 10.0, city)
            print(f"  OVERRIDE set   ->  {city}  lat={lat}  lng={lng}")
            self._json(200, {"ok": True, "mode": "override", "label": city,
                             "lat": lat, "lng": lng})
            return

        try:
            lat = float(body["lat"])
            lng = float(body["lng"])
        except (KeyError, TypeError, ValueError):
            self._json(400, {
                "error": "Provide {\"city\": \"kandy\"} or {\"lat\": ..., \"lng\": ...}",
                "available_cities": sorted(CITIES.keys()),
            })
            return

        label = body.get("label", f"{lat:.4f},{lng:.4f}")
        _override = (lat, lng, 10.0, label)
        print(f"  OVERRIDE set   ->  lat={lat}  lng={lng}  label={label}")
        self._json(200, {"ok": True, "mode": "override", "label": label,
                         "lat": lat, "lng": lng})

    # ── POST /reset ───────────────────────────────────────────────────────────

    def _handle_reset(self):
        global _override
        _override = None
        print("  OVERRIDE cleared  ->  using real location detection")
        self._json(200, {"ok": True, "mode": "real"})

    # ── Helpers ───────────────────────────────────────────────────────────────

    def _cors(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")

    def _json(self, code: int, body: dict):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self._cors()
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_):
        pass


# ── Port check ────────────────────────────────────────────────────────────────

def _port_in_use(port: int) -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        return s.connect_ex(("localhost", port)) == 0


# ── Entry point ───────────────────────────────────────────────────────────────

def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(
        description="TravelLanka host location server for Android emulator dev."
    )
    group = p.add_mutually_exclusive_group()
    group.add_argument(
        "--city",
        choices=sorted(CITIES.keys()),
        metavar="CITY",
        help=f"Lock to a named city. Choices: {', '.join(sorted(CITIES.keys()))}",
    )
    group.add_argument(
        "--lat", type=float,
        help="Latitude override (requires --lng)",
    )
    p.add_argument(
        "--lng", type=float,
        help="Longitude override (requires --lat)",
    )
    return p.parse_args()


if __name__ == "__main__":
    args = _parse_args()

    # Apply CLI override before the server starts
    if args.city:
        lat, lng = CITIES[args.city]
        _override = (lat, lng, 10.0, args.city)
    elif args.lat is not None and args.lng is not None:
        _override = (args.lat, args.lng, 10.0, f"{args.lat:.4f},{args.lng:.4f}")
    elif args.lat is not None or args.lng is not None:
        print("ERROR: --lat and --lng must be used together.")
        raise SystemExit(1)

    print("=" * 60)
    print("  TravelLanka Location Server")
    print("=" * 60)
    print(f"  Listening  :  http://0.0.0.0:{PORT}/location")
    print(f"  Emulator   :  http://10.0.2.2:{PORT}/location")
    print(f"  API key    :  {'loaded' if API_KEY else 'MISSING - WiFi+Google disabled'}")
    if _override:
        lat, lng, _, label = _override
        print(f"  Mode       :  OVERRIDE -> {label}  ({lat}, {lng})")
    else:
        print(f"  Mode       :  real location (WiFi / Windows Location Services)")
    print()
    print("  Endpoints:")
    print("    GET  /location           <- Flutter app calls this")
    print("    GET  /status             <- check current mode")
    print("    POST /override           <- {\"city\":\"kandy\"} or {\"lat\":...,\"lng\":...}")
    print("    POST /reset              <- back to real location")
    print()

    if _port_in_use(PORT):
        print(f"  Port {PORT} already in use — server already running.")
        print()
        print("  Press Ctrl+C to stop.")
        raise SystemExit(0)

    print("  Press Ctrl+C to stop.")
    print()
    HTTPServer(("0.0.0.0", PORT), LocationHandler).serve_forever()
