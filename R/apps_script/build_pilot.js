// Produce the single file to paste into an empty Google Apps Script project.
const fs = require('node:fs');
const path = require('node:path');
const directory = __dirname;
const code = ['// Generated pilot bundle. Use this file alone in the Apps Script editor.\n']
  .concat(['Rubric.gs', 'SwirlCore.js', 'Code.gs'].map(name => fs.readFileSync(path.join(directory, name), 'utf8')))
  .join('\n');
fs.writeFileSync(path.join(directory, 'Pilot.gs'), code);
console.log('Built Pilot.gs; email delivery defaults to PREVIEW.');
