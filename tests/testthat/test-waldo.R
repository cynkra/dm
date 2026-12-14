withr::local_seed(20220706)

test_that("waldo", {
  skip_if_not_installed("waldo", "0.3.0")

  dm <- dm_nycflights13()

  expect_snapshot({
    dm %>%
      waldo::compare(dm, max_diffs = 10)
  })
  expect_snapshot({
    dm %>%
      dm_select_tbl(-airlines) %>%
      waldo::compare(dm, max_diffs = 10)
  })
  expect_snapshot({
    dm %>%
      dm_select(airlines, -name) %>%
      waldo::compare(dm, max_diffs = 10)
  })
  expect_snapshot({
    dm %>%
      dm_rm_fk() %>%
      waldo::compare(dm, max_diffs = 10)
  })
  expect_snapshot({
    dm %>%
      dm_rm_pk() %>%
      waldo::compare(dm, max_diffs = 10)
  })
  expect_snapshot({
    dm %>%
      dm_set_colors("yellow" = flights) %>%
      waldo::compare(dm, max_diffs = 10)
  })
  expect_snapshot({
    dm %>%
      dm_zoom_to(flights) %>%
      waldo::compare(dm, max_diffs = 10)
  })
})

test_that("waldo::compare() ignores the random table identifiers (#1387)", {
  skip_if_not_installed("waldo", "0.3.0")

  build_dm <- function(value = 1) {
    dm(a = tibble(x = value), b = tibble(x = 1)) %>%
      dm_add_pk(b, x) %>%
      dm_add_fk(a, x, b)
  }

  x <- build_dm()
  y <- build_dm()

  # Guards against a vacuous test, the comparison is only interesting if the identifiers differ.
  expect_false(identical(dm_get_def(x)$uuid, dm_get_def(y)$uuid))

  expect_length(waldo::compare(x, y), 0)
  expect_equal(x, y)

  # Differences in data and in keys must remain visible.
  expect_gt(length(waldo::compare(x, build_dm(value = 2))), 0)
  expect_gt(length(waldo::compare(x, dm_rm_fk(y, a, x, b))), 0)
  expect_gt(length(waldo::compare(x, dm_rm_pk(y, b))), 0)

  expect_snapshot({
    waldo::compare(x, y)
    waldo::compare(x, build_dm(value = 2))
  })
})
