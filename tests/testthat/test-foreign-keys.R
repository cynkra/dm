test_that("dm_add_fk() works as intended?", {
  expect_dm_error(
    dm_test_obj() %>%
      dm_add_fk(dm_table_1, a, dm_table_4),
    class = "ref_tbl_has_no_pk"
  )

  expect_dm_error(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_1, a, dm_table_4),
    class = "fk_exists"
  )

  expect_snapshot({
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      get_all_keys()
  })
})

test_that("dm_has_fk() and dm_get_fk() work as intended?", {
  local_options(lifecycle_verbosity = "quiet")

  expect_identical(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_get_fk(dm_table_1, dm_table_4),
    new_keys("a")
  )

  expect_true(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_has_fk(dm_table_2, dm_table_4)
  )

  expect_identical(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_get_fk(dm_table_2, dm_table_4),
    new_keys("c")
  )

  expect_false(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_has_fk(dm_table_3, dm_table_4)
  )

  expect_identical(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_get_fk(dm_table_3, dm_table_4),
    new_keys(character(0))
  )
})

test_that("dm_rm_fk() works as intended?", {
  expect_silent(expect_true(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_rm_fk(dm_table_2, c, dm_table_4) %>%
      dm_has_fk_impl("dm_table_1", "dm_table_4")
  ))

  expect_silent(expect_false(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_rm_fk(dm_table_2, c, dm_table_4) %>%
      dm_has_fk_impl("dm_table_2", "dm_table_4")
  ))

  expect_message(expect_false(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_rm_fk(dm_table_2, NULL, dm_table_4) %>%
      dm_has_fk_impl("dm_table_2", "dm_table_4")
  ))

  expect_dm_error(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_1, a, dm_table_4) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_rm_fk(dm_table_2, z, dm_table_4),
    class = "is_not_fkc"
  )

  expect_dm_error(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_add_fk(dm_table_2, c, dm_table_4) %>%
      dm_rm_fk(dm_table_2, c, dm_table_4) %>%
      dm_rm_fk(dm_table_2, c, dm_table_4),
    class = "is_not_fkc"
  )

  # Bad input
  expect_dm_error(
    dm_for_filter() %>%
      dm_rm_fk(tf_x),
    class = "table_not_in_dm"
  )

  expect_dm_error(
    dm_for_filter() %>%
      dm_rm_fk(columns = x),
    class = "is_not_fkc"
  )

  expect_dm_error(
    dm_for_filter() %>%
      dm_rm_fk(ref_table = tf_x),
    class = "table_not_in_dm"
  )

  expect_dm_error(
    dm_for_filter() %>%
      dm_rm_fk(ref_columns = x),
    class = "is_not_fkc"
  )
})


test_that("dm_rm_fk() works with partial matching", {
  expect_snapshot({
    # Only table
    dm_for_filter() %>%
      dm_rm_fk(tf_5) %>%
      get_all_keys()

    # Only columns
    dm_for_filter() %>%
      dm_rm_fk(columns = l) %>%
      get_all_keys()

    # Only columns, compound
    dm_for_filter() %>%
      dm_rm_fk(columns = c(e, e1)) %>%
      get_all_keys()

    # Only ref_table
    dm_for_filter() %>%
      dm_rm_fk(ref_table = tf_3) %>%
      get_all_keys()

    # Only ref_columns, compound
    dm_for_filter() %>%
      dm_rm_fk(ref_columns = c(f, f1)) %>%
      get_all_keys()

    # All foreign keys
    dm_for_filter() %>%
      dm_rm_fk() %>%
      get_all_keys()
  })
})


test_that("dm_rm_fk() produces no message when removing FK to PK in presence of FK to non-PK", {
  p <- tibble(p_id = 1, p2_id = 1)
  c1 <- tibble(p_id = 1)
  c2 <- tibble(p2_id = 1)

  my_dm <-
    dm(p, c1, c2) %>%
    dm_add_pk(p, p_id) %>%
    dm_add_fk(c1, p_id, p) %>%
    dm_add_fk(c2, p2_id, p, p2_id)

  expect_silent(my_dm %>% dm_rm_fk(c1, p_id, p))
})


