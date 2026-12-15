#!/usr/bin/env python3
"""
Cadence Kin — Deterministic SMF Type-1 MIDI Library Generator.
Generates 24 progressive multi-track .mid files (4 Awakening Trials + 20 Campaign Stages)
spanning 76 BPM to 164 BPM across 4/4, 3/4, 6/8, and 5/4 meters.

Tracks per SMF file:
  Track 0: Tempo / TimeSig / Boss Phase MARKER meta events
  Track 1 (Ch 0): Lyra — Solar Harp (Melody / Kin Echo)
  Track 2 (Ch 1): Vesper — Tide Flute (Harmony / Counter-melody)
  Track 3 (Ch 2): Chime — Astral Carillon (Arpeggio / Buff Chords)
  Track 4 (Ch 3): Taiko Bass / Telegraph Pulse (Enemy Attack Telegraphs)
  Track 5 (Ch 9): Percussion Kit (Beat Clock & Offbeat Accents)
"""

from __future__ import annotations

import json
import os
import struct
from dataclasses import dataclass
from typing import Dict, List, Tuple

PPQN = 480
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "assets", "midi")


def encode_vlq(value: int) -> bytes:
    if value < 0:
        raise ValueError(f"VLQ value must be non-negative: {value}")
    out = [value & 0x7F]
    value >>= 7
    while value > 0:
        out.append((value & 0x7F) | 0x80)
        value >>= 7
    out.reverse()
    return bytes(out)


def meta_event(meta_type: int, payload: bytes) -> bytes:
    return bytes([0xFF, meta_type]) + encode_vlq(len(payload)) + payload


def tempo_meta(bpm: float) -> bytes:
    us_per_beat = max(1, int(round(60_000_000.0 / bpm)))
    return meta_event(0x51, struct.pack(">I", us_per_beat)[1:])


def time_sig_meta(num: int, den: int) -> bytes:
    den_pow = {1: 0, 2: 1, 4: 2, 8: 3, 16: 4}[den]
    return meta_event(0x58, bytes([num, den_pow, 24, 8]))


def track_name_meta(name: str) -> bytes:
    return meta_event(0x03, name.encode("ascii", errors="ignore"))


def marker_meta(label: str) -> bytes:
    return meta_event(0x06, label.encode("ascii", errors="ignore"))


def end_of_track_meta() -> bytes:
    return meta_event(0x2F, b"")


def program_change(channel: int, program: int) -> bytes:
    return bytes([0xC0 | (channel & 0x0F), program & 0x7F])


def build_track(events: List[Tuple[int, int, bytes]]) -> bytes:
    events_sorted = sorted(events, key=lambda e: (e[0], e[1]))
    buf = bytearray()
    last_tick = 0
    for abs_tick, _prio, payload in events_sorted:
        delta = max(0, abs_tick - last_tick)
        buf.extend(encode_vlq(delta))
        buf.extend(payload)
        last_tick = abs_tick
    buf.extend(encode_vlq(0))
    buf.extend(end_of_track_meta())
    return b"MTrk" + struct.pack(">I", len(buf)) + bytes(buf)


def build_smf(tracks: List[bytes]) -> bytes:
    header = b"MThd" + struct.pack(">IHHH", 6, 1, len(tracks), PPQN)
    return header + b"".join(tracks)


@dataclass
class NoteEvent:
    beat: float
    dur_beats: float
    pitch: int
    vel: int


def add_notes(events: List[Tuple[int, int, bytes]], channel: int, notes: List[NoteEvent]) -> None:
    for n in notes:
        start_tick = int(round(n.beat * PPQN))
        end_tick = max(start_tick + 30, int(round((n.beat + n.dur_beats) * PPQN)))
        p = max(24, min(108, n.pitch))
        v = max(22, min(127, n.vel))
        events.append((start_tick, 2, bytes([0x90 | channel, p, v])))
        events.append((end_tick, 1, bytes([0x80 | channel, p, 0])))


