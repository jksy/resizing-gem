# frozen_string_literal: true

require 'test_helper'

module Resizing
  module CarrierWave
    module Storage
      class RemoteTest < Minitest::Test
        include FakeApiClientAssertions
        include ResizingTestConfiguration

        def setup
          configure_resizing

          model = TestModel.new
          @uploader = model.resizing_picture
          @storage = Remote.new(@uploader)
        end

        def teardown
          # NOP
        end

        # ブロック内で Resizing.post に渡されたオプションを記録する (リクエストはそのまま発行する)
        def capture_post_options(&block)
          posted = []
          original = Resizing.method(:post)
          spy = lambda do |file, options|
            posted << options
            original.call(file, options)
          end
          Resizing.stub(:post, spy, &block)
          posted
        end

        def test_storage_has_required_methods
          assert_respond_to @storage, :store!
          assert_respond_to @storage, :remove!
          assert_respond_to @storage, :cache!
          assert_respond_to @storage, :retrieve_from_cache!
          assert_respond_to @storage, :delete_dir!
          assert_respond_to @storage, :clean_cache!
        end

        def test_retrieve_from_cache_returns_nil_for_blank_identifier
          assert_nil @storage.retrieve_from_cache!(nil)
          assert_nil @storage.retrieve_from_cache!('')
        end

        def test_retrieve_from_cache_returns_file_without_request
          result = @storage.retrieve_from_cache!(IDENTIFIER)

          assert_instance_of Resizing::CarrierWave::Storage::File, result
          assert_equal IDENTIFIER, result.public_id.to_s
        end

        def test_delete_dir_does_nothing
          # Should not raise any exception
          assert_nil @storage.delete_dir!('/path/to/dir')
        end

        def test_clean_cache_does_nothing
          # Should not raise any exception
          assert_nil @storage.clean_cache!(3600)
        end

        def test_storage_initialization
          assert_instance_of Remote, @storage
        end

        def test_retrieve_returns_nil_for_blank_identifier
          result = @storage.retrieve!(nil)
          assert_nil result

          result = @storage.retrieve!('')
          assert_nil result
        end

        def test_retrieve_returns_file_for_valid_identifier
          identifier = '/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/14ea7aac-a194-4330-931f-6b562aec413d/v_8c5lEhDB5RT3PZp1Fn5PYGm9YVx_x0e'
          result = @storage.retrieve!(identifier)

          assert_instance_of Resizing::CarrierWave::Storage::File, result
          assert_equal identifier, result.public_id.to_s
        end

        IDENTIFIER = '/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/14ea7aac-a194-4330-931f-6b562aec413d/v_8c5lEhDB5RT3PZp1Fn5PYGm9YVx_x0e'

        def test_store_uploads_and_returns_file_with_public_id
          VCR.use_cassette 'carrier_wave_test/save', record: :none do
            file = @storage.store!(::File.open('test/data/images/sample1.jpg', 'r'))

            assert_instance_of Resizing::CarrierWave::Storage::File, file
            assert_equal IDENTIFIER, file.public_id.to_s
            assert_equal 'image/jpeg', file.content_type
          end

          assert_equal IDENTIFIER, @uploader.model.read_attribute(:resizing_picture)
        end

        def test_store_uploads_a_permanent_image
          posted = capture_post_options do
            VCR.use_cassette('carrier_wave_test/save', record: :none) do
              @storage.store!(::File.open('test/data/images/sample1.jpg', 'r'))
            end
          end

          assert_equal false, posted.first[:temporary]
        end

        def test_store_confirms_cached_file_instead_of_uploading_it
          cached = Resizing::CarrierWave::Storage::File.new(@uploader, IDENTIFIER)

          result = with_fake_api_client({ 'id' => IMAGE_ID }) do |fake|
            stored = @storage.store!(cached)
            assert_equal [IMAGE_ID], fake.confirmed_ids
            stored
          end

          assert_same cached, result
        end

        def test_cache_uploads_temporary_image
          # Resizing にはキャッシュ用のストレージがないので、一時画像としてアップロードする
          posted = capture_post_options do
            VCR.use_cassette 'carrier_wave_test/save', record: :none do
              file = @storage.cache!(::File.open('test/data/images/sample1.jpg', 'r'))

              assert_instance_of Resizing::CarrierWave::Storage::File, file
              assert_equal IDENTIFIER, file.public_id.to_s
            end
          end

          assert_equal true, posted.first[:temporary]
          assert_nil posted.first[:expires_in]
          assert_equal IDENTIFIER, @uploader.model.read_attribute(:resizing_picture)
        end

        def test_cache_sends_cache_expires_in_of_uploader
          storage = Remote.new(TestModelWithCacheExpiresIn.new.resizing_picture)

          posted = capture_post_options do
            VCR.use_cassette 'carrier_wave_test/save', record: :none do
              storage.cache!(::File.open('test/data/images/sample1.jpg', 'r'))
            end
          end

          assert_equal 3600, posted.first[:expires_in]
        end

        def test_retrieve_returns_new_file_instance_each_time
          first = @storage.retrieve!(IDENTIFIER)
          second = @storage.retrieve!(IDENTIFIER)

          refute_same first, second
          assert_equal first.public_id.to_s, second.public_id.to_s
        end

        IMAGE_ID = '14ea7aac-a194-4330-931f-6b562aec413d'
        OTHER_IDENTIFIER = '/projects/e06e710d-f026-4dcf-b2c0-eab0de8bb83f/upload/images/new-image-id-2222-2222-222222222222/v2'

        def test_remove_deletes_the_image_stored_in_the_model_column
          model = @uploader.model
          model.send(:write_attribute, :resizing_picture, IDENTIFIER)

          file = with_fake_api_client({ 'id' => IMAGE_ID }) do |fake|
            result = @storage.remove!(nil)
            assert_equal [IMAGE_ID], fake.deleted_ids
            result
          end

          assert_instance_of Resizing::CarrierWave::Storage::File, file
          assert_nil model.read_attribute(:resizing_picture)
        end

        def test_remove_accepts_a_carrier_wave_file_argument
          # CarrierWave が storage.remove!(file) 経由で呼ぶ場合も ArgumentError にならないこと
          model = @uploader.model
          model.send(:write_attribute, :resizing_picture, IDENTIFIER)

          with_fake_api_client({ 'id' => IMAGE_ID }) do |fake|
            file = @uploader.file
            result = @storage.remove!(file)

            assert_equal [IMAGE_ID], fake.deleted_ids
            assert_same file, result
          end

          assert_nil model.read_attribute(:resizing_picture)
        end

        def test_remove_deletes_the_given_file_not_the_current_column_value
          # 画像更新後に古い画像を消す場合: 削除対象は渡された file、カラムは新しい画像のまま
          model = @uploader.model
          model.send(:write_attribute, :resizing_picture, OTHER_IDENTIFIER)
          file = Resizing::CarrierWave::Storage::File.new(@uploader, IDENTIFIER)

          with_fake_api_client({ 'id' => IMAGE_ID }) do |fake|
            @storage.remove!(file)

            assert_equal [IMAGE_ID], fake.deleted_ids
          end

          assert_equal OTHER_IDENTIFIER, model.read_attribute(:resizing_picture)
        end

        def test_storage_is_subclass_of_carrierwave_abstract_storage
          assert Remote < ::CarrierWave::Storage::Abstract
          assert_same @uploader, @storage.uploader
        end
      end
    end
  end
end
