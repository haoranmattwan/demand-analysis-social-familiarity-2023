# Preliminaries ---------------------------------------------------------------

library(minpack.lm)

ihs10 <- function(q) log10(0.5 * q + sqrt(0.25 * q^2 + 1))
inverse_ihs10 <- function(y) (10^(2 * y) - 1) / 10^y
zben <- function(fr, log_alpha, Q0) {
  q <- ihs10(Q0)
  q * exp((-exp(log_alpha) / q) * Q0 * fr)
}

fit_demand <- function(formula, data, start) {
  lower <- ifelse(startsWith(names(start), "Q"), .Machine$double.eps, -Inf)
  fit <- nlsLM(formula, data = data, start = start, lower = lower,
               control = nls.lm.control(maxiter = 1024, maxfev = 100000))
  stopifnot(isTRUE(fit$convInfo$isConv), all(is.finite(coef(fit))))
  fit
}

# Data Preparation ------------------------------------------------------------

analysis_dir <- if (dir.exists("Analysis")) "Analysis" else "."
data_file <- Sys.getenv("SOCIAL_DEMAND_DATA")
if (!nzchar(data_file)) {
  files <- file.path(analysis_dir, c("Table_1.docx", "Table1.csv"))
  data_file <- files[file.exists(files)][1]
}

read_supplement <- function(path) {
  con <- unz(path, "word/document.xml", open = "rb")
  on.exit(close(con))
  doc <- xml2::read_xml(con)
  rows <- xml2::xml_find_all(doc, "(//w:tbl)[1]/w:tr")
  cells <- lapply(rows, function(row) {
    trimws(xml2::xml_text(xml2::xml_find_all(row, "./w:tc")))
  })
  # The first two rows contain the appendix title and column names.
  stopifnot(length(cells) == 210, all(lengths(cells[-1]) == 5))
  dat <- as.data.frame(do.call(rbind, cells[-(1:2)]))
  names(dat) <- cells[[2]]
  type.convert(dat, as.is = TRUE)
}

dat <- switch(tolower(tools::file_ext(data_file)),
              docx = read_supplement(data_file),
              csv = read.csv(data_file, fileEncoding = "UTF-8-BOM", check.names = FALSE),
              stop("Use the supplementary Word table or a CSV copy."))

required <- c("Rat", "Social Familiarity", "Social Duration", "Social FR", "Interaction Rate")
stopifnot(all(required %in% names(dat)), nrow(dat) == 208, !anyNA(dat[required]))
dat <- dat[required]
names(dat) <- c("Rat", "Familiarity", "Duration", "FR", "Rate")
stopifnot(
  setequal(dat$Rat, 1:4), setequal(dat$Familiarity, c("Cagemate", "Non-cagemate")),
  setequal(dat$Duration, c("10 Sec", "30 Sec", "60 Sec")),
  all(dat$FR %in% c(1, 2, 5, 10, 20, 40, 80)),
  all(is.finite(dat$Rate)), all(dat$Rate >= 0)
)

dat$y <- ihs10(dat$Rate)
demand <- aggregate(y ~ Rat + Familiarity + Duration + FR, dat, mean)
stopifnot(nrow(demand) == 132, all(xtabs(~ Rat + Familiarity + Duration, demand) >= 3))

# Individual Demand Curves ----------------------------------------------------

price <- seq(min(demand$FR), max(demand$FR), by = 0.1)
individual_fit <- function(d) {
  fit <- fit_demand(y ~ zben(FR, a, Q0), d, list(a = -6, Q0 = 50))
  a <- coef(fit)[["a"]]
  Q0 <- coef(fit)[["Q0"]]
  output <- price * inverse_ihs10(zben(price, a, Q0))
  peak <- which.max(output)
  data.frame(d[1, c("Rat", "Familiarity", "Duration")],
             alpha = exp(a), Q0 = Q0, EV = 1 / (100 * exp(a)),
             Pmax = price[peak], Omax = output[peak],
             R2 = 1 - deviance(fit) / sum((d$y - mean(d$y))^2))
}

conditions <- split(demand, demand[c("Rat", "Familiarity", "Duration")], lex.order = TRUE)
curves <- do.call(rbind, lapply(conditions, individual_fit))
stopifnot(nrow(curves) == 24, all(is.finite(curves$R2)))
cat("\nIndividual demand curves\n")
print(curves, digits = 4, row.names = FALSE, width = 120)
print(c(Mean_R2 = mean(curves$R2), Min_R2 = min(curves$R2), Max_R2 = max(curves$R2)),
      digits = 4)

# Social Familiarity ----------------------------------------------------------

fam <- aggregate(y ~ Rat + Familiarity + FR, demand, mean)
fam <- fam[order(fam$Rat, fam$Familiarity, fam$FR), ]
fam$C <- as.integer(fam$Familiarity == "Cagemate")
fam$N <- as.integer(fam$Familiarity == "Non-cagemate")

fam_fit <- fit_demand(
  y ~ zben(FR, aC * C + aN * N, QC * C + QN * N), fam,
  list(aC = -6, aN = -6, QC = 50, QN = 50)
)

# Cagemate minus non-cagemate
contrast <- rbind(log_alpha = c(1, -1, 0, 0), Q0 = c(0, 0, 1, -1))
estimate <- drop(contrast %*% coef(fam_fit))
se <- sqrt(diag(contrast %*% vcov(fam_fit) %*% t(contrast)))
z <- estimate / se
familiarity <- data.frame(Estimate = estimate, SE = se, z = z, p = 2 * pnorm(-abs(z)))
cat("\nSocial familiarity (cagemate minus non-cagemate)\n")
print(familiarity, digits = 4)

# Social Interaction Duration -------------------------------------------------

dur <- aggregate(y ~ Rat + Duration + FR, demand, mean)
dur <- dur[order(dur$Rat, dur$Duration, dur$FR), ]
dur$D10 <- as.integer(dur$Duration == "10 Sec")
dur$D30 <- as.integer(dur$Duration == "30 Sec")
dur$D60 <- as.integer(dur$Duration == "60 Sec")

full <- fit_demand(
  y ~ zben(FR, a10 * D10 + a30 * D30 + a60 * D60, Q10 * D10 + Q30 * D30 + Q60 * D60),
  dur, list(a10 = -6, a30 = -6, a60 = -6, Q10 = 50, Q30 = 50, Q60 = 50)
)
common_alpha <- fit_demand(
  y ~ zben(FR, a, Q10 * D10 + Q30 * D30 + Q60 * D60),
  dur, list(a = -6, Q10 = 50, Q30 = 50, Q60 = 50)
)
common_Q0 <- fit_demand(
  y ~ zben(FR, a10 * D10 + a30 * D30 + a60 * D60, Q0),
  dur, list(a10 = -6, a30 = -6, a60 = -6, Q0 = 50)
)

duration_test <- function(reduced, full) {
  df1 <- df.residual(reduced) - df.residual(full)
  df2 <- df.residual(full)
  f <- ((deviance(reduced) - deviance(full)) / df1) / (deviance(full) / df2)
  data.frame(df1 = df1, df2 = df2, F = f, p = pf(f, df1, df2, lower.tail = FALSE))
}

duration <- rbind(alpha = duration_test(common_alpha, full),
                  Q0 = duration_test(common_Q0, full))
cat("\nSocial interaction duration\n")
print(duration, digits = 4)
