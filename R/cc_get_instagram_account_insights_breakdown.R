#' Get Instagram account insights with breakdown
#'
#'
#' For reference, see the
#' \href{https://developers.facebook.com/documentation/instagram-platform/api-reference/instagram-user/insights/}{official
#' documentation}.
#'
#' Find the whole list of available metrics in the
#' \href{https://developers.facebook.com/documentation/instagram-platform/api-reference/instagram-user/insights/#metrics}{dedicated
#' section of the official documentation}.
#'
#' N.B. "impressions" metrics
#' have been deprecated for all versions on April 21, 2025. See
#' \href{https://developers.facebook.com/documentation/instagram-platform/changelog}{the
#' official update}.
#'
#' @param metric Defaults to `follows_and_unfollows`.
#' @param breakdowns Only one breakdown at a time, only the first one is processed. Only accepted values: `is_from_ads`, `is_from_followers`.
#' @inheritParams cc_set
#' @inheritParams cc_get_instagram_account_posts
#'
#' @return A data frame with breakdowns.
#' @export
#'
#' @examples
cc_get_instagram_account_insights_breakdown <- function(
  metric = "follows_and_unfollows",
  breakdowns = c("follow_type"),
  metric_type = "total_value",
  start_date = NULL,
  end_date = NULL,
  meta_api_version = cornucopia::cc_get_meta_api_version(),
  cache = TRUE,
  only_cached = FALSE,
  ig_user_id = NULL,
  fb_user_token = NULL
) {
  if (is.null(ig_user_id)) {
    ig_user_id <- cc_get_settings(ig_user_id = ig_user_id) |>
      purrr::pluck("ig_user_id")
  } else {
    ig_user_id <- as.character(ig_user_id)
  }

  if (is.null(fb_user_token)) {
    fb_user_token <- cc_get_settings(fb_user_token = fb_user_token) |>
      purrr::pluck("fb_user_token")
  } else {
    fb_user_token <- as.character(fb_user_token)
  }

  if (is.null(start_date)) {
    start_date <- cc_get_settings(start_date = start_date) |>
      purrr::pluck("start_date")
  } else {
    start_date <- as.character(start_date)
  }

  if (is.null(end_date)) {
    end_date <- cc_get_settings(end_date = end_date) |>
      purrr::pluck("end_date")
  } else {
    end_date <- as.character(end_date)
  }

  all_dates_v <- seq.Date(
    from = lubridate::as_date(start_date),
    to = lubridate::as_date(end_date),
    by = "day"
  )

  dates_to_process_v <- all_dates_v[
    (all_dates_v < (Sys.Date() - 1)) & all_dates_v > (Sys.Date() - 366)
  ]

  if (cache) {
    if (!requireNamespace("RSQLite", quietly = TRUE)) {
      cli::cli_abort(
        "Package `RSQLite` needs to be installed when `cache` is set to TRUE. Please install `RSQLite` or set cache to FALSE."
      )
    }
    fs::dir_create("cornucopia_db")

    db <- DBI::dbConnect(
      drv = RSQLite::SQLite(),
      fs::path(
        "cornucopia_db",
        fs::path_ext_set(
          stringr::str_c("ig_account_", ig_user_id),
          ".sqlite"
        ) |>
          fs::path_sanitize()
      )
    )

    current_table <- "instagram_account_insights_breakdown"

    if (!DBI::dbExistsTable(conn = db, name = current_table)) {
      DBI::dbWriteTable(
        conn = db,
        name = current_table,
        value = tibble::as_tibble(cc_empty_fb_page_insights_breakdown)
      )
    }

    active_metrics <- metric

    previous_instagram_account_insights_df <- DBI::dbReadTable(
      conn = db,
      name = current_table
    ) |>
      dplyr::filter(
        metric_name %in% active_metrics,
        breakdown_name %in% breakdowns[1],
        date %in% all_dates_v
      ) |>
      dplyr::collect() |>
      tibble::as_tibble()

    if (only_cached) {
      DBI::dbDisconnect(db)
      return(
        previous_instagram_account_insights_df |>
          dplyr::mutate(
            date = as.Date(date),
            breakdown_value = as.character(breakdown_value),
            metric_value = as.numeric(metric_value)
          )
      )
    }

    if (nrow(previous_instagram_account_insights_df) > 0) {
      dates_to_process_v <- dates_to_process_v[
        !(dates_to_process_v %in%
          previous_instagram_account_insights_df[["date"]])
      ]

      if (length(dates_to_process_v) == 0) {
        DBI::dbDisconnect(db)
        return(
          previous_instagram_account_insights_df |>
            dplyr::mutate(
              date = as.Date(date),
              breakdown_value = as.character(breakdown_value),
              metric_value = as.numeric(metric_value)
            ) |>
            dplyr::arrange(date, metric_name, breakdown_value)
        )
      }
    }
  }

  base_url <- stringr::str_c(
    "https://graph.facebook.com/",
    meta_api_version
  )

  new_df <- purrr::map(
    .x = dates_to_process_v,
    .progress = TRUE,
    .f = function(current_date) {
      api_request <- httr2::request(base_url = base_url) |>
        httr2::req_url_path_append(ig_user_id) |>
        httr2::req_url_path_append("insights") |>
        httr2::req_url_query(
          .multi = "comma",
          metric = metric,
          since = current_date,
          until = current_date + 1,
          period = "day",
          breakdown = breakdowns[1],
          metric_type = metric_type,
          access_token = fb_user_token
        )

      req <- api_request |>
        httr2::req_error(is_error = \(resp) FALSE) |>
        httr2::req_perform()

      instagram_account_insight_l <- httr2::resp_body_json(req)

      if (
        is.null(instagram_account_insight_l[["error"]][["message"]]) == FALSE
      ) {
        cli::cli_abort(instagram_account_insight_l[["error"]][["message"]])
      }

      if (length(instagram_account_insight_l[["data"]]) == 0) {
        cli::cli_alert_warning(
          "No data available for this metric. Make sure that the metric is available for page insights (e.g. not a metric that is specific to *page posts*, rather than the page as a whole.)"
        )
        return(NULL)
      }

      current_date_df <- purrr::map(
        .x = instagram_account_insight_l[["data"]],
        .f = function(current_element_l) {
          current_metric_name <- current_element_l |>
            purrr::pluck("name")

          if (length(current_metric_name) == 0) {
            current_metric_name <- NA_character_
          }

          if (
            !is.null(current_element_l[[metric_type]][["value"]]) &&
              current_element_l[[metric_type]][["value"]] == 0
          ) {
            current_tibble_df <- tibble::tibble(
              metric_value = 0,
              breakdown_name = breakdowns[[1]],
              breakdown_value = ""
            ) |>
              dplyr::mutate(
                date = as.character(current_date),
                # period = current_element_l[["period"]],
                metric_name = current_metric_name
              ) |>
              dplyr::select(
                dplyr::all_of(c(
                  "date",
                  "metric_name",
                  "breakdown_name",
                  "breakdown_value",
                  "metric_value"
                ))
              )
          } else {
            current_tibble_df <- purrr::map(
              .x = current_element_l[[metric_type]][["breakdowns"]][[1]][[
                "results"
              ]],
              .f = function(current_values_l) {
                tibble::tibble(
                  metric_value = current_values_l[["value"]] |>
                    as.numeric(),
                  breakdown_name = breakdowns[[1]],
                  breakdown_value = current_values_l[["dimension_values"]][[1]]
                )
              }
            ) |>
              purrr::list_rbind() |>
              dplyr::mutate(
                date = as.character(current_date),
                # period = current_element_l[["period"]],
                metric_name = current_metric_name
              ) |>
              dplyr::select(
                dplyr::all_of(c(
                  "date",
                  "metric_name",
                  "breakdown_name",
                  "breakdown_value",
                  "metric_value"
                ))
              )
          }

          current_tibble_df
        }
      ) |>
        purrr::list_rbind()

      if (cache) {
        DBI::dbAppendTable(
          conn = db,
          name = current_table,
          value = current_date_df
        )
      }

      current_date_df
    }
  ) |>
    purrr::list_rbind()

  if (cache) {
    output_df <- dplyr::bind_rows(
      previous_instagram_account_insights_df,
      new_df
    ) |>
      tibble::as_tibble() |>
      dplyr::distinct() |>
      dplyr::arrange(date, metric)

    DBI::dbDisconnect(db)
  } else {
    output_df <- new_df
  }

  output_df |>
    dplyr::mutate(
      date = as.Date(date),
      breakdown_value = as.character(breakdown_value),
      metric_value = as.numeric(metric_value)
    )
}
