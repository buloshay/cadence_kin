# BENCHMARK_PARITY.md — Cadence Kin Competitive Benchmark & Feature Parity Matrix

> Synthesized from real App Store / Steam benchmark data (fetched via `scripts/fetch_bar.py` into `.gauntlet/bar/` + verified gameplay mechanics of **Archero 2**, **My Singing Monsters**, **Muse Dash**, **Crypt of the NecroDancer**, and **Soundfall**).

---

## 1. Benchmark Products & What We Take From Each

| Benchmark Product | Store Rating / Scale | Core Quality Bar We Target |
| :--- | :--- | :--- |
| **Archero 2** (HABBY PTE. LTD.) | 4.58★ (23,417 ratings) | Crisp portrait 360° arena readability, unmistakable telegraph geometry, in-run 3-Card skill drafting, Relic & Rune set synergies, Talent progression, Sky-Tower-style endless ascent, Boss multi-phase bullet-hell clarity. |
| **My Singing Monsters** (Big Blue Bubble) | 4.85★ (982,773 ratings) | Living musical ensemble where every companion plays a real distinct stem, Egg hatching ritual, Bakery/Treat cooking & feeding loop, Happiness & Favorite Likes bonus, multi-stage visual evolution & celebration. |
| **Muse Dash** (peropero Ltd.) | 4.87★ (8,463 ratings) | Effortless rhythm-action accessibility, tight Fever/Synergy burst loop (Auto vs Manual), snappy hit feedback (`PERFECT / GREAT / OFF-BEAT / MISS`), latency offset calibration, zero visual clutter during dense patterns. |
| **Crypt of the NecroDancer / Soundfall** | Hardcore Rhythm Roguelike Bar | Real tempo-locked enemy intent, Practice Mode speed scaling (`0.75x..1.15x`), converging visual beat metronome bar with live early/late `ms` readout, Multi-phase Boss MIDI `MARKER` transitions (`PHASE_1` -> `PHASE_2` -> `OVERDRIVE`). |

---

## 2. Complete Feature Parity Matrix -> Cadence Kin Architecture

