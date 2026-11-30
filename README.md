# MyBlock

An iPhone app for practicing race-like block starts alone: it calls "On your marks" and "Set",
fires the gun after a random hold, records the start, and grades the set position and block
clearance from the video.

Native SwiftUI app. Pose detection uses Apple Vision on the device, so no internet is needed.

## Run it on an iPhone

1. Open `MyBlock.xcodeproj` in Xcode (16 or newer).
2. Select the **MyBlock** target → **Signing & Capabilities** → choose your Apple ID as the **Team**.
   If Xcode says the bundle ID is taken, change `com.wthoman.myblock` to something unique.
3. On the iPhone turn on **Settings → Privacy & Security → Developer Mode**, then plug it in.
4. Pick the phone as the run destination and press **Run (⌘R)**.
   The first time, trust your Apple ID on the phone under **Settings → General → VPN & Device Management**.

With a free Apple ID the install expires after 7 days; run it again from Xcode to renew.
For TestFlight (paid Apple Developer account): **Product → Archive**, then **Distribute App**.

The Simulator shows every screen, but recording needs a real camera and pose analysis needs a real
device (Vision's body-pose request doesn't run in the Simulator).

## How a rep works

Train tab → **Record a start** → (first time only: a 4-step walkthrough) → camera screen → tap your blocks
on the preview (optional, keeps tracking on you) → **Start** → a 7 s walk-up countdown (a tick to begin,
ticks in the last 5 s, then a tone) → marks tone (two rising notes) → set tone (one note) → random hold
(default 1.8–2.8 s after the set tone) → gun → records 3 s more → completion chime → the feedback screen
opens and runs the form check itself. Watching the video and adjusting the checked frames is optional,
from the feedback screen. MyBlock uses no voice: every cue is a tone.

If the camera fails or a call/backgrounding interrupts before the gun, MyBlock stops and plays three falling
notes. A start whose gun already fired is kept if the file can be finished.

Saved settings from before version 2 that were still on the old 15 s get-ready default move to 7 s;
a time the athlete chose is kept.

**Sample start**: Settings → Try it out → Add a sample start (or "Or see a sample start" on the empty
Starts page) adds a ready-made start with feedback, from a short bundled clip
(`Resources/Sample/sample-start.mp4`, `Models/SampleStart.swift`). It's tagged "Sample" and doesn't count
toward the weekly goal, streak or best.

### Tracking the right person

When several people are in the frame, `SubjectPicker` (`Analysis/FrameAnalyzer.swift`) picks the athlete:
the person at the tapped blocks if the athlete tapped them, otherwise the largest well-seen person (the
athlete is 3–5 m from the phone; people passing behind are smaller). The clearance frame follows the
person found in the set frame.

`StartSequence` is the only thing that drives the start: one task, one phase, scheduled against one
host clock. The gun is scheduled ahead on the audio device. Its time in the video is an estimate:
(scheduled time + reported output latency) − (recording start callback). That's ±0.05 s on the
speaker, ±0.25 s on Bluetooth, and is stored and shown as such. The video has no audio track.

## Where things are

| Path | What it does |
| --- | --- |
| `MyBlock/MyBlockApp.swift` | App entry, walkthrough before the first rep, screen flow: home → session → feedback (→ optional video) |
| `MyBlock/Session/StartSequence.swift` | Start state machine: countdown, commands, hold, gun, auto-stop, cancel/abort, repeated reps |
| `MyBlock/Session/CuePlayer.swift` | Audio cues (tones), scheduled playback, fallbacks, sound test |
| `MyBlock/Models/Rep.swift`, `RepStore.swift` | Saved reps (video, thumbnail, rep.json) and settings persistence |
| `MyBlock/Screens/` | Home tabs (`TrainView`, `RepsView`), session, review, results (feedback), settings, block setup, onboarding/setup guide, `CameraController` |
| `MyBlock/UI/Theme.swift`, `MyBlock/UI/Components.swift` | Colors, Dynamic Type styles, spacing, buttons, header band, cards |
| `MyBlock/UI/DataViz.swift`, `MyBlock/Analysis/StartProgress.swift` | Range bars, breakdown bar, progress chart (Swift Charts); trend, first-vs-latest and then-vs-now maths |
| `MyBlock/UI/TrainArt.swift`, `Illustrations.swift` | Stadium backdrop, hero photo, record button, wordmark; top-down track diagrams |
| `MyBlock/Analysis/Scoring.swift` | Guide angle ranges, cue text and sources. Tune here. |
| `MyBlock/Analysis/Analysis.swift`, `Coaching.swift` | Joint-angle math, grading, main cue, plain next step per score, "unable to assess" summaries |
| `MyBlock/Analysis/RepAnalysis.swift` | Runs the form check on a saved rep (frame times, subject hints); shared by feedback and video screens |
| `MyBlock/Analysis/FrameAnalyzer.swift` | Frame extraction, Apple Vision pose detection, picking the athlete among several people |
| `MyBlock/Resources/Audio/` | Cue sounds (see below). Replace a file to change it. |
| `MyBlockTests/` | Unit tests: sequence timing/cancellation, persistence, settings, coaching |

