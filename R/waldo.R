# Registered in .onLoad()
compare_proxy.dm <- function(x, path = NULL, ...) {
  list(
    object = x %>%
      dm_get_def() %>%
      # The uuid of a table is drawn at random when the dm is created.
      # It only links keyed tables back to their dm, the keys in `def` refer to tables by name.
      # Dropping it lets two dm objects built the same way compare as equal.
      mutate(., data = transpose(select(., -table, -any_of("uuid")))) %>%
      select(table, data) %>%
      deframe() %>%
      map(as.list) %>%
      map(
        ~ {
          .x$pks <- as.list(.x$pks)
          fk_data <-
            .x$fks %>%
            select(-table) %>%
            transpose()
          .x$fks <- set_names(fk_data, .x$fks$table)
          .x
        }
      ),
    path = path
  )
}
