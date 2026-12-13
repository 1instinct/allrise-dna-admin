# Sound Layer: Design

Status: decided; later the same day the owner approved remote cue files, an Android ringer module and placeholder audio (Rulings 28 to 37); amended the same day with owner decisions on the silent switch, the source libraries and the announcer lines (Rulings 14, 22 to 27). The owner said to make the decisions and record them as Rulings, so every open question is answered under Rulings and the few that only the owner can settle are listed under Left to the owner. Nothing here is product code, and no audio was generated or downloaded. Date: 2026-12-09.
Siblings: `2026-12-08-experimentation-design.md`, `2026-12-09-questionnaires-design.md`, `2026-12-09-play-all-and-profiles-design.md`, `2026-12-09-crowdfunding-design.md`. Plan: `docs/superpowers/plans/2026-12-09-sound-layer-phase1.md`.

## Intent and why

Sound is a large part of AllRise's feel: a deep, reverberant courtroom announcer, a gavel, chimes, a game-show music bed. Today that sound is a handful of hand-wired moments. The next phases add reward moments, a streak and lockout loop, win/loss lists and a timed head-to-head mode, and each would otherwise bolt on its own loading code. The owner also wants the whole app to feel tactile: taps, selections, toggles, modals, transitions, swipes, pull to refresh. This design gives one layer that owns cue loading, mixing, ducking, settings, accessibility and experiments, so features call `play('cue_name')` and never touch files.

## Findings (what exists today)

Read from `AllRise-Bare` (Expo 46, RN 0.69, expo-av 12.0.4) on `master` and on `questionnaires-phase2` (PR 27). I did not run the app, and I did not listen to any asset; descriptions of the sound come from file names and the SoX script.

- **Libraries.** `expo-av` for everything (music, narration, effects, all via `Audio.Sound`), `expo-haptics` for haptics, `expo-sensors` for the shake-to-gavel gesture. `expo-speech` is not installed and no text-to-speech is used. `expo-notifications` is installed (relevant to push sounds). `react-native-reanimated` 2.9 drives animation. No other audio library. `CLAUDE.md` describes Expo 54 and a `useAudio` hook with `playMusic`/`playNarrator`; the repo is Expo 46 and the hook exposes `playScreenAudio`, `playNarrationAudio`, `playSoundEffect`, `stopNarrator`. The doc is stale.
- **Three singleton `Audio.Sound` objects** in `src/utils/audio.ts`: music, narrator, sound effect. Every play does stop, unload, `loadAsync(require(...))`, play. There is no preload and no cache, so each cue pays a disk read and decode on the tap. A second effect cuts the first (one shared effect object), so a gavel during a chime kills the chime.
- **Assets** in `src/assets/audio/` (about 9 MB on disk, most unused): music beds `game-time.mp3` (98 KB), `dont-call.mp3` (213 KB, Welcome), `enfantes-1bar.mp3` (81 KB, Splash); effects `correct-chime.mp3` (41 KB), `incorrect-chime.mp3` (8 KB), `gavel.mp3` (12 KB); narration lines `correct-narration`, `incorrect-narration`, `welcome`, `profile`, `case-browser`, `upgrade`, `timeout`, `logo-effected`, `logo-tagline` (25 to 98 KB each). Not referenced by `useAudio`: `gavel.wav` (258 KB), `incorrect-chime.wav` (159 KB), `enfantes.mp3` (1.5 MB), the `mild-high-club-*` tracks (4.5 MB, 2.3 MB, 0.6 MB, 0.27 MB; one appears only in a commented-out line). `process_audio.sh` is the SoX recipe for the announcer voice (pitch down, speed 0.3, compand, reverb, delay, EQ): that is the house sound to match.
- **Case narration** comes from the API per case as remote URLs (`narrations` with type `summary` or `ruling` and a language). `playSummary` plays the summary; `playRuling` exists but the ruling playback in `answer` is commented out. Remote narration is not preloaded.
- **Triggers.** Music: `playScreenAudio` on Splash, Welcome, QuizBrowser and Quiz mount (`GAME` at 0.66). Narration: screen intros plus `CORRECT`/`INCORRECT` on the verdict, `TIMEOUT`, `UPGRADE`. Effects: `CORRECT`/`INCORRECT` chimes in `Quiz.tsx` `answer`, and the gavel on shake, limited to Gold users and admins, debounced 333 ms.
- **Mixing is thin.** No ducking: music plays at its level under narration. The narrator always gets `setVolumeAsync(1)`, so the `volume: 0.5` that `Quiz.tsx` passes is ignored; the effect volume line is commented out. The verdict narration and the chime start at nearly the same moment and overlap.
- **Settings.** The only control is `MuteSoundButton` (Quiz, Welcome, QuizBrowser, UserProfile; a guest variant on guest screens). `globalMuteState` is an in-memory Recoil atom, and `AppAudioManager` sets it to false on every mount. `songVolumeState` (0.5) and `narrationVolumeState` (1) exist, and `useSong` and `useNarration` set them, but I found no caller of either hook and no volume UI. There is no settings screen (`src/components/Account` is empty). Nothing persists.
- **Silent switch and interruptions.** Both audio managers call `Audio.setAudioModeAsync` with `playsInSilentModeIOS: true`, `staysActiveInBackground: true`, `interruptionModeIOS: 1` (DoNotMix), `interruptionModeAndroid: 1`, `shouldDuckAndroid: true`. Consequences: everything plays with the ring switch on silent, and other apps' audio is stopped when AllRise starts. Nothing listens for app state or interruption end, so after a call or Siri the music may not resume. I did not check `UIBackgroundModes` in the native project, so whether music continues in the background is unverified.
- **Haptics.** `src/utils/haptics.ts` has selection, success, error, warning helpers, iOS only (no Android haptics). `Buttons`, `Inputs`, `Signup`, `Welcome`, `CategoryCard`, `CategoryPurchase` use them. PR 27's `RewardCard` calls `Haptics.notificationAsync` directly, bypassing the helper.
- **PR 27 (questionnaires).** `QuestionnaireModal` is a plain overlay (not a native Modal) mounted in `App.jsx`, so it can show over the verdict dialog. Statuses: idle, ready, submitting, error, done. The reward comes from the server: `{kind, title, message, haptic, duration_ms}`. `Confetti` is about 40 reanimated Views over `duration_ms` (default 3000) plus up to 400 ms stagger. `AccessibilityInfo.isReduceMotionEnabled()` gates only the confetti: with reduce motion the card still shows and its haptic still fires. It has no sound. Tests exist for Confetti and the modal.
- **Experiments.** `ExperimentsProvider` supplies `experiments-js`: `getVariant(key)` returns a string (control until loaded; reading it records an exposure), `track(name, props)` queues events. There are no payloads or remote config, only the variant string. A no-op client is the safe fallback.
- **Other repos.** `~/Internal/Beeper/code` has its own audio code and a few drum `.wav` files (`beeper808`, `beeperkick`, `beeperclap`, `beepercowbell`); that is another project, not an AllRise library.

## Goals

