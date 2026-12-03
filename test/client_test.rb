# frozen_string_literal: true

require "json"
require "minitest/autorun"
require_relative "../lib/postia"

class PostiaClientTest < Minitest::Test
  FakeResponse = Struct.new(:code, :message, :body, :headers) do
    def [](key)
      headers[key.downcase]
    end
  end

  def with_mock_http(handler)
    requests = []
    original_start = Net::HTTP.method(:start)

    Net::HTTP.define_singleton_method(:start) do |host, port, **opts, &block|
      fake_http = Object.new
      fake_http.define_singleton_method(:request) do |req|
        headers = {}
        req.each_header { |k, v| headers[k.downcase] = v }
        req_info = {
          scheme: opts[:use_ssl] ? "https" : "http",
          host: host,
          port: port,
          method: req.method,
          path: req.path,
          headers: headers,
          body: req.body.nil? || req.body.empty? ? nil : JSON.parse(req.body)
        }
        requests << req_info

        status, resp_headers, resp_body = handler.call(req_info)
        normalized_headers = resp_headers.transform_keys(&:downcase)
        payload = resp_body.is_a?(String) ? resp_body : JSON.generate(resp_body)
        FakeResponse.new(status.to_s, "Status #{status}", payload, normalized_headers)
      end

      block.call(fake_http)
    end

    yield requests
  ensure
    Net::HTTP.define_singleton_method(:start, original_start)
  end

  def test_all_22_endpoints_and_idempotency
    handler = lambda do |req|
      case [req[:method], req[:path].split("?").first]
      when ["GET", "/v1/me"]
        [200, { "Content-Type" => "application/json" }, { "credits" => 20 }]
      when ["GET", "/v1/channels"]
        [200, { "Content-Type" => "application/json" }, { "data" => [{ "channel_id" => "ch_1" }] }]
      when ["GET", "/v1/posts"]
        [200, { "Content-Type" => "application/json" }, { "data" => [], "total" => 0, "next_cursor" => nil }]
      when ["POST", "/v1/posts"]
        [201, { "Content-Type" => "application/json" }, { "post_id" => "p_1", "status" => "draft" }]
      when ["GET", "/v1/posts/p_1"]
        [200, { "Content-Type" => "application/json" }, { "post_id" => "p_1" }]
      when ["PATCH", "/v1/posts/p_1"]
        [200, { "Content-Type" => "application/json" }, { "post_id" => "p_1", "title" => nil }]
      when ["DELETE", "/v1/posts/p_1"]
        [200, { "Content-Type" => "application/json" }, { "deleted" => true }]
      when ["POST", "/v1/posts/p_1/publish"]
        [200, { "Content-Type" => "application/json" }, { "post_id" => "p_1", "status" => "publishing" }]
      when ["POST", "/v1/posts/p_1/schedule"]
        [200, { "Content-Type" => "application/json" }, { "post_id" => "p_1", "status" => "scheduled" }]
      when ["POST", "/v1/media/uploads"]
        [201, { "Content-Type" => "application/json" }, { "upload_id" => "up_1", "upload_url" => "https://s3.example/up", "method" => "PUT", "expires_in_seconds" => 600 }]
      when ["POST", "/v1/media/uploads/up_1/complete"]
        [200, { "Content-Type" => "application/json" }, { "post_id" => "p_1" }]
      when ["POST", "/v1/media/from_url"]
        [200, { "Content-Type" => "application/json" }, { "post_id" => "p_1" }]
      when ["GET", "/v1/analytics"]
        [200, { "Content-Type" => "application/json" }, { "publishing" => { "days" => 7 } }]
      when ["GET", "/v1/webhooks"]
        [200, { "Content-Type" => "application/json" }, { "data" => [] }]
      when ["POST", "/v1/webhooks"]
        [201, { "Content-Type" => "application/json" }, { "id" => "wh_1", "secret" => "whsec_123" }]
      when ["GET", "/v1/webhooks/wh_1"]
        [200, { "Content-Type" => "application/json" }, { "id" => "wh_1" }]
      when ["PATCH", "/v1/webhooks/wh_1"]
        [200, { "Content-Type" => "application/json" }, { "id" => "wh_1", "active" => true }]
      when ["DELETE", "/v1/webhooks/wh_1"]
        [200, { "Content-Type" => "application/json" }, { "deleted" => true }]
      when ["POST", "/v1/webhooks/wh_1/rotate_secret"]
        [200, { "Content-Type" => "application/json" }, { "id" => "wh_1", "secret" => "whsec_new" }]
      when ["POST", "/v1/webhooks/wh_1/test"]
        [202, { "Content-Type" => "application/json" }, { "id" => "del_1", "type" => "ping" }]
      when ["GET", "/v1/webhooks/wh_1/deliveries"]
        [200, { "Content-Type" => "application/json" }, { "data" => [], "next_cursor" => nil }]
      when ["POST", "/v1/webhooks/wh_1/deliveries/del_1/redeliver"]
        [202, { "Content-Type" => "application/json" }, { "id" => "del_2" }]
      else
        [404, { "Content-Type" => "application/problem+json" }, { "title" => "Not found", "status" => 404 }]
      end
    end

    with_mock_http(handler) do |requests|
      client = Postia::Client.new(api_key: "pst_test_123", base_url: "https://sandbox.postia.app/")

      assert_equal 20, client.get_me["credits"]
      assert_equal "ch_1", client.list_channels["data"].first["channel_id"]
      assert_equal 0, client.list_posts(limit: 10, status: "draft", q: "hi")["total"]
      assert_equal "p_1", client.create_post(text: "hello", idempotency_key: "idem-1")["post_id"]
      assert_equal "p_1", client.get_post("p_1")["post_id"]
      assert_nil client.update_post("p_1", title: nil, idempotency_key: "idem-2")["title"]
      assert_equal true, client.delete_post("p_1")["deleted"]
      assert_equal "publishing", client.publish_post("p_1", idempotency_key: "idem-3")["status"]
      assert_equal "scheduled", client.schedule_post("p_1", schedule_at: "2026-12-24T09:00:00Z", idempotency_key: "idem-4")["status"]
      assert_equal "up_1", client.start_upload(post_id: "p_1", file_name: "a.jpg", byte_size: 100, idempotency_key: "idem-5")["upload_id"]
      assert_equal "p_1", client.complete_upload("up_1", post_id: "p_1", alt: nil, idempotency_key: "idem-6")["post_id"]
      assert_equal "p_1", client.add_media_from_url(post_id: "p_1", url: "https://example.com/a.jpg", idempotency_key: "idem-7")["post_id"]
      assert_equal 7, client.get_analytics(days: 7, channel_id: "ch_1")["publishing"]["days"]
      assert_equal [], client.list_webhooks["data"]
      assert_equal "whsec_123", client.create_webhook(url: "https://example.com/hook", events: ["post.published"], idempotency_key: "idem-8")["secret"]
      assert_equal "wh_1", client.get_webhook("wh_1")["id"]
      assert_equal true, client.update_webhook("wh_1", active: true, idempotency_key: "idem-9")["active"]
      assert_equal true, client.delete_webhook("wh_1")["deleted"]
      assert_equal "whsec_new", client.rotate_webhook_secret("wh_1", idempotency_key: "idem-10")["secret"]
      assert_equal "ping", client.test_webhook("wh_1", idempotency_key: "idem-11")["type"]
      assert_equal [], client.list_webhook_deliveries("wh_1", limit: 5)["data"]
      assert_equal "del_2", client.redeliver_webhook("wh_1", "del_1", idempotency_key: "idem-12")["id"]

      assert_equal 22, requests.length
      assert_equal "Bearer pst_test_123", requests[0][:headers]["authorization"]
      assert_equal "sandbox.postia.app", requests[0][:host]
      assert_equal "/v1/posts?limit=10&status=draft&q=hi", requests[2][:path]
      assert_equal "idem-1", requests[3][:headers]["idempotency-key"]
      assert requests[5][:body].key?("title")
      assert_nil requests[5][:body]["title"]
      assert requests[10][:body].key?("alt")
      assert_nil requests[10][:body]["alt"]
      refute requests[11][:body].key?("alt")
    end
  end

  def test_problem_json_error_parsing
    handler = lambda do |_req|
      [
        400,
        { "Content-Type" => "application/problem+json", "Retry-After" => "3" },
        {
          "type" => "https://developers.postia.app/errors/validation_failed",
          "title" => "The request has invalid fields",
          "status" => 400,
          "detail" => "Validation failed",
          "request_id" => "req_abc",
          "errors" => [{ "field" => "text", "message" => "Too long" }]
        }
      ]
    end

    with_mock_http(handler) do |_requests|
      client = Postia::Client.new(api_key: "pst_test_123")
      err = assert_raises(Postia::Error) { client.create_post(text: "x") }
      assert_equal 400, err.status
      assert_equal "https://developers.postia.app/errors/validation_failed", err.type
      assert_equal "The request has invalid fields", err.title
      assert_equal "Validation failed", err.detail
      assert_equal "req_abc", err.request_id
      assert_equal 3, err.retry_after
      assert_equal [{ "field" => "text", "message" => "Too long" }], err.errors
    end
  end
end
