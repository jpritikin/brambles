source("common.R")
options(mc.cores = parallel::detectCores()/2)
library(rstan)
library(blavaan)

simDb <- tempfile(fileext = ".sqlite")

rda <- "power.rda"
if (file.exists(rda)) {
  load(rda)
} else {
  trial <- expand.grid(N=round(seq(4,7,.5)^2), insight=seq(-0.4,1,.2), rep=1:10,
                       diffs=NA)
}

for (tx in 1:nrow(trial)) {
  if (!is.na(trial[tx, 'diffs'])) next
  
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

  trial[tx, 'diffs'] <-
    (sum(divergent)==0 && trial[tx, 'Rhat'] < 1.015 && trial[tx, 'ess'] > 400 &&
       all(blavInspect(fit, "hpd", level=.95)['phenom~1.g2',] < 0))
  
  save(trial, file=rda)
}

q()

load(rda)
library(ggplot2)
library(plyr)

print(sum(is.na(trial$diffs)))

flat <- ddply(trial, ~N+insight, function(chunk) {
  c(diffs = mean(as.integer(chunk$diffs)>0,na.rm=TRUE))
})

d <- ggplot(flat, aes(x=N,y=insight)) + geom_tile(aes(fill = diffs)) + 
  stat_contour(aes(z=diffs), binwidth = .2, color="white")
print(d)
#  geom_label_contour(aes(z=diffs), skip=1)
