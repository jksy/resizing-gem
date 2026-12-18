# frozen_string_literal: true

require 'net/http'

module Resizing
  module HttpClientable
    USER_AGENT = "resizing-gem/#{Resizing::VERSION} (ruby #{RUBY_VERSION}; faraday #{Faraday::VERSION})".freeze

    # Raised before any byte of the request is sent, so retrying cannot duplicate a request.
    # ECONNRESET / EPIPE are left out because they also happen in the middle of sending a body.
    CONNECT_ERRORS = [
      Net::OpenTimeout,
      Errno::ECONNREFUSED,
      Errno::EHOSTUNREACH,
      Errno::ENETUNREACH,
      Errno::EADDRNOTAVAIL,
      SocketError
    ].freeze

    def http_client
      @http_client ||= Faraday.new(headers: { 'User-Agent' => USER_AGENT }) do |builder|
        builder.options[:open_timeout] = config.open_timeout
        builder.options[:timeout] = config.response_timeout
        builder.request :multipart
        builder.request :url_encoded
        builder.adapter Faraday.default_adapter
      end
    end

    # Pass resendable: true only for requests that are harmless to process twice: a request that
    # timed out may already have been processed by the server.
    def handle_faraday_error(resendable: false)
      retries = 0
      begin
        yield
      rescue Faraday::ConnectionFailed, Faraday::TimeoutError => e
        if retries < config.max_retries && retryable_error?(e, resendable)
          retries += 1
          wait_before_retry
          retry
        end
        raise unless e.is_a?(Faraday::TimeoutError)

        handle_timeout_error e
      end
    end

    def handle_timeout_error(error)
      raise APIError, "TimeoutError: #{error.inspect}"
    end

    private

    def retryable_error?(error, resendable)
      resendable || connect_error?(error)
    end

    def connect_error?(error)
      return false unless error.is_a?(Faraday::ConnectionFailed)

      cause = error.wrapped_exception || error.cause
      CONNECT_ERRORS.any? { |klass| cause.is_a?(klass) }
    end

    # Jitter keeps clients that failed at the same moment from reconnecting all at once.
    def wait_before_retry
      sleep(config.retry_interval * (1 + rand))
    end
  end
end
