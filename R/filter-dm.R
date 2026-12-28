#' Filtering
#'
#' @description
#' Filtering a table of a [`dm`] object may affect other tables that are connected to it directly or indirectly via foreign key relations.
#'
#' `dm_filter()` can be used to define filter conditions for tables using syntax that is similar to [dplyr::filter()].
#' The filters work across related tables:
#' The resulting `dm` object only contains rows that are related (directly or indirectly) to rows
#' that remain after applying the filters on all tables.
#'
#' @details
#' As of dm 1.0.0, these conditions are no longer stored in the `dm` object,
#' instead they are applied to all tables during the call to `dm_filter()`.
#' Calling `dm_apply_filters()` or `dm_apply_filters_to_tbl()` is no longer necessary.
#'
#' Use [dm_zoom_to()] and [dplyr::filter()] to filter rows without affecting related tables.
#'
#' @inheritParams dm_examine_constraints
#' @param ...
#'   Named logical predicates.
#'   The names correspond to tables in the `dm` object.
#'   The predicates are defined in terms of the variables in the corresponding table,
#'   they are passed on to [dplyr::filter()].
#'
#'   Multiple conditions are combined with `&`.
#'   Only the rows where the condition evaluates
#'   to `TRUE` are kept.
#'
#' @return An updated `dm` object with filters executed across all tables.
#'
#' @examplesIf rlang::is_installed("nycflights13")
#' dm_nyc <- dm_nycflights13()
#' dm_nyc %>%
#'   dm_nrow()
#'
#' dm_nyc_filtered <-
#'   dm_nycflights13() %>%
#'   dm_filter(airports = (name == "John F Kennedy Intl"))
#'
#' dm_nyc_filtered %>%
#'   dm_nrow()
#'
#' # If you want to keep only those rows in the parent tables
#' # whose primary key values appear as foreign key values in
#' # `flights`, you can set a `TRUE` filter in `flights`:
#' dm_nyc %>%
#'   dm_filter(flights = (1 == 1)) %>%
#'   dm_nrow()
#' # note that in this example, the only affected table is
#' # `airports` because the departure airports in `flights` are
#' # only the three New York airports.
#' @export
dm_filter <- function(.dm, ...) {
  dm_local_error_call()
  dm_filter_api0({{ .dm }}, ..., target = dm_filter_impl0, apply_target = dm_apply_filters_impl)
}

dm_filter_api0 <- function(
  ...,
  dm = NULL,
  call = caller_env(),
  user_env = caller_env(2),
  target = make_dm_filter_api_call,
  apply_target = make_dm_apply_filters_call
) {
  if (!is.null(dm)) {
    deprecate_warn("1.0.0", "dm_filter(dm = )", "dm_filter(.dm = )", user_env = user_env)
    dm_filter_api1(
      dm,
      ...,
      call = call,
      user_env = user_env,
      target = target,
      apply_target = apply_target
    )
  } else {
    dm_filter_api1(
      ...,
      call = call,
      user_env = user_env,
      target = target,
      apply_target = apply_target
    )
  }
}

dm_filter_api1 <- function(.dm, ..., table = NULL, call, user_env, target, apply_target) {
  quos <- enquos(...)
  table <- enquo(table)

  if (is_named2(quos)) {
    # New-style API: apply immediately
    out <- reduce2(names(quos), quos, dm_filter_api, .init = .dm, target = target)
    apply_target(out)
  } else {
    deprecate_warn(
      "1.0.0",
      "dm_filter(table = )",
      user_env = user_env,
      details = "`dm_filter()` now takes named filter expressions, the names correspond to the tables to be filtered. You no longer need to call `dm_apply_filters()` to materialize the filters."
    )

    if (quo_is_null(table)) {
      table_idx <- match("", names2(quos))
      if (is.na(table_idx)) {
        abort_table_missing("table")
      }
      table <- quos[[table_idx]]
      quos <- quos[-table_idx]
    }

    stopifnot(quo_is_symbol(table))

    reduce(quos, dm_filter_api, table = as_name(table), .init = .dm, target = target)
  }
}

dm_filter_api <- function(dm, table, expr, target) {
  target(dm, {{ table }}, {{ expr }})
}

make_dm_filter_api_call <- function(dm, table, expr) {
  call2("%>%", dm, call2("dm_filter_api", table, expr))
}