test_that("dm_enum_fk_candidates() works as intended?", {
  skip_if_ide()

  # `anti_join()` doesn't distinguish between `dbl` and `int`
  tbl_fk_candidates_tf_1_tf_4 <- tribble(
    ~column , ~candidate , ~why       ,
    "a"     , TRUE       , ""         ,
    "b"     , FALSE      , "<reason>"
  ) %>%
    rename(columns = column) %>%
    mutate(columns = new_keys(columns))

  expect_identical(
    dm_test_obj() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_enum_fk_candidates(dm_table_1, dm_table_4) %>%
      mutate(why = if_else(why != "", "<reason>", "")) %>%
      collect(),
    tbl_fk_candidates_tf_1_tf_4
  )

  tbl_tf_3_tf_4 <- tibble::tribble(
    ~column , ~candidate , ~why       ,
    "c"     , FALSE      , "<reason>"
  ) %>%
    rename(columns = column) %>%
    mutate(columns = new_keys(columns))

  expect_identical(
    dm_test_obj_2() %>%
      dm_add_pk(dm_table_4, c) %>%
      dm_enum_fk_candidates(dm_table_3, dm_table_4) %>%
      mutate(why = if_else(why != "", "<reason>", "")),
    tbl_tf_3_tf_4
  )

  tbl_tf_4_tf_3 <- tibble::tribble(
    ~column , ~candidate , ~why ,
    "c"     , TRUE       , ""
  ) %>%
    rename(columns = column) %>%
    mutate(columns = new_keys(columns))

  expect_identical(
    dm_test_obj() %>%
      dm_add_pk(dm_table_3, c) %>%
      dm_enum_fk_candidates(dm_table_4, dm_table_3),
    tbl_tf_4_tf_3
  )

  expect_dm_error(
    dm_enum_fk_candidates(dm_test_obj(), dm_table_1, dm_table_4),
    class = "ref_tbl_has_no_pk"
  )

  expect_snapshot({
    dm_nycflights13() %>%
      dm_enum_fk_candidates(flights, airports) %>%
      mutate(why = if_else(why != "", "<reason>", ""))
  })
})

test_that("enum_fk_candidates() works properly", {
  # FIXME: COMPOUND: Test for tf_2 -> tf_3 and other combinations too
  expect_silent(
    expect_equivalent_why(
      enum_fk_candidates(dm_zoomed(), tf_1),
      dm_enum_fk_candidates(dm_for_filter(), tf_2, tf_1)
    )
  )
})

test_that("can add foreign key with cascade", {
  expect_snapshot({
    dm(a = tibble(x = 1), b = tibble(x = 1)) %>%
      dm_add_fk(a, x, b, x, on_delete = "cascade") %>%
      dm_get_all_fks()
  })
})

test_that("bogus arguments are rejected", {
  expect_snapshot(error = TRUE, {
    dm(a = tibble(x = 1), b = tibble(x = 1)) %>%
      dm_add_fk(a, x, b, x, on_delete = "bogus")
    dm(a = tibble(x = 1), b = tibble(x = 1)) %>%
      dm_add_fk(a, x, b, x, on_delete = letters)
  })
})

test_that("dm_add_fk() rejects renaming in column selections (#739)", {
  my_dm <-
    dm(parent = tibble(pk = 1), child = tibble(fk = 1)) %>%
    dm_add_pk(parent, pk)

  expect_snapshot(error = TRUE, {
    dm_add_fk(my_dm, child, fk, parent, c(zz = pk))
    dm_add_fk(my_dm, child, c(zz = fk), parent, pk)
    dm_add_fk(my_dm, child, fk, parent, all_of(c(fk = "pk")))
  })

  expect_identical(
    dm_add_fk(my_dm, child, c(fk = fk), parent, c(pk = pk)),
    dm_add_fk(my_dm, child, fk, parent, pk)
  )
})

test_that("dm_add_fk() rejects a key length mismatch", {
  my_dm <-
    dm(parent = tibble(a = 1), child = tibble(x = 1, y = 1)) %>%
    dm_add_pk(parent, a)

  expect_snapshot(error = TRUE, {
    dm_add_fk(my_dm, child, c(x, y), parent)
  })
})

test_that("dm_add_rk() is equivalent to dm_add_fk()", {
  my_dm <-
    dm(
      parent = tibble(a = 1:3, b = 4:6),
      child = tibble(x = 1:2, y = 4:5)
    )

  dm_single <- dm_add_pk(my_dm, parent, a)
  dm_compound <- dm_add_pk(my_dm, parent, c(a, b))

  expect_identical(
    dm_add_rk(dm_single, parent, x, child),
    dm_add_fk(dm_single, child, x, parent)
  )
  expect_identical(
    dm_add_rk(dm_compound, parent, c(x, y), child),
    dm_add_fk(dm_compound, child, c(x, y), parent)
  )
  expect_identical(
    dm_add_rk(dm_single, parent, x, child, on_delete = "cascade"),
    dm_add_fk(dm_single, child, x, parent, on_delete = "cascade")
  )
  expect_identical(
    dm_add_rk(dm_compound, parent, c(x, y), child, check = TRUE),
    dm_add_fk(dm_compound, child, c(x, y), parent, check = TRUE)
  )
})

