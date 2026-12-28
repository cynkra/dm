# Template for the blocks that are the same in every `test-backend-<name>.R`.
#
# `helper-sync.R` copies each region below into the region of the same name in each backend file,
# with the placeholder `.BACKEND.`, dots included, replaced by the name of the backend.
# Every backend file must have every region.
# Edit a shared test here, and a test for one backend in its own file, outside the regions.
# This file is no test file and is not part of the built package.
#
# Every snapshot of a live test is taken with `variant = "live"`, `helper-backend.R` says why.

# BEGIN generated: live
test_that("dm_sql()", {
  con <- test_con_.BACKEND.()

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
  con <- test_con_.BACKEND.()

  dm <- suppress_duckdb_autoinc_warning(dm_for_filter_df())

  expect_snapshot(variant = "live", {
    dm %>%
      build_copy_queries(con, .) %>%
      as.list() # to print full queries
  })
})

test_that("long text columns with copy_dm_to()", {
  con <- test_con_.BACKEND.()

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
  con <- test_con_.BACKEND.()

  data <- tibble(a = c(1, 2, 1), b = c(1, 4, 1), c = c(5, 6, 7))
  remote <- copy_to(con, data, name = unique_db_table_name("check_key"), temporary = TRUE)

  expect_silent(check_key(remote, c))
  expect_silent(check_key(remote, a, c))
  expect_dm_error(check_key(remote, a), class = "not_unique_key")
  expect_dm_error(check_key(remote, a, b), class = "not_unique_key")
})

test_that("a dm in the database prints its source and joins without matching NA", {
  con <- test_con_.BACKEND.()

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
  con <- test_con_.BACKEND.()
  local_options(lifecycle_verbosity = "quiet")

  remote <- copy_dm_to(con, dm(x = tibble(a = 1:3), y = tibble(b = 1:2)))
  rows <- copy_dm_to(con, dm(x = tibble(a = 1L)))

  dm_rows_truncate(remote, rows, in_place = TRUE)

  expect_identical(collect(pull_tbl(remote, x)), tibble(a = integer()))
  expect_identical(collect(pull_tbl(remote, y)), tibble(b = 1:2))
})
# END generated: live
