"""Generates the Closed Circuit replay commentator: data/commentary.json and assets/audio/commentary/*.ogg.

An original synthetic voice (Kokoro-82M, Apache 2.0), not an imitation of anyone. Same private environment as
tools/gen_police_radio.py:
    %LOCALAPPDATA%\\driftline_tts\\Scripts\\python.exe tools/gen_commentary.py [--force]
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from kokoro_onnx import Kokoro

ROOT = Path(__file__).resolve().parent.parent
TTS_HOME = Path(os.environ.get("LOCALAPPDATA", Path.home() / "AppData" / "Local")) / "driftline_tts"
OUT = ROOT / "assets" / "audio" / "commentary"
JSON_OUT = ROOT / "data" / "commentary.json"
VOICE = "bm_fable"
SR = 24000

# emotion -> (speech speed, pitch factor, loudness LUFS)
MOODS = {"calm": (1.0, 1.0, -19.0), "lively": (1.1, 1.02, -17.0), "excited": (1.18, 1.05, -15.5)}

LINES: dict[str, tuple[str, list[str]]] = {
    "start": ("lively", ["And they're away on the Closed Circuit!", "Lights out, and we are racing!",
        "Here we go, off the line!", "Green flag! The race is on.", "They launch, and we're underway!"]),
    "pass": ("excited", ["What a move! Straight past!", "Through goes our driver!", "That's a clean overtake!",
        "Up a place, beautifully done!", "Sends it, and makes it stick!"]),
    "passed": ("lively", ["Oh, and that's a place lost.", "Gets overtaken there!", "No defence, and that's a position gone.",
        "Slips back a place."]),
    "lead_take": ("excited", ["And that is the lead!", "Into first place! Brilliant!", "A new leader on the road!",
        "To the front they go!"]),
    "lead_lost": ("lively", ["The lead is gone!", "A new car out in front!", "Knocked off the top spot!"]),
    "battle": ("excited", ["Side by side, nothing in it!", "Look how close this is!", "Nose to tail, what a fight!",
        "Neither one is giving an inch!", "You could throw a blanket over them!"]),
    "drift_long": ("lively", ["Look at that slide, on and on!", "Holding the drift beautifully.", "Sideways and loving it!",
        "What angle! Tyres smoking!", "That is a huge, long drift!", "Hangs the tail out all the way through."]),
    "combo": ("excited", ["The combo keeps climbing!", "Stacking up the style points!", "Link after link! Superb!",
        "That score is flying!"]),
    "crash": ("excited", ["Ooh! Contact!", "That's a heavy knock!", "Into trouble there!", "A big thump!", "That will cost time."]),
    "crash_big": ("excited", ["Oh no! Huge impact!", "That is a massive hit!", "Crunch! That one really hurt!"]),
    "jump": ("excited", ["Airborne!", "Up, and flying!", "All four wheels off the ground!"]),
    "rival_out": ("excited", ["And a rival is out of it!", "One car is finished!", "That's one opponent gone!"]),
    "wrecked": ("lively", ["And that is the end of the race.", "The car is wrecked. It's over.", "No way to continue from that."]),
    "lap_2": ("calm", ["Lap two is underway.", "Into the second lap we go.", "That starts lap number two."]),
    "lap_3": ("calm", ["Lap three begins.", "On to the third lap.", "That's lap three under way."]),
    "lap_4": ("calm", ["Into lap four.", "Fourth time around now.", "Lap four is on."]),
    "lap_5": ("calm", ["Lap five now.", "Onto the fifth lap."]),
    "final_lap": ("excited", ["Final lap! Everything on the line!", "This is the last lap!", "One lap to go!",
        "Last time around, here we go!"]),
    "place_1": ("lively", ["Running in first place.", "Out front, in the lead.", "Leading the way right now."]),
    "place_2": ("calm", ["Sitting in second place.", "Currently running second.", "Second on the road."]),
    "place_3": ("calm", ["Third place at the moment.", "Holding third.", "Running in third."]),
    "place_4": ("calm", ["Down in fourth for now.", "That's fourth place.", "Fourth, with work to do."]),
    "place_5": ("calm", ["Fifth place just now.", "Back in fifth.", "Running fifth."]),
    "place_6": ("calm", ["Sixth place, a long way to climb.", "Back in sixth for now.", "Sixth at the moment."]),
    "win": ("excited", ["Takes the victory! What a drive!", "Across the line, and wins it!", "First place! A brilliant win!",
        "The chequered flag, and it's a win!", "Winner! Superb stuff!"]),
    "finish_2": ("lively", ["Home in second place!", "Second across the line. Great effort.", "A fine second place finish."]),
    "finish_3": ("lively", ["Third place, a podium finish!", "Across the line in third!", "Takes third at the flag."]),
    "finish_4": ("calm", ["Finishes fourth.", "Fourth at the flag, just off the podium.", "Home in fourth place."]),
    "finish_5": ("calm", ["Fifth at the line.", "Finishes in fifth.", "Home in fifth place."]),
    "finish_6": ("calm", ["Sixth at the flag.", "Finishes sixth today.", "Home in sixth place."]),
    "finish_solo": ("lively", ["And across the line! Job done.", "That's the flag! Nicely driven.", "The run is complete!"]),
    "outro_win": ("calm", ["A performance to remember.", "That one is worth watching twice.", "Full marks for that drive."]),
    "outro": ("calm", ["Plenty to take from that one.", "That's how it unfolded.", "Thanks for watching this one back."]),
    "quiet": ("calm", ["A tidy rhythm through this section.", "Smooth inputs, nicely composed.", "The Closed Circuit rewards patience.",
        "Keeping it clean through here.", "Watch the line into these corners.", "Settling into a good pace.",
        "Every apex counts around here.", "A calm spell, for now.", "Lovely balance on the car.", "Tyres working hard out there."]),
}

# rival id -> name; the lines below are made for each
RIVAL_LINES = {
    "pass": ("excited", ["Gets past {0}!", "{0} is overtaken! Lovely move!"]),
    "passed": ("lively", ["{0} comes through!", "{0} takes the place."]),
    "battle": ("excited", ["A real scrap with {0}!"]),
    "lead_lost": ("lively", ["{0} takes over the lead!"]),
    "rival_wins": ("lively", ["{0} takes the flag first."]),
}


def lines() -> dict[str, tuple[str, list[str]]]:
    out = dict(LINES)
    for d in json.loads((ROOT / "data" / "rivals.json").read_text(encoding="utf-8"))["drivers"]:
        for base, (mood, texts) in RIVAL_LINES.items():
            out[f"{base}_{d['id']}"] = (mood, [t.format(d["name"].split()[0]) for t in texts])
    cars = json.loads((ROOT / "data" / "cars.json").read_text(encoding="utf-8"))
    for c in cars if isinstance(cars, list) else cars["cars"]:
        out[f"car_{c['id']}"] = ("calm", [f"Today's machine is the {c['name']}."])
    return out


def render(tts: Kokoro, text: str, mood: str, path: Path) -> None:
    speed, pitch, lufs = MOODS[mood]
    samples, sr = tts.create(text, voice=VOICE, speed=speed, lang="en-gb")
    tmp = path.with_suffix(".wav")
    with wave.open(str(tmp), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(samples, -1.0, 1.0) * 32767).astype(np.int16).tobytes())
    trim = "silenceremove=start_periods=1:start_threshold=-48dB"
    chain = (f"{trim},areverse,{trim},areverse,asetrate={int(sr * pitch)},aresample={SR},atempo={1.0 / pitch:.4f},"
             f"highpass=f=90,acompressor=threshold=-18dB:ratio=3,loudnorm=I={lufs}:TP=-1.5:LRA=7,aresample={SR}")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(tmp), "-af", chain, "-ac", "1", "-c:a", "libvorbis", "-q:a", "2", str(path)], check=True)
    tmp.unlink()


def seconds(path: Path) -> float:
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(path)],
                       capture_output=True, text=True, check=True)
    return round(float(r.stdout.strip()), 2)


def main() -> None:
    force = "--force" in sys.argv
    OUT.mkdir(parents=True, exist_ok=True)
    models = TTS_HOME / "models"
    tts = Kokoro(str(models / "kokoro-v1.0.onnx"), str(models / "voices-v1.0.bin"))
    old = json.loads(JSON_OUT.read_text(encoding="utf-8"))["events"] if JSON_OUT.exists() else {}
    was = {c["file"]: c["text"] for group in old.values() for c in group}
    events: dict[str, list[dict]] = {}
    for key, (mood, texts) in lines().items():
        events[key] = []
        for i, text in enumerate(texts, 1):
            name = f"{key}_{i}.ogg"
            path = OUT / name
            if force or not path.exists() or was.get(name) != text:
                render(tts, text, mood, path)
            events[key].append({"file": name, "text": text, "emotion": mood, "duration": seconds(path)})
    rows = ",\n".join(f'    "{k}": {json.dumps(v)}' for k, v in events.items())
    JSON_OUT.write_text('{\n  "_comment": "Closed Circuit replay commentator. Made by tools/gen_commentary.py: edit the lines there.",\n'
                        f'  "voice": "{VOICE} (Kokoro-82M v1.0, Apache 2.0)",\n  "events": {{\n{rows}\n  }}\n}}\n', encoding="utf-8")
    total = sum(p.stat().st_size for p in OUT.glob("*.ogg"))
    print(f"{sum(len(v) for v in events.values())} lines, {total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    main()
