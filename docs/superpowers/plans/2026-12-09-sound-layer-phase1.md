# Sound Layer Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal (amended with owner decisions the same day: silent-switch rule, read-only source survey, two voice paths):** A central `SoundManager` with named cues, persisted sound settings and a Sound screen, mixer and lifecycle fixes, sound as an experiment dimension, the core cue tier wired app-wide, the questionnaire reward sound, and a sourcing pipeline for the owner's sound libraries.

**Architecture:** A JS layer on `expo-av` 12: a cue registry, a preloaded pool, a mixer that ducks music and narration, a pure gate function, settings in `AsyncStorage`. `useAudio` keeps music and narration and reports to the mixer. `sound_layer` (control, on) keeps today's behavior for control.

**Tech Stack:** Expo 46, RN 0.69, expo-av 12, expo-haptics 11, Recoil, Reanimated 2.9, Jest, `experiments-js`; `ffmpeg` and `sox` for the ingest script.

**Spec:** `docs/superpowers/specs/2026-12-09-sound-layer-design.md`

## Global Constraints

- No new native modules in AllRise-Bare.
- No audio is generated or downloaded by this plan. Cues without a signed-off source have `asset: null` and are no-ops plus their haptic.
- `play()` never throws and is never awaited by game logic.
- With `sound_layer` = `control` the app plays today's sounds in today's order, except the silent-switch rule (Ruling 14), which applies to all users.
- Every shipped cue file has a `SOURCES.csv` row with a signed-off, `cleared` or `not_needed` licence status. Pack content ships only layered and transformed (Ruling 23).
- Read-only on `~/Music` and any source library: never copy, move, convert or modify files in place; ingest writes only to the repo.
- No cloned or soundalike voice (Ruling 24).
- Work in `AllRise-Bare` on a feature branch off `master` in a worktree; build on `questionnaires-phase2` only for Task 9, after PR 27 merges. Never push shared branches.
- Commit format from `~/.claude/GIT.md`; no attribution lines.

## Review Focus

- Rapid taps and overlapping cues: at most 3 voices, same-cue cooldown honored, no stuck instance. Task 4.
- A cue asset that fails to load or play: no throw, fallback chain, one event per session, haptic still fires. Task 4.
- The mute flag, master 0 and each category switch silence cues but not haptics. Task 2.
- `control` variant behaves exactly as today, including verdict narration overlap. Task 8.
- Ducking always releases (cue interrupted, app backgrounded, screen unmounted). Task 5.
- App start is not slower: preload runs after interactions. Task 4.
- A game flow never waits on audio. Tasks 8 and 9.

---

### Task 1: Baseline and asset skeleton

**Files:**
- Create: `AllRise-Bare/src/assets/sound/{cues/.gitkeep,mapping.csv,SOURCES.csv,README.md}`, `scripts/sound/measure.sh`

**Interfaces:**
- Produces: the folder layout and CSV headers from the spec; `measure.sh <file...>` printing integrated loudness (LUFS), true peak and size per file.

- [ ] Write `measure.sh` with `ffmpeg -i f -af loudnorm=print_format=json -f null -` and `stat`.
- [ ] Run it on the existing chimes, gavel, three narration lines and the three music beds; write the numbers into `README.md` as the baseline.
- [ ] Compare the baseline with the spec's starting targets; where the existing verdict chime is far from -16 LUFS, set the targets from the baseline and note why.
- [ ] Add the CSV headers (`mapping.csv`, `SOURCES.csv` with the `source_type`, `source_ref`, `licence_status` and `generation_params_hash` columns) exactly as in the spec; add the existing `correct-chime.mp3`, `incorrect-chime.mp3`, `gavel.mp3` to `SOURCES.csv` with `pack` set to `original` and sign-off left to the owner.
- [ ] Commit.

### Task 2: Cue registry, settings model and gate

**Files:**
- Create: `src/sound/{types.ts,cues.ts,settings.ts,profiles.ts}`, `src/sound/__tests__/{settings.test.ts,cues.test.ts}`