make_dm_apply_filters_call <- function(dm) {
  call2("%>%", dm, call2("dm_apply_filters"))
}

dm_filter_impl0 <- function(dm, table, expr) {
  check_not_zoomed(dm)
  dm %>%
    dm_zoom_to(!!table) %>%
    dm_filter_impl({{ expr }}, set_filter = TRUE) %>%
    dm_update_zoomed()
}

dm_filter_impl <- function(dm_zoomed, ..., set_filter) {
  # valid table and empty ellipsis provided
  filter_quos <- enquos(...)
  if (is_empty(filter_quos)) {
    return(dm_zoomed)
  }

  tbl <- tbl_zoomed(dm_zoomed)
  filtered_tbl <- filter(tbl, ...)

  # attribute filter expression to zoomed table.
  # Needs to be flagged with `zoomed = TRUE`, since in case of `dm_insert_zoomed()` the filter exprs needs to be transferred
  if (set_filter) {
    dm_zoomed <-
      dm_zoomed %>%
      set_filter_for_table(orig_name_zoomed(dm_zoomed), map(filter_quos, quo_get_expr), TRUE)
  }

  replace_zoomed_tbl(dm_zoomed, filtered_tbl)
}

set_filter_for_table <- function(dm, table, filter_exprs, zoomed) {
  def <- dm_get_def(dm)

  i <- which(def$table == table)
  def$filters[[i]] <- vec_rbind(def$filters[[i]], new_filter(filter_exprs, zoomed))
  dm_from_def(def, zoomed = zoomed)
}


#' @rdname deprecated
#' @export
dm_apply_filters <- function(dm) {
  check_not_zoomed(dm)

  filters <- dm_get_filters_impl(dm)
  if (nrow(filters) == 0) {
    deprecate_warn(
      "1.0.0",
      "dm_apply_filters()",
      details = "Calling `dm_apply_filters()` after `dm_filter()` is no longer necessary."
    )
  }

  dm_apply_filters_impl(dm)
}

dm_apply_filters_impl <- function(dm) {
  def <- dm_get_def(dm)

  def$data <- dm_propagate_filters(dm)

  dm_reset_all_filters(dm_from_def(def))
}

# Computes the result of `dm_get_filtered_table()` for all tables at once.
#
# All decisions are in the plan, see `get_filter_plan()`.
dm_propagate_filters <- function(dm) {
  tables <- run_filter_plan(dm_get_tables_impl(dm), get_filter_plan(dm))
  unname(tables)
}

# Executes a plan from `get_filter_plan()` on the named list `tables`.
#
# The result of each step is kept separately.
# `tables` remains unchanged until the end, so that each step can refer to the original tables.
# Only the steps for the same target use a result that is not final.
# These results are released when the target is complete, to save memory with data frames.
run_filter_plan <- function(tables, plan) {
  results <- vector("list", nrow(plan))

  get_input <- function(table, step) {
    if (is.na(step)) tables[[table]] else results[[step]]
  }

  for (i in seq_len(nrow(plan))) {
    x <- get_input(plan$x[[i]], plan$x_step[[i]])
    y <- get_input(plan$y[[i]], plan$y_step[[i]])
    results[[i]] <- semi_join(x, y, by = plan$by[[i]])

    if (plan$final[[i]]) {
      intermediate <- plan$target == plan$target[[i]] & !plan$final
      results[intermediate] <- list(NULL)
    }
  }

  tables[plan$x[plan$final]] <- results[plan$final]
  tables
}

