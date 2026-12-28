# Placement Pathfinder: aptitude round app, implementation plan

## 1. Scope and assumptions

One Flutter APK for all branches, Android only, shared directly (not through Google Play). It works fully offline. Only the aptitude round is covered.

Defaults assumed here (change them in the config, see section 9):

| Item | Default |
| --- | --- |
| Paper | 20 common questions + 10 branch questions |
| Duration | 30 minutes, one overall timer |
| Marking | +1 correct, 0 wrong or blank |
| Navigation | Free movement between questions until submit |
| Minimum Android | 8.0 (API 26) |

If you want one identical paper for every branch, set the branch count to 0 and the common count to 30.

## 2. What the app can and cannot enforce

On students' own phones an app **cannot truly lock the device**. Full lock task mode needs a device policy controller that manages the phone ([Android docs](https://developer.android.com/work/dpc/dedicated-devices/lock-task-mode)). Ordinary screen pinning can be exited by the user. The design is therefore **pin, detect, record, stop**, backed by invigilators.

**Screen pinning is required.** The app calls `startLockTask()` when the quiz starts and the student accepts Android's prompt. While pinned, Home and Recents are blocked. The app checks `getLockTaskModeState()` every second and ends the attempt if pinning stops. The quiz does not start if the student declines.

| Threat | How the app handles it |
| --- | --- |
| Mobile data or Wi-Fi | Require airplane mode on, and Wi-Fi and Bluetooth off, before start. Recheck on every network change and every 2 seconds |
| Home, Recents, app switch | Lifecycle `paused` ends the attempt |
| Notification shade, pop-ups, assistant | Window focus loss: warning and strike. Third strike ends the attempt |
| Split screen, floating window | Disable resizing, check `isInMultiWindowMode`, hide overlays on Android 12+ |
| Screenshot, screen recording | `FLAG_SECURE` |
| Circle to Search | `FLAG_SECURE` stops it capturing the questions ([details](https://www.pentestpartners.com/security-blog/android-ai-ux-is-great-until-it-leaks-your-data/)). Pinning should also block the long-press that opens it (verify on each phone brand). Students turn it off in Settings before the round |
| Gemini or another assistant | `FLAG_SECURE` blocks screen capture; focus loss counts as a strike |
| Unpinning with the button combination or swipe-and-hold | Attempt ends |
| Back button or gesture | `PopScope(canPop: false)` |
| Second phone, neighbour, paper notes | Not detectable. Invigilators and shuffling |

## 3. App structure

**Screens, in order**

1. **Details:** name, register number, branch (dropdown), section.
2. **Device check:** airplane mode, Wi-Fi, Bluetooth, multi-window, battery at least 20%. Start stays disabled until all pass.
3. **Rules:** what ends the attempt; checkbox to accept. The pinning prompt follows the start code.
4. **Start code:** announced by the organiser in the hall.
5. **Quiz:** question, four options, timer, question palette, mark for review, submit with confirmation.
6. **Result handover:** QR code and short attempt ID. No score shown.
7. **Stopped:** reason, time, and an invigilator PIN field.

**Code layout**

- `lib/models/`: Question, Attempt, Violation
- `lib/services/`: question_loader, guard (all anti-cheat checks), timer, storage, result_encoder
- `lib/screens/`: one file per screen above
- `android/.../MainActivity.kt`: method channel for screen pinning, airplane mode, Wi-Fi and Bluetooth state, window focus, multi-window, `FLAG_SECURE`, overlay hiding (needs `HIDE_OVERLAY_WINDOWS`)

**Packages:** `connectivity_plus`, `cryptography`, `flutter_secure_storage`, `qr_flutter`, `wakelock_plus`. Check current versions when building.

## 4. Feeding in the questions

Question setters fill one spreadsheet with these columns:

`id, branch, topic, question, option_a, option_b, option_c, option_d, answer`

`branch` is `COMMON`, `CSE`, `ECE`, `EEE`, `MECH`, `PROD` and so on. Example id: `MECH-007`.

A Python script then:

1. Validates: unique ids, no blank options, no duplicate options, answer is A to D, enough questions for every branch.
2. Writes `questions.enc` (questions and options only), encrypted with AES-GCM using a key derived from the start code.
3. Writes `answer_key.csv`, which stays on the organiser's laptop and **never goes into the APK**.

The APK bundles `questions.enc`. Use a random start code of at least 10 characters, because a short one can be brute-forced from the APK.

Each phone shuffles question and option order using a seed from the register number. Answers are saved against the question id and original option letter, so shuffling never affects grading.

Version 1 is text only. Diagrams, needed by some mechanical or electronics questions, go in as an optional `image` column with the images encrypted in the same pack.

## 5. Timer, saving and results

- Time from Android's `elapsedRealtime`, so changing the phone clock has no effect.
- Save after every answer. Keep the screen awake.
- At time-up, submit automatically.
- The QR holds: register number, branch, app and paper version, answers, strikes, stop reason, time taken, reinstatement count, and a signature (HMAC).
- A volunteer scans it with a laptop webcam. A Python script verifies the signature, rejects duplicates, grades and appends to a CSV.
- The student leaves only after the laptop shows "received".
- Ranking: score, then fewer strikes, then less time.

The signing key sits inside the APK, so a skilled student could extract it. That is acceptable for a mock round; do not treat it as tamper-proof.

## 6. Edge cases

| Case | Behaviour |
| --- | --- |
| Student declines the pinning prompt | Quiz does not start; the prompt can be shown again |
| Circle to Search or a brand gesture still opens | Invigilator turns it off in Settings; if not possible, use a spare phone |
| Incoming call | Airplane mode should prevent it. An internet call cannot arrive offline |
| Alarm or reminder covers the screen | Counts as focus loss or pause. Invigilator may reinstate. Ask students to turn alarms off |
| Airplane mode on, Wi-Fi switched back on | Quiz stops at once, even with no internet |
| Network switched on | Attempt stops. Invigilator PIN resumes it after the radio is off |
| Screen locked with power button | Treated as app switch: attempt ends |
| App crashes or is swiped away | On reopening, show Stopped. PIN resumes with saved answers and remaining time |
| Phone restarts or battery dies | Same as crash. `elapsedRealtime` resets, so resume from the saved remaining time |
| Phone is dead for good | Move to a spare phone and restart with a fresh timer; organiser records it |
| Student clears app data or reinstalls | Attempt history is lost. Volunteer compares start time with the hall's start time |
| Wrong branch selected | Editable until the start code is accepted. After that, organiser decides |
| Wrong or duplicate register number | Laptop script flags duplicates and numbers not on the registration list |
| Wrong start code | Show an error. No attempt is created |
| Late arrival | Organiser decides; the app gives the full duration from their start |
| Error found in a question on the day | Drop that id in the grading script. No new APK needed |
| QR will not scan | Raise brightness; otherwise keep the phone for retry. Result screen survives restarts |
| Submit tapped by mistake | Confirmation dialog shows the number unanswered |
| Large font or small screen | Question area scrolls; test at the largest font size |
| iPhone user | APK will not run. Keep spare Android phones or a paper set |
| Install blocked | "Install unknown apps" must be allowed. Help desk before the round |

**Reinstatement:** PIN known only to invigilators, stored as a salted hash, every use counted in the QR.

## 7. Android install rules

Google's developer verification started in four countries in September 2026 and is due to expand globally in 2027 ([Android guide](https://developer.android.com/developer-verification/guides)). If the event is in 2027, check the status for India before sharing the APK. The free hobbyist account is limited to 20 devices, so a larger batch may need a full registration.

## 8. Build phases

| Phase | Work | Done when |
| --- | --- | --- |
| 1 | Screens, timer, saving, sample questions | A full attempt works offline |
| 2 | Guard service and native channel | Every row of the section 2 table behaves as written |
| 3 | Spreadsheet script, encryption, shuffle | A real sheet becomes a working paper |
| 4 | QR, scanner and grading script | 10 sample attempts grade correctly |
| 5 | Trial with 15 to 20 students on mixed phone brands | All section 6 cases tried, including Circle to Search and unpinning on each phone brand |
| 6 | Freeze APK and questions | Same version installed everywhere |

**Event day:** install and version check, airplane mode, Circle to Search off, seating, announce code, quiz, scan each QR, export results, back up the CSV.

## 9. Decisions still open

- [ ] Number of students and branches
- [ ] Event date
- [ ] Question counts, duration and negative marking
- [ ] End on the first app switch (current plan) or allow a warning
- [ ] Who sets and checks each branch's questions
