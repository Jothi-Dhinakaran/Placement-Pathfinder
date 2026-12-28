// Paste into Extensions > Apps Script of the results spreadsheet.
const FIELDS = ['attemptId', 'name', 'regNo', 'branch', 'marks', 'total',
  'strikes', 'reason', 'seconds', 'answers'];

function doPost(e) {
  const lock = LockService.getScriptLock();
  lock.waitLock(20000);
  try {
    const data = JSON.parse(e.postData.contents);
    const book = SpreadsheetApp.getActiveSpreadsheet();
    const sheet = book.getSheetByName('Results') || book.insertSheet('Results');
    if (sheet.getLastRow() === 0) sheet.appendRow(['received'].concat(FIELDS));
    const ids = sheet.getRange(1, 2, sheet.getLastRow(), 1).getValues();
    const id = safe(data.attemptId);
    // A retry of the same attempt is not added twice.
    if (!ids.some(function (row) { return row[0] === id; })) {
      sheet.appendRow([new Date()].concat(FIELDS.map(function (f) {
        return safe(data[f]);
      })));
    }
    return ContentService.createTextOutput('OK');
  } finally {
    lock.releaseLock();
  }
}

// Stops typed text from being run as a spreadsheet formula.
function safe(value) {
  if (typeof value !== 'string') return value;
  return /^[=+\-@]/.test(value) ? "'" + value : value;
}
