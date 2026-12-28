# Tests that are specific to Postgres.
# The regions between `# BEGIN generated` and `# END generated` are copied from `backend-template.R`
# by `helper-sync.R`, edit them there.

# Without a database ------------------------------------------------------------------------

# These tests look at the SQL that dm builds for Postgres and run wherever dbplyr is installed.
# `dbplyr::simulate_postgres()` has the class of a Postgres connection and its quoting,
# but only code that reaches the database through dbplyr accepts it.
# `dm_sql()` and `copy_dm_to()` ask DBI for column types and to unquote identifiers,
# which nothing can answer without a server, so they are tested in the live section only.

test_that("dm_meta() queries for Postgres", {
  skip_if_not_installed("dbplyr")
  con <- dbplyr::simulate_postgres()

  expect_snapshot({
    dm_meta(con) %>%
      dm_get_tables() %>%
      map(dbplyr::sql_render)
  })

  # The filters are the same for every table, `columns` stands for all of them.
  expect_snapshot({
    dm_meta(con, catalog = "db", schema = c("s1", "s2")) %>%
      pull_tbl(columns) %>%
      dbplyr::sql_render()
    dm_meta(con, schema = "s1", simple = TRUE) %>%
      dm_get_tables() %>%
      map(dbplyr::sql_render)
  })
})

test_that("dm_meta() data model for Postgres", {
  skip_if_not_installed("dbplyr")
  con <- dbplyr::simulate_postgres()

  expect_snapshot({
    dm_meta(con) %>%
      dm_paste(options = c("select", "keys", "color"))
  })
})

test_that("schema statements for Postgres", {
  skip_if_not_installed("dbplyr")
  con <- dbplyr::simulate_postgres()
  schema <- dbplyr::sql_escape_ident(con, "1-dm_schema_TEST")

  expect_snapshot({
    sql_schema_list_postgres()
    sql_schema_list_postgres(include_default = FALSE)
    sql_schema_create_postgres(schema)
    sql_schema_drop_postgres(schema)
    sql_schema_drop_postgres(schema, " CASCADE")
  })
})

test_that("schemas and table names for Postgres", {
  skip_if_not_installed("dbplyr")
  con <- dbplyr::simulate_postgres()

  expect_identical(check_schema(con, NULL), "public")
  expect_identical(check_schema(con, "schema"), "schema")
  expect_dm_error(check_schema(con, 1), "parameter_not_correct_class")

  expect_identical(
    repair_table_names_for_db(c("t1", "t2"), temporary = FALSE, con, schema = "schema"),
    list(
      t1 = DBI::Id(schema = "schema", table = "t1"),
      t2 = DBI::Id(schema = "schema", table = "t2")
    )
  )
  expect_dm_error(
    repair_table_names_for_db(c("t1", "t2"), temporary = TRUE, con, schema = "schema"),
    "temporary_not_in_schema"
  )

  expect_snapshot({
    get_names_table_postgres(con) %>%
      dbplyr::sql_render()
  })
})

test_that("json_nest() and json_pack() queries for Postgres", {
  skip_if_not_installed("dbplyr")
  con <- dbplyr::simulate_postgres()
  remote <- dbplyr::lazy_frame(grp = 1, a_i = "a", a_j = "A", con = con, .name = "test_frame")

  expect_snapshot({
    remote %>%
      json_nest(a = starts_with("a")) %>%
      dbplyr::sql_render()
    remote %>%
      json_nest(a = starts_with("a"), .names_sep = "_") %>%
      dbplyr::sql_render()
    remote %>%
      json_pack(a = starts_with("a")) %>%
      dbplyr::sql_render()
    remote %>%
      json_pack(a = starts_with("a"), .names_sep = "_") %>%
      dbplyr::sql_render()
  })
})

# Live --------------------------------------------------------------------------------------

# These tests need a Postgres server and are skipped unless the run asks for Postgres,
# with `DM_TEST_LIVE=postgres` or by `DM_TEST_SRC`, see `helper-backend.R`.
# Each one creates its objects under names from `backend_name()` and removes them again.
# Each snapshot is taken with `variant = "live"`, `helper-backend.R` says why.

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
  con <- test_con_postgres()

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
  con <- test_con_postgres()

  dm <- suppress_duckdb_autoinc_warning(dm_for_filter_df())

  expect_snapshot(variant = "live", {
    dm %>%
      build_copy_queries(con, .) %>%
      as.list() # to print full queries
  })
})

