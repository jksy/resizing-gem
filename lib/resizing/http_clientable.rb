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

    # A 409 means the first upload sent with the same Idempotency-Key is still running, which can
    # take as long as the response timeout, so it is waited for longer than other errors.
    CONFLICT_RETRIES = 10
    CONFLICT_WAIT_FACTOR = 4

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
    def handle_faraday_error(resendable: false, retry_on_conflict: false)
      retries = 0
      conflicts = 0
      loop do
        response = yield
        return response unless retry_on_conflict && conflict_retryable?(response, conflicts)

        conflicts += 1
        wait_before_retry(CONFLICT_WAIT_FACTOR)
      rescue Faraday::ConnectionFailed, Faraday::TimeoutError => e
        raise_faraday_error(e) unless retries < config.max_retries && retryable_error?(e, resendable)

        retries += 1
        wait_before_retry
      end
    end

    def handle_timeout_error(error)
      raise APIError, "TimeoutError: #{error.inspect}"
    end

    private

    def raise_faraday_error(error)
      raise error unless error.is_a?(Faraday::TimeoutError)

      handle_timeout_error error
    end

    def conflict_retryable?(response, conflicts)
      config.max_retries.positive? && conflicts < CONFLICT_RETRIES &&
        response&.status == Resizing::Constants::HTTP_STATUS_CONFLICT
    end

    def retryable_error?(error, resendable)
      resendable || connect_error?(error)
    end

    def connect_error?(error)
      return false unless error.is_a?(Faraday::ConnectionFailed)

      cause = error.wrapped_exception || error.cause
      CONNECT_ERRORS.any? { |klass| cause.is_a?(klass) }
    end

    # Jitter keeps clients that failed at the same moment from reconnecting all at once.
    def wait_before_retry(factor = 1)
      sleep(config.retry_interval * factor * (1 + rand))
    end
  end
end
