# Grade an IEA514 Google Forms CSV using the project's lesson denominators.
# Run from the project root:
# Rscript R/IEA514_grade_semester.R INPUT.csv START_DATE END_DATE OUTPUT_DIR [ALIASES.csv] [ROSTER.csv]
# Dates are inclusive local dates in Asia/Kuala_Lumpur. Keep the original export.
# Use - for an omitted alias file when supplying a roster as the sixth argument.
# Keep inputs and outputs in an ignored results_IEA514_<semester> folder.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 4L || length(args) > 6L) stop("Supply input CSV, start date, end date and output directory.")
if (!requireNamespace("base64enc", quietly = TRUE)) stop("Install base64enc first.")
if (!requireNamespace("yaml", quietly = TRUE)) stop("Install yaml first.")
tz <- "Asia/Kuala_Lumpur"
start <- as.POSIXct(args[2], tz = tz)
end_exclusive <- as.POSIXct(as.Date(args[3]) + 1, tz = tz)
if (is.na(start) || is.na(end_exclusive) || start >= end_exclusive) stop("Invalid dates.")
output <- args[4]
dir.create(output, recursive = TRUE, showWarnings = FALSE)
input <- read.csv(args[1], check.names = FALSE, stringsAsFactors = FALSE)
stopifnot(all(c("Timestamp", "Submission") %in% names(input)))
if (!"source_row" %in% names(input)) input$source_row <- seq_len(nrow(input)) + 1L
parse_timestamp <- function(x) {
  result <- as.POSIXct(rep(NA_character_, length(x)), tz = tz)
  for (fmt in c("%m/%d/%Y %H:%M:%S", "%Y/%m/%d %I:%M:%S %p GMT+8")) {
    missing <- is.na(result)
    result[missing] <- as.POSIXct(x[missing], format = fmt, tz = tz)
  }
  result
}
submitted <- parse_timestamp(input$Timestamp)
if (anyNA(submitted)) stop("Unrecognised form timestamps. Nothing has been graded.")
in_scope <- submitted >= start & submitted < end_exclusive
semester <- input[in_scope, , drop = FALSE]
semester$submitted_local <- format(submitted[in_scope], "%Y-%m-%d %H:%M:%S", tz = tz)
if (!nrow(semester)) stop("No submissions in the requested semester.")
write.csv(semester[, c("Timestamp", "Submission", "source_row")],
          file.path(output, "IEA514_semester_source.csv"), row.names = FALSE, na = "")

# These denominators and lesson order match R/IEA514_result_analysis.R.
rubric <- data.frame(
  course = c(rep("IEA514 R Programming E", 11), rep("IEA514 Exploratory_Data_Analysis", 9)),
  lesson = c("Basic Building Blocks", "Workspace and Files", "Sequences of Numbers",
    "Vectors", "Missing Values", "Subsetting Vectors", "Matrices and Dataframes",
    "Logic", "Looking at Data", "Dates and Times", "Base Graphics",
    "Principles_of_Analytic_Graphs", "Exploratory_Graphs", "Graphics_Devices_in_R",
    "Plotting_Systems", "Base_Plotting_System", "Hierarchical_Clustering",
    "K_Means_Clustering", "Dimension_Reduction", "CaseStudy"),
  denominator = c(20, 21, 14, 17, 12, 24, 21, 32, 13, 26, 19,
                  10, 46, 14, 19, 39, 27, 32, 35, 67), stringsAsFactors = FALSE)
rubric$key <- paste(rubric$course, rubric$lesson, sep = "::")
# Use the lesson sources as an independent check on denominators and question IDs.
# The initial metadata block is not part of swirl's numbered lesson questions.
question_ids <- setNames(lapply(seq_len(nrow(rubric)), function(i) {
  course_folder <- if (rubric$course[i] == "IEA514 R Programming E") {
    "IEA514_R_Programming_E"
  } else "IEA514_Exploratory_Data_Analysis"
  lesson_folder <- if (rubric$lesson[i] == "Matrices and Dataframes") {
    "Matrices_and_Data_Frames"
  } else gsub(" ", "_", rubric$lesson[i], fixed = TRUE)
  path <- file.path("Courses", course_folder, lesson_folder, "lesson.yaml")
  if (!file.exists(path)) stop("Run from the project root; missing lesson source: ", path)
  lesson <- yaml::read_yaml(path)
  stopifnot(identical(lesson[[1]]$Class, "meta"))
  ids <- which(vapply(lesson, function(question) {
    question$Class %in% c("cmd_question", "mult_question", "text_question", "script_question") &&
      !identical(question$AnswerTests, "submit_log()")
  }, logical(1))) - 1L
  if (length(ids) != rubric$denominator[i]) {
    stop("Lesson source and denominator disagree for ", rubric$lesson[i],
         "; review and version the rubric before grading.")
  }
  ids
}), rubric$key)
aliases <- data.frame(submitted_name = character(), canonical_name = character())
if (length(args) >= 5L && args[5] != "-") {
  aliases <- read.csv(args[5], stringsAsFactors = FALSE)
}
stopifnot(all(c("submitted_name", "canonical_name") %in% names(aliases)),
          !anyDuplicated(aliases$submitted_name))
