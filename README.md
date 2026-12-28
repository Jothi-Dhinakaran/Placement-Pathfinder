# Placement Pathfinder

Sample aptitude-round app for the Student Alumni Relationship Cell. Full design: [docs/implementation-plan.md](docs/implementation-plan.md).

## Get the APK
GitHub builds it on every push to `main`: **Actions → Build sample APK → latest run → placement-pathfinder-apk**. Unzip and install `app-release.apk`.

## Try it
1. Airplane mode on, Wi-Fi and Bluetooth off, Circle to Search off.
2. Enter name, register number and branch, tap **Start quiz**, accept screen pinning.
3. The sample has 5 common + 3 branch questions, 5 minutes.

## Change questions
Edit `data/questions.csv` (answer is A to D) and push. To check locally: `python3 tools/build_questions.py`. Counts and timing are in `lib/quiz.dart`.

## Run locally
The `android/` folder is generated. Run the "Generate Android project" commands from `.github/workflows/apk.yml`, then `flutter run`.

## Sample limitations
Not yet built: question encryption, start code, QR result collection, invigilator resume, saving after a crash. The score is shown on screen, and the answers are readable inside the APK and this repo. Do not use it for a real round.
