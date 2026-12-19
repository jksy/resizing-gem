# frozen_string_literal: true

require 'test_helper'

module Resizing
  class ClientTest < Minitest::Test
    include ResizingTestConfiguration

    def teardown
      # NOP
    end

    def test_is_initialized
      Resizing.configure = configuration_template

      client = Resizing::Client.new
      assert(!client.config.nil?)
      assert_equal(client.config, Resizing.configure)
    end

    def test_is_initialized_with_configuration
      config = Resizing::Configuration.new(configuration_template)
      client = Resizing::Client.new(config)
      assert(!client.config.nil?)
      assert_equal(client.config, config)
    end

    def test_is_postable_with_filename
      Resizing.configure = configuration_template

      client = Resizing::Client.new
      VCR.use_cassette 'client/post', record: :once do
        r = client.post('test/data/images/sample1.jpg', content_type: 'image/jpeg')
        assert_equal(r['id'], '87263920-2081-498e-a107-9625f4fde01b')
        assert_equal(r['project_id'], Resizing.configure.project_id)
        assert_equal(r['content_type'], 'image/jpeg')
        assert(!r['latest_version_id'].nil?)
        assert(!r['latest_etag'].nil?)
        assert(!r['created_at'].nil?)
        assert(!r['updated_at'].nil?)
        assert_equal(r['public_id'], '/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/87263920-2081-498e-a107-9625f4fde01b/vHg9VFvdI6HRzLFbV495VdwVmHIspLRCo')
        assert_equal(r['filename'], 'sample1.jpg')
      end
    end

    def test_is_unpostable_with_filename
      Resizing.configure = configuration_template

      client = Resizing::Client.new
      VCR.use_cassette 'client/post', record: :once do
        assert_raises ArgumentError do
          client.post('file_is_not_exists', content_type: 'image/jpeg')
        end
      end
    end

    def test_is_postable_with_file
      Resizing.configure = configuration_template

      client = Resizing::Client.new
      VCR.use_cassette 'client/post', record: :once do
        f = File.open('test/data/images/sample1.jpg', 'r')
        r = client.post(f, content_type: 'image/jpeg')
        assert_equal(r['id'], '87263920-2081-498e-a107-9625f4fde01b')
        assert_equal(r['project_id'], Resizing.configure.project_id)
        assert_equal(r['content_type'], 'image/jpeg')
        assert(!r['latest_version_id'].nil?)
        assert(!r['latest_etag'].nil?)
        assert(!r['created_at'].nil?)
        assert(!r['updated_at'].nil?)
        assert_equal(r['public_id'], '/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/87263920-2081-498e-a107-9625f4fde01b/vHg9VFvdI6HRzLFbV495VdwVmHIspLRCo')
        assert_equal(r['filename'], 'sample1.jpg')
      end
    end

    def test_is_timeout_with_post_method
      Resizing.configure = configuration_template.merge(project_id: 'timeout_project_id')

      client = Resizing::Client.new
      f = File.open('test/data/images/sample1.jpg', 'r')
      assert_raises Resizing::APIError do
        client.post(f, content_type: 'image/jpeg')
      end
    end

    def test_is_putable_file
      Resizing.configure = configuration_template

      client = Resizing::Client.new
      VCR.use_cassette 'client/put', record: :once do
        f = File.open('test/data/images/sample1.jpg', 'r')
        name = 'AWEaewfAreaweFAFASfwe'
        r = nil
        capture_io { r = client.put(name, f, content_type: 'image/jpeg') }
        assert_equal(r['id'], name)
        assert_equal(r['project_id'], Resizing.configure.project_id)
        assert_equal(r['content_type'], 'image/jpeg')
        assert(!r['latest_version_id'].nil?)
        assert(!r['latest_etag'].nil?)
        assert(!r['created_at'].nil?)
        assert(!r['updated_at'].nil?)
        assert_equal(
          r['public_id'],
          "/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/#{name}/vfztekhN_WoeXo8ZkCZ4i5jcQvmPpZewR"
        )
      end
    end

    def test_is_timeout_with_put_method
      Resizing.configure = configuration_template.merge(project_id: 'timeout_project_id')

      client = Resizing::Client.new
      name = 'AWEaewfAreaweFAFASfwe'
      f = File.open('test/data/images/sample1.jpg', 'r')

      capture_io do
        assert_raises Resizing::APIError do
          _r = client.put(name, f, content_type: 'image/jpeg')
        end
      end
    end

    def test_raise_error
      Resizing.configure = configuration_template

      client = Resizing::Client.new
      VCR.use_cassette 'client/error', record: :once do
        f = File.open('test/data/images/empty_file.jpg', 'r')
        assert_raises Resizing::APIError do
          client.post(f, content_type: 'image/jpeg')
        end
      end
    end

    def test_handleable_response_body_from_resizing
      Resizing.configure = configuration_template

      client = Resizing::Client.new
      VCR.use_cassette 'client/error', record: :once do
        f = File.open('test/data/images/empty_file.jpg', 'r')

        response = nil

        begin
          client.post(f, content_type: 'image/jpeg')
        rescue Resizing::APIError => e
          response = e.decoded_body
        end
        assert_equal response, { 'error' => 'Magick::ImageMagickError', 'message' => 'invalid image format found' }
      end
    end

    def test_get_the_metadata
      # TODO

      Resizing.configure = configuration_template

      client = Resizing::Client.new
      VCR.use_cassette 'client/metadata', record: :once do
        name = '87263920-2081-498e-a107-9625f4fde01b'
        r = client.metadata(name)
        # r.body
        # {
        #   "id":"87263920-2081-498e-a107-9625f4fde01b",
        #   "project_id":"e06e710d-f026-4dcf-b2c0-eab0de8bb83f",
        #   "content_type":"image/jpeg",
        #   "latest_version_id":"Hg9VFvdI6HRzLFbV495VdwVmHIspLRCo",
        #   "latest_etag":"\"5766f95a7f28e6a53dd6fd179bf03a32\"",
        #   "size":848590,
        #   "created_at":"2020-10-11T05:02:25.912Z",
        #   "updated_at":"2020-10-11T05:02:25.912Z",
        #   "filename":"sample1.jpg",
        #   "width":4032,
        #   "height":3016,
        #   "format":"jpeg",
        #   "version":"Hg9VFvdI6HRzLFbV495VdwVmHIspLRCo",
        #   "public_id":"/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/87263920-2081-498e-a107-9625f4fde01b/vHg9VFvdI6HRzLFbV495VdwVmHIspLRCo"
        # }

        assert_equal(r['id'], name)
        assert_equal(r['project_id'], Resizing.configure.project_id)
        assert_equal(r['content_type'], 'image/jpeg')
        assert_equal(r['latest_version_id'], 'Hg9VFvdI6HRzLFbV495VdwVmHIspLRCo')
        assert_equal(r['latest_etag'], '"5766f95a7f28e6a53dd6fd179bf03a32"')
        assert_equal(r['created_at'], '2020-10-11T05:02:25.912Z')
        assert_equal(r['updated_at'], '2020-10-11T05:02:25.912Z')
        assert_equal(r['width'], 4032)
        assert_equal(r['height'], 3016)
        assert_equal(r['format'], 'jpeg')
        assert_equal(r['version'], 'Hg9VFvdI6HRzLFbV495VdwVmHIspLRCo')
        assert_equal(
          r['public_id'],
          '/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/87263920-2081-498e-a107-9625f4fde01b/vHg9VFvdI6HRzLFbV495VdwVmHIspLRCo'
        )
      end
    end

    def test_get_raises_not_implemented_error
      Resizing.configure = configuration_template
      client = Resizing::Client.new

      assert_raises NotImplementedError do
        client.get('some_image_id')
      end
    end

    def test_post_raises_error_without_content_type
      Resizing.configure = configuration_template
      client = Resizing::Client.new

      assert_raises ArgumentError do
        client.post('test/data/images/sample1.jpg', {})
      end
    end

    def test_post_raises_error_with_invalid_io
      Resizing.configure = configuration_template
      client = Resizing::Client.new

      assert_raises ArgumentError do
        client.post(12_345, content_type: 'image/jpeg')
      end
    end

    def test_put_raises_error_without_content_type
      Resizing.configure = configuration_template
      client = Resizing::Client.new

      capture_io do
        assert_raises ArgumentError do
          client.put('image_id', 'test/data/images/sample1.jpg', {})
        end
      end
    end

    # ============================================================
    # 偽 HTTP クライアントを使ったリクエスト内容・レスポンス処理のテスト
    # VCR カセットでは表現しづらい (URL, ヘッダ, multipart パラメータ, 異常系ステータス) を検証する
    # ============================================================

    # Faraday::Connection の代わりに使う偽クライアント
    # 発行されたリクエスト (メソッド, URL, パラメータ, ヘッダ) を記録し、あらかじめ設定したレスポンスを返す
    class FakeHttpClient
      FakeRequest = Struct.new(:headers)
      FakeResponse = Struct.new(:status, :body)

      attr_reader :requests

      # errors are raised one per request, in order, before the response is returned.
      # statuses are returned one per request, in order, before falling back to status.
      def initialize(status: 200, body: '{}', respond_with_nil: false, errors: [], statuses: [])
        @response = respond_with_nil ? nil : FakeResponse.new(status, body)
        @requests = []
        @errors = errors.dup
        @statuses = statuses.dup
      end

      %i[post put delete get].each do |verb|
        define_method(verb) do |url, params = nil, &block|
          request = FakeRequest.new({})
          block&.call(request)
          @requests << { method: verb, url: url, params: params, headers: request.headers,
                         image_content: read_image(params) }
          raise @errors.shift unless @errors.empty?
          return FakeResponse.new(@statuses.shift, @response.body) unless @statuses.empty?

          @response
        end
      end

      def last_request
        @requests.last
      end

      private

      # Reads the file part to its end, as sending the request does.
      def read_image(params)
        return nil unless params.is_a?(Hash) && params[:image]

        # FilePart opens a path in text mode; compare bytes, not encodings.
        params[:image].read&.b
      end
    end

    def client_with_fake_http(config: {}, **fake_options)
      Resizing.configure = configuration_template.merge(retry_interval: 0).merge(config)
      client = Resizing::Client.new
      fake = FakeHttpClient.new(**fake_options)
      client.instance_variable_set(:@http_client, fake)
      [client, fake]
    end

    def base_url
      "#{configuration_template[:image_host]}/projects/#{configuration_template[:project_id]}/upload/images"
    end

    def sample_path
      'test/data/images/sample1.jpg'
    end

    def not_found_body(image_id)
      %({"error":"ActiveRecord::RecordNotFound","message":"Upload::Image##{image_id} not found(no record)"})
    end

    def forbidden_body
      '{"error":"AuthenticatableSecretToken::SecretTokenError","message":"invalid token is found"}'
    end

    def open_timeout_error
      Faraday::ConnectionFailed.new(Net::OpenTimeout.new('execution expired'))
    end

    def read_timeout_error
      Faraday::TimeoutError.new(Net::ReadTimeout.new('Net::ReadTimeout'))
    end

    # ============================================================
    # 接続エラー時のリトライ
    # ============================================================

    def test_post_retries_when_connection_could_not_be_opened
      client, fake = client_with_fake_http(body: '{"id":"posted"}', errors: [open_timeout_error])

      result = client.post(sample_path, content_type: 'image/jpeg')

      assert_equal 2, fake.requests.size
      assert_equal({ 'id' => 'posted' }, result)
    end

    def in_progress_body
      '{"error":"Upload::IdempotencyKey::InProgressError","message":"still in progress"}'
    end

    def idempotency_keys(fake)
      fake.requests.map { |request| request[:headers]['Idempotency-Key'] }
    end

    def test_post_sends_an_idempotency_key
      client, fake = client_with_fake_http(body: '{"id":"posted"}')

      client.post(sample_path, content_type: 'image/jpeg')

      assert_match(/\A\h{8}-\h{4}-\h{4}-\h{4}-\h{12}\z/, fake.last_request[:headers]['Idempotency-Key'])
    end

    def test_post_uses_a_new_idempotency_key_for_each_call
      client, fake = client_with_fake_http(body: '{"id":"posted"}')

      2.times { client.post(sample_path, content_type: 'image/jpeg') }

      assert_equal 2, idempotency_keys(fake).uniq.size
    end

    def test_post_sends_the_given_idempotency_key
      client, fake = client_with_fake_http(body: '{"id":"posted"}')

      client.post(sample_path, content_type: 'image/jpeg', idempotency_key: 'order-1-photo')

      assert_equal 'order-1-photo', fake.last_request[:headers]['Idempotency-Key']
    end

    def test_post_retries_on_read_timeout_with_the_same_idempotency_key
      client, fake = client_with_fake_http(body: '{"id":"posted"}', errors: [read_timeout_error])

      result = client.post(sample_path, content_type: 'image/jpeg')

      assert_equal({ 'id' => 'posted' }, result)
      assert_equal 2, fake.requests.size
      assert_equal 1, idempotency_keys(fake).uniq.size
    end

    def test_post_retries_while_the_first_request_is_still_in_progress
      client, fake = client_with_fake_http(body: '{"id":"posted"}', errors: [read_timeout_error],
                                           statuses: [409, 409])

      result = client.post(sample_path, content_type: 'image/jpeg')

      assert_equal({ 'id' => 'posted' }, result)
      assert_equal 4, fake.requests.size
      assert_equal 1, idempotency_keys(fake).uniq.size
    end

    def test_post_raises_api_error_when_the_upload_stays_in_progress
      client, fake = client_with_fake_http(status: 409, body: in_progress_body)

      assert_raises(Resizing::APIError) { client.post(sample_path, content_type: 'image/jpeg') }
      assert_equal 1 + Resizing::HttpClientable::CONFLICT_RETRIES, fake.requests.size
    end

    def test_post_does_not_retry_in_progress_when_retries_are_disabled
      client, fake = client_with_fake_http(config: { max_retries: 0 }, status: 409, body: in_progress_body)

      assert_raises(Resizing::APIError) { client.post(sample_path, content_type: 'image/jpeg') }
      assert_equal 1, fake.requests.size
    end

    def test_put_does_not_retry_on_read_timeout
      client, fake = client_with_fake_http(errors: [read_timeout_error])

      capture_io do
        assert_raises(Resizing::APIError) { client.put('img-1', sample_path, content_type: 'image/jpeg') }
      end
      assert_equal 1, fake.requests.size
    end

    def test_post_sends_the_whole_file_again_on_retry
      client, fake = client_with_fake_http(errors: [read_timeout_error])

      client.post(sample_path, content_type: 'image/jpeg')

      expected = File.binread(sample_path)
      sent = fake.requests.map { |request| request[:image_content] }
      assert_equal [expected, expected], sent
    end

    def test_post_resends_from_the_position_the_io_was_given_at
      client, fake = client_with_fake_http(errors: [read_timeout_error])
      io = StringIO.new('headerbody')
      io.read(6)

      client.post(io, content_type: 'image/jpeg', filename: 'a.jpg')

      sent = fake.requests.map { |request| request[:image_content] }
      assert_equal %w[body body], sent
    end

    # An IO-like object needs only read and rewind to be uploaded.
    class RewindableReader
      def initialize(content)
        @io = StringIO.new(content)
      end

      def read(*args)
        @io.read(*args)
      end

      def rewind
        @io.rewind
      end
    end

    def test_post_rewinds_io_without_pos_on_retry
      client, fake = client_with_fake_http(errors: [read_timeout_error])

      client.post(RewindableReader.new('body'), content_type: 'image/jpeg', filename: 'a.jpg')

      sent = fake.requests.map { |request| request[:image_content] }
      assert_equal %w[body body], sent
    end

    def test_confirm_retries_on_read_timeout
      # Confirming an image that is already confirmed succeeds.
      client, fake = client_with_fake_http(body: '{"id":"img-1"}', errors: [read_timeout_error])

      assert_equal({ 'id' => 'img-1' }, client.confirm('img-1'))
      assert_equal 2, fake.requests.size
    end

    def test_delete_retries_on_read_timeout
      client, fake = client_with_fake_http(body: '{"id":"img-1"}', errors: [read_timeout_error])

      assert_equal({ 'id' => 'img-1' }, client.delete('img-1'))
      assert_equal 2, fake.requests.size
    end

    def test_metadata_retries_on_read_timeout
      client, fake = client_with_fake_http(body: '{"id":"img-1"}', errors: [read_timeout_error])

      assert_equal({ 'id' => 'img-1' }, client.metadata('img-1'))
      assert_equal 2, fake.requests.size
    end

    def test_metadata_raises_api_error_when_read_timeout_persists
      client, fake = client_with_fake_http(errors: Array.new(3) { read_timeout_error })

      assert_raises(Resizing::APIError) { client.metadata('img-1') }
      assert_equal 3, fake.requests.size
    end

    def test_post_sends_multipart_image_to_upload_url_with_auth_header
      client, fake = client_with_fake_http(body: '{"id":"posted"}')

      Timecop.freeze do
        result = client.post(sample_path, content_type: 'image/jpeg')

        request = fake.last_request
        assert_equal :post, request[:method]
        assert_equal "#{base_url}/", request[:url]
        assert_equal client.config.generate_auth_header, request[:headers]['X-ResizingToken']

        part = request[:params][:image]
        assert_instance_of Faraday::Multipart::FilePart, part
        assert_equal 'image/jpeg', part.content_type
        assert_equal 'sample1.jpg', part.original_filename

        assert_equal({ 'id' => 'posted' }, result)
      end
    end

    def test_post_does_not_send_temporary_params_by_default
      client, fake = client_with_fake_http

      client.post(sample_path, content_type: 'image/jpeg')

      assert_equal %i[image], fake.last_request[:params].keys
    end

    def with_implicit_temporary_warning_reset
      Resizing::Client.implicit_temporary_warned = false
      yield
    ensure
      Resizing::Client.implicit_temporary_warned = true
    end

    def test_post_warns_once_when_temporary_is_not_given
      client, = client_with_fake_http(body: '{"id":"posted"}')

      with_implicit_temporary_warning_reset do
        _, first = capture_io { client.post(sample_path, content_type: 'image/jpeg') }
        _, second = capture_io { client.post(sample_path, content_type: 'image/jpeg') }

        assert_includes first, 'temporary: true in 3.0.0'
        assert_empty second
      end
    end

    def test_post_does_not_warn_when_temporary_is_given
      client, = client_with_fake_http(body: '{"id":"posted"}')

      with_implicit_temporary_warning_reset do
        _, err = capture_io do
          client.post(sample_path, content_type: 'image/jpeg', temporary: true)
          client.post(sample_path, content_type: 'image/jpeg', temporary: false)
        end

        assert_empty err
      end
    end

    def test_post_sends_temporary_param
      client, fake = client_with_fake_http

      client.post(sample_path, content_type: 'image/jpeg', temporary: true)

      params = fake.last_request[:params]
      assert_equal 'true', params[:temporary]
      refute params.key?(:expires_in)
    end

    def test_post_sends_expires_in_param_in_seconds
      client, fake = client_with_fake_http

      client.post(sample_path, content_type: 'image/jpeg', temporary: true, expires_in: 2.hours)

      assert_equal '7200', fake.last_request[:params][:expires_in]
    end

    def test_post_ignores_expires_in_without_temporary
      client, fake = client_with_fake_http

      client.post(sample_path, content_type: 'image/jpeg', temporary: false, expires_in: 3600)

      assert_equal %i[image], fake.last_request[:params].keys
    end

    def test_confirm_sends_put_request_to_confirm_url_with_auth_header
      client, fake = client_with_fake_http(body: '{"id":"img-1","temporary":false,"expires_at":null}')

      result = client.confirm('img-1')

      request = fake.last_request
      assert_equal :put, request[:method]
      assert_equal "#{base_url}/img-1/confirm", request[:url]
      assert_nil request[:params]
      assert_match(/\Av1,\d+,[0-9a-f]{64}\z/, request[:headers]['X-ResizingToken'])
      assert_equal({ 'id' => 'img-1', 'temporary' => false, 'expires_at' => nil }, result)
    end

    def test_confirm_raises_api_error_on_not_found
      # 存在しない・期限切れ・削除済みの画像は確定できない
      client, = client_with_fake_http(status: 404, body: not_found_body('img-1'))

      error = assert_raises(Resizing::APIError) { client.confirm('img-1') }

      assert_equal 'ActiveRecord::RecordNotFound', error.decoded_body['error']
    end

    def test_confirm_raises_api_error_when_response_is_nil
      client, = client_with_fake_http(respond_with_nil: true)

      assert_raises(Resizing::APIError) { client.confirm('img-1') }
    end

    def test_post_uses_filename_option_over_path_basename
      client, fake = client_with_fake_http

      client.post(sample_path, content_type: 'image/jpeg', filename: 'renamed.jpg')

      assert_equal 'renamed.jpg', fake.last_request[:params][:image].original_filename
    end

    def test_post_accepts_io_like_object
      client, fake = client_with_fake_http
      io = StringIO.new(File.binread(sample_path))

      client.post(io, content_type: 'image/png', filename: 'from_io.png')

      part = fake.last_request[:params][:image]
      assert_same io, part.io
      assert_equal 'image/png', part.content_type
      assert_equal 'from_io.png', part.original_filename
    end

    def test_post_accepts_created_status
      client, = client_with_fake_http(status: 201, body: '{"id":"created"}')

      assert_equal({ 'id' => 'created' }, client.post(sample_path, content_type: 'image/jpeg'))
    end

    def test_post_raises_api_error_with_server_message_on_error_status
      client, = client_with_fake_http(status: 403, body: forbidden_body)

      error = assert_raises(Resizing::APIError) { client.post(sample_path, content_type: 'image/jpeg') }

      assert_equal 'invalid token is found', error.message
      assert_equal JSON.parse(forbidden_body), error.decoded_body
    end

    def test_post_raises_api_error_on_not_found
      client, = client_with_fake_http(status: 404, body: not_found_body('x'))

      assert_raises(Resizing::APIError) { client.post(sample_path, content_type: 'image/jpeg') }
    end

    def test_post_raises_api_error_with_status_code_when_body_is_not_json
      client, = client_with_fake_http(status: 502, body: '<html>Bad Gateway</html>')

      error = assert_raises(Resizing::APIError) { client.post(sample_path, content_type: 'image/jpeg') }

      assert_equal 'invalid http status code 502', error.message
      assert_equal({}, error.decoded_body)
    end

    def test_post_raises_api_error_when_response_is_nil
      client, = client_with_fake_http(respond_with_nil: true)

      error = assert_raises(Resizing::APIError) { client.post(sample_path, content_type: 'image/jpeg') }
      assert_equal 'No response is returned', error.message
    end

    def test_put_sends_multipart_image_to_image_url_with_auth_header
      client, fake = client_with_fake_http(body: '{"id":"img-1"}')

      result = nil
      capture_io { result = client.put('img-1', sample_path, content_type: 'image/jpeg') }

      request = fake.last_request
      assert_equal :put, request[:method]
      assert_equal "#{base_url}/img-1", request[:url]
      assert_match(/\Av1,\d+,[0-9a-f]{64}\z/, request[:headers]['X-ResizingToken'])
      part = request[:params][:image]
      assert_instance_of Faraday::Multipart::FilePart, part
      assert_equal 'image/jpeg', part.content_type
      assert_equal 'sample1.jpg', part.original_filename
      assert_equal({ 'id' => 'img-1' }, result)
    end

    def test_put_raises_api_error_on_error_status
      client, = client_with_fake_http(status: 403, body: forbidden_body)

      error = nil
      capture_io do
        error = assert_raises(Resizing::APIError) { client.put('img-1', sample_path, content_type: 'image/jpeg') }
      end
      assert_equal 'invalid token is found', error.message
    end

    def test_put_raises_error_with_invalid_io
      Resizing.configure = configuration_template
      client = Resizing::Client.new

      capture_io do
        assert_raises ArgumentError do
          client.put('image_id', 12_345, content_type: 'image/jpeg')
        end
      end
    end

    def test_put_warns_deprecation
      client, = client_with_fake_http(body: '{"id":"img-1"}')

      _out, err = capture_io { client.put('img-1', sample_path, content_type: 'image/jpeg') }

      assert_includes err, Resizing::Client::DEPRECATED_PUT_MESSAGE
    end

    def test_delete_sends_delete_request_to_image_url_with_auth_header
      client, fake = client_with_fake_http(body: '{"id":"img-1"}')

      result = client.delete('img-1')

      request = fake.last_request
      assert_equal :delete, request[:method]
      assert_equal "#{base_url}/img-1", request[:url]
      assert_match(/\Av1,\d+,[0-9a-f]{64}\z/, request[:headers]['X-ResizingToken'])
      assert_equal({ 'id' => 'img-1' }, result)
    end

    def test_delete_returns_error_body_without_raising_on_not_found
      client, = client_with_fake_http(status: 404, body: not_found_body('img-1'))

      result = client.delete('img-1')

      assert_equal 'ActiveRecord::RecordNotFound', result['error']
    end

    def test_delete_raises_api_error_on_other_error_status
      client, = client_with_fake_http(status: 403, body: forbidden_body)

      error = assert_raises(Resizing::APIError) { client.delete('img-1') }
      assert_equal 'invalid token is found', error.message
    end

    def test_delete_raises_api_error_when_response_is_nil
      client, = client_with_fake_http(respond_with_nil: true)

      assert_raises(Resizing::APIError) { client.delete('img-1') }
    end

    def test_metadata_sends_get_request_to_metadata_url_with_auth_header
      client, fake = client_with_fake_http(body: '{"id":"img-1","width":100}')

      result = client.metadata('img-1')

      request = fake.last_request
      assert_equal :get, request[:method]
      assert_equal "#{base_url}/img-1/metadata", request[:url]
      assert_match(/\Av1,\d+,[0-9a-f]{64}\z/, request[:headers]['X-ResizingToken'])
      assert_equal({ 'id' => 'img-1', 'width' => 100 }, result)
    end

    def test_metadata_returns_error_body_without_raising_on_not_found_by_default
      client, = client_with_fake_http(status: 404, body: not_found_body('img-1'))

      result = client.metadata('img-1')

      assert_equal 'ActiveRecord::RecordNotFound', result['error']
    end

    def test_metadata_raises_api_error_on_not_found_when_requested
      client, = client_with_fake_http(status: 404, body: not_found_body('img-1'))

      error = assert_raises(Resizing::APIError) { client.metadata('img-1', when_not_found: :raise) }

      assert_equal 'Upload::Image#img-1 not found(no record)', error.message
      assert_equal 'ActiveRecord::RecordNotFound', error.decoded_body['error']
    end

    def test_metadata_raises_api_error_on_other_error_status
      client, = client_with_fake_http(status: 500, body: 'Internal Server Error')

      error = assert_raises(Resizing::APIError) { client.metadata('img-1') }
      assert_equal 'invalid http status code 500', error.message
    end

    def test_metadata_raises_api_error_when_response_is_nil
      client, = client_with_fake_http(respond_with_nil: true)

      assert_raises(Resizing::APIError) { client.metadata('img-1') }
    end

    # ============================================================
    # VCR カセットを使った delete / timeout のテスト
    # ============================================================

    def test_is_deletable
      # client/delete.yml は別プロジェクト ID で記録されている
      Resizing.configure = configuration_template.merge(project_id: '098a2a0d-c387-4135-a071-1254d6d7e70a')
      client = Resizing::Client.new
      image_id = '28c49144-c00d-4cb5-8619-98ce95977b9c'

      VCR.use_cassette 'client/delete', record: :none do
        r = client.delete(image_id)

        assert_equal image_id, r['id']
        assert_equal '098a2a0d-c387-4135-a071-1254d6d7e70a', r['project_id']
        assert_equal(
          "/projects/098a2a0d-c387-4135-a071-1254d6d7e70a/upload/images/#{image_id}/v1Id850__tqNsnoGWWUibtIBZ5NgjV45M",
          r['public_id']
        )
      end
    end

    def test_is_timeout_with_delete_method
      Resizing.configure = configuration_template.merge(project_id: 'timeout_project_id')
      client = Resizing::Client.new

      assert_raises Resizing::APIError do
        client.delete('some_image_id')
      end
    end

    def test_is_timeout_with_confirm_method
      Resizing.configure = configuration_template.merge(project_id: 'timeout_project_id')

      client = Resizing::Client.new
      assert_raises Resizing::APIError do
        client.confirm('img-1')
      end
    end

    def test_is_timeout_with_metadata_method
      Resizing.configure = configuration_template.merge(project_id: 'timeout_project_id')
      client = Resizing::Client.new

      assert_raises Resizing::APIError do
        client.metadata('some_image_id')
      end
    end

    # ============================================================
    # 設定の受け渡し
    # ============================================================

    def test_is_initialized_with_hash
      client = Resizing::Client.new(configuration_template)

      assert_equal Resizing::Configuration.new(configuration_template), client.config
    end

    def test_each_client_instance_keeps_its_own_configuration
      Resizing.configure = configuration_template
      other = Resizing::Client.new(configuration_template.merge(project_id: 'other-project'))

      assert_equal 'other-project', other.config.project_id
      assert_equal configuration_template[:project_id], Resizing::Client.new.config.project_id
    end

    def test_client_uses_configuration_at_instantiation
      Resizing.configure = configuration_template
      client = Resizing::Client.new

      # インスタンス生成後にグローバル設定を差し替えても既存クライアントには影響しない
      Resizing.configure = configuration_template.merge(project_id: 'replaced-project')

      assert_equal configuration_template[:project_id], client.config.project_id
    end
  end
end
