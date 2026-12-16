# Cadence Kin — Gauntlet-Loop Real-Time Progress Ledger

- **Quality Bar**: *Archero 2* arena combat readability × *Muse Dash / Crypt of the NecroDancer / Soundfall* beat telegraph precision × *My Singing Monsters* musical companion evolution & Sanctuary ensemble.
- **Benchmark Parity Matrix**: [BENCHMARK_PARITY.md](file:///Users/xia/mobile_project/cadence_kin/BENCHMARK_PARITY.md)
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
| **Wave 0** | Scaffold, Charter, 24 Progressive `.mid`s (`76->164 BPM`), App Store Quality Bar Fetch, `audit_cadence_kin.mjs`, Benchmark Parity | **PASS** (`24/24` SMFs, `24` App Store bar PNG/JPGs) | N/A | `fetch_bar.py` fetched Muse Dash, Archero 2, My Singing Monsters, NecroDancer; `BENCHMARK_PARITY.md` authored |
| **Wave 1** | Core (`core/`), Pure-Dart MIDI Choreography Compiler (`sensory_engine/midi/`), GLSL Shaders & Design System (`design_system/`) | **PASS** (`0` analyze issues, `35/35` total suite, `AUDIT_VERDICT: PASS`) | **PASS** (`1DS-Polish` + Critic #1 Re-Check) | `GrainAuraDecorator` layered visibly above fill; `KinChamferedClipper` & `CoachmarkSpotlight` hit isolation verified |
| **Wave 2** | Sensory Engine (`sensory_engine/`) + Native iOS Swift (`AVAudioEngine`, `CHHapticEngine`, `StoreKit 2`) + Android Kotlin (`AudioTrack`, `VibrationEffect`, `Billing 7`) | **PASS** (`0` analyze issues, `35/35` tests, iOS + Android builds green) | **PASS** (Critic #1 Re-Check: 0 Critical, 0 Major) | Fixed `os_unfair_lock` ptr, CoreHaptics sync, `AudioTrack` lifecycle/spin/NaN, `SceneDelegate` lifecycle, Billing SKU/timeout/consumable delivery |
| **Wave 3** | 360° Beat-Action Arena Combat (`combat/`) + Living Companion-Raising Sanctuary (`sanctuary/`) | **PASS** (`0` analyze issues, `63/63` total suite, `0.05%` dup, `AUDIT_VERDICT: PASS`) | **PASS** (`Critic #2` Re-Check 4: `0` Crit, `0` Maj) | Fixed localized command undo, no-op equip guard, loop auto-strike & boss phase label, through-arena telegraph beam alignment, concurrent-mutation snapshots, `Perfect Mend` Dash/Parry, & 3-relic swap |
| **Wave 4** | 4-Layer Progressive Onboarding (`4A`), 4-Act Campaign (`4B`), Profile & Store (`4C`), Root Shell (`4D`) | **PASS** (`0` analyze issues, `107/107` total suite, `0.37%` dup, `AUDIT_VERDICT: PASS`) | **PASS** (`Critic #3` Re-Check: `0` Crit, `0` Maj) | Fixed replay `settlementAttemptId`, live preference auto-persist & Vault retention, Endless Encore Wave 1->3+ & Wave 5 Boss escalation, `250/1200` Shard grants, `onboarding_grad` gating, sequential hydration & `!_sessionReady` astrolabe loader |
| **Wave 5** | Bespoke App Icons (`15` iOS + `5` Android), Global Store Kit (Excl. CN), Live Simulator Dual-Device Visual Gauntlet + 4 `$gemini-app` Polish Workers (`P1..P4`) | **PASS** (`10–0` Blind Visual Critic #2 sweep + all P0/P1 visual fixes verified) | **PASS** (`Blind Visual Critic #2` + Final Spot-Check) | Fixed all `SafeArea`, modal blocking, iPhone fold slicing, ellipsis, thumb overflow, & beam clipping defects; verified 13 live captures (`iPhone 17` + `iPad A16`) |
| **Wave 6** | Final Release Hard Gate (`flutter analyze`, `107/107` tests, `audit_cadence_kin.mjs`, iOS + APK builds), Fresh Cold-Start Check & Git Sign-off | **PASS** (`0` analyze issues, `107/107` tests, `0.29%` dup, `AUDIT_VERDICT: PASS`, `ios` + `apk` built) | **PASS** (`cold_start_verified.png` + `boss_phase_action.png` verified) | Ready for App Store & Google Play global release (excluding Mainland China) |