canonical <- function(name) {
  match_id <- match(name, aliases$submitted_name)
  replace <- !is.na(match_id)
  name[replace] <- aliases$canonical_name[match_id[replace]]
  name
}
header <- c("user", "course_name", "lesson_name", "question_number", "correct",
            "attempt", "skipped", "datetime")
logs <- list()
audit <- list()
for (i in seq_len(nrow(semester))) {
  raw <- semester$Submission[i]
  # Extract complete encoded tokens from a URL, console paste or plain payload.
  tokens <- unique(regmatches(raw, gregexpr("InVzZXIi[A-Za-z0-9+/]*={0,2}", raw))[[1]])
  accepted <- 0L
  discarded <- 0L
  errors <- character()
  people <- character()
  lessons <- character()
  normalized <- length(tokens) != 1L || !identical(trimws(raw), tokens[1])
  if (!length(tokens)) errors <- "No encoded lesson record"
  for (j in seq_along(tokens)) {
    token <- tokens[j]
    padding <- (4L - nchar(token) %% 4L) %% 4L
    if (padding) normalized <- TRUE
    token <- paste0(token, paste(rep("=", padding), collapse = ""))
    decoded <- tryCatch(rawToChar(base64enc::base64decode(token)), error = identity)
    if (inherits(decoded, "error")) {
      errors <- c(errors, conditionMessage(decoded)); next
    }
    # A cut-off paste may contain a valid prefix of complete CSV records.
    # Keep only newline-terminated records; never invent a missing final field.
    if (!grepl("\n$", decoded)) {
      decoded <- sub("[^\n]*$", "", decoded)
      discarded <- discarded + 1L
    }
    records <- tryCatch(read.csv(text = decoded, check.names = FALSE,
      colClasses = "character", na.strings = c("NA", ""), fill = FALSE), error = identity)
    if (inherits(records, "error") || !identical(names(records), header)) {
      errors <- c(errors, "Unrecognised or damaged decoded CSV"); next
    }
    key <- paste(records$course_name, records$lesson_name, sep = "::")
    required <- !is.na(records$user) & nzchar(trimws(records$user)) &
      key %in% rubric$key & !is.na(suppressWarnings(as.integer(records$question_number))) &
      !is.na(suppressWarnings(as.numeric(records$datetime)))
    if (any(!required)) discarded <- discarded + sum(!required)
    records <- records[required, , drop = FALSE]
    if (!nrow(records)) next
    recorded_at <- as.POSIXct(as.numeric(records$datetime), origin = "1970-01-01", tz = tz)
    valid_dates <- recorded_at >= start & recorded_at < end_exclusive
    if (any(!valid_dates)) {
      errors <- c(errors, "Attempt records outside the semester excluded")
      discarded <- discarded + sum(!valid_dates)
      records <- records[valid_dates, , drop = FALSE]
    }
    if (!nrow(records)) next
    records$source_row <- semester$source_row[i]
    records$payload <- j
    records$submitted_local <- semester$submitted_local[i]
    records$name <- canonical(trimws(records$user))
    records$question_number <- as.integer(records$question_number)
    records$datetime <- as.numeric(records$datetime)
    people <- c(people, unique(records$name))
    lessons <- c(lessons, unique(records$lesson_name))
    logs[[length(logs) + 1L]] <- records
    accepted <- accepted + nrow(records)
  }
  if (!length(tokens)) {
    person <- regmatches(raw, regexpr("What shall I call you\\? [^\n\r]+", raw))
    if (length(person)) people <- sub("What shall I call you\\? ", "", person)
  }
  status <- if (!accepted) "Unusable" else if (discarded) "Partial recovery" else
    if (normalized) "Recovered formatting" else "Decoded"
  audit[[i]] <- data.frame(source_row = semester$source_row[i],
    submitted_local = semester$submitted_local[i], name = paste(unique(people), collapse = "; "),
    lesson = paste(unique(lessons), collapse = "; "), status = status,
    decoded_records = accepted, discarded_records = discarded,
    detail = paste(unique(errors), collapse = "; "), stringsAsFactors = FALSE)
}
if (!length(logs)) stop("No valid in-semester records.")
decoded <- do.call(rbind, logs)
submission_audit <- do.call(rbind, audit)
# Repeated pastes of the same token within a form response cannot add points.
decoded <- unique(decoded)
decoded$key <- paste(decoded$course_name, decoded$lesson_name, sep = "::")
groups <- split(seq_len(nrow(decoded)), paste(decoded$source_row, decoded$payload,
  decoded$name, decoded$key, sep = "|"))
