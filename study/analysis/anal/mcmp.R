source("common.R")
library(rstan)
options(mc.cores = parallel::detectCores()/2)

library(blavaan)
library(OpenMx)
mxOption(key='Number of Threads', value=max(1,parallel::detectCores()/2)) #now

simDb <- tempfile(fileext = ".sqlite")

rda <- "mcmp.rda"
if (file.exists(rda)) {
  load(rda)
} else {
  # test scenarios that are easy enough for the maximum likelihood model
  trial <- expand.grid(N=c(40,30), insight=seq(-2,-0.5,.5), rep=1:20, divergent=NA)
}

vnames <- c("boredomL", "frustrationL", "anxietyL", "abortL", "bodyAcuteL","bodyAfterL", "sleepL",
            "boredomM",  "frustrationM", "anxietyM", "abortM", "bodyAcuteM", "bodyAfterM",  "sleepM",
            "pmM") #phenom~1.g2
#, "boredomVar",  "frustrationVar", "anxietyVar", "abortVar", "bodyAcuteVar", "bodyAfterVar",  "sleepVar"

for (tx in 1:nrow(trial)) {
  if (!is.na(trial[tx, 'divergent'])) next
  
  set.seed(tx)
  unlink(simDb)
  simulateStudy(simDb, trial[tx, 'N'], trial[tx, 'insight'])

  study <- loadStudy(simDb)
  psiData <- ImportStudyItems(study$psi)
  pmData <- ImportStudyItems(study$pm)
  fit <- fitBlavaanModel(psiData, pmData)
  
  stanfit <- blavInspect(fit, 'mcobj')
  divergent <- sapply(get_sampler_params(stanfit, inc_warmup=FALSE),
                      function(x) sum(x[,'divergent__']))
  fitS <- summary(stanfit, probs=c())$summary
  fitS <- fitS[!grepl('^log_lik|^ppp', rownames(fitS)),]
  sims <- extract(stanfit, pars=rownames(fitS), permuted = FALSE, inc_warmup=FALSE)
  bulkess <- apply(sims, 3, ess_bulk)
  tailess <- apply(sims, 3, ess_tail)
  trial[tx, 'divergent'] <- sum(divergent)
  trial[tx, 'Rhat'] <- max(apply(sims, 3, Rhat))
  trial[tx, 'ess'] <- min(c(bulkess, tailess))
  
  fitCoef <- coef(fit)
  names(fitCoef)[match('phenom~1.g2', names(fitCoef))] <- 'pmM'  # fix label TODO
  trial[tx, paste0('bl.', vnames)] <- fitCoef[vnames]
  trial[tx, paste0('bl.pmM', c('.lower','.upper'))] <-
    blavInspect(fit, "hpd", level=.95)['phenom~1.g2',]

  # openmx
  sg1 <- mxModel(
    name="substance", type="RAM",
    manifestVars = AbsItemNames, latentVars = "phenom",
    mxThreshold(AbsItemNames, nThresh = sapply(psiData, nlevels)[AbsItemNames] - 1L),
    mxPath("one", AbsItemNames, labels=paste0(AbsItemNames, 'M')),
    mxPath(AbsItemNames, arrows=2, values=1, free=FALSE),
    mxPath('phenom', AbsItemNames, labels=paste0(AbsItemNames, 'L')),
    mxPath('phenom', arrows=2, values=1, free=FALSE))
  sg1$A$lbound['boredom','phenom'] <- 0
  
  psiG <- mxModel(sg1, name="psi", mxData(psiData, type="raw"))
  pmG <- mxModel(sg1, name="pm", mxData(pmData, type="raw"),
                 mxPath('one', 'phenom', labels = 'pmM', lbound=-10,ubound=10))
  
  baseModel <- mxModel("base", psiG, pmG,
                       mxFitFunctionMultigroup(c("psi", "pm")))
  baseModel <- mxOption(baseModel, 'Calculate Hessian','No')
  baseModel <- mxOption(baseModel, 'Standard Errors','No')
  fit1 <- mxRun(baseModel, silent=TRUE)
  trial[tx, paste0('mx.', vnames)] <- coef(fit1)[vnames]
  
  # Similar estimates?
  trial[tx, 'cor'] <- cor(x=unlist(trial[tx, paste0('mx.', vnames)]),
                          y=unlist(trial[tx, paste0('bl.', vnames)]))

  save(trial, file=rda)
}

q()

options(digits=3)
rda <- "mcmp.rda"
load(rda)
tmp <- cbind(trial[,1:6],trial[,c('cor', "bl.pmM.lower",     "bl.pmM.upper")])
colnames(tmp)[match(c('divergent', "bl.pmM.lower",     "bl.pmM.upper"), colnames(tmp))] <-
  c('d','pmL','pmU')
#tmp$Z <- ifelse(tmp$pmU < tmp$psiL, '*', '')
tmp