test_that("dm_add_rk() supports strings, tidyselect and embracing", {
  my_dm <-
    dm(parent = tibble(a = 1), child = tibble(x = 1)) %>%
    dm_add_pk(parent, a)

  add_rk <- function(dm, ref_table, columns, table) {
    dm_add_rk(dm, {{ ref_table }}, {{ columns }}, {{ table }})
  }

  expected <- dm_add_fk(my_dm, child, x, parent)
  expect_identical(dm_add_rk(my_dm, "parent", "x", "child"), expected)
  expect_identical(dm_add_rk(my_dm, parent, starts_with("x"), child), expected)
  expect_identical(add_rk(my_dm, parent, x, child), expected)
})

test_that("dm_add_rk() output", {
  expect_snapshot({
    dm(parent = tibble(a = 1, b = 1), child = tibble(x = 1, y = 1)) %>%
      dm_add_pk(parent, c(a, b)) %>%
      dm_add_rk(parent, c(x, y), child, on_delete = "cascade") %>%
      dm_get_all_fks()
  })
})

test_that("dm_add_rk() errors", {
  no_pk <- dm(parent = tibble(a = 1), child = tibble(x = 2))
  my_dm <- dm_add_pk(no_pk, parent, a)

  expect_snapshot(error = TRUE, {
    # No primary key
    dm_add_rk(no_pk, parent, x, child)
    # Non-empty dots
    dm_add_rk(my_dm, parent, x, child, a)
    # Zoomed
    dm_add_rk(dm_zoom_to(my_dm, parent), parent, x, child)
    # Failed check
    dm_add_rk(my_dm, parent, x, child, check = TRUE)
    # Bad columns
    dm_add_rk(my_dm, parent, z, child)
    dm_add_rk(my_dm, parent, c(zz = x), child)
    dm_add_rk(my_dm, parent, table = child)
    # Missing table
    dm_add_rk(my_dm, parent, x)
    # Bad action
    dm_add_rk(my_dm, parent, x, child, on_delete = "bogus")
  })
})

test_that("dm_add_rk() rejects a key length mismatch", {
  my_dm <-
    dm(parent = tibble(a = 1), child = tibble(x = 1, y = 1)) %>%
    dm_add_pk(parent, a)

  expect_snapshot(error = TRUE, {
    dm_add_rk(my_dm, parent, c(x, y), child)
  })
})


# all foreign keys --------------------------------------------------------------------

test_that("dm_get_all_fks() and order", {
  dm <- dm_for_filter()
  fks_all <- dm_get_all_fks(dm)
  fks_1 <- dm_get_all_fks(dm, "tf_1")
  fks_3 <- dm_get_all_fks(dm, tf_3)
  fks_4 <- dm_get_all_fks(dm, "tf_4")
  fks_6 <- dm_get_all_fks(dm, "tf_6")
  fks_34 <- dm_get_all_fks(dm, c(tf_3, tf_4))
  fks_43 <- dm_get_all_fks(dm, c(tf_4, tf_3))

  expect_equal(fks_all, bind_rows(fks_1, fks_3, fks_4, fks_6))
  expect_equal(fks_34, bind_rows(fks_3, fks_4))
  expect_equal(fks_43, bind_rows(fks_4, fks_3))
})

test_that("dm_get_all_fks() with parent_table arg", {
  expect_snapshot({
    nyc_comp() %>%
      dm_get_all_fks(weather)

    nyc_comp() %>%
      dm_get_all_fks(c("airlines", "weather"))

    # test tidyselect functions for parent_table arg
    nyc_comp() %>%
      dm_get_all_fks(ends_with("ports"))

    nyc_comp() %>%
      dm_get_all_fks(everything())
  })
})

test_that("dm_get_all_fks() with parent_table arg fails nicely", {
  skip_if(packageVersion("tidyselect") > "1.2.0")

  expect_snapshot_error({
    nyc_comp() %>%
      dm_get_all_fks(c(airlines, weather, timetable, tabletime))
  })
})
