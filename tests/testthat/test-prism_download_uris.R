test_that("prism_download_uris() forwards per-URI options and returns downloads", {
  calls <- list()
  events <- character()

  local_mocked_bindings(
    prism_head_uris = function(uris, progress = NULL) {
      events <<- c(events, "head")
      if (!is.null(progress)) {
        for (i in seq_along(uris)) {
          progress(i)
        }
      }

      lapply(seq_along(uris), function(i) {
        filename <- c("header_1.zip", "header_3.zip", "header_1.zip")[[i]]
        list(
          status_code = 200L,
          headers = list(
            "content-disposition" = paste0(
              'attachment; filename="', filename, '"'
            )
          )
        )
      })
    },
    prism_not_downloaded = function(zipfiles, lgl = FALSE) {
      expect_true(lgl)
      if (length(zipfiles) > 1L) {
        events <<- c(events, "check-files")
        expect_identical(
          zipfiles,
          c(
            "header_1.zip", "normal.zip", "header_3.zip", "header_1.zip"
          )
        )
        return(c(TRUE, FALSE, TRUE, TRUE))
      }

      events <<- c(events, "verify-duplicate")
      expect_identical(zipfiles, "header_1.zip")
      FALSE
    },
    prism_webservice = function(uri, keepZip, returnName, normals, overwrite,
                                preflight, file_exists) {
      events <<- c(events, paste0("download:", uri))
      calls[[length(calls) + 1L]] <<- list(
        uri = uri,
        keepZip = keepZip,
        returnName = returnName,
        normals = normals,
        overwrite = overwrite,
        preflight = preflight,
        file_exists = file_exists
      )

      if (file_exists) {
        return(NULL)
      }

      stringr::str_remove(preflight$filename, "\\.zip$")
    }
  )

  result <- prism_download_uris(
    c("first", "https://example.test/normal.zip", "third", "duplicate"),
    keepZip = TRUE,
    overwrite = FALSE,
    normals = c(FALSE, TRUE, FALSE, FALSE),
    expected_pd = c("header_1", "normal", "header_3", "header_1")
  )

  expect_identical(result, c("header_1", "header_3"))
  expect_identical(
    events,
    c(
      "check-files",
      "head",
      "download:first",
      "verify-duplicate",
      "download:third"
    )
  )
  expect_identical(
    lapply(calls, `[[`, "uri"),
    list("first", "third")
  )
  expect_identical(
    lapply(calls, `[[`, "normals"),
    list(FALSE, FALSE)
  )
  expect_identical(
    lapply(calls, `[[`, "file_exists"),
    list(FALSE, FALSE)
  )
  expect_identical(
    lapply(calls, function(call) call$preflight$filename),
    list("header_1.zip", "header_3.zip")
  )
  expect_true(all(vapply(calls, `[[`, logical(1), "keepZip")))
  expect_true(all(vapply(calls, `[[`, logical(1), "returnName")))
  expect_false(any(vapply(calls, `[[`, logical(1), "overwrite")))
})

test_that("prism_download_uris() handles no URIs", {
  local_mocked_bindings(
    prism_head_uris = function(...) {
      fail("prism_head_uris() should not be called for an empty URI vector")
    },
    prism_not_downloaded = function(...) {
      fail("prism_not_downloaded() should not be called for an empty URI vector")
    },
    prism_webservice = function(...) {
      fail("prism_webservice() should not be called for an empty URI vector")
    }
  )

  expect_identical(
    prism_download_uris(
      character(),
      keepZip = FALSE,
      overwrite = FALSE,
      expected_pd = character()
    ),
    character()
  )
})

test_that("prism_download_uris() skips the archive check when overwriting", {
  calls <- list()

  local_mocked_bindings(
    prism_head_uris = function(uris, progress = NULL) {
      lapply(seq_along(uris), function(i) {
        list(
          status_code = 200L,
          headers = list(
            "content-disposition" = paste0(
              'attachment; filename="file_', i, '.zip"'
            )
          )
        )
      })
    },
    prism_not_downloaded = function(...) {
      fail("The archive should not be checked when overwrite is TRUE")
    },
    prism_webservice = function(uri, keepZip, returnName, normals, overwrite,
                                preflight, file_exists) {
      calls[[length(calls) + 1L]] <<- list(
        overwrite = overwrite,
        file_exists = file_exists
      )
      stringr::str_remove(preflight$filename, "\\.zip$")
    }
  )

  result <- prism_download_uris(
    c("first", "second"),
    keepZip = FALSE,
    overwrite = TRUE,
    expected_pd = c("file_1", "file_2")
  )

  expect_identical(result, c("file_1", "file_2"))
  expect_true(all(vapply(calls, `[[`, logical(1), "overwrite")))
  expect_false(any(vapply(calls, `[[`, logical(1), "file_exists")))
})

test_that("prism_download_uris() HEAD-checks only uncached archive IDs", {
  head_uris <- character()
  downloaded_uris <- character()

  local_mocked_bindings(
    prism_not_downloaded = function(zipfiles, lgl = FALSE) {
      expect_true(lgl)
      expect_identical(zipfiles, c("cached.zip", "missing.zip"))
      c(FALSE, TRUE)
    },
    prism_head_uris = function(uris, progress = NULL) {
      head_uris <<- uris
      if (!is.null(progress)) {
        progress(length(uris))
      }
      list(list(
        status_code = 200L,
        headers = list(
          "content-disposition" = 'attachment; filename="missing.zip"'
        )
      ))
    },
    prism_webservice = function(uri, keepZip, returnName, normals, overwrite,
                                preflight, file_exists) {
      downloaded_uris <<- c(downloaded_uris, uri)
      expect_false(file_exists)
      stringr::str_remove(preflight$filename, "\\.zip$")
    }
  )

  result <- prism_download_uris(
    c("cached-uri", "missing-uri"),
    keepZip = FALSE,
    overwrite = FALSE,
    expected_pd = c("cached", "missing")
  )

  expect_identical(head_uris, "missing-uri")
  expect_identical(downloaded_uris, "missing-uri")
  expect_identical(result, "missing")
})

test_that("prism_expected_pd() forms regular and normals archive IDs", {
  expect_identical(
    prism_expected_pd(c("2020", "2021"), "ppt", "4km"),
    c("prism_ppt_us_25m_2020", "prism_ppt_us_25m_2021")
  )
  expect_identical(
    prism_expected_pd(c("202001", "202002"), "tmean", "800m"),
    c("prism_tmean_us_30s_202001", "prism_tmean_us_30s_202002")
  )
  expect_identical(
    prism_expected_pd("20200101", "tmin", "4km"),
    "prism_tmin_us_25m_20200101"
  )
  expect_identical(
    prism_expected_pd(c("01", "0101", "14"), "ppt", "800m", normals = TRUE),
    c(
      "prism_ppt_us_30s_202001_avg_30y",
      "prism_ppt_us_30s_20200101_avg_30y",
      "prism_ppt_us_30s_2020_avg_30y"
    )
  )
})
