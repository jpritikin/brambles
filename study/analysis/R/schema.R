studyDir <- dirname(rootDir)
questionnaires <- jsonlite::fromJSON(file.path(studyDir, "schema", "questionnaire.json"), simplifyVector = FALSE)

doseLevels <- unlist(questionnaires$substances)

questionnaireItems <- function(questionnaire) questionnaires$questionnaires[[questionnaire]]$items

itemLevels <- function(questionnaire, name) {
  for (item in questionnaireItems(questionnaire)) if (item$name == name) return(unlist(item$levels))
  stop("No item ", name, " in questionnaire ", questionnaire)
}
