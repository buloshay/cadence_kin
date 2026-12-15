# DESIGN.md — Cadence Kin Product & Experience Architecture

## 1. Differentiation Thesis (Apple App Store & Google Play — Global English, Excl. Mainland China)
- **Why Cadence Kin stands out**:
  - Action roguelites (*Archero 2*, *Vampire Survivors*) hook players with movement + build scaling, but lack musical agency.
  - Rhythm action games (*Muse Dash*, *Crypt of the NecroDancer*) demand precision, yet punish mistakes harshly and lack tactile creature bonding.
  - Musical pet games (*My Singing Monsters*) make raising musical rewarding, but lack visceral real-time combat.
  - **Cadence Kin** fuses all three into a single responsive loop:
    1. **MIDI-Choreographed Arena Combat**: Every battle runs against a real multi-track SMF Type-1 `.mid` score. Bass notes project enemy attack telegraphs; percussion drives the radial beat pulse; melody lines spawn Kin harmony cues; `MARKER` events trigger multi-phase Boss shifts.
    2. **Living Musical Companions (4 Kin × 3 Evolution Tiers)**: Hatch **Lyra** (Solar Harp), **Taiko** (Ember Drum), **Vesper** (Tide Flute), and **Chime** (Astral Carillon). Every Kin adds a toggleable live instrument stem to the Sanctuary MIDI ensemble AND changes your combat dash aura, passive buffs, and Synergy Burst ultimate.
    3. **Genuine Raising → Combat Loop**: Pet your Kin with velocity-sensitive strokes, cook treats (`Tempo Tart`, `Resonance Dew`, `Guard Biscuit`, `Aegis Berry`, `Harmony Nectar`, `Starlight Ambrosia`), unlock a 6-node branching Trait Tree per Kin, socket 16 elemental Relics, and witness an animated **Evolution Ceremony** at Lv 10 & Lv 20.

## 2. Progressive 24-Track MIDI Curve (76 BPM → 164 BPM)
| Act | Theme | Tracks | BPM Range | Time Sig | Mechanics Introduced |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **Act 0** | Awakening Trials | 4 | 76 → 92 | 4/4 | Pulse Strike, Beat Dash, Perfect Parry, Mini-Boss Duet |
| **Act I** | Whispering Meadow | 5 | 96 → 108 | 4/4 | PulseWisp, TempoCharger, ChordTurret + **Boss: Briar Metronome** |
| **Act II** | Amber Foundry | 5 | 112 → 124 | 4/4, 3/4 | Waltz meter (3/4), AegisBell shield breakers + **Boss: Clockwork Bell** |
| **Act III** | Sunken Conservatory | 5 | 128 → 142 | 4/4, 6/8 | Compound 6/8 swell, SplitPhantom + **Boss: Leviathan Organ** |
| **Act IV** | Astral Spire | 5 | 146 → 164 | 4/4, 5/4 | Odd-meter 5/4 pulse, live tempo overdrive + **Boss: Silent Maestro** |

## 3. Four-Layer Progressive Onboarding
1. **Layer 1 — Egg Awakening (Cold Start)**: No text wall. Tap the 76 BPM glowing egg on three heartbeats to hatch Lyra with rising harp arpeggios and Core Haptics pulses. (`Skip Awakening` safely accessible with confirmation.)
2. **Layer 2 — 4 Playable Trials (`00a`–`00d.mid`)**: Live combat stage with forgiving timing and animated ghost finger cues after 4s hesitation: Move & Strike → Beat Dash through telegraph lines → Perfect Parry + Synergy Burst → Sanctuary Pet & Feed.
3. **Layer 3 — Latency & Control Lab**: Optional 8-tap audio-visual calibration (`-120ms..+120ms`), One-Thumb Hybrid vs Twin-Thumb Action toggle, and Cadence Assist (`+45ms` generous timing window).
4. **Layer 4 — Contextual Coachmarks & Field Codex**: Single-dismiss micro-cards on first Relic, first Evolution, first 3/4 Waltz, and first Phase-2 Boss, backed by an always-accessible interactive Field Codex.

## 4. Dual Bespoke Design Language (Anti-4.3 Zero Material)
- **Dark Mode — Twilight Conservatory**: Deep obsidian indigo (`#0B0F1A`), midnight plum card (`#141A2C`), luminous amber gold (`#F5B942`), bioluminescent cyan (`#3EE8C8`), crisp bone ink (`#F2F4FA`), WCAG AA `>= 4.5:1`.
- **Light Mode — Sunlit Meadow**: Warm vellum parchment (`#F7F3EA`), linen ivory card (`#FFFCF5`), forest slate ink (`#172030`), burnished amber (`#B86B00`), teal accent (`#0B7A69`), WCAG AA `>= 4.5:1`.
- **Zero-Material Rule**: 100% custom `widgets.dart` + `CustomPainter` + Impeller GLSL shaders (`sanctuary_aura.frag`, `arena_pulse.frag`).