SCALES: Dict[str, List[int]] = {
    "C_maj": [60, 62, 64, 65, 67, 69, 71],
    "G_maj": [55, 57, 59, 60, 62, 64, 66],
    "F_maj": [53, 55, 57, 58, 60, 62, 64],
    "D_min": [50, 52, 53, 55, 57, 58, 60],
    "A_min": [57, 59, 60, 62, 64, 65, 67],
    "E_min": [52, 54, 55, 57, 59, 60, 62],
    "C_min": [60, 62, 63, 65, 67, 68, 70],
    "D_dorian": [62, 64, 65, 67, 69, 71, 72],
    "F_lydian": [53, 55, 57, 59, 60, 62, 64],
}


def deg(scale: List[int], idx: int, octave_shift: int = 0) -> int:
    oct_div = idx // 7
    rem = idx % 7
    return scale[rem] + 12 * (oct_div + octave_shift)


@dataclass
class TrackBlueprint:
    filename: str
    title: str
    act: int
    bpm: float
    num: int
    den: int
    bars: int
    scale_name: str
    progression: List[int]
    motif: List[Tuple[float, float, int, int]]
    boss: bool = False
    tempo_shift_bpm: float | None = None
    phase_count: int = 1


CATALOG: List[TrackBlueprint] = [
    # Act 0: Awakening Trials (76 -> 92 BPM)
    TrackBlueprint("00a_first_heartbeat.mid", "First Heartbeat", 0, 76, 4, 4, 16, "C_maj", [0, 3, 4, 0],
                   [(0.0, 0.9, 0, 92), (1.0, 0.9, 2, 88), (2.0, 0.9, 4, 95), (3.0, 0.9, 2, 86)]),
    TrackBlueprint("00b_echo_step.mid", "Echo Step", 0, 82, 4, 4, 16, "F_maj", [0, 4, 5, 3],
                   [(0.0, 0.75, 0, 94), (1.0, 0.75, 1, 90), (2.0, 0.75, 4, 98), (3.0, 0.75, 3, 92)]),
    TrackBlueprint("00c_counter_chime.mid", "Counter Chime", 0, 88, 4, 4, 16, "G_maj", [0, 5, 3, 4],
                   [(0.0, 0.5, 0, 96), (0.5, 0.5, 2, 88), (1.5, 0.75, 4, 100), (2.5, 0.75, 5, 92), (3.5, 0.5, 4, 90)]),
    TrackBlueprint("00d_hatching_duet.mid", "Hatching Duet", 0, 92, 4, 4, 20, "A_min", [0, 5, 3, 4],
                   [(0.0, 0.5, 0, 102), (1.0, 0.5, 2, 95), (1.5, 0.5, 4, 100), (2.0, 0.75, 5, 104), (3.0, 0.75, 4, 96)],
                   boss=True, phase_count=2),

    # Act I: Whispering Meadow (96 -> 108 BPM)
    TrackBlueprint("01_sunlit_glade.mid", "Sunlit Glade", 1, 96, 4, 4, 24, "C_maj", [0, 4, 5, 3],
                   [(0.0, 0.7, 0, 95), (0.75, 0.5, 2, 88), (1.5, 0.7, 4, 98), (2.5, 0.5, 5, 92), (3.0, 0.8, 4, 96)]),
    TrackBlueprint("02_dewdrop_march.mid", "Dewdrop March", 1, 100, 4, 4, 24, "G_maj", [0, 3, 1, 4],
                   [(0.0, 0.45, 0, 98), (0.5, 0.45, 2, 90), (1.0, 0.45, 4, 102), (2.0, 0.5, 5, 96), (3.0, 0.45, 4, 94), (3.5, 0.4, 2, 90)]),
    TrackBlueprint("03_clover_breeze.mid", "Clover Breeze", 1, 104, 4, 4, 24, "F_lydian", [0, 1, 4, 0],
                   [(0.0, 0.6, 2, 96), (1.0, 0.4, 4, 92), (1.5, 0.5, 5, 100), (2.0, 0.6, 6, 98), (3.0, 0.8, 4, 92)]),
    TrackBlueprint("04_lantern_path.mid", "Lantern Path", 1, 106, 4, 4, 24, "D_dorian", [0, 3, 4, 2],
                   [(0.0, 0.4, 0, 100), (0.5, 0.4, 3, 92), (1.0, 0.6, 4, 104), (2.0, 0.4, 5, 98), (2.5, 0.4, 4, 94), (3.0, 0.7, 2, 96)]),
    TrackBlueprint("05_boss_briar_metronome.mid", "Briar Metronome", 1, 108, 4, 4, 28, "D_min", [0, 5, 2, 4],
                   [(0.0, 0.4, 0, 108), (0.5, 0.4, 2, 98), (1.0, 0.4, 4, 110), (1.5, 0.4, 3, 100), (2.0, 0.5, 5, 112), (3.0, 0.4, 4, 104), (3.5, 0.4, 2, 96)],
                   boss=True, phase_count=2),

    # Act II: Amber Foundry (112 -> 124 BPM, introduces 3/4 Waltz)
    TrackBlueprint("06_anvil_spark.mid", "Anvil Spark", 2, 112, 4, 4, 24, "E_min", [0, 4, 3, 4],
                   [(0.0, 0.4, 0, 104), (0.5, 0.4, 4, 96), (1.0, 0.4, 2, 100), (2.0, 0.4, 5, 106), (2.5, 0.4, 4, 98), (3.0, 0.6, 3, 102)]),
    TrackBlueprint("07_copper_waltz.mid", "Copper Waltz", 2, 116, 3, 4, 32, "G_maj", [0, 3, 4, 0],
                   [(0.0, 0.75, 0, 102), (1.0, 0.5, 2, 92), (1.5, 0.45, 4, 96), (2.0, 0.8, 5, 100)]),
    TrackBlueprint("08_bellows_rush.mid", "Bellows Rush", 2, 120, 4, 4, 24, "A_min", [0, 2, 5, 4],
                   [(0.0, 0.35, 0, 106), (0.5, 0.35, 2, 96), (1.0, 0.35, 4, 108), (1.5, 0.35, 5, 100), (2.0, 0.45, 7, 110), (3.0, 0.45, 4, 104)]),
    TrackBlueprint("09_molten_arpeggio.mid", "Molten Arpeggio", 2, 122, 4, 4, 24, "C_min", [0, 5, 3, 4],
                   [(0.0, 0.35, 0, 104), (0.5, 0.35, 2, 98), (1.0, 0.35, 4, 108), (1.5, 0.35, 6, 102), (2.0, 0.4, 7, 112), (2.5, 0.35, 5, 100), (3.0, 0.6, 4, 106)]),
    TrackBlueprint("10_boss_clockwork_bell.mid", "Clockwork Bell", 2, 124, 4, 4, 32, "E_min", [0, 6, 5, 4],
                   [(0.0, 0.35, 0, 112), (0.5, 0.35, 4, 102), (1.0, 0.35, 5, 110), (1.5, 0.35, 4, 100), (2.0, 0.45, 7, 114), (2.5, 0.35, 6, 104), (3.0, 0.4, 4, 108), (3.5, 0.35, 2, 100)],
                   boss=True, phase_count=2),

    # Act III: Sunken Conservatory (128 -> 142 BPM, introduces 6/8)
    TrackBlueprint("11_coral_prelude.mid", "Coral Prelude", 3, 128, 4, 4, 24, "F_lydian", [0, 2, 4, 3],
                   [(0.0, 0.4, 0, 104), (0.5, 0.35, 2, 96), (1.0, 0.4, 4, 108), (1.75, 0.4, 5, 100), (2.5, 0.4, 6, 110), (3.25, 0.5, 4, 102)]),
    TrackBlueprint("12_abyssal_tide.mid", "Abyssal Tide", 3, 132, 6, 8, 32, "D_min", [0, 5, 3, 4],
                   [(0.0, 0.4, 0, 106), (0.5, 0.4, 2, 96), (1.0, 0.4, 4, 104), (1.5, 0.45, 5, 110), (2.0, 0.4, 4, 98), (2.5, 0.4, 2, 94)]),
    TrackBlueprint("13_pearl_staccato.mid", "Pearl Staccato", 3, 136, 4, 4, 26, "C_maj", [0, 5, 3, 4],
                   [(0.0, 0.3, 0, 108), (0.5, 0.3, 4, 100), (1.0, 0.3, 2, 106), (1.5, 0.3, 5, 104), (2.0, 0.3, 7, 114), (2.5, 0.3, 4, 102), (3.0, 0.3, 5, 108), (3.5, 0.3, 2, 98)]),
    TrackBlueprint("14_maelstrom_fugue.mid", "Maelstrom Fugue", 3, 140, 4, 4, 28, "A_min", [0, 4, 5, 6],
                   [(0.0, 0.3, 0, 110), (0.5, 0.3, 1, 102), (1.0, 0.3, 2, 108), (1.5, 0.3, 4, 112), (2.0, 0.3, 5, 115), (2.5, 0.3, 4, 104), (3.0, 0.3, 3, 108), (3.5, 0.3, 2, 102)]),
    TrackBlueprint("15_boss_leviathan_organ.mid", "Leviathan Organ", 3, 142, 4, 4, 36, "C_min", [0, 5, 6, 4],
                   [(0.0, 0.35, 0, 116), (0.5, 0.3, 4, 106), (1.0, 0.35, 5, 114), (1.5, 0.3, 6, 108), (2.0, 0.4, 7, 118), (2.5, 0.3, 5, 106), (3.0, 0.35, 4, 112), (3.5, 0.3, 2, 104)],
                   boss=True, phase_count=3),

    # Act IV: Astral Spire (146 -> 164 BPM, introduces 5/4 + live tempo overdrive)
    TrackBlueprint("16_starlight_sprint.mid", "Starlight Sprint", 4, 146, 4, 4, 28, "D_dorian", [0, 4, 3, 5],
                   [(0.0, 0.3, 0, 110), (0.5, 0.3, 2, 102), (1.0, 0.3, 4, 112), (1.5, 0.3, 6, 106), (2.0, 0.35, 7, 116), (2.5, 0.3, 5, 104), (3.0, 0.3, 4, 110), (3.5, 0.3, 3, 102)]),
    TrackBlueprint("17_eclipse_bolero.mid", "Eclipse Bolero", 4, 150, 5, 4, 24, "E_min", [0, 3, 4, 6],
                   [(0.0, 0.45, 0, 112), (1.0, 0.4, 2, 104), (1.5, 0.35, 4, 108), (2.0, 0.45, 5, 114), (3.0, 0.4, 4, 106), (4.0, 0.45, 2, 108)]),
    TrackBlueprint("18_prism_cascade.mid", "Prism Cascade", 4, 154, 4, 4, 28, "F_lydian", [0, 1, 4, 5],
                   [(0.0, 0.28, 0, 112), (0.5, 0.28, 4, 106), (1.0, 0.28, 2, 110), (1.5, 0.28, 5, 108), (2.0, 0.28, 7, 118), (2.5, 0.28, 6, 108), (3.0, 0.28, 4, 114), (3.5, 0.28, 2, 104)]),
    TrackBlueprint("19_supernova_toccata.mid", "Supernova Toccata", 4, 158, 4, 4, 30, "C_min", [0, 6, 4, 5],
                   [(0.0, 0.25, 0, 116), (0.5, 0.25, 2, 108), (1.0, 0.25, 4, 118), (1.5, 0.25, 7, 112), (2.0, 0.25, 8, 120), (2.5, 0.25, 6, 110), (3.0, 0.25, 4, 114), (3.5, 0.25, 2, 106)]),
    TrackBlueprint("20_boss_silent_maestro.mid", "Silent Maestro", 4, 164, 4, 4, 36, "A_min", [0, 5, 6, 4],
                   [(0.0, 0.28, 0, 120), (0.5, 0.25, 4, 112), (1.0, 0.28, 5, 118), (1.5, 0.25, 7, 114), (2.0, 0.3, 8, 124), (2.5, 0.25, 6, 112), (3.0, 0.28, 4, 118), (3.5, 0.25, 2, 110)],
                   boss=True, tempo_shift_bpm=174, phase_count=3),
]


