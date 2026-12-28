test_that("`dm_flatten_to_tbl()` does the right things for 'left_join()'", {
  skip_if_src_not(c("df", "duckdb"))

  local_options(
    pillar.min_title_chars = NULL,
    pillar.max_title_chars = NULL,
    pillar.max_footer_lines = NULL,
    pillar.bold = NULL,
    # The dim_* tables have exactly 20 rows, which is tibble's default print_max.
    # Sitting on the boundary makes the printed row count depend on the installed
    # tibble, so pin it and always print in full.
    pillar.print_max = Inf,
  )

  # FIXME: Debug GHA fail
  # for left join test the basic flattening also on all DBs
  # expect_equivalent_tbl(
  #   expect_message_obj(dm_flatten_to_tbl(dm_for_flatten(), fact)),
  #   result_from_flatten_new()
  # )

  expect_snapshot(
    {
      prepare_dm_for_flatten(
        dm_for_flatten(),
        tables = c("fact", "dim_1", "dim_2", "dim_3", "dim_4"),
        gotta_rename = TRUE
      ) %>%
        dm_get_tables()
      arrange(dm_flatten_to_tbl(dm_for_flatten(), fact), pick(everything()))
      arrange(result_from_flatten_new(), pick(everything()))
    },
    variant = my_test_src_name
  )

  # a one-table-dm
  expect_equivalent_tbl(
    dm_for_flatten() %>%
      dm_select_tbl(fact) %>%
      dm_flatten_to_tbl(fact),
    fact()
  )

  # explicitly choose parent tables
  out <- expect_message_obj(dm_flatten_to_tbl(
    dm_for_flatten(),
    fact,
    dim_1,
    dim_2
  ))
  expect_equivalent_tbl(
    out,
    left_join(
      fact_clean_new(),
      dim_1_clean_new(),
      by = c("dim_1_key_1" = "dim_1_pk_1", "dim_1_key_2" = "dim_1_pk_2")
    ) %>%
      left_join(dim_2_clean_new(), by = c("dim_2_key" = "dim_2_pk"))
  )

  # change order of parent tables
  out <- expect_message_obj(dm_flatten_to_tbl(
    dm_for_flatten(),
    fact,
    dim_2,
    dim_1
  ))
  expect_equivalent_tbl(
    out,
    left_join(
      fact_clean_new(),
      dim_2_clean_new(),
      by = c("dim_2_key" = "dim_2_pk")
    ) %>%
      left_join(
        dim_1_clean_new(),
        by = c("dim_1_key_1" = "dim_1_pk_1", "dim_1_key_2" = "dim_1_pk_2")
      )
  )

  # with grandparent table
  expect_dm_error(
    dm_flatten_to_tbl(dm_more_complex(), tf_5, tf_4, tf_3),
    class = "only_parents"
  )

  # table unreachable
  expect_dm_error(
    dm_flatten_to_tbl(dm_for_filter(), tf_2, tf_3, tf_4),
    class = "tables_not_reachable_from_start"
  )

  # deeper hierarchy available and `auto_detect = TRUE`
  # for flatten: columns from tf_5 + tf_4 + tf_4_2 + tf_6 are combined in one table, 8 cols in total
  expect_identical(
    ncol(dm_flatten_to_tbl(dm_more_complex(), tf_5)),
    11L
  )
})

test_that("`dm_flatten_to_tbl()` does the right things for 'inner_join()'", {
  local_options(
    pillar.min_title_chars = NULL,
    pillar.max_title_chars = NULL,
    pillar.max_footer_lines = NULL,
    pillar.bold = NULL,
  )

  out <- expect_message_obj(
    arrange(
      dm_flatten_to_tbl(dm_for_flatten(), fact, .join = inner_join),
      pick(everything())
    )
  )
  # FIXME: Debug GHA fail
  # expect_equivalent_tbl(out, result_from_flatten_new())
  expect_snapshot(
    {
      out
    },
    variant = my_test_src_name
  )
})

