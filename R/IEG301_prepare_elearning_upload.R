# Prepare all 32 enrolled students for Moodle's CSV grade import.
# Run from the project root after IEG301_grade_semester.R.
folder <- "results_IEG301_sem1_2026_2027"
roster <- read.csv(file.path(folder, "IEG301_roster.csv"), check.names = FALSE)
first <- read.csv(file.path(folder, "IEG301_lesson_1.csv"), check.names = FALSE)
second <- read.csv(file.path(folder, "IEG301_lesson_2.csv"), check.names = FALSE)
stopifnot(!anyDuplicated(roster$email), !anyDuplicated(first$email),
          !anyDuplicated(second$email), setequal(first$email, second$email),
          all(first$email %in% roster$email))
upload <- data.frame(Email = roster$email, check.names = FALSE)
for (table in list(first, second)) {
  for (lesson in setdiff(names(table), c("name", "email"))) {
    marks <- table[[lesson]][match(roster$email, table$email)]
    upload[[lesson]] <- ifelse(is.na(marks), 0, marks)
  }
}
# Use the exact existing e-learning grade-item labels, including its spelling.
names(upload) <- c("Email", "Basic Building Blocks", "Workspace and Files",
  "Sequences of Numbers", "Vectors", "Missing Values", "Subsetting Vectors",
  "Matrices and Dataframes", "Logic", "Looking at Data", "Dates and Times",
  "Base Graphics", "Principles of Analytic Graphs", "Exploratory Graphs",
  "Graphic Devices", "Plotting Systems", "Base Plotting System",
  "Hierarchical Clustering", "K Means Clustering", "Dimensions Reduction", "CaseStudy")
stopifnot(nrow(upload) == 32L, ncol(upload) == 21L,
  all(as.matrix(upload[-1]) >= 0), all(as.matrix(upload[-1]) <= 100),
  sum(!roster$email %in% first$email) == 9L,
  all(as.matrix(upload[!roster$email %in% first$email, -1]) == 0))
write.csv(upload, file.path(folder, "IEG301_elearning_upload.csv"), row.names = FALSE)
cat("Prepared 640 lesson grades for 32 students, including all-zero rows for 9 non-submitters.\n")
