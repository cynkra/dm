test_that("snapshot test", {
  skip_if_src_not("df")

  expect_snapshot({
    dm_for_filter() %>%
      dm_sql(test_src_duckdb()$con)
  })
})

test_that("dm_dml_load() splits large tables on SQL Server (#2467)", {
  # Keep the source, its connection is closed on garbage collection
  src <- test_src_sqlite()
  con <- src$con

  # Same statement structure, but can be run without a server
  local_mocked_bindings(is_mssql = function(dest) TRUE)

  load_sizes <- function(n) {
    load <- dm_dml_load(dm(x = tibble(a = seq_len(n))), con)
    lengths(regmatches(load$x, gregexpr("\\([0-9]+\\)", load$x)))
  }

  expect_equal(load_sizes(1), 1)
  expect_equal(load_sizes(1000), 1000)
  expect_equal(load_sizes(1001), c(1000, 1))
  expect_equal(load_sizes(2500), c(1000, 1000, 500))
  expect_length(dm_dml_load(dm(x = tibble(a = integer())), con), 0)
})

test_that("dm_dml_load() creates one statement per table on other databases (#2467)", {
  src <- test_src_sqlite()

  expect_length(dm_dml_load(dm(x = tibble(a = 1:2500)), src$con)$x, 1)
})

test_that("split load statements add all rows once and in order (#2467)", {
  # Keep the source, its connection is closed on garbage collection
  src <- test_src_sqlite()
  con <- src$con
  local_mocked_bindings(is_mssql = function(dest) TRUE)

  x <- tibble(a = 1:2500, b = paste0("row ", a))
  sql <- dm_sql(dm(x), con)
  expect_s4_class(sql$load$x, "SQL")

  walk(unlist(sql[c("pre", "load")]), ~ DBI::dbExecute(con, .x))
  expect_equal(as_tibble(DBI::dbGetQuery(con, "SELECT * FROM x ORDER BY rowid")), x)
})

test_that("snapshot test for split load statements (#2467)", {
  # Keep the source, its connection is closed on garbage collection
  src <- test_src_sqlite()
  con <- src$con
  local_mocked_bindings(is_mssql = function(dest) TRUE, mssql_load_chunk_size = 2L)

  expect_snapshot({
    dm(x = tibble(a = 1:3, b = letters[1:3])) %>%
      dm_add_pk(x, a, autoincrement = TRUE) %>%
      dm_dml_load(con)
  })
})

test_that("copy_dm_to() loads large tables with autoincrement on SQL Server (#2467)", {
  skip_if_src_not("mssql")

  dm <- dm(x = tibble(a = 1:2500, b = paste0("row ", a))) %>%
    dm_add_pk(x, a, autoincrement = TRUE)

  expect_length(dm_dml_load(dm, my_test_con())$x, 3)

  dm_out <- copy_dm_to(my_test_con(), dm)
  expect_equal(arrange(collect(dm_out$x), a), dm$x)
})

test_that("copy_dm_to() loads statements with only missing values on SQL Server (#2467)", {
  skip_if_src_not("mssql")

  # All columns are missing in the second and third statement.
  # SQL Server rejects casts from integer to date,
  # but accepts them for a `VALUES` column that consists of untyped `NULL`s.
  only_first <- function(x) vec_slice(x, c(1L, rep(NA_integer_, 2499)))
  dm <- dm(
    x = tibble(
      date = only_first(as.Date("2020-01-02")),
      datetime = only_first(as.POSIXct("2020-01-02 03:04:05", tz = "UTC")),
      chr = only_first("a"),
      int = only_first(1L),
      dbl = only_first(1.5),
      lgl = only_first(TRUE)
    )
  )

  expect_length(dm_dml_load(dm, my_test_con())$x, 3)

  dm_out <- copy_dm_to(my_test_con(), dm)
  expect_equal(arrange(collect(dm_out$x), is.na(int)), dm$x)
})