test_that("long text columns with copy_dm_to()", {
  con <- test_con_postgres()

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
  con <- test_con_postgres()

  data <- tibble(a = c(1, 2, 1), b = c(1, 4, 1), c = c(5, 6, 7))
  remote <- copy_to(con, data, name = unique_db_table_name("check_key"), temporary = TRUE)

  expect_silent(check_key(remote, c))
  expect_silent(check_key(remote, a, c))
  expect_dm_error(check_key(remote, a), class = "not_unique_key")
  expect_dm_error(check_key(remote, a, b), class = "not_unique_key")
})

test_that("a dm in the database prints its source and joins without matching NA", {
  con <- test_con_postgres()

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
  con <- test_con_postgres()
  local_options(lifecycle_verbosity = "quiet")

  remote <- copy_dm_to(con, dm(x = tibble(a = 1:3), y = tibble(b = 1:2)))
  rows <- copy_dm_to(con, dm(x = tibble(a = 1L)))

  dm_rows_truncate(remote, rows, in_place = TRUE)

  expect_identical(collect(pull_tbl(remote, x)), tibble(a = integer()))
  expect_identical(collect(pull_tbl(remote, y)), tibble(b = 1:2))
})
# END generated: live

test_that("schema handling on Postgres works", {
  con_db <- test_con_postgres()
  src_db <- dbplyr::src_dbi(con_db)

  schema <- backend_name("1-dm_schema_TEST")
  table_1 <- backend_name("test_schema_1")
  table_1_q <- DBI::dbQuoteIdentifier(con_db, table_1)

  expect_dm_error(db_schema_exists(con_db, 1), "parameter_not_correct_class")
  expect_dm_error(db_schema_exists(con_db, letters[1:2]), "parameter_not_correct_length")
  expect_dm_error(db_schema_exists(src_db, 1), "parameter_not_correct_class")
  expect_dm_error(db_schema_exists(src_db, letters[1:2]), "parameter_not_correct_length")

  withr::defer(try(DBI::dbExecute(con_db, paste0("DROP TABLE IF EXISTS ", table_1_q))))
  defer_drop_schema_postgres(con_db, schema)

  expect_false(db_schema_exists(con_db, schema))
  expect_deprecated(expect_false(db_schema_exists(src_db, schema)))

  expect_message(db_schema_create(con_db, schema), "created")
  expect_error(db_schema_create(con_db, schema))
  expect_identical(
    con_db %>%
      db_schema_list(include_default = FALSE) %>%
      filter(schema_name == !!schema) %>%
      pull(schema_name),
    schema
  )
  expect_true(db_schema_exists(con_db, schema))
  expect_message(db_schema_drop(con_db, schema), "Dropped schema")
  expect_error(db_schema_drop(con_db, schema))
  expect_false(db_schema_exists(con_db, schema))

  expect_deprecated(expect_message(db_schema_create(src_db, schema), "created"))
  expect_deprecated(expect_true(db_schema_exists(src_db, schema)))
  expect_message(db_schema_drop(con_db, schema), "Dropped schema")
  expect_deprecated(expect_false(db_schema_exists(src_db, schema)))

  # create a table in the default schema
  expect_false(table_1 %in% sql_schema_table_list_postgres(con_db)$table_name)
  expect_false(table_1 %in% sql_schema_table_list_postgres(src_db)$table_name)

  DBI::dbWriteTable(
    con_db,
    DBI::Id(table = table_1),
    value = tibble(a = 1:5)
  )

  expect_true(table_1 %in% sql_schema_table_list_postgres(con_db)$table_name)
  expect_true(table_1 %in% sql_schema_table_list_postgres(src_db)$table_name)

  remote_table_1 <-
    src_db %>%
    sql_schema_table_list_postgres() %>%
    filter(table_name == !!table_1) %>%
    pull(remote_name)
  expect_identical(
    tbl(src_db, remote_table_1[[1]]) %>% collect(),
    tibble(a = 1:5)
  )

  expect_message(expect_deprecated(db_schema_create(src_db, schema)), "created")

  DBI::dbWriteTable(
    con_db,
    DBI::Id(schema = schema, table = "test_schema_2"),
    value = tibble(b = letters[1:5])
  )

  schema_list <- sql_schema_table_list_postgres(con_db, schema = schema)

  expect_identical(
    schema_list,
    tibble(
      table_name = "test_schema_2",
      remote_name = list(DBI::Id(schema = schema, table = "test_schema_2"))
    )
  )

  remote_table_2 <-
    schema_list %>%
    filter(table_name == "test_schema_2") %>%
    pull(remote_name)

  expect_identical(
    tbl(src_db, remote_table_2[[1]]) %>% collect(),
    tibble(b = letters[1:5])
  )
})

