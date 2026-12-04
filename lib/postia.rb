# frozen_string_literal: true

require_relative "postia/client"

module Postia
  VERSION = "1.1.0"

  # Raised when the Postia API returns a 4xx or 5xx response (RFC 9457 Problem Details).
  class Error < StandardError
    attr_reader :status, :type, :title, :detail, :request_id, :errors, :retry_after, :raw_body

    def initialize(
      message = nil,
      status: nil,
      type: nil,
      title: nil,
      detail: nil,
      request_id: nil,
      errors: nil,
      retry_after: nil,
      raw_body: nil
    )
      @status = status
      @type = type
      @title = title
      @detail = detail
      @request_id = request_id
      @errors = errors || []
      @retry_after = retry_after
      @raw_body = raw_body
      super(message || build_message)
    end

    private

    def build_message
      parts = []
      parts << "[#{status}]" if status
      parts << (title || detail || "Postia API request failed")
      parts << "- #{detail}" if title && detail && detail != title
      parts << "(request_id: #{request_id})" if request_id
      if errors.is_a?(Array) && !errors.empty?
        formatted = errors.map { |e| e.is_a?(Hash) ? "#{e["field"]}: #{e["message"]}" : e.to_s }
        parts << "[#{formatted.join("; ")}]"
      end
      parts.join(" ")
    end
  end
end
