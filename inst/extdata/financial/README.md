# Financial data set

These files back `dm_financial()`.
They contain the Berka data set, about the clients, accounts and loans of a Czech bank.
It is also known as the Financial data set of the PKDD'99 Discovery Challenge.

The data was obtained from the `ctu-financial` directory of the [redelex collection](https://huggingface.co/datasets/stanford-star/redelex) on Hugging Face.
Before, `dm_financial()` read it from the CTU relational dataset repository at relational.fel.cvut.cz.

## License

The Berka data set is published on [Kaggle](https://www.kaggle.com/datasets/marceloventura/the-berka-dataset) under the [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) license (public domain).

## Differences from the original Berka files

The redelex files have the same tables and rows as the CSV files on Kaggle, with these differences:

- The original id columns are replaced by row numbers.
- In the client table, `birth_number` is decoded into `gender` and `birth_date`.
- In the transactions table, `amount` and `balance` are rounded to integers.
- In the district table, `A12` is cut to one decimal.

The script `data-raw/financial.R` in the source repository of the dm package creates the files in this directory from the redelex files, with these changes:

- The tables have plural names, except for `trans`.
- The `id` columns contain the row numbers, starting at 1.
  The columns `account_id`, `client_id`, `disp_id` and `district_id` refer to these row numbers.
  Only the values of `district_id` are the same as in the original data.
- Timestamps that only carry a date are stored as dates.
- The `trans` table is restricted to transactions from the fourth quarter of 1998 for accounts with a loan.
  It has 14249 of the original 1056320 rows.
