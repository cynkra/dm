# This file is part of .Rbuildignore
local({
  if (file.exists("../../man")) {
    names <- c("cynkra-72.png", "energie-72.png")
    sources <- file.path("../../man/figures", names)
    target_path <- "../../pkgdown/assets/reference/figures"
    targets <- file.path(target_path, names)

    info <- file.info(c(sources, targets))
    need_copy <- info$mtime[1:2] > info$mtime[3:4]
    need_copy[is.na(need_copy)] <- TRUE
    # need_copy <- c(TRUE, TRUE)
    if (any(need_copy)) {
      message("Copying pkgdown assets")
      stopifnot(file.copy(sources[need_copy], target_path, overwrite = TRUE))
    }
  }

  # Backend files in the new layout, `test-backend-<name>.R`, share blocks through a template.
  # A region between `# BEGIN generated: <region>` and `# END generated: <region>` in a backend file
  # is replaced by the region of that name in the template, with `<name>` for the placeholder.
  # The direction is fixed, so an edit inside a region of a backend file is overwritten,
  # and everything outside the regions belongs to the backend file.
  #
  # The placeholder is `.BACKEND.`, dots included, which no ordinary word contains.
  # It is replaced only as a whole token: on its own, or joined to a name by an underscore,
  # as in `test_con_.BACKEND.()`, but not next to a letter, a digit or another dot.
  # The dots keep such a name valid R, so that air can format the template.
  # The placeholder is at least as long as every backend name,
  # so a line that fits the line width in the template also fits it in each backend file.
  placeholder <- "(?<![.[:alnum:]])[.]BACKEND[.](?![.[:alnum:]])"

  find_regions <- function(lines, path) {
    begin <- grep("^# BEGIN generated: ", lines)
    end <- grep("^# END generated: ", lines)
    names <- sub("^# BEGIN generated: ", "", lines[begin])
    if (
      length(begin) != length(end) ||
        any(begin > end) ||
        !identical(names, sub("^# END generated: ", "", lines[end])) ||
        anyDuplicated(names)
    ) {
      abort(paste0("Unmatched or repeated `# BEGIN generated: ` markers in ", path))
    }
    data.frame(name = names, begin = begin, end = end)
  }

  template_path <- "backend-template.R"
  if (file.exists(template_path)) {
    template <- brio::read_lines(template_path)
    template_regions <- find_regions(template, template_path)

    for (path in dir(pattern = "^test-backend-.*[.]R$")) {
      backend <- sub("^test-backend-(.*)[.]R$", "\\1", path)
      old <- brio::read_lines(path)
      new <- old
      regions <- find_regions(old, path)

      # A backend file without the markers would otherwise never be synced, and nobody would notice.
      missing <- setdiff(template_regions$name, regions$name)
      if (length(missing) > 0) {
        abort(paste0(
          path,
          " lacks the markers `# BEGIN generated: <region>` and `# END generated: <region>` for ",
          paste0("`", missing, "`", collapse = ", "),
          ", which every backend file takes from ",
          template_path
        ))
      }

      # Bottom up, so that the line numbers of the regions above stay valid.
      for (i in rev(seq_len(nrow(regions)))) {
        j <- match(regions$name[[i]], template_regions$name)
        if (is.na(j)) {
          abort(paste0("Region `", regions$name[[i]], "` in ", path, " is not in ", template_path))
        }
        body <- template[seq2(template_regions$begin[[j]] + 1, template_regions$end[[j]] - 1)]
        new <- c(
          new[seq_len(regions$begin[[i]])],
          gsub(placeholder, backend, body, perl = TRUE),
          new[seq2(regions$end[[i]], length(new))]
        )
      }

      if (!identical(old, new)) {
        message("Updating generated regions in ", path)
        brio::write_lines(new, path)
      }
    }
  }

  # The backends that are not yet converted to the new layout share one file,
  # kept identical up to the name by letting the copy that was edited win.
  sources <- c(
    "maria",
    "mssql",
    "sqlite",
    NULL
  )

  # paste0("DM_TEST_FILTER='", paste(sources, collapse = "|"), "' make test") |> clipr::write_clip()

  test_files <- set_names(paste0("test-", sources, ".R"), sources)
  in_contents <- imap_chr(
    test_files,
    ~ {
      if (file.exists(.x)) {
        text <- brio::read_file(.x)
        gsub(paste0('"', .y, '"'), '"db-source"', text)
      } else {
        ""
      }
    }
  )

  table <- sort(table(in_contents[in_contents != ""]))
  stopifnot(length(table) <= 2)
  winner <- names(table)[1]

  out_contents <- iwalk(
    test_files,
    ~ {
      text <- gsub('"db-source"', paste0('"', .y, '"'), winner)
      brio::write_file(text, .x)
    }
  )
})