def beats_per_bar(bp: TrackBlueprint) -> float:
    return bp.num * (4.0 / bp.den)


def compose_song(bp: TrackBlueprint) -> bytes:
    scale = SCALES[bp.scale_name]
    bpb = beats_per_bar(bp)
    total_beats = bp.bars * bpb

    # Track 0: Tempo, TimeSig & Boss Phase Markers
    meta_events: List[Tuple[int, int, bytes]] = [
        (0, 0, track_name_meta(bp.title)),
        (0, 0, time_sig_meta(bp.num, bp.den)),
        (0, 0, tempo_meta(bp.bpm)),
        (0, 0, marker_meta("PHASE_1")),
    ]
    if bp.phase_count >= 2:
        p2_beat = (bp.bars // (3 if bp.phase_count == 3 else 2)) * bpb
        meta_events.append((int(round(p2_beat * PPQN)), 0, marker_meta("PHASE_2")))
    if bp.phase_count >= 3:
        p3_beat = ((bp.bars * 2) // 3) * bpb
        p3_tick = int(round(p3_beat * PPQN))
        meta_events.append((p3_tick, 0, marker_meta("OVERDRIVE")))
        if bp.tempo_shift_bpm:
            meta_events.append((p3_tick, 0, tempo_meta(bp.tempo_shift_bpm)))

    # Track 1 (Ch 0): Lyra Melody
    melody_notes: List[NoteEvent] = []
    # Track 2 (Ch 1): Vesper Counter-Harmony
    harmony_notes: List[NoteEvent] = []
    # Track 3 (Ch 2): Chime Chord / Arpeggio
    chime_notes: List[NoteEvent] = []
    # Track 4 (Ch 3): Taiko Bass / Telegraph Triggers
    bass_notes: List[NoteEvent] = []
    # Track 5 (Ch 9): Drum Pulse
    drum_notes: List[NoteEvent] = []

    for bar in range(bp.bars):
        bar_start = bar * bpb
        root_deg = bp.progression[bar % len(bp.progression)]
        octave_lift = 1 if (bp.boss and bar >= bp.bars // 2) else 0

        for offset, dur, step_deg, vel in bp.motif:
            if offset >= bpb:
                continue
            melody_notes.append(
                NoteEvent(
                    beat=bar_start + offset,
                    dur_beats=min(dur, max(0.2, bpb - offset - 0.05)),
                    pitch=deg(scale, root_deg + step_deg, octave_lift),
                    vel=vel,
                )
            )

        # Vesper sustained 3rd/5th harmony on bar downbeat and mid-bar
        harmony_notes.append(
            NoteEvent(bar_start, min(bpb * 0.45, 1.8), deg(scale, root_deg + 2, 0), 76)
        )
        if bpb >= 3.0:
            harmony_notes.append(
                NoteEvent(bar_start + bpb * 0.5, min(bpb * 0.42, 1.5), deg(scale, root_deg + 4, 0), 74)
            )

        # Chime arpeggio across beats
        arp_steps = max(2, int(round(bpb)))
        step_len = bpb / arp_steps
        for s in range(arp_steps):
            chord_tone = [0, 2, 4, 2][s % 4]
            chime_notes.append(
                NoteEvent(
                    beat=bar_start + s * step_len,
                    dur_beats=step_len * 0.8,
                    pitch=deg(scale, root_deg + chord_tone, 1),
                    vel=72 + (s % 2) * 10,
                )
            )

        # Bass / Enemy Telegraph hits (Act-progressive density)
        bass_notes.append(NoteEvent(bar_start, 0.45, deg(scale, root_deg, -1), 104))
        if bp.act >= 1 and bpb >= 3.0:
            bass_notes.append(NoteEvent(bar_start + bpb * 0.5, 0.4, deg(scale, root_deg + 4, -1), 98))
        if bp.act >= 2 and bar % 2 == 1 and bpb >= 3.0:
            bass_notes.append(NoteEvent(bar_start + bpb * 0.75, 0.3, deg(scale, root_deg + 2, -1), 94))
        if bp.act >= 3 and bp.boss:
            bass_notes.append(NoteEvent(bar_start + bpb * 0.25, 0.28, deg(scale, root_deg + 1, -1), 92))

        # Percussion kit (36 Kick, 38 Snare, 42 Closed Hat)
        beat_count = int(round(bpb))
        for b in range(beat_count):
            t = bar_start + b * (bpb / beat_count)
            drum_notes.append(NoteEvent(t, 0.2, 42, 78))
            if b == 0 or (beat_count >= 4 and b == 2):
                drum_notes.append(NoteEvent(t, 0.25, 36, 108))
            if (beat_count >= 4 and b in (1, 3)) or (beat_count == 3 and b in (1, 2)):
                drum_notes.append(NoteEvent(t, 0.25, 38, 96))

    t1: List[Tuple[int, int, bytes]] = [(0, 0, track_name_meta("Lyra Harp")), (0, 0, program_change(0, 46))]
    add_notes(t1, 0, melody_notes)

    t2: List[Tuple[int, int, bytes]] = [(0, 0, track_name_meta("Vesper Flute")), (0, 0, program_change(1, 73))]
    add_notes(t2, 1, harmony_notes)

    t3: List[Tuple[int, int, bytes]] = [(0, 0, track_name_meta("Chime Carillon")), (0, 0, program_change(2, 14))]
    add_notes(t3, 2, chime_notes)

    t4: List[Tuple[int, int, bytes]] = [(0, 0, track_name_meta("Taiko Telegraph")), (0, 0, program_change(3, 38))]
    add_notes(t4, 3, bass_notes)

    t5: List[Tuple[int, int, bytes]] = [(0, 0, track_name_meta("Arena Percussion"))]
    add_notes(t5, 9, drum_notes)

    assert total_beats > 0
    return build_smf([
        build_track(meta_events),
        build_track(t1),
        build_track(t2),
        build_track(t3),
        build_track(t4),
        build_track(t5),
    ])


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    manifest = []
    for bp in CATALOG:
        raw = compose_song(bp)
        path = os.path.join(OUT_DIR, bp.filename)
        with open(path, "wb") as f:
            f.write(raw)
        manifest.append(
            {
                "filename": bp.filename,
                "title": bp.title,
                "act": bp.act,
                "bpm": bp.bpm,
                "timeSignature": f"{bp.num}/{bp.den}",
                "bars": bp.bars,
                "boss": bp.boss,
                "phases": bp.phase_count,
                "bytes": len(raw),
            }
        )
        print(f"[midi] {bp.filename} ({bp.bpm} BPM, {bp.num}/{bp.den}, {len(raw)} B)")

    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=2)
    print(f"Generated {len(CATALOG)} progressive SMF Type-1 MIDI tracks in {OUT_DIR}")


if __name__ == "__main__":
    main()