test_that("`dm_flatten_to_tbl()` does the right things for 'full_join()'", {
  skip_if_src("sqlite")
  skip_if_src("maria")
  out <- expect_message_obj(dm_flatten_to_tbl(
    dm_for_flatten(),
    fact,
    .join = full_join
  ))
  expect_equivalent_tbl(
    out,
    fact_clean_new() %>%
      full_join(
        dim_1_clean_new(),
        by = c("dim_1_key_1" = "dim_1_pk_1", "dim_1_key_2" = "dim_1_pk_2")
      ) %>%
      full_join(dim_2_clean_new(), by = c("dim_2_key" = "dim_2_pk")) %>%
      full_join(dim_3_clean_new(), by = c("dim_3_key" = "dim_3_pk")) %>%
      full_join(dim_4_clean_new(), by = c("dim_4_key" = "dim_4_pk"))
  )
})

test_that("`dm_flatten_to_tbl()` does the right things for 'semi_join()'", {
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_for_flatten(), fact, .join = semi_join),
    fact()
  )
})

test_that("`dm_flatten_to_tbl()` does the right things for 'anti_join()'", {
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_for_flatten(), fact, .join = anti_join),
    fact() %>% filter(1 == 0)
  )
})

test_that("`dm_flatten_to_tbl()` does the right things for 'nest_join()'", {
  expect_dm_error(
    dm_flatten_to_tbl(dm_for_flatten(), fact, .join = nest_join),
    class = "no_flatten_with_nest_join"
  )
})


test_that("`dm_flatten_to_tbl()` does the right things for 'right_join()'", {
  skip_if_src("sqlite")
  expect_equivalent_tbl(
    expect_message_obj(expect_warning_obj(
      dm_flatten_to_tbl(dm_for_flatten(), fact, .join = right_join),
      "right_join"
    )),
    fact_clean_new() %>%
      right_join(
        dim_1_clean_new(),
        by = c("dim_1_key_1" = "dim_1_pk_1", "dim_1_key_2" = "dim_1_pk_2")
      ) %>%
      right_join(dim_2_clean_new(), by = c("dim_2_key" = "dim_2_pk")) %>%
      right_join(dim_3_clean_new(), by = c("dim_3_key" = "dim_3_pk")) %>%
      right_join(dim_4_clean_new(), by = c("dim_4_key" = "dim_4_pk"))
  )

  # change order of parent tables
  out <- expect_message_obj(dm_flatten_to_tbl(
    dm_for_flatten(),
    fact,
    dim_2,
    dim_1,
    .join = right_join
  ))
  expect_equivalent_tbl(
    out,
    right_join(
      fact_clean_new(),
      dim_2_clean_new(),
      by = c("dim_2_key" = "dim_2_pk")
    ) %>%
      right_join(
        dim_1_clean_new(),
        by = c("dim_1_key_1" = "dim_1_pk_1", "dim_1_key_2" = "dim_1_pk_2")
      )
  )
})

