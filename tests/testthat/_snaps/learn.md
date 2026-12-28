# Learning keys from SQLite works

    Code
      dm_paste(learned_dm, options = "keys")
    Message
      dm::dm(
        first,
        second,
        third,
      ) %>%
        dm::dm_add_pk(first, id) %>%
        dm::dm_add_pk(second, id) %>%
        dm::dm_add_pk(third, id) %>%
        dm::dm_add_fk(second, first_id, first) %>%
        dm::dm_add_fk(third, first_id, first) %>%
        dm::dm_add_fk(third, second_id, second)

# Learning keys from an attached SQLite database works

    Code
      dm_paste(learned_dm, options = "keys")
    Message
      dm::dm(
        other.child_tbl,
        other.parent_tbl,
      ) %>%
        dm::dm_add_pk(other.child_tbl, id) %>%
        dm::dm_add_pk(other.parent_tbl, id) %>%
        dm::dm_add_fk(other.child_tbl, parent_id, other.parent_tbl)

