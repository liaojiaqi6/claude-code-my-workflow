# First stages for ventilation and 11th FYP city SO2 targets
# Run at the repository root. Inputs are the existing ERA5 city IV and the
# published main-four production and investment estimation samples.
library(data.table)
library(haven)
library(fixest)
library(digest)

if (.Platform$OS.type == "windows") invisible(Sys.setlocale("LC_CTYPE", ".UTF-8"))
setDTthreads(4L)
setFixest_nthreads(4L)
source("scripts/R/final_gy_i1_continuous_design.R", encoding = "UTF-8")

vc_path <- "output/era5_ventilation_20261201/data/city_ventilation_prepolicy.dta"
target_path <- "Data/Target_11FYP.dta"
preflight <- file.path(continuous_root, "preflight")
sample_path <- file.path(continuous_root, "report_main_only_c838e893", "samples.csv")
release_dir <- "output/ventilation_first_stage_20261201"
windows <- c("2000_2004", "2000_2005")
outcomes <- c("ln_real_output", "asinh_real_investment")
group_keys <- paste0("ASIF__primary__", outcomes, "__eligible")
group_paths <- file.path(preflight, "groups", paste0(group_keys, ".rds"))
reference_path <- file.path(preflight, "industry_reference.csv")
reg <- as.data.table(read_dta(target_path))
vent <- as.data.table(read_dta(vc_path))
stopifnot(!anyDuplicated(reg$city), !anyDuplicated(vent$city), setequal(reg$city, vent$city))
all_cities <- merge(reg, vent, by = c("city", "city_name"))
stopifnot(nrow(all_cities) == nrow(reg))
cities <- all_cities[is.finite(SO2_Target) & is.finite(COD_Target)]
stopifnot(nrow(cities) == 305L, all(is.finite(cities$ln_vc_2000_2004)),
          all(is.finite(cities$ln_vc_2000_2005)))
cities[, prov := city %/% 100L]
inside_tails <- function(x) {
  q <- quantile(x, c(.1, .9), names = FALSE)
  between(x, q[1], q[2])
}
cities[, trimmed := inside_tails(SO2_Target) & inside_tails(COD_Target)]
cities[, verified_subset := prov == 32L | (prov == 35L & !city %in% c(3506L, 3509L))]
stopifnot(sum(cities$trimmed) == 211L, sum(cities$verified_subset) == 20L)
samples <- list(all = cities$city, trimmed = cities[trimmed == TRUE, city],
                without_guangdong = cities[prov != 44L, city],
                source_checked = cities[verified_subset == TRUE, city])

# Equal-city OLS. Explicit province indicators count singleton provinces in K
# for HC1 and CR1. In a two-province sample return HC1 only.
fit_city <- function(d, window, target, province_fe, control_cod) {
  d <- copy(d)
  d[, y := get(target)]
  d[, z := get(paste0("ln_vc_", window))]
  rhs <- c("z", if (province_fe) "factor(prov)", if (control_cod) "COD_Target")
  fit <- lm(reformulate(rhs, "y"), data = d)
  x <- model.matrix(fit)
  n <- nrow(x)
  k <- ncol(x)
  ng <- uniqueN(d$prov)
  bread <- solve(crossprod(x))
  scores <- x * residuals(fit)
  by_province <- rowsum(scores, d$prov)
  hc1 <- (bread %*% crossprod(scores) %*% bread) * n / (n-k)
  cr1 <- (bread %*% crossprod(by_province) %*% bread) * ng/(ng-1) * (n-1)/(n-k)
  restricted <- lm.fit(x[, colnames(x) != "z", drop = FALSE], d$y)
  partial_r2 <- 1 - deviance(fit)/sum(restricted$residuals^2)
  b <- unname(coef(fit)["z"])
  se <- sqrt(cr1["z","z"])
  t <- b/se
  show_cluster <- ng > 2L
  data.table(target, province_fe, control_cod, window, cities = n, provinces = ng,
             within_info_provinces = if (province_fe) sum(table(d$prov) > 1L) else ng,
             coefficient_pp = b, partial_r2, se_hc1 = sqrt(hc1["z","z"]),
             F_hc1 = b^2 / hc1["z","z"], se_province = if (show_cluster) se else NA_real_,
             F_province = if (show_cluster) t^2 else NA_real_,
             p_province = if (show_cluster) 2 * pt(-abs(t), ng-1) else NA_real_,
             lo95_province = if (show_cluster) b - qt(.975,ng-1)*se else NA_real_,
             hi95_province = if (show_cluster) b + qt(.975,ng-1)*se else NA_real_)
}
city_results <- rbindlist(lapply(names(samples), function(scope) {
  d <- cities[city %in% samples[[scope]]]
  specs <- CJ(window = windows, target = c("SO2_Target", "COD_Target"), province_fe = c(FALSE, TRUE))
  specs[, control_cod := FALSE]
  specs <- rbind(specs, specs[target == "SO2_Target" & province_fe == TRUE][, control_cod := TRUE])
  out <- rbindlist(lapply(seq_len(nrow(specs)), function(i) do.call(fit_city, c(list(d = d), as.list(specs[i])))))
  out[, sample := scope]
}))
# Identify whether individual target observations drive the within-province result.
leverage <- rbindlist(lapply(cities$city, function(id) {
  fit_city(cities[city != id], windows[1], "SO2_Target", TRUE, FALSE)[,
    .(omitted_city = id, coefficient_pp, F_province)]
}))
leverage <- merge(leverage, cities[, .(omitted_city = city, city_name, omitted_so2 = SO2_Target)], by = "omitted_city")