test_that("schema listing and forced drop on Postgres work", {
  con_db <- test_con_postgres()

  schema <- backend_name("2-dm_schema_TEST")
  defer_drop_schema_postgres(con_db, schema)

  db_schema_create(con_db, schema)
  DBI::dbWriteTable(
    con_db,
    DBI::Id(schema = schema, table = "test_schema_2"),
    value = tibble(b = letters[1:5])
  )

  expect_identical(
    sort(
      filter(
        db_schema_list(con_db, include_default = TRUE),
        schema_name == "public" | schema_name == !!schema
      ) %>%
        pull(schema_name)
    ),
    sort(c(schema, "public"))
  )

  expect_message(
    db_schema_drop(con_db, schema, force = TRUE),
    "all objects"
  )
  expect_false(db_schema_exists(con_db, schema))
})

test_that("DB helpers work for Postgres", {
  con_postgres <- test_con_postgres()
  src_postgres <- dbplyr::src_dbi(con_postgres)
  expect_identical(schema_postgres(con_postgres, "schema"), "schema")
  expect_identical(schema_postgres(con_postgres, NULL), "public")

  table_1 <- backend_name("test_db_helpers")
  table_2 <- backend_name("test_db_helpers_2")
  schema <- backend_name("schema_db_helpers")
  table_1_q <- DBI::dbQuoteIdentifier(con_postgres, table_1)
  table_2_q <- DBI::dbQuoteIdentifier(con_postgres, table_2)
  schema_q <- DBI::dbQuoteIdentifier(con_postgres, schema)

  withr::defer({
    try(DBI::dbExecute(con_postgres, paste0("DROP TABLE IF EXISTS ", table_1_q)))
    try(DBI::dbExecute(con_postgres, paste0("DROP TABLE IF EXISTS ", table_2_q)))
  })
  defer_drop_schema_postgres(con_postgres, schema)

  # create tables in 'public'
  DBI::dbWriteTable(
    con_postgres,
    DBI::Id(schema = "public", table = table_1),
    value = tibble(a = 1)
  )
  DBI::dbWriteTable(
    con_postgres,
    DBI::Id(schema = "public", table = table_2),
    value = tibble(a = 1)
  )
  # create table in a schema
  DBI::dbExecute(con_postgres, paste0("CREATE SCHEMA ", schema_q))
  DBI::dbWriteTable(
    con_postgres,
    DBI::Id(schema = schema, table = table_2),
    value = tibble(a = 1)
  )

  expect_identical(
    get_src_tbl_names(src_postgres)[table_1][[1]],
    DBI::Id(schema = "public", table = table_1)
  )
  expect_identical(
    get_src_tbl_names(src_postgres, schema = schema)[table_2][[1]],
    DBI::Id(schema = schema, table = table_2)
  )
  expect_identical(
    get_src_tbl_names(
      src_postgres,
      schema = c("public", schema),
      names_pattern = "{.schema}.{.table}"
    )[paste0("public.", table_2)][[1]],
    DBI::Id(schema = "public", table = table_2)
  )
  expect_identical(
    get_src_tbl_names(
      src_postgres,
      schema = c("public", schema),
      names_pattern = "{.schema}.{.table}"
    )[paste0(schema, ".", table_2)][[1]],
    DBI::Id(schema = schema, table = table_2)
  )

  in_public <- paste0('<"public".', table_2_q, ">")
  in_schema <- paste0("<", schema_q, ".", table_2_q, ">")

  expect_warning(
    out <- get_src_tbl_names(
      src_postgres,
      schema = c("public", schema),
      names_pattern = "{.table}"
    )[table_2],
    paste0("Local name ", table_2, " will refer to ", in_public, ", rather than to ", in_schema),
    fixed = TRUE
  )
  expect_identical(
    out,
    set_names(list(DBI::Id(schema = "public", table = table_2)), table_2)
  )
  expect_warning(
    out <- get_src_tbl_names(
      src_postgres,
      schema = c(schema, "public"),
      names_pattern = "{.table}"
    )[table_2],
    paste0("Local name ", table_2, " will refer to ", in_schema, ", rather than to ", in_public),
    fixed = TRUE
  )
  expect_identical(
    out,
    set_names(list(DBI::Id(schema = schema, table = table_2)), table_2)
  )
})