New files placed inside `MyBlock/` or `MyBlockTests/` are picked up by Xcode automatically.
Run tests with ⌘U, or `xcodebuild test -scheme MyBlock -destination 'platform=iOS Simulator,name=iPhone 17'`.

## Design

Night-stadium athletic look, colors sampled from the design mockup: navy ink and grounds (#061631),
header navy (#1F3C6B), track orange (#E66737) for the primary action and highlights, and a soft blue
(#5B8DC9) as the second data color (orange = set position, blue = block
clearance, everywhere). Light grey pages hold white rounded cards; buttons are pills; small
tracked uppercase labels sit above content (`Theme.swift`, `Components.swift`).

Home is two tabs, laid out from the design mockup; swipe anywhere on the page to move between them.
Each recorded attempt is called a **start** (as in "block starts"); the code still calls it `Rep`.

- **Train**: the weekly-goal ring (sessions this week against the goal in Settings; until the first
  session of the week it only states the goal), **Focus for your next start** (the cue from the latest
  checked start, tapping it opens that feedback), "Own the track." over a real athlete photo, then the
  last set score, the big round **Record a start** button and Import.
- **Starts**: starts this week, best set position and day streak; **Your progress** (first 3 starts vs
  latest 3 as "44% → 100%" per part, then a chart of every start, earliest left, with a 3-start trend line;
  tap to read one start); **Then vs now** (each measurement's early vs recent average on its recommended
  range, most improved first); then every start grouped by session. Sample starts are left out.
- **Feedback**: the one cue for the next start, then Set position and Block clearance as two stacked
  sections (no tabs). Each has its score, a good/close/needs-work breakdown bar, the frame, its next step,
  and every measurement on a range bar (the shaded band is what coaches aim for, the dot is you). Coaching
  text appears only on measurements that need attention.
- **Block setup**: front and rear pedal positions in foot lengths. Edited from the camera screen, the
  feedback screen or Settings, and saved with every start, so each piece of feedback shows the setup it
  came from and "Change for next start" is one tap away (`Screens/BlockSetupView.swift`).
- Settings is reachable from every main screen.

The photo is the `HeroAthlete` asset: [Pexels photo 3764011](https://www.pexels.com/photo/strong-sportsmen-ready-for-running-on-stadium-3764011/)
(Pexels License: free to use, no attribution required), cropped to portrait and graded cool and dark with
faded edges. The singlet is re-hued to the app's orange with its own folds and shading kept (a soft mask
from the fabric's colour and hue, so skin and the red track aren't touched). Feedback and the video
screen go back with a swipe from the left edge. All text is sentence case.
Every screen also works at the largest accessibility text sizes: side-by-side layouts stack and Train scrolls.

Feedback copy is written for beginners: a plain "Next step" under each score ("3/4 in guide range"),
"Looks good / Close / Needs work" and "Coaches aim for 85–105°" on each measurement, and the checked
moment in words ("Your set position, 0.10 s before the gun"). The precise timing with its ± estimate
is on the optional video screen. **Reps** is the log: a navy header, a trend
card for the last 8 checked reps, then reps grouped by session. Results, Review, Settings and the
setup guide use the same navy header band with an orange underline.

The window runs in dark mode so the status bar text is light on the navy tops; light pages pin
their system controls back to light with `.lightPage()`.

Type: **Barlow Condensed** (Black Italic and ExtraBold Italic) for headlines and numbers, in sentence case,
and **Roboto** for everything else. Both are bundled from Google Fonts under the SIL Open Font License
(`Resources/Fonts/OFL-*.txt`).

## Audio

| File | Use | Source |
| --- | --- | --- |
| `marks.wav`, `set.wav` | Marks (two rising notes) and set (one note) | Generated tones |
| `gun.wav` | Start signal | Original; the source file is clipped (92 samples at full scale), now peaks at −1 dBFS |
| `tone.wav` | Optional electronic start | Generated tone |
| `tick.wav`, `ready.wav`, `complete.wav`, `finished.wav`, `cancel.wav` | Countdown, end of countdown, saved, last start saved, cancelled | Generated tones |

Still worth replacing: the starting gun with a clean (unclipped) recording. If any file is missing,
a system sound plays instead.

## Privacy

Analysis runs on the phone with Apple Vision. No accounts, uploads or analytics. Recordings are video
only (no microphone permission). Reps are stored in Application Support/Reps, which is excluded from
iCloud and computer backups, so they exist only on this iPhone unless the athlete shares or saves one.
Photos access is add-only and only used when the athlete picks "Save Video" in the share sheet.

## Known limits

- Vision's body pose has no heel or toe points, so the skeleton overlay stops at the ankles.
- Video is recorded at 1080p60 where the camera supports it (otherwise 30 fps), so the clearance frame can still fall between frames.
- The gun time inside the video is an estimate (see above). Times are never shown as reaction times or false-start calls.
- Angles assume a level phone, side-on to the lane.
- Vision body-pose detection doesn't run in the Simulator; analysis needs a real iPhone.
- Shared videos are the original recording, without the skeleton overlay.
