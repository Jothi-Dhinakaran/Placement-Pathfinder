# Placement Pathfinder

Offline Android quiz app (Flutter) for the aptitude round of "Placement Pathfinder", a mock placement event run by the Student Alumni Relationship Cell. Students from CSE, ECE, EEE, MECH and PROD use their own phones, with invigilators in the hall. The APK is shared directly, not through Google Play. Group discussion and interview rounds are out of scope.

**Status (31 Dec 2026):** the demo is built and CI passes. The main flow (airplane mode, quiz, send, row in the sheet) was confirmed on one real phone. In-app question editing, quiz size, and pause and resume were added after that and still need a phone test.

## Decisions already made

- One app for all branches: common questions plus questions from the student's branch.
- The quiz runs only in airplane mode, with Wi-Fi and Bluetooth off, and with screen pinning on.
- Leaving the app, unpinning or turning a radio on ends the attempt. Losing window focus is a warning; the third ends it.
- **Students never see their marks.** Marks go only to the Google Sheet.
- After the quiz, **Send answers** is grey while offline, glows when online, and **sends only when tapped**. Do not bring back automatic sending.
- After a successful send: "Thank you" screen, and the phone stays there until an organiser resets it.
- The look should be professional, like an interview, not a game.

## Flow

Details and device checks → pinning prompt → quiz → answers saved → Send answers → Thank you.

If the app closes during the quiz, it reopens on **Quiz paused** with the clock stopped. Resuming or ending needs the organiser PIN, and `reason` records the number of resumes.

Organiser screen: long-press the banner on the start or finish screen, or the Thank you screen, then enter the PIN (default `2468`). It adds, edits or imports questions, sets the quiz size and results link, and resets the attempt. Questions and quiz size are saved on that phone only.

## Code map

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | Picks the first screen from the saved result or unfinished attempt |
| `lib/quiz.dart` | Branch list, `QuizSize` and its defaults, strike limit, shuffling, scoring |
| `lib/guard.dart` | Reads phone state; pin and unpin |
| `lib/screens.dart` | Details, paused, quiz, result and thank-you screens |
| `lib/organiser.dart` | PIN, CSV import, quiz size, results link, reset |
| `lib/questions.dart` | Question list and editor |
| `lib/bank.dart` | CSV parsing and validation; saved or demo questions; saved quiz size |
| `lib/progress.dart` | Unfinished attempt: saving, restoring, turning it into a result |
| `lib/results.dart` | Result model, saving, results link, sending |
| `lib/theme.dart` | Colours and shared widgets |
| `android_overlay/MainActivity.kt` | Native side of the `pathfinder/guard` channel |
| `data/questions.csv` | Demo questions and the import template |
| `tools/build_questions.py` | Builds `assets/questions.json` from the CSV |
| `tools/apps_script.gs` | Google Sheet receiver |
| `tool_screens/screens_test.dart` | Renders screen previews in CI |

## Build and run

**`android/` is generated and git-ignored.** Never edit it directly: change `android_overlay/MainActivity.kt` or the "Generate Android project" step in `.github/workflows/apk.yml`.

Pushing to `main` builds the APK on GitHub: **Actions → latest run → Summary → Artifacts**. Put `[skip ci]` in the commit message for docs-only changes. A `429 Too Many Requests` failure is a busy download server, so just re-run the job.

To run locally, use Git Bash on Windows:

1. Run the commands from the "Generate Android project" step once. Before repeating them, delete `android/`, because they add manifest lines each time.
2. `flutter pub get`
3. `flutter test`
4. `flutter run --dart-define=RESULTS_URL=<link from apk.yml>`

Without `RESULTS_URL`, Send stays disabled unless a link is pasted in the organiser screen.

- CI signs each build with a new debug key, so uninstall the old app before installing a new APK.
- CI pushes screen previews to the `screenshots` branch.
- After editing `data/questions.csv`, run `python3 tools/build_questions.py`.

## Results sheet

The app POSTs JSON to an Apps Script web app attached to the "Pathfinder Results" sheet. The script adds one row per `attemptId`, so retries are not duplicated, and replies `OK`. Apps Script answers a POST with a 302, which `sendResult` follows with a GET. Setup: `docs/results-link-setup.md`.

If `Result` fields change, update `FIELDS` in `tools/apps_script.gs`, paste it into Apps Script, and deploy a **new version of the existing deployment** so the link stays the same.

## If you change these, change both places

- Branches: `lib/quiz.dart` and `tools/build_questions.py`
- Default question counts: `commonCount` and `branchCount` in `lib/quiz.dart`, `MIN_COMMON` and `MIN_BRANCH` in `tools/build_questions.py`
- Channel methods: the Dart callers and `MainActivity.kt`

## Known gaps

- The default is 5 common + 3 branch questions in 5 minutes. The plan is 20 + 10 in 30 minutes.
- Questions and quiz size changed in the app do not reach other phones, and uninstalling deletes them.
- Questions and answers are readable inside the APK, and marks are calculated on the phone.
- Up to 5 seconds of clock time can be regained when an attempt is resumed. Uninstalling or clearing app data still loses it.
- Nothing stops a student starting before the organiser's signal.
- The results link and PIN are in a public repo. Anyone with the link can post fake rows.
- Pinning can be exited on personal phones, so the app detects it and ends the quiz. Behaviour varies by brand. Whether pinning blocks Circle to Search is unconfirmed; `FLAG_SECURE` stops it capturing the screen.
- Android only.
- `docs/implementation-plan.md` is the original design. It still describes QR collection, encryption, and a start code, none of which are built. Where it differs from this file, this file is right.

## Next steps

1. Phone test of the question editor and quiz size. Then try unpinning, app switching, notifications and Circle to Search on several brands.
2. Demo to the seniors.
3. Make the repo private and set a new PIN with the `ORGANISER_PIN` repository secret.
4. Set the real question counts, timing and questions.
5. Phone test of pause and resume: restart the phone during a quiz.
6. Add a start code and encrypt the question bank with it. Move the answer key out of the APK and mark in the sheet.
7. Update the implementation plan.
8. Trial with 15 to 20 students on mixed phones.