**Interfaces:**
- Produces: `CueName` union, `CueSpec`, `SoundSettings` (master, music, narration, four category switches, detail, surprises, haptics, muted, levels), `DEFAULT_SETTINGS`, `shouldPlay(cue, settings, runtime)` returning `{audio: boolean, haptic: boolean}`, `profiles.standard` and `profiles.subtle`.

- [ ] Write failing tests for the gate: muted, master 0, each category off, tier switches, `sound_layer` control, app inactive, null asset, cooldown, voice limit; haptic result independent of mute and category, dependent only on the Haptics switch.
- [ ] Write the registry for the whole catalog in the spec (all three tiers); `asset` is a `require` only for `verdict_win`, `verdict_loss`, `verdict_gavel`; the rest `null`.
- [ ] A registry test: every `fallback` and `reducedMotion` names an existing cue, no fallback cycles, every cue has a haptic value and a category, names are snake case.
- [ ] Implement `shouldPlay`, `DEFAULT_SETTINGS` (master 0.8, music 0.5, narration 1, all on) and the two profiles; run the tests until green.
- [ ] Commit.

### Task 3: Settings store

**Files:**
- Create: `src/sound/settingsStore.ts`, `src/atoms/soundSettings.ts`, `src/sound/__tests__/settingsStore.test.ts`
- Modify: `src/atoms/index.ts`, `src/atoms/mute.ts`, `AppAudioManager.tsx`

**Interfaces:**
- Produces: `loadSettings()`, `saveSettings(patch)`, a Recoil atom hydrated at start, `useSoundSettings()`.
- Consumes: `AsyncStorage`, Task 2.

- [ ] Add `playOnSilent` (default false) to the settings model and tests.
- [ ] Tests: defaults when storage is empty or corrupt; patch merges and persists; unknown keys dropped; versioned key `sound.settings.v1`.
- [ ] Implement the store; `globalMuteState` becomes a view over `settings.muted`; keep the atom name so `MuteSoundButton` and `GuestMuteButton` keep working.
- [ ] Remove the `setMuted(false)` on every mount in `AppAudioManager` (Ruling 6).
- [ ] Wire `songVolumeState` and `narrationVolumeState` to the settings levels.
- [ ] Commit.

### Task 4: SoundManager core

**Files:**
- Create: `src/sound/SoundManager.ts`, `src/sound/useSound.ts`, `src/sound/__tests__/SoundManager.test.ts`, `__mocks__` for expo-av if needed

**Interfaces:**
- Produces: `SoundManager.init(variants)`, `.play(name, opts?)`, `.stop(name)`, `.preload(tier)`, `.setSettings`, `.onFail` hook for events; `useSound()`.
- Consumes: Tasks 2 and 3, `expo-av`, `haptics.ts`.

- [ ] Failing tests with a mocked `expo-av`: play calls `setPositionAsync(0)` then `playAsync`, never `loadAsync`, after preload; at most 3 voices; P0 cuts P1 and P2, P2 dropped during P0; same-cue cooldown; load failure marks the cue failed, tries the fallback, then haptic only, and `play` never throws or returns a promise.
- [ ] Delight rules: 1 per 90 s, 5 per session, variants by chance with an injectable random.
- [ ] Implement the pool (`createAsync` with `shouldPlay: false`, pool size from the spec), preload after `InteractionManager.runAfterInteractions`, core first then ambient, delight on demand with the 150 ms drop rule.
- [ ] Implement the failure path and the once-per-cue-per-session `sound_load_failed` callback.
- [ ] Tests green; commit.

### Task 5: Mixer and ducking

**Files:**
- Create: `src/sound/mixer.ts`, `src/sound/__tests__/mixer.test.ts`
- Modify: `src/utils/useAudio.ts`, `src/utils/audio.ts`

