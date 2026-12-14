# Get Facebook page insights

For reference, see the [official
documentation](https://developers.facebook.com/docs/graph-api/reference/v27.0/insights).

N.B. Untested. Currently only
\[cc_get_instagram_account_insights_breakdown()\] is effectively
supported.

## Usage

``` r
cc_get_fb_page_insights(
  metric = c("page_media_view"),
  start_date = NULL,
  end_date = NULL,
  meta_api_version = cornucopia::cc_get_meta_api_version(),
  cache = TRUE,
  only_cached = FALSE,
  fb_page_id = NULL,
  fb_page_token = NULL
)

cc_get_fb_page_insights(
  metric = c("page_media_view"),
  start_date = NULL,
  end_date = NULL,
  meta_api_version = cornucopia::cc_get_meta_api_version(),
  cache = TRUE,
  only_cached = FALSE,
  fb_page_id = NULL,
  fb_page_token = NULL
)
```

## Arguments

- metric:

  Defaults to \`page_media_view\`.

- start_date:

  Defaults to 91 days before today

- end_date:

  Defaults to yesterday.

- meta_api_version:

  Defaults to the latest API at the time this package was last updated.
  Currently, this corresponds to api version 24.0.

- cache:

  Defaults to \`TRUE\`.

- only_cached:

  Defaults to \`FALSE\`. If \`TRUE\`, only data cached locally will be
  retrieved.

- fb_page_id:

  Facebook page identifier. Can be retrieved with
  \[cc_get_fb_managed_pages()\].

- fb_page_token:

  Facebook page token, different from the user token. Can be retrieved
  with \[cc_get_fb_page_token()\] or \[cc_get_fb_long_page_token()\].

## Details

Find the whole list of available metrics in the [dedicated section of
the official
documentation](https://developers.facebook.com/docs/graph-api/reference/v27.0/insights#availmetrics).

N.B. Even if not detailed in the documentation "page_impressions\*"
metrics have been deprecated on 15 November 2025. See [the official
update](https://developers.facebook.com/docs/platforminsights/page/deprecated-metrics).

For reference, see the [official
documentation](https://developers.facebook.com/documentation/instagram-platform/api-reference/instagram-user/insights/).

Find the whole list of available metrics in the [dedicated section of
the official
documentation](https://developers.facebook.com/documentation/instagram-platform/api-reference/instagram-user/insights/#metrics).

N.B. "impressions" metrics have been deprecated for all versions on
April 21, 2025. See [the official
update](https://developers.facebook.com/documentation/instagram-platform/changelog).
