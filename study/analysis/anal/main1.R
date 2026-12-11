source("common.R")
library(OpenMx)

mxOption(key = 'Number of Threads', value = parallel::detectCores())

study <- loadStudy()
cat("Analyzing", study$summary, "\n")

psiData <- ImportStudyItems(study$psi)
pmData <- ImportStudyItems(study$pm)

sg1 <- mxModel(
  name = "substance", type = "RAM",
  manifestVars = AbsItemNames, latentVars = "phenom",
  mxThreshold(AbsItemNames, nThresh = sapply(psiData, nlevels)[AbsItemNames] - 1L),
  mxPath("one", AbsItemNames, labels = paste0(AbsItemNames, 'M')),
  mxPath(AbsItemNames, arrows = 2, values = 1, free = FALSE),
  mxPath('phenom', AbsItemNames, labels = paste0(AbsItemNames, 'L')),
  mxPath('phenom', arrows = 2, values = 1, free = FALSE))
sg1$A$lbound['boredom', 'phenom'] <- 0

psiG <- mxModel(sg1, name = "psi", mxData(psiData, type = "raw"))
pmG <- mxModel(sg1, name = "pm", mxData(pmData, type = "raw"),
               mxPath('one', 'phenom', labels = 'pmM', lbound = -10, ubound = 10))

baseModel <- mxModel("base", psiG, pmG,
                     mxFitFunctionMultigroup(c("psi", "pm")), mxCI('pmM'))
baseModel <- mxOption(baseModel, 'Calculate Hessian', 'No')
baseModel <- mxOption(baseModel, 'Standard Errors', 'No')

fit1 <- mxRun(baseModel)
summary(fit1)