test_that("Standard learning from Postgres (schema 'public') and get_src_tbl_names() works?", {
  con_db <- test_con_postgres()
  skip_if(identical(Sys.getenv("R_COVR"), "true"))

  local_dm <- dm_for_filter_df()

  # create an object on the database that can be learned
  withr::defer(
    try(walk(
      remote_tbl_names,
      ~ try(DBI::dbExecute(con_db, paste0("DROP TABLE ", .x)))
    ))
  )

  dm_for_filter_copied <- copy_dm_to(
    con_db,
    local_dm,
    temporary = FALSE,
    table_names = ~ unique_db_table_name(.x)
  )
  order_of_deletion <- c("tf_2", "tf_1", "tf_5", "tf_6", "tf_4", "tf_3")

  remote_tbl_names <-
    map_chr(
      dm_get_tables(dm_for_filter_copied)[order_of_deletion],
      dbplyr::remote_name
    ) %>%
    DBI::SQL() %>%
    DBI::dbUnquoteIdentifier(conn = con_db) %>%
    map_chr(~ .x@name[[length(.x@name)]])

  remote_tbl_map <- set_names(remote_tbl_names, gsub("^(tf_.).*$", "\\1", remote_tbl_names))

  expect_silent(dm_db_learned_all <- dm_from_con(con_db, learn_keys = TRUE))

  # Select and fix table names
  dm_db_learned <-
    dm_db_learned_all %>%
    dm_select_tbl(!!!remote_tbl_map)

  expect_equivalent_dm(
    dm_db_learned,
    local_dm[order_of_deletion],
    ignore_on_delete = FALSE,
    ignore_autoincrement = FALSE
  )

  # learning without keys:
  expect_silent(dm_db_learned_no_keys <- dm_from_con(con_db, learn_keys = FALSE))

  # for learning from DB without learning the key relations
  dm_for_filter_no_keys <-
    local_dm[order_of_deletion] %>%
    dm_get_def() %>%
    mutate(
      pks = list_of(new_pk()),
      fks = list_of(new_fk())
    ) %>%
    dm_from_def()

  # Select and fix table names
  dm_db_learned_no_keys <-
    dm_db_learned_no_keys %>%
    dm_select_tbl(!!!remote_tbl_map)

  expect_equivalent_dm(
    dm_db_learned_no_keys,
    dm_for_filter_no_keys
  )
})