# The semi-joins that propagate the filters of a dm to all tables, for `run_filter_plan()`.
#
# Returns a tibble with one row per semi-join, in the order of execution.
# The row number is the number of the step:
#
# - `phase`: why the step is needed, `"inside"` or `"outside"`, see below
# - `target`: the table that the step helps to compute
# - `x`, `y`, `by`: the step reduces table `x` to its rows with a match in table `y`
# - `x_step`, `y_step`: the earlier step with the result to use for `x` and `y`,
#   `NA` for the original table from the dm, to which its own filters are already applied
# - `final`: whether the result of the step is the result for `target`, which is `x` in this case
#
# Tables that are not a target remain unchanged.
#
# The steps of the `"inside"` phase compute the filtered tables
# and the tables on the paths between them.
# Each of these tables takes the semi-joins along the paths from all filtered tables to it,
# as in `dm_get_filtered_table()`.
# The targets do not build on each other's results:
# that would save semi-joins, but repeat tables in the query of a lazy table.
#
# The steps of the `"outside"` phase compute the other tables.
# Each takes one semi-join with its neighbor towards the filtered tables.
# They are sorted by the distance from the filtered tables, so that this neighbor is final by then.
#
# Fails if the foreign keys in a component with a filtered table do not form a tree.
# Components without a filtered table need no semi-joins.
get_filter_plan <- function(dm) {
  def <- dm_get_def(dm)
  table_names <- def$table

  filtered <- table_names[map_int(def$filters, vec_size) > 0]
  # Without filters, all tables stay as they are, also if the data model has cycles
  if (is_empty(filtered)) {
    return(new_filter_plan(filter_steps()))
  }

  fks <- dm_get_all_fks_impl(dm, ignore_on_delete = TRUE)

  # Both directions of each foreign key
  joins <- fast_tibble(
    x = c(fks$child_table, fks$parent_table),
    y = c(fks$parent_table, fks$child_table),
    by = c(
      map2(fks$child_fk_cols, fks$parent_key_cols, ~ set_names(.y, .x)),
      map2(fks$parent_key_cols, fks$child_fk_cols, ~ set_names(.y, .x))
    )
  )

  graph <- graph_from_data_frame(
    fks[c("child_table", "parent_table")],
    directed = FALSE,
    vertices = table_names
  )

  # Distances from the filtered tables to all tables, infinite across components
  from_filtered <- graph_distances(graph, filtered)

  # Each component with a filtered table must be a tree, with one edge less than it has nodes.
  # Only then do the distances below tell the way to the filtered tables.
  components <- map(filtered, ~ table_names[is.finite(from_filtered[.x, ])])
  cyclic <- detect(components, ~ sum(fks$child_table %in% .x) >= length(.x))
  if (!is.null(cyclic)) {
    abort_no_cycles(graph_induced_subgraph(graph, cyclic))
  }

  # `y` is the neighbor of `x` towards the filtered tables
  # if every filtered table in their component is closer to `y` than to `x`.
  # Only the tables outside have such a neighbor.
  towards_filtered <- map2_lgl(joins$x, joins$y, function(x, y) {
    connected <- is.finite(from_filtered[, x])
    any(connected) && all(from_filtered[connected, y] < from_filtered[connected, x])
  })
  # Distance of each table from the nearest filtered table
  dist_to_filtered <- apply(from_filtered, 2, min)
  outside <- vec_slice(joins, towards_filtered)
  outside <- vec_slice(outside, order(dist_to_filtered[outside$x]))

  # The other tables in a component with a filtered table
  inside_tables <- setdiff(table_names[is.finite(dist_to_filtered)], outside$x)
  inside_joins <- vec_slice(joins, joins$x %in% inside_tables & joins$y %in% inside_tables)

  inside <- map(unique(inside_joins$x), function(target) {
    # Semi-joins towards `target`, the most distant first
    from_target <- graph_distances(graph, target)[1, ]
    towards <- vec_slice(inside_joins, from_target[inside_joins$x] < from_target[inside_joins$y])
    towards <- vec_slice(towards, order(from_target[towards$y], decreasing = TRUE))
    filter_steps("inside", target, towards)
  })

  new_filter_plan(vec_rbind(!!!inside, filter_steps("outside", outside$x, outside)))
}

# Semi-joins in the order of execution, without the links between them
filter_steps <- function(phase = character(), target = character(), joins = NULL) {
  n <- vec_size(joins)

  fast_tibble(
    phase = vec_recycle(phase, n),
    target = vec_recycle(target, n),
    x = joins$x %||% character(),
    y = joins$y %||% character(),
    by = joins$by %||% list()
  )
}

# Links the steps: finds out which results each step uses, and which results are final
new_filter_plan <- function(steps) {
  n <- nrow(steps)
  # The last step for each target completes it
  final <- !duplicated(steps$target, fromLast = TRUE)

  x_step <- rep(NA_integer_, n)
  y_step <- rep(NA_integer_, n)

  # Both map a table to the latest step with a result for it, `NA` if there is none:
  # `usable` for the steps of the current target, `completed` for final results
  usable <- integer()
  completed <- integer()

  for (i in seq_len(n)) {
    target <- steps$target[[i]]
    # Targets inside start from the original tables, targets outside from the final results
    if (i == 1 || target != steps$target[[i - 1]]) {
      usable <- if (steps$phase[[i]] == "inside") integer() else completed
    }

    x <- steps$x[[i]]
    x_step[[i]] <- usable[x]
    y_step[[i]] <- usable[steps$y[[i]]]

    usable[x] <- i
    if (final[[i]]) {
      completed[target] <- i
    }
  }

  tibble::new_tibble(
    list(
      phase = steps$phase,
      target = steps$target,
      x = steps$x,
      x_step = x_step,
      y = steps$y,
      y_step = y_step,
      by = steps$by,
      final = final
    ),
    nrow = n,
    class = "dm_filter_plan"
  )
}

