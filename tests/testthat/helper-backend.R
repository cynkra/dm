# Connections for the backend files, `test-backend-<name>.R`.
#
# `test_con_<name>()` returns a live connection to that backend whatever `DM_TEST_SRC` is,
# so that a run on data frames also tests against every server that answers.
# It skips the calling test if the driver package or the server is missing.
# The connection parameters are those of `test_src_<name>()` in `helper-config-db.R`.
#
# A test that calls `test_con_<name>()` takes each of its snapshots with `variant = "live"`.
# They are then kept in `_snaps/live/backend-<name>.md`,
# and `_snaps/backend-<name>.md` holds only the snapshots of the tests that always run.
# testthat writes a changed snapshot file anew from the tests that ran, without the skipped ones,
# so in a shared file, accepting a change from a run without the server deletes every live snapshot.
# DuckDB follows the rule although its live tests are skipped only where the duckdb package is missing:
# the shared tests come from one template,
# and a test without a database that is added to its file later is safe from the start.

test_con_duckdb <- function() {
  test_con_backend("duckdb", pkg = "duckdb", server = FALSE)
}

test_con_postgres <- function() {
  test_con_backend("postgres", pkg = "RPostgres", server = TRUE)
}

# Failed attempts are remembered here and not in `cache`,
# because `cache` outlives `load_all()` and a server may have come up in the meantime.
backend_unavailable <- new_environment()

test_con_backend <- function(name, pkg, server) {
  testthat::skip_if_not_installed("DBI")
  testthat::skip_if_not_installed("dbplyr")
  testthat::skip_if_not_installed(pkg)
  # A server that happens to answer on a machine of CRAN is not ours to write to.
  if (server) {
    testthat::skip_on_cran()
  }

  if (env_has(backend_unavailable, name)) {
    testthat::skip(backend_unavailable[[name]])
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
      # A run that asks for this backend by `DM_TEST_SRC` must not turn green by skipping.
      if (my_test_src_name == name) {
        abort(message)
      }
      backend_unavailable[[name]] <- message
      testthat::skip(message)
    }
  )
  env_poke(cache, key, src)
  src$con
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
