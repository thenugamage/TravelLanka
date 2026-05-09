"""
Laptop Location Router
======================
Returns the developer's real physical location while running the Flutter app
on an Android emulator.

Method chain (first success wins):
  1. WiFi scan (netsh) + Google Geolocation API  → ~10–50 m  ← most accurate
  2. Windows GeoCoordinateWatcher (.NET)          → ~30–100 m
  3. Windows WinRT Geolocator                     → ~30–100 m

IP geolocation is intentionally excluded — ISP routing through overseas servers
(e.g. Singapore) makes it useless for Sri Lanka.
"""

from __future__ import annotations

import json
import logging
import re
import subprocess
import urllib.request
from time import time

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

from app.core.config import GOOGLE_MAP_BACKEND_KEY

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/location", tags=["Location"])


class LaptopLocationResponse(BaseModel):
    lat: float
    lng: float
    accuracy: float
    method: str


# ── Method 1: WiFi scan → Google Geolocation API ──────────────────────────────

def _scan_wifi_networks() -> list[dict]:
    """
    Use Windows built-in `netsh wlan show networks mode=bssid` to list
    nearby access points. Returns a list of {macAddress, signalStrength} dicts.
    No extra packages needed — netsh ships with every Windows install.
    """
    try:
        r = subprocess.run(
            ["netsh", "wlan", "show", "networks", "mode=bssid"],
            capture_output=True, text=True, timeout=10,
        )
        bssids  = re.findall(r"BSSID \d+\s*:\s*([\da-fA-F:]{17})", r.stdout)
        signals = re.findall(r"Signal\s*:\s*(\d+)%", r.stdout)

        networks = []
        for i, mac in enumerate(bssids):
            entry: dict = {"macAddress": mac}
            if i < len(signals):
                # Convert Windows signal percentage to approximate dBm
                entry["signalStrength"] = int(int(signals[i]) / 2) - 100
            networks.append(entry)

        logger.info("WiFi scan found %d access points", len(networks))
        return networks[:20]  # Google API accepts up to 20
    except Exception as exc:
        logger.warning("WiFi scan error: %s", exc)
        return []