ref <- fread(reference_path, encoding = "UTF-8")
ctx <- list(ref = ref, scales = data.table(median = c(median(ref$intensity_so2), median(ref$intensity_cod))))
pub <- fread(sample_path, encoding = "UTF-8")
membership <- fread(file.path(preflight, "membership.csv"))
wls_coef <- function(x, y, w) solve(crossprod(x, x*w), crossprod(x, y*w))
wald <- function(b, v) as.numeric(crossprod(b, solve(v, b)))
# After weighting by n these scores aggregate the firm-level score within each
# city. The two target variables and all regressors are constant inside a cell.
meat_scores <- function(z, e, w, cluster, bread) {
  rowsum(z * as.vector(w * e), cluster) %*% bread
}

fit_firm_first <- function(cells, window, scope, outcome) {
  z <- make_continuous_design(cells[city %in% samples[[scope]]], ctx, "raw", "main4", FALSE)$data
  z[, log_v := cities[[paste0("ln_vc_", window)]][match(city, cities$city)]]
  z[, prov := city %/% 100L]
  look <- ref[match(z$cic2, cic2)]
  z[, iv_S := log_v * (year >= policy_year) * look$intensity_so2 / physical_unit]
  z[, iv_C := log_v * (year >= policy_year) * look$intensity_cod / physical_unit]
  varnames <- c("so2_S", "so2_C","iv_S","iv_C","cod_S","cod_C")
  transformed <- demean(as.matrix(z[, ..varnames]),
    f = list(interaction(z$city, z$year, drop=TRUE), interaction(z$cic2, z$year, drop=TRUE),
             interaction(z$city, z$cic2, drop=TRUE)), weights=z$n,
    as.matrix=TRUE, tol=1e-9, iter=10000L)
  w <- z$n
  n <- sum(w)
  controls <- transformed[, c("cod_S","cod_C"), drop=FALSE]
  variables <- transformed[, c("so2_S","so2_C","iv_S","iv_C"), drop=FALSE]
  variables <- variables - controls %*% wls_coef(controls, variables, w)
  x <- variables[, c("so2_S", "so2_C"), drop=FALSE]
  iv <- variables[, c("iv_S","iv_C"), drop=FALSE]
  b <- wls_coef(iv, x, w)
  xhat <- iv %*% b
  e <- x - xhat
  bread <- solve(crossprod(iv,iv*w))
  full <- feols(so2_S ~ iv_S + iv_C + cod_S + cod_C | city^year + cic2^year + city^cic2,
                z, weights=~n, vcov=~city, ssc=ssc(K.adj=FALSE, K.fixef="nonnested", G.adj=TRUE),
                fixef.rm="none", fixef.tol=1e-9, fixef.iter=10000L)
  stopifnot(nobs(full) == nrow(z),
            max(abs(coef(full)[c("iv_S","iv_C")] - b[,1])) < 1e-7)
  rbindlist(lapply(c("city", "province"), function(clust) {
    group <- if (clust=="city") z$city else z$prov
    g <- uniqueN(group)
    vfull <- vcov(full, vcov=if (clust=="city") ~city else ~prov, attr=TRUE)
    k <- attr(vfull, "df.K")
    adjust <- g/(g-1) * (n-1)/(n-k)
    scores <- lapply(1:2, function(j) meat_scores(iv, e[,j], w, group, bread))
    stopifnot(max(abs(crossprod(scores[[1]])*adjust -
      vfull[c("iv_S","iv_C"),c("iv_S","iv_C")]*(n-1)/(n-k))) < 1e-6)
    rbindlist(lapply(seq_len(ncol(x)), function(j) {
      other <- 3L-j
      v <- crossprod(scores[[j]])*adjust
      ordinary_f <- wald(b[,j],v)/ncol(iv)
      # Sanderson-Windmeijer conditional test. Fit on the other predicted
      # endogenous term, then subtract that multiple of its ACTUAL value.
      delta <- sum(w*xhat[,other]*x[,j]) / sum(w*xhat[,other]^2)
      composite <- x[,j] - delta*x[,other]
      sw_b <- wls_coef(iv, composite, w)
      sw_e <- composite - iv %*% sw_b
      sw_scores <- meat_scores(iv, sw_e, w, group, bread)
      sw_v <- crossprod(sw_scores)*adjust
      sw_f <- wald(sw_b,sw_v) # L_excluded - K_endogenous + 1 = 1
      stacked_s <- scores[[j]]-delta*scores[[other]]
      stopifnot(max(abs(sw_b - (b[,j]-delta*b[,other]))) < 1e-7,
                max(abs(sw_v-crossprod(stacked_s)*adjust)) < 1e-7)
      data.table(outcome, sample=scope, window, cluster=clust, clusters=g, endogenous=colnames(x)[j],
        firm_years=n, cells=nrow(z), cities=uniqueN(z$city), years=paste(range(z$year),collapse="-"),
        beta_iv_S=b[1,j], se_iv_S=sqrt(v[1,1]), beta_iv_C=b[2,j], se_iv_C=sqrt(v[2,2]),
        partial_r2=1-sum(w*e[,j]^2)/sum(w*x[,j]^2), excluded_F=ordinary_f,
        excluded_df1=2L, excluded_p=pf(ordinary_f,2,g-1,lower.tail=FALSE),
        sw_F=sw_f, sw_df1=1L, sw_p=pf(sw_f,1,g-1,lower.tail=FALSE),
        df2=g-1L, rank_sample=qr(b)$rank, micro_df_k=k)
    }))
  }))
}

