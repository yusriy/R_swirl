# Prepare a CSV for manual Moodle grade import; this script does not upload it.
# Rscript R/IEA514_prepare_elearning_upload.R RESULTS_DIR [GRADE_ITEM_MAPPING.csv]
# Optional mapping: lesson,grade_item. Every source lesson must appear exactly once.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1L || length(args) > 2L) {
  stop("Supply the private semester results folder and, optionally, a grade-item mapping CSV.")
}
folder <- args[1]
roster <- read.csv(file.path(folder, "IEA514_roster.csv"),
                   check.names = FALSE, stringsAsFactors = FALSE)
tables <- lapply(1:2, function(i) {
  read.csv(file.path(folder, paste0("IEA514_lesson_", i, ".csv")),
           check.names = FALSE, stringsAsFactors = FALSE)
})
stopifnot(all(c("name", "email") %in% names(roster)), nrow(roster) > 0L)
valid_emails <- function(x) {
  !anyNA(x) && all(nzchar(trimws(x))) && !anyDuplicated(tolower(trimws(x)))
}
if (!valid_emails(roster$email)) stop("Roster emails must be present and unique.")
for (table in tables) {
  stopifnot(all(c("name", "email") %in% names(table)))
  if (!valid_emails(table$email) || any(!table$email %in% roster$email)) {
    stop("Score-table identities must be unique and match the roster emails exactly.")
  }
}
if (!setequal(tables[[1]]$email, tables[[2]]$email)) {
  stop("The two lesson tables must contain the same submitters.")
}
lessons <- c("Basic Building Blocks", "Workspace and Files", "Sequences of Numbers",
  "Vectors", "Missing Values", "Subsetting Vectors", "Matrices and Dataframes",
  "Logic", "Looking at Data", "Dates and Times", "Base Graphics",
  "Principles_of_Analytic_Graphs", "Exploratory_Graphs", "Graphics_Devices_in_R",
  "Plotting_Systems", "Base_Plotting_System", "Hierarchical_Clustering",
  "K_Means_Clustering", "Dimension_Reduction", "CaseStudy")
actual <- unlist(lapply(tables, function(table) setdiff(names(table), c("name", "email"))),
                 use.names = FALSE)
if (anyDuplicated(actual) || !setequal(actual, lessons)) {
  stop("The lesson tables must contain exactly the 20 expected IEA514 lessons.")
}
upload <- data.frame(Email = roster$email, check.names = FALSE)
for (lesson in lessons) {
  table <- tables[[which(vapply(tables, function(x) lesson %in% names(x), logical(1)))]]
  values <- table[[lesson]]
  if (!is.numeric(values) || anyNA(values) || any(!is.finite(values)) ||
      any(values < 0 | values > 100)) {
    stop("Missing, non-numeric or out-of-range score for lesson: ", lesson)
  }
  marks <- values[match(roster$email, table$email)]
  upload[[lesson]] <- ifelse(is.na(marks), 0, marks)
}
# Default headers describe the lessons. Match them to the real gradebook items
# during import, or supply a mapping exported/prepared from that gradebook.
grade_items <- gsub("_", " ", lessons, fixed = TRUE)
if (length(args) == 2L) {
  mapping <- read.csv(args[2], check.names = FALSE, stringsAsFactors = FALSE)
  stopifnot(all(c("lesson", "grade_item") %in% names(mapping)),
            nrow(mapping) == length(lessons), !anyDuplicated(mapping$lesson),
            setequal(mapping$lesson, lessons), !anyNA(mapping$grade_item),
            all(nzchar(trimws(mapping$grade_item))), !anyDuplicated(mapping$grade_item),
            !"Email" %in% mapping$grade_item)
  grade_items <- mapping$grade_item[match(lessons, mapping$lesson)]
}
names(upload) <- c("Email", grade_items)
non_submitters <- !roster$email %in% tables[[1]]$email
stopifnot(nrow(upload) == nrow(roster), ncol(upload) == 21L,
          all(as.matrix(upload[non_submitters, -1, drop = FALSE]) == 0))
write.csv(upload, file.path(folder, "IEA514_elearning_upload.csv"), row.names = FALSE)
cat("Prepared", nrow(roster) * length(lessons), "lesson grades for", nrow(roster),
    "students, including all-zero rows for", sum(non_submitters), "non-submitters.\n")
