// Paste into Extensions > Apps Script of the results spreadsheet.
const FIELDS = ['attemptId', 'name', 'regNo', 'branch', 'marks', 'total',
  'strikes', 'reason', 'seconds', 'answers'];

// Open the web app URL in a browser to check that it is live.
function doGet() {
  return ContentService.createTextOutput('Placement Pathfinder is ready');
}

function doPost(e) {
  const lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    const data = JSON.parse(e.postData.contents);
    const book = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = book.getSheetByName('Results') || book.insertSheet('Results');
    if (sheet.getLastRow() === 0) sheet.appendRow(['received'].concat(FIELDS));
    const ids = sheet.getRange(1, 2, sheet.getLastRow(), 1).getValues();
    const id = String(data.attemptId);
    // A retry of the same attempt is not added twice.
    if (!ids.some(function (row) { return String(row[0]) === id; })) {
      sheet.appendRow([new Date()].concat(FIELDS.map(function (f) {
        return safe(data[f]);
      })));
    }
    return ContentService.createTextOutput('OK');
  } finally {
    lock.releaseLock();
  }
}

// Keeps text as text: no formulas, and register numbers like 21E05 or 007
// are not turned into numbers.
function safe(value) {
  return typeof value === 'string' ? "'" + value : value;
}
