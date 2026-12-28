test_that("API", {
  expect_identical(
    color_quos_to_display(
      flights = "blue",
      airlines = ,
      airports = "orange",
      planes = "green_nb"
    ),
    set_names(
      c("flights", "airlines", "airports", "planes"),
      c("blue", "orange", "orange", "green_nb")
    )
  )
})

test_that("`dm_set_colors()` works", {
  expect_snapshot({
    dm_nycflights_small() %>%
      dm_set_colors(
        blue = starts_with("air"),
        green = contains("h")
      ) %>%
      dm_get_colors()
  })

  skip_if_not_installed("testthat", "3.1.1")

  colset <- c(blue = "flights", green = "airports")

  # test splicing
  expect_snapshot(
    variant = if (packageVersion("testthat") > "3.1.0") "testthat-new" else "testthat-legacy",
    {
      dm_nycflights_small() %>%
        dm_set_colors(!!!colset) %>%
        dm_get_colors()
    }
  )
})

test_that("`dm_set_colors()` errors if old syntax used", {
  expect_dm_error(
    dm_set_colors(
      dm_nycflights_small(),
      airports = ,
      airlines = "blue",
      flights = ,
      weather = "green"
    ),
    class = "wrong_syntax_set_cols"
  )
})

test_that("`dm_set_colors()` errors with unnamed args", {
  expect_dm_error(
    dm_set_colors(
      dm_nycflights_small(),
      airports
    ),
    class = "only_named_args"
  )
})

test_that("last", {
  expect_dm_error(
    color_quos_to_display(
      flights = "blue",
      airlines =
    ),
    class = "last_col_missing"
  )
})

test_that("bad color", {
  skip_if_not(getRversion() >= "3.5")

  expect_dm_error(
    dm_set_colors(
      dm_nycflights_small(),
      "zzz-bogus" = flights
    ),
    class = "cols_not_avail"
  )
})

test_that("getter", {
  expect_equal(
    dm_get_colors(dm_nycflights13()),
    c(
      "#ED7D31FF" = "airlines",
      "#ED7D31FF" = "airports",
      "#5B9BD5FF" = "flights",
      "#ED7D31FF" = "planes",
      "#70AD47FF" = "weather"
    )
  )
})

test_that("get available colors", {
  expect_length(
    dm_get_available_colors(),
    length(colors()) + 1
  )
})

test_that("helpers", {
  expect_snapshot({
    dm_get_all_columns(dm_for_filter())
  })

  expect_snapshot({
    dm_get_all_column_types(dm_for_filter())
  })
})

test_that("output", {
  skip_if_not_installed("testthat", "3.1.1")

  # 444: types
  expect_snapshot_diagram(
    dm_nycflights13() %>%
      dm_draw(column_types = TRUE),
    "nycflight-dm-types.svg"
  )

  expect_snapshot_diagram(
    dm_nycflights13(cycle = TRUE) %>%
      dm_zoom_to(planes) %>%
      # Multi-fk (#37)
      dm_insert_zoomed("planes_copy") %>%
      # Loose table
      dm(loose = tibble(a = 1)) %>%
      # Non-default fk (#402)
      dm(agency = tibble(airline_name = character())) %>%
      dm_add_fk(agency, airline_name, airlines, name) %>%
      dm_draw(),
    "nycflight-dm.svg"
  )

  # empty table corner cases
  expect_snapshot_diagram(
    dm(a = tibble()) %>%
      dm_draw(),
    "single-empty-table-dm.svg"
  )

  expect_snapshot_diagram(
    dm(x = tibble(a = 1), y = tibble(b = 1), a = tibble()) %>%
      dm_draw(view_type = "all"),
    "empty-table-in-dm.svg"
  )
})

test_that("table_description works", {
  expect_error(dm_set_table_description(dm_nycflights_small(), "flight" = "Flüge"))
  expect_snapshot_diagram(
    dm_nycflights_small() %>%
      dm_set_table_description("high in the sky\nflying from NY" = flights) %>%
      dm_draw(),
    "table-desc-1-dm.svg"
  )

  expect_snapshot_diagram(
    dm_nycflights_small() %>%
      dm_set_table_description("high in the sky\nflying from NY" = flights) %>%
      dm_draw(backend_opts = list(font_size = list(table_description = 6L))),
    "table-desc-2-dm.svg"
  )

  expect_snapshot_diagram(
    dm_nycflights_small() %>%
      dm_set_table_description("high in the sky\nflying from NY" = flights) %>%
      dm_draw(
        backend_opts = list(font_size = c(table_description = 6L, header = 19L, column = 14L))
      ),
    "table-desc-3-dm.svg"
  )

  expect_snapshot_diagram(
    dm_nycflights13(table_description = TRUE) %>%
      dm_draw(
        backend_opts = list(font_size = c(table_description = 6L, header = 19L, column = 14L))
      ),
    "table-desc-4-dm.svg"
  )
})