test_that("Learning from specific schema on Postgres works?", {
  con_db <- test_con_postgres()

  local_dm <- collect(dm_for_disambiguate())

  schema_name <- backend_name("dm_learn")
  schema_name_q <- DBI::dbQuoteIdentifier(con_db, schema_name)

  DBI::dbExecute(con_db, paste0("CREATE SCHEMA ", schema_name_q))
  defer_drop_schema_postgres(con_db, schema_name)

  dm_for_disambiguate_copied <- copy_dm_to(
    con_db,
    local_dm,
    temporary = FALSE,
    schema = schema_name
  )
  order_of_deletion <- c("iris_3", "iris_2", "iris_1")
  remote_tbl_names <- set_names(
    paste0(schema_name_q, ".", DBI::dbQuoteIdentifier(con_db, order_of_deletion)),
    order_of_deletion
  )

  normalize_table_name <- function(x) {
    tolower(gsub('["`]', "", x))
  }

  # test 'get_src_tbl_names()'
  src_tbl_names <- purrr::map_chr(
    get_src_tbl_names(con_db, schema = schema_name),
    ~ DBI::dbQuoteIdentifier(con_db, .x)
  )
  expect_identical(
    sort(normalize_table_name(DBI::SQL(src_tbl_names))),
    DBI::SQL(sort(normalize_table_name(remote_tbl_names)))
  )

  # learning with keys:
  dm_db_learned <-
    dm_from_con(con_db, schema = schema_name, learn_keys = TRUE) %>%
    dm_select_tbl(!!!order_of_deletion)

  expect_equivalent_dm(
    dm_db_learned,
    local_dm[order_of_deletion],
    ignore_autoincrement = FALSE,
    ignore_on_delete = FALSE
  )

  # learning without keys:
  dm_db_learned_no_keys <-
    expect_silent(dm_from_con(con_db, schema = schema_name, learn_keys = FALSE)) %>%
    dm_select_tbl(!!!order_of_deletion)

  dm_for_disambiguate_no_keys <-
    local_dm[order_of_deletion] %>%
    dm_get_def() %>%
    mutate(
      pks = list_of(new_pk()),
      fks = list_of(new_fk())
    ) %>%
    dm_from_def()

  expect_equivalent_dm(
    dm_db_learned_no_keys,
    dm_for_disambiguate_no_keys
  )
})

test_that("dm_meta() data model on Postgres", {
  con_db <- test_con_postgres()

  # The same model as without a database, this time from queries that the server has to accept.
  expect_snapshot(variant = "live", {
    dm_meta(con_db) %>%
      dm_paste(options = c("select", "keys", "color"))
  })
})

test_that("dm_meta() contents on Postgres", {
  con_db <- test_con_postgres()

  local_dm <- dm_for_filter_df()

  schema_name <- backend_name("dm_meta")
  schema_name_q <- DBI::dbQuoteIdentifier(con_db, schema_name)

  DBI::dbExecute(con_db, paste0("CREATE SCHEMA ", schema_name_q))
  defer_drop_schema_postgres(con_db, schema_name)

  dm_for_filter_copied <- copy_dm_to(
    con_db,
    local_dm,
    temporary = FALSE,
    schema = schema_name
  )

  meta <- dm_meta(con_db, schema = schema_name)

  constraints <- dm_examine_constraints(meta, .progress = FALSE)
  expect_true(all(constraints$is_key))

  arrange_all_but_constraint_name <- function(.x) {
    names <- setdiff(colnames(.x), "constraint_name")
    .x %>%
      arrange(!!!syms(names))
  }

  expect_snapshot(variant = "live", {
    meta %>%
      dm_select_tbl(-schemata) %>%
      dm_zoom_to(table_constraints) %>%
      filter(constraint_type %in% c("PRIMARY KEY", "FOREIGN KEY")) %>%
      dm_update_zoomed() %>%
      dm_get_tables() %>%
      map(select, -any_of("column_default"), -contains("catalog"), -contains("schema")) %>%
      map(collect) %>%
      map(arrange_all_but_constraint_name) %>%
      map(
        ~ if ("constraint_name" %in% colnames(.x)) {
          .x %>% mutate(constraint_name = as.integer(forcats::fct_inorder(constraint_name)))
        } else {
          .x
        }
      ) %>%
      map(arrange_all) %>%
      jsonlite::toJSON(pretty = TRUE) %>%
      gsub(schema_name, "schema_name", .) %>%
      gsub('(_catalog": ")[^"]*(")', "\\1catalog\\2", .) %>%
      writeLines()
  })
})

