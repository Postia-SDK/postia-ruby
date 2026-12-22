# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Postia
  class Client
    DEFAULT_BASE_URL = "https://pub.postia.app"
    UNSET = Object.new.freeze

    attr_reader :base_url

    def initialize(api_key:, base_url: DEFAULT_BASE_URL, open_timeout: 10, read_timeout: 30)
      raise ArgumentError, "api_key must not be blank" if api_key.nil? || api_key.to_s.strip.empty?

      @api_key = api_key.to_s
      @base_url = normalize_base_url(base_url)
      @open_timeout = open_timeout
      @read_timeout = read_timeout
    end

    # Account

    # GET /v1/me
    def get_me
      request(:get, "/v1/me")
    end

    # GET /v1/channels
    def list_channels
      request(:get, "/v1/channels")
    end

    # Posts

    # GET /v1/posts
    def list_posts(limit: nil, cursor: nil, status: nil, q: nil)
      query = compact_query(limit: limit, cursor: cursor, status: status, q: q)
      request(:get, "/v1/posts", query: query)
    end

    # POST /v1/posts
    def create_post(params = {}, idempotency_key: nil, **kwargs)
      payload = merge_payload(params, kwargs)
      request(:post, "/v1/posts", body: payload, idempotency_key: idempotency_key)
    end

    # GET /v1/posts/{post_id}
    def get_post(post_id)
      request(:get, "/v1/posts/#{encode_segment(post_id)}")
    end

    # PATCH /v1/posts/{post_id}
    def update_post(post_id, params = {}, idempotency_key: nil, **kwargs)
      payload = merge_payload(params, kwargs)
      request(:patch, "/v1/posts/#{encode_segment(post_id)}", body: payload, idempotency_key: idempotency_key)
    end

    # DELETE /v1/posts/{post_id}
    def delete_post(post_id)
      request(:delete, "/v1/posts/#{encode_segment(post_id)}")
    end

    # POST /v1/posts/{post_id}/publish
    def publish_post(post_id, idempotency_key: nil)
      request(:post, "/v1/posts/#{encode_segment(post_id)}/publish", idempotency_key: idempotency_key)
    end

    # POST /v1/posts/{post_id}/schedule
    def schedule_post(post_id, schedule_at:, idempotency_key: nil)
      request(
        :post,
        "/v1/posts/#{encode_segment(post_id)}/schedule",
        body: { schedule_at: format_instant(schedule_at) },
        idempotency_key: idempotency_key
      )
    end

    # Media

    # POST /v1/media/uploads
    def start_upload(post_id:, file_name:, byte_size: nil, as: nil, idempotency_key: nil)
      payload = { post_id: post_id, file_name: file_name }
      payload[:byte_size] = byte_size unless byte_size.nil?
      payload[:as] = as unless as.nil?
      request(:post, "/v1/media/uploads", body: payload, idempotency_key: idempotency_key)
    end

    # POST /v1/media/uploads/{upload_id}/complete
    def complete_upload(upload_id, post_id:, as: nil, alt: UNSET, file_name: nil, idempotency_key: nil)
      payload = { post_id: post_id }
      payload[:as] = as unless as.nil?
      payload[:alt] = alt unless alt.equal?(UNSET)
      payload[:file_name] = file_name unless file_name.nil?
      request(
        :post,
        "/v1/media/uploads/#{encode_segment(upload_id)}/complete",
        body: payload,
        idempotency_key: idempotency_key
      )
    end

    # POST /v1/media/from_url
    def add_media_from_url(post_id:, url:, alt: UNSET, idempotency_key: nil)
      payload = { post_id: post_id, url: url }
      payload[:alt] = alt unless alt.equal?(UNSET)
      request(:post, "/v1/media/from_url", body: payload, idempotency_key: idempotency_key)
    end

    # Analytics

    # GET /v1/analytics
    #
    # Filter by period (from:/to:, ISO 8601 String, Date or Time; from:
    # overrides days:), by network and by channel. Arrays go comma-separated.
    # Returns publishing, audience and posts: views, reach, likes, comments,
    # shares, saves and clicks, nil when the network does not give a number.
    def get_analytics(days: nil, channel_id: nil, network: nil, from: nil, to: nil)
      csv = ->(v) { v.is_a?(Array) ? v.join(",") : v }
      iso = ->(v) { v.respond_to?(:iso8601) ? v.iso8601 : v }
      query = compact_query(
        days: days,
        channel_id: csv.call(channel_id),
        network: csv.call(network),
        from: iso.call(from),
        to: iso.call(to)
      )
      request(:get, "/v1/analytics", query: query)
    end

    # Webhooks

    # GET /v1/webhooks
    def list_webhooks
      request(:get, "/v1/webhooks")
    end

    # POST /v1/webhooks
    def create_webhook(url:, events:, idempotency_key: nil)
      request(
        :post,
        "/v1/webhooks",
        body: { url: url, events: events },
        idempotency_key: idempotency_key
      )
    end

    # GET /v1/webhooks/{webhook_id}
    def get_webhook(webhook_id)
      request(:get, "/v1/webhooks/#{encode_segment(webhook_id)}")
    end

    # PATCH /v1/webhooks/{webhook_id}
    def update_webhook(webhook_id, params = {}, idempotency_key: nil, **kwargs)
      payload = merge_payload(params, kwargs)
      request(:patch, "/v1/webhooks/#{encode_segment(webhook_id)}", body: payload, idempotency_key: idempotency_key)
    end

    # DELETE /v1/webhooks/{webhook_id}
    def delete_webhook(webhook_id)
      request(:delete, "/v1/webhooks/#{encode_segment(webhook_id)}")
    end

    # POST /v1/webhooks/{webhook_id}/rotate_secret
    def rotate_webhook_secret(webhook_id, idempotency_key: nil)
      request(:post, "/v1/webhooks/#{encode_segment(webhook_id)}/rotate_secret", idempotency_key: idempotency_key)
    end

    # POST /v1/webhooks/{webhook_id}/test
    def test_webhook(webhook_id, idempotency_key: nil)
      request(:post, "/v1/webhooks/#{encode_segment(webhook_id)}/test", idempotency_key: idempotency_key)
    end

    # GET /v1/webhooks/{webhook_id}/deliveries
    def list_webhook_deliveries(webhook_id, limit: nil, cursor: nil)
      query = compact_query(limit: limit, cursor: cursor)
      request(:get, "/v1/webhooks/#{encode_segment(webhook_id)}/deliveries", query: query)
    end

    # POST /v1/webhooks/{webhook_id}/deliveries/{delivery_id}/redeliver
    def redeliver_webhook(webhook_id, delivery_id, idempotency_key: nil)
      request(
        :post,
        "/v1/webhooks/#{encode_segment(webhook_id)}/deliveries/#{encode_segment(delivery_id)}/redeliver",
        idempotency_key: idempotency_key
      )
    end

    private

    HTTP_CLASSES = {
      get: Net::HTTP::Get,
      post: Net::HTTP::Post,
      patch: Net::HTTP::Patch,
      delete: Net::HTTP::Delete
    }.freeze

    def request(method, path, query: nil, body: nil, idempotency_key: nil)
      uri = build_uri(path, query)
      req_class = HTTP_CLASSES.fetch(method)
      req = req_class.new(uri)
      req["Authorization"] = "Bearer #{@api_key}"
      req["Accept"] = "application/json, application/problem+json"
      req["User-Agent"] = "postia-ruby/#{Postia::VERSION}"

      if !idempotency_key.nil? && !idempotency_key.to_s.empty? && (method == :post || method == :patch)
        req["Idempotency-Key"] = idempotency_key.to_s
      end

      unless body.nil?
        req["Content-Type"] = "application/json"
        req.body = JSON.generate(body)
      end

      response = Net::HTTP.start(
        uri.host,
        uri.port,
        use_ssl: uri.scheme == "https",
        open_timeout: @open_timeout,
        read_timeout: @read_timeout
      ) do |http|
        http.request(req)
      end

      handle_response(response)
    end

    def handle_response(response)
      status = response.code.to_i
      raw_body = response.body.to_s

      if status >= 200 && status < 300
        return {} if raw_body.strip.empty?

        return JSON.parse(raw_body)
      end

      raise build_error(status, response, raw_body)
    end

    def build_error(status, response, raw_body)
      problem = parse_json_safe(raw_body)
      retry_after = response["Retry-After"]&.to_i
      header_request_id = response["X-Request-Id"]

      if problem.is_a?(Hash)
        Error.new(
          status: problem["status"] || status,
          type: problem["type"],
          title: problem["title"],
          detail: problem["detail"],
          request_id: problem["request_id"] || header_request_id,
          errors: problem["errors"],
          retry_after: retry_after,
          raw_body: raw_body
        )
      else
        Error.new(
          "HTTP #{status}: #{raw_body.empty? ? response.message : raw_body}",
          status: status,
          request_id: header_request_id,
          retry_after: retry_after,
          raw_body: raw_body
        )
      end
    end

    def parse_json_safe(text)
      return nil if text.strip.empty?

      JSON.parse(text)
    rescue JSON::ParserError
      nil
    end

    def build_uri(path, query)
      base = URI.parse(@base_url)
      base_path = base.path.sub(%r{/+$}, "")
      uri = base.dup
      uri.path = "#{base_path}#{path}"
      if query && !query.empty?
        encoded = URI.encode_www_form(query)
        uri.query = encoded
      else
        uri.query = nil
      end
      uri
    end

    def normalize_base_url(url)
      value = (url || DEFAULT_BASE_URL).to_s.strip.sub(%r{/+$}, "")
      raise ArgumentError, "base_url must not be blank" if value.empty?

      value
    end

    def encode_segment(value)
      raise ArgumentError, "path parameter must not be blank" if value.nil? || value.to_s.empty?

      URI.encode_www_form_component(value.to_s).gsub("+", "%20")
    end

    def compact_query(hash)
      result = {}
      hash.each do |k, v|
        result[k.to_s] = v unless v.nil?
      end
      result
    end

    def merge_payload(params, kwargs)
      merged = {}
      params.each { |k, v| merged[k.to_s] = v } if params
      kwargs.each { |k, v| merged[k.to_s] = v } unless kwargs.empty?
      merged
    end

    def format_instant(value)
      value.respond_to?(:iso8601) ? value.iso8601 : value.to_s
    end
  end
end
