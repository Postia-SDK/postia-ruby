# Postia Ruby SDK

[![Official Postia SDK](https://img.shields.io/badge/Postia-Official%20SDK-000000?style=flat-square)](https://developers.postia.app/)

Official Ruby client for the [Postia API](https://developers.postia.app/api/) using Ruby's standard `net/http` with zero runtime dependencies.

## Requirements

- Ruby 3.0 or higher

## Installation

Add to your `Gemfile`:

```ruby
gem "postia", git: "https://github.com/Postia-SDK/postia-ruby.git"
```

Or install from source:

```bash
gem build postia.gemspec
gem install postia-1.0.0.gem
```

## Quick Start

```ruby
require "postia"

client = Postia::Client.new(
  api_key: ENV.fetch("POSTIA_API_KEY"),
  base_url: "https://pub.postia.app" # optional, default
)

# Check caller and credits
me = client.get_me
puts "Credits remaining: #{me["credits"]}"

# List connected channels
channels = client.list_channels["data"]
channel_id = channels.first["channel_id"]

# Create and schedule a post with an idempotency key
post = client.create_post(
  text: "Hello from Ruby!",
  channel_ids: [channel_id],
  schedule_at: "2026-12-24T09:00:00Z",
  idempotency_key: "post-hello-1"
)
puts "Scheduled post: #{post["post_id"]}"
```

## Error Handling

All 4xx/5xx responses raise `Postia::Error` parsed from RFC 9457 `application/problem+json`:

```ruby
begin
  client.create_post(text: "")
rescue Postia::Error => e
  warn "Status: #{e.status}"
  warn "Type: #{e.type}"
  warn "Title: #{e.title}"
  warn "Detail: #{e.detail}"
  warn "Request ID: #{e.request_id}"
  warn "Retry-After: #{e.retry_after}"
  e.errors.each do |err|
    warn "  #{err["field"]}: #{err["message"]}"
  end
end
```

## Endpoints Covered

- **Account**: `get_me`, `list_channels`
- **Posts**: `list_posts`, `create_post`, `get_post`, `update_post`, `delete_post`, `publish_post`, `schedule_post`
- **Media**: `start_upload`, `complete_upload`, `add_media_from_url`
- **Analytics**: `get_analytics`
- **Webhooks**: `list_webhooks`, `create_webhook`, `get_webhook`, `update_webhook`, `delete_webhook`, `rotate_webhook_secret`, `test_webhook`, `list_webhook_deliveries`, `redeliver_webhook`

## License

MIT
