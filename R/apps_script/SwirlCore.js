/* Pure grading functions. No network, mail, Sheets access, eval or student code execution. */
function SwirlSemester(start, end) {
  for (const date of [start, end]) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(date || '')) throw new Error('INVALID_SEMESTER');
    const value = new Date(date + 'T00:00:00Z');
    if (!Number.isFinite(value.getTime()) || value.toISOString().slice(0, 10) !== date) throw new Error('INVALID_SEMESTER');
  }
  const startMs = Date.parse(start + 'T00:00:00+08:00');
  const endMs = Date.parse(end + 'T00:00:00+08:00') + 86400000;
  if (startMs >= endMs) throw new Error('INVALID_SEMESTER');
  return {startMs, endMs};
}

function SwirlCsv(text) {
  const rows = []; let row = [], cell = '', quoted = false, closed = false;
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quoted) {
      if (c === '"' && text[i + 1] === '"') { cell += '"'; i++; }
      else if (c === '"') { quoted = false; closed = true; }
      else cell += c;
    } else if (c === ',' || c === '\n' || c === '\r') {
      row.push(cell); cell = ''; closed = false;
      if (c !== ',') {
        rows.push(row); row = [];
        if (c === '\r' && text[i + 1] === '\n') i++;
      }
    } else if (c === '"' && cell === '' && !closed) quoted = true;
    else if (closed) throw new Error('INVALID_CSV');
    else cell += c;
  }
  if (quoted) throw new Error('INVALID_CSV');
  if (cell !== '' || row.length || closed) { row.push(cell); rows.push(row); }
  return rows;
}

function SwirlGrade(submission, options) {
  const header = ['user', 'course_name', 'lesson_name', 'question_number',
    'correct', 'attempt', 'skipped', 'datetime'];
  if (typeof submission !== 'string' || submission.length > 100000) throw new Error('INVALID_SUBMISSION_SIZE');
  if (!Number.isFinite(options.startMs) || !Number.isFinite(options.endMs) || options.startMs >= options.endMs) {
    throw new Error('INVALID_SEMESTER');
  }
  if (!Number.isFinite(options.receivedMs) || options.receivedMs < options.startMs || options.receivedMs >= options.endMs) throw new Error('OUTSIDE_SEMESTER');
  const names = new Set(options.identity.names.map(x => x.trim()));
  const tokens = [...new Set(submission.match(/InVzZXIi[A-Za-z0-9+/]*={0,2}/g) || [])];
  if (!tokens.length) throw new Error('NO_SUBMISSION_CODE');
  const best = new Map(); let rejected = 0;
  for (const token of tokens) {
    const padded = token + '='.repeat((4 - token.length % 4) % 4);
    let decoded;
    try { decoded = options.decode(padded); } catch (_) { throw new Error('INVALID_ENCODING'); }
    let partial = !decoded.endsWith('\n');
    if (partial) decoded = decoded.slice(0, decoded.lastIndexOf('\n') + 1);
    const rows = SwirlCsv(decoded);
    if (!rows.length || JSON.stringify(rows[0]) !== JSON.stringify(header)) throw new Error('INVALID_LOG_HEADER');
    const groups = new Map();
    for (const r of rows.slice(1)) {
      if (r.length !== 8) { rejected++; continue; }
      const key = r[1] + '::' + r[2];
      const rubric = options.rubric[key];
      if (!rubric || rubric.courseCode !== options.courseCode) throw new Error('WRONG_COURSE_OR_LESSON');
      if (!names.has(r[0].trim())) throw new Error('IDENTITY_MISMATCH');
      const time = Number(r[7]) * 1000;
      if (!r[7].trim() || !Number.isFinite(time) || time < options.startMs || time >= options.endMs) {
        rejected++; continue;
      }
      const number = Number(r[3]);
      if (!r[3].trim() || !Number.isInteger(number)) { rejected++; continue; }
      if (!groups.has(key)) groups.set(key, {rubric, correct: new Set(), skipped: new Set(), partial});
      const group = groups.get(key);
      if (!rubric.questions.includes(number)) continue;
      if (r[6] === 'TRUE') group.skipped.add(number);
      if (r[4] === 'TRUE' && r[6] === 'FALSE') group.correct.add(number);
    }
    for (const [key, g] of groups) {
      const grade = {course: g.rubric.course, lesson: g.rubric.lesson,
        total: g.rubric.questions.length, correct: g.correct.size,
        skipped: g.skipped.size, score: 100 * g.correct.size / g.rubric.questions.length,
        partial: g.partial, rejected};
      if (!best.has(key) || grade.score > best.get(key).score) best.set(key, grade);
    }
  }
  if (!best.size) throw new Error('NO_VALID_SEMESTER_RECORDS');
  return [...best.values()].map(g => Object.assign({}, g, {rejected}));
}

function SwirlIdentity(email, rows) {
  const normalized = String(email || '').trim().toLowerCase();
  if (!normalized) throw new Error('EMAIL_NOT_COLLECTED');
  const matches = rows.filter(r => String(r[0]).trim().toLowerCase() === normalized);
  if (matches.length !== 1) throw new Error('EMAIL_NOT_IN_UNIQUE_ROSTER');
  const row = matches[0];
  if (!String(row[1] || '').trim()) throw new Error('ROSTER_NAME_MISSING');
  const moodleEmail = String(row[3] || normalized).trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalized) ||
      !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(moodleEmail)) throw new Error('INVALID_ROSTER_EMAIL');
  return {email: normalized, name: String(row[1]).trim(),
    moodleEmail,
    names: [String(row[1]).trim()].concat(String(row[2] || '').split('|').map(x => x.trim()).filter(Boolean))};
}

function SwirlFeedback(identity, grades, bestScores, courseCode) {
  const lines = ['Hello ' + identity.name + ',', '', 'Your ' + courseCode + ' Swirl submission has been graded.'];
  grades.forEach((g, i) => {
    lines.push('', g.lesson + ': ' + g.correct + '/' + g.total + ' (' + g.score.toFixed(2) + '%).',
      'Highest recorded score: ' + bestScores[i].toFixed(2) + '%.',
      'Questions not credited in this submitted record: ' + (g.total - g.correct) + '.',
      'Skipped questions recorded: ' + g.skipped + '.');
    if (g.partial || g.rejected) lines.push('This log was incomplete or contained excluded records. Please resubmit the complete lesson log for review.');
  });
  lines.push('', 'You can retry without a score penalty; the highest submitted score is retained.',
    'This is automated lesson feedback. Your official e-learning grade is updated separately.',
    'If the result looks incorrect, contact your lecturer.');
  return lines.join('\n');
}

// Prevent submitted text from becoming a spreadsheet formula.
function SwirlCell(value) {
  return typeof value === 'string' && /^[\s]*[=+\-@]/.test(value) ? "'" + value : value;
}

if (typeof module !== 'undefined') module.exports = {SwirlSemester, SwirlCsv, SwirlGrade, SwirlIdentity, SwirlFeedback, SwirlCell};
