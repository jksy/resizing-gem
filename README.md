# Resizing

[![Gem Version](https://img.shields.io/gem/v/resizing.svg)](https://rubygems.org/gems/resizing)
[![test](https://github.com/jksy/resizing-gem/actions/workflows/test.yml/badge.svg)](https://github.com/jksy/resizing-gem/actions/workflows/test.yml)
[![codecov](https://codecov.io/gh/jksy/resizing-gem/graph/badge.svg)](https://codecov.io/gh/jksy/resizing-gem)

English | [日本語](README.ja.md)

Client and utilities for [Resizing](https://www.resizing.net/) - an image hosting and transformation service.

## Requirements

- Ruby 3.3.0 or later (tested against 3.3, 3.4, 4.0 and 4.1)
- Rails 8.0 or later for the CarrierWave integration (tested against 8.0 and 8.1)
- Faraday 1.x or 2.x (tested against 1.10 and the latest 2.x)
- CarrierWave 3.1 or later in the 3.x series for the CarrierWave integration (tested against 3.1)

The exact combinations exercised in CI are listed in `.github/workflows/test.yml`.
Support for a Ruby or Rails series that has reached upstream end-of-life, or for an older
major version of CarrierWave, may be dropped in a minor release; such changes are announced
in the release notes.

## Installation

Add this line to your application's Gemfile:

```ruby
gem 'resizing'
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install resizing

## Configuration

```ruby
Resizing.configure = {
  image_host: 'https://img.resizing.net',
  project_id: 'your-project-id',
  secret_token: 'your-secret-token'
}
```

`video_host` is deprecated because the video API has been discontinued. It is ignored
when given, and referring to `Configuration#video_host` or
`Configuration::DEFAULT_VIDEO_HOST` emits a warning. It will be removed in a future version.

### Retries

When a connection to Resizing cannot be opened (connection timeout, connection refused or a
DNS lookup failure), the request is retried. The request has not been sent at that point, so
every method is retried.

A read timeout or a connection lost while sending is retried for `#post`, `#confirm`, `#delete`
and `#metadata`. `#post` sends the same `Idempotency-Key` header on every attempt, so Resizing
registers the image only once, whether `temporary` is set or not. When an attempt arrives while
the earlier one is still uploading, Resizing answers 409 and `#post` waits for it a little longer
(up to 10 times). `#put` is not retried then, as the image could be updated twice.

When the retries run out, the same error as before is raised (`Faraday::ConnectionFailed`, or
`Resizing::APIError` for a timeout or a 409).

```ruby
Resizing.configure = {
  # ...
  max_retries: 2,       # retries after the first attempt (default: 2, 0 disables retries)
  retry_interval: 0.25  # waits between retry_interval and twice of it before each retry (default: 0.25 seconds)
}
```

By default `#post` makes a new key for each call. To have Resizing register an image only once
when your application calls `#post` again for the same upload (a retried job, for example), pass
your own key of up to 255 characters:

```ruby
client.post(file, content_type: 'image/jpeg', idempotency_key: "photo-#{photo.id}")
```

## Usage

### Basic Client Usage

```ruby
# Initialize client
client = Resizing::Client.new

# Upload image to resizing as a temporary image, then keep it
file = File.open('sample.jpg', 'r')
response = client.post(file, content_type: 'image/jpeg', temporary: true)
client.confirm(response['id'])
# => {
#      "id"=>"a4ed2bf0-a4cf-44fa-9c82-b53e581cb469",
#      "project_id"=>"098a2a0d-0000-0000-0000-000000000000",
#      "content_type"=>"image/jpeg",
#      "latest_version_id"=>"LJY5bxBF7Ryxfr5kC1F.63W8bzp3pcUm",
#      "latest_etag"=>"\"190143614e6c342637584f46f18f8c58\"",
#      "created_at"=>"2020-05-15T15:33:10.711Z",
#      "updated_at"=>"2020-05-15T15:33:10.711Z",
#      "url"=>"/projects/098a2a0d-0000-0000-0000-000000000000/upload/images/a4ed2bf0-a4cf-44fa-9c82-b53e581cb469"
#    }

# Generate transformation URL
image_id = response['id']
transformation_url = Resizing.url_from_image_id(image_id, nil, [{ w: 200, h: 300 }])
# => "https://img.resizing.net/projects/.../upload/images/.../w_200,h_300"
```

#### Temporary images

An image uploaded with `temporary: true` is deleted by Resizing at its `expires_at`
unless it is confirmed before then. `expires_in` is the number of seconds until it
expires (Resizing's default when omitted).

```ruby
response = client.post(file, content_type: 'image/jpeg', temporary: true, expires_in: 3600)
response['temporary']  # => true
response['expires_at'] # => "2020-05-15T16:33:10.711Z"

# Keep the image
client.confirm(response['id'])
```

Uploading a temporary image and confirming it once it is used (for example, after the record
that refers to it is saved) is the recommended way to upload: an image that is never used does not
remain. `#post` without `temporary` uploads an image that is kept without confirming it, and warns
that the default changes to `temporary: true` in 3.0.0 (see [Upgrading](#upgrading)).

A temporary image can be fetched and transformed like any other image until it expires.
Confirming an image that is already confirmed succeeds without changing it; confirming
an expired or deleted image raises `Resizing::APIError`.

### CarrierWave Integration

```ruby
class ImageUploader < CarrierWave::Uploader::Base
  include Resizing::CarrierWave

  version :list_smallest do
    process resize_to_fill: [200, 200]
  end
end

class User
  mount_uploader :image, ImageUploader
end
```

`process` declares the transformation applied when the browser fetches the image URL, so
the processors are never run as local image processing on upload.

The URL is built as in plain CarrierWave: the processes of the uploader apply to the image,
and a version adds its own processes after those of its parent.

```ruby
class ImageUploader < CarrierWave::Uploader::Base
  include Resizing::CarrierWave

  process resize_to_limit: [1000]

  version :thumb do
    process resize_to_fill: [200, 200]
  end
end

user.image.url         # => ".../<public_id>/c_limit,w_1000"
user.image.url(:thumb) # => ".../<public_id>/c_limit,w_1000/c_fill,w_200,h_200"
user.image.thumb.url   # => the same as user.image.url(:thumb)
```

The supported processes are `resize_to_limit`, `resize_to_fill`, `resize_to_fit` and
`transformation` (`{ quality:, format:, fetch_format: }`). The `if:` / `unless:` conditions of `process` are
honoured. When the column is blank, `url` returns `default_url` of the requested version, as
in plain CarrierWave.

**Unsupported CarrierWave features**

- Use `mount_uploader` with one public ID per column. `mount_uploaders` stores an array
  of identifiers, which the URL builder cannot parse as a single public ID.
- `process convert: 'webp'` is not supported and raises `NotImplementedError` when the
  URL is built. Use `process transformation: { format: 'webp' }` to request WebP in the
  URL (`f_webp`). This leaves the original upload unchanged.

**Difference from CarrierWave: conditions of `process`**

The `if:` / `unless:` conditions of `process` are checked every time `url` is called, not
on upload. If a condition calls a method that reads information of the file, such as
`file.content_type`, a request to the metadata API of Resizing is needed, which takes time
when many URLs are built (e.g. on a list page). `content_type` is `nil` when the API fails.
The `file` given to a condition is not the image file on your machine either, so a
condition that opens the image, such as `MiniMagick::Image.open(file.path)`, raises an
error every time `url` is called.

The uploader validations hooked on CarrierWave's `:cache` callbacks are checked before the
image is uploaded to Resizing:

```ruby
class ImageUploader < CarrierWave::Uploader::Base
  include Resizing::CarrierWave

  def extension_allowlist
    %w[jpg jpeg gif png]
  end

  def content_type_allowlist
    [%r{\Aimage/}]
  end

  def size_range
    0..(5 * 1024 * 1024)
  end
end
```

`extension_denylist` and `content_type_denylist` work the same way. A rejected file is not
uploaded, and the model becomes invalid with an error on the mounted column, as in plain
CarrierWave.

The extension checked by `extension_allowlist` / `extension_denylist` is derived from the
content type of the file whenever it is known, not from the file name. A file downloaded
from a Resizing URL (e.g. assigned through `remote_<column>_url=`) ends with the version
string, so its file name has no meaningful extension; the `Content-Type` of the response
is used instead. When the content type is unknown (`application/octet-stream`), the
extension of the file name is used as in plain CarrierWave.

Versions are not uploaded separately: a version only changes the transformation in the
generated URL, so a single upload backs every version.

#### Cache

Assigning a file to the mounted column uploads it to Resizing as a temporary image, and
saving the model confirms it. When the model is never saved, e.g. because a validation
fails, the image is left unconfirmed and Resizing deletes it when it expires, so no orphan
image is left behind.

When the transaction is rolled back, no image is left behind either: the image is confirmed
when the model is saved, before commit, and deleted when the transaction is rolled back.

The temporary image expires after Resizing's default period. Override `cache_expires_in`
(in seconds) to change it, e.g. when a form may be kept open for a long time:

```ruby
class ImageUploader < CarrierWave::Uploader::Base
  include Resizing::CarrierWave

  def cache_expires_in
    2.days.to_i
  end
end
```

##### Making uploads work across form redisplays

As in plain CarrierWave, send `<column>_cache` back with the form, so that the image does
not need to be uploaded again when the form is shown again after a validation error.
Permit it along with the column in the strong parameters, or it is dropped:

```erb
<%= form_with model: @user do |form| %>
  <%= form.file_field :image %>
  <%= form.hidden_field :image_cache %>
  <%= form.submit %>
<% end %>
```

```ruby
class UsersController < ApplicationController
  def create
    @user = User.new(user_params)
    if @user.save
      redirect_to @user
    else
      render :new, status: :unprocessable_entity
    end
  end

  private

  def user_params
    params.require(:user).permit(:image, :image_cache)
  end
end
```

`<column>_cache` returns the public id of the temporary image while it is not confirmed.
Only a temporary image of the configured project that has not expired is restored from
it; anything else (such as a confirmed image) is ignored, as CarrierWave ignores an
invalid cache name.

#### Removing images

The image is deleted from Resizing when CarrierWave removes the file:

| Operation | When the image is deleted |
|---|---|
| `remove_<column>!` | immediately |
| Assigning `nil` or `''` to the column | on save |
| Assigning another image | on save (the previous image) |

## Upgrading

### To 2.1.0

The CarrierWave integration now requires CarrierWave 3.1 or later. Upgrade CarrierWave
along with this gem, following
[its upgrade guide](https://github.com/carrierwaveuploader/carrierwave#upgrading-from-2x-or-earlier).
On CarrierWave 3.x, the images are deleted at different times:

- Assigning `nil` or `''` to the column deletes the image on save. It was ignored on
  CarrierWave 2.x, so leave the column unassigned to keep the image.
- `remove_<column>!` deletes the image immediately, not on save.

### To 2.0.0

The CarrierWave URLs are now built as in plain CarrierWave (see
[CarrierWave Integration](#carrierwave-integration)), which changes some URLs.

**The processes of the uploader itself are now applied.** They used to be ignored, and
only the processes inside a `version` block were added to the URL. Now they are added to
the URL of the image and of every version:

```ruby
class ImageUploader < CarrierWave::Uploader::Base
  include Resizing::CarrierWave

  process resize_to_limit: [1000] # ignored before 2.0.0

  version :thumb do
    process resize_to_fill: [200, 200]
  end
end

# before 2.0.0
user.image.url         # => ".../<public_id>/"
user.image.url(:thumb) # => ".../<public_id>/c_fill,w_200,h_200"

# 2.0.0
user.image.url         # => ".../<public_id>/c_limit,w_1000"
user.image.url(:thumb) # => ".../<public_id>/c_limit,w_1000/c_fill,w_200,h_200"
```

To keep the URLs as before, remove the processes outside `version` blocks. Removing them
does not change the URLs of the versions, as a version does not inherit the processes of
its parent uploader.

**`url` with several versions means a nested version.** `url(:large, :blur)` used to join
the transformations of the versions `large` and `blur`. It now means the version `blur`
defined inside `large`, as in CarrierWave, and raises `ArgumentError` when there is no such
version. To get the same URL, nest the version, or define a version with both processes:

```ruby
version :large do
  process resize_to_fill: [1000, 866]

  version :blur do
    process ... # added after the transformations of large
  end
end

user.image.url(:large, :blur) # => ".../<public_id>/c_fill,w_1000,h_866/<blur>"
```

Other changes:

- `model.image.thumb.url`, `versions[:thumb].url` and `serializable_hash` (`to_json`) now
  include the transformations of the version. They used to return the URL of the image
  without them.
- An unknown version raises `ArgumentError` instead of `RuntimeError`.
- `default_url` is called on the uploader of the requested version with the arguments of
  `url`, so `version_name` tells which version is asked for.
- The `if:` / `unless:` conditions of `process` are now honoured. They used to be ignored
  and the transformation was always added, so the URL loses the transformation when the
  condition is false. An exception raised in a condition now makes `url` and `to_json` fail.
- The public method `build_url` is removed.

#### `#post` without `temporary` is deprecated

`#post` without `temporary` warns once per process. In 3.0.0, the default changes to
`temporary: true`, and an image uploaded without `temporary` is deleted at its `expires_at`
unless it is confirmed. Pass `temporary` explicitly:

```ruby
# Recommended: upload a temporary image, and confirm it once it is used
response = client.post(file, content_type: 'image/jpeg', temporary: true)
client.confirm(response['id'])

# To keep the current behavior: the image is kept without confirming it
client.post(file, content_type: 'image/jpeg', temporary: false)
```

The CarrierWave integration already passes `temporary` and needs no change.

## Development

### Dev Container (recommended)

This repository ships a [Dev Container](https://containers.dev/) so that everyone develops
against the same Ruby / MySQL setup.

Requirements: Docker and either VS Code + the *Dev Containers* extension, or the
[`devcontainer` CLI](https://github.com/devcontainers/cli).

1. Open the repository in VS Code and run **Dev Containers: Reopen in Container**
   (or run `devcontainer up --workspace-folder .`).
2. `bundle install` and the MySQL wait are executed automatically by
   `.devcontainer/post-create.sh`.
3. Inside the container:

   ```console
   $ bundle exec rake test    # run the tests
   $ bundle exec rubocop      # run the linter
   $ bin/console              # interactive prompt
   ```

The container provides:

- Ruby managed by [rbenv](https://github.com/rbenv/rbenv), so the version can be changed
  from inside the container (see below)
- MySQL 8.4 with the `resizing_gem_test` database, matching CI
- `RAILS_VERSION` to test against another Rails version, matching the `RAILS_VERSION`
  switch in the `Gemfile` and in CI. Unset, the `Gemfile` picks the newest supported Rails
  (8.1)

Gems are installed into a named volume (`/usr/local/bundle`). `vendor/`, `.bundle/` and
`.ruby-lsp/` are kept on their own volumes so that Ruby artifacts generated on the host do
not leak into the container through the bind mount: `vendor/` holds gems whose native
extensions are built against the host's libraries, `.bundle/config` points `BUNDLE_PATH`
at it, and `.ruby-lsp/` records which gems the Ruby LSP extension has installed. The host
copies are left untouched.

#### Changing the Ruby version

Ruby 3.3.14 is installed when the image is built, and `.ruby-version` is honoured on
container creation. To switch to another version from inside the container:

```console
$ rbenv install 3.4.13
$ rbenv local 3.4.13    # writes .ruby-version (gitignored)
$ bundle install
```

`rbenv install` needs no `sudo`; the build dependencies are already in the image. To
change the version the image ships with, set the `RUBY_VERSION` build arg in
`.devcontainer/compose.yaml` and rebuild.

### Without a Dev Container

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake test` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

The tests need a MySQL server. `docker-compose.yml` in the repository root starts a
suitable one (`docker compose up -d mysql`).

Each test process creates its own database (`resizing_gem_test_<host>_<pid>`) and drops it
when the run finishes, so several test processes can share one MySQL server without
breaking each other's tables. Databases left behind by killed processes are cleaned up on
the next run.

The connection defaults to `root:secret@127.0.0.1:3306` and can be overridden with the
`MYSQL_HOST`, `MYSQL_PORT`, `MYSQL_USER` and `MYSQL_PASSWORD` environment variables.
Setting `MYSQL_DATABASE` uses that database as is and never drops it; in that case give
each concurrent test process a different name, otherwise they will overwrite each other's
tables.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and tags, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/jksy/resizing-gem.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