test_that("UK support works", {
  expect_snapshot_diagram(
    dm_nycflights_small() %>%
      dm_add_uk(weather, time_hour) %>%
      dm_set_table_description("high in the sky\nflying from NY" = flights) %>%
      dm_draw(view_type = "all"),
    "table-uk-1-dm.svg"
  )

  expect_snapshot_diagram(
    dm_nycflights_small() %>%
      dm_add_fk(flights, time_hour, weather, time_hour) %>%
      dm_set_table_description("Wetter\npogoda" = weather) %>%
      dm_draw(),
    "table-uk-2-dm.svg"
  )
})

test_that("DiagrammeR-specific options are soft-deprecated", {
  skip_if_not_installed("DiagrammeR")

  expect_snapshot({
    dm_nycflights13() |>
      dm_draw(graph_attrs = "rankdir=LR") |>
      invisible()
  })

  expect_snapshot({
    dm_nycflights13() |>
      dm_draw(font_size = 14L) |>
      invisible()
  })
})

test_that("unsupported backend_opts fail with clear error", {
  expect_snapshot(
    dm_nycflights13() |> dm_draw(backend_opts = list(columnArrows = TRUE)),
    error = TRUE
  )

  expect_snapshot(
    dm_nycflights13() |> dm_draw(backend_opts = list(foo = 1, bar = 2)),
    error = TRUE
  )
})

test_that("column_arrow backend option works", {
  skip_if_not_installed("DiagrammeR")

  expect_snapshot({
    dm_nycflights13() |>
      dm_draw(columnArrows = FALSE) |>
      invisible()
  })

  # Directly using column_arrow in backend_opts should work without warning
  expect_no_warning(
    dm_nycflights13() |>
      dm_draw(backend_opts = list(column_arrow = FALSE)) |>
      invisible()
  )
})

test_that("`dm_draw()` output renders in a browser (#824)", {
  skip_on_cran()
  skip_if_not_installed("chromote", "0.6.0")
  skip_if_not_installed("DiagrammeR")
  skip_if_not_installed("htmlwidgets")

  chrome <- suppressMessages(chromote::find_chrome())
  skip_if(is.null(chrome) || !file.exists(chrome), "Chrome not found")

  path <- file.path(withr::local_tempdir(), "dm.html")
  dm_nycflights13() %>%
    dm_draw() %>%
    htmlwidgets::saveWidget(path, selfcontained = FALSE)
  url <- paste0("file:///", sub("^/", "", normalizePath(path, winslash = "/")))

  # A browser that cannot start must fail on CI, or the test could stop running unnoticed.
  # Elsewhere, give up early: chromote waits for each of ten ports in turn.
  on_ci <- Sys.getenv("CI") != ""
  if (!on_ci) {
    withr::local_options(chromote.timeout.connect = 5)
  }
  # Google Chrome downloads components in the background and leaves them in `TMPDIR`,
  # where `R CMD check` looks for leftover files.
  # Turn that off, and use the directory that R removes when it exits.
  withr::local_envvar(TMPDIR = tempdir())
  chrome_args <- c(
    chromote::get_chrome_args(),
    "--disable-background-networking",
    "--disable-component-update",
    "--no-first-run"
  )
  browser <- tryCatch(
    chromote::Chromote$new(browser = chromote::Chrome$new(args = chrome_args)),
    error = function(e) {
      if (on_ci) {
        stop(e)
      }
      skip(paste0("Chrome found but cannot start: ", conditionMessage(e)))
    }
  )
  withr::defer(browser$close())
  page <- browser$new_session()
  page$go_to(url, timeout_ = 60)

  # `DiagrammeRsvg::export_svg()` calls Graphviz directly.
  # Only a browser also runs the JavaScript binding of the widget,
  # which replaces the diagram with an error message if the layout fails.
  # The deadline in JavaScript is shorter than `timeout_` below,
  # so that a missing diagram fails the expectations instead of timing out.
  js <- "new Promise(resolve => {
    const texts = selector => Array.from(document.querySelectorAll(selector), el => el.textContent);
    const deadline = Date.now() + 10000;
    const poll = () => {
      const widget = document.querySelector('.grViz');
      if ((widget && widget.childElementCount > 0) || Date.now() > deadline) {
        resolve({
          errors: texts('.grViz > pre'),
          nodes: texts('.grViz > svg g.node > title'),
          edges: texts('.grViz > svg g.edge > title')
        });
      } else {
        setTimeout(poll, 50);
      }
    };
    poll();
  })"
  response <- page$Runtime$evaluate(
    js,
    awaitPromise = TRUE,
    returnByValue = TRUE,
    timeout_ = 60
  )
  rendered <- response$result$value

  sorted <- function(x) sort(as.character(unlist(x)))
  expect_equal(sorted(rendered$errors), character())
  expect_equal(
    sorted(rendered$nodes),
    c("airlines", "airports", "flights", "planes", "weather")
  )
  # Edge titles look like `flights:carrier->airlines:carrier`, drop the columns.
  expect_equal(
    sorted(gsub(":[^>]*(?=->|$)", "", rendered$edges, perl = TRUE)),
    c("flights->airlines", "flights->airports", "flights->planes", "flights->weather")
  )
})
