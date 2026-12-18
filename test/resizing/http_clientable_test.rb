# frozen_string_literal: true

require 'test_helper'

module Resizing
  class HttpClientableTest < Minitest::Test
    class TestClient
      include HttpClientable

      def initialize(**options)
        @options = options
      end

      def config
        @config ||= Configuration.new(
          image_host: 'https://image.example.com',
          project_id: 'test_project',
          secret_token: 'test_token',
          retry_interval: 0,
          **@options
        )
      end
    end

    def setup
      @client = TestClient.new
    end

    def teardown
      # NOP
    end

    def test_http_client_initialization
      http_client = @client.http_client

      assert_instance_of Faraday::Connection, http_client
    end

    def test_user_agent_includes_gem_ruby_and_faraday_versions
      expected = "resizing-gem/#{Resizing::VERSION} (ruby #{RUBY_VERSION}; faraday #{Faraday::VERSION})"

      assert_equal expected, HttpClientable::USER_AGENT
    end

    def test_http_client_sends_user_agent
      assert_equal HttpClientable::USER_AGENT, @client.http_client.headers['User-Agent']
    end

    def test_http_client_has_open_timeout
      http_client = @client.http_client

      assert_equal @client.config.open_timeout, http_client.options[:open_timeout]
    end

    def test_http_client_has_response_timeout
      http_client = @client.http_client

      assert_equal @client.config.response_timeout, http_client.options[:timeout]
    end

    def test_http_client_is_cached
      http_client1 = @client.http_client
      http_client2 = @client.http_client

      assert_equal http_client1.object_id, http_client2.object_id
    end

    def test_handle_faraday_error_yields_block
      result = @client.handle_faraday_error { 'test_result' }

      assert_equal 'test_result', result
    end

    def test_handle_faraday_error_catches_timeout_error
      assert_raises Resizing::APIError do
        @client.handle_faraday_error do
          raise Faraday::TimeoutError, 'timeout'
        end
      end
    end

    def test_handle_timeout_error_raises_api_error
      error = Faraday::TimeoutError.new('test timeout')

      assert_raises Resizing::APIError do
        @client.handle_timeout_error(error)
      end
    end

    def test_handle_timeout_error_message_includes_error_info
      error = Faraday::TimeoutError.new('test timeout')

      begin
        @client.handle_timeout_error(error)
      rescue Resizing::APIError => e
        assert_includes e.message, 'TimeoutError'
      end
    end

    def test_http_client_uses_multipart_and_url_encoded_request_middleware
      handlers = @client.http_client.builder.handlers

      assert_includes handlers, Faraday::Multipart::Middleware
      assert_includes handlers, Faraday::Request::UrlEncoded
    end

    def test_handle_faraday_error_does_not_rescue_other_faraday_errors
      # Faraday errors other than TimeoutError propagate as is once retries run out.
      assert_raises Faraday::ConnectionFailed do
        @client.handle_faraday_error { raise Faraday::ConnectionFailed, 'connection refused' }
      end
    end

    # Failures before the connection is open: nothing has been sent, so any method can be retried.
    def connect_errors
      [
        Net::OpenTimeout.new('execution expired'),
        Errno::ECONNREFUSED.new,
        Errno::EHOSTUNREACH.new,
        Errno::ENETUNREACH.new,
        Errno::EADDRNOTAVAIL.new,
        SocketError.new('getaddrinfo: Name or service not known')
      ]
    end

    # Failures that can also happen while the request is being sent.
    def errors_after_sending
      [
        Faraday::ConnectionFailed.new(Errno::ECONNRESET.new),
        Faraday::ConnectionFailed.new(Errno::EPIPE.new),
        Faraday::ConnectionFailed.new(Net::HTTPBadResponse.new('wrong status line')),
        Faraday::TimeoutError.new(Net::ReadTimeout.new('Net::ReadTimeout'))
      ]
    end

    def failing_then_succeeding(errors)
      attempts = 0
      result = @client.handle_faraday_error(**yield) do
        attempts += 1
        raise errors[attempts - 1] if attempts <= errors.size

        :ok
      end
      [result, attempts]
    end

    def test_retries_connect_errors_even_when_not_idempotent
      connect_errors.each do |cause|
        result, attempts = failing_then_succeeding([Faraday::ConnectionFailed.new(cause)]) { {} }

        assert_equal :ok, result, cause.class.name
        assert_equal 2, attempts, cause.class.name
      end
    end

    def test_does_not_retry_errors_after_sending_when_not_idempotent
      errors_after_sending.each do |error|
        attempts = 0
        assert_raises(Faraday::Error, Resizing::APIError) do
          @client.handle_faraday_error do
            attempts += 1
            raise error
          end
        end
        assert_equal 1, attempts, error.inspect
      end
    end

    def test_retries_errors_after_sending_when_idempotent
      errors_after_sending.each do |error|
        result, attempts = failing_then_succeeding([error]) { { idempotent: true } }

        assert_equal :ok, result, error.inspect
        assert_equal 2, attempts, error.inspect
      end
    end

    def test_gives_up_after_max_retries_and_raises_the_last_error
      error = Faraday::ConnectionFailed.new(Errno::ECONNREFUSED.new)
      attempts = 0

      raised = assert_raises(Faraday::ConnectionFailed) do
        @client.handle_faraday_error do
          attempts += 1
          raise error
        end
      end

      assert_same error, raised
      assert_equal 1 + Configuration::DEFAULT_MAX_RETRIES, attempts
    end

    def test_raises_api_error_when_timeout_persists_on_idempotent_request
      attempts = 0

      assert_raises(Resizing::APIError) do
        @client.handle_faraday_error(idempotent: true) do
          attempts += 1
          raise Faraday::TimeoutError, 'timeout'
        end
      end
      assert_equal 1 + Configuration::DEFAULT_MAX_RETRIES, attempts
    end

    def test_max_retries_can_be_configured
      client = TestClient.new(max_retries: 4)
      attempts = 0

      assert_raises(Faraday::ConnectionFailed) do
        client.handle_faraday_error do
          attempts += 1
          raise Faraday::ConnectionFailed, Errno::ECONNREFUSED.new
        end
      end
      assert_equal 5, attempts
    end

    def test_no_retry_when_max_retries_is_zero
      client = TestClient.new(max_retries: 0)
      attempts = 0

      assert_raises(Faraday::ConnectionFailed) do
        client.handle_faraday_error do
          attempts += 1
          raise Faraday::ConnectionFailed, Errno::ECONNREFUSED.new
        end
      end
      assert_equal 1, attempts
    end

    def test_waits_between_retry_interval_and_twice_of_it_before_each_retry
      client = TestClient.new(retry_interval: 0.25)
      waits = []
      attempts = 0

      client.stub(:sleep, ->(seconds) { waits << seconds }) do
        assert_raises(Faraday::ConnectionFailed) do
          client.handle_faraday_error do
            attempts += 1
            raise Faraday::ConnectionFailed, Errno::ECONNREFUSED.new
          end
        end
      end

      assert_equal Configuration::DEFAULT_MAX_RETRIES, waits.size
      waits.each { |seconds| assert_includes 0.25..0.5, seconds }
    end

    def test_retry_with_net_http_adapter_after_connection_refused
      server = TCPServer.new('127.0.0.1', 0)
      port = server.addr[1]
      server.close
      attempts = 0
      client = TestClient.new(image_host: "http://127.0.0.1:#{port}")

      VCR.turned_off(ignore_cassettes: true) do
        assert_raises(Faraday::ConnectionFailed) do
          client.handle_faraday_error do
            attempts += 1
            client.http_client.get("#{client.config.image_host}/")
          end
        end
      end
      assert_equal 1 + Configuration::DEFAULT_MAX_RETRIES, attempts
    end

    def test_handle_faraday_error_does_not_rescue_non_faraday_errors
      assert_raises RuntimeError do
        @client.handle_faraday_error { raise 'unexpected' }
      end
    end

    def test_handle_timeout_error_message_includes_original_message
      error = Faraday::TimeoutError.new('execution expired')

      raised = assert_raises(Resizing::APIError) { @client.handle_timeout_error(error) }
      assert_includes raised.message, 'execution expired'
    end
  end
end
