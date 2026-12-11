// Fictional records and in-memory Google service doubles; never sends mail.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const core = require('./SwirlCore.js');
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(path.join(__dirname, 'Rubric.gs'), 'utf8'), context);
const rubric = vm.runInContext('SWIRL_RUBRIC', context);
assert.equal(Object.keys(rubric).length, 40);
for (const code of ['IEG301', 'IEA514']) {
  assert.equal(rubric[code + ' R Programming E::Logic'].questions.length, 32);
}
const name = 'Example Learner';
const email = 'example.learner@example.invalid';
const startMs = Date.parse('2026-09-01T00:00:00+08:00');
const endMs = Date.parse('2027-01-01T00:00:00+08:00');
const now = Date.parse('2026-11-25T10:00:00+08:00');
const identity = {email, name};
const header = ['user', 'course_name', 'lesson_name', 'question_number', 'correct', 'attempt', 'skipped', 'datetime'];
const quote = x => '"' + String(x).replaceAll('"', '""') + '"';
function csv(rows) { return [header, ...rows].map(r => r.map(quote).join(',')).join('\n') + '\n'; }
function record(q, extra = {}) {
  const x = Object.assign({user: name, course_name: 'IEG301 R Programming E',
    lesson_name: 'Basic Building Blocks', question_number: q, correct: 'TRUE',
    attempt: '1', skipped: 'FALSE', datetime: now / 1000}, extra);
  return header.map(k => x[k]);
}
function encode(text) { return Buffer.from(text, 'utf8').toString('base64'); }
const options = {identity, rubric, courseCode: 'IEG301', startMs, endMs, receivedMs: now,
  decode: text => Buffer.from(text, 'base64').toString('utf8')};
assert.equal(core.SwirlSemester('2026-09-01', '2026-12-31').endMs, endMs);
assert.throws(() => core.SwirlSemester('2026-02-31', '2026-12-31'), /INVALID_SEMESTER/);
assert.throws(() => core.SwirlSemester('2026-12-03', '2026-12-02'), /INVALID_SEMESTER/);
const grade = text => core.SwirlGrade(text, options);
assert.deepEqual(core.SwirlCsv('"a","b"\r\n"c,d","e""f"\r\n'), [['a', 'b'], ['c,d', 'e"f']]);
assert.throws(() => core.SwirlCsv('"unclosed'), /INVALID_CSV/);
const lower = encode(csv([record(3), record(8)]));
const higher = encode(csv([record(10, {correct: 'FALSE'}), record(10, {attempt: 2}), record(11), record(12),
  record(12, {attempt: 3}), record(14, {skipped: 'TRUE'}), record(999)]));
assert.equal(grade(lower + ' ' + higher)[0].score, 15); // Never union the two attempts.
assert.equal(grade(higher + ' ' + higher)[0].correct, 3);
assert.equal(grade(higher)[0].skipped, 1);
assert.equal(grade(encode(csv([record(3, {user: 'Example Alias'})])))[0].score, 5);
for (const user of ['Another Example', 'EXAMPLE learner', 'Example', '']) {
  assert.equal(grade(encode(csv([record(3, {user})])))[0].score, 5);
}
assert.throws(() => grade(encode(csv([record(3, {course_name: 'IEA514 R Programming E'})]))), /WRONG_COURSE/);
assert.throws(() => grade(encode(csv([record(3, {datetime: startMs / 1000 - 1})]))), /NO_VALID/);
assert.throws(() => core.SwirlGrade(lower, {...options, receivedMs: endMs}), /OUTSIDE/);
assert.throws(() => core.SwirlGrade(lower, {...options, receivedMs: NaN}), /OUTSIDE/);
assert.throws(() => grade('not a submission'), /NO_SUBMISSION_CODE/);
const partial = grade(encode(csv([record(3)]) + '"Incomplete'))[0];
assert.equal(partial.score, 5); assert.equal(partial.partial, true);
const logic = rubric['IEG301 R Programming E::Logic'];
assert.equal(grade(encode(csv(logic.questions.map(q => record(q, {lesson_name: 'Logic'})))))[0].score, 100);
assert.equal(grade(lower.replace(/=+$/, ''))[0].score, 10);
assert.equal(core.SwirlIdentity(email.toUpperCase(), [[email, name, 'Example Alias']]).name, name);
assert.throws(() => core.SwirlIdentity('', [[email, name, '']]), /EMAIL_NOT_COLLECTED/);
assert.throws(() => core.SwirlIdentity(email, [[email, name, ''], [email, name, '']]), /UNIQUE_ROSTER/);
assert.throws(() => core.SwirlIdentity('unknown@example.invalid', [[email, name, '']]), /UNIQUE_ROSTER/);
assert.equal(core.SwirlCell('=1+1'), "'=1+1"); assert.equal(core.SwirlCell(100), 100);
const message = core.SwirlFeedback(identity, grade(higher), [100], 'IEG301');
assert.match(message, /Highest recorded score: 100.00%/);
assert.match(message, /official e-learning grade is updated separately/);

