#' Download PRISM via web service
#' 
#' This is the workhorse function that accesses the web service to download 
#' files. It is called by the get_prism_*() functions. 
#' 
#' @param uri a valid PRISM web service URI
#' 
#' @param keepZip TRUE or FALSE, keep zip files once they have been unzipped
#' 
#' @param returnName TRUE or FALSE, if TRUE the name of the file that was 
#'   downloaded is returned
#'   
#' @param pre81_months Numeric vector of months that will be downloaded, if 
#'   downloading data before 1981. This is so that the existence of the data can
#'   be correctly checked, as the file includes all monthly data for a given 
#'   year.
#'   
#' @param normals Logical; `TRUE` for 30-year normals downloads.
#' 
#' @examples 
#' \dontrun{
#' # Get the January 2001 mean temperature
#' prism_webservice(
#'   "http://services.nacse.org/prism/data/public/4km/tmean/200001", 
#'   keepZip = FALSE
#' )
#' }
#' @noRd

prism_webservice <- function(uri, keepZip = FALSE, returnName = FALSE,
                             normals = FALSE, overwrite = FALSE,
                             preflight = NULL, file_exists = NULL)
{
  if (is.null(preflight)) {
    x <- httr::HEAD(uri)
    fn <- prism_filename_from_head(uri, x, normals)
  } else {
    fn <- preflight$filename
  }
  
  if (is.null(fn)) {
    return(NULL)
  }
  
  if (is.null(file_exists)) {
    file_exists <- length(prism_not_downloaded(fn)) == 0L
  }

  if (file_exists && !overwrite) {
    message("\n", fn, " already exists. Skipping downloading.")
    return(NULL)
  } else {
  
    outFile <- file.path(prism_get_dl_dir(), fn)
    
    tryNumber <- 1
    downloaded <- FALSE
    
    while(tryNumber < 11 & !downloaded){
      downloaded <- TRUE
      tmp <- tryCatch(
        utils::download.file(
          url = uri, 
          destfile = outFile, 
          mode = "wb", 
          quiet = TRUE
        ), 
        error = function(e) FALSE)
      
      if (isFALSE(tmp)) {
        downloaded <- FALSE
      }
      
      tryNumber <- tryNumber + 1
    }
  
    if (!downloaded) {
      warning(paste0("Downloading failed"))
    } else {
      
      # check and make sure the download file is actually a zip file. If it 
      # is not a zip file, then likely an error b/c of too many attempts to 
      # download the same file
      is_zip <- check_zip_file(outFile)
      if (!is.logical(is_zip)) {
        # is_zip is an error message
        warning(is_zip)
        # convert the file to .txt (store error message)
        new_file <- stringr::str_replace(outFile, ".zip", ".txt")
        file.rename(outFile, new_file)
        return(NULL)
      }
      
      ofolder <- strsplit(outFile, ".zip")[[1]]
      suppressWarnings(
        utils::unzip(outFile, exdir = ofolder)
      )
      
      # make sure unzipped folder is not empty
      check_unzipped_folder(ofolder, uri)
      
      if (!keepZip) {
        file.remove(outFile)
      }
    }
  }
  
  if (returnName) {
    return(stringr::str_remove(fn, ".zip"))
  }
}

prism_head_uris <- function(uris, progress = NULL) {
  if (length(uris) == 0L) {
    return(list())
  }

  pool <- curl::new_pool(total_con = 6L, host_con = 6L)
  responses <- vector("list", length(uris))
  errors <- vector("list", length(uris))
  completed <- 0L

  finish_request <- function(index, response = NULL, error = NULL) {
    if (is.null(error)) {
      responses[[index]] <<- list(
        status_code = response$status_code,
        headers = curl::parse_headers_list(response$headers)
      )
    } else {
      errors[[index]] <<- error
    }

    completed <<- completed + 1L
    if (!is.null(progress)) {
      progress(completed)
    }
  }

  for (i in seq_along(uris)) {
    handle <- curl::new_handle(
      url = uris[[i]],
      nobody = TRUE,
      followlocation = TRUE
    )

    done <- local({
      index <- i
      function(response) {
        finish_request(index, response = response)
      }
    })
    fail <- local({
      index <- i
      function(error) {
        finish_request(index, error = error)
      }
    })

    curl::multi_add(handle, done = done, fail = fail, pool = pool)
  }

  curl::multi_run(pool = pool)

  if (completed != length(uris)) {
    stop("HEAD request batch did not complete for all URLs.", call. = FALSE)
  }

  failed <- which(!vapply(errors, is.null, logical(1)))
  if (length(failed) > 0L) {
    i <- failed[[1]]
    stop(
      "HEAD request failed for:\n",
      uris[[i]],
      "\n",
      errors[[i]],
      call. = FALSE
    )
  }

  responses
}

