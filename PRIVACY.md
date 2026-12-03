# Student records stay out of the public repository

This public repository stores swirl teaching materials, grading code and project
documentation. Student identities, emails, matriculation numbers, submissions,
attempt logs, alias mappings, scores, feedback and e-learning upload records must
not be committed.

## Where private records are stored

For manual grading, store semester inputs and outputs in a root folder named
`results_<course>_<semester>`.
These folders and the legacy root `old/` folder are ignored. Keep their backups in
an institution-approved private location. Public educational datasets already used
by the swirl lessons may stay in `Courses/`; do not put student records there.

The automatic-feedback service also stores student information outside the local
project: submissions and verified respondent emails in Google Forms, and the
roster, lesson records, scores, audit, feedback queue and
exports in its private Google Sheets deployment. In LIVE mode it emails lesson
feedback to approved verified respondent addresses. PREVIEW mode still processes
and stores records; it only prevents feedback email delivery. Keep the results
spreadsheet and staff access restricted, while granting the submission form only
the responder access needed by the class. Keep deployment file IDs and account
configuration in private installation records and Apps Script properties.

The updated IEG301 packages save a separate submission-code text file in
`swirl_submission_codes` within the student's current R working folder. If saving
fails, the code is printed in the R Console instead. These codes contain names
and lesson records. Base64 encoding is not encryption: treat saved codes,
Console copies and prefilled URLs as private records. Do not post them in GitHub
issues, screenshots or public messages. Prefilled URLs may also remain in browser
history. A plain responder-form URL without a student's code is intentionally
shareable with students; it does not expose the private results spreadsheet.

The code does not automatically delete saved student-side backups or set a
retention period for the Google records. Manage access, retention and deletion
according to the institution's requirements. Updating the public code does not
remove existing local files, cloud records or previously sent emails.

## Safeguards

- `.gitignore` allows only code, teaching materials and the listed project files.
  Other root files and folders are excluded by default. Generated
  `swirl_submission_codes` directories are ignored at every depth; the commit
  checker also rejects these directories if someone force-adds them.
- The commit hook checks the exact staged files, including the contents of swirl
  course packages. It rejects private record paths, recognizable student tables,
  encoded swirl submissions, USM student email addresses and credentials.
  Python 3 and R are required; course packages are inspected as data without
  running their teaching scripts.
- The check does not identify every possible personal name or identifier in prose
  or binary datasets. Review staged changes before each push, and use synthetic
  examples when documenting problems.

Enable the shared hook after cloning this repository:

```sh
git config core.hooksPath .githooks
```

Before committing or pushing, review and check:

```sh
git status --short
git diff --cached --stat
python3 tools/check_repository_privacy.py
```

Ignoring or untracking a file does not erase previous Git revisions or copies
already downloaded. Removing previously published student data from history
requires a separately reviewed history cleanup and coordination with other clones.

## Reproducible grading

Commit the grading code and rubric changes, then tag the code version used for a
semester. Save that version identifier alongside the private grading notes and
upload receipt. Do not include students' names or marks in commit messages or tags.

For automatic feedback, also record the package version and private deployment
configuration used for the semester. A Git tag identifies the public source and
bundles; it does not capture the installed Apps Script version, private roster,
semester settings or PREVIEW/LIVE state. The saved-code fallback is included in
`ieg301-feedback-v1.1.0`.

The automatic grader attributes each submission to its verified Google respondent
email matched to one private roster row. Typed Swirl names remain in the source
logs but are not used to authenticate or match the student. The legacy alias
column may remain in existing spreadsheets but is ignored by this grader.
Moodle email is a private export mapping, not a substitute for verified sign-in.
The separate manual semester graders retain their existing name/alias rules.