| Benchmark Capability | Source Product(s) | Cadence Kin Implementation | Owning Module |
| :--- | :--- | :--- | :--- |
| **Live Multi-Stem Ensemble Mixer** | My Singing Monsters | Each hatched Kin (`Lyra` Ch0 Solar Harp, `Taiko` Ch3 Ember Drum, `Vesper` Ch1 Tide Flute, `Chime` Ch2 Astral Carillon) performs a real SMF `.mid` stem in Sanctuary with per-Kin **Mute / Solo** & beat-synced aura rings. | `sensory_engine/` + `features/sanctuary/` |
| **Egg Hatching + Velocity-Sensitive Petting** | My Singing Monsters | Cold-start 76 BPM heartbeat egg crack ritual (`Lyra`) + unlockable eggs for `Taiko`, `Vesper`, `Chime`. Drag-stroke petting triggers spring deformation, heart/note particles, mood shifts & Core Haptics pulses. | `features/onboarding/` + `features/sanctuary/` |
| **Treat Kitchen / Bakery & Likes Bonus** | My Singing Monsters | Bake & feed 6 signature treats (`Tempo Tart`, `Resonance Dew`, `Guard Biscuit`, `Aegis Berry`, `Harmony Nectar`, `Starlight Ambrosia`). Each Kin has a **Favorite Treat** & **Favorite Relic Element** yielding **+35% XP / Happiness**. | `features/sanctuary/` |
| **3-Tier Evolution Ceremony** | My Singing Monsters | Milestones at **Lv 1 (`Hatchling`)**, **Lv 10 (`Resonant`)**, and **Lv 20 (`Ascended`)** trigger an animated full-screen **Evolution Ceremony** with silhouette upgrade and rising chord swell. | `design_system/` + `features/sanctuary/` |
| **360° Arena Combat + Beat Telegraphs** | Archero 2 × Soundfall | Portrait 360° arena powered by real SMF Type-1 `.mid` choreography (`TelegraphCue`, `MelodyEchoCue`, `HarmonyShrineCue`, `BeatPulseCue`). Supports **One-Thumb Hybrid** & **Twin-Thumb Action** controls. | `features/combat/` |
| **In-Run 3-Card Resonance Draft** | Archero 2 | At wave/phase milestones, pause cleanly for a non-Material **3-Card Resonance Draft** drawn from 12 run-only perks (Common / Rare / Mythic across Projectile, Elemental, Survival, Rhythm). | `features/combat/` |
| **16 Elemental Relics & Set Synergies** | Archero 2 (Runes & Relics) | 16 Elemental Relics across 4 sets (**Solar**, **Ember**, **Tide**, **Astral**) with active **2-piece & 4-piece Set Synergies**, socketed up to 3 per Kin and exported via `CombatCompanionLoadout`. | `features/sanctuary/` + `features/combat/` |
| **6-Node Branching Trait Tree** | Archero 2 (Talents) | Interactive 6-node branching constellation tree per Kin (24 distinct nodes total), backed by Command-pattern Undo/Redo (`UnlockTraitCommand`). | `features/sanctuary/` |
| **Multi-Phase Boss MIDI Transitions** | Muse Dash × NecroDancer × Archero 2 | 4 Chapter Bosses (`Briar Metronome`, `Clockwork Bell`, `Leviathan Organ`, `Silent Maestro`) plus Trial Mini-Boss (`Hatching Duet`) driven by MIDI `MARKER` events (`PHASE_1`, `PHASE_2`, `OVERDRIVE`) and live tempo acceleration. | `sensory_engine/midi/` + `features/combat/` |
| **Converging Beat Bar & Auto/Manual Synergy (Fever)** | Muse Dash × Soundfall | Converging visual beat metronome bar + live `EARLY / PERFECT / LATE (ms)` indicator + 4 Kin-specific **Synergy Burst** ultimates (*Solar Crescendo*, *Ember Quake*, *Tide Sanctuary*, *Astral Barrage*) with Manual or Auto-Fever toggle. | `features/combat/` + `features/profile_store/` |
| **8-Tap Latency Calibration & Cadence Assist** | Muse Dash | `-120ms..+120ms` 8-tap median calibration lab, **Cadence Assist (`+45ms` timing window)**, **Reduced Motion**, and **Haptics** toggle. | `features/onboarding/` + `features/profile_store/` |
| **Pre-Stage Rhythm Practice Lab** | Muse Dash | Loop any unlocked `.mid` track at `0.75x`, `0.85x`, `1.00x`, or `1.15x` speed to rehearse beats and inspect timing error in `ms` before battle. | `features/campaign/` |
| **4-Act Campaign + Endless Encore + Daily Harmonic Trial** | Archero 2 (Chapters + Sky Tower + Daily) | 24 real progressive `.mid` tracks (76→164 BPM across `4/4`, `3/4`, `6/8`, `5/4`) with 3-star mastery, **Endless Encore** vertical ascent, and deterministic date-seeded **Daily Harmonic Trial**. | `features/campaign/` |
| **Global Non-Predatory Store & 18 Achievements** | Global App Store & Play | StoreKit 2 + Play Billing 7 (`Founder's Conservatory Pass`, `Astral Melody Pack`, `Starlight Shard Pouches`, **Restore Purchases**), 18 event-driven achievements, 100% English global metadata (Excl. Mainland China). | `features/profile_store/` + `ios/` + `android/` |

---

## 3. Anti-4.3 & Design System Guarantees
- **Zero Material / Cupertino** imports anywhere in `lib/`.
- **Dual Bespoke Polarity**:
  - **Twilight Conservatory** (Dark): `#0B0F1A` obsidian indigo, `#141A2C` midnight plum, `#F5B942` amber gold, `#3EE8C8` bioluminescent cyan, `#F2F4FA` bone ink (WCAG AA `>= 5.43:1`).
  - **Sunlit Meadow** (Light): `#F7F3EA` warm parchment, `#FFFCF5` linen ivory, `#172030` forest slate, `#B86B00` burnished amber, `#0B7A69` meadow teal (WCAG AA `>= 5.02:1`).
- **4 GoF Decorators + Impeller GLSL Shaders**: `GrainAuraDecorator` (`sanctuary_aura.frag`), `BeatGlowDecorator`, `HardBevelDecorator`, `TelegraphPulseDecorator`, plus `arena_pulse.frag` for 120Hz combat.
