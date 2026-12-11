source("common.R")
library(rstan)
options(mc.cores = parallel::detectCores() / 2)
library(blavaan)

future::plan("multicore")

study <- loadStudy()
cat("Analyzing", study$summary, "\n")

psiData <- ImportStudyItems(study$psi)
pmData <- ImportStudyItems(study$pm)

fit <- fitBlavaanModel(psiData, pmData)

stanfit <- blavInspect(fit, 'mcobj')
divergent <- sapply(get_sampler_params(stanfit, inc_warmup = FALSE),
                    function(x) sum(x[, 'divergent__']))
fitS <- summary(stanfit, probs = c())$summary
fitS <- fitS[!grepl('^log_lik|^ppp', rownames(fitS)), ]
sims <- extract(stanfit, pars = rownames(fitS), permuted = FALSE, inc_warmup = FALSE)
bulkess <- apply(sims, 3, ess_bulk)
tailess <- apply(sims, 3, ess_tail)
print(paste("divergent", sum(divergent)))
print(max(apply(sims, 3, Rhat)))
print(min(c(bulkess, tailess)))

summary(fit)
