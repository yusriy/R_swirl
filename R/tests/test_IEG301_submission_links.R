# Check every active callback, URL encoding and bundled/source consistency.
# This opens no browser and submits no form; all lesson records are fictional.
main <- function() {
  stopifnot(requireNamespace("yaml", quietly = TRUE), requireNamespace("base64enc", quietly = TRUE))
  target <- paste0("https://docs.google.com/forms/d/e/",
    "1FAIpQLSfcBFkHueIHoIsoV-W91APtRknVwlA33FEOa7_--lyYqwNozw/",
    "viewform?entry.457642984=")
  sandbox <- tempfile("submission-fallback-test-")
  dir.create(sandbox)
  on.exit(unlink(sandbox, recursive = TRUE), add = TRUE)
  count <- 0L
  for (course in c("IEG301_R_Programming_E", "IEG301_Exploratory_Data_Analysis")) {
    folder <- file.path("Courses", course)
    manifest <- readLines(file.path(folder, "MANIFEST"), warn = FALSE)
    manifest <- manifest[nzchar(manifest)]
    expected <- if (grepl("R_Programming", course)) 11L else 9L
    stopifnot(length(manifest) == expected)
    pack <- readRDS(paste0(folder, ".swc"))
    stopifnot(identical(pack$name, course))
    for (item in pack$files) {
      file <- file.path(folder, paste(item$path, collapse = "/"))
      stopifnot(identical(item$raw_file, readBin(file, "raw", n = file.info(file)$size)))
    }
    for (name in manifest) {
      lesson <- yaml::read_yaml(file.path(folder, name, "lesson.yaml"))
      assessed <- which(vapply(lesson, function(q) {
        q$Class %in% c("cmd_question", "mult_question", "text_question", "script_question") &&
          !identical(q$AnswerTests, "submit_log()")
      }, logical(1))) - 1L
      stopifnot(length(assessed) > 0L, identical(tail(lesson, 1)[[1]]$AnswerTests, "submit_log()"))
      if (name == "Logic") stopifnot(length(assessed) == 32L)
      env <- new.env(parent = baseenv())
      env$write.csv <- utils::write.csv
      work <- file.path(sandbox, course, name)
      dir.create(work, recursive = TRUE)
      env$getwd <- function() work
      sys.source(file.path(folder, name, "customTests.R"), envir = env)
      # Unicode and URL punctuation exercise the complete encoded-log round trip.
      log <- list(user = "Example Learner + / \u00e9", course_name = lesson[[1]]$Course,
        lesson_name = lesson[[1]]$Lesson, question_number = assessed,
        correct = rep(TRUE, length(assessed)), attempt = rep(1L, length(assessed)),
        skipped = rep(FALSE, length(assessed)), datetime = rep(1795564800, length(assessed)))
      env$getLog <- function() log
      env$browseURL <- function(url) { env$opened <- url; invisible(NULL) }
      suppressMessages(result <- env$submit_log())
      stopifnot(is.null(result), startsWith(env$opened, target))
      encoded <- substring(env$opened, nchar(target) + 1L)
      stopifnot(!grepl("[+=/]", encoded), !grepl("[[:space:]]", env$opened))
      text <- rawToChar(base64enc::base64decode(utils::URLdecode(encoded)))
      decoded <- read.csv(text = text, colClasses = "character", check.names = FALSE)
      stopifnot(nrow(decoded) == length(assessed), all(decoded$user == log$user),
                all(decoded$course_name == log$course_name),
                identical(as.integer(decoded$question_number), assessed),
                all(decoded$correct == "TRUE"), all(decoded$skipped == "FALSE"))
      # The backup is the exact unescaped form value and survives a browser error.
      saved <- list.files(file.path(work, "swirl_submission_codes"), full.names = TRUE)
      stopifnot(length(saved) == 1L,
                identical(readLines(saved), utils::URLdecode(encoded)),
                !grepl("Example", basename(saved)))
      env$browseURL <- function(url) stop("Simulated browser failure")
      suppressMessages(result <- env$submit_log())
      saved <- list.files(file.path(work, "swirl_submission_codes"), full.names = TRUE)
      stopifnot(is.null(result), length(saved) == 2L,
                all(vapply(saved, function(p) identical(readLines(p), utils::URLdecode(encoded)), logical(1))))
      # A failed backup must still leave a copyable code and try opening the form.
      blocker <- file.path(work, "not-a-directory")
      writeLines("test", blocker)
      env$getwd <- function() blocker
      env$opened <- NULL
      env$browseURL <- function(url) { env$opened <- url; invisible(NULL) }
      messages <- character()
      result <- withCallingHandlers(env$submit_log(), message = function(m) {
        messages <<- c(messages, conditionMessage(m)); invokeRestart("muffleMessage")
      })
      stopifnot(is.null(result), startsWith(env$opened, target),
                any(grepl("Could not save a backup file", messages, fixed = TRUE)),
                any(trimws(messages) == utils::URLdecode(encoded)))
      count <- count + 1L
    }
  }
  stopifnot(count == 20L)
  cat("Passed all 20 callbacks, saved-code recovery, browser/write failures, Unicode/URL encoding and both course bundles.\n")
}
main()