# Shows each step as pseudocode, with an arrow to the table that it completes.
# Works only for a whole plan: the steps refer to each other by row number.
# Use `as_tibble()` before taking a subset of rows or columns.
#' @export
print.dm_filter_plan <- function(x, ...) {
  cat_line(cli::pluralize("<filter plan: {nrow(x)} semi-join{?s}>"))

  if (nrow(x) == 0) {
    cat_line("No semi-joins needed, all tables remain as they are after their own filters.")
  } else {
    cat_line(
      "Inputs are the original tables with their own filters applied, or results of earlier steps."
    )
    cat_line(
      "An arrow marks the final result for a table, tables without an arrow remain unchanged."
    )
  }

  format_input <- function(table, step) {
    if_else(is.na(step), table, paste0(table, " (step ", step, ")"))
  }
  steps <- paste0(
    "  ",
    format(seq_len(nrow(x))),
    ". semi_join(",
    format_input(x$x, x$x_step),
    ", ",
    format_input(x$y, x$y_step),
    ", by = ",
    map_chr(x$by, expr_text, width = 500L),
    ")",
    if_else(x$final, paste0(" -> ", x$target), "")
  )

  titles <- c(
    inside = "Filtered tables and tables between them, each from the original tables:",
    outside = "Other tables, each from its neighbor towards the filtered tables:"
  )
  for (phase in intersect(names(titles), x$phase)) {
    cat_line()
    cat_line(titles[[phase]])
    cat_line(steps[x$phase == phase])
  }

  invisible(x)
}

#' @rdname deprecated
#' @export
dm_apply_filters_to_tbl <- function(dm, table) {
  check_not_zoomed(dm)

  filters <- dm_get_filters_impl(dm)
  if (nrow(filters) == 0) {
    deprecate_warn(
      "1.0.0",
      "dm_apply_filters_to_tbl()",
      details = "Access tables directly after `dm_filter()`."
    )
  }

  dm_apply_filters_to_tbl_impl(dm, {{ table }})
}

dm_apply_filters_to_tbl_impl <- function(dm, table) {
  table_name <- dm_tbl_name(dm, {{ table }})
  dm_get_filtered_table(dm, table_name)
}

# calculates the necessary semi-joins from all tables that were filtered to the requested table
#' @autoglobal
dm_get_filtered_table <- function(dm, from) {
  filters <- dm_get_filters_impl(dm)
  # Shortcut for speed, not really necessary
  if (nrow(filters) == 0) {
    return(dm_get_tables(dm)[[from]])
  }

  fc <- get_all_filtered_connected(dm, from)

  fc_children <-
    fc %>%
    filter(node != parent) %>%
    select(-distance) %>%
    nest(semi_join = -parent) %>%
    rename(table = parent)

  recipe <-
    fc %>%
    select(table = node) %>%
    left_join(fc_children, by = "table")

  list_of_tables <- dm_get_tables(dm)

  for (i in seq_len(nrow(recipe))) {
    table_name <- recipe$table[i]
    table <- list_of_tables[[table_name]]

    semi_joins <- recipe$semi_join[[i]]
    if (!is_null(semi_joins)) {
      semi_joins <- pull(semi_joins)
      semi_joins_tbls <- list_of_tables[semi_joins]
      table <-
        reduce2(
          semi_joins_tbls,
          semi_joins,
          ~ semi_join(..1, ..2, by = get_by(dm, table_name, ..3)),
          .init = table
        )
    }
    list_of_tables[[table_name]] <- table
  }
  list_of_tables[[from]]
}


