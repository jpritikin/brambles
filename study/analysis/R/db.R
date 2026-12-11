studyDbPath <- function() {
  path <- Sys.getenv("STUDY_DB")
  if (path == "") stop("Set STUDY_DB to the snapshot (or simulated) SQLite file")
  path
}

connectStudyDb <- function(path, readOnly = TRUE) {
  if (!file.exists(path)) stop("Database not found: ", path)
  flags <- if (readOnly) RSQLite::SQLITE_RO else RSQLite::SQLITE_RW
  con <- DBI::dbConnect(RSQLite::SQLite(), path, flags = flags)
  DBI::dbExecute(con, "PRAGMA foreign_keys = ON")
  con
}

createStudyDb <- function(path) {
  if (file.exists(path)) stop("Refusing to overwrite ", path)
  migrations <- sort(list.files(file.path(studyDir, "worker", "migrations"), "\\.sql$", full.names = TRUE))
  for (m in migrations) {
    if (system2("sqlite3", path, stdin = m) != 0) stop("Migration failed: ", m)
  }
  invisible(path)
}

MIN_HOURS_BETWEEN_SOUNDBATHS <- 24

loadStudy <- function(path = studyDbPath()) {
  con <- connectStudyDb(path)
  on.exit(DBI::dbDisconnect(con))

  sb <- DBI::dbGetQuery(con, "SELECT * FROM soundbath_unblinded ORDER BY participant_id, session")
  first <- DBI::dbGetQuery(con, "SELECT participant_id, first_substance FROM schedule")
  final <- DBI::dbGetQuery(con, "SELECT participant_id, guessedOrder FROM final")

  guessLevels <- itemLevels("final", "guessedOrder")
  stopifnot(length(guessLevels) == length(doseLevels))
  correctGuess <- guessLevels[match(first$first_substance[match(final$participant_id, first$participant_id)], doseLevels)]
  correctIds <- final$participant_id[final$guessedOrder == correctGuess]

  sessionsPer <- table(sb$participant_id)
  completeIds <- as.integer(names(sessionsPer)[sessionsPer == 2])
  ids <- sort(intersect(correctIds, completeIds))
  if (length(ids) == 0) stop("No participants with two soundbath surveys and a correct order guess")

  sb <- sb[sb$participant_id %in% ids, ]
  hours <- tapply(as.POSIXct(sb$submitted_at, format = "%Y-%m-%dT%H:%M:%OSZ", tz = "UTC"), sb$participant_id,
                  function(t) as.numeric(difftime(max(t), min(t), units = "hours")))
  if (any(hours < MIN_HOURS_BETWEEN_SOUNDBATHS)) {
    warning("Soundbath surveys less than ", MIN_HOURS_BETWEEN_SOUNDBATHS, "h apart for participants: ",
            paste(names(hours)[hours < MIN_HOURS_BETWEEN_SOUNDBATHS], collapse = ", "))
  }

  bySubstance <- function(substance) {
    rows <- sb[sb$substance == substance, ]
    data.frame(X = seq_len(nrow(rows)), rows[AbsItemNames], cohort = paste0("cohort", rows$cohort))
  }
  list(psi = bySubstance("psi"), pm = bySubstance("pm"),
       summary = sprintf("%d participants (of %d with a final survey) from %s; snapshot %s modified %s",
                         length(ids), nrow(final), paste(unique(paste0("cohort", sb$cohort)), collapse = ", "),
                         unname(tools::md5sum(path)), format(file.mtime(path), "%Y-%m-%d %H:%M:%S %Z")))
}