// Adapter integration: private Sheets, queued triggers, maximum grades and mail state.
class Sheet {
  constructor(header) { this.rows = [Array.from(header)]; }
  getLastRow() { return this.rows.length; }
  getLastColumn() { return Math.max(...this.rows.map(r => r.length)); }
  appendRow(values) { this.rows.push(Array.from(values)); }
  getRange(row, col, n, m) {
    return {getValues: () => this.rows.slice(row - 1, row - 1 + n).map(r => r.slice(col - 1, col - 1 + m)),
      setValues: values => values.forEach((r, i) => {
        this.rows[row - 1 + i] ||= [];
        r.forEach((v, j) => { this.rows[row - 1 + i][col - 1 + j] = v; });
      })};
  }
  clearContents() { this.rows = []; }
}
const properties = {COURSE_CODE: 'IEG301', START_DATE: '2026-09-01', END_DATE: '2026-12-31',
  FORM_ID: 'fictional-form', BOOK_ID: 'fictional-book', EMAIL_MODE: 'PREVIEW', VERIFIED_EMAIL_CONFIRMED: 'YES'};
const store = {getProperty: key => properties[key] ?? null,
  setProperty: (k, v) => { properties[k] = v; }, getProperties: () => ({...properties}),
  deleteProperty: k => { delete properties[k]; }};
const responses = new Map(), messages = [];
const scriptTriggers = [
  {getHandlerFunction: () => 'onSwirlFormSubmit'},
  {getHandlerFunction: () => 'processSwirlQueue', minutes: 5}
];
let lockBusy = false, quota = 10, failMail = false;
let holdingLock = false;
const book = {getSheetByName: key => sheets[key]};
const form = {getId: () => 'fictional-form', collectsEmail: () => true,
  getResponse: id => responses.get(id)};
