# Tests that are specific to DuckDB.
# The regions between `# BEGIN generated` and `# END generated` are copied from `backend-template.R`
# by `helper-sync.R`, edit them there.

# Without a database ------------------------------------------------------------------------

# Nothing here: DuckDB runs in memory wherever the duckdb package is installed,
# so every test of the SQL that dm generates for it can run against the real thing below.

# Live --------------------------------------------------------------------------------------

# These tests are skipped only where the duckdb package is missing.
# Each snapshot is taken with `variant = "live"` all the same, `helper-backend.R` says why.

test_that("dummy", {
  # testthat keeps the snapshots of a skipped test only for a variant that the run already wrote to.
  # This snapshot is taken first and wherever the file runs.
  # The live snapshots then survive a run in which the first live tests skip and later ones do not.
  expect_snapshot(variant = "live", {
    "dummy"
  })
})

# BEGIN generated: live
test_that("dm_sql()", {
  con <- test_con_duckdb()

  # https://github.com/tidyverse/dbplyr/pull/1190
  skip_if(is(con, "MySQLConnection"))

  # dbplyr 2.6.1 writes a cast on Postgres as `("a")::INTEGER`, no longer as `CAST("a" AS INTEGER)`.
  # Both mean the same to the server, and the Postgres snapshots record the newer form.
  # The other backends are not affected, see tidyverse/dbplyr#1875.
  if (is(con, "PqConnection")) {
    skip_if_not_installed("dbplyr", "2.6.1")
  }

  # The fixture is copied to the source that `DM_TEST_SRC` names when it is first used.
  # Using it here first keeps the conditions of that copy out of the snapshot.
  dm <- suppress_duckdb_autoinc_warning(dm_for_filter_df())

  expect_snapshot(variant = "live", {
    dm %>%
      dm_sql(con)
  })

  expect_snapshot(variant = "live", {
    dm(x = data.frame(a = strrep("x", 300))) %>%
      dm_sql(con)
  })

  expect_snapshot(variant = "live", {
    dm(x = data.frame(a = strrep("x", 10000))) %>%
      dm_sql(con)
  })
})

test_that("build_copy_queries()", {
  con <- test_con_duckdb()

  dm <- suppress_duckdb_autoinc_warning(dm_for_filter_df())

  expect_snapshot(variant = "live", {
    dm %>%
      build_copy_queries(con, .) %>%
      as.list() # to print full queries
  })
})

test_that("long text columns with copy_dm_to()", {
  con <- test_con_duckdb()

  dm <- dm(x = data.frame(a = strrep("x", 300)))
  dm_out <- copy_dm_to(con, dm)
  expect_equal(collect(dm_out$x)$a, dm$x$a)
  dm_out_out <- copy_dm_to(con, dm_out)
  expect_equal(collect(dm_out_out$x)$a, dm$x$a)

  dm <- dm(x = data.frame(a = strrep("x", 10000)))
  dm_out <- copy_dm_to(con, dm)
  expect_equal(collect(dm_out$x)$a, dm$x$a)
  dm_out_out <- copy_dm_to(con, dm_out)
  expect_equal(collect(dm_out_out$x)$a, dm$x$a)
})

test_that("check_key() on a table in the database", {
  con <- test_con_duckdb()

  data <- tibble(a = c(1, 2, 1), b = c(1, 4, 1), c = c(5, 6, 7))
  remote <- copy_to(con, data, name = unique_db_table_name("check_key"), temporary = TRUE)

  expect_silent(check_key(remote, c))
  expect_silent(check_key(remote, a, c))
  expect_dm_error(check_key(remote, a), class = "not_unique_key")
  expect_dm_error(check_key(remote, a, b), class = "not_unique_key")
})

test_that("a dm in the database prints its source and joins without matching NA", {
  con <- test_con_duckdb()

  dm <- dm(
    parent = tibble(id = c(1L, 2L, NA), x = c("a", "b", "c")),
    child = tibble(id = c(1L, NA), y = c("d", "e"))
  ) %>%
    dm_add_pk(parent, id) %>%
    dm_add_fk(child, id, parent)

  remote <- copy_dm_to(con, dm, set_key_constraints = FALSE)

  # The line that names the source carries the version and the location of the database.
  expect_snapshot(
    variant = "live",
    transform = function(x) sub("^src: .*$", "src:  <source>", x),
    {
      remote
    }
  )

  # A join of lazy tables does not match `NA` to `NA`, see `resolve_na_matches()`.
  expect_identical(
    remote %>%
      dm_zoom_to(child) %>%
      left_join(parent) %>%
      pull_tbl() %>%
      collect() %>%
      arrange(y),
    tibble(id = c(1L, NA), y = c("d", "e"), x = c("a", NA))
  )
})

test_that("dm_rows_truncate() empties tables in the database", {
  con <- test_con_duckdb()
  local_options(lifecycle_verbosity = "quiet")

  remote <- copy_dm_to(con, dm(x = tibble(a = 1:3), y = tibble(b = 1:2)))
  rows <- copy_dm_to(con, dm(x = tibble(a = 1L)))

  dm_rows_truncate(remote, rows, in_place = TRUE)

  expect_identical(collect(pull_tbl(remote, x)), tibble(a = integer()))
  expect_identical(collect(pull_tbl(remote, y)), tibble(b = 1:2))
})
# END generated: live
