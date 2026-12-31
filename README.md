# Placement Pathfinder

Sample aptitude-round app for the Student Alumni Relationship Cell. Full design: [docs/implementation-plan.md](docs/implementation-plan.md).

## Get the APK
GitHub builds it on every push to `main`: **Actions → Build sample APK → latest run → placement-pathfinder-apk**. Unzip and install `app-release.apk`.

## Try it
1. Airplane mode on, Wi-Fi and Bluetooth off, Circle to Search off.
2. Enter name, register number and branch, tap **Start quiz**, accept screen pinning.
3. The sample has 5 common + 3 branch questions, 5 minutes. The organiser can change this in the app.

## Collect results in a Google Sheet
Step-by-step guide: [docs/results-link-setup.md](docs/results-link-setup.md).

1. Create a Google Sheet, then **Extensions → Apps Script**. Paste `tools/apps_script.gs` and save.
2. **Deploy → New deployment → Web app**. Execute as **Me**, access **Anyone**. Copy the URL ending in `/exec`.
3. In the app: long-press the top banner, enter the PIN, paste the link under **Results link**, tap **Save and test link**. Do this on each phone while it is online, before the test.

The APK already has the Pathfinder Results link built in (see `.github/workflows/apk.yml`), so step 3 is only needed to use a different sheet. A link pasted in the app wins over the built-in one.

The quiz itself stays offline. Afterwards the student turns the internet on, the **Send answers** button lights up, and they tap it. Anyone who extracts the link could post fake rows, so cross-check against the attendance list.

## Add questions and set the quiz size in the app
Long-press the top banner and enter the organiser PIN. **Add or edit questions** opens the question list for each branch. **Quiz size** sets the number of common and branch questions and the minutes. A student cannot start if there are too few questions for the chosen size.

These changes stay on that phone, and uninstalling the app deletes them.

## If the app closes during a quiz
Answers are saved as they are chosen. Reopening the app shows **Quiz paused** with the clock stopped. An invigilator enters the organiser PIN to resume or end the attempt. The sheet's reason column then shows how often it was resumed, for example `Submitted (resumed 1)`. Leaving the app, unpinning or turning a radio on still ends the quiz.

## Import questions in the app
Long-press the top banner, enter the organiser PIN (default `2468`; set the `ORGANISER_PIN` repository secret to change it), then **Import questions (CSV)**. Use `data/questions.csv` as the template. The organiser screen warns if there are too few for the quiz size. The file contains the answers, so import it on the phones yourself and delete the copy afterwards.

After a result is sent the phone stays on the thank-you screen. Long-press it and use **Reset attempt on this phone**.

## Change questions
Edit `data/questions.csv` (answer is A to D) and push. To check locally: `python3 tools/build_questions.py`. Default counts and timing are in `lib/quiz.dart`.

## Run locally
The `android/` folder is generated. Run the "Generate Android project" commands from `.github/workflows/apk.yml`, then `flutter run`.

## Sample limitations
Not yet built: question encryption, start code, QR result collection, and marking outside the phone. Marks go to the sheet and are not shown to the student, but the answers are readable inside the APK and this repo. Do not use it for a real round.
