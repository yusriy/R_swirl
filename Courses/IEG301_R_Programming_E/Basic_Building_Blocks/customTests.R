# Put custom tests in this file.
      
# Uncommenting the following line of code will disable
# auto-detection of new variables and thus prevent swirl from
# executing every command twice, which can slow things down.
      
# AUTO_DETECT_NEWVAR <- FALSE
      
# However, this means that you should detect user-created
# variables when appropriate. The answer test, creates_new_var()
# can be used for for the purpose, but it also re-evaluates the
# expression which the user entered, so care must be taken.

# Get the swirl state
getState <- function(){
  # Whenever swirl is running, its callback is at the top of its call stack.
  # Swirl's state, named e, is stored in the environment of the callback.
  environment(sys.function(1))$e
}

# Retrieve the log from swirl's state
getLog <- function(){
  getState()$log
}

submit_log <- function(){
  
  # IEG301 automatic-feedback form; keep the Submission entry parameter.
  pre_fill_link <- "https://docs.google.com/forms/d/e/1FAIpQLSfcBFkHueIHoIsoV-W91APtRknVwlA33FEOa7_--lyYqwNozw/viewform?entry.457642984="
  
  # Do not edit the code below
  if(!grepl("=$", pre_fill_link)){
    pre_fill_link <- paste0(pre_fill_link, "=")
  }
  
  p <- function(x, p, f, l = length(x)){if(l < p){x <- c(x, rep(f, p - l))};x}
  
  temp <- tempfile()
  on.exit(unlink(temp), add = TRUE)
  log_ <- getLog()
  nrow_ <- max(unlist(lapply(log_, length)))
  log_tbl <- data.frame(user = rep(log_$user, nrow_),
                        course_name = rep(log_$course_name, nrow_),
                        lesson_name = rep(log_$lesson_name, nrow_),
                        question_number = p(log_$question_number, nrow_, NA),
                        correct = p(log_$correct, nrow_, NA),
                        attempt = p(log_$attempt, nrow_, NA),
                        skipped = p(log_$skipped, nrow_, NA),
                        datetime = p(log_$datetime, nrow_, NA),
                        stringsAsFactors = FALSE)
  write.csv(log_tbl, file = temp, row.names = FALSE)
  encoded_log <- base64enc::base64encode(temp)
  # Save the unescaped code before attempting to open the browser.
  # Each submission gets its own file; no student name is used in the filename.
  plain_form <- sub("\\?.*$", "", pre_fill_link)
  backup <- tryCatch({
    folder <- file.path(getwd(), "swirl_submission_codes")
    if (!dir.exists(folder) && !dir.create(folder, recursive = TRUE, showWarnings = FALSE)) {
      stop("Cannot create the submission-code folder.")
    }
    label <- gsub("[^A-Za-z0-9_-]", "_", paste(log_$course_name, log_$lesson_name, sep = "_"))
    path <- tempfile(pattern = paste0(label, "_", format(Sys.time(), "%Y%m%d-%H%M%S"), "_"),
                     tmpdir = folder, fileext = ".txt")
    writeLines(encoded_log, path, useBytes = TRUE)
    normalizePath(path, winslash = "/", mustWork = TRUE)
  }, error = function(e) {
    message("Could not save a backup file. Copy the submission code below before closing R:")
    message(encoded_log)
    NULL
  })
  if (!is.null(backup)) message("Submission code saved to: ", backup)
  message("If the form is blank or shows Bad Request, open: ", plain_form)
  message("Paste the entire saved text-file contents into Submission, without editing, then click Submit.")
  message("Keep this file private: it contains your name and lesson record.")
  message("The form will open with your lesson log filled in. Sign in with the Google account registered with your lecturer and click Submit.")
  message("Opening the form alone does not submit the log. Feedback is emailed when the feedback service is enabled.")
  tryCatch(
    browseURL(paste0(pre_fill_link, utils::URLencode(encoded_log, reserved = TRUE))),
    error = function(e) message("Could not open the browser. Use the plain form link and saved code above.")
  )
  # Preserve the submission prompt's historical ungraded return value.
  invisible(NULL)
}
