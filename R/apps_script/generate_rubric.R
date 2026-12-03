# Regenerate the public Apps Script rubric from the versioned lesson sources.
# Run from the project root: Rscript R/apps_script/generate_rubric.R
stopifnot(requireNamespace("yaml", quietly = TRUE), requireNamespace("jsonlite", quietly = TRUE))
lessons <- c("Basic Building Blocks", "Workspace and Files", "Sequences of Numbers",
  "Vectors", "Missing Values", "Subsetting Vectors", "Matrices and Dataframes", "Logic",
  "Looking at Data", "Dates and Times", "Base Graphics", "Principles_of_Analytic_Graphs",
  "Exploratory_Graphs", "Graphics_Devices_in_R", "Plotting_Systems", "Base_Plotting_System",
  "Hierarchical_Clustering", "K_Means_Clustering", "Dimension_Reduction", "CaseStudy")
expected <- c(20,21,14,17,12,24,21,32,13,26,19,10,46,14,19,39,27,32,35,67)
items <- gsub("_", " ", lessons, fixed = TRUE)
rubric <- list()
for (code in c("IEG301", "IEA514")) {
  for (i in seq_along(lessons)) {
    course <- paste(code, if (i <= 11) "R Programming E" else "Exploratory_Data_Analysis")
    folder <- paste0(code, if (i <= 11) "_R_Programming_E" else "_Exploratory_Data_Analysis")
    name <- if (lessons[i] == "Matrices and Dataframes") "Matrices_and_Data_Frames" else
      gsub(" ", "_", lessons[i], fixed = TRUE)
    lesson <- yaml::read_yaml(file.path("Courses", folder, name, "lesson.yaml"))
    stopifnot(identical(lesson[[1]]$Class, "meta"), identical(lesson[[1]]$Course, course))
    ids <- which(vapply(lesson, function(q) {
      q$Class %in% c("cmd_question", "mult_question", "text_question", "script_question") &&
        !identical(q$AnswerTests, "submit_log()")
    }, logical(1))) - 1L
    stopifnot(length(ids) == expected[i])
    label <- items[i]
    if (code == "IEG301" && i == 14) label <- "Graphic Devices"
    if (code == "IEG301" && i == 19) label <- "Dimensions Reduction"
    rubric[[paste(course, lessons[i], sep = "::")]] <- list(courseCode = code,
      course = course, lesson = lessons[i], questions = ids, gradeItem = label)
  }
}
json <- jsonlite::toJSON(rubric, auto_unbox = TRUE, pretty = TRUE)
writeLines(c("// Generated from Courses/*/lesson.yaml. Contains no student records.",
             paste0("const SWIRL_RUBRIC = ", json, ";")), "R/apps_script/Rubric.gs")
cat("Verified and generated 40 lesson rubrics; both Logic lessons have 32 questions.\n")
