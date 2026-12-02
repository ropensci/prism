test_that("prism_download_uris() forwards per-URI options and returns downloads", {
  calls <- list()

  local_mocked_bindings(
    prism_webservice = function(uri, keepZip, returnName, normals, overwrite) {
      calls[[length(calls) + 1L]] <<- list(
        uri = uri,
        keepZip = keepZip,
        returnName = returnName,
        normals = normals,
        overwrite = overwrite
      )

      if (identical(uri, "skip")) {
        return(NULL)
      }

      paste0(uri, "-pd")
    }
  )

  result <- prism_download_uris(
    c("first", "skip", "third"),
    keepZip = TRUE,
    overwrite = TRUE,
    normals = c(FALSE, TRUE, FALSE)
  )

  expect_identical(result, c("first-pd", "third-pd"))
  expect_identical(
    lapply(calls, `[[`, "uri"),
    list("first", "skip", "third")
  )
  expect_identical(
    lapply(calls, `[[`, "normals"),
    list(FALSE, TRUE, FALSE)
  )
  expect_true(all(vapply(calls, `[[`, logical(1), "keepZip")))
  expect_true(all(vapply(calls, `[[`, logical(1), "returnName")))
  expect_true(all(vapply(calls, `[[`, logical(1), "overwrite")))
})

test_that("prism_download_uris() handles no URIs", {
  local_mocked_bindings(
    prism_webservice = function(...) {
      fail("prism_webservice() should not be called for an empty URI vector")
    }
  )

  expect_identical(
    prism_download_uris(character(), keepZip = FALSE, overwrite = FALSE),
    character()
  )
})
