#' Official MoSPI sources for each supported survey year
#'
#' The unit-level data are published by the Ministry of Statistics and Programme
#' Implementation (MoSPI) on its microdata portal. Downloading needs a free account on
#' <https://microdata.gov.in> and acceptance of MoSPI's terms of use. The package does not
#' download or redistribute the data.
#'
#' @return A data frame with the survey year, the portal catalogue number, the catalogue page
#'   and the page from which the data files are downloaded.
#' @export
#' @examples
#' asi_sources()
asi_sources <- function() {
  ids <- c("2015-16" = 143, "2016-17" = 145, "2017-18" = 149, "2018-19" = 150, "2019-20" = 277, "2020-21" = 275, "2021-22" = 188, "2022-23" = 205)
  data.frame(
    year = names(ids),
    catalog_id = unname(ids),
    title = paste("Annual Survey of Industries (ASI)", names(ids)),
    catalog_url = paste0("https://microdata.gov.in/NADA/index.php/catalog/", unname(ids)),
    download_url = paste0("https://microdata.gov.in/NADA/index.php/catalog/", unname(ids), "/get-microdata"),
    stringsAsFactors = FALSE
  )
}

#' Write synthetic files that mimic an official download
#'
#' Creates a small folder that looks like one survey year downloaded from the MoSPI portal:
#' one SPSS (`.sav`) file, one CSV file and a DDI metadata file. All values are randomly
#' generated. They are not derived from, and do not resemble, any real respondent. Use them to
#' try [asi_import()], [asi_build()] and [asi_validate()] without downloading microdata.
#'
#' @param path Folder to create.
#' @param year Survey year to label the files with.
#' @param n Number of synthetic factories.
#' @param seed Random seed.
#' @return `path`, invisibly.
#' @export
#' @examples
#' p <- asi_example_files(tempfile("asi-raw-"))
#' list.files(p)
asi_example_files <- function(path = tempfile("asi-raw-"), year = asi::available_datasets[1], n = 200, seed = 1) {
  year <- match.arg(year, asi::available_datasets)
  dir.create(path, recursive = TRUE, showWarnings = FALSE)
  set.seed(seed)

  spec <- list(
    example_block_a = list(dsl = "Factory serial number", state = "State or UT code",
      nic_code = "Industry (NIC-2008, 5-digit)", organisation = "Type of organisation", mult = "Multiplier"),
    example_block_e = list(dsl = "Factory serial number", category = "Category of employee",
      mandays = "Mandays worked", wages = "Wages and salaries (Rs)", mult = "Multiplier"))
  f1 <- data.frame(dsl = 30000 + seq_len(n), state = sprintf("%02d", sample(1:36, n, TRUE)),
    nic_code = sprintf("%05d", sample(c(10712, 13121, 20231, 24101, 29102), n, TRUE)),
    organisation = haven::labelled(sample(1:3, n, TRUE), c(proprietary = 1, partnership = 2, company = 3),
      label = "Type of organisation"), mult = round(stats::runif(n, 1, 12), 3))
  f2 <- data.frame(dsl = rep(f1$dsl, each = 3), category = rep(1:3, n))
  f2$mandays <- sample(100:50000, 3 * n, TRUE); f2$wages <- round(f2$mandays * stats::runif(3 * n, 300, 900))
  f2$mult <- rep(f1$mult, each = 3)
  haven::write_sav(f1, file.path(path, paste0(names(spec)[1], ".sav")))
  utils::write.csv(f2, file.path(path, paste0(names(spec)[2], ".csv")), row.names = FALSE)
  var_xml <- function(d, fid) paste0(vapply(names(d), function(v) sprintf(
    "<var ID=\"%s_%s\" name=\"%s\" files=\"%s\"><labl>%s</labl></var>", fid, v, v, fid,
    if (is.null(spec[[fid]][[v]])) v else spec[[fid]][[v]]), ""), collapse = "\n")
  xml <- sprintf(paste0(
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<codeBook xmlns=\"ddi:codebook:2_5\">\n",
    "<stdyDscr><citation><titlStmt><titl>Synthetic example, Annual Survey of Industries (ASI) %s</titl></titlStmt></citation></stdyDscr>\n",
    "<fileDscr ID=\"%s\"><fileTxt><fileName>%s</fileName><dimensns><caseQnty>%d</caseQnty></dimensns></fileTxt></fileDscr>\n",
    "<fileDscr ID=\"%s\"><fileTxt><fileName>%s</fileName><dimensns><caseQnty>%d</caseQnty></dimensns></fileTxt></fileDscr>\n",
    "<dataDscr>\n%s\n%s\n</dataDscr>\n</codeBook>\n"),
    year, names(spec)[1], names(spec)[1], nrow(f1), names(spec)[2], names(spec)[2], nrow(f2),
    var_xml(f1, names(spec)[1]), var_xml(f2, names(spec)[2]))
  writeLines(xml, file.path(path, "ddi.xml"))
  invisible(path)
}

#' Identifier columns of the synthetic example files
#'
#' For use with [asi_validate()] on a database built from [asi_example_files()].
#' @return A named list of identifier columns.
#' @export
#' @examples
#' asi_example_ids()
asi_example_ids <- function() list("example_block_a" = "dsl", "example_block_e" = c("dsl", "category"))

#' Build a small synthetic database for demonstrations and tests
#'
#' Writes synthetic files for the first two supported survey years with
#' [asi_example_files()] and imports them into a new database in a temporary directory.
#'
#' @param dir Database directory. Defaults to a new temporary directory.
#' @return `dir`, invisibly.
#' @export
#' @examples
#' db <- asi_example_db()
#' con <- asi_connect(db)
#' DBI::dbGetQuery(con, "SELECT year, \"table\", rows FROM _files")
#' DBI::dbDisconnect(con, shutdown = TRUE)
#' asi_delete_dir(db)
asi_example_db <- function(dir = tempfile("asi-db-")) {
  raw <- tempfile("asi-raw-")
  on.exit(unlink(raw, recursive = TRUE), add = TRUE)
  yrs <- utils::head(asi::available_datasets, 2)
  for (i in seq_along(yrs)) asi_example_files(file.path(raw, gsub("-", "", yrs[i])), year = yrs[i], seed = i)
  suppressMessages(asi_build(raw, years = yrs, dir = dir, validate = FALSE))
  invisible(dir)
}
