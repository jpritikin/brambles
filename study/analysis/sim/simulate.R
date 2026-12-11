source("common.R")

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 3) stop("Usage: R --no-save -f sim/simulate.R --args <new.sqlite> <N> <InsightThreshold>")

N <- as.integer(args[2])
InsightThreshold <- as.numeric(args[3])
if (is.na(N) || N < 1 || is.na(InsightThreshold)) stop("N must be a positive integer and InsightThreshold a number")

simulateStudy(args[1], N, InsightThreshold)
cat(sprintf("Simulated %d participants into %s (InsightThreshold=%s)\n", N, args[1], InsightThreshold))
