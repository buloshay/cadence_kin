# Cadence Kin — Gauntlet-Loop Real-Time Progress Ledger

- **Quality Bar**: *Archero 2* arena combat readability × *Muse Dash / Crypt of the NecroDancer* beat telegraph precision × *My Singing Monsters* musical companion evolution & Sanctuary ensemble.
- **Target Platforms**: Apple App Store (`com.cadencekin.app`, iOS/iPadOS) & Google Play (`com.cadencekin.app`, Android), **100% English global release (excluding Mainland China)**.
- **Live Dashboard**: [GAUNTLET_PROGRESS.html](file:///Users/xia/mobile_project/cadence_kin/GAUNTLET_PROGRESS.html)
- **Automated Hard Gates**:
  1. `flutter analyze` == `0` issues
  2. `flutter test` == `100%` pass
  3. `node scripts/audit_cadence_kin.mjs` == `PASS` (`0` Material/Cupertino imports, `0` UI CJK leaks, `100%` Simplified Chinese `///` docs with 3 tags on public types & members, `24/24` valid progressive `.mid` files, `0` stubs)
  4. `flutter build ios --simulator --debug` & `flutter build apk --debug` == `PASS`
  5. Live Dual-Device Blind Visual Critic (`iPhone 17` + `iPad A16` × Dark/Light) == `PASS`

---

## Wave Matrix

| Wave | Scope & Workers | Automated Gate | Blind Critic Verdict | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Wave 0** | Scaffold, Charter, 24 Progressive `.mid`s (`76->164 BPM`), App Store Quality Bar Fetch, `audit_cadence_kin.mjs`, Gemini Pool | **PASS** (`24/24` SMFs, `24` App Store bar PNG/JPGs) | N/A | 3 Gemini App slots warmed; `fetch_bar.py` fetched Muse Dash, Archero 2, My Singing Monsters, NecroDancer |
| **Wave 1** | Core (`core/`), Pure-Dart MIDI Choreography Compiler (`sensory_engine/midi/`), GLSL Shaders & Design System (`design_system/`) | **IN PROGRESS** | Pending | Gemini App workers `20261215-003420-01` (1A) & `20261215-003420` (1B) running |
| **Wave 2** | Sensory Engine (`sensory_engine/`) + Native iOS Swift (`AVAudioEngine`, `CHHapticEngine`, `StoreKit 2`) + Android Kotlin (`AudioTrack`, `VibrationEffect`, `Billing 7`) | Pending | Pending | Parallel Gemini App workers 2A + 2B |
| **Wave 3** | 360° Beat-Action Combat Engine (`combat/`) + Living Companion-Raising Sanctuary (`sanctuary/`) | Pending | Pending | Parallel Gemini App workers 3A + 3B |
| **Wave 4** | 4-Layer Progressive Onboarding (`onboarding/`), 4-Act Campaign Atlas & Endless Encore (`campaign/`), Profile & Global Store (`profile_store/`), Root Shell | Pending | Pending | Parallel Gemini App workers 4A + 4B |
| **Wave 5** | Bespoke App Icons, Global Store Kit (Excl. CN), Live Simulator Dual-Device Visual Gauntlet (Blind A/B vs Real App Store Bar) | Pending | Pending | Live PNG capture + blind critic loop |
| **Wave 6** | Final Release Hard Gate, Fresh Cold-Start Check & Clean Git Sign-off | Pending | Pending | Final sign-off |