def _google_geolocation(networks: list[dict]) -> tuple[float, float, float] | None:
    """
    POST the scanned WiFi access points to the Google Geolocation API.
    Uses the existing GOOGLE_MAP_BACKEND_KEY — ensure 'Geolocation API' is
    enabled on the same Google Cloud project as the Maps key.
    """
    if not GOOGLE_MAP_BACKEND_KEY:
        logger.warning("GOOGLE_MAP_BACKEND_KEY not set — skipping Google Geolocation")
        return None
    if not networks:
        logger.warning("No WiFi networks found — cannot use Google Geolocation")
        return None

    payload = json.dumps({
        "considerIp": False,        # IP routing gives wrong country — ignore it
        "wifiAccessPoints": networks,
    }).encode()

    try:
        req = urllib.request.Request(
            f"https://www.googleapis.com/geolocation/v1/geolocate?key={GOOGLE_MAP_BACKEND_KEY}",
            data=payload,
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        with urllib.request.urlopen(req, timeout=10) as resp:
            data = json.loads(resp.read().decode())

        lat      = float(data["location"]["lat"])
        lng      = float(data["location"]["lng"])
        accuracy = float(data.get("accuracy", 50.0))
        logger.info("Google Geolocation: lat=%.5f lng=%.5f acc=%.0f m", lat, lng, accuracy)
        return lat, lng, accuracy
    except Exception as exc:
        logger.warning("Google Geolocation API error: %s", exc)
        return None


# ── Method 2: Windows GeoCoordinateWatcher (.NET Framework) ──────────────────

_PS_DEVICE = r"""
try {
    Add-Type -AssemblyName System.Device
    $w = New-Object System.Device.Location.GeoCoordinateWatcher(
             [System.Device.Location.GeoPositionAccuracy]::High)
    $w.Start()
    $deadline = (Get-Date).AddSeconds(10)
    while ($w.Status -ne 'Ready' -and (Get-Date) -lt $deadline) {
        Start-Sleep -Milliseconds 200
    }
    $loc = $w.Position.Location
    $w.Stop()
    if ($loc.IsUnknown) {
        Write-Output "ERR location unknown — enable Windows Location Services"
    } else {
        Write-Output "OK $($loc.Latitude) $($loc.Longitude) $($loc.HorizontalAccuracy)"
    }
} catch {
    Write-Output "ERR $_"
}
"""

# ── Method 3: WinRT Geolocator ────────────────────────────────────────────────

_PS_WINRT = r"""
try {
    $null = [Windows.Devices.Geolocation.Geolocator,
             Windows.Devices.Geolocation,
             ContentType=WindowsRuntime]
    $gl = New-Object Windows.Devices.Geolocation.Geolocator
    $gl.DesiredAccuracy = [Windows.Devices.Geolocation.PositionAccuracy]::High
    $task     = $gl.GetGeopositionAsync()
    $deadline = (Get-Date).AddSeconds(12)
    while ($task.Status -eq 'Running' -or $task.Status -eq 'WaitingForActivation') {
        if ((Get-Date) -gt $deadline) { throw 'timeout' }
        Start-Sleep -Milliseconds 200
    }
    if ($task.Status -ne 'RanToCompletion') { throw "status: $($task.Status)" }
    $c = $task.Result.Coordinate
    Write-Output "OK $($c.Point.Position.Latitude) $($c.Point.Position.Longitude) $([math]::Round($c.Accuracy,1))"
} catch {
    Write-Output "ERR $_"
}
"""


def _run_ps(script: str, label: str) -> tuple[float, float, float] | None:
    try:
        r = subprocess.run(
            ["powershell", "-NoProfile", "-NonInteractive",
             "-ExecutionPolicy", "Bypass", "-Command", script],
            capture_output=True, text=True, timeout=20,
        )
        out = (r.stdout or "").strip()
        if out.startswith("OK"):
            parts = out.split()
            lat, lng, acc = float(parts[1]), float(parts[2]), float(parts[3])
            logger.info("[%s] lat=%.5f lng=%.5f acc=%.0f m", label, lat, lng, acc)
            return lat, lng, acc
        logger.warning("[%s] %s", label, out or r.stderr.strip())
    except subprocess.TimeoutExpired:
        logger.warning("[%s] timed out", label)
    except Exception as exc:
        logger.warning("[%s] %s", label, exc)
    return None


# ── Endpoint ──────────────────────────────────────────────────────────────────

@router.get("/laptop", response_model=LaptopLocationResponse)
def get_laptop_location():
    """
    Return the laptop's real-world location for the Flutter emulator.
    Uses WiFi-based positioning for accuracy — not IP geolocation.
    """
    # 1. WiFi scan + Google Geolocation API (most accurate)
    networks = _scan_wifi_networks()
    fix = _google_geolocation(networks)
    if fix:
        return LaptopLocationResponse(
            lat=fix[0], lng=fix[1], accuracy=fix[2],
            method="wifi_google",
        )

    # 2. Windows GeoCoordinateWatcher
    fix = _run_ps(_PS_DEVICE, "GeoCoordinateWatcher")
    if fix:
        return LaptopLocationResponse(
            lat=fix[0], lng=fix[1], accuracy=fix[2],
            method="windows_device_api",
        )

    # 3. WinRT Geolocator
    fix = _run_ps(_PS_WINRT, "WinRT")
    if fix:
        return LaptopLocationResponse(
            lat=fix[0], lng=fix[1], accuracy=fix[2],
            method="windows_winrt",
        )

    raise HTTPException(
        status_code=503,
        detail=(
            "Could not determine location. Check: "
            "(1) WiFi is connected, "
            "(2) Geolocation API is enabled on your Google Cloud project, "
            "(3) Windows Location Services are ON."
        ),
    )
