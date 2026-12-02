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
