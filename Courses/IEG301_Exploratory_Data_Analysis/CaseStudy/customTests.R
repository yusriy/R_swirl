# So swirl does not repeat execution of plot commands
AUTO_DETECT_NEWVAR <- FALSE

# Returns TRUE if e$expr matches any of the expressions given
# (as characters) in the argument.
ANY_of_exprs <- function(...){
  e <- get("e", parent.frame())
  any(sapply(c(...), function(expr)omnitest(expr)))
}

equiv_val <- function(correctVal){
  e <- get("e", parent.frame()) 
  #print(paste("User val is ",e$val,"Correct ans is ",correctVal))
  isTRUE(all.equal(correctVal,e$val))
  
}

obliterate <- function(vName){
  e <- get("e", parent.frame())
#     print(paste("Hello from obliterate",vName,sep=" "))
#     if(exists(vName,envir=globalenv()))print(paste(vName," exists"))
#     else print(paste(vName," doesn't exist"))
  suppressWarnings(try(rm(list=c(vName),envir=globalenv()),silent=TRUE))
#     if(exists(vName,envir=globalenv()))print(paste(vName," exists"))
#     else print(paste(vName," doesn't exist"))
  idx <- which(names(e$snapshot)==vName)
#      print(paste("Hello from obliterate idx of ",vName," is ",idx,sep=" "))
  suppressWarnings(try(e$snapshot <- e$snapshot[-idx],silent=TRUE))
  return(TRUE)
}

# Get the swirl state
getState <- function(){
  # Whenever swirl is running, its callback is at the top of its call stack.
  # Swirl's state, named e, is stored in the environment of the callback.
  environment(sys.function(1))$e
}

# Get the value which a user either entered directly or was computed
# by the command he or she entered.
getVal <- function(){
  getState()$val
}

# Get the last expression which the user entered at the R console.
getExpr <- function(){
  getState()$expr
}

coursera_on_demand <- function(){
  selection <- getState()$val
  if(selection == "Yes"){
    email <- readline("What is your email address? ")
    token <- readline("What is your assignment token? ")
    
    payload <- sprintf('{  
      "assignmentKey": "BEPieK8gEeWxaw7Jay15BQ",
      "submitterEmail": "%s",  
      "secret": "%s",  
      "parts": {  
        "G5iV8": {  
          "output": "correct"  
        }  
      }  
    }', email, token)
    url <- 'https://www.coursera.org/api/onDemandProgrammingScriptSubmissions.v1'
  
    respone <- httr::POST(url, body = payload)
    if(respone$status_code >= 200 && respone$status_code < 300){
      message("Grade submission succeeded!")
    } else {
      message("Grade submission failed.")
      message("Press ESC if you want to exit this lesson and you")
      message("want to try to submit your grade at a later time.")
      return(FALSE)
    }
  }
  TRUE
}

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
