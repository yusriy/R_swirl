# R_swirl
A repo for the modified interactive swirl courses for R courses

Repository: https://github.com/yusriy/R_swirl

`Courses/` contains the teaching material. `R/` contains the grading and export
scripts. Semester submissions, student identities and scores are stored locally
in ignored `results_*` folders.

Read [PRIVACY.md](PRIVACY.md) and enable the commit protection after cloning:

```sh
git config core.hooksPath .githooks
```

The current IEG301 grader is `R/IEG301_grade_semester.R`. It accepts the source
CSV, inclusive start/end dates, output folder and optional private alias/roster
CSVs. It retains the highest submitted lesson score, excludes skipped answers
and uses 32 questions for Logic. `R/IEG301_prepare_elearning_upload.R` prepares
the semester's e-learning import from the private roster and lesson score files.

## IEA514 grading

Use `R/IEA514_grade_semester.R` for the same highest-submitted-score policy across
the 20 IEA514 lessons. Retries have no penalty; correct, unskipped question numbers
are counted once within each submitted record. Scores from separate submissions
are not combined. Logic has 32 assessed questions, matching the current lessons.
The grader checks every denominator against the lesson source and only credits
question numbers that belong to the assessed questions in that lesson.
The older interactive `R/IEA514_result_analysis.R` remains available, but combines
correct answers across submissions; use the semester grader for the current policy.

Run from the project root with R and the `base64enc` and `yaml` packages installed:

```sh
Rscript R/IEA514_grade_semester.R INPUT.csv START_DATE END_DATE RESULTS_DIR [ALIASES.csv] [ROSTER.csv]
```

Dates are inclusive in Asia/Kuala_Lumpur; Google Form timestamps use
`month/day/year hour:minute:second` or the supported `year/month/day ... GMT+8`
format. Keep the source export and use an ignored root folder such as
`results_IEA514_<semester>` for `RESULTS_DIR` and private input files.
Aliases require `submitted_name,canonical_name`; a roster requires `name,email`.
Use `-` for an omitted alias file when supplying a roster. Names must match the
official roster after explicitly approved aliases have been applied.

The grader writes two lesson-score tables, a grading rubric, per-submission and
best scores, decoded logs, an audit and coverage reports. With a roster, it also
identifies non-submitters and keeps a local roster snapshot. All these outputs
contain private information and remain excluded from GitHub.

To prepare the import CSV for the entire roster:

```sh
Rscript R/IEA514_prepare_elearning_upload.R RESULTS_DIR [GRADE_ITEM_MAPPING.csv]
```

This uses the actual roster size, assigns zero to non-submitters and missing
lessons, and rejects invalid scores or unmatched identities. Optional mapping
columns are `lesson,grade_item`, covering all 20 source lessons. Without a mapping,
headers describe the lessons; check the real IEA514 gradebook labels when importing.
The script prepares `IEA514_elearning_upload.csv` locally and does not upload it.

Validate the setup using synthetic data only:

```sh
Rscript R/tests/test_IEA514_grading.R
```

## Google Apps Script pilot

The [automatic grading pilot](R/apps_script/README.md) supports IEG301 and IEA514
with the same highest-submitted-score policy. It creates a separate Google Form
and a private results spreadsheet, checks respondent identities against a private
roster, and prepares individual lesson feedback. Email delivery defaults to
PREVIEW; activation follows a reviewed Google-hosted test. No existing form,
historical student record or e-learning grade is changed by installing the code.

Use the generated `R/apps_script/Pilot.gs` file alone in the Apps Script editor.
Local synthetic checks can be run with `node R/apps_script/test_pilot.js`.
