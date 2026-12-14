# Get Instagram account insights with breakdown

For reference, see the [official
documentation](https://developers.facebook.com/documentation/instagram-platform/api-reference/instagram-user/insights/).

## Usage

``` r
cc_get_instagram_account_insights_breakdown(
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
)
```

## Arguments

- metric:

  Defaults to \`follows_and_unfollows\`.

- breakdowns:

  Only one breakdown at a time, only the first one is processed. Only
  accepted values: \`is_from_ads\`, \`is_from_followers\`.

- start_date:

  Defaults to 91 days before today

- end_date:

  Defaults to yesterday.

- meta_api_version:

  Defaults to the latest API at the time this package was last updated.
  Currently, this corresponds to api version 24.0.

- fb_user_token:

  Facebook user token different from page token. Can be retrieved with
  \[cc_get_fb_user_token()\] or \[cc_get_fb_long_user_token()\].

## Value

A data frame with breakdowns.

## Details

Find the whole list of available metrics in the [dedicated section of
the official
documentation](https://developers.facebook.com/documentation/instagram-platform/api-reference/instagram-user/insights/#metrics).

N.B. "impressions" metrics have been deprecated for all versions on
April 21, 2025. See [the official
update](https://developers.facebook.com/documentation/instagram-platform/changelog).
