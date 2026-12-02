# Student data stays local

This public repository stores swirl teaching materials, grading code and project
documentation. Student identities, emails, matriculation numbers, submissions,
attempt logs, alias mappings, scores, feedback and e-learning upload records must
not be committed.

Store semester inputs and outputs in a root folder named `results_<course>_<semester>`.
These folders and the legacy root `old/` folder are ignored. Keep their backups in
an institution-approved private location. Public educational datasets already used
by the swirl lessons may stay in `Courses/`; do not put student records there.

## Safeguards

- `.gitignore` allows only code, teaching materials and the listed project files.
  Other root files and folders are excluded by default.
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