**Interfaces:**
- Produces: `mixer.duck(source, {music, narration, ms})`, `mixer.release(source)`, bus levels from settings, `mixer.onNarrationStart/Stop`.
- Consumes: the three singleton `Audio.Sound` objects, Task 3.

- [ ] Tests with fake timers: ramp steps, attack and release times, overlapping ducks take the lowest level, release always runs (cue stopped, narration stopped, app backgrounded).
- [ ] Implement ramps with `setVolumeAsync` in 4 steps; guard every call (sound not loaded is not an error).
- [ ] In `useAudio`, when `sound_layer` is on: apply master and bus levels to music and narration, honor `volume` props (the narrator no longer forces 1), call the mixer on narration start and stop. When off: unchanged.
- [ ] Remove the hot-path `console.log` calls from `useAudio`.
- [ ] Commit.

### Task 6: Lifecycle, audio mode and haptics

**Files:**
- Create: `src/sound/lifecycle.ts`
- Modify: `AppAudioManager.tsx`, `GuestAudioManager.tsx`, `src/utils/haptics.ts`

**Interfaces:**
- Produces: `applyAudioMode(policy)` (the one place that calls `setAudioModeAsync`), `startLifecycle()`; haptics for selection, light, medium, heavy, success, warning, error on iOS and Android, gated by the Haptics switch.

