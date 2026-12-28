test_that("dm_financial() has the expected structure", {
  skip_if_not_installed("duckdb", "0.10.0")
  skip_if_not_installed("dbplyr")

  financial <- dm_financial()

  expect_s3_class(financial, "dm")
  expect_s4_class(dm_get_con(financial), "duckdb_connection")
  expect_snapshot({
    names(financial)
    dm_get_all_pks(financial)
    dm_get_all_fks(financial)
    dm_nrow(financial)
  })
})

test_that("dm_financial() satisfies its constraints", {
  skip_if_not_installed("duckdb", "0.10.0")
  skip_if_not_installed("dbplyr")

  constraints <- dm_examine_constraints(dm_financial(), .progress = FALSE)
  expect_equal(nrow(constraints), 15)
  expect_true(all(constraints$is_key))
})

test_that("dm_financial() returns the same connection in each call", {
  skip_if_not_installed("duckdb", "0.10.0")
  skip_if_not_installed("dbplyr")

  expect_identical(dm_get_con(dm_financial()), dm_get_con(dm_financial()))
})

test_that("dm_financial() has recent transactions for all accounts with a loan", {
  skip_if_not_installed("duckdb", "0.10.0")
  skip_if_not_installed("dbplyr")

  trans <- collect(dm_financial()$trans)
  loans <- collect(dm_financial()$loans)

  expect_setequal(trans$account_id, loans$account_id)
  expect_equal(range(trans$date), as.Date(c("1998-10-01", "1998-12-31")))
})

test_that("dm_financial_sqlite() copies all tables except `trans`", {
  skip_if_not_installed("duckdb", "0.10.0")
  skip_if_not_installed("dbplyr")
  skip_if_not_installed("RSQLite")

  financial <- dm_financial()
  financial_sqlite <- dm_financial_sqlite()

  expect_s4_class(dm_get_con(financial_sqlite), "SQLiteConnection")
  expect_setequal(names(financial_sqlite), setdiff(names(financial), "trans"))
  expect_equal(
    dm_nrow(financial_sqlite),
    dm_nrow(financial)[names(financial_sqlite)]
  )
})