attempts <- do.call(rbind, lapply(groups, function(ids) {
  d <- decoded[ids, , drop = FALSE]
  r <- rubric[match(d$key[1], rubric$key), ]
  credited <- d$correct %in% "TRUE" & d$skipped %in% "FALSE" &
    d$question_number %in% question_ids[[r$key]]
  count <- length(unique(d$question_number[credited]))
  score <- count / r$denominator * 100
  if (score > 100) stop("Score exceeds 100. Inspect source row ", d$source_row[1])
  data.frame(name = d$name[1], submitted_name = d$user[1], course = r$course,
    lesson = r$lesson, correct_questions = count, total_questions = r$denominator,
    score = score, source_row = d$source_row[1], submitted_local = d$submitted_local[1],
    first_attempt_local = format(as.POSIXct(min(d$datetime), origin = "1970-01-01", tz = tz), tz = tz),
    last_attempt_local = format(as.POSIXct(max(d$datetime), origin = "1970-01-01", tz = tz), tz = tz),
    stringsAsFactors = FALSE)
}))
# User policy: highest submitted score for each lesson after approved name merges.
attempts <- attempts[order(attempts$name, attempts$course, attempts$lesson,
  -attempts$score, attempts$source_row), ]
best <- attempts[!duplicated(attempts[, c("name", "course", "lesson")]), ]
names_user <- sort(unique(decoded$name))
roster <- NULL
if (length(args) >= 6L && args[6] != "-") {
  roster <- read.csv(args[6], stringsAsFactors = FALSE)
  stopifnot(all(c("name", "email") %in% names(roster)), !anyDuplicated(roster$name),
            !anyNA(roster$name), all(nzchar(trimws(roster$name))),
            !anyNA(roster$email), all(nzchar(trimws(roster$email))),
            !anyDuplicated(tolower(trimws(roster$email))))
  if (any(!names_user %in% roster$name)) stop("An identified submitter is absent from the roster.")
  roster_output <- file.path(output, "IEA514_roster.csv")
  if (!identical(normalizePath(args[6]), normalizePath(roster_output, mustWork = FALSE))) {
    write.csv(roster, roster_output, row.names = FALSE)
  }
}
add_email <- function(table) {
  if (is.null(roster)) return(table)
  data.frame(name = table$name, email = roster$email[match(table$name, roster$name)],
             table[, setdiff(names(table), "name"), drop = FALSE], check.names = FALSE)
}
tables <- list()
for (course_id in 1:2) {
  r <- rubric[rubric$course == unique(rubric$course)[course_id], ]
  table <- data.frame(name = names_user, stringsAsFactors = FALSE)
  for (lesson in r$lesson) {
    marks <- best[best$course == r$course[1] & best$lesson == lesson, ]
    score <- marks$score[match(names_user, marks$name)]
    table[[lesson]] <- ifelse(is.na(score), 0, score)
  }
  table <- add_email(table)
  tables[[course_id]] <- table
  write.csv(table, file.path(output, paste0("IEA514_lesson_", course_id, ".csv")), row.names = FALSE)
}
coverage <- do.call(rbind, lapply(names_user, function(name) {
  b <- best[best$name == name, ]
  keys <- paste(b$course, b$lesson, sep = "::")
  data.frame(name = name, lessons_submitted = nrow(b),
    lessons_with_full_project_score = sum(abs(b$score - 100) < 1e-9),
    missing_lessons = paste(rubric$lesson[!rubric$key %in% keys], collapse = "; "),
    stringsAsFactors = FALSE)
}))
write.csv(add_email(attempts), file.path(output, "IEA514_submission_scores.csv"), row.names = FALSE)
write.csv(add_email(best), file.path(output, "IEA514_best_scores.csv"), row.names = FALSE)
write.csv(add_email(coverage), file.path(output, "IEA514_submission_coverage.csv"), row.names = FALSE)
if (!is.null(roster)) write.csv(roster[!roster$name %in% names_user, ],
  file.path(output, "IEA514_no_matching_submission.csv"), row.names = FALSE)
write.csv(submission_audit, file.path(output, "IEA514_submission_audit.csv"), row.names = FALSE)
write.csv(decoded, file.path(output, "IEA514_decoded_records.csv"), row.names = FALSE, na = "")
write.csv(rubric[, c("course", "lesson", "denominator")],
          file.path(output, "IEA514_grading_rubric.csv"), row.names = FALSE)
if (nrow(aliases)) write.csv(aliases, file.path(output, "IEA514_name_aliases.csv"), row.names = FALSE)
cat("In-semester submissions:", nrow(semester), "\nStudents after approved merges:",
    length(names_user), "\nUsable submissions:", sum(submission_audit$decoded_records > 0),
    "\nAudit status:\n")
print(table(submission_audit$status))
cat("Coverage:\n")
print(coverage[, 1:3], row.names = FALSE)
