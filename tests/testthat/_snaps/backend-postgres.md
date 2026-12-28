# dm_meta() queries for Postgres

    Code
      dm_meta(con) %>% dm_get_tables() %>% map(dbplyr::sql_render)
    Output
      $schemata
      <SQL> SELECT "catalog_name", "schema_name"
      FROM (
      SELECT "catalog_name" AS "catalog_name", "schema_name" AS "schema_name", "default_character_set_name" AS "default_character_set_name"
      FROM information_schema.schemata
      ) AS "q01"
      
      $tables
      <SQL> SELECT "table_catalog" AS "table_catalog", "table_schema" AS "table_schema", "table_name" AS "table_name", "table_type" AS "table_type"
      FROM information_schema.tables
      
      $columns
      <SQL> SELECT
        "table_catalog",
        "table_schema",
        "table_name",
        "column_name",
        "ordinal_position",
        "column_default",
        "is_nullable",
        CASE WHEN column_default IS NULL THEN FALSE ELSE column_default SIMILAR TO '%nextval%' END AS "is_autoincrement"
      FROM (
      SELECT "table_catalog" AS "table_catalog", "table_schema" AS "table_schema", "table_name" AS "table_name", "column_name" AS "column_name", "ordinal_position" AS "ordinal_position", "column_default" AS "column_default", "is_nullable" AS "is_nullable", "data_type" AS "data_type", "character_maximum_length" AS "character_maximum_length", "character_octet_length" AS "character_octet_length", "numeric_precision" AS "numeric_precision", "numeric_scale" AS "numeric_scale", "datetime_precision" AS "datetime_precision", "character_set_name" AS "character_set_name", "collation_name" AS "collation_name"
      FROM information_schema.columns
      ) AS "q01"
      
      $table_constraints
      <SQL> SELECT
        "LHS"."constraint_catalog" AS "constraint_catalog",
        "LHS"."constraint_schema" AS "constraint_schema",
        "LHS"."constraint_name" AS "constraint_name",
        "table_catalog",
        "table_schema",
        "table_name",
        "constraint_type",
        "delete_rule"
      FROM (
      SELECT "constraint_catalog" AS "constraint_catalog", "constraint_schema" AS "constraint_schema", "constraint_name" AS "constraint_name", "table_catalog" AS "table_catalog", "table_schema" AS "table_schema", "table_name" AS "table_name", "constraint_type" AS "constraint_type", "is_deferrable" AS "is_deferrable", "initially_deferred" AS "initially_deferred"
      FROM information_schema.table_constraints
      ) AS "LHS"
      LEFT JOIN (
      SELECT "constraint_catalog" AS "constraint_catalog", "constraint_schema" AS "constraint_schema", "constraint_name" AS "constraint_name", "delete_rule" AS "delete_rule"
      FROM information_schema.referential_constraints
      ) AS "RHS"
        ON (
          "LHS"."constraint_catalog" = "RHS"."constraint_catalog" AND
          "LHS"."constraint_schema" = "RHS"."constraint_schema" AND
          "LHS"."constraint_name" = "RHS"."constraint_name"
        )
      
      $key_column_usage
      <SQL> SELECT "constraint_catalog" AS "constraint_catalog", "constraint_schema" AS "constraint_schema", "constraint_name" AS "constraint_name", "table_catalog" AS "table_catalog", "table_schema" AS "table_schema", "table_name" AS "table_name", "column_name" AS "column_name", "ordinal_position" AS "ordinal_position"
      FROM information_schema.key_column_usage
      
      $constraint_column_usage
      <SQL> SELECT current_database()::information_schema.sql_identifier AS table_catalog,
          x.tblschema::information_schema.sql_identifier AS table_schema,
          x.tblname::information_schema.sql_identifier AS table_name,
          x.colname::information_schema.sql_identifier AS column_name,
          current_database()::information_schema.sql_identifier AS constraint_catalog,
          x.cstrschema::information_schema.sql_identifier AS constraint_schema,
          x.cstrname::information_schema.sql_identifier AS constraint_name,
          x.colnum::information_schema.cardinal_number AS ordinal_position
      
         FROM ( SELECT DISTINCT nr.nspname,
                  r.relname,
                  r.relowner,
                  a.attname,
                  NULL::smallint AS attnum,
                  nc.nspname,
                  c.conname
                 FROM pg_namespace nr,
                  pg_class r,
                  pg_attribute a,
                  pg_depend d,
                  pg_namespace nc,
                  pg_constraint c
                WHERE nr.oid = r.relnamespace AND r.oid = a.attrelid AND d.refclassid = 'pg_class'::regclass::oid AND d.refobjid = r.oid AND d.refobjsubid = a.attnum AND d.classid = 'pg_constraint'::regclass::oid AND d.objid = c.oid AND c.connamespace = nc.oid AND c.contype = 'c'::"char" AND (r.relkind = ANY (ARRAY['r'::"char", 'p'::"char"])) AND NOT a.attisdropped
              UNION ALL
               SELECT nr.nspname,
                  r.relname,
                  r.relowner,
                  a.attname,
                  array_position(
                    CASE c.contype
                          WHEN 'f'::"char" THEN c.confkey
                          ELSE c.conkey
                    END,
                    a.attnum
                  ) AS attnum,
                  nc.nspname,
                  c.conname
                 FROM pg_namespace nr,
                  pg_class r,
                  pg_attribute a,
                  pg_namespace nc,
                  pg_constraint c
                WHERE nr.oid = r.relnamespace AND r.oid = a.attrelid AND nc.oid = c.connamespace AND r.oid =
                      CASE c.contype
                          WHEN 'f'::"char" THEN c.confrelid
                          ELSE c.conrelid
                      END AND (a.attnum = ANY (
                      CASE c.contype
                          WHEN 'f'::"char" THEN c.confkey
                          ELSE c.conkey
                      END)) AND NOT a.attisdropped AND (c.contype = ANY (ARRAY['f'::"char"])) AND (r.relkind = ANY (ARRAY['r'::"char", 'p'::"char"]))) x(tblschema, tblname, tblowner, colname, colnum, cstrschema, cstrname)
        WHERE colnum IS NOT NULL
      
      

