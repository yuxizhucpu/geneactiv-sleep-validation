# =============================================================================
# 01_downsample_100hz_to_857hz.R
#
# Purpose: Downsample GENEActiv accelerometer recordings from 100 Hz to 85.7 Hz
#          using a 6/7 rational resampling ratio. Files already recorded at
#          85.7 Hz are reformatted and written out unchanged.
#
# Input:   Binary (.bin) GENEActiv files organised in per-participant subfolders
#          under `acc_folder_100hz`.
# Output:  CSV files (timestamp, x, y, z) written to matching subfolders under
#          `acc_folder_857hz`.
#
# Usage:   Set the three path variables in the "User settings" section, then
#          source the script or run it section by section.
# =============================================================================


# -----------------------------------------------------------------------------
# 0. Libraries
# -----------------------------------------------------------------------------
library(GENEAread)   # read .bin files
library(gsignal)     # resample()
library(parallel)    # makeCluster / parLapply
library(data.table)  # fast CSV writing


# -----------------------------------------------------------------------------
# 1. User settings  –– edit these before running
# -----------------------------------------------------------------------------
acc_folder_100hz <- "path/to/100hz_data"       # root folder of raw .bin files
acc_folder_857hz <- "path/to/857hz_output"     # destination for resampled CSVs
n_cores          <- 10                          # parallel workers


# -----------------------------------------------------------------------------
# 2. Resampling parameters  (100 * 6/7 ≈ 85.714 Hz)
# -----------------------------------------------------------------------------
freq_target <- 85.7
resample_p  <- 6L   # upsample factor
resample_q  <- 7L   # downsample factor


# -----------------------------------------------------------------------------
# 3. Core function: process one .bin file
# -----------------------------------------------------------------------------
process_bin <- function(f, out_subfolder, freq_target, resample_p, resample_q) {

  tryCatch({

    # -- Read and calibrate raw data ------------------------------------------
    raw_data    <- read.bin(f, calibrate = TRUE)
    actual_freq <- raw_data$freq
    acc_data    <- raw_data$data.out   # columns: [timestamp, x, y, z]

    if (round(actual_freq) == 100) {

      # -- Resample 100 Hz → 85.7 Hz ------------------------------------------
      resampled <- gsignal::resample(acc_data[, 2:4], resample_p, resample_q)
      x_r <- resampled[, 1]
      y_r <- resampled[, 2]
      z_r <- resampled[, 3]

      n_samples    <- length(x_r)
      start_ts     <- as.numeric(acc_data[1, 1])
      new_ts       <- start_ts + (seq_len(n_samples) - 1L) / freq_target
      new_datetime <- format(
        as.POSIXct(new_ts, origin = "1970-01-01", tz = "UTC"),
        "%Y-%m-%d %H-%M-%OS3"
      )

      out_dt <- data.table(timestamp = new_datetime,
                           x = x_r, y = y_r, z = z_r)
      suffix <- "_857hz.csv"

    } else {

      # -- Pass through non-100 Hz files (e.g. native 85.7 Hz) ----------------
      n_samples    <- nrow(acc_data)
      start_ts     <- as.numeric(acc_data[1, 1])
      orig_ts      <- start_ts + (seq_len(n_samples) - 1L) / actual_freq
      new_datetime <- format(
        as.POSIXct(orig_ts, origin = "1970-01-01", tz = "UTC"),
        "%Y-%m-%d %H-%M-%OS3"
      )

      out_dt <- data.table(timestamp = new_datetime,
                           x = acc_data[, 2],
                           y = acc_data[, 3],
                           z = acc_data[, 4])
      suffix <- paste0("_", round(actual_freq), "hz.csv")
    }

    out_file <- file.path(out_subfolder,
                          paste0(tools::file_path_sans_ext(basename(f)), suffix))
    fwrite(out_dt, out_file)
    return(paste("OK:", basename(out_file)))

  }, error = function(e) {
    paste("ERROR in", basename(f), ":", conditionMessage(e))
  })
}


# -----------------------------------------------------------------------------
# 4. Build job list: one entry per .bin file across all participant subfolders
# -----------------------------------------------------------------------------
dir.create(acc_folder_857hz, showWarnings = FALSE, recursive = TRUE)

subfolders <- sort(list.dirs(acc_folder_100hz,
                             full.names  = TRUE,
                             recursive   = FALSE))

job_list <- lapply(subfolders, function(subfolder) {
  folder_id     <- basename(subfolder)
  out_subfolder <- file.path(acc_folder_857hz, folder_id)
  dir.create(out_subfolder, showWarnings = FALSE, recursive = TRUE)

  bin_files <- list.files(subfolder, pattern = "\\.bin$", full.names = TRUE)
  if (length(bin_files) == 0L) return(NULL)

  lapply(bin_files, function(f) list(f = f, out_subfolder = out_subfolder))
})

job_list <- Filter(Negate(is.null), unlist(job_list, recursive = FALSE))
cat("Total jobs:", length(job_list), "\n")
cat("Using", n_cores, "cores\n\n")


# -----------------------------------------------------------------------------
# 5. Run in parallel
# -----------------------------------------------------------------------------
cl <- makeCluster(min(n_cores, length(job_list)))

clusterExport(cl,
              varlist = c("freq_target", "resample_p", "resample_q",
                          "read.bin", "process_bin"),
              envir   = environment())

clusterEvalQ(cl, {
  library(GENEAread)
  library(gsignal)
  library(data.table)
})

results <- parLapply(cl, job_list, function(job) {
  process_bin(job$f,
              out_subfolder = job$out_subfolder,
              freq_target   = freq_target,
              resample_p    = resample_p,
              resample_q    = resample_q)
})

stopCluster(cl)


# -----------------------------------------------------------------------------
# 6. Report results
# -----------------------------------------------------------------------------
results_vec <- unlist(results)
cat("\n--- Summary ---\n")
cat("Completed:", sum(startsWith(results_vec, "OK")), "\n")
cat("Errors:   ", sum(startsWith(results_vec, "ERROR")), "\n\n")

errors <- results_vec[startsWith(results_vec, "ERROR")]
if (length(errors)) {
  cat("Failed files:\n")
  cat(paste(errors, collapse = "\n"), "\n")
}
