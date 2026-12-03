# Rebuild selected course bundles using swirlify's own .swc format.
# Run from the project root: Rscript R/rebuild_swirl_packages.R IEG301
main <- function() {
  args <- commandArgs(trailingOnly = TRUE)
  if (length(args) != 1L || !args[1] %in% c("IEG301", "IEA514")) {
    stop("Supply IEG301 or IEA514.")
  }
  stopifnot(requireNamespace("swirlify", quietly = TRUE))
  course_root <- normalizePath("Courses", mustWork = TRUE)
  courses <- paste0(args[1], c("_R_Programming_E", "_Exploratory_Data_Analysis"))
  previous <- options()[c("swirlify_course_dir_path", "swirlify_course_dir_name")]
  on.exit(options(previous), add = TRUE)
  for (course in courses) {
    folder <- file.path(course_root, course)
    stopifnot(dir.exists(folder), file.exists(file.path(folder, "MANIFEST")))
    options(swirlify_course_dir_path = folder, swirlify_course_dir_name = course)
    swirlify::pack_course(export_path = course_root)
    # Confirm the bundle contains the exact bytes of every packaged source file.
    pack <- readRDS(file.path(course_root, paste0(course, ".swc")))
    stopifnot(identical(pack$name, course))
    for (item in pack$files) {
      file <- file.path(folder, paste(item$path, collapse = "/"))
      stopifnot(identical(item$raw_file, readBin(file, "raw", n = file.info(file)$size)))
    }
  }
  cat("Rebuilt and checked both ", args[1], " course packages.\n", sep = "")
}
main()
