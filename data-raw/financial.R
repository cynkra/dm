# Creates the Parquet files in inst/extdata/financial/, which back dm_financial().
#
# Source: the "ctu-financial" directory of
# https://huggingface.co/datasets/stanford-star/redelex, downloaded with
#
#   hf download stanford-star/redelex --repo-type dataset --include "ctu-financial/*" --local-dir redelex
#
# Run from the package root, with the directory that contains the downloaded files:
#
#   Rscript data-raw/financial.R redelex/ctu-financial

args <- commandArgs(trailingOnly = TRUE)
raw_dir <- if (length(args) > 0) args[[1]] else "redelex/ctu-financial"
out_dir <- "inst/extdata/financial"

# For each output table: the raw table and the foreign keys,
# as `<foreign key column> = <parent output table>`.
# The raw data has a `FK_<raw parent table>_<column>` column for each of them.
tables <- list(
  districts = list(raw = "district"),
  accounts = list(raw = "account", fks = c(district_id = "districts")),
  clients = list(raw = "client", fks = c(district_id = "districts")),
  loans = list(raw = "loan", fks = c(account_id = "accounts")),
  orders = list(raw = "order", fks = c(account_id = "accounts")),
  disps = list(raw = "disp", fks = c(client_id = "clients", account_id = "accounts")),
  cards = list(raw = "card", fks = c(disp_id = "disps")),
  trans = list(raw = "trans", fks = c(account_id = "accounts"))
)

con <- DBI::dbConnect(duckdb::duckdb())

query_value <- function(...) {
  DBI::dbGetQuery(con, paste0(...))[[1]]
}

for (table in names(tables)) {
  spec <- tables[[table]]

  raw_path <- file.path(raw_dir, paste0(spec$raw, ".parquet"))
  stopifnot(file.exists(raw_path))
  raw <- paste0("read_parquet(", DBI::dbQuoteString(con, raw_path), ")")
  raw_columns <- DBI::dbGetQuery(con, paste0("DESCRIBE SELECT * FROM ", raw))

  # `__PK__` and `FK_*` are zero-based row numbers
  fk_columns <- names(spec$fks)
  raw_parents <- vapply(tables[spec$fks], `[[`, character(1), "raw")
  raw_fk_columns <- sprintf("FK_%s_%s", raw_parents, fk_columns)
  stopifnot(setequal(raw_fk_columns, grep("^FK_", raw_columns$column_name, value = TRUE)))

  date_columns <- raw_columns$column_name[raw_columns$column_type == "TIMESTAMP"]
  for (column in date_columns) {
    stopifnot(
      query_value(
        "SELECT count(*) FROM ",
        raw,
        " WHERE ",
        column,
        " <> CAST(",
        column,
        " AS DATE)"
      ) ==
        0
    )
  }

  exclude <- paste(c("__PK__", raw_fk_columns), collapse = ", ")
  replace <- c(
    sprintf("CAST(%s + 1 AS INTEGER) AS %s", raw_fk_columns, fk_columns),
    sprintf("CAST(%s AS DATE) AS %s", date_columns, date_columns)
  )
  replace <- if (length(replace) > 0) paste0(" REPLACE (", paste(replace, collapse = ", "), ")")

  DBI::dbExecute(
    con,
    paste0(
      "CREATE TABLE ",
      table,
      " AS SELECT CAST(__PK__ + 1 AS INTEGER) AS id, * EXCLUDE (",
      exclude,
      ")",
      replace,
      " FROM ",
      raw
    )
  )
}

# The full table has more than a million rows:
# keep the fourth quarter of 1998, the end of the data, for the accounts with a loan.
DBI::dbExecute(
  con,
  "DELETE FROM trans
  WHERE date < DATE '1998-10-01' OR account_id NOT IN (SELECT account_id FROM loans)"
)

for (table in names(tables)) {
  stopifnot(query_value("SELECT count(*) = count(DISTINCT id) FROM ", table))

  fks <- tables[[table]]$fks
  for (column in names(fks)) {
    orphans <- query_value(
      "SELECT count(*) FROM ",
      table,
      " WHERE ",
      column,
      " IS NULL OR ",
      column,
      " NOT IN (SELECT id FROM ",
      fks[[column]],
      ")"
    )
    stopifnot(orphans == 0)
  }
}

dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

for (table in names(tables)) {
  out_path <- file.path(out_dir, paste0(table, ".parquet"))
  DBI::dbExecute(
    con,
    paste0(
      "COPY (SELECT * FROM ",
      table,
      " ORDER BY id) TO ",
      DBI::dbQuoteString(con, out_path),
      " (FORMAT parquet, COMPRESSION zstd)"
    )
  )
  message(
    table,
    ": ",
    query_value("SELECT count(*) FROM ", table),
    " rows, ",
    file.size(out_path),
    " bytes"
  )
}

DBI::dbDisconnect(con)
