# Connections for the backend files, `test-backend-<name>.R`.
#
# `test_con_<name>()` returns a live connection to that backend whatever `DM_TEST_SRC` is,
# so that a run on data frames can also test against the databases.
# The connection parameters are those of `test_src_<name>()` in `helper-config-db.R`.
#
# A backend that runs in memory, such as DuckDB, is tested wherever its package is installed.
# A backend that needs a server is opt-in, because a live test writes to the database it reaches.
# Without connection parameters, that is whatever libpq or the driver resolves by default.
# The environment variable `DM_TEST_LIVE` holds the backends to test live, separated by commas,
# as in `DM_TEST_LIVE=postgres,maria`.
# The backend that `DM_TEST_SRC` names counts as requested too.
# Without a request, `test_con_<name>()` skips the calling test and connects to nothing.
# With a request, it fails if the driver package or the server is missing,
# so that a run that asks for a backend cannot turn green by skipping it.
#
# A test that calls `test_con_<name>()` takes each of its snapshots with `variant = "live"`.
# They are then kept in `_snaps/live/backend-<name>.md`,
# and `_snaps/backend-<name>.md` holds only the snapshots of the tests that always run.
# testthat writes a changed snapshot file anew from the tests that ran, without the skipped ones,
# so in a shared file, accepting a change from a run without the server deletes the live snapshots.
# DuckDB follows the rule although its live tests are skipped only without the duckdb package.
# The shared tests come from one template,
# and a test without a database that is added to its file later is safe from the start.

test_con_duckdb <- function() {
  test_con_backend("duckdb", pkg = "duckdb", server = FALSE)
}

test_con_postgres <- function() {
  test_con_backend("postgres", pkg = "RPostgres", server = TRUE)
}

# The backends that the run asks for by name.
backends_requested <- function() {
  live <- trimws(strsplit(Sys.getenv("DM_TEST_LIVE"), ",", fixed = TRUE)[[1]])
  live <- live[live != ""]

  # A misspelled name would otherwise skip its backend in silence.
  known <- map_lgl(live, ~ exists(paste0("test_src_", .x), mode = "function"))
  if (!all(known)) {
    abort(paste0(
      "Unknown backend in the environment variable `DM_TEST_LIVE`: ",
      paste(live[!known], collapse = ", ")
    ))
  }

  union(live, my_test_src_name)
}

# Failed attempts are remembered here and not in `cache`,
# because `cache` outlives `load_all()` and a server may have come up in the meantime.
# Every later test then fails at once, instead of waiting for the server again.
backend_unavailable <- new_environment()

test_con_backend <- function(name, pkg, server) {
  requested <- name %in% backends_requested()

  # This check comes first and there is no `skip_on_cran()`:
  # without a request, a server is not contacted anywhere, and a request wins over every skip.
  if (server && !requested) {
    testthat::skip(paste0(
      "Live tests on ",
      name,
      " are opt-in: add `",
      name,
      "` to the environment variable `DM_TEST_LIVE` to run them"
    ))
  }

  for (needed in c("DBI", "dbplyr", pkg)) {
    if (!requested) {
      testthat::skip_if_not_installed(needed)
    } else if (!is_installed(needed)) {
      abort(paste0("Live tests on ", name, " are requested but {", needed, "} is not installed"))
    }
  }

  if (env_has(backend_unavailable, name)) {
    backend_fail(backend_unavailable[[name]], requested)
  }

  # The source is kept, not only its connection,
  # because dbplyr closes the connection as soon as the source is garbage-collected.
  # Kept in `cache`, one connection serves the whole process and is never leaked.
  key <- paste0("backend_src_", name)
  src <- env_get(cache, key, default = NULL)
  if (!is.null(src) && DBI::dbIsValid(src$con)) {
    return(src$con)
  }

  src <- tryCatch(
    get(paste0("test_src_", name), mode = "function")(),
    error = function(e) {
      message <- paste0("No connection to ", name, ": ", conditionMessage(e))
      backend_unavailable[[name]] <- message
      backend_fail(message, requested)
    }
  )
  env_poke(cache, key, src)
  src$con
}

# Only a backend in memory gets here without a request, and its absence is no failure.
backend_fail <- function(message, requested) {
  if (requested) {
    abort(paste0(
      message,
      "\nLive tests on this backend are requested by `DM_TEST_LIVE` or `DM_TEST_SRC`."
    ))
  }
  testthat::skip(message)
}

# A name for an object that a live test creates on a server,
# unique so that concurrent runs against one server do not collide.
backend_name <- function(prefix) {
  as.character(unique_db_table_name(prefix))
}

# Removes a Postgres schema and everything in it when the calling test ends,
# whether or not the test got as far as creating it.
# Postgres reports every object it drops along the way in a notice, which is muffled here.
defer_drop_schema_postgres <- function(con, schema, envir = parent.frame()) {
  sql <- paste0("DROP SCHEMA IF EXISTS ", DBI::dbQuoteIdentifier(con, schema), " CASCADE")
  withr::defer(try(suppressMessages(DBI::dbExecute(con, sql))), envir = envir)
}