prism_filename_from_head <- function(uri, response, normals = FALSE) {
  status <- check_status(response, uri)
  if (!isTRUE(status)) {
    warning(status)
    return(NULL)
  }

  if (normals) {
    fn <- basename(uri)
  } else {
    fn <- response$headers[["content-disposition"]]
    fn <- regmatches(fn, regexpr('\\"[a-zA-Z0-9_\\.]+', fn))
    fn <- substr(fn, 2, nchar(fn))
  }

  if (length(fn) == 0 || is.na(fn) || !nzchar(fn)) {
    resp <- httr::GET(uri)
    content_type <- httr::http_type(resp)

    if (identical(content_type, "text/html")) {
      body_text <- httr::content(resp, as = "text", encoding = "UTF-8")
      warning(
        "PRISM web service returned an error page instead of a file for:\n",
        uri,
        "\nServer response: ",
        trimws(body_text),
        "\nYou can try this url in a web browser to see if it works.",
        "\nAnd if you feel like it's an issue with the package, please file a bug:",
        "\nhttps://github.com/ropensci/prism/issues",
        call. = FALSE
      )
      return(NULL)
    }

    warning(
      "Could not determine the downloaded filename from the PRISM web ",
      "service response for:\n",
      uri,
      "\n(Content-Disposition header was missing or unparseable.)",
      call. = FALSE
    )
    return(NULL)
  }

  fn
}