test_that("`json_nest()` works on Postgres", {
  con <- test_con_postgres()

  local <- tibble(grp = c(1, 1, 2, 2), a_i = letters[1:4], a_j = LETTERS[1:4])
  remote <- copy_to(con, local, name = backend_name("test_frame"), temporary = TRUE)

  expect_snapshot(variant = "live", {
    query <- remote %>%
      json_nest(a = starts_with("a")) %>%
      arrange(grp) %>%
      dbplyr::sql_render()
    # The name of the table changes from run to run
    gsub("test_frame_[_0-9]+", "test_frame_...", query)
    remote %>%
      json_nest(a = starts_with("a")) %>%
      arrange(grp) %>%
      collect()
    query <- remote %>%
      json_nest(a = starts_with("a"), .names_sep = "_") %>%
      arrange(grp) %>%
      dbplyr::sql_render()
    gsub("test_frame_[_0-9]+", "test_frame_...", query)
    remote %>%
      json_nest(a = starts_with("a"), .names_sep = "_") %>%
      arrange(grp) %>%
      collect()
  })

  expect_equivalent_tbl(
    local %>% json_nest(A = starts_with("a")) %>% unjson_nested(),
    remote %>% json_nest(A = starts_with("a")) %>% collect() %>% unjson_nested()
  )
})

test_that("`json_pack()` works on Postgres", {
  con <- test_con_postgres()

  local <- tibble(grp = c(1, 1, 2, 2), a_i = letters[1:4], a_j = LETTERS[1:4])
  remote <- copy_to(con, local, name = backend_name("test_frame"), temporary = TRUE)

  expect_snapshot(variant = "live", {
    query <- json_pack(remote, a = starts_with("a")) %>% dbplyr::sql_render()
    # The name of the table changes from run to run
    gsub("test_frame_[_0-9]+", "test_frame_...", query)
    json_pack(remote, a = starts_with("a")) %>% collect() %>% arrange(grp, as.character(a))
    query <- json_pack(remote, a = starts_with("a"), .names_sep = "_") %>% dbplyr::sql_render()
    gsub("test_frame_[_0-9]+", "test_frame_...", query)
    json_pack(remote, a = starts_with("a"), .names_sep = "_") %>%
      collect() %>%
      arrange(grp, as.character(a))
  })

  expect_identical(
    local %>% json_pack(a = starts_with("a")) %>% unjson_nested(),
    remote %>% json_pack(a = starts_with("a")) %>% collect() %>% unjson_nested()
  )
})

test_that("copy_dm_to() fails legibly if target schema missing on Postgres", {
  con_db <- test_con_postgres()
  src_db <- dbplyr::src_dbi(con_db)
  local_dm <- dm_for_filter_df()

  schema <- backend_name("copy_dm_to_schema")

  expect_deprecated(expect_false(db_schema_exists(src_db, schema)))

  expect_error(
    copy_dm_to(src_db, local_dm, schema = schema, temporary = FALSE)
  )
})

test_that("copy_dm_to() fails legibly with schema argument on Postgres", {
  con_db <- test_con_postgres()
  src_db <- dbplyr::src_dbi(con_db)
  local_dm <- dm_for_filter_df()

  schema <- backend_name("copy_dm_to_schema")

  expect_false(db_schema_exists(con_db, schema))

  defer_drop_schema_postgres(con_db, schema)
  db_schema_create(con_db, schema)

  expect_dm_error(
    copy_dm_to(src_db, local_dm, schema = schema),
    "temporary_not_in_schema"
  )

  expect_dm_error(
    copy_dm_to(
      src_db,
      local_dm,
      schema = schema,
      temporary = FALSE,
      table_names = set_names(letters[1:6], src_tbls_impl(local_dm))
    ),
    "one_of_schema_table_names"
  )
})

test_that("copy_dm_to() works with schema argument on Postgres", {
  con_db <- test_con_postgres()
  src_db <- dbplyr::src_dbi(con_db)
  local_dm <- dm_for_filter_df()

  schema <- backend_name("copy_dm_to_schema")

  expect_false(db_schema_exists(con_db, schema))

  defer_drop_schema_postgres(con_db, schema)
  db_schema_create(con_db, schema)

  expect_silent(
    remote_dm <- copy_dm_to(
      src_db,
      local_dm,
      schema = schema,
      temporary = FALSE
    )
  )

  table_tibble <- sql_schema_table_list_postgres(src_db, schema)

  tbl_names <- names(remote_dm)
  # compare names and remote names
  expect_identical(
    table_tibble %>% arrange(table_name) %>% deframe(),
    purrr::map(set_names(tbl_names), ~ DBI::Id(schema = schema, table = .x))
  )
})

