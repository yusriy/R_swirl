#!/usr/bin/env python3
"""Reject private record paths and recognizable student data in the Git index.

This is a precaution, not a guarantee that arbitrary prose contains no names.
Errors name files and categories without printing the sensitive content.
"""
import base64
import csv
import io
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tempfile
import zipfile

ROOT_FILES = {".gitignore", "README.md", "PRIVACY.md", "R_swirl.Rproj"}
ROOT_DIRS = {"R", "Courses", ".githooks", "tools"}
PRIVATE_DIRS = {"old", "private", "rosters", "submissions", "exports", "outputs",
                "logs", "users", "swirl_submission_codes", ".swirl", ".rproj.user", "__pycache__"}
PRIVATE_SUFFIXES = ("_roster.csv", "_name_aliases.csv", "_scores.csv",
                    "_submission_audit.csv", "_decoded_records.csv",
                    "_submission_coverage.csv", "_no_matching_submission.csv",
                    "_elearning_upload.csv", "_upload_receipt.json")
PATTERNS = {
    "student email address": re.compile(rb"[\w.+%\-]+@student\.usm\.my\b", re.I),
    "private key": re.compile(rb"-----BEGIN (?:RSA |OPENSSH |EC )?PRIVATE KEY-----"),
    "GitHub credential": re.compile(rb"\b(?:gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})\b"),
}


def path_issue(name, archive=False):
    path = PurePosixPath(name)
    parts = path.parts
    lower = [part.lower() for part in parts]
    if not parts or path.is_absolute() or ".." in parts:
        return "unsafe path"
    if not archive and not ((len(parts) == 1 and name in ROOT_FILES)
                            or (len(parts) > 1 and parts[0] in ROOT_DIRS)):
        return "outside the allowed code and teaching directories"
    if any(part in PRIVATE_DIRS or part.startswith("results") for part in lower[:-1]):
        return "private record or session directory"
    filename = lower[-1]
    if filename.endswith(PRIVATE_SUFFIXES) or re.fullmatch(r"ie[ag]\d+_lesson_\d+\.csv", filename):
        return "student record or score export"
    if filename in {".rhistory", ".rdata", ".ruserdata", ".ds_store", ".env"} or filename.startswith(".env."):
        return "local session or credentials file"
    if filename.endswith((".pem", ".key", ".pyc")):
        return "credentials or generated local file"
    return None


def student_table(data):
    try:
        first = data.decode("utf-8-sig").splitlines()[0]
        delimiter = "\t" if "\t" in first else ","
        header = {re.sub(r"[^a-z0-9]", "", cell.lower())
                  for cell in next(csv.reader([first], delimiter=delimiter))}
    except (UnicodeDecodeError, IndexError, csv.Error, StopIteration):
        return False
    identity = bool(header & {"name", "fullname", "studentname", "email", "emailaddress", "user", "matric", "matricnumber", "studentid"})
    results = bool(header & {"score", "grade", "marks", "correctquestions", "lessonscompleted", "lessonssubmitted"})
    return (identity and results) or {"user", "coursename", "lessonname", "questionnumber"} <= header or {"name", "email"} <= header


def swirl_members(data):
    # swirlify::pack_course saves an RDS list, rather than a ZIP archive.
    # Read the list as data only; do not source or install any packaged code.
    reader = r'''
args <- commandArgs(trailingOnly = TRUE)
pack <- readRDS(args[1])
stopifnot(is.list(pack), is.null(attr(pack, "class")), is.list(pack$files),
          length(pack$files) <= 10000L)
manifest <- data.frame(path = character(), blob = character())
for (i in seq_along(pack$files)) {
  item <- pack$files[[i]]
  stopifnot(is.list(item), is.null(attr(item, "class")),
            is.character(item$path), !anyNA(item$path), length(item$path) > 0L,
            is.raw(item$raw_file), length(item$raw_file) <= 50000000L)
  blob <- paste0(i, ".bin")
  writeBin(item$raw_file, file.path(args[2], blob))
  manifest[nrow(manifest) + 1L, ] <- c(paste(item$path, collapse = "/"), blob)
}
write.table(manifest, file.path(args[2], "manifest.tsv"), sep = "\t",
            row.names = FALSE, quote = TRUE)
'''
    with tempfile.TemporaryDirectory(prefix="swirl-privacy-") as temporary:
        directory = Path(temporary)
        source = directory / "course.swc"
        source.write_bytes(data)
        try:
            result = subprocess.run(["Rscript", "--vanilla", "-e", reader,
                                     str(source), str(directory)],
                                    capture_output=True, timeout=30)
        except (OSError, subprocess.TimeoutExpired) as error:
            raise ValueError("R is required to inspect swirl course packages") from error
        if result.returncode:
            raise ValueError("swirl course package could not be inspected")
        with (directory / "manifest.tsv").open(newline="") as handle:
            manifest = list(csv.DictReader(handle, delimiter="\t"))
        return [(item["path"], (directory / item["blob"]).read_bytes())
                for item in manifest]


