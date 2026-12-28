skip_if_error <- function(expr) {
  tryCatch(
    force(expr),
    error = function(e) {
      skip(e$message)
    }
  )
}

skip_if_remote_src <- function(src = my_test_src()) {
  if (is_db(src)) skip("works only locally")
}

skip_if_src <- function(...) {
  if (my_test_src_name %in% c(...)) {
    skip(glue::glue("does not work on {commas(tick(c(...)))}"))
  }
}

skip_if_src_not <- function(...) {
  if (!(my_test_src_name %in% c(...))) {
    skip(glue::glue("only works on {commas(tick(c(...)))}"))
  }
}

skip_if_schema_supported <- function() {
  not_ok_dbs <- schema_supported_dbs()[["test_shortcut"]]
  skip_if_src(not_ok_dbs)
}
skip_if_schema_not_supported <- function() {
  not_ok_dbs <- schema_supported_dbs()[["test_shortcut"]]
  skip_if_src_not(not_ok_dbs)
}

skip_if_ide <- function() {
  if (!isTRUE(as.logical(Sys.getenv("CI")))) {
    skip("Slow test. To run, set CI=true")
  }
}

skip_if_offline <- function() {
  if (Sys.getenv("DM_OFFLINE") != "") {
    skip("DM_OFFLINE environment variable set")
  }
  testthat::skip_if_offline()
}

suppress_mssql_message <- function(code) {
  if (my_test_src_name == "mssql") {
    suppressMessages(code)
  } else {
    code
  }
}

suppress_mssql_warning <- function(code) {
  if (my_test_src_name == "mssql") {
    suppressWarnings(code)
  } else {
    code
  }
}

# `copy_dm_to()` warns when it copies a dm with an autoincrement key to DuckDB,
# also when it copies a fixture to the source that `DM_TEST_SRC=test-duckdb` names.
# Only that warning is muffled, any other one still reaches the test.
suppress_duckdb_autoinc_warning <- function(code) {
  withCallingHandlers(
    code,
    warning = function(cnd) {
      message <- conditionMessage(cnd)
      if (grepl("Autoincrementing columns not yet supported for DuckDB", message, fixed = TRUE)) {
        cnd_muffle(cnd)
      }
    }
  )
}

# Detects the CI build that uncomments the "# INSTRUMENT: validate" lines,
# in which every constructed dm is checked with dm_validate().
is_instrumented_validation <- function() {
  any(grepl("dm_validate", deparse(body(dm_from_def)), fixed = TRUE))
}

skip_if_instrumented_validation <- function() {
  skip_if(
    is_instrumented_validation(),
    "constructors accept more than dm_validate() does"
  )
}