prism_download_uris <- function(uris, keepZip, overwrite, normals = FALSE,
                                expected_pd = NULL) {
  if (!is.logical(normals) ||
      !(length(normals) == 1L || length(normals) == length(uris))) {
    stop(
      "`normals` must be a logical value or have one value per URI.",
      call. = FALSE
    )
  }

  if (length(normals) == 1L) {
    normals <- rep(normals, length(uris))
  }

  n_uris <- length(uris)
  if (!is.character(expected_pd) || length(expected_pd) != n_uris ||
      anyNA(expected_pd) || any(!nzchar(expected_pd))) {
    stop(
      "`expected_pd` must contain one non-empty archive ID per URI.",
      call. = FALSE
    )
  }

  progress_max <- max(2L * n_uris, 1L)
  download_pb <- utils::txtProgressBar(
    min = 0,
    max = progress_max,
    style = 3
  )
  progress_open <- TRUE
  on.exit({
    if (progress_open) {
      close(download_pb)
    }
  }, add = TRUE)

  pd <- character(length(uris))
  skipped_pd <- character()

  if (n_uris == 0L) {
    utils::setTxtProgressBar(download_pb, progress_max)
  } else {
    preflights <- vector("list", n_uris)
    expected_zipfiles <- paste0(expected_pd, ".zip")
    file_exists <- rep(FALSE, n_uris)
    if (!overwrite) {
      needs_head <- prism_not_downloaded(expected_zipfiles, lgl = TRUE)
      file_exists <- !needs_head
    } else {
      needs_head <- rep(TRUE, n_uris)
    }

    n_cached <- sum(file_exists)
    utils::setTxtProgressBar(download_pb, n_cached)
    head_indices <- which(needs_head)
    head_responses <- prism_head_uris(
      uris[head_indices],
      progress = function(completed) {
        utils::setTxtProgressBar(download_pb, n_cached + completed)
      }
    )

    for (j in seq_along(head_indices)) {
      i <- head_indices[[j]]
      preflights[[i]] <- list(
        filename = prism_filename_from_head(
          uris[[i]],
          head_responses[[j]],
          normals[[i]]
        )
      )
    }

    has_filename <- !vapply(
      preflights,
      function(preflight) is.null(preflight$filename),
      logical(1)
    )
    filenames <- vapply(
      preflights,
      function(preflight) {
        if (is.null(preflight$filename)) NA_character_ else preflight$filename
      },
      character(1)
    )
    duplicate_filenames <- duplicated(filenames) |
      duplicated(filenames, fromLast = TRUE)

    mismatched_filenames <- which(
      has_filename & filenames != expected_zipfiles
    )
    if (!overwrite && length(mismatched_filenames) > 0L) {
      needs_download <- prism_not_downloaded(
        filenames[mismatched_filenames],
        lgl = TRUE
      )
      file_exists[mismatched_filenames] <- !needs_download
    }

    downloaded_filenames <- character()
    for (i in seq_along(uris)) {
      fn <- preflights[[i]]$filename
      already_downloaded <- !overwrite &&
        has_filename[[i]] &&
        fn %in% downloaded_filenames
      if (file_exists[[i]] || already_downloaded) {
        skipped_pd <- c(skipped_pd, expected_pd[[i]])
        utils::setTxtProgressBar(download_pb, n_uris + i)
        next
      }

      tmp_pd <- prism_webservice(
        uri = uris[[i]],
        keepZip = keepZip,
        returnName = TRUE,
        normals = normals[[i]],
        overwrite = overwrite,
        preflight = preflights[[i]],
        file_exists = FALSE
      )

      if (!is.null(tmp_pd)) {
        pd[[i]] <- tmp_pd
        if (!overwrite && duplicate_filenames[[i]] &&
            !prism_not_downloaded(fn, lgl = TRUE)) {
          downloaded_filenames <- c(downloaded_filenames, fn)
        }
      }

      utils::setTxtProgressBar(download_pb, n_uris + i)
    }
  }

  close(download_pb)
  progress_open <- FALSE
  if (length(skipped_pd) > 0L) {
    message(
      "\n",
      paste0(
        skipped_pd,
        " already exists. Skipping downloading.",
        collapse = "\n"
      )
    )
  }

  invisible(pd[nzchar(pd)])
}

check_status <- function(x, uri) {
  if (x$status_code == as.integer(200)) {
    # status 200 is request has succeeded
    return(TRUE)
  } else {
    # otherwise - tell user about status
    y <- paste0(
      "\nAttempted to download:\n",
      uri,
      '\nCould not reach url, with status:\n',
      x$status_code, "\n",
      'Please try pasting one or more of the following urls into your web browser:\n',
      'https://services.nacse.org/prism/data/get/us/4km/ppt/202002', '\n',
      'https://services.nacse.org/prism/data/get/us/4km/tmax/2021', '\n',
      'https://services.nacse.org/prism/data/get/us/4km/tmin/20000305', '\n',
      'If you receive the same status code, then the issue is with the PRISM web service.\n',
      'Please try again later or use the manual downloads at https://prism.oregonstate.edu.\n',
      'If the status is different or download works, please file a bug at:\n',
      'https://github.com/ropensci/prism/issues/'
    )
    return(y)
  }
}

# x is the file to check. 
# returns TRUE if it is a zip file, and otherwiser returns text that was read
check_zip_file <- function(x) {
  zfile <- readLines(x, warn = FALSE)
  
  # zip files have "PK\....." in their first line
  is_zip <- grepl("^PK\003\004", zfile[1])
  
  if (is_zip) {
    return(is_zip)
  } else{
    return(zfile)
  }
}

# check to see that there are files in the unzipped folder
check_unzipped_folder <- function(x, uri) {
  if (length(list.files(x)) == 0) {
    warning(
      "Something went wrong and the unzipped folder is empty.\n",
      "You might try downloading manually by browsing to the following url:\n",
      uri
    )
  }
  
  invisible(x)
}