def content_issues(name, data, depth=0):
    issues = []
    for label, pattern in PATTERNS.items():
        if pattern.search(data):
            issues.append((name, label))
    if name.lower().endswith((".csv", ".tsv")) and student_table(data):
        issues.append((name, "student identity/score table or decoded swirl log"))
    for match in re.finditer(rb"InVzZXIi[A-Za-z0-9+/]{80,}={0,2}", data):
        token = match.group()
        try:
            decoded = base64.b64decode(token + b"=" * (-len(token) % 4), validate=True)
        except ValueError:
            continue
        if student_table(decoded):
            issues.append((name, "encoded student swirl submission"))
            break
    if name.lower().endswith(".swc"):
        if depth >= 3:
            return issues + [(name, "archive nesting exceeds inspection limit")]
        try:
            for path, content in swirl_members(data):
                member = name + "!" + path
                issue = path_issue(path, archive=True)
                if issue:
                    issues.append((member, issue))
                issues.extend(content_issues(member, content, depth + 1))
        except ValueError:
            issues.append((name, "swirl package cannot be inspected; check R installation/package format"))
    elif name.lower().endswith((".zip", ".xlsx", ".docx")):
        if depth >= 3:
            return issues + [(name, "archive nesting exceeds inspection limit")]
        try:
            with zipfile.ZipFile(io.BytesIO(data)) as archive:
                for entry in archive.infolist():
                    if entry.is_dir():
                        continue
                    member = name + "!" + entry.filename
                    issue = path_issue(entry.filename, archive=True)
                    if issue:
                        issues.append((member, issue))
                    if entry.flag_bits & 1 or entry.file_size > 50_000_000:
                        issues.append((member, "archive member cannot be inspected safely"))
                        continue
                    issues.extend(content_issues(member, archive.read(entry), depth + 1))
        except (zipfile.BadZipFile, RuntimeError):
            issues.append((name, "archive cannot be inspected"))
    return issues


def main():
    index = subprocess.check_output(["git", "ls-files", "--stage", "-z"])
    entries = []
    issues = []
    for record in index.split(b"\0"):
        if not record:
            continue
        metadata, raw_name = record.split(b"\t", 1)
        mode, oid, stage = metadata.split()
        name = raw_name.decode("utf-8", errors="surrogateescape")
        issue = path_issue(name)
        if issue:
            issues.append((name, issue))
        if mode not in (b"100644", b"100755") or stage != b"0":
            issues.append((name, "symlink, submodule or unresolved index entry"))
            continue
        entries.append((name, oid))
    request = b"".join(oid + b"\n" for _, oid in entries)
    response = subprocess.check_output(["git", "cat-file", "--batch"], input=request)
    stream = io.BytesIO(response)
    for name, oid in entries:
        header = stream.readline().split()
        if len(header) != 3 or header[1] != b"blob":
            raise RuntimeError("Cannot inspect staged file: " + name)
        data = stream.read(int(header[2]))
        stream.read(1)
        issues.extend(content_issues(name, data))
    if issues:
        print("Privacy check blocked this commit:", file=sys.stderr)
        for name, issue in sorted(set(issues)):
            print("  " + name + ": " + issue, file=sys.stderr)
        print("Keep student records in an ignored results/private folder and unstage them.", file=sys.stderr)
        return 1
    print("Privacy check passed: inspected " + str(len(entries)) + " staged code/teaching files.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
