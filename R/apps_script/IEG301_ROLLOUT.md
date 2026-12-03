# IEG301 automatic-feedback course edition

Version: `ieg301-feedback-v1.1.0`. Both packages contain the new submission form
in all 20 active lessons. Existing installations retain their previous form link
until the student reinstalls the updated packages.

## Before distributing to the class

The lecturer has confirmed a hosted pilot submission was graded and a test email
was received. The repository cannot independently confirm the current Google
settings. Check the private deployment for the intended IEG301 semester dates,
Verified email collection, and the approved class roster email mappings.
Each roster entry must identify the Google account used to submit; keep these
records and scores out of GitHub. Enable LIVE only for approved feedback
recipients. PREVIEW grades without sending email. Do not rerun setupPilot.

Test one lesson from an installed updated package using the approved test
identity. Confirm the form is prefilled, submit it manually, and inspect Audit,
Best and Feedback in the private spreadsheet. The source-level tests do not
prove a live Google trigger or email delivery is currently enabled.

Use IEG301_R_Programming_instructions.html and
IEG301_Exploratory_Data_Analysis_instructions.html for their respective
activities. Copy the relevant HTML into the existing Swirl
activity instructions, preserving its weighting, deadlines and other course
content. Target course: https://elearning.usm.my/sidang2627/course/view.php?id=1941
Swirl activity: https://elearning.usm.my/sidang2627/mod/lesson/view.php?id=16707
The live activity has not been edited by this release.

## Rebuild and verify

```sh
Rscript R/rebuild_swirl_packages.R IEG301
Rscript R/tests/test_IEG301_submission_links.R
```

No IEA514 course files are changed by this release. Assessment questions and
question positions are unchanged; Logic remains out of 32.

## Saved-code fallback

All 20 callbacks save a separate unescaped code file before opening the prefilled
form. The Console prints the backup path and plain form URL. Browser launch
errors leave the saved file intact; save errors print the raw code instead.
These files are private student records, and swirl_submission_codes directories
are ignored by Git. No Apps Script change or trigger reinstall is required.
Students must reinstall the v1.1.0 course bundles to receive this fallback.

## Email-based identification

The current Apps Script grader identifies submissions by the verified Google
respondent email matched to exactly one roster row. Swirl names and legacy
approved aliases do not control grading. Moodle emails remain export mappings.
For existing installations, replace the single-file script with the current
Pilot.gs and save; keep the project, properties and triggers. Do not rerun
setupPilot or reinstall student packages for this server-side change. Resubmit
previously rejected lesson codes as fresh responses after the update.