const sandbox = vm.createContext({console: {log() {}, warn() {}},
  PropertiesService: {getScriptProperties: () => store},
  ScriptApp: {
    getProjectTriggers: () => scriptTriggers.slice(),
    deleteTrigger: t => scriptTriggers.splice(scriptTriggers.indexOf(t), 1),
    newTrigger: handler => ({timeBased: () => ({everyHours: hours => ({
      create: () => scriptTriggers.push({getHandlerFunction: () => handler, hours})
    })})})
  },
  SpreadsheetApp: {openById: () => book, flush() {}}, FormApp: {openById: () => form},
  Utilities: {base64Decode: text => Buffer.from(text, 'base64'),
    newBlob: bytes => ({getDataAsString: () => bytes.toString('utf8')})},
  LockService: {getScriptLock: () => ({
    tryLock: () => {
      assert.equal(holdingLock, false, 'Must not reacquire the queue lock');
      if (lockBusy) return false;
      holdingLock = true; return true;
    },
    releaseLock() { assert.equal(holdingLock, true); holdingLock = false; },
    waitLock() { assert.equal(holdingLock, false, 'Manual export takes one lock'); holdingLock = true; }
  })},
  MailApp: {getRemainingDailyQuota: () => quota, sendEmail: message => {
    if (failMail) throw new Error('Simulated mail service error');
    messages.push(message); quota--;
  }}
});
for (const file of ['Rubric.gs', 'SwirlCore.js', 'Code.gs']) {
  vm.runInContext(fs.readFileSync(path.join(__dirname, file), 'utf8'), sandbox);
}
const tabs = vm.runInContext('TABS', sandbox);
const sheets = Object.fromEntries(Object.entries(tabs).map(([key, header]) => [key, new Sheet(header)]));
sheets.Roster.appendRow([email, name, 'Example Alias', 'example.institution@example.invalid']);
sheets.Roster.appendRow(['example.absent@example.invalid', 'Example Absent', '']);
function submit(id, payload, respondent = email) {
  const response = {getId: () => id, getTimestamp: () => new Date(now), getRespondentEmail: () => respondent,
    getItemResponses: () => [{getItem: () => ({getTitle: () => 'Submission'}), getResponse: () => payload}]};
  responses.set(id, response);
  sandbox.onSwirlFormSubmit({response, source: form});
}
submit('first', higher);
assert.equal(sheets.Best.rows[1][4], 15);
assert.equal(sheets['Moodle Export'].rows.length, 1); // Export waits for its separate schedule.
assert.equal(sheets.Feedback.rows[1][4], 'PREVIEW');
assert.equal(messages.length, 0);
submit('first', higher);
assert.equal(sheets.Best.rows.length, 2); assert.equal(sheets.Feedback.rows.length, 2);
submit('lower', lower);
assert.equal(sheets.Best.rows[1][4], 15);
assert.match(sheets.Feedback.rows[2][3], /Highest recorded score: 15.00%/);
submit('unknown', higher, 'example.unknown@example.invalid');
assert.equal(sheets.Audit.rows.at(-1)[3], 'REVIEW');
assert.equal(sheets.Feedback.rows.length, 3);
lockBusy = true; submit('queued', lower);
assert.ok(properties['pending:queued']);
lockBusy = false; sandbox.processSwirlQueue();
assert.equal(properties['pending:queued'], undefined);
properties.EMAIL_MODE = 'LIVE';
quota = 0; submit('live', lower);
assert.equal(sheets.Feedback.rows.at(-1)[4], 'PENDING');
quota = 10; sandbox.processSwirlQueue();
assert.equal(messages.length, 1);
assert.equal(sheets.Feedback.rows.at(-1)[4], 'SENT');
sandbox.processSwirlQueue(); assert.equal(messages.length, 1);
assert.ok(sheets.Feedback.rows.slice(1, -1).every(r => r[4] === 'PREVIEW'));
failMail = true; submit('delivery-uncertain', lower);
assert.equal(sheets.Feedback.rows.at(-1)[4], 'REVIEW_DELIVERY');
failMail = false; sandbox.processSwirlQueue(); assert.equal(messages.length, 1);
sandbox.exportSwirlForMoodle();
assert.equal(sheets['Moodle Export'].rows.length, 3);
assert.equal(sheets['Moodle Export'].rows[0].length, 21);
assert.equal(sheets['Moodle Export'].rows[1][0], 'example.institution@example.invalid');
assert.equal(sheets['Moodle Export'].rows[1][1], 15);
assert.ok(sheets['Moodle Export'].rows[2].slice(1).every(x => x === 0));
assert.equal(sheets['Moodle Export'].rows[0][14], 'Graphic Devices');
assert.equal(sheets['Moodle Export'].rows[0][19], 'Dimensions Reduction');
// Name changes across attempts must retain one best score under the same verified email.
properties.EMAIL_MODE = 'PREVIEW';
const bestCount = sheets.Best.rows.length;
for (const [id, user] of [['different-name', 'Different Spelling'], ['different-case', 'EXAMPLE LEARNER']]) {
  submit(id, encode(csv([record(3, {user})])));
  assert.equal(sheets.Audit.rows.at(-1)[3], 'GRADED');
  assert.equal(sheets.Feedback.rows.at(-1)[1], email);
  assert.equal(sheets.Best.rows.length, bestCount);
  assert.equal(sheets.Best.rows[1][1], email);
  assert.equal(sheets.Best.rows[1][4], 15);
}
// Moodle email is an export mapping, not permission to use a different Google account.
submit('moodle-only', lower, 'example.institution@example.invalid');
assert.equal(sheets.Audit.rows.at(-1)[4], 'EMAIL_NOT_IN_UNIQUE_ROSTER');
submit('missing-email', lower, '');
assert.equal(sheets.Audit.rows.at(-1)[4], 'EMAIL_NOT_COLLECTED');
sheets.Roster.appendRow([email, 'Duplicate Display Name', '', '']);
submit('duplicate-email', lower);
assert.equal(sheets.Audit.rows.at(-1)[4], 'EMAIL_NOT_IN_UNIQUE_ROSTER');
sheets.Roster.rows.pop();
properties.VERIFIED_EMAIL_CONFIRMED = 'NO';
submit('unverified', lower);
assert.equal(sheets.Audit.rows.at(-1)[4], 'EMAIL_COLLECTION_NOT_CONFIRMED');
properties.VERIFIED_EMAIL_CONFIRMED = 'YES';
assert.equal(sheets.Best.rows.length, bestCount);
assert.equal(messages.length, 1); // New checks never send real or additional mock mail.
// Queue processing leaves the snapshot alone; the separate export run refreshes it.
sheets.Roster.appendRow(['new.registration@example.invalid', 'New Registration', '', 'new.moodle@example.invalid']);
sandbox.processSwirlQueue();
assert.equal(sheets['Moodle Export'].rows.length, 3);
sandbox.exportSwirlForMoodle();
assert.equal(sheets['Moodle Export'].rows.length, 4);
assert.equal(sheets['Moodle Export'].rows.at(-1)[0], 'new.moodle@example.invalid');
assert.ok(sheets['Moodle Export'].rows.at(-1).slice(1).every(x => x === 0));
assert.ok(properties.MOODLE_EXPORT_LAST_OK);
// A broken imported roster does not replace a valid snapshot or prevent grading.
const snapshot = JSON.stringify(sheets['Moodle Export'].rows);
sheets.Roster.appendRow(['invalid-roster-address', 'Invalid Registration', '', '']);
submit('grade-during-export-failure', lower);
assert.equal(sheets.Audit.rows.at(-1)[3], 'GRADED');
assert.equal(sheets.Feedback.rows.at(-1)[4], 'PREVIEW');
assert.equal(JSON.stringify(sheets['Moodle Export'].rows), snapshot);
assert.throws(() => sandbox.exportSwirlForMoodle(), /INVALID_ROSTER_EMAIL/);
assert.equal(JSON.stringify(sheets['Moodle Export'].rows), snapshot);
assert.equal(properties.MOODLE_EXPORT_ERROR, 'ROSTER_OR_EXPORT_REQUIRES_REVIEW');
sheets.Roster.rows.pop();
sandbox.exportSwirlForMoodle();
assert.equal(properties.MOODLE_EXPORT_ERROR, undefined);
assert.equal(holdingLock, false);
assert.equal(messages.length, 1);
// Installing/reinstalling the export timer is safe while feedback is LIVE.
properties.EMAIL_MODE = 'LIVE';
sandbox.installMoodleExportTrigger();
sandbox.installMoodleExportTrigger();
assert.equal(scriptTriggers.length, 3);
const exportTriggers = scriptTriggers.filter(t => t.getHandlerFunction() === 'exportSwirlForMoodle');
assert.equal(exportTriggers.length, 1);
assert.equal(exportTriggers[0].hours, 2);
assert.equal(scriptTriggers.find(t => t.getHandlerFunction() === 'processSwirlQueue').minutes, 5);
assert.ok(scriptTriggers.some(t => t.getHandlerFunction() === 'onSwirlFormSubmit'));
assert.equal(properties.EMAIL_MODE, 'LIVE');
assert.equal(messages.length, 1);
const bundle = fs.readFileSync(path.join(__dirname, 'Pilot.gs'), 'utf8');
assert.ok(bundle.includes(fs.readFileSync(path.join(__dirname, 'SwirlCore.js'), 'utf8')));
assert.ok(bundle.includes(fs.readFileSync(path.join(__dirname, 'Code.gs'), 'utf8')));
new vm.Script(bundle); // Verify that the exact installation bundle compiles.
console.log('Passed: 40 rubrics, highest-score policy, retries/skips, verified email, name variations, course/date checks, partial logs,');
console.log('preview without mail, duplicate triggers, queued retry, quota recovery, no replay of old previews,');
console.log('delivery uncertainty, two-hour export scheduling, separate grading retries, export failure recovery, and lock safety. All records were fictional.');