1. One `SoundManager` with named cues. Features call `play('verdict_win')`; they never `require` an audio file or touch `expo-av`.
2. Interactions respond with no audible delay: core cues are preloaded, and a cue never pays a disk read on the tap.
3. A consistent mix: music ducks under narration and hero cues, narration never overlaps its own verdict sting, loudness is measured and normalized.
4. The user controls it: master level, per-category switches, detail and surprise switches, a haptics switch, and the existing music, narration and mute controls, all persisted.
5. Sound is an experiment dimension: the owner can enable the layer for a share of users and compare retention and mute rate, without an app release.
6. Failure is silent and safe: a missing or broken asset never throws, never blocks game logic, and falls back (cue chain, then haptic only, then nothing).
7. Accessible: nothing is conveyed by sound alone, haptics and sound are independent, reduce motion and mute are respected.

## Non-goals

- Generating, downloading or composing audio now. This design lists cues and briefs; sourcing is a later step with the owner's libraries.
- Replacing the music and narration engines in Phase 1 (they get volume, ducking and lifecycle fixes, not a rewrite).
- A native audio module (Expo 46 constraint: no new native modules in AllRise-Bare).
- Spatial audio, adaptive music, or remote delivery of audio files.
- Sound on the web storefront.
- Designing the P2P feature; only its cues.

## Anti-goals

- Sound as the only signal for a result, a countdown or an error.
- A feature that waits on a sound finishing before game state advances.
- Sound per keystroke, per scroll frame or per second of a countdown.
- Any cue louder than the current verdict and narration level.
- Bundling audio whose licence is unrecorded.
- Changing what control-variant users hear, except for the silent-switch rule, which the owner decided applies to everyone (Ruling 14). While `sound_layer` is `control` everything else plays as today (background behaviour, mute reset on login, volumes); the silent-switch rule is the one deliberate difference and is controlled by the `playOnSilent` setting (default false).

## Approaches considered

**Engine**
- **A1. Keep `expo-av`, add a cue pool and mixer in JS (chosen).** No native change, can ship over the air. Trade-off: `expo-av` has no mixer, so ducking is timed volume ramps, and latency is good but not native-engine good.
- **A2. A native low-latency module (SoundPool or AVAudioEngine wrapper).** Better latency and true mixing. Rejected for now: needs a native build and breaks the no-new-native-module constraint; revisit if device tests show latency over budget.
- **A3. Move to `expo-audio`.** Not available in Expo 46; part of an SDK upgrade, not this work.

**Cue delivery**
- **B1. Cues bundled in the app, behavior picked by variant (chosen).** The variant string selects a bundled profile (which cues are on, their gain). New sounds need a release or OTA update; on/off and levels do not.
- **B2. Remote audio files fetched at runtime.** Swappable without a release, but needs a CDN, caching and offline handling, and a slow fetch makes cues late. Rejected for Phase 1; per-case narration is already remote and stays so.

**Mixing**
- **C1. Priority tiers with a voice limit and ducking rules (chosen).**
- **C2. Fire everything, no rules.** What happens today. Rejected.

## Design

### Layers

```
features -> useSound().play('cue') -> SoundManager -> CueRegistry (cues.ts)
                                         |-> gate (settings, mute, tier, experiment, runtime)
                                         |-> CuePool (preloaded Audio.Sound instances)
                                         |-> Mixer (bus levels, ducking ramps)
                                         |-> Haptics (paired, independent switch)
useAudio (music, narration) -> Mixer (reports start/stop so music can duck)
```

- `src/sound/cues.ts`: the registry, one entry per cue. Fields: `name`, `tier` (`core`, `ambient`, `delight`), `category` (`interface`, `feedback`, `game`, `rewards`), `priority` (`P0` hero, `P1` feedback, `P2` micro), `asset` (a `require`, or `null` while not sourced), `gainDb`, `pool` (instances; default 1, taps 2), `cooldownMs`, `duck` (`{music, narration, ms}` or none), `haptic` (`none`, `selection`, `light`, `medium`, `heavy`, `success`, `warning`, `error`), `fallback` (cue name or `null`), `reducedMotion` (alternate cue name or `null`), `variants` (for delight: assets plus a chance).
- `src/sound/SoundManager.ts`: a plain singleton, not a hook, so timers, push handlers and native callbacks can call it. `useSound()` returns `{play, stop, preload}`. `play` is fire and forget: it returns void synchronously and never throws.
- `src/sound/settings.ts`: the settings model and the pure function `shouldPlay(cue, settings, runtime)`, unit tested.
- `src/sound/mixer.ts`: bus levels and ducking. `src/sound/profiles.ts`: experiment profiles.

### Gate: when a cue actually plays

A cue plays only if all hold: the `sound_layer` variant is `on` (else only the legacy sounds play); not muted; master above 0; its category is on; for the `ambient` tier the Detail switch is on, for `delight` the Surprises switch is on; the asset is not null and has not failed this session; the app is active; the cue is off cooldown; the voice limit allows it. The paired haptic is gated separately by the Haptics switch: mute and category switches never suppress a haptic.

### Mix rules

- Buses: `music`, `narration`, `cues`. Final gain = master x bus level x cue gain, each 0 to 1.
- Priorities: P0 hero (verdicts, rewards, streak 10, lockout, P2P results), P1 feedback (success and error ticks, countdowns), P2 micro (taps, transitions). At most 3 cues at once. A P2 cue is dropped while a P0 cue plays. A P0 cue may cut a P1 or P2 cue. The same cue replays from the start after its cooldown (60 ms for taps).
- Ducking (timed `setVolumeAsync` ramps, 4 steps, because `expo-av` has no mixer): narration playing ducks music to 35% (attack 120 ms, release 400 ms). A P0 cue ducks music to 30% and narration to 50% for the cue length plus 150 ms. P1 and P2 cues duck nothing. Narration is never cut by a cue.
- Sound then voice: on a verdict the sting plays first and the narration starts 400 ms later (today they overlap), and only if that case is still current.
- Timed play (lockout countdown, P2P round): narration does not start during the timed section; music ducks to 25%.
- Rapid taps: pool of 2 per tap cue and a 60 ms cooldown.
- Rate limits: `delight` cues at most one per 90 seconds and five per session; `ui_transition_*` at most one per 250 ms.

### Preloading and performance

- Core tier loads after the first screen is interactive (`InteractionManager.runAfterInteractions`), in order of use; the start screen never waits on it. Decoded set under 1.5 MB.
- Ambient loads after core, and if first used before it is loaded that first use is skipped, not delayed. Delight loads on demand and idle; a cue not loaded within 150 ms of the request is dropped, not played late.
- Instances: `Audio.Sound.createAsync(asset, {shouldPlay: false})`; replay with `setPositionAsync(0)` then `playAsync`. Never unload per play. Unload ambient and delight pools after 5 minutes in background.
- Failure handling: a load or play error marks that cue failed for the session, logs once, sends one rate-limited `sound_load_failed` event per cue per session, tries the fallback chain, then plays the paired haptic only. Nothing awaits audio in a game flow.
- Remove the per-call `console.log` calls on the `useAudio` hot path.

### Lifecycle and system behavior

- One place sets `Audio.setAudioModeAsync` (today two). It applies the silent-mode policy below.
- `AppState` listener: on background, pause music and narration and cut cues; on active, re-apply the audio mode and resume music if it was playing and not muted. This also covers return from a call or Siri.
- The mute button keeps working: it sets the persisted mute flag, honored by all buses.

