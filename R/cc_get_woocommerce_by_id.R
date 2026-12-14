#' Retrieve and extract in a data frame either orders or client items
#'
#' @inheritParams cc_get_woocommerce_by_id_json
#' @inheritParams cc_set
#' @param metadata Defaults to `FALSE`. If `TRUE`, processed metadata. Set to
#'   `FALSE`, as not fit for generic use.
#' @param selected_metadata Defaults to `NULL`. A character vector with the name
#'   of the metadata fields to keep, e.g. `c("_wwpp_order_type")`.
#' @param status_final Order status to be considered final. Only when an order
#'   has reached its final status it will be cached. Ignored when type is not
#'   "orders".
#'
#' @returns Returns main data retrieved from the API as a data frame.
#' @export
#'
#' @examples
#' \dontrun{
#' cc_get_woocommerce_by_id(
#'   id = c(100:110),
#'   type = "orders")
#' }
cc_get_woocommerce_by_id <- function(
  id = NULL,
  type = c("orders", "customers"),
  metadata = FALSE,
  selected_metadata = NULL,
  cache = TRUE,
  only_cached = FALSE,
  overwrite = FALSE,
  wait = 1,
  status_final = c(
    "completed",
    "trash",
    "cancelled",
    "failed",
    "refunded"
  ),
  woocommerce_base_url = cornucopia::cc_get_woocommerce_base_url(),
  woocommerce_api_version = cornucopia::cc_get_woocommerce_api_version(),
  woocommerce_username = cornucopia::cc_get_settings()[[
    "woocommerce_username"
  ]],
  woocommerce_password = cornucopia::cc_get_settings()[[
    "woocommerce_password"
  ]],
  woocommerce_cache_folder = cornucopia::cc_get_settings()[[
    "woocommerce_cache_folder"
  ]]
) {
  id <- as.character(id)
  cache_folder <- fs::path(woocommerce_cache_folder, type[[1]])
  fs::dir_create(cache_folder)

  selected_metadata_hash <- rlang::hash(selected_metadata)

  if (cache) {
    if (!requireNamespace("duckdb", quietly = TRUE)) {
      cli::cli_abort(
        c(
          x = "Package {.pkg duckdb} needs to be installed when {.var cache} is set to `TRUE`.",
          i = "Please install {.pkg duckdb} or set {.var cache} to `FALSE`."
        )
      )
    }

    fs::dir_create(path = fs::path(cache_folder, "duckdb"))
    current_database_file <- fs::path_ext_set(
      path = fs::path(cache_folder, "duckdb", selected_metadata_hash),
      ext = "duckdb"
    )

    db <- DBI::dbConnect(
      drv = duckdb::duckdb(),
      current_database_file
    )

    on.exit(DBI::dbDisconnect(db), add = TRUE)

    current_table <- type[[1]]

    exists_table <- DBI::dbExistsTable(conn = db, name = current_table)

    if (!exists_table) {
      previous_data_df <- NULL
    } else {
      previous_data_df <- DBI::dbReadTable(
        conn = db,
        name = current_table
      ) |>
        dplyr::filter(as.character(.data[["id"]]) %in% as.character(id)) |>
        dplyr::collect() |>
        tibble::as_tibble() |>
        dplyr::rename_with(
          .fn = \(x) {
            stringr::str_replace(string = x, pattern = "X_", replacement = "_")
          },
          .cols = dplyr::starts_with(match = "X_")
        )
    }

    non_cached_id <- id[!(id %in% previous_data_df[["id"]])]

    if (length(non_cached_id) == 0) {
      return(previous_data_df)
    }
  }

  if (overwrite) {
    previous_files_v <- character()
  } else {
    previous_files_v <- fs::dir_ls(
      path = cache_folder,
      type = "file",
      recurse = FALSE
    )
  }

  if (!(type[[1]] %in% c("orders", "customers"))) {
    cli::cli_abort(
      "Only {.var orders} and {.var customers} supported at this time."
    )
  }

  if (length(previous_files_v) == 0) {
    if (cache) {
      id_to_download <- non_cached_id
    } else {
      id_to_download <- id
    }
  } else {
    previous_id <- previous_files_v |>
      fs::path_file() |>
      fs::path_ext_remove() |>
      as.character()
    if (cache) {
      id_to_download <- non_cached_id[!(non_cached_id %in% previous_id)]
    } else {
      id_to_download <- id[!(id %in% previous_id)]
    }
  }

  if (length(id_to_download) > 0 & !only_cached) {
    cc_get_woocommerce_by_id_json(
      id = id_to_download,
      type = type,
      wait = wait,
      overwrite = overwrite,
      woocommerce_base_url = woocommerce_base_url,
      woocommerce_api_version = woocommerce_api_version,
      woocommerce_username = woocommerce_username,
      woocommerce_password = woocommerce_password,
      woocommerce_cache_folder = woocommerce_cache_folder
    )

    previous_files_v <- fs::dir_ls(
      path = cache_folder,
      type = "file",
      recurse = FALSE
    )
  }

  previous_id <- previous_files_v |>
    fs::path_file() |>
    fs::path_ext_remove() |>
    as.character()

  if (cache) {
    files_to_extract_v <- previous_files_v[(previous_id %in% non_cached_id)]
  } else {
    files_to_extract_v <- previous_files_v[(previous_id %in% id)]
  }

  orders_l <- purrr::map(
    .progress = stringr::str_flatten(c("Extracting ", type[[1]])),
    .x = files_to_extract_v,
    .f = \(current_file) {
      current_l <- readr::read_rds(current_file)

      if (isFALSE(current_l)) {
        return(NULL)
      } else if (!is.null(current_l[["code"]])) {
        return(NULL)
      }

      base_df <- current_l[
        purrr::map_chr(
          .x = current_l,
          .f = \(x) class(x)
        ) %in%
          c("character", "integer", "logical")
      ] |>
        tibble::as_tibble()

      billing_df <- current_l |>
        purrr::pluck("billing") |>
        tibble::as_tibble() |>
        dplyr::rename_with(
          ~ paste0("billing_", .x, recycle0 = TRUE),
          .cols = dplyr::everything()
        )

      if (!metadata) {
        metadata_df <- NULL
      } else {
        metadata_df <- purrr::map(
          .x = current_l[["meta_data"]],
          .f = \(x) {
            if (
              length(x) == 3 &
                !is.list(x[["value"]]) |
                length(x[["value"]]) == 1
            ) {
              if ("setup" %in% names(x[["value"]])) {
                # Skip - currently unsupported
                return(NULL)
              }
              if (dplyr::n_distinct(lengths(x[["value"]])) > 1) {
                # Skip - currently unsupported
                return(NULL)
              }

              ## temp
              temp_df <- x |>
                as.data.frame() |>
                dplyr::select(-id)

              names(temp_df)[[2]] <- "value"

              current_metadata_output_df <- temp_df |>
                tidyr::pivot_wider(names_from = key, values_from = value)

              ## tentative
              # pre_df <- tibble::as_tibble(x)
              #
              # pre_base_df <- pre_df |>
              #   dplyr::distinct(id, key)
              #
              # if (inherits(x = pre_df[["value"]], what = "list")) {
              #   value_df <- pre_df[["value"]] |>
              #     tibble::as_tibble()
              # } else {
              #   value_df <- pre_df |>
              #     dplyr::select("value")
              # }
              #
              # current_metadata_output_df <- pre_base_df |>
              #   dplyr::bind_cols(value_df)

              ## to drop
              # dplyr::rename_with(
              #     ~ paste0(pre_base_df[["key"]], "_", .x, recycle0 = TRUE),
              #     .cols = dplyr::everything()
              #   )
            } else {
              x_value <- x |>
                purrr::pluck("value", .default = NA)

              if (sum(purrr::map_lgl(.x = x_value, .f = \(x) is.null(x)) > 0)) {
                current_metadata_output_df <- x_value |>
                  purrr::map_dfr(.f = \(x) x)
              } else {
                if (is.null(names(x_value))) {
                  return(NULL)
                }
                if (dplyr::n_distinct(lengths(x_value)) > 1) {
                  return(NULL)
                  # Skip - currently unsupported
                } else {
                  current_metadata_output_df <- x_value |>
                    tibble::as_tibble()
                }

                if (nrow(current_metadata_output_df) > 1) {
                  current_metadata_output_df <- x_value |>
                    as.data.frame() |>
                    tibble::as_tibble()
                }
              }
            }

            if (!is.null(selected_metadata)) {
              current_metadata_output_df <- current_metadata_output_df |>
                dplyr::select(dplyr::any_of(selected_metadata))
            }
            current_metadata_output_df
          }
        ) |>

          purrr::list_cbind()
      }

      base_df |>
        dplyr::bind_cols(
          billing_df
        ) |>
        dplyr::bind_cols(
          metadata_df
        )
    }
  )

  orders_df <- orders_l |>
    purrr::list_rbind()

  if (cache & (nrow(orders_df) > 1)) {
    if (type[[1]] == "orders") {
      orders_to_cache_df <- orders_df |>
        dplyr::filter(.data[["status"]] %in% status_final) |>
        dplyr::filter(id == as.character(.data[["id"]]))
    } else {
      orders_to_cache_df <- orders_df |>
        dplyr::filter(id == as.character(.data[["id"]]))
    }

    if (exists_table) {
      DBI::dbAppendTable(
        conn = db,
        name = current_table,
        value = orders_to_cache_df
      )
    } else {
      DBI::dbWriteTable(
        conn = db,
        name = current_table,
        value = orders_to_cache_df
      )
    }
  }

  if (cache) {
    dplyr::bind_rows(previous_data_df, orders_df) |>
      dplyr::arrange(.data[["id"]])
  } else {
    orders_df
  }
}
