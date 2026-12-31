# Placement Pathfinder: results link setup

This connects the quiz app to a Google Sheet, so each student's answers arrive as one row. Use a laptop and a personal Gmail account, because college accounts may block the "Anyone" setting.

**The current APK already has the Pathfinder Results link built in.** Follow this guide only to connect a different sheet.

You need the script in [`tools/apps_script.gs`](../tools/apps_script.gs).

## 1. Create the sheet and script

1. Go to <https://sheets.new> and name the sheet, for example "Pathfinder Results".
2. Click **Extensions → Apps Script**. A code editor opens in a new tab.
3. Delete everything in the editor.
4. Open `apps_script.gs` in Notepad, copy all of it, and paste it into the editor.
5. Press **Ctrl + S** to save.

## 2. Deploy it

1. Click **Deploy → New deployment**.
2. Click the **gear icon** next to "Select type" and choose **Web app**.
3. Fill in the settings:

   | Setting | Value |
   | --- | --- |
   | Execute as | **Me** |
   | Who has access | **Anyone** (not "Anyone with Google account") |

4. Click **Deploy**, then **Authorize access**, and choose your Google account.
5. If you see "Google hasn't verified this app", click **Advanced → Go to (project name)**, then **Allow**. This is your own script.
6. Copy the **Web app URL**. It looks like this:

   ```
   https://script.google.com/macros/s/XXXXXXXX/exec
   ```

## 3. Check the link

Open the URL in an incognito window. It should say **Placement Pathfinder is ready**.

## 4. Add it to the app

Do this on each phone before the test, with the internet on.

1. Long-press the blue banner on the start screen.
2. Enter the organiser PIN (default `2468`).
3. Paste the URL under **Results link**.
4. Tap **Save and test link** and wait for "The link works".

## 5. Do one full test

1. Turn airplane mode on, and Wi-Fi and Bluetooth off.
2. Take the demo quiz and submit it.
3. Turn airplane mode off and connect to the internet. The **Send answers** button lights up. Tap it, and the "Thank you" screen appears.
4. Open the Google Sheet. A tab called **Results** should have your row.
5. To use the phone again, long-press the "Thank you" screen, enter the PIN, and tap **Reset attempt on this phone**.

Delete your test rows before the real event. Keep the heading row.

## What each column means

| Column | Meaning |
| --- | --- |
| received | When the row reached the sheet |
| attemptId | Unique ID, so a retry is not added twice |
| name, regNo, branch | Student details |
| marks, total | Score, not shown to the student |
| strikes | Warnings during the quiz |
| reason | How it ended, such as Submitted, Time up or Left the app |
| seconds | Time taken |
| answers | Option chosen for each question, in the order shown to that student. `-` means blank |

The letters in `answers` follow the option order in the question file, not the shuffled order on the phone.

## If something goes wrong

| Problem | Fix |
| --- | --- |
| The link asks you to sign in | **Deploy → Manage deployments → pencil icon**, then set access to **Anyone** |
| "Anyone" is not offered | Use a personal Gmail account |
| The app says "Not saved" | You pasted the normal sheet link. Use the web app URL ending in `/exec` |
| "Saved, but the sheet did not answer" | Check the phone's internet, then repeat section 3 |
| Send button stays grey | The phone is offline, or the link is missing. Long-press the banner on that screen to add it |
| You changed the script but nothing changed | **Deploy → Manage deployments → pencil icon → Version: New version → Deploy**. The link stays the same |

## Before the real event

- Share the link only with organisers. Anyone who has it could post fake rows.
- Check the rows against the attendance list.
- To build a different link into the APK, set the `RESULTS_URL` repository variable on GitHub and run the build again. A link pasted in the app wins over the built-in one.