- [ ] Test the AppState handling with a mock: background pauses music and narration and cuts cues; active reapplies the mode and resumes music only if it was playing and not muted.
- [ ] Replace the two inline `setAudioModeAsync` calls with `applyAudioMode(policy)`. Default policy: `playsInSilentModeIOS: false` (respects the ring switch), `interruptionModeAndroid` DuckOthers, `shouldDuckAndroid: true`. Setting "Play sound when the phone is on silent" switches to `playsInSilentModeIOS: true` (today's playback behavior).
- [ ] Tap-started narration (summary play button and any listen control): switch to the playback category, gate music and cues off in JS, play the line, restore the policy on end, stop or error. Automatic narration never overrides. Test the restore on error and on stop.
- [ ] On a real iPhone, with the ring switch on silent: music, narration and cues are silent, haptics still fire, a tapped narration plays, the setting plays everything. Confirm the `expo-av` category chosen for `playsInSilentModeIOS: false` and whether other apps' audio is still stopped; record in the PR. On Android: media volume 0 is silent, a call pauses music and it resumes.
- [ ] Add a one-line release note for the silent behavior change.
- [ ] Add Android to `haptics.ts` and the missing impact helpers; keep the existing helper names so callers do not change.
- [ ] Check `UIBackgroundModes` in `ios/` and record the answer in the PR description; if music is not meant to continue in the background, set the AppState behavior to match.
- [ ] Commit.

### Task 7: Experiments integration

**Files:**
- Create: `src/sound/useSoundExperiments.ts`, `src/sound/__tests__/experiments.test.ts`
- Modify: `AppAudioManager.tsx` (init)

**Interfaces:**
- Consumes: `useExperiment('sound_layer')`, `useExperiment('sound_profile')`, `useTrack`.
- Produces: `SoundManager.init` called with the variants; events `sound_setting_changed`, `sound_muted`, `sound_unmuted`, `sound_load_failed`.

- [ ] Tests: `control` or loading means legacy only; `on` plus `standard` or `subtle` picks the profile; unknown variant falls back to `control` and `standard`; the variant changing at runtime (kill switch) applies at the next foreground.
- [ ] Read each variant once at init so exposure is recorded once.
- [ ] Wire the events; no per-cue play event.
- [ ] Create the two experiments in the Spree admin on the dev admin (control 100 percent on `sound_layer` to start); record the keys in the PR.
- [ ] Commit.

### Task 8: Migrate the existing sounds

**Files:**
- Modify: `src/components/Quiz/Quiz.tsx`, `AppAudioManager.tsx`, `src/utils/useAudio.ts`

**Interfaces:**
- Consumes: `useSound()`; the `sound_layer` variant.

- [ ] Test (component level, mocked manager): verdict win calls `play('verdict_win')` then narration `CORRECT` 400 ms later when the layer is on; with `control` the old calls run in the old order.
- [ ] Replace the `SoundEffectType.CORRECT` and `INCORRECT` calls and the shake gavel (keep the 333 ms debounce and the Gold and admin condition) with `play`, behind the variant check; leave the narration and music calls on `useAudio`.
- [ ] Forfeit (timeout) path plays `fb_warning` when the layer is on.
- [ ] Commit.

### Task 9: Questionnaire reward sound

**Files:**
- Modify: `src/components/Questionnaire/{QuestionnaireModal,RewardCard}.tsx`, their tests

**Interfaces:**
- Consumes: `useSound()`; `reward.kind`, `reward.haptic`, reduce motion state.

- [ ] Do this task after PR 27 merges, on a branch off the merged master.
- [ ] Tests: ready plays `ui_modal_open` (skipped while narration plays); option press `ui_select`; submit `ui_tap`; error `fb_error`; confetti reward plays `reward_burst`; reduce motion or non-confetti plays `reward_soft`; kind `none` plays `fb_success`; the Done button plays `ui_modal_close`; mute still renders everything.
- [ ] Move the direct `Haptics.notificationAsync` in `RewardCard` to the manager's paired haptic, keeping behavior when the layer is `control` (haptic still fires when `reward.haptic`).
- [ ] Confirm no state change waits on a sound.
- [ ] Commit.

### Task 10: Sound screen

**Files:**
- Create: `src/components/Sound/SoundSettings.tsx`, `src/components/Sound/__tests__/SoundSettings.test.tsx`
- Modify: the Profile stack navigator, `UserProfile.tsx` (entry row)

**Interfaces:**
- Consumes: `useSoundSettings()`, `useTrack`.

- [ ] Tests: each control updates and persists settings; Reset restores defaults; slider steps of 10 percent; accessibility labels and states exist on every control; a change fires `sound_setting_changed`.
- [ ] Include the "Play sound when the phone is on silent" switch with a one-line explanation; changing it reapplies the audio mode.
- [ ] Build the screen from the spec's control list using the app's existing styled components and theme; each change plays its preview cue (`ui_toggle_on`, `ui_select`).
- [ ] Add the entry row on the profile screen and the route.
- [ ] Commit.

### Task 11: Core cues in shared components

**Files:**
- Modify: `src/components/shared/Buttons/Buttons.tsx`, `src/components/shared/Inputs/Inputs.tsx`, modal and dialog wrappers, the navigation container

**Interfaces:**
- Consumes: `useSound()`; existing `selectionHaptic` calls.

- [ ] Tests: Button press plays `ui_tap` once and still fires its existing haptic; a disabled button plays nothing in Phase 1; toggles play `ui_toggle_on` or `_off`; back buttons play `ui_back`; dialog open and close play the modal cues.
- [ ] Add the cue to the shared button and input components (Ruling 21); pass a `cue` prop to override or `cue={null}` to silence a button.
- [ ] Do not add sounds to keystrokes, scrolling, or timers.
- [ ] Commit.

### Task 12: Sourcing pipeline

**Files:**
- Create: `scripts/sound/{ingest.sh,check.sh}`, `src/assets/sound/LICENCE-CHECKLIST.md`
- Modify: `src/assets/sound/README.md`

**Interfaces:**
- Produces: `ingest.sh <library_root> [cue_name...]` reading `mapping.csv`; `check.sh` that fails on a file over budget, a file without a signed-off `SOURCES.csv` row, a registry `require` pointing at a missing file, or total size over 1.5 MB.

- [ ] Write `ingest.sh` (trim, gain, pitch, 3 ms and 10 ms fades, loudness normalization to the cue's priority target, WAV or M4A by length, print size and loudness); test it on a synthetic tone generated by `sox` into a temp folder, not a library file.
- [ ] Write `check.sh` and run it on the repo; it must pass with no cue files and fail on a planted oversize file.
- [ ] Copy the sign-off checklist from the spec into `LICENCE-CHECKLIST.md` and the README, with the mapping and swap procedure.
- [ ] Run `ingest.sh` for real only when the owner names the library folder and a signed-off pack; until then registry assets stay `null`.
- [ ] Commit.

### Task 13: Device QA and docs

**Files:**
- Modify: `AllRise-Bare/CLAUDE.md` (Audio System section), `src/assets/sound/README.md`

- [ ] Replace the stale Audio System section of `CLAUDE.md` with the real stack, the `SoundManager` API, the cue naming rules and where to add a cue.
- [ ] On one iPhone and one mid-range Android: measure cue latency (tap to sound), rapid-tap behavior, ducking release, a phone call during music, backgrounding, mute and silent switch, VoiceOver and TalkBack with cues on, Bluetooth headphones. Record results in the PR.
- [ ] If Android latency exceeds 80 ms on the core tier, open a follow-up to evaluate a native module (Ruling 1); do not add one here.
- [ ] Release at 0 percent `on`; raise to 10, 50, 100 on the schedule in the spec.
- [ ] Commit.

### Task 14: Source cataloging and manifest

**Files:**
- Create: `src/assets/sound/SOURCE-SURVEY.md`, `scripts/sound/survey.sh`
- Modify: `scripts/sound/check.sh`

**Interfaces:**
- Produces: `survey.sh <library_root>` printing pack folders, audio file counts, any licence text files, never writing under the root; `check.sh` requiring `source_type` and `licence_status` in `SOURCES.csv`.

- [ ] Write `survey.sh` as read-only (`ls`, `find`, `du`); test it on a temp folder and confirm with a checksum of the folder before and after.
- [ ] Copy the spec's survey into `SOURCE-SURVEY.md`; add the RCP bucket and Samples From Mars once located, each with the licence text path.
- [ ] Ask Ableton, or the owner, to settle the section 5.c question (Ruling 23) and record the answer there.
- [ ] Make `check.sh` fail when a shipped file is `pending` or `blocked`.
- [ ] Commit.

### Task 15: Announcer lines pipeline

**Files:**
- Create: `src/assets/sound/voice/{lines.yml,BRIEF-HUMAN.md,BRIEF-ELEVENLABS.md}`, `scripts/sound/voice_generate.sh`, `scripts/sound/voice_treat.sh`

**Interfaces:**
- Produces: `lines.yml` per the spec; takes with JSON sidecars; `voice_treat.sh` applying `house_v1` (the `process_audio.sh` chain) and normalizing to -16 LUFS and -1.5 dBTP, then to M4A mono 96 kbps.

- [ ] Put the spec's line table in `lines.yml` and the two briefs in their files; the owner edits the text.
- [ ] `voice_treat.sh`: the same chain and loudness for both sources; test with a `sox`-generated tone standing in for a voice; confirm identical loudness within 0.5 LU for two different inputs.
- [ ] `voice_generate.sh`: reads `lines.yml`, calls the ElevenLabs API with the voice ID and settings from the brief, writes takes and JSON sidecars; the API key comes from an environment variable and is never committed. Run only after the owner approves the voice, the plan tier and the terms; never with a clone or a prompt that names a real person.
- [ ] Review gate: a checklist file the owner fills per take; a take without an owner mark is not ingested.
- [ ] Add manifest rows for each accepted line with `source_type` human or elevenlabs and the proof of rights.
- [ ] Commit.

---

## Left to the owner

- The sound library locations (RCP bucket, Samples From Mars, the empty Alchemy and sampler folders), the Ableton clause answer, and the licence sign-off (Task 12 cannot ship real cues without them).
- Android ringer-mode module (Ruling 14).
- Announcer line text, human or ElevenLabs, ElevenLabs terms check, default-on for new users.
