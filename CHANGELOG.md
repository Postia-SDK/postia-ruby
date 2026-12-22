# Changelog

All notable changes to this project will be documented in this file.

## [1.2.0] - 2026-12-22

### Added

- Documentation for `posts` in the analytics response: views, reach, likes, comments, shares, saves and clicks, in total and per post. A number the network does not give is null.

## [1.1.0] - 2026-12-04

### Added

- Analytics filters: period (`from` / `to`), networks and several channels at once.
- Channel `external_id` (username or id on the network) and `account` (the connected account of a destination).

### Changed

- A destination channel's `title` is now its own name instead of "account / destination".

## [1.0.0] - 2026-12-03

### Added

- Initial release of the official Postia Ruby SDK (`Postia::Client`) built on Ruby's standard `net/http` with zero runtime dependencies.
- Full coverage of all 22 Postia OpenAPI 3.1 endpoints:
  - **Account**: `get_me`, `list_channels`
  - **Posts**: `list_posts`, `create_post`, `get_post`, `update_post`, `delete_post`, `publish_post`, `schedule_post`
  - **Media**: `start_upload`, `complete_upload`, `add_media_from_url`
  - **Analytics**: `get_analytics`
  - **Webhooks**: `list_webhooks`, `create_webhook`, `get_webhook`, `update_webhook`, `delete_webhook`, `rotate_webhook_secret`, `test_webhook`, `list_webhook_deliveries`, `redeliver_webhook`
- Bearer token authentication via `api_key`.
- `Idempotency-Key` header support on mutating requests.
- RFC 9457 `application/problem+json` error handling via `Postia::Error` (`status`, `type`, `title`, `detail`, `request_id`, `retry_after`, `errors`).