---

    Code
      dm_meta(con, catalog = "db", schema = c("s1", "s2")) %>% pull_tbl(columns) %>%
        dbplyr::sql_render()
    Output
      <SQL> SELECT *
      FROM (
        SELECT
          "table_catalog",
          "table_schema",
          "table_name",
          "column_name",
          "ordinal_position",
          "column_default",
          "is_nullable",
          CASE WHEN column_default IS NULL THEN FALSE ELSE column_default SIMILAR TO '%nextval%' END AS "is_autoincrement"
        FROM (
      SELECT "table_catalog" AS "table_catalog", "table_schema" AS "table_schema", "table_name" AS "table_name", "column_name" AS "column_name", "ordinal_position" AS "ordinal_position", "column_default" AS "column_default", "is_nullable" AS "is_nullable", "data_type" AS "data_type", "character_maximum_length" AS "character_maximum_length", "character_octet_length" AS "character_octet_length", "numeric_precision" AS "numeric_precision", "numeric_scale" AS "numeric_scale", "datetime_precision" AS "datetime_precision", "character_set_name" AS "character_set_name", "collation_name" AS "collation_name"
      FROM information_schema.columns
        ) AS "q01"
      ) AS "q01"
      WHERE ("table_catalog" IN ('db')) AND ("table_schema" IN ('s1', 's2'))
    Code
      dm_meta(con, schema = "s1", simple = TRUE) %>% dm_get_tables() %>% map(dbplyr::sql_render)
    Output
      $schemata
      <SQL> SELECT *
      FROM (
      SELECT "catalog_name" AS "catalog_name", "schema_name" AS "schema_name"
      FROM information_schema.schemata
      ) AS "q01"
      WHERE ("schema_name" IN ('s1'))
      
      $tables
      <SQL> SELECT *
      FROM (
      SELECT "table_catalog" AS "table_catalog", "table_schema" AS "table_schema", "table_name" AS "table_name", "table_type" AS "table_type"
      FROM information_schema.tables
      ) AS "q01"
      WHERE ("table_schema" IN ('s1'))
      
      $columns
      <SQL> SELECT *
      FROM (
      SELECT "table_catalog" AS "table_catalog", "table_schema" AS "table_schema", "table_name" AS "table_name", "column_name" AS "column_name", "ordinal_position" AS "ordinal_position", "column_default" AS "column_default", "is_nullable" AS "is_nullable", "data_type" AS "data_type"
      FROM information_schema.columns
      ) AS "q01"
      WHERE ("table_schema" IN ('s1'))
      

