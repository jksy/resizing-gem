# frozen_string_literal: true

module Resizing
  module HttpClientable
    USER_AGENT = "resizing-gem/#{Resizing::VERSION} (ruby #{RUBY_VERSION}; faraday #{Faraday::VERSION})".freeze

    def http_client
      @http_client ||= Faraday.new(headers: { 'User-Agent' => USER_AGENT }) do |builder|
        builder.options[:open_timeout] = config.open_timeout
        builder.options[:timeout] = config.response_timeout
        builder.request :multipart
        builder.request :url_encoded
        builder.adapter Faraday.default_adapter
      end
    end

    def handle_faraday_error
      yield
    rescue Faraday::TimeoutError => e
      handle_timeout_error e
    end

    def handle_timeout_error(error)
      raise APIError, "TimeoutError: #{error.inspect}"
    end
  end
end