### Silent mode and audio focus

The owner decided that all app sound is muted when the phone is on silent (Ruling 14). Findings and design:

- **iOS.** The ring switch silences only audio sessions whose category respects it. Today the app sets `playsInSilentModeIOS: true`, which makes `expo-av` use a playback category that ignores the switch. The new default is `playsInSilentModeIOS: false`, which (as I read `expo-av`'s iOS code; verify on a device in Task 6) selects an ambient category: music, narration and cues are all silenced by the ring switch, and haptics are not. The app cannot read the switch, so it cannot show "you are on silent"; the behavior is simply the OS's. Ambient audio mixes with other apps, so with this default the app also stops stopping other apps' audio; `interruptionModeIOS` stays as a setting for the explicit override below. Background playback needs the playback category, so with the default the music does not continue in the background (the AppState rule already pauses it).
- **Explicit overrides (iOS).** (a) A Sound setting, "Play sound when the phone is on silent", default off. On: the session returns to today's playback category for everything. (b) Narration: automatic narration (screen intros, the verdict line) respects silent like everything else. Narration the user starts by tapping (the case summary play button, any "listen" control) switches the session to playback for that line, plays it, and restores the previous category when it ends or is stopped. A tap is explicit intent, so no extra setting is needed. While a tap override is active, music and cues stay gated off in JS, so only the narration is heard. If the line fails, the category is restored and the button shows its existing error state.
- **Android.** Android has no ring switch for media: ringer mode (silent or vibrate) does not mute the media stream, which is what `expo-av` uses, and the media volume at zero is already silent. Reading ringer mode needs `AudioManager.getRingerMode`, which `expo-av` does not expose and which would need a native module (not allowed in Phase 1). Phase 1 therefore: honors the media volume (silent at zero) and Do Not Disturb as the system applies it to media, requests ducking focus (`interruptionModeAndroid` DuckOthers, `shouldDuckAndroid: true`) so calls and other apps are respected, and pauses music when focus is lost. This is an honest gap against the owner's intent; a tiny native module to read ringer mode is listed under Left to the owner.
- **Narration decision.** Narration respects silent. Only an explicit tap overrides it, per line, as above; the global setting overrides everything.
- **Release note.** This changes what existing users hear (a silenced phone now silences the app), so it ships with a one-line release note and the setting is easy to find.

### Settings

A Sound screen reached from the Profile tab (the first settings screen in the app). Controls: Master level; Music (switch and level); Narration (switch and level); Interface, Feedback, Game, Rewards (switches); Detail sounds; Surprises; Haptics; "Play sound when the phone is on silent" (default off); Reset to defaults. Defaults: master 0.8, music 0.5 (today's `songVolumeState`), narration 1, everything on. Stored in `AsyncStorage` under `sound.settings.v1`; Recoil atoms read from it. Every control has an accessibility label and state, sliders move in 10% steps, and changing a control plays its own cue as a preview.

### Experiments

- `sound_layer` (variants `control`, `on`): `control` keeps today's sounds and behaviour, with one owner-approved exception: the silent-switch rule (Ruling 14), which applies to control users too. Exposure is recorded once, when the manager initializes, not per cue.
- `sound_profile` (variants such as `standard`, `subtle`): selects a bundled profile in `src/sound/profiles.ts`, a map of cue name to `{enabled, gainDb}` overrides. `subtle` lowers micro cues by 6 dB and turns delight off. The client carries only a variant string, so profile numbers live in the app: the admin tunes who gets which profile, and new numbers ship over the air.
- Events through `useTrack`: `sound_setting_changed {setting, value}`, `sound_muted`, `sound_unmuted`, `sound_load_failed {cue}`. No per-cue play events. Metrics to compare: retention, cases played, share of users who mute or lower master.
- Kill switch: setting everyone to `control` turns the layer off at the next foreground revalidation.

### Cue catalog

Naming: lowercase snake case, `<area>_<thing>`; areas `ui`, `fb`, `verdict`, `streak`, `lockout`, `credit`, `reward`, `profile`, `p2p`. Haptic abbreviations: sel selection, lt light impact, md medium impact, hv heavy impact, ok success, warn warning, err error.

**Tier 1, core (Phase 1 sourcing and wiring).** Preloaded.

| Cue | Category | Pri | When | Haptic | Notes |
|---|---|---|---|---|---|
| `ui_tap` | interface | P2 | any primary button press | sel | pool 2, 60 ms cooldown |
| `ui_select` | interface | P2 | choosing an option (FOR or AGAINST, category, questionnaire option) | sel | a little brighter than tap |
| `ui_toggle_on`, `ui_toggle_off` | interface | P2 | a switch changes | lt | rising and falling pair |
| `ui_modal_open`, `ui_modal_close` | interface | P2 | overlays and dialogs, including the questionnaire card | none | suppressed while narration plays |
| `ui_back` | interface | P2 | back and dismiss | sel | |
| `fb_success` | feedback | P1 | a save or action succeeded | ok | |
| `fb_error` | feedback | P1 | a save or action failed | err | |
| `fb_warning` | feedback | P1 | a caution (low credits, forfeit) | warn | |
| `verdict_win` | game | P0 | verdict matches the real ruling | ok | existing `correct-chime.mp3` |
| `verdict_loss` | game | P0 | verdict does not match | err | existing `incorrect-chime.mp3` |
| `verdict_gavel` | game | P0 | shake gesture (Gold and admin) | hv | existing `gavel.mp3`, keeps its 333 ms debounce |
| `reward_burst` | rewards | P0 | questionnaire reward with confetti | ok | new, 1.4 s |
| `reward_soft` | rewards | P1 | reward without confetti or with reduce motion | ok | new, 0.6 s |

**Tier 2, ambient detail.** Lazily loaded, gated by the Detail switch.

| Cue | Category | Pri | When | Haptic |
|---|---|---|---|---|
| `ui_transition_in`, `ui_transition_out` | interface | P2 | stack push and pop (not tab switches) | none |
| `ui_tab_switch` | interface | P2 | tab bar press | sel |
| `ui_swipe` | interface | P2 | swipe past a threshold on a card or slideshow | lt |
| `ui_pull_start`, `ui_refresh_done` | interface | P2 | pull to refresh passes its threshold; refresh completes | lt, none |
| `ui_denied` | feedback | P2 | tap on a disabled or locked control | warn |
| `ui_list_open` | interface | P2 | open a row (win/loss list, leaderboard) | sel |
| `ui_page_turn` | interface | P2 | next fact page or slide | none |
| `streak_step_01` to `streak_step_09` | game | P1 | play-all streak grows | sel to md |
| `streak_break` | game | P1 | a streak of 3 or more ends | err |
| `lockout_tick` | game | P1 | last 10 seconds of the lockout | none |
| `profile_win_tag`, `profile_loss_tag` | game | P2 | a win or loss row opens read-only | sel |
| `p2p_count_3`, `p2p_count_2`, `p2p_count_1`, `p2p_go` | game | P1 | head-to-head countdown | lt, lt, lt, md |
| `p2p_timer_tick` | game | P1 | last 5 seconds of a timed round | none |
| `p2p_opponent_answered` | game | P1 | opponent locked an answer | lt |

The streak, lockout, profile and P2P cues are registered in Phase 1 with `asset: null` so features can be wired before sound exists; their tier marks sourcing priority, not feature importance.

**Tier 3, rare delight.** On demand, gated by the Surprises switch.

| Cue | When |
|---|---|
| `ui_tap_alt_1`, `ui_tap_alt_2`, `ui_tap_alt_3` | replace `ui_tap` with a 1 in 25 chance (different timbre, same level) |
| `verdict_win_alt` | replaces `verdict_win` with a 1 in 8 chance (a longer flourish) |
| `profile_milestone` | the 10th, 25th, 50th, 100th win appears on the profile |
| `ui_logo_tap` | tapping the logo on Welcome (a quiet tagline; `logo-tagline.mp3` exists) |
| `welcome_back` | first open after 7 or more days away |

### Feature cue maps

Each lists when, sound, ducking, haptic, reduced-motion and mute behavior, and fallback. In every case mute and a missing asset leave the visuals unchanged, and the haptic still fires if Haptics is on.

**1. Legal-professional questionnaire (PR 27)**
- Question appears (`status` becomes `ready`): `ui_modal_open`, skipped if narration is playing. Option chosen: `ui_select`. Submit: `ui_tap`. "Not now": `ui_modal_close`.
- Save fails (`error`): `fb_error`. Retry: `ui_tap`.
- Reward (`done`) with `kind` `confetti` and reduce motion off: `reward_burst` when the card and confetti mount, success haptic when `reward.haptic` is true; music ducks to 30% for the cue plus 150 ms and narration, if playing, to 50%. Confetti lasts 3 seconds and the cue 1.4 s, so the tail belongs to the visuals. With reduce motion on (card only), or a reward kind other than confetti: `reward_soft`. Kind `none`: `fb_success`. "Done": `ui_modal_close`.
- Reduce motion changes the visuals and the choice of the calmer cue; it does not mute.
- Fallback: `reward_burst` to `reward_soft` to `fb_success` to haptic only. Follow-up after PR 27 merges: `RewardCard` asks the manager for the haptic instead of calling `Haptics` directly, so the Haptics switch applies.

**2. Play-all (streak toward 10, lockout, unlock)**
- Each correct case: `verdict_win`, then `streak_step_NN` at +180 ms (NN is the streak, 1 to 9; a streak of 1 plays `verdict_win` alone). The steps are pre-rendered rising notes of a major scale. Haptic climbs from selection (2 to 4) to light (5 to 8) to medium (9).
- Streak 10 reached: `streak_10_fanfare` (P0, 2.2 s) instead of `verdict_win`; music ducks to 30%; a short announcer line `streak_10_narration` 600 ms later; success haptic then a heavy impact 150 ms later. Fallback: `reward_burst`, then `verdict_win`.
- Miss with a streak of 3 or more: `verdict_loss` then `streak_break` at +250 ms. Miss with less: `verdict_loss` only.
- Lockout shown: `lockout_slam` (P0, 1.1 s), warning haptic, music pauses with a 400 ms fade, then the existing `TIMEOUT` narration at +600 ms. Fallback: `verdict_gavel`, then haptic.
- Lockout countdown: silent until the last 10 seconds, then `lockout_tick` once per second (Detail switch). At zero `lockout_ready` (P1, 0.8 s), success haptic, music resumes with a 400 ms fade. A screen reader hears the remaining time once a minute and then in the last 10 seconds. A backgrounded app makes no sound.
- IAP unlock (credits spent or purchase confirmed by the server): `credit_spend` (P1, 0.5 s), then `lockout_lift` (P0, 1.0 s), music resumes. User cancels the purchase: silent. Purchase fails: `fb_error`. Fallback: `fb_success`.

**3. Wins and losses**
- Verdict reveal: `verdict_win` or `verdict_loss` (existing assets), narration `CORRECT` or `INCORRECT` at +400 ms, music ducked while it plays. A forfeit (timeout) plays `fb_warning`.
- Profile: opening the Wins or Losses list is `ui_tab_switch`; a row opening a read-only case is `ui_list_open` plus `profile_win_tag` or `profile_loss_tag`. A read-only case never plays a verdict cue, since it would sound like a new result. `profile_milestone` (delight) on the 10th, 25th, 50th, 100th win when the profile first renders.
- Reduce motion: unchanged. Fallback: tag to `ui_list_open` to silent.

**4. P2P timed head-to-head (cues only; the feature is not designed)**
- Invite received in the foreground: `p2p_invite` (P0, 1.2 s, distinct from every other cue), warning haptic, music ducks to 40%. In the background the push carries the same sound as a custom notification sound (an `expo-notifications` setting and a native build; iOS limits it to 30 s and a bundled file). Accept `ui_tap`; decline `ui_back`.
- Countdown: `p2p_count_3`, `p2p_count_2`, `p2p_count_1`, `p2p_go` on a one-second beat computed from the server's start time, not from local presses; preloaded on accept. Light haptics on each beat, medium on go. Sync is not promised better than about 100 ms. If an asset fails, haptic beats and the visual countdown continue.
- During the round: no narration; music ducked to 25%; `p2p_timer_tick` in the last 5 seconds (Detail switch); time up `p2p_timeup` (P0, 0.9 s), warning haptic.
- Opponent answered: `p2p_opponent_answered`, always with a visible indicator. It never reveals whether the opponent was right; results show only when both finish.
- Result: `p2p_win` (P0, 2.0 s, bigger than `verdict_win`), `p2p_lose` (1.4 s, gracious, not mocking), `p2p_draw` (1.2 s, neutral). Success, error and warning haptics. Fallback: `verdict_win`, `verdict_loss`, `fb_warning`.
- Opponent leaves: `fb_warning`. Game state never waits on a cue.

**5. Crowdfunding confirmation.** Not relevant to the app: the campaign and checkout are on the web storefront and the crowdfunding design lists mobile surfaces as a non-goal. No cue now (Ruling 18).

### Cues to be sourced or composed, with a brief

House vibe: a warm, slightly reverberant courtroom: wood, brass and felt, a deep announcer, a gavel, small bright chimes. Nothing cartoonish or 8-bit, nothing harsh above 8 kHz on micro cues. Lengths are maximums. "Existing" means the file is already in the repo and only needs registering.

| Cue | Brief | Max length |
|---|---|---|
| `verdict_win`, `verdict_loss`, `verdict_gavel` | existing assets; check their level against the new targets | existing |
| `ui_tap` | soft wood or felt tick, dry, no tail | 90 ms |
| `ui_select` | same family, a little brighter, a tiny upward pitch | 110 ms |
| `ui_toggle_on` / `ui_toggle_off` | two-part click, a rising and a falling mate of one family | 120 ms |
| `ui_modal_open` / `ui_modal_close` | soft paper or curtain swish with a faint low note, rising then falling | 250 ms |
| `ui_back` | tap family, slightly lower | 100 ms |
| `fb_success` | small two-note bright chime, glass or brass | 350 ms |
| `fb_error` | low muted knock, no buzz | 300 ms |
| `fb_warning` | two short mid taps | 300 ms |
| `reward_burst` | celebratory brass flourish with a glitter tail, in the key of the existing chime | 1.4 s |
| `reward_soft` | one warm chime with a short bloom | 600 ms |
| `ui_transition_in` / `_out` | very light whoosh, wood on felt, mirror pair | 200 ms |
| `ui_tab_switch` | tap family with a tiny pitch ladder per tab (optional) | 100 ms |
| `ui_swipe` | airy short swish | 160 ms |
| `ui_pull_start` / `ui_refresh_done` | low elastic stretch; bright settle | 200 / 300 ms |
| `ui_denied` | dull double tick | 160 ms |
| `ui_list_open`, `ui_page_turn` | paper slide, page turn | 150, 220 ms |
| `streak_step_01..09` | one bell or mallet note per step climbing a major scale, last note longer, same instrument as `verdict_win` | 450 ms each |
| `streak_break` | descending muted two notes | 500 ms |
| `streak_10_fanfare` | full brass fanfare with a gavel hit on the last beat | 2.2 s |
| `streak_10_narration` | one announcer line in the SoX announcer voice (text is the owner's) | 3 s |
| `lockout_slam` | heavy gavel, a closing door, low reverb tail | 1.1 s |
| `lockout_tick` | quiet clock tick | 120 ms |
| `lockout_ready` | bright rising two notes | 800 ms |
| `credit_spend` | coin drop, felt, short | 500 ms |
| `lockout_lift` | gavel lift and rising shimmer | 1.0 s |
| `profile_win_tag` / `_loss_tag` | tiny bell up; tiny knock down | 150 ms |
| `p2p_invite` | distinctive two-phrase call, not a phone ringtone, attention-getting but friendly | 1.2 s |
| `p2p_count_3/2/1`, `p2p_go` | three equal mallet beats at one pitch, then a higher open beat with a gavel hit | 200 ms, 400 ms |
| `p2p_timer_tick` | quiet tick, pitch rising across up to 5 renders | 120 ms |
| `p2p_timeup` | short buzzer, wood block not electronic | 900 ms |
| `p2p_opponent_answered` | tiny soft pop | 150 ms |
| `p2p_win` / `p2p_lose` / `p2p_draw` | bigger fanfare; low descending notes with warmth; two level notes | 2.0, 1.4, 1.2 s |
| `ui_tap_alt_1..3` | other materials, same level (marimba, bell, glass) | 100 ms |
| `verdict_win_alt` | a longer flourish of the win chime | 1.2 s |
| `profile_milestone` | warm small fanfare | 1.0 s |
| `welcome_back` | short friendly phrase on the music key | 1.2 s |

### Format, size and loudness

- Cues of 0.6 s or less: WAV, PCM 16-bit, mono, 44.1 kHz (no encoder delay, no decode work). Longer cues: M4A, AAC-LC, mono, 96 kbps, 44.1 kHz. Music and narration keep their current formats.
- Budget: no cue over 150 KB, hero cues up to 250 KB; all new cues together under 1.5 MB; the core tier under 400 KB. A script in the plan checks this.
- Loudness: first measure the existing chimes, gavel and narration with `ffmpeg loudnorm` to set the baseline. Starting targets: hero cues -16 LUFS integrated, true peak below -1.5 dBTP; feedback and `reward_soft` -20 LUFS; micro cues (too short for LUFS to be reliable) peak -14 dBFS and RMS about -30 dBFS, so a tap sits about 10 dB under a verdict. Narration stays the loudest thing in the app. Adjust after listening on the phone speaker, wired and Bluetooth headphones.
- Every file gets a 3 ms fade in, a 10 ms fade out, and no DC offset.

### Sourcing, mapping and licensing

The owner has sound libraries I cannot see, so none of this assumes a folder.

1. **Source folder.** The owner points the ingest script at a library root with one sub-folder per pack. Nothing from the library enters the repo except the edited cue files.
2. **Naming.** Files in `src/assets/sound/cues/` are named exactly like the registry: `ui_tap.wav`, `reward_burst.m4a`; variants use `_alt_N`. Raw originals never enter the repo.
3. **Mapping.** `src/assets/sound/mapping.csv`, one row per cue: `cue_name, pack, source_file, trim_start_ms, trim_end_ms, gain_db, fade_in_ms, fade_out_ms, pitch_semitones, notes`. `scripts/sound/ingest.sh` (`ffmpeg` and `sox`, the tools already behind `process_audio.sh`) reads it, trims, applies gain and pitch, normalizes to the cue's priority target, converts to the format rule, writes the file and prints size and measured loudness. Swapping a pack is editing `pack` and `source_file` and rerunning; the registry does not change.
4. **Provenance.** `src/assets/sound/SOURCES.csv`, one row per shipped file: `cue_name, file, source_type, source_ref, pack, pack_vendor, pack_file, licence_name, licence_url, licence_status, licence_note, proof_of_purchase_or_id, edited, treatment, generation_params_hash, date_added, signed_off_by, signed_off_date`. `source_ref` is the voice-actor take ID, the ElevenLabs voice ID and generation ID, or the pack path. The check script fails if a shipped file has no row or no sign-off.
5. **Pack survey and per-source notes**: see Source catalog below; they set which packs may be used at all.
6. **Licensing sign-off checklist** (per pack, before its first file ships):
   - Allows commercial use in a mobile app with in-app purchases, on the App Store and Google Play.
   - Allows editing (trim, pitch, effects) and bundling the edited file in the binary.
   - Allows use of a sample on its own as an app sound effect (some production-music licences allow samples only inside a new musical work).
   - Term: still valid after a subscription lapses, or the term is recorded.
   - Attribution requirements are recorded; if any, they go on the legal links screen.
   - The licensee is the right entity, and forks (Beeper and others) are covered or the sound is marked AllRise-only.
   - A copy of the licence or receipt is stored with the owner's records and its identifier is in `SOURCES.csv`.
   - No identifiable voice, person or trademarked jingle is audible in the sample.
7. **Gate.** No cue file ships without a signed-off `SOURCES.csv` row whose `licence_status` is `cleared` or `not_needed`. Until sourced, a cue's asset is `null` and the cue is a no-op plus its haptic.

### Source catalog (read-only survey, 2026-12-09)

Method: I listed folders and read licence text. I opened no audio, copied, moved, converted or exported nothing, and wrote nothing under `~/Music`. Sizes and counts are from `du` and `find`.

**Ableton Factory Packs** (`~/Music/Ableton/Factory Packs`; each `Ableton Folder Info/Properties.cfg` names the vendor as Ableton). Each pack has Drums (kit racks), Effect Racks, Lessons, MIDI Clips, Samples (loops and one-shots) and Sounds (instrument presets). The `.adg` files are Live device racks, not audio; the audio is the `.aif` and `.wav` one-shots and loops under `Samples`.

| Pack | Size, files | Content that could supply cues |
|---|---|---|
| Chop and Swing | 989 MB, 1282 audio files | Sounds: Brass, Mallets, Booms, Piano & Keys; one-shots: Stabs, Drums, Vox. Good for brass stings (`reward_burst`, `streak_10_fanfare`, `p2p_win`), mallet and bell notes (`streak_step_*`, `p2p_count_*`), booms for `lockout_slam`. |
| Drive and Glow | 959 MB, 1996 audio files | Sounds: Effects (racks named Metal Delay, Oblivion Riser, Power Up, Swish Descend Pulse), Mallets, Percussive, Voices; one-shots: Synth, Voice. Good for risers and swishes (`ui_transition_*`, `ui_swipe`, `lockout_lift`), tonal ticks. Voices are vocal textures: not used for announcer lines, and any identifiable voice fails the checklist. |
| Skitter and Step | 819 MB, 3010 audio files | One-shots: Bell, Clap, Conga, Cymbal, FX (for example Pitch Slide, Take Off FX, Riser Ambient Chord), Bongo; Sounds: Effects, Pads, Percussive. Good for ticks and clicks (`ui_tap`, `ui_toggle_*`, `lockout_tick`), bells, short risers. Electronic and glitchy in character, so each needs warmth added to match the courtroom vibe. |

- `~/Music/Ableton/User Library`: user presets, clips and grooves; its `Samples` folder holds no files. Nothing to catalog.
- `~/Music/Audio Music Apps/Alchemy Samples` and `Sampler Instruments`: both folders are empty. The Alchemy and sampler content the owner bought is therefore not in `~/Music`; its location is unknown. The same folder holds only loop-browser databases and tag files.
- `/Library/Audio/Apple Loops/Apple` exists (Apple's loop library) but I did not read its licence; not catalogued.
- `Splice.app` is installed. I found no downloaded Splice sample folder in the home directory (no `~/Splice`), so there is nothing to catalog; Splice's licence was not read.
- **Licence text.** No pack folder contains a licence, EULA or readme beyond lesson text (I searched `.txt`, `.pdf`, `.rtf`, `.html`). The governing text is the End User License Agreement in `Ableton Live 10 Suite.app/Contents/LegalAndDocs/Legal/Licensing Information.pdf` (Ableton Live 10, April 2019, section A). Its definition of "Live" includes "presets, sound samples, musical examples ... supplied by Ableton with the Software". I did not establish whether a pack bought separately from Live 10 falls under this same text, or under a newer EULA from Ableton's website; that is unclear and needs the owner or Ableton.
- **The clause relied on** (section 5.c): "You may not reformat, mix, filter, re-synthesize or otherwise alter the presets, sound samples and musical examples contained to the Software for use in any kind of commercial sampling product/package or software without the express written consent of Ableton. You may however use the presets, sound samples or musical examples contained in the Software to create your own original musical compositions, provided that additional material is added, and the respective presets, sound samples and musical examples will be significantly transformed."
- **Reading.** The licence gives a right to use the samples in your own original compositions if you add material and significantly transform them. It does not say sounds may be embedded in a distributed app as standalone effects, and "software" in the first sentence arguably covers an app. A UI tick made by trimming a one-shot would not be "significantly transformed". Safe use is raw material for designed sounds: layer several sources plus synthesis, transform them, so each shipped cue is an original composition. Per pack, then: **Chop and Swing, Drive and Glow, Skitter and Step: usable only as transformed, layered raw material; embedding a lightly edited one-shot is not covered and is marked as needing the owner.** Because the clause is ambiguous for app sound effects, the cheap safe step is a written confirmation from Ableton; that is Ruling 23.

**Other sources (owner-confirmed, pending location).**
- **RCP tones.** The owner's bank of tones, said to be in an S3 bucket in an instincts or aaronsmulktis AWS account, with abstract file names. The owner's search of `smokey-admin`, `aaronsmulktis-public`, `instinct-dna`, `instincts-cold-storage` and the AllRise buckets with one IAM user found only narration MP3s and images, so the bank is probably in a bucket that user cannot list. I did not touch AWS. Licence status: `pending` (the owner owns the tones; the manifest records that as `original` once the bucket and the proof of authorship are known). Because the names are abstract, the first step after access is a listening sheet that maps each file to the cue it could serve.
- **Samples From Mars.** The owner bought it. I looked in `~/Music` and `~/Downloads` (and searched the home folder to four levels for `*mars*`, `*splice*`, `*rcp*`) and found no such pack and no licence file. Licence status: `pending` until the folder and licence text are found.

### Announcer lines

The cue catalog works with any source: a cue name maps to a file, and the manifest says where the file came from, so a human line and an ElevenLabs line are interchangeable for the same cue. I have not heard the existing nine lines (`correct-narration`, `incorrect-narration`, `welcome`, `profile`, `case-browser`, `upgrade`, `timeout`, `logo-effected`, `logo-tagline`), so Ruling 27 keeps them until a voice is chosen. The draft text below is mine and the owner edits it (Left to the owner).

| Cue | Draft line | Context | Emotion | Max length |
|---|---|---|---|---|
| `streak_10_narration` | "Ten in a row. The court is impressed." | streak of 10 in play-all | proud, measured, warm | 3 s |
| `lockout_narration` | "The court is in recess." | lockout begins (optional, after the existing timeout line) | calm, final | 2.5 s |
| `lockout_ready_narration` | "The court is back in session." | lockout ends or is lifted | brisk, welcoming | 2.5 s |
| `p2p_invite_narration` | "You have been challenged." | head-to-head invite arrives | intrigued, a little dramatic | 2.5 s |
| `p2p_go_narration` | "Begin." | after the countdown tones | crisp, clear | 1 s |
| `p2p_win_narration` | "The ruling goes to you." | head-to-head win | triumphant but dignified | 3 s |
| `p2p_lose_narration` | "The ruling goes to your opponent." | head-to-head loss | gracious, not mocking | 3 s |
| `p2p_draw_narration` | "The court finds it a draw." | head-to-head draw | even, amused | 3 s |
| `profile_milestone_10`, `_25`, `_50`, `_100` | "Ten rulings in your favor." and the same with 25, 50, 100 | milestone wins | warm pride, rising with the number | 3 s each |
| `welcome_back_narration` | "Welcome back to the court." | first open after 7 or more days | friendly | 2.5 s |
| `reward_thanks_narration` | "The court thanks you." | questionnaire reward (optional) | sincere, light | 2 s |

**A. Human voice-actor brief**

- **Project.** AllRise, a courtroom game where players judge real cases. The voice is a calm, authoritative court announcer: warm, a little theatrical, never mocking, never salesy. The house treatment (pitch, reverb, EQ) is added later by us, so deliver the voice dry.
- **Lines.** The table above, one file per row, plus every milestone number. Read each line cold, then with the stated emotion. Give 3 takes per line, a neutral take and a brighter one, and 1 pickup of the last word for each line over 2 seconds (to allow a trimmed ending). Keep names of cases or people out of the takes.
- **Length.** The limits in the table are maximums including natural tail; shorter is fine.
- **File spec.** WAV, 48 kHz, 24-bit, mono, recorded dry in a treated room, no processing, no noise reduction, no compression, peaks below -6 dBFS, room tone of at least 5 seconds as a separate file. Head silence 100 to 300 ms, a clear tail of at least 300 ms. File names: `<cue>_t<take>.wav`, pickups `<cue>_pu<n>.wav`.
- **Delivery.** A shared folder link or the platform's delivery, with a sheet naming each file's cue and the chosen take. One round of revisions included, up to 10 percent of lines.
- **Usage rights and buyout checklist** (the contract must say):
  - Work for hire or an assignment of copyright in the recordings, worldwide, perpetual.
  - Use in the AllRise app, the stores' listings, marketing, trailers and social media, on all platforms, current and future (including forks such as Beeper if wanted, stated explicitly).
  - Right to edit, process, pitch-shift, reverb, cut, and combine with music and effects.
  - No future per-use fees, and no royalty on in-app purchases.
  - Explicit statement on AI: the owner may not train or clone a voice from the recordings unless the contract allows it; if the owner wants that right it is a separate paid clause, otherwise it is prohibited both ways (the actor's voice is not cloned without consent).
  - The actor's name credit, if any; confidentiality; the actor's confirmation that the voice and the text are theirs to deliver.
  - Union status and any rate-card minimums, stated.
  - Payment terms and the take count and revisions above.

**B. ElevenLabs path**

- **Rule.** An original designed voice only. No clone of a real person, and no prompt that names or describes a specific real person or a recognizable soundalike (a famous judge, announcer, narrator or actor). Reasons: right of publicity and false endorsement risk in the US and elsewhere, and ElevenLabs' terms and prohibited-use policy, which as I understand them require consent for voice clones and forbid impersonation. I did not fetch their current terms, so this is flagged for the owner to verify. Recommended: ElevenLabs Voice Design (a voice made from a text description), or a voice from the licensed Voice Library whose terms permit commercial use and whose rights holder has consented. Record the plan tier, because commercial use depends on the paid plan; verify the current terms before the first line ships.
- **Voice-design prompt (original).** "A mature male or female voice, neutral accent, calm and authoritative, like a respected court announcer in a fictional courtroom drama. Deep, warm chest resonance, measured pace, clear consonants, slight formal gravitas, a touch of dry warmth, never harsh or sales-like. Recorded close and dry, no room." Do not add an accent, nationality or profession tied to a real person. Generate several candidates, keep the owner's pick, and store its voice ID.
- **Generation settings.** The current top-quality speech model (record its model ID in the manifest); stability mid (about 0.5), style low to moderate, speaker boost on; a fixed seed per line; the highest-quality output format available (PCM or WAV, not a low-bitrate MP3); 4 takes per line. Pace comes from the text (commas, ellipses, and the model's pause tags where supported), not from post speed changes.
- **Script format.** `src/assets/sound/voice/lines.yml`, one entry per line: `id`, `cue`, `text`, `emotion`, `max_ms`, `pronunciation` (spelled out for numbers and names), `source_preference` (human, elevenlabs, either), `status`. Generation scripts read it and write takes as `<cue>_t<n>.wav` plus a JSON sidecar with the voice ID, model ID, settings, seed, prompt text and a hash, which go into `generation_params_hash` in the manifest.
- **Review gate.** The owner listens to every take on phone speaker and headphones; rejects any take that sounds like a specific person, mispronounces, clips, breathes oddly or exceeds `max_ms`; picks one; marks it in `lines.yml`; then the file goes through the ingest script. No take ships without the owner's mark and a manifest row with `licence_status` set.
- **Matching the human path.** Same dry master spec (48 kHz, 24-bit mono WAV), same house treatment `house_v1`, same loudness target (-16 LUFS integrated, true peak below -1.5 dBTP, measured after treatment), same head and tail silence rules (trim to 30 ms head and 150 ms tail), same final format (M4A AAC mono 96 kbps, since lines exceed 0.6 s). A line can be swapped between sources by changing `source_type` and the file, with no code change.

### Accessibility

- Sound never carries information alone: every cue has a visual or haptic twin (verdict dialog, countdown numbers, opponent-answered indicator, error text).
- Reduce motion changes visuals and selects the calmer `reward_soft`; it does not mute sound.
- Haptics have their own switch. Android haptics are added (today none).
- No cue longer than 3 seconds except music and narration, no rhythmic flashing or strobing audio, nothing louder than the verdict level.
- Screen-reader countdown announcements are per minute and then the last 10 seconds, never each tick.
- Cues are short and quiet so VoiceOver and TalkBack speech stays intelligible. Pausing narration while a screen reader speaks is not attempted in Phase 1 (Left to the builder).
- The Sound screen is usable with a screen reader; controls have labels and state.

## Rulings (the owner delegated these)

1. Engine: keep `expo-av`; a JS `SoundManager` with a pool and mixer. A native module is a later option if tests show cue latency over 80 ms on a mid-range Android phone.
2. Cue API: `play('cue_name')` through `useSound()` or the singleton; fire and forget; never throws; never awaited by game logic.
3. Cue assets are bundled; the experiment variant picks a bundled profile; no remote audio files for cues.
4. Tiers: core (when the layer is on), ambient detail (Detail switch), rare delight (Surprises switch). Categories: interface, feedback, game, rewards. A cue needs its category and its tier's switch on.
5. Settings: master level (default 0.8), music, narration, four category switches, Detail, Surprises, Haptics, stored in `AsyncStorage`; the Sound screen lives under Profile.
6. Mute is persisted per install (today it resets on every login). Guest screens keep their own button but read the same flag.
7. Mix: P0, P1, P2; 3 voices; music to 35% under narration; P0 ducks music to 30% and narration to 50%.
8. Verdict order: sting first, narration 400 ms later. This changes today's behavior, so it is behind `sound_layer`.
9. Existing assets are renamed in the registry, not on disk: `verdict_win` is `correct-chime.mp3`, `verdict_loss` is `incorrect-chime.mp3`, `verdict_gavel` is `gavel.mp3`. The unreferenced `.wav` files and unused tracks stay in place and are flagged for the owner to delete.
10. Streak steps are nine pre-rendered files, not runtime pitch shifting (rate changes are unreliable across Android versions).
11. No per-second sound during the lockout countdown; ticks only in the last 10 seconds and only with Detail on.
12. The P2P countdown follows the server's start time, never local taps; game state never waits on a cue.
13. Formats and budget as above (WAV for 0.6 s or less, AAC M4A longer; 1.5 MB total).
14. Silent switch (owner decision): all app sound, narration included, is muted when the phone is on silent. iOS uses the ring-switch-respecting session (`playsInSilentModeIOS: false`); a tapped narration line overrides per line; a Sound setting overrides globally. Android honors media volume and audio focus; reading ringer mode needs a native module and is deferred. Applies to all users, not only `sound_layer` `on`.
15. The questionnaire reward plays `reward_burst` with confetti and `reward_soft` without it (including reduce motion); the haptic goes through the manager after PR 27 merges.
16. Experiments: `sound_layer` (control, on) and `sound_profile` (standard, subtle). Exposure at init. Events limited to settings changes, mute changes and load failures.
17. Sourcing: cues are mapped from the owner's libraries through `mapping.csv` and the ingest script; no file ships without a signed-off `SOURCES.csv` row.
18. Crowdfunding: no cue in the app. The web storefront gets no autoplay audio; an in-app confirmation, if added later, reuses `reward_soft`.
19. Android haptics are added; the Haptics switch controls both platforms.
20. Release path: Phase 1 is JS and assets only. The custom push sound for `p2p_invite` needs a native build and belongs to the P2P work.
21. Micro-interaction sounds across the app are wired in shared components (`Buttons`, `Inputs`, the navigation container, modal wrappers), not screen by screen.
22. Source catalog (owner decision): the owner bought and authorizes use of the Ableton packs and the sampler content under `~/Music`; the survey below is read-only and no file was copied, converted or exported. Samples From Mars and the RCP tones are owner-confirmed sources pending location.
23. Pack content ships only after it is layered with added material and significantly transformed (the Ableton clause relied on below), or after Ableton's written confirmation; a trimmed one-shot does not ship from a pack.
24. Announcer lines have two interchangeable sources (a human voice actor, or an ElevenLabs original designed voice). Either may fill any line; the choice is per line and recorded in the manifest. No cloned or soundalike voice.
25. Both voice paths deliver the same file spec and loudness (-16 LUFS integrated, -1.5 dBTP), and get the same house treatment (the SoX chain in `process_audio.sh`, versioned `house_v1`), so they swap cue for cue.
26. The manifest (`SOURCES.csv`) records `source_type` (human, elevenlabs, pack, original, composed), the source reference, and `licence_status` (cleared, pending, blocked, not_needed). Only `cleared` or `not_needed` ships.
27. The existing nine narration lines stay as they are until the owner picks a final announcer; if the voice changes, they are re-recorded from the same line list so the app has one voice.
28. Manifest API location (owner delegated): the read-only manifest lives in allrise-api (`GET /api/v1/sound/manifest`, public, ETag), not case-mgmt. Reason from the wiring: the app only talks to allrise-api (`API_URL`, JWT) and the Spree admin (`SPREE_URL`, experiments); case-mgmt is a session-login admin UI the app never calls, so serving the app from it would add a new origin, env var and public surface. Both services share one Postgres database and migrations are managed in case-mgmt, so allrise-api reads the sound tables read-only. The file management (S3 upload, cues, packs, versions, licence records, activation) is in case-mgmt.
29. Remote cues (owner decision, supersedes Ruling 3 and rejected option B2 for cues): packs of cue files are managed in case-mgmt and delivered through the manifest. The app caches the manifest (ETag), verifies each file's SHA-256 and size before use, and falls back per cue to the bundled placeholder, then to nothing plus the haptic. Per-cue source order: verified remote file, bundled file, null.
30. Rollout: a pack is rolled out to all users or to one experiment variant (`experiment` key and `variant` string, recorded in case-mgmt; experiments themselves stay in the Spree admin). The manifest is public and not personalised; the client picks the first experiment pack whose variant matches `getVariant(key)`, else the all pack. Staging-channel packs are visible only in development builds.
31. Placeholders and the release check (owner decision): until the owner supplies real files the bundled cues are the three existing files plus tiny sine tones synthesized by `scripts/sound/make_placeholders.sh`; nothing from `~/Music` entered any repo or S3. Every placeholder carries `licence_status: placeholder` (SOURCES.csv and the case-mgmt asset record). Activating a production-channel pack is blocked in case-mgmt while any mapped asset is `placeholder`, `unresolved`, `pending` or `blocked`, unless an admin enters an override reason (stored with the admin). `scripts/sound/check.sh --production` applies the same rule to the app bundle.
32. Android ringer module (owner decision, supersedes the Ruling 14 deferral and the no-native-module constraint for this one module): a small Java module `AllRiseRinger` (getRingerMode plus a ringerModeChanged event). It was written without being built or run and is flagged unverified. The JS side treats a missing module as unknown and falls back to media volume and audio focus. Android silent or vibrate mutes everything, like the iOS switch, with the same overrides.
33. Silent behaviour (Ruling 14 in practice): the iOS default is `playsInSilentModeIOS: false` with MixWithOthers, which expo-av 12.0.4 maps to the Ambient category (read from its source, not heard on a device). expo-av rejects false combined with staysActiveInBackground or DuckOthers, so those are off. The app has no `UIBackgroundModes`, so music never continued in the background; the AppState pause matches that. A tap-started narration line (the case summary button) switches to playback for that line only, with music and cues held off.
34. Loudness targets come from the measured baseline, not the spec's starting numbers: existing narration sits at -19 to -24 LUFS, so hero cues are -22 LUFS, feedback -26 LUFS, micro peak -16 dBFS, and narration stays the loudest thing. The existing win chime (-34 LUFS) and loss chime (-29 LUFS) are quiet and the gavel peaks over 0 dBTP; they are registered unchanged.
35. Level semantics: music and narration bus levels are relative to the defaults (master 0.8, music 0.5, narration 1), so a user on the defaults hears today's loudness and the sliders scale it. With the layer on, the narrator honours its `volume` prop (it no longer forces 1).
36. House voice treatment `house_v1` is the `process_audio.sh` chain without `bend` and `filter` (this SoX rejects both) and without `speed 0.3` (it would stretch a 3 s line to 10 s). The owner should confirm by ear. Announcer lines: the pipeline exists and nothing was generated or recorded; ElevenLabs was not called and its script refuses to run without explicit owner approval and a key in the environment.
37. Experiments (`sound_layer`, `sound_profile`, and the pack experiment key) were not created in the Spree admin by this work; the keys and variants are recorded in the PR for the owner. Variants are read at start, when assignments load and at each foreground.

## Rollout

1. Phase 1 (the plan): registry, manager, settings and Sound screen, lifecycle fixes, experiments, migrate the verdict and gavel sounds, wire the core tier in shared components and the questionnaire reward, sourcing pipeline. `sound_layer` ships at 0 percent `on`, then 10, 50, 100 as device tests and early numbers pass.
2. Phase 2: ambient tier (transitions, swipes, pull to refresh), win/loss list cues, play-all cues when play-all is built.
3. Phase 3: delight tier; P2P cues when that feature is designed; the P2P invite push sound.
4. Success reads: retention, cases played, share who mute or lower master, `on` against `control`. Guardrail: if the mute rate rises more than 3 points absolute, move everyone to the `subtle` profile.

## Left to the owner

- **Pack licence.** The Ableton licence allows samples in your own original compositions if material is added and the samples are significantly transformed; it does not clearly allow lightly edited one-shots as app sounds. Decide whether to ask Ableton for written confirmation or to commit to layered, transformed sound design only (Ruling 23).
- **Where the rest of the library is.** The `Alchemy Samples` and `Sampler Instruments` folders are empty; the Samples From Mars folder and licence were not found; the RCP tones bucket is not listable with the IAM user used. Point me at the folders or an account that can list the bucket.
- **Who signs off licences** (`SOURCES.csv`).
- **Android ringer mode.** Whether to add a small native module so Android also mutes on silent or vibrate (Phase 1 cannot).
- **Voice.** The final line text, and human actor, ElevenLabs Voice Design, or a mix; the owner or a lawyer should check ElevenLabs' current commercial and voice terms before the first line ships.
- **Existing narration.** Whether the nine existing lines are re-recorded if the voice changes (Ruling 27).
- Whether new users get the layer on by default (the ruling) or an invitation to turn it on.

## Left to the builder

- Check `UIBackgroundModes` in the native iOS project to learn whether music continues in the background, and make the AppState behavior match.
- Measure the loudness of the existing assets before fixing the final targets.
- Measure cue latency on one mid-range Android phone and one older iPhone.
- Decide after device testing whether to pause narration while a screen reader speaks.
- Delete or archive the unreferenced music and `.wav` files once the owner agrees.
- Update the Audio System section of the AllRise-Bare `CLAUDE.md` (it describes a different SDK and API).
