# R swirl for IEG301 and IEA514, Environmental Forensics
Modified interactive Swirl courses, semester grading scripts and automatic
lesson-feedback tools for IEG301 and IEA514.

Repository: https://github.com/yusriy/R_swirl

`Courses/` contains the teaching material. `R/` contains the grading and export
scripts and the Google Apps Script feedback service. Manual grading records stay
in ignored local `results_*` folders; the feedback deployment stores records in
private Google Forms and Sheets and can send feedback by email. Student records
must never be committed to this public repository.

Read [PRIVACY.md](PRIVACY.md) and enable the commit protection after cloning:

```sh
git config core.hooksPath .githooks
```

## IEG301 course packages and instructions

The automatic-feedback edition covers 11 R Programming lessons and 9 Exploratory
Data Analysis lessons. Its versioned packages are available under
[`ieg301-feedback-v1.1.0`](https://github.com/yusriy/R_swirl/tree/ieg301-feedback-v1.1.0/Courses).
The current packages are also maintained in `Courses/` on `master`:

- [R Programming package](Courses/IEG301_R_Programming_E.swc)
- [Exploratory Data Analysis package](Courses/IEG301_Exploratory_Data_Analysis.swc)

Students must reinstall the updated packages to receive the new form link and
saved-code fallback. Each lesson saves a private submission-code text file in
`swirl_submission_codes` under the student's current R working folder before
opening the prefilled Google Form. If the link fails, the student can open the
plain form and paste the saved code into Submission. Saving the code or opening
the form alone does not submit the work; the student must click Submit.

Separate e-learning instructions include the package links, lesson lists,
submission steps and troubleshooting:

- [R Programming instructions](R/apps_script/IEG301_R_Programming_instructions.html)
- [Exploratory Data Analysis instructions](R/apps_script/IEG301_Exploratory_Data_Analysis_instructions.html)

Copy the relevant HTML into the corresponding activity's source editor.
Repository updates do not edit e-learning automatically. See the
[deployment notes](R/apps_script/IEG301_ROLLOUT.md) before class rollout.
The IEA514 course packages have not received this IEG301 submission-link update.

Rebuild or check the IEG301 bundles from the project root:

```sh
Rscript R/rebuild_swirl_packages.R IEG301
Rscript R/tests/test_IEG301_submission_links.R
```

## IEG301 semester grading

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
PREVIEW. A lecturer-run IEG301 hosted test has confirmed grading and test-email
delivery; this does not confirm the deployment's current mode or class roster.
Before class use, check the approved roster, verified Google email collection,
semester dates and LIVE setting. No existing form,
historical student record or e-learning grade is changed by installing the code.

Use the generated `R/apps_script/Pilot.gs` file alone in the Apps Script editor.
Local synthetic checks can be run with `node R/apps_script/test_pilot.js`.