test_that("`dm_squash_to_tbl()` is deprecated but still works", {
  # with grandparent table
  # left_join:
  expect_deprecated(
    expect_equivalent_tbl(
      dm_squash_to_tbl(dm_more_complex(), tf_5, tf_4, tf_3),
      tf_5() %>%
        left_join(tf_4(), by = c("l" = "h")) %>%
        left_join(tf_3(), by = c("j" = "f", "j1" = "f1"))
    )
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` does the right things", {
  # with grandparent table
  # left_join:
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_more_complex(), tf_5, tf_4, tf_3, .recursive = TRUE),
    tf_5() %>%
      left_join(tf_4(), by = c("l" = "h")) %>%
      left_join(tf_3(), by = c("j" = "f", "j1" = "f1"))
  )

  # deeper hierarchy available and `auto_detect = TRUE`
  # for flatten: columns from tf_5 + tf_4 + tf_3 + tf_4_2 + tf_6 are combined in one table, 10 cols in total
  expect_identical(
    ncol(dm_flatten_to_tbl(dm_more_complex(), tf_5, .recursive = TRUE)),
    12L
  )

  # semi_join:
  expect_dm_error(
    dm_flatten_to_tbl(dm_more_complex(), tf_5, tf_4, tf_3, .join = semi_join, .recursive = TRUE),
    class = "squash_limited"
  )

  # anti_join:
  expect_dm_error(
    dm_flatten_to_tbl(dm_more_complex(), tf_5, tf_4, tf_3, .join = anti_join, .recursive = TRUE),
    class = "squash_limited"
  )

  # fails when there is a cycle:
  expect_dm_error(
    dm_flatten_to_tbl(dm_for_filter_w_cycle(), tf_5, .recursive = TRUE),
    "no_cycles"
  )

  skip_if_src("sqlite")
  skip_if_src("maria")

  # full_join:
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_more_complex(), tf_5, tf_4, tf_3, .join = full_join, .recursive = TRUE),
    tf_5() %>%
      full_join(tf_4(), by = c("l" = "h")) %>%
      full_join(tf_3(), by = c("j" = "f", "j1" = "f1"))
  )

  # skipping inner_join, not gaining new info

  # right_join:
  expect_dm_error(
    dm_flatten_to_tbl(dm_more_complex(), tf_5, tf_4, tf_3, .join = right_join, .recursive = TRUE),
    class = "squash_limited"
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` works if a primary key is also a foreign key (#2234)", {
  dm <-
    dm(
      x = tibble(a = 1, b = 2),
      y = tibble(c = 2, d = 3),
      z = tibble(e = 2, f = 4)
    ) %>%
    dm_add_pk(x, a) %>%
    dm_add_pk(y, c) %>%
    dm_add_pk(z, e) %>%
    dm_add_fk(x, b, y) %>%
    dm_add_fk(y, c, z)

  expected <- tibble(a = 1, b = 2, d = 3, f = 4)
  expect_identical(dm_flatten_to_tbl(dm, x, .recursive = TRUE), expected)
  expect_identical(dm_flatten_to_tbl(dm, x, .recursive = TRUE, .join = inner_join), expected)
  expect_identical(dm_flatten_to_tbl(dm, x, .recursive = TRUE, .join = full_join), expected)

  dm_src <- copy_to_my_test_src(dm, "dm")
  expect_equivalent_tbl(dm_flatten_to_tbl(dm_src, x, .recursive = TRUE), expected)
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` works if a primary key is also a foreign key, empty tables (#2234)", {
  dm <-
    dm(
      table1 = tibble(id = character(), shared_col.table1 = character()),
      table2 = tibble(shared_col = character(), name = character()),
      table3 = tibble(id = character(), shared_col.table3 = character())
    ) %>%
    dm_add_pk(table1, id) %>%
    dm_add_pk(table2, shared_col) %>%
    dm_add_pk(table3, id) %>%
    dm_add_fk(table1, shared_col.table1, table2, shared_col) %>%
    dm_add_fk(table2, shared_col, table3, shared_col.table3)

  expect_identical(
    dm_flatten_to_tbl(dm, table1, .recursive = TRUE),
    tibble(
      id.x = character(),
      shared_col.table1 = character(),
      name = character(),
      id.y = character()
    )
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` works if primary keys are foreign keys in a deep chain (#2234)", {
  dm <-
    dm(
      t1 = tibble(a = 1:2, to_t2 = 11:12),
      t2 = tibble(b = 11:12, to_t3 = 21:22),
      t3 = tibble(c = 21:22, t3_val = c("p", "q")),
      t4 = tibble(d = 21:22, t4_val = c("r", "s")),
      t5 = tibble(e = 21:22, to_t6 = 31:32),
      t6 = tibble(f = 31:32, t6_val = c("t", "u"))
    ) %>%
    dm_add_pk(t1, a) %>%
    dm_add_pk(t2, b) %>%
    dm_add_pk(t3, c) %>%
    dm_add_pk(t4, d) %>%
    dm_add_pk(t5, e) %>%
    dm_add_pk(t6, f) %>%
    dm_add_fk(t1, to_t2, t2) %>%
    dm_add_fk(t2, to_t3, t3) %>%
    dm_add_fk(t3, c, t4) %>%
    dm_add_fk(t4, d, t5) %>%
    dm_add_fk(t5, to_t6, t6)

  expect_identical(
    dm_flatten_to_tbl(dm, t1, .recursive = TRUE),
    tibble(
      a = 1:2,
      to_t2 = 11:12,
      to_t3 = 21:22,
      t3_val = c("p", "q"),
      t4_val = c("r", "s"),
      to_t6 = 31:32,
      t6_val = c("t", "u")
    )
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` works if a compound primary key contains foreign keys (#2234)", {
  dm <-
    dm(
      x = tibble(a = 1:2, b1 = 1:2, b2 = 3:4),
      y = tibble(c1 = 1:2, c2 = 3:4, d = 5:6),
      z = tibble(e2 = 3:4, e1 = 1:2, f = 7:8),
      w = tibble(g = 3:4, h = 9:10)
    ) %>%
    dm_add_pk(x, a) %>%
    dm_add_pk(y, c(c1, c2)) %>%
    dm_add_pk(z, c(e2, e1)) %>%
    dm_add_pk(w, g) %>%
    dm_add_fk(x, c(b1, b2), y) %>%
    dm_add_fk(y, c(c2, c1), z) %>%
    dm_add_fk(z, e2, w)

  dm_src <- copy_to_my_test_src(dm, "dm")
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_src, x, .recursive = TRUE),
    tibble(a = 1:2, b1 = 1:2, b2 = 3:4, d = 5:6, f = 7:8, h = 9:10)
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` tells apart key columns with the same name (#2234)", {
  # `y$id` is replaced by `x$y_id`, but `x$id` must still be used to join `w`
  dm <-
    dm(
      x = tibble(id = 1:2, y_id = 2:1),
      y = tibble(id = 1:2, y_val = c("y1", "y2")),
      z = tibble(id = 1:2, z_val = c("z1", "z2")),
      w = tibble(id = 1:2, w_val = c("w1", "w2"))
    ) %>%
    dm_add_pk(x, id) %>%
    dm_add_pk(y, id) %>%
    dm_add_pk(z, id) %>%
    dm_add_pk(w, id) %>%
    dm_add_fk(x, y_id, y) %>%
    dm_add_fk(y, id, z) %>%
    dm_add_fk(x, id, w)

  dm_src <- copy_to_my_test_src(dm, "dm")
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_src, x, y, z, w, .recursive = TRUE),
    tibble(
      id = 1:2,
      y_id = 2:1,
      y_val = c("y2", "y1"),
      z_val = c("z2", "z1"),
      w_val = c("w1", "w2")
    )
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` finds foreign keys that get a suffix in a join (#2234)", {
  # `y$id` becomes `id.y`, `x$id` keeps its name because it is used in the join
  dm <-
    dm(
      x = tibble(id = 1:2),
      y = tibble(c = 1:2, id = 2:1),
      z = tibble(e = 1:2, zv = c("z1", "z2")),
      w = tibble(g = 1:2, wv = c("w1", "w2"))
    ) %>%
    dm_add_pk(x, id) %>%
    dm_add_pk(y, c) %>%
    dm_add_pk(z, e) %>%
    dm_add_pk(w, g) %>%
    dm_add_fk(x, id, y) %>%
    dm_add_fk(y, id, z) %>%
    dm_add_fk(y, c, w)

  dm_src <- copy_to_my_test_src(dm, "dm")
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_src, x, .recursive = TRUE),
    tibble(id = 1:2, id.y = 2:1, zv = c("z2", "z1"), wv = c("w1", "w2"))
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` finds foreign keys if both sides get a suffix (#2234)", {
  # `x$id` becomes `id.x` and `y$id` becomes `id.y`, both are needed later
  dm <-
    dm(
      x = tibble(id = 1:2, b = 2:1),
      y = tibble(c = 1:2, id = 2:1),
      z = tibble(e = 1:2, zv = c("z1", "z2")),
      w = tibble(g = 1:2, wv = c("w1", "w2"))
    ) %>%
    dm_add_pk(x, id) %>%
    dm_add_pk(y, c) %>%
    dm_add_pk(z, e) %>%
    dm_add_pk(w, g) %>%
    dm_add_fk(x, b, y) %>%
    dm_add_fk(y, id, z) %>%
    dm_add_fk(x, id, w)

  dm_src <- copy_to_my_test_src(dm, "dm")
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_src, x, y, z, w, .recursive = TRUE),
    tibble(id.x = 1:2, b = 2:1, id.y = 1:2, zv = c("z1", "z2"), wv = c("w1", "w2"))
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` works if a foreign key points to a unique key (#2234)", {
  dm <-
    dm(
      x = tibble(a = 1:2, b = 11:12),
      y = tibble(c = 1:2, u = 12:11, d = c("y1", "y2")),
      z = tibble(e = 11:12, f = c("z1", "z2"))
    ) %>%
    dm_add_pk(x, a) %>%
    dm_add_pk(y, c) %>%
    dm_add_uk(y, u) %>%
    dm_add_pk(z, e) %>%
    dm_add_fk(x, b, y, u) %>%
    dm_add_fk(y, u, z)

  dm_src <- copy_to_my_test_src(dm, "dm")
  expect_equivalent_tbl(
    dm_flatten_to_tbl(dm_src, x, .recursive = TRUE),
    tibble(a = 1:2, b = 11:12, c = 2:1, d = c("y2", "y1"), f = c("z1", "z2"))
  )
})

test_that("`dm_flatten_to_tbl(.recursive = TRUE)` matches ancestors without a match in the parent table (#2234)", {
  # `x$b == 5` has no match in `y` but in `z`, this is what consecutive joins give
  dm <-
    dm(
      x = tibble(a = 1:2, b = c(2, 5)),
      y = tibble(c = 2, d = 3),
      z = tibble(e = c(2, 5), f = c(4, 6))
    ) %>%
    dm_add_pk(x, a) %>%
    dm_add_pk(y, c) %>%
    dm_add_pk(z, e) %>%
    dm_add_fk(x, b, y) %>%
    dm_add_fk(y, c, z)

  expected <- tibble(a = 1:2, b = c(2, 5), d = c(3, NA), f = c(4, 6))
  expect_identical(dm_flatten_to_tbl(dm, x, .recursive = TRUE), expected)
  expect_identical(dm_flatten_to_tbl(dm, x, .recursive = TRUE, .join = full_join), expected)
  expect_identical(dm_flatten_to_tbl(dm, x, .recursive = TRUE, .join = inner_join), expected[1, ])
})

test_that("prepare_dm_for_flatten() works", {
  # with rename
  out <- expect_message_obj(prepare_dm_for_flatten(
    dm_for_flatten(),
    c("fact", "dim_1", "dim_3"),
    gotta_rename = TRUE
  ))
  expect_equivalent_dm(
    out,
    dm_select_tbl(dm_for_flatten(), fact, dim_1, dim_3) %>% dm_disambiguate_cols(.quiet = TRUE)
  )

  # without rename
  expect_equivalent_dm(
    prepare_dm_for_flatten(dm_for_flatten(), c("fact", "dim_1", "dim_3"), gotta_rename = FALSE),
    dm_select_tbl(dm_for_flatten(), fact, dim_1, dim_3)
  )
})

test_that("tidyselect works for flatten", {
  # test if deselecting works
  expect_equivalent_tbl(
    expect_message_obj(dm_flatten_to_tbl(dm_for_flatten(), fact, -dim_2, dim_3, -dim_4, dim_1)),
    expect_message_obj(dm_flatten_to_tbl(dm_for_flatten(), fact, dim_1, dim_3))
  )

  # test if select helpers work
  expect_equivalent_tbl(
    expect_message_obj(dm_flatten_to_tbl(dm_for_flatten(), fact, ends_with("3"), ends_with("1"))),
    expect_message_obj(dm_flatten_to_tbl(dm_for_flatten(), fact, dim_3, dim_1))
  )

  expect_equivalent_tbl(
    expect_message_obj(dm_flatten_to_tbl(dm_for_flatten(), fact, everything())),
    expect_message_obj(dm_flatten_to_tbl(dm_for_flatten(), fact))
  )

  # if only deselecting one potential candidate for flattening, the tables that are not
  # candidates will generally be part of the choice
  expect_dm_error(
    dm_flatten_to_tbl(dm_for_filter(), tf_2, -tf_1),
    class = "tables_not_reachable_from_start"
  )

  # trying to deselect table that doesn't exist:
  expect_error(
    dm_flatten_to_tbl(dm_for_filter(), tf_2, -tf_101),
    class = "vctrs_error_subscript"
  )
})

test_that("`dm_join_to_tbl()` works", {
  expect_deprecated(
    expect_equivalent_tbl(
      expect_message_obj(dm_join_to_tbl(dm_for_flatten(), fact, dim_3), "Renaming"),
      left_join(
        fact_clean(),
        dim_3_clean(),
        by = c("dim_3_key" = "dim_3_pk")
      )
    )
  )

  expect_dm_error(
    expect_deprecated(dm_join_to_tbl(dm_for_filter(), tf_7, tf_8)),
    "table_not_in_dm"
  )
})

# tests that do not work on DB when keys are set ('bad_dm' and 'nycflights'; currently PG and MSSQL)
test_that("tests with 'bad_dm' work", {
  # can't create bad_dm() on Postgres due to strict constraint checks
  skip_if_src("postgres")

  # duckdb doesn't work before R 4.0
  skip_if(getRversion() < "4.0")

  # flatten bad_dm() (no referential integrity)
  if (is_db(my_test_src()) || utils::packageVersion("dplyr") >= "1.1.0.9000") {
    expect_equivalent_tbl(
      dm_flatten_to_tbl(bad_dm(), tbl_1, tbl_2, tbl_3),
      tbl_1() %>%
        left_join(tbl_2(), by = c("a" = "id", "x")) %>%
        left_join(tbl_3(), by = c("b" = "id"))
    )
  }

  skip_if_src("maria")

  # filtered `dm`
  bad_filtered_dm <- dm_filter(bad_dm(), tbl_1 = (a != 4))

  expect_equivalent_tbl(
    dm_flatten_to_tbl(bad_filtered_dm, tbl_1),
    bad_filtered_dm %>% dm_flatten_to_tbl(tbl_1)
  )

  # filtered `dm`
  expect_equivalent_tbl(
    dm_flatten_to_tbl(bad_filtered_dm, tbl_1, .join = semi_join),
    bad_filtered_dm %>% dm_flatten_to_tbl(tbl_1, .join = semi_join)
  )

  # fails when there is a cycle
  expect_dm_error(
    dm_nycflights_small() %>%
      dm_add_fk(flights, origin, airports) %>%
      dm_flatten_to_tbl(flights),
    "no_cycles"
  )
})

test_that("tests with 'bad_dm' work (2)", {
  # can't create bad_dm() on Postgres due to strict constraint checks
  skip_if_src("postgres")

  # full & right join not available on SQLite and MariaDB
  skip_if_src("sqlite", "maria")

  # duckdb doesn't work before R 4.0
  skip_if(getRversion() < "4.0")

  bad_filtered_dm <- dm_filter(bad_dm(), tbl_1 = (a != 4))

  # flatten bad_dm() (no referential integrity)
  if (is_db(my_test_src()) || utils::packageVersion("dplyr") >= "1.1.0.9000") {
    expect_equivalent_tbl(
      dm_flatten_to_tbl(bad_dm(), tbl_1, tbl_2, tbl_3, .join = full_join),
      tbl_1() %>%
        full_join(tbl_2(), by = c("a" = "id", "x")) %>%
        full_join(tbl_3(), by = c("b" = "id"))
    )
  }
})

test_that("tests with 'bad_dm' work (3)", {
  # can't create bad_dm() on Postgres due to strict constraint checks
  skip_if_src("postgres")

  # full & right join not available on SQLite
  skip_if_src("sqlite")

  # duckdb doesn't work before R 4.0
  skip_if(getRversion() < "4.0")

  bad_filtered_dm <- dm_filter(bad_dm(), tbl_1 = (a != 4))

  # flatten bad_dm() (no referential integrity)
  if (is_db(my_test_src()) || utils::packageVersion("dplyr") >= "1.1.0.9000") {
    expect_equivalent_tbl(
      dm_flatten_to_tbl(bad_dm(), tbl_1, tbl_2, tbl_3, .join = right_join),
      tbl_1() %>%
        right_join(tbl_2(), by = c("a" = "id", "x")) %>%
        right_join(tbl_3(), by = c("b" = "id"))
    )
  }

  # flatten bad_dm() (no referential integrity); different order
  if (is_db(my_test_src()) || utils::packageVersion("dplyr") >= "1.1.0.9000") {
    expect_equivalent_tbl(
      dm_flatten_to_tbl(bad_dm(), tbl_1, tbl_3, tbl_2, .join = right_join),
      tbl_1() %>%
        right_join(tbl_3(), by = c("b" = "id")) %>%
        right_join(tbl_2(), by = c("a" = "id", "x"))
    )
  }
})
