tz <- 'America/Los_Angeles'
numChains <- 4L # for Stan

rootDir <- dirname(normalizePath("common.R"))
source(file.path(rootDir, "R", "schema.R"))
source(file.path(rootDir, "R", "db.R"))
source(file.path(rootDir, "R", "sim.R"))

AbsItemNames <- c('boredom','frustration','anxiety', 'abort','bodyAcute','bodyAfter','sleep')
NumAbsItems <- length(AbsItemNames)
MISSING <- -42L

ImportStudyItems <- function(df) {
  if (any(is.na(match(AbsItemNames, colnames(df))))) stop("Items are mising")
  for (name in AbsItemNames) df[[name]] <- ordered(df[[name]], levels = itemLevels("soundbath", name))
  df
}

BlavaanModelSpec <- '
phenom =~ boredomL*boredom + frustrationL*frustration + anxietyL*anxiety + abortL*abort + bodyAcuteL*bodyAcute + bodyAfterL*bodyAfter + sleepL*sleep

phenom ~ c(0,NA)*1
boredom ~ boredomM*1
frustration ~ frustrationM*1
anxiety ~ anxietyM*1
abort ~ abortM*1
bodyAcute ~ bodyAcuteM*1
bodyAfter ~ bodyAfterM*1
sleep ~ sleepM*1

phenom ~~ 1*phenom
boredom ~~ 1*boredom
frustration ~~ 1*frustration
anxiety ~~ 1*anxiety
abort ~~ 1*abort
bodyAcute ~~ 1*bodyAcute
bodyAfter ~~ 1*bodyAfter
sleep ~~ 1*sleep

boredom | -.431*t1 + .431*t2
frustration | -.431*t1 + .431*t2
anxiety | -.431*t1 + .431*t2
abort | -.431*t1 + .431*t2
bodyAcute | -.842*t1 + -.253*t2 + .253*t3 + .842*t4
bodyAfter | -.842*t1 + -.253*t2 + .253*t3 + .842*t4
sleep | -.842*t1 + -.253*t2 + .253*t3 + .842*t4
'

fitBlavaanModel <- function(psiData, pmData) {
  combinedData <- rbind(cbind(psiData, group="psi"),
                        cbind(pmData, group="pm"))
  combinedData$group <- factor(combinedData$group, levels=c('psi','pm'))
  blavaan(BlavaanModelSpec, data=combinedData,
        n.chains = 4,
        ordered = AbsItemNames,
        dp = dpriors(nu="normal(0,1)", alpha="normal(0,1)", lambda="normal(0,1)"),
        group = "group",
        std.lv=TRUE, allow.empty.cell = TRUE, test = "none")
}
