source("common.R")

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 3) stop("Usage: R --no-save -f randomize.R --args <snapshot.sqlite> <cohort> <assign.sql>")

con <- connectStudyDb(args[1])
cohort <- as.integer(args[2])
if (is.na(cohort) || cohort < 1) stop("cohort must be a positive integer")
if (nrow(DBI::dbGetQuery(con, "SELECT 1 FROM participants WHERE cohort = ?", list(cohort))) > 0) {
  stop("Cohort ", cohort, " already has participants")
}

ids <- DBI::dbGetQuery(con, "SELECT id FROM participants WHERE cohort IS NULL ORDER BY id")$id
if (length(ids) == 0) stop("No unassigned participants")

first <- sample(rep_len(doseLevels, length(ids)), length(ids))

writeLines(c(
  sprintf("UPDATE participants SET cohort = %d WHERE cohort IS NULL AND id IN (%s);", cohort, paste(ids, collapse = ", ")),
  sprintf("INSERT INTO schedule (participant_id, first_substance) VALUES %s;",
          paste(sprintf("(%d, '%s')", ids, first), collapse = ", "))),
  args[3])
message(sprintf("Cohort %d: %d participants (%s)", cohort, length(ids),
                paste(sprintf("%d %s first", table(factor(first, doseLevels)), doseLevels), collapse = ", ")))
