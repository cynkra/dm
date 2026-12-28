#' Creates a dm object for the Financial data
#'
#' @description
#' `dm_financial()` creates an example [`dm`] object from the Financial data set of the PKDD'99 Discovery Challenge,
#' with data about the clients, accounts and loans of a Czech bank.
#' The data is included in the package as Parquet files and loaded into an in-memory DuckDB database,
#' which requires the duckdb package.
#' The connection is established once per session,
#' subsequent calls return the same connection.
#' Do not disconnect this shared connection or write to it, use [copy_dm_to()] to create a copy that you can modify.
#'
#' @details
#' The data was obtained from the
#' [redelex collection](https://huggingface.co/datasets/stanford-star/redelex) on Hugging Face.
#' It is also known as the Berka data set,
#' published on [Kaggle](https://www.kaggle.com/datasets/marceloventura/the-berka-dataset)
#' under the CC0 1.0 license (public domain).
#'
#' In dm 1.1.2 and earlier, `dm_financial()` connected to a public MariaDB server
#' that hosted the same data set and is no longer available.
#' The included data differs from the data on that server:
#'
#' - The `trans` table contains only the transactions from the fourth quarter of 1998 for accounts with a loan.
#' - The values of the `id` columns, and of the foreign key columns that refer to them, are row numbers.
#' - Some numeric columns have a different type, e.g., `loans$amount` is now an integer column.
#' - The `tkeys` table is missing.
#'
#' @return A `dm` object.
#'   For `dm_financial()`, the tables are stored on a DuckDB connection,
#'   for `dm_financial_sqlite()`, on an SQLite connection.
#'
#' @export
#' @examplesIf dm:::dm_has_financial() && rlang::is_installed("DiagrammeR")
#' dm_financial() %>%
#'   dm_draw()
dm_financial <- function() {
  check_suggested("duckdb (>= 0.10.0)", "dm_financial")

  my_db <- financial_con()

  my_dm <-
    dm_from_con(my_db, learn_keys = FALSE) %>%
    dm_add_pk(districts, id) %>%
    dm_add_pk(accounts, id) %>%
    dm_add_pk(clients, id) %>%
    dm_add_pk(loans, id) %>%
    dm_add_pk(orders, id) %>%
    dm_add_pk(disps, id) %>%
    dm_add_pk(cards, id) %>%
    dm_add_pk(trans, id) %>%
    dm_add_fk(loans, account_id, accounts) %>%
    dm_add_fk(orders, account_id, accounts) %>%
    dm_add_fk(disps, account_id, accounts) %>%
    dm_add_fk(disps, client_id, clients) %>%
    dm_add_fk(accounts, district_id, districts) %>%
    dm_add_fk(cards, disp_id, disps) %>%
    dm_add_fk(trans, account_id, accounts) %>%
    dm_set_colors(darkgreen = loans)

  my_dm
}

financial_con <- function() {
  # No extensions or secrets are needed.
  # Setting their location keeps duckdb from asking for, or announcing, a directory for them.
  storage_dir <- file.path(tempdir(), "dm-duckdb")
  con <- DBI::dbConnect(duckdb::duckdb(
    config = list(extension_directory = storage_dir, secret_directory = storage_dir)
  ))

  paths <- list.files(
    system.file("extdata", "financial", package = "dm", mustWork = TRUE),
    pattern = "[.]parquet$",
    full.names = TRUE
  )
  for (path in paths) {
    table <- sub("[.]parquet$", "", basename(path))
    DBI::dbExecute(
      con,
      paste0(
        "CREATE TABLE ",
        DBI::dbQuoteIdentifier(con, table),
        " AS SELECT * FROM read_parquet(",
        DBI::dbQuoteString(con, path),
        ")"
      )
    )
  }

  con
}

dm_has_financial <- function() {
  if (!is_installed(c("duckdb (>= 0.10.0)", "dbplyr"))) {
    return(FALSE)
  }

  !inherits(try(dm_financial(), silent = TRUE), "try-error")
}

#' dm_financial_sqlite()
#'
#' `dm_financial_sqlite()` copies the data to a temporary SQLite database.
#' The data is copied once per session, subsequent calls return the same database.
#' The `trans` table is excluded due to its size.
#' @rdname dm_financial
#' @export
dm_financial_sqlite <- function() {
  check_suggested("RSQLite", "dm_financial_sqlite")

  my_dm <-
    dm_financial() %>%
    dm_select_tbl(-trans)

  sqlite_db <- DBI::dbConnect(RSQLite::SQLite())
  sqlite_dm <- copy_dm_to(sqlite_db, my_dm, temporary = FALSE)

  sqlite_dm
}
