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
                             normals = FALSE, overwrite = FALSE)
{
  ## Get file name
  x <- httr::HEAD(uri)
  x2 <- check_status(x, uri)
  
  # check status - return NULL if status was not 200
  if (!isTRUE(x2)) {
    warning(x2)
    return(NULL)
  }
  
  if (normals) {
    fn <- basename(uri)
  } else {
    fn <- x$headers[["content-disposition"]]
    fn <- regmatches(fn, regexpr('\\"[a-zA-Z0-9_\\.]+', fn))
    fn <- substr(fn, 2, nchar(fn))
  }
  
  # NEW: catch a missing/unparseable filename before it's mistaken for
  # "already downloaded" -- this happens when the server returns a 200
  # status but an error page instead of the requested file (e.g. an
  # invalid format parameter).
  if (length(fn) == 0 || is.na(fn) || !nzchar(fn)) {
    resp <- httr::GET(uri)
    content_type <- httr::http_type(resp)
    
    if (identical(content_type, "text/html")) {
      body_text <- httr::content(resp, as = "text", encoding = "UTF-8")
      warning(
        "PRISM web service returned an error page instead of a file for:\n", uri,
        "\nServer response: ", trimws(body_text),
        "\nYou can try this url in a web browser to see if it works.",
        "\nAnd if you feel like it's an issue with the package, please file a bug:",
        "\nhttps://github.com/ropensci/prism/issues",
        call. = FALSE
      )
      return(NULL)
    }
    
    warning(
      "Could not determine the downloaded filename from the PRISM web ",
      "service response for:\n", uri, 
      "\n(Content-Disposition header was missing or unparseable.)",
      call. = FALSE
    )
    return(NULL)
  }
  
  if (length(prism_not_downloaded(fn)) == 0 & !overwrite) {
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

prism_download_uris <- function(uris, keepZip, overwrite, normals = FALSE) {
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

  progress_max <- max(length(uris), 1L)
  download_pb <- utils::txtProgressBar(
    min = 0,
    max = progress_max,
    style = 3
  )
  on.exit(close(download_pb), add = TRUE)

  pd <- character(length(uris))

  if (length(uris) == 0L) {
    utils::setTxtProgressBar(download_pb, progress_max)
  } else {
    for (i in seq_along(uris)) {
      tmp_pd <- prism_webservice(
        uri = uris[[i]],
        keepZip = keepZip,
        returnName = TRUE,
        normals = normals[[i]],
        overwrite = overwrite
      )

      if (!is.null(tmp_pd)) {
        pd[[i]] <- tmp_pd
      }

      utils::setTxtProgressBar(download_pb, i)
    }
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