# dm_meta() data model for Postgres

    Code
      dm_meta(con) %>% dm_paste(options = c("select", "keys", "color"))
    Message
      dm::dm(
        schemata,
        tables,
        columns,
        table_constraints,
        key_column_usage,
        constraint_column_usage,
      ) %>%
        dm::dm_select(schemata, catalog_name, schema_name) %>%
        dm::dm_select(tables, table_catalog, table_schema, table_name, table_type) %>%
        dm::dm_select(columns, table_catalog, table_schema, table_name, column_name, ordinal_position, column_default, is_nullable, is_autoincrement) %>%
        dm::dm_select(table_constraints, constraint_catalog, constraint_schema, constraint_name, table_catalog, table_schema, table_name, constraint_type, delete_rule) %>%
        dm::dm_select(key_column_usage, constraint_catalog, constraint_schema, constraint_name, table_catalog, table_schema, table_name, column_name, ordinal_position) %>%
        dm::dm_select(constraint_column_usage, table_catalog, table_schema, table_name, column_name, constraint_catalog, constraint_schema, constraint_name, ordinal_position) %>%
        dm::dm_add_pk(schemata, c(catalog_name, schema_name)) %>%
        dm::dm_add_pk(tables, c(table_catalog, table_schema, table_name)) %>%
        dm::dm_add_pk(columns, c(table_catalog, table_schema, table_name, column_name)) %>%
        dm::dm_add_pk(table_constraints, c(constraint_catalog, constraint_schema, constraint_name)) %>%
        dm::dm_add_pk(key_column_usage, c(constraint_catalog, constraint_schema, constraint_name, ordinal_position)) %>%
        dm::dm_add_pk(constraint_column_usage, c(constraint_catalog, constraint_schema, constraint_name, ordinal_position)) %>%
        dm::dm_add_fk(tables, c(table_catalog, table_schema), schemata) %>%
        dm::dm_add_fk(columns, c(table_catalog, table_schema, table_name), tables) %>%
        dm::dm_add_fk(table_constraints, c(table_catalog, table_schema, table_name), tables) %>%
        dm::dm_add_fk(key_column_usage, c(table_catalog, table_schema, table_name, column_name), columns) %>%
        dm::dm_add_fk(constraint_column_usage, c(table_catalog, table_schema, table_name, column_name), columns) %>%
        dm::dm_add_fk(key_column_usage, c(constraint_catalog, constraint_schema, constraint_name), table_constraints) %>%
        dm::dm_add_fk(constraint_column_usage, c(constraint_catalog, constraint_schema, constraint_name), table_constraints) %>%
        dm::dm_add_fk(constraint_column_usage, c(constraint_catalog, constraint_schema, constraint_name, ordinal_position), key_column_usage) %>%
        dm::dm_set_colors(`#0000FFFF` = schemata) %>%
        dm::dm_set_colors(`#A52A2AFF` = tables) %>%
        dm::dm_set_colors(`#A52A2AFF` = columns) %>%
        dm::dm_set_colors(`#008B00FF` = table_constraints) %>%
        dm::dm_set_colors(`#FFA500FF` = key_column_usage) %>%
        dm::dm_set_colors(`#FFA500FF` = constraint_column_usage)

# schema statements for Postgres

    Code
      sql_schema_list_postgres()
    Output
      SELECT schema_name, schema_owner FROM information_schema.schemata WHERE
      schema_name NOT IN ('information_schema', 'pg_catalog')
      AND schema_name NOT LIKE 'pg_toast%'
      AND schema_name NOT LIKE 'pg_temp_%'
      ORDER BY schema_name
    Code
      sql_schema_list_postgres(include_default = FALSE)
    Output
      SELECT schema_name, schema_owner FROM information_schema.schemata WHERE
      schema_name NOT IN ('information_schema', 'pg_catalog', 'public')
      AND schema_name NOT LIKE 'pg_toast%'
      AND schema_name NOT LIKE 'pg_temp_%'
      ORDER BY schema_name
    Code
      sql_schema_create_postgres(schema)
    Output
      CREATE SCHEMA "1-dm_schema_TEST"
    Code
      sql_schema_drop_postgres(schema)
    Output
      DROP SCHEMA "1-dm_schema_TEST"
    Code
      sql_schema_drop_postgres(schema, " CASCADE")
    Output
      DROP SCHEMA "1-dm_schema_TEST" CASCADE

# schemas and table names for Postgres

    Code
      get_names_table_postgres(con) %>% dbplyr::sql_render()
    Output
      <SQL> SELECT table_schema as schema_name, table_name as table_name from information_schema.tables

# json_nest() and json_pack() queries for Postgres

    Code
      remote %>% json_nest(a = starts_with("a")) %>% dbplyr::sql_render()
    Output
      <SQL> SELECT "grp", JSON_AGG(JSON_BUILD_OBJECT('a_i', "a_i", 'a_j', "a_j")) AS "a"
      FROM "test_frame"
      GROUP BY "grp"
    Code
      remote %>% json_nest(a = starts_with("a"), .names_sep = "_") %>% dbplyr::sql_render()
    Output
      <SQL> SELECT "grp", JSON_AGG(JSON_BUILD_OBJECT('i', "a_i", 'j', "a_j")) AS "a"
      FROM "test_frame"
      GROUP BY "grp"
    Code
      remote %>% json_pack(a = starts_with("a")) %>% dbplyr::sql_render()
    Output
      <SQL> SELECT "grp", JSON_BUILD_OBJECT('a_i', "a_i", 'a_j', "a_j") AS "a"
      FROM "test_frame"
    Code
      remote %>% json_pack(a = starts_with("a"), .names_sep = "_") %>% dbplyr::sql_render()
    Output
      <SQL> SELECT "grp", JSON_BUILD_OBJECT('i', "a_i", 'j', "a_j") AS "a"
      FROM "test_frame"

