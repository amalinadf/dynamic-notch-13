#!/usr/bin/env python3
"""Real-time Spotify Desktop (macOS) -> ListenBrainz `playing_now` bridge.

Reads the currently playing track from the local Spotify app via AppleScript
(`osascript`) and submits `playing_now` updates directly to ListenBrainz so
DynamicNotch 13 updates within seconds — no Spotify Developer App or API key
required, and works with Spotify Free.

Usage:
    LISTENBRAINZ_TOKEN="your-token" python3 spotify_lb_bridge.py
    # or just run it and paste your token at the hidden prompt:
    python3 spotify_lb_bridge.py
    # test reading Spotify Desktop without sending anything:
    python3 spotify_lb_bridge.py --dry-run
"""

from __future__ import annotations

import argparse
import getpass
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

LISTENBRAINZ_SUBMIT_URL = "https://api.listenbrainz.org/1/submit-listens"
DELIM = "\x1f"

APPLESCRIPT = r'''
if application "Spotify" is not running then
    return "NOT_RUNNING"
end if
tell application "Spotify"
    set pstate to player state as string
    if pstate is "stopped" then
        return "STOPPED"
    end if
    set tname to name of current track
    set tartist to artist of current track
    set talbum to album of current track
    set tdur to duration of current track
    set tid to id of current track
    set tpos to player position
    set sep to ASCII character 31
    return pstate & sep & tname & sep & tartist & sep & talbum & sep & (tdur as string) & sep & tid & sep & (tpos as string)
end tell
'''


def format_duration(duration_ms: int) -> str:
    total = max(0, duration_ms // 1000)
    return f"{total // 60}:{total % 60:02d}"


def spotify_id_to_url(track_id: str) -> str:
    tid = (track_id or "").strip()
    if tid.startswith("spotify:track:"):
        return f"https://open.spotify.com/track/{tid.split(':', 2)[2]}"
    if tid.startswith("https://open.spotify.com/"):
        return tid
    return ""


def read_spotify_state() -> dict | None:
    try:
        proc = subprocess.run(
            ["osascript", "-e", APPLESCRIPT],
            capture_output=True,
            text=True,
            timeout=5,
        )
    except FileNotFoundError:
        raise RuntimeError("`osascript` tidak ditemukan — script ini khusus macOS.")
    except subprocess.TimeoutExpired:
        return None

    if proc.returncode != 0:
        err = (proc.stderr or "").strip()
        if err:
            print(f"[{time.strftime('%H:%M:%S')}] AppleScript error: {err}", flush=True)
        return None

    raw = (proc.stdout or "").strip()
    if not raw or raw in ("NOT_RUNNING", "STOPPED"):
        return {"state": raw or "STOPPED"}

    parts = raw.split(DELIM)
    if len(parts) < 7:
        return None

    pstate, title, artist, album, dur_str, track_id, pos_str = parts[:7]
    try:
        # macOS AppleScript returns Spotify duration in milliseconds (handle locale decimal comma)
        duration_ms = int(float(dur_str.replace(",", ".")))
    except ValueError:
        duration_ms = 0
    try:
        position_sec = float(pos_str.replace(",", "."))
    except ValueError:
        position_sec = 0.0

    return {
        "state": pstate.strip().lower(),
        "title": title.strip(),
        "artist": artist.strip(),
        "album": album.strip(),
        "duration_ms": duration_ms,
        "origin_url": spotify_id_to_url(track_id),
        "position_sec": position_sec,
    }


def build_playing_now_payload(track: dict) -> dict:
    additional_info: dict = {
        "media_player": "Spotify Desktop (macOS)",
        "submission_client": "dynamic-notch-13-bridge",
        "submission_client_version": "1.0.0",
    }
    if track["duration_ms"] > 0:
        additional_info["duration_ms"] = track["duration_ms"]
    if track["origin_url"]:
        additional_info["origin_url"] = track["origin_url"]

    track_metadata: dict = {
        "artist_name": track["artist"],
        "track_name": track["title"],
        "additional_info": additional_info,
    }
    if track["album"]:
        track_metadata["release_name"] = track["album"]

    return {
        "listen_type": "playing_now",
        "payload": [{"track_metadata": track_metadata}],
    }


def submit_playing_now(token: str, payload: dict) -> bool:
    data = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        LISTENBRAINZ_SUBMIT_URL,
        data=data,
        method="POST",
        headers={
            "Authorization": f"Token {token}",
            "Content-Type": "application/json",
            "User-Agent": "dynamic-notch-13-bridge/1.0",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=8) as resp:
            return 200 <= resp.status < 300
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="ignore").strip()
        print(f"[{time.strftime('%H:%M:%S')}] ListenBrainz HTTP {e.code}: {body}", flush=True)
        return False
    except urllib.error.URLError as e:
        print(f"[{time.strftime('%H:%M:%S')}] Network error: {e.reason}", flush=True)
        return False