#' Get filter expressions
#'
#' `dm_get_filters()` returns the filter expressions that have been applied to a `dm` object.
#' These filter expressions are not intended for evaluation, only for information.
#'
#' @section Life cycle:
#' This function is marked "questioning" because it seems wrong
#' to tightly couple filtering with the data model.
#' On the one hand, an overview of active filters is useful
#' when specifying the base data set for an analysis in terms of column selections
#' and row filters.
#' However, these filter condition should be only of informative nature
#' and never affect the results of other operations.
#' We are working on formalizing the semantics of the underlying operations in order to present them in a cleaner interface.
#'
#' Use [dm_zoom_to()] and [dplyr::filter()] to filter rows without registering the filter.
#'
#' @seealso [dm_filter()], [dm_apply_filters()]
#'
#' @return A tibble with the following columns:
#'   \describe{
#'     \item{`table`}{table that was filtered,}
#'     \item{`filter`}{the filter expression,}
#'     \item{`zoomed`}{logical, does the filter condition relate to the zoomed table.}
#'   }
#'
#' @examplesIf rlang::is_installed(c("nycflights13", "dbplyr"))
#' dm_nycflights13() %>%
#'   dm_get_filters()
#' @noRd
NULL

#' @rdname deprecated
#' @export
dm_get_filters <- function(dm) {
  check_not_zoomed(dm)

  filters <- dm_get_filters_impl(dm)
  if (nrow(filters) == 0) {
    deprecate_warn(
      "1.0.0",
      "dm_get_filters()",
      details = "Filter conditions are no longer stored with the dm object."
    )
  }
  filters
}

#' @autoglobal
dm_get_filters_impl <- function(dm) {
  filter_df <-
    dm_get_def(dm) %>%
    select(table, filters) %>%
    unnest_list_of_df("filters")

  # FIXME: Should work better with dplyr 0.9.0
  # if (!("filter_expr" %in% names(filter_df))) {
  #   filter_df$filter_expr <- list()
  # }

  filter_df %>%
    rename(filter = filter_expr) %>%
    mutate(filter = unname(filter))
}

get_all_filtered_connected <- function(dm, table) {
  filtered_tables <- unique(dm_get_filters_impl(dm)$table)
  graph <- create_graph_from_dm(dm)

  # Computation of distances and shortest paths uses the same algorithm
  # internally, but s.p. doesn't return distances and distances don't return the predecessor.
  distances <- graph_distances(graph, table)[1, ]
  finite_distances <- distances[is.finite(distances)]

  # Using only nodes with finite distances (=in the same connected component) as target.
  # This avoids a warning.
  target_tables <- names(finite_distances)

  if (is_empty(intersect(target_tables, filtered_tables))) {
    return(new_filtered_edges(table))
  }

  # use only subgraph to
  # 1. speed things up
  # 2. make it possible to easily test for a cycle (cycle if: N(E) >= N(V))
  graph <- graph_induced_subgraph(graph, target_tables)
  if (length(graph_edges(graph)) >= length(graph_vertices(graph))) {
    abort_no_cycles(graph)
  }
  paths <- graph_shortest_paths(graph, table, target_tables, predecessors = TRUE)

  # All edges with finite distance as tidy data frame
  all_edges <-
    new_filtered_edges(
      node = names(graph_vertices(graph)),
      parent = names(paths$predecessors),
      # all of `graph`, `paths` and `finite_distances` are based on the same subset of tables,
      # hence the resulting tibble is correct
      distance = finite_distances
    )

  # igraph >= 2.0.0:
  all_edges$parent[is.na(all_edges$parent)] <- all_edges$node[is.na(all_edges$parent)]
  stopifnot(!anyNA(all_edges$parent))

  # Edges of interest, will be grown until source node `table` is reachable from all nodes
  edges <-
    all_edges %>%
    filter(node %in% !!c(filtered_tables, table))

  # Recursive join
  repeat {
    missing <- setdiff(edges$parent, edges$node)
    if (is_empty(missing)) {
      break
    }

    edges <- bind_rows(edges, filter(all_edges, node %in% !!missing))
  }

  # Keeping the sentinel row (node == parent) to simplify further processing
  # and testing
  edges %>%
    arrange(-distance)
}

new_filtered_edges <- function(node, parent = node, distance = 0) {
  tibble(node, parent, distance)
}

check_no_filter <- function(dm) {
  def <-
    dm_get_def(dm)

  if (detect_index(def$filters, ~ vec_size(.) > 0) == 0) {
    return()
  }

  fun_name <- as_string(sys.call(-1)[[1]])
  abort_only_possible_wo_filters(fun_name)
}