test_that("copy_dm_to() works with autoincrement PKs and FKS on Postgres", {
  con_db <- test_con_postgres()

  local_dm_ptype <-
    collect(dm_for_autoinc_1()) %>%
    dm_ptype() %>%
    dm_add_pk(t1, a, autoincrement = TRUE) %>%
    dm_add_pk(t2, c, autoincrement = TRUE) %>%
    dm_add_fk(t2, d, t1) %>%
    dm_add_fk(t3, e, t1) %>%
    dm_add_fk(t4, h, t2)

  withr::defer({
    order_of_deletion <- c("t4", "t2", "t3", "t1")
    walk(
      dm_get_tables_impl(remote_dm)[order_of_deletion],
      ~ try(DBI::dbExecute(con_db, paste0("DROP TABLE ", dbplyr::remote_name(.x))))
    )
  })

  # FIXME: how to check if autoincrement is actually set on DB?
  expect_silent(
    remote_dm <- copy_dm_to(
      con_db,
      local_dm_ptype,
      temporary = FALSE,
      table_names = ~ unique_db_table_name(.x)
    )
  )

  collected_dm <- remote_dm %>%
    collect()

  expect_equivalent_dm(
    local_dm_ptype,
    collected_dm
  )
})

test_that("dm_rows_append() works with autoincrement PKs and FKS on Postgres", {
  con_db <- test_con_postgres()

  # Setup
  local_dm <-
    collect(dm_for_autoinc_1()) %>%
    dm_add_pk(t1, a, autoincrement = TRUE) %>%
    dm_add_pk(t2, c, autoincrement = TRUE) %>%
    dm_add_pk(t4, g, autoincrement = TRUE) %>%
    dm_add_fk(t2, d, t1) %>%
    dm_add_fk(t3, e, t1) %>%
    dm_add_fk(t4, h, t2)

  withr::defer({
    order_of_deletion <- c("t4", "t2", "t3", "t1")
    walk(
      dm_get_tables_impl(dm_ai_empty_remote)[order_of_deletion],
      ~ try(DBI::dbExecute(con_db, paste0("DROP TABLE ", dbplyr::remote_name(.x))))
    )
  })

  dm_ai_empty_remote <-
    local_dm %>%
    dm_ptype() %>%
    copy_dm_to(con_db, ., temporary = FALSE, table_names = ~ unique_db_table_name(.x))

  # Tests
  dm_ai_insert <-
    copy_dm_to(con_db, collect(dm_for_autoinc_1())) %>%
    # Remove one PK column, only provided by database
    dm_select(t4, -g) %>%
    dm_zoom_to(t3) %>%
    filter(0L == 1L) %>%
    dm_update_zoomed()

  expect_silent(
    filled_dm <- dm_rows_append(
      dm_ai_empty_remote,
      dm_ai_insert,
      in_place = FALSE,
      progress = FALSE
    ) %>%
      collect()
  )

  expect_silent(
    filled_dm_in_place <- dm_rows_append(
      dm_ai_empty_remote,
      dm_ai_insert,
      in_place = TRUE,
      progress = FALSE
    ) %>%
      collect()
  )

  expect_silent(
    filled_dm_in_place_twice <- dm_rows_append(
      dm_ai_empty_remote,
      dm_ai_insert,
      in_place = TRUE,
      progress = FALSE
    ) %>%
      collect()
  )

  expect_snapshot(variant = "live", {
    local_dm$t1
    local_dm$t2
    local_dm$t3
    local_dm$t4
    filled_dm$t1
    filled_dm$t2
    filled_dm$t3
    filled_dm$t4
    filled_dm_in_place$t1
    filled_dm_in_place$t2
    filled_dm_in_place$t3
    filled_dm_in_place$t4
    filled_dm_in_place_twice$t1
    filled_dm_in_place_twice$t2
    filled_dm_in_place_twice$t3
    filled_dm_in_place_twice$t4
  })
})
