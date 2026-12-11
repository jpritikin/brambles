levelsOf <- function(questionnaire) {
  items <- questionnaireItems(questionnaire)
  setNames(lapply(items, function(i) unlist(i$levels)), vapply(items, function(i) i$name, ""))
}

simulateItem <- function(item, N) {
  switch(item$type,
         boolean = integer(N),
         choice = sample(unlist(item$levels), N, replace = TRUE),
         integer = pmin(item$max %||% Inf, (item$min %||% 0) + rpois(N, 4)),
         number = round(runif(N, 1, 6), 1),
         text = rep(NA_character_, N))
}

zscore <- function(x) if (sd(x) == 0) 0 * x else (x - mean(x)) / sd(x)

simulateIntake <- function(N) {
  intakeLevels <- levelsOf("intake")
  year <- as.integer(format(Sys.Date(), "%Y"))
  ordinal <- function(name, lambda) intakeLevels[[name]][pmin.int(1 + rpois(N, lambda), length(intakeLevels[[name]]))]

  intake <- lapply(questionnaireItems("intake"), simulateItem, N = N)
  names(intake) <- vapply(questionnaireItems("intake"), function(i) i$name, "")
  intake$openToPm <- rep(1L, N)
  intake$birthYear <- as.integer(round(runif(N, year - 90, year - 18)))
  intake$education <- ordinal("education", 2)
  intake$sexAtBirth <- sample(intakeLevels$sexAtBirth[1:2], N, replace = TRUE)
  intake$weightLb <- as.integer(round(rnorm(N, 170, 25)))
  intake$psiExperience <- ordinal("psiExperience", .8)
  as.data.frame(intake)
}

simulateInsight <- function(intake) {
  rank <- function(name) match(intake[[name]], levelsOf("intake")[[name]])
  N <- nrow(intake)
  .7 * rnorm(N) + .3 * zscore(zscore(rank("education")) + zscore(rank("psiExperience")))
}

# Negative InsightThreshold simulates easy discrimination, positive simulates hard discrimination.
simulateResponses <- function(insight, InsightThreshold) {
  N <- length(insight)
  insightP <- pnorm(insight, mean = InsightThreshold)
  insightSD <- pmin(1, sqrt(1 - insightP))
  soundbathLevels <- levelsOf("soundbath")

  ordinalItem <- function(mu, name) {
    lv <- soundbathLevels[[name]]
    breaks <- c(-Inf, qnorm(seq_len(length(lv) - 1) / length(lv)), Inf)
    as.character(cut(rnorm(N, mean = mu * insightP, sd = insightSD), breaks = breaks, labels = lv))
  }
  itemsFor <- function(means) as.data.frame(Map(ordinalItem, means, names(means)))

  list(psi = itemsFor(c(boredom = qnorm(6/10), frustration = qnorm(6/10), anxiety = qnorm(6/10),
                        abort = 0, bodyAcute = 0, bodyAfter = 0, sleep = qnorm(4/6))),
       pm = itemsFor(c(boredom = qnorm(1/10), frustration = qnorm(1/10), anxiety = qnorm(1/10),
                       abort = qnorm(3/4), bodyAcute = qnorm(1/6), bodyAfter = qnorm(1/6), sleep = qnorm(2/6))),
       correctIdentify = rbinom(N, 1, prob = 0.5 + 0.5 * insightP))
}

simulatedTimestamp <- function(session) {
  format(as.POSIXct("2024-07-01 12:00:00", tz = "UTC") + (session - 1) * 7 * 86400, "%Y-%m-%dT%H:%M:%SZ")
}

simulateStudy <- function(path, N, InsightThreshold) {
  createStudyDb(path)
  con <- connectStudyDb(path, readOnly = FALSE)
  on.exit(DBI::dbDisconnect(con))
  append <- function(table, df) DBI::dbAppendTable(con, table, df)

  ids <- seq_len(N)
  append("participants", data.frame(
    id = ids, cohort = 1L,
    token = replicate(N, paste(sprintf("%02x", sample.int(256, 32, replace = TRUE) - 1L), collapse = ""))))
  append("identities", data.frame(
    participant_id = ids, first_name = "Sim", last_name = paste0("Participant", ids),
    email = sprintf("sim%d@example.invalid", ids), phone = NA_character_))

  first <- sample(rep_len(doseLevels, N), N)
  second <- rev(doseLevels)[match(first, doseLevels)]
  append("schedule", data.frame(participant_id = ids, first_substance = first))

  intake <- simulateIntake(N)
  append("intake", cbind(participant_id = ids, intake))

  responses <- simulateResponses(simulateInsight(intake), InsightThreshold)
  for (session in 1:2) {
    substance <- list(first, second)[[session]]
    items <- do.call(rbind, lapply(ids, function(i) responses[[substance[i]]][i, ]))
    append("soundbath", data.frame(
      participant_id = ids, session = session, submitted_at = simulatedTimestamp(session),
      minutesToPeak = pmax(0L, as.integer(round(rnorm(N, 25, 4)))), items, otherChanges = NA_character_))
  }

  guessLevels <- levelsOf("final")$guessedOrder
  guessedOrder <- guessLevels[ifelse(responses$correctIdentify == 1, match(first, doseLevels), match(second, doseLevels))]
  append("final", data.frame(
    participant_id = ids, prefer = sample(levelsOf("final")$prefer, N, replace = TRUE),
    stronger = sample(levelsOf("final")$stronger, N, replace = TRUE), differentCharacter = NA_character_,
    guessedOrder = guessedOrder, guessReason = NA_character_, optOut = 0L))
  invisible(path)
}
