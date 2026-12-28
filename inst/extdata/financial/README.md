# Financial data set

These files back `dm_financial()`.
They contain the Financial data set of the PKDD'99 Discovery Challenge, about the clients, accounts and loans of a Czech bank.

The data was obtained from the `ctu-financial` directory of the [redelex collection](https://huggingface.co/datasets/stanford-star/redelex) on Hugging Face.
Before, `dm_financial()` read it from the CTU relational dataset repository at relational.fel.cvut.cz.

The script `data-raw/financial.R` in the source repository of the dm package creates the files, with these changes:

- The tables have plural names, except for `trans`.
- The `id` columns are row numbers in the redelex files, starting at 1.
  The columns `account_id`, `client_id`, `disp_id` and `district_id` refer to these row numbers.
  They differ from the identifiers in the original data, except for `district_id`.
- Timestamps that only carry a date are stored as dates.
- The `trans` table is restricted to transactions from the fourth quarter of 1998 for accounts with a loan.
  It has 14249 of the original 1056320 rows.
