# =============================================================================
# 02_run_ggir.R
#
# Purpose: Run GGIR (Parts 1–5) on resampled GENEActiv CSV files to extract
#          sleep metrics including sleep period time (SPT), sustained
#          inactivity bouts (SIB), and summary sleep statistics.
#
# Algorithm: HDCZA (sleep detection) + vanHees2015 (SIB classification)
# Epoch:     5-second windows
# Guider:    Sleep log (lights-out / lights-on times)
#
# Input:   Resampled CSV files produced by 01_downsample_100hz_to_857hz.R,
#          organised in per-participant subfolders under `datadir`.
# Output:  GGIR output folder structure written to `outputdir`.
#
# Usage:   Set the three path variables in the "User settings" section, then
#          source the script.
# =============================================================================


# -----------------------------------------------------------------------------
# 0. Libraries
# -----------------------------------------------------------------------------
library(GGIR)
library(data.table)

setDTthreads(1)   # avoid threading conflicts on Windows


# -----------------------------------------------------------------------------
# 1. User settings  –– edit these before running
# -----------------------------------------------------------------------------
datadir        <- "path/to/resampled_csv_data"   # folder of per-participant CSVs
outputdir      <- "path/to/ggir_output"          # GGIR writes all results here
sleep_log_path <- "path/to/sleep_log.csv"        # lights-out / lights-on log
sampling_freq  <- 85.7                           # set to 100 for 100 Hz data


# -----------------------------------------------------------------------------
# 2. Run GGIR
# -----------------------------------------------------------------------------
GGIR(

  # -- Input / output ---------------------------------------------------------
  datadir   = datadir,
  outputdir = outputdir,
  do.report = c(2, 4, 5),

  # -- Parts to run -----------------------------------------------------------
  mode = c(1, 2, 3, 4, 5),
  f0   = 1,    # first file index (1 = start from beginning)
  f1   = 0,    # last  file index (0 = process all files)

  # -- Parallel processing ----------------------------------------------------
  maxNcores  = 8,
  do.parallel = TRUE,

  # -- CSV format (rmc = raw metric column) -----------------------------------
  rmc.dec          = ".",
  rmc.firstrow.acc = 2,              # data starts on row 2 (row 1 = header)
  rmc.col.acc      = 2:4,            # columns: x, y, z
  rmc.col.time     = 1,              # column:  timestamp
  rmc.unit.acc     = "g",
  rmc.unit.time    = "POSIX",
  rmc.format.time  = "%Y-%m-%d %H-%M-%OS",
  rmc.sf           = sampling_freq,
  rmc.noise        = 0.013,          # GENEActiv noise level (g)

  # -- Timezone ---------------------------------------------------------------
  desiredtz = "UTC",
  configtz  = "UTC",

  # -- Epoch / window sizes ---------------------------------------------------
  windowsizes = c(5, 900, 3600),     # 5-second epochs; 15-min and 1-hr summaries

  # -- 24-hour activity parameters --------------------------------------------
  qwindow                 = c(0, 24),
  qwindow_dateformat      = "%Y-%m-%d",
  IVIS_windowsize_minutes = 60,
  IVIS.activity.metric    = 2,
  IVIS_acc_threshold      = 20,
  MX.ig.min.dur           = 10,
  M5L5res                 = 10,
  winhr                   = 5,
  LUXthresholds           = c(0, 100, 500, 1000, 3000, 5000, 10000),
  L5M5window              = c(0, 24),
  cosinor                 = FALSE,
  dayborder               = 0,
  part5_agg2_60seconds    = FALSE,

  # -- Accelerometer metric ---------------------------------------------------
  acc.metric      = "ENMO",
  sensor.location = "wrist",
  do.enmo         = TRUE,
  do.anglez       = TRUE,
  do.anglex       = FALSE,
  do.angley       = FALSE,

  # -- Sleep detection algorithm ----------------------------------------------
  HASPT.algo     = "HDCZA",          # sleep period time detection
  HASIB.algo     = "vanHees2015",    # sustained inactivity bout classification
  anglethreshold = 5,                # degrees
  timethreshold  = 5,                # minutes
  def.noc.sleep  = 1,
  ignorenonwear  = FALSE,

  # -- Sleep log / guider -----------------------------------------------------
  loglocation     = sleep_log_path,
  idloc           = 2,               # participant ID = everything before first "_"
  relyonguider    = FALSE,           # use log to guide, not override, detection
  sleepwindowType = "SPT",

  # -- Data cleaning ----------------------------------------------------------
  includedaycrit          = 0,
  ndayswindow             = 7,
  strategy                = 1,
  maxdur                  = 0,
  hrs.del.start           = 0,
  hrs.del.end             = 0,
  includedaycrit.part5    = 0.667,
  excludefirstlast.part5  = FALSE,
  excludefirstlast        = FALSE,
  excludefirst.part4      = FALSE,
  excludelast.part4       = FALSE,
  includenightcrit        = 0,
  max_calendar_days       = 0,
  minimum_MM_length.part5 = 1,
  do.imp                  = TRUE,

  # -- Miscellaneous ----------------------------------------------------------
  overwrite        = TRUE,
  print.filename   = FALSE,
  outliers.only    = FALSE,
  criterror        = 0,
  do.visual        = TRUE
)

cat("\nGGIR processing complete. Results written to:\n", outputdir, "\n")
