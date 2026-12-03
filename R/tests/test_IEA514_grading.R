# Integration checks generate only fictional records in a temporary directory.
# Run from the project root: Rscript R/tests/test_IEA514_grading.R
main <- function() {
  stopifnot(requireNamespace("base64enc", quietly = TRUE),
            requireNamespace("yaml", quietly = TRUE))
  root <- normalizePath(".")
  work <- tempfile("iea514-synthetic-")
  dir.create(work)
  on.exit(unlink(work, recursive = TRUE), add = TRUE)
  run_script <- function(script, args, succeeds = TRUE) {
    output <- suppressWarnings(system2(file.path(R.home("bin"), "Rscript"),
      c("--vanilla", shQuote(file.path(root, script)), vapply(args, shQuote, character(1))),
      stdout = TRUE, stderr = TRUE))
    status <- attr(output, "status")
    if (is.null(status)) status <- 0L
    if ((status == 0L) != succeeds) stop(paste(output, collapse = "\n"))
    invisible(output)
  }
  official <- c("Example Learner One", "Example Learner Two",
                "Example Learner Three", "Example Learner Four")
  roster <- data.frame(name = official,
    email = paste0("example.", seq_along(official), "@example.invalid"))
  roster_path <- file.path(work, "roster.csv")
  aliases_path <- file.path(work, "aliases.csv")
  write.csv(roster, roster_path, row.names = FALSE)
  write.csv(data.frame(submitted_name = "Example One", canonical_name = official[1]),
            aliases_path, row.names = FALSE)
  when <- as.numeric(as.POSIXct("2026-11-25 10:00:00", tz = "Asia/Kuala_Lumpur"))
  records <- function(name, lesson, questions, correct = TRUE, attempt = 1L,
                      skipped = FALSE, at = when, course = "IEA514 R Programming E") {
    data.frame(user = name, course_name = course, lesson_name = lesson,
      question_number = questions, correct = correct, attempt = attempt,
      skipped = skipped, datetime = at)
  }
  csv_text <- function(x) {
    paste0(paste(capture.output(write.csv(x, row.names = FALSE, na = "")),
                 collapse = "\n"), "\n")
  }
  encode <- function(x) base64enc::base64encode(charToRaw(x))
  first <- encode(csv_text(records("Example One", "Basic Building Blocks", c(3, 8))))
  second_records <- rbind(
    records(official[1], "Basic Building Blocks", 10, correct = FALSE),
    records(official[1], "Basic Building Blocks", c(10, 11, 12), attempt = 2L),
    records(official[1], "Basic Building Blocks", 12, attempt = 3L),
    records(official[1], "Basic Building Blocks", 14, skipped = TRUE),
    records(official[1], "Basic Building Blocks", 999))
  second <- encode(csv_text(second_records))
  logic_file <- file.path(root, "Courses/IEA514_R_Programming_E/Logic/lesson.yaml")
  logic <- yaml::read_yaml(logic_file)
  question_positions <- function(lesson) {
    which(vapply(lesson, function(q) {
      q$Class %in% c("cmd_question", "mult_question", "text_question", "script_question") &&
        !identical(q$AnswerTests, "submit_log()")
    }, logical(1))) - 1L
  }
  logic_ids <- question_positions(logic)
  stopifnot(length(logic_ids) == 32L)
  # Check the legacy rubric without executing that interactive analysis script.
  find_assignment <- function(expression, target) {
    if (!is.call(expression) && !is.expression(expression)) return(NULL)
    if (is.call(expression) && identical(expression[[1]], as.name("<-")) &&
        identical(expression[[2]], as.name(target))) return(expression[[3]])
    for (child in as.list(expression)) {
      value <- find_assignment(child, target)
      if (!is.null(value)) return(value)
    }
    NULL
  }
  legacy <- parse(file.path(root, "R/IEA514_result_analysis.R"))
  legacy_ids <- eval(find_assignment(legacy, "ques_logic"), envir = baseenv())
  stopifnot(identical(as.integer(legacy_ids), logic_ids))
  complete_logic <- encode(csv_text(records(official[1], "Logic", logic_ids)))
  vector_records <- rbind(records(official[2], "Vectors", 5),
    records(official[2], "Vectors", 6, skipped = TRUE),
    records(official[2], "Vectors", 7, correct = FALSE))
  vectors <- encode(csv_text(vector_records))
  old_attempt <- encode(csv_text(records(official[2], "Basic Building Blocks", 3,
                                        at = when - 366 * 86400)))
  partial <- encode(paste0(csv_text(records(official[2], "Exploratory_Graphs", c(3, 5),
    course = "IEA514 Exploratory_Data_Analysis")), '"Incomplete'))
  foreign <- encode(csv_text(records(official[1], "Vectors", 5,
                                    course = "IEG301 R Programming E")))
  input <- data.frame(Timestamp = c(rep("11/25/2026 10:00:00", 8),
                                   "11/25/2025 10:00:00"),
    Submission = c(first, paste(second, second), sub("=+$", "", complete_logic),
      paste("Submission:", vectors), old_attempt, partial,
      "No encoded lesson record", foreign, vectors))
  input_path <- file.path(work, "responses.csv")
  write.csv(input, input_path, row.names = FALSE)
  output <- file.path(work, "results_IEA514_example")
  run_script("R/IEA514_grade_semester.R", c(input_path, "2026-09-01", "2026-12-03",
                                         output, aliases_path, roster_path))
  read_output <- function(filename) {
    read.csv(file.path(output, filename), check.names = FALSE, stringsAsFactors = FALSE)
  }
  first_table <- read_output("IEA514_lesson_1.csv")
  second_table <- read_output("IEA514_lesson_2.csv")
  stopifnot(nrow(first_table) == 2L, nrow(second_table) == 2L,
    first_table$`Basic Building Blocks`[first_table$name == official[1]] == 15,
    first_table$Logic[first_table$name == official[1]] == 100,
    abs(first_table$Vectors[first_table$name == official[2]] - 100 / 17) < 1e-9,
    first_table$`Basic Building Blocks`[first_table$name == official[2]] == 0,
    abs(second_table$Exploratory_Graphs[second_table$name == official[2]] - 200 / 46) < 1e-9)
  best <- read_output("IEA514_best_scores.csv")
  stopifnot(sum(best$name == official[1] & best$lesson == "Basic Building Blocks") == 1L)
  missing <- read_output("IEA514_no_matching_submission.csv")
  stopifnot(setequal(missing$name, official[3:4]))
  audit <- read_output("IEA514_submission_audit.csv")
  stopifnot(nrow(audit) == 8L, "Partial recovery" %in% audit$status,
            "Unusable" %in% audit$status, "Recovered formatting" %in% audit$status)
  decoded <- read_output("IEA514_decoded_records.csv")
  stopifnot(all(grepl("^IEA514 ", decoded$course_name)), all(decoded$datetime >= when))
  rubric <- read_output("IEA514_grading_rubric.csv")
  stopifnot(nrow(rubric) == 20L)
  for (i in seq_len(nrow(rubric))) {
    course <- if (rubric$course[i] == "IEA514 R Programming E") {
      "IEA514_R_Programming_E"
    } else "IEA514_Exploratory_Data_Analysis"
    lesson <- if (rubric$lesson[i] == "Matrices and Dataframes") {
      "Matrices_and_Data_Frames"
    } else gsub(" ", "_", rubric$lesson[i], fixed = TRUE)
    source <- yaml::read_yaml(file.path(root, "Courses", course, lesson, "lesson.yaml"))
    stopifnot(rubric$denominator[i] == length(question_positions(source)))
  }
  run_script("R/IEA514_prepare_elearning_upload.R", output)
  upload <- read_output("IEA514_elearning_upload.csv")
  stopifnot(nrow(upload) == 4L, ncol(upload) == 21L,
    identical(upload$Email, roster$email), upload$Logic[1] == 100,
    all(as.matrix(upload[3:4, -1]) == 0), upload$`Basic Building Blocks`[1] == 15)
  mapping <- data.frame(lesson = rev(rubric$lesson),
                        grade_item = paste("Mapped item", seq_len(nrow(rubric))))
  mapping_path <- file.path(work, "grade_items.csv")
  write.csv(mapping, mapping_path, row.names = FALSE)
  run_script("R/IEA514_prepare_elearning_upload.R", c(output, mapping_path))
  mapped <- read_output("IEA514_elearning_upload.csv")
  stopifnot(identical(names(mapped)[-1], mapping$grade_item[match(rubric$lesson, mapping$lesson)]),
            identical(unname(as.matrix(mapped[-1])), unname(as.matrix(upload[-1]))))
  # Verify the roster-only invocation and rejection of unidentified submitters.
  simple <- file.path(work, "simple.csv")
  write.csv(data.frame(Timestamp = "11/25/2026 10:00:00", Submission = second),
            simple, row.names = FALSE)
  run_script("R/IEA514_grade_semester.R", c(simple, "2026-09-01", "2026-12-03",
    file.path(work, "roster_only"), "-", roster_path))
  write.csv(data.frame(Timestamp = "11/25/2026 10:00:00", Submission = first),
            simple, row.names = FALSE)
  run_script("R/IEA514_grade_semester.R", c(simple, "2026-09-01", "2026-12-03",
    file.path(work, "unidentified"), "-", roster_path), succeeds = FALSE)
  # Corrupt scores must fail before writing a new upload file.
  first_table$Logic[1] <- NA_real_
  write.csv(first_table, file.path(output, "IEA514_lesson_1.csv"), row.names = FALSE)
  run_script("R/IEA514_prepare_elearning_upload.R", output, succeeds = FALSE)
  first_table$Logic[1] <- 101
  write.csv(first_table, file.path(output, "IEA514_lesson_1.csv"), row.names = FALSE)
  run_script("R/IEA514_prepare_elearning_upload.R", output, succeeds = FALSE)
  cat("IEA514 checks passed: highest submission, retries/skips, aliases, semester/course boundaries,\n",
      "partial-record recovery, all 20 lesson denominators, roster zeros, mapping and invalid-input rejection.\n", sep = "")
}
main()