firm_results <- rbindlist(lapply(seq_along(outcomes), function(i) {
  group <- group_keys[i]
  sample <- readRDS(group_paths[i])
  registered <- membership[group_id == group]
  fitrow <- pub[group_id == group & shape=="main4" & dynamic==FALSE & scale=="raw"]
  stopifnot(nrow(fitrow)==1L, nrow(registered)==1L, fitrow$sample_hash==registered$sha,
    digest(sample$micro$row_id,algo="sha256")==registered$sha, nrow(sample$micro)==fitrow$nobs,
    sum(sample$cells$n)==fitrow$nobs, uniqueN(sample$micro$firm_id)==fitrow$firms)
  counts <- sample$micro[, .(n=.N), by=.(city,year,cic2)]
  stopifnot(identical(counts[order(city,year,cic2)]$n,sample$cells[order(city,year,cic2)]$n))
  target_match <- merge(unique(sample$cells[,.(city, SO2Target_10pp, CODTarget_10pp)]),
                         cities, by="city")
  stopifnot(nrow(target_match)==nrow(cities),
    max(abs(target_match$SO2_Target/10-target_match$SO2Target_10pp)) < 1e-6,
    max(abs(target_match$COD_Target/10-target_match$CODTarget_10pp)) < 1e-6)
  rbindlist(lapply(c("all","trimmed"), function(scope) {
    rbindlist(lapply(windows,function(window) fit_firm_first(sample$cells,window,scope,outcomes[i])))
  }))
}))

files <- c(target_path,vc_path,reference_path,sample_path,group_paths,
           file.path(preflight,"membership.csv"),"scripts/R/final_gy_i1_continuous_design.R",
           "scripts/R/ventilation_first_stage.R")
input_hashes <- data.table(path=files,sha256=unname(tools::sha256sum(files)))
stopifnot(!anyNA(input_hashes$sha256))
args <- commandArgs(trailingOnly=TRUE)
dest <- if (length(args)) args[[1L]] else file.path(release_dir,"tables")
if (length(args)>1L || file.exists(dest)) stop("A fresh results directory is required.")
dir.create(dirname(dest),recursive=TRUE,showWarnings=FALSE)
stage <- tempfile(".first_stage_",tmpdir=dirname(dest))
if (!dir.create(stage)) stop("Could not create output stage.")
fwrite(city_results,file.path(stage,"city_first_stages.csv"))
fwrite(firm_results,file.path(stage,"firm_first_stages.csv"))
fwrite(leverage,file.path(stage,"city_leave_one_out.csv"),bom=TRUE)
fwrite(input_hashes,file.path(stage,"input_hashes.csv"))
saveRDS(list(city=city_results, firm=firm_results, city_leave_one_out=leverage, hashes=input_hashes),
        file.path(stage,"first_stages.rds"))
if (!file.rename(stage,dest)) stop("Could not publish staged first-stage tables.")
print(city_results[target=="SO2_Target" & province_fe & !control_cod & window==windows[1],
                   .(sample,cities,coefficient_pp,partial_r2,F_province,F_hc1)])
print(firm_results[sample=="all" & window==windows[1] & cluster=="city",
                   .(outcome,endogenous,excluded_F,excluded_p,sw_F,sw_p,partial_r2)])