def main() -> int:
    parser = argparse.ArgumentParser(description="Bridge Spotify Desktop (macOS) -> ListenBrainz playing_now")
    parser.add_argument("--interval", type=float, default=2.0, help="Poll interval in seconds (default: 2.0)")
    parser.add_argument("--heartbeat", type=float, default=90.0, help="Resend playing_now every N seconds while playing (default: 90)")
    parser.add_argument("--dry-run", action="store_true", help="Read Spotify once and print payload without sending")
    args = parser.parse_args()

    if args.dry_run:
        info = read_spotify_state()
        print("Spotify state:", json.dumps(info, indent=2, ensure_ascii=False))
        if info and info.get("state") in ("playing", "paused"):
            print("ListenBrainz payload:", json.dumps(build_playing_now_payload(info), indent=2, ensure_ascii=False))
        return 0

    token = os.environ.get("LISTENBRAINZ_TOKEN", "").strip()
    if not token:
        print("Ambil user token dari https://listenbrainz.org/settings/ (bagian User token).")
        token = getpass.getpass("ListenBrainz User Token (input disembunyikan): ").strip()
    if not token:
        print("Token kosong, dibatalkan.", file=sys.stderr)
        return 1

    print(f"[{time.strftime('%H:%M:%S')}] Bridge aktif — memantau Spotify Desktop tiap {args.interval:.1f}s (Ctrl+C untuk berhenti).", flush=True)
    last_key = ""
    last_sent_at = 0.0
    last_state = ""

    try:
        while True:
            info = read_spotify_state()
            if not info:
                time.sleep(args.interval)
                continue

            pstate = info.get("state", "")
            if pstate != "playing":
                if pstate != last_state:
                    label = "Spotify belum dibuka" if pstate == "NOT_RUNNING" else ("Spotify dijeda" if pstate == "paused" else "Spotify berhenti")
                    print(f"[{time.strftime('%H:%M:%S')}] ⏸ {label}", flush=True)
                    last_state = pstate
                time.sleep(args.interval)
                continue

            key = f"{info['title']}|{info['artist']}|{info['origin_url']}"
            now = time.monotonic()
            should_send = (key != last_key) or (last_state != "playing") or ((now - last_sent_at) >= args.heartbeat)
            last_state = "playing"

            if should_send:
                payload = build_playing_now_payload(info)
                ok = submit_playing_now(token, payload)
                if ok:
                    last_key = key
                    last_sent_at = now
                    dur = format_duration(info["duration_ms"]) if info["duration_ms"] > 0 else "--:--"
                    print(f"[{time.strftime('%H:%M:%S')}] ▶ Sent playing_now: {info['title']} — {info['artist']} ({dur})", flush=True)
                else:
                    # Wait a bit longer before retrying on error
                    time.sleep(max(args.interval, 5.0))
                    continue

            time.sleep(args.interval)
    except KeyboardInterrupt:
        print("\nBridge dihentikan.")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
