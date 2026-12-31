# Resizing

[![Gem Version](https://img.shields.io/gem/v/resizing.svg)](https://rubygems.org/gems/resizing)
[![test](https://github.com/jksy/resizing-gem/actions/workflows/test.yml/badge.svg)](https://github.com/jksy/resizing-gem/actions/workflows/test.yml)
[![codecov](https://codecov.io/gh/jksy/resizing-gem/graph/badge.svg)](https://codecov.io/gh/jksy/resizing-gem)

[English](README.md) | 日本語

画像のホスティング・変換サービス [Resizing](https://www.resizing.net/) のクライアントとユーティリティです。

## 動作環境

- Ruby 3.3.0 以上（3.3、3.4、4.0、4.1 でテスト）
- CarrierWave 連携を使う場合は Rails 8.0 以上（8.0、8.1 でテスト）
- Faraday 1.x または 2.x（1.10 と最新の 2.x でテスト）
- CarrierWave 連携を使う場合は CarrierWave 3.1 以上の 3.x（3.1 でテスト）

CI でテストしている組み合わせは `.github/workflows/test.yml` を参照してください。
上流のサポートが終了した Ruby・Rails のシリーズと、CarrierWave の古いメジャーバージョンは、マイナーリリースでサポートを終了することがあります。その場合はリリースノートでお知らせします。

## インストール

アプリケーションの Gemfile に次の行を追加します。

```ruby
gem 'resizing'
```

続けて次を実行します。

    $ bundle install

または、直接インストールします。

    $ gem install resizing

## 設定

```ruby
Resizing.configure = {
  image_host: 'https://img.resizing.net',
  project_id: 'your-project-id',
  secret_token: 'your-secret-token'
}
```

`video_host` は動画 API の廃止にともない非推奨です。指定しても利用されず、`Configuration#video_host` や `Configuration::DEFAULT_VIDEO_HOST` を参照すると警告が出ます。将来のバージョンで削除します。

### リトライ

Resizing への接続を開けなかったとき(接続タイムアウト・接続拒否・名前解決の失敗)は、リクエストをリトライします。この時点ではリクエストは送られていないので、すべてのメソッドでリトライします。

読み取りタイムアウトや送信中の切断は、`#post`・`#confirm`・`#delete`・`#metadata` でリトライします。

- `#post` は、どの試行でも同じ `Idempotency-Key` ヘッダを送ります。`temporary` の指定にかかわらず、Resizing は画像を 1 回だけ登録します。
- 前の試行がまだアップロード中のときは、Resizing が 409 を返します。`#post` はその完了を少し長めに待ちます(最大 10 回)。
- `#put` はこの場合リトライしません。画像が二重に更新されることがあるためです。

リトライし尽くしたときは、これまでと同じ例外が上がります(`Faraday::ConnectionFailed`。タイムアウトと 409 は `Resizing::APIError`)。

```ruby
Resizing.configure = {
  # ...
  max_retries: 2,       # 初回のあとにリトライする回数(既定 2。0 でリトライしない)
  retry_interval: 0.25  # リトライ前に retry_interval〜その 2 倍の秒数だけ待つ(既定 0.25 秒)
}
```

`#post` は既定で呼び出しごとに新しいキーを作ります。アプリが同じアップロードのために `#post` を呼び直す場合(ジョブのリトライなど)は、255 文字以内のキーを渡すと 1 回だけ登録されます。

```ruby
client.post(file, content_type: 'image/jpeg', idempotency_key: "photo-#{photo.id}")
```

## 使い方

### クライアントの基本的な使い方

```ruby
# クライアントを初期化する
client = Resizing::Client.new

# 画像を一時画像として Resizing にアップロードし、確定する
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

# 変換用の URL を生成する
image_id = response['id']
transformation_url = Resizing.url_from_image_id(image_id, nil, [{ w: 200, h: 300 }])
# => "https://img.resizing.net/projects/.../upload/images/.../w_200,h_300"
```

#### 一時画像

`temporary: true` を指定してアップロードした画像は一時画像になり、期限（`expires_at`）までに確定しなければ Resizing が削除します。`expires_in` には期限までの秒数を指定します（省略すると Resizing の既定値）。

```ruby
response = client.post(file, content_type: 'image/jpeg', temporary: true, expires_in: 3600)
response['temporary']  # => true
response['expires_at'] # => "2020-05-15T16:33:10.711Z"

# 画像を残す
client.confirm(response['id'])
```

一時画像としてアップロードし、使うことが決まったら（画像を参照するレコードを保存した後など）確定する手順をおすすめします。使われなかった画像が残りません。`temporary` を指定しない `#post` は確定なしで残る画像をアップロードし、3.0.0 で既定が `temporary: true` に変わる旨の警告を出します（[アップグレード](#アップグレード)を参照）。

一時画像も、期限までは通常の画像と同じように取得・変換できます。確定済みの画像を確定しても何も変わらずに成功します。期限切れや削除済みの画像を確定しようとすると `Resizing::APIError` が発生します。

### CarrierWave 連携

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

`process` は、ブラウザが画像の URL を取得するときに適用する変換を宣言するものです。アップロード時にローカルで画像処理が実行されることはありません。

URL は通常の CarrierWave と同じ考え方で組み立てます。uploader の `process` は画像そのものに適用され、バージョンは親の変換のあとに自身の変換を加えます。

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
user.image.thumb.url   # => user.image.url(:thumb) と同じ
```

使える `process` は `resize_to_limit` / `resize_to_fill` / `resize_to_fit` / `transformation`（`{ quality:, format:, fetch_format: }`）です。`process` の `if:` / `unless:` 条件にも従います。カラムが空のときは、通常の CarrierWave と同じく、指定したバージョンの `default_url` を返します。

**対応していない CarrierWave の機能**

- `mount_uploader` を使い、1 カラムに 1 つの public ID を保存してください。`mount_uploaders`
  が保存する識別子の配列は、URL の生成時に単一の public ID として解析できません。
- `process convert: 'webp'` は未対応で、URL の生成時に `NotImplementedError` が発生します。
  WebP で配信するには `process transformation: { format: 'webp' }` を使ってください。
  URL に `f_webp` が付き、アップロードした元画像はそのまま残ります。

**CarrierWave との違い：`process` の条件**

`process` の `if:` / `unless:` の条件は、アップロード時ではなく、`url` を呼ぶたびに評価されます。条件の中で `file.content_type` などファイルの情報を取得するメソッドを呼ぶと、Resizing の metadata API へのリクエストが必要になるため、一覧画面など件数が多いと時間がかかります。API が失敗した場合、`content_type` は `nil` になります。また、条件に渡る `file` は手元にある画像ファイルではありません。そのため、`MiniMagick::Image.open(file.path)` のように画像を開いて判定する条件は、`url` を呼ぶたびに例外になります。

CarrierWave の `:cache` コールバックに登録される uploader のバリデーションは、画像を Resizing にアップロードする前にチェックされます。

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

`extension_denylist` と `content_type_denylist` も同じように働きます。拒否されたファイルはアップロードされず、通常の CarrierWave と同じく、マウントしたカラムにエラーが付いてモデルが無効になります。

`extension_allowlist` / `extension_denylist` でチェックする拡張子は、ファイルの Content-Type がわかる場合はファイル名ではなく Content-Type から決めます。Resizing の URL からダウンロードしたファイル（`remote_<column>_url=` で代入した場合など）はファイル名の末尾がバージョン文字列なので、ファイル名からは意味のある拡張子が取れません。そのため、レスポンスの `Content-Type` を使います。Content-Type が不明な場合（`application/octet-stream`）は、通常の CarrierWave と同じくファイル名の拡張子を使います。

バージョンごとに別々にアップロードすることはありません。バージョンは生成する URL の変換を変えるだけなので、1 回のアップロードですべてのバージョンをまかないます。

#### キャッシュ

マウントしたカラムにファイルを代入すると、Resizing に一時画像としてアップロードされ、モデルを保存すると確定します。バリデーションの失敗などでモデルが保存されなかった場合、画像は確定されず、期限が来ると Resizing が削除します。そのため、どこからも参照されない画像が残りません。

トランザクションがロールバックされた場合も画像は残りません。画像はモデルの保存時（コミット前）に確定し、ロールバックされると削除されます。

一時画像は Resizing の既定の期間で期限切れになります。フォームを長時間開いたままにすることがある場合などは、`cache_expires_in`（秒）を上書きして変更できます。

```ruby
class ImageUploader < CarrierWave::Uploader::Base
  include Resizing::CarrierWave

  def cache_expires_in
    2.days.to_i
  end
end
```

##### フォームの再表示でアップロードを引き継ぐ

通常の CarrierWave と同じく、フォームで `<column>_cache` を送り返すと、バリデーションエラーでフォームを再表示したときに画像をアップロードし直す必要がありません。strong parameters ではカラムと一緒に `<column>_cache` も permit してください。permit しないと値が捨てられます。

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

`<column>_cache` は、確定前の一時画像の public id を返します。復元されるのは、設定したプロジェクトの、期限切れでない一時画像だけです。それ以外（確定済みの画像など）は、CarrierWave が不正なキャッシュ名を扱うのと同じく無視されます。

#### 画像の削除

Resizing の画像は CarrierWave がファイルを削除するときに削除されます。

| 操作 | 画像を削除するタイミング |
|---|---|
| `remove_<column>!` | その場 |
| カラムに `nil` / `''` を代入 | 保存時 |
| 別の画像を代入 | 保存時（前の画像を削除） |

## アップグレード

### 2.1.0 へのアップグレード

CarrierWave 連携には CarrierWave 3.1 以上が必要になりました。[CarrierWave のアップグレード手順](https://github.com/carrierwaveuploader/carrierwave#upgrading-from-2x-or-earlier)に従って、この gem と一緒に CarrierWave も上げてください。CarrierWave 3.x では、画像を削除するタイミングが変わります。

- カラムに `nil` / `''` を代入すると、保存時に画像を削除します。CarrierWave 2.x では無視していました。画像を残すにはカラムに代入しないでください。
- `remove_<column>!` は、保存時ではなくその場で画像を削除します。

### 2.0.0 へのアップグレード

CarrierWave 連携の URL を、通常の CarrierWave と同じ考え方で組み立てるようにしました（[CarrierWave 連携](#carrierwave-連携)を参照）。これに伴い、一部の URL が変わります。

**uploader 直下の `process` が URL に反映されるようになりました。** 以前は無視され、`version` ブロック内の `process` だけが URL に付いていました。2.0.0 からは、元画像と全バージョンの URL に付きます。

```ruby
class ImageUploader < CarrierWave::Uploader::Base
  include Resizing::CarrierWave

  process resize_to_limit: [1000] # 2.0.0 より前は無視されていた

  version :thumb do
    process resize_to_fill: [200, 200]
  end
end

# 2.0.0 より前
user.image.url         # => ".../<public_id>/"
user.image.url(:thumb) # => ".../<public_id>/c_fill,w_200,h_200"

# 2.0.0
user.image.url         # => ".../<public_id>/c_limit,w_1000"
user.image.url(:thumb) # => ".../<public_id>/c_limit,w_1000/c_fill,w_200,h_200"
```

URL を以前と同じに保つには、`version` ブロックの外にある `process` を削除してください。バージョンは親の uploader の `process` を引き継がないので、削除してもバージョンの URL は変わりません。

**`url` に複数のバージョンを渡したときの意味が変わりました。** 以前の `url(:large, :blur)` は、バージョン `large` と `blur` の変換をつなげたものでした。2.0.0 からは CarrierWave と同じく「`large` の中に定義したバージョン `blur`」を意味し、そのようなバージョンがなければ `ArgumentError` になります。同じ URL にするには、バージョンを入れ子にするか、両方の `process` を持つバージョンを定義してください。

```ruby
version :large do
  process resize_to_fill: [1000, 866]

  version :blur do
    process ... # large の変換のあとに付く
  end
end

user.image.url(:large, :blur) # => ".../<public_id>/c_fill,w_1000,h_866/<blur の変換>"
```

その他の変更点:

- `model.image.thumb.url`・`versions[:thumb].url`・`serializable_hash`（`to_json`）にバージョンの変換が付くようになりました。以前は変換のない元画像の URL を返していました。
- 存在しないバージョンを指定したときの例外が、`RuntimeError` から `ArgumentError` になりました。
- `default_url` は、要求されたバージョンの uploader に対して `url` の引数付きで呼ばれます。`version_name` でどのバージョンが要求されたかがわかります。
- `process` の `if:` / `unless:` の条件に従うようになりました。以前は条件を無視して常に変換を付けていたので、条件が false になるレコードでは URL から変換が外れます。また、条件の中で例外が起きると、`url` や `to_json` も失敗します。
- 公開メソッド `build_url` を削除しました。

#### `temporary` を指定しない `#post` は非推奨になりました

`temporary` を指定しない `#post` は、プロセスごとに 1 回警告を出します。3.0.0 で既定が `temporary: true` に変わり、`temporary` を指定せずにアップロードした画像は、確定しなければ期限（`expires_at`）で削除されるようになります。`temporary` を明示してください。

```ruby
# おすすめ: 一時画像としてアップロードし、使うことが決まったら確定する
response = client.post(file, content_type: 'image/jpeg', temporary: true)
client.confirm(response['id'])

# 今までどおりにする場合: 確定しなくても画像が残る
client.post(file, content_type: 'image/jpeg', temporary: false)
```

CarrierWave 連携は `temporary` を指定済みなので、変更は要りません。

## 開発

### Dev Container（推奨）

全員が同じ Ruby / MySQL 環境で開発できるよう、このリポジトリには [Dev Container](https://containers.dev/) を用意しています。

必要なもの：Docker と、VS Code + *Dev Containers* 拡張機能、または [`devcontainer` CLI](https://github.com/devcontainers/cli)。

1. VS Code でリポジトリを開き、**Dev Containers: Reopen in Container** を実行します
   （または `devcontainer up --workspace-folder .` を実行します）。
2. `bundle install` と MySQL の起動待ちは `.devcontainer/post-create.sh` が自動で行います。
3. コンテナ内で次を実行します。

   ```console
   $ bundle exec rake test    # テストを実行する
   $ bundle exec rubocop      # Lint を実行する
   $ bin/console              # 対話的なプロンプト
   ```

コンテナには次のものが用意されています。

- [rbenv](https://github.com/rbenv/rbenv) で管理する Ruby。コンテナ内でバージョンを切り替えられます（後述）
- CI と同じ、`resizing_gem_test` データベースを持つ MySQL 8.4
- 別の Rails バージョンでテストするための `RAILS_VERSION`。`Gemfile` と CI の `RAILS_VERSION` の切り替えと同じものです。指定しない場合、`Gemfile` は最新のサポート対象 Rails（8.1）を選びます

gem は名前付きボリューム（`/usr/local/bundle`）にインストールされます。`vendor/`、`.bundle/`、`.ruby-lsp/` はそれぞれ専用のボリュームに置き、ホストで生成された Ruby の成果物がバインドマウント経由でコンテナに入り込まないようにしています。`vendor/` にはホストのライブラリに対してネイティブ拡張をビルドした gem が入り、`.bundle/config` は `BUNDLE_PATH` をそこに向け、`.ruby-lsp/` には Ruby LSP 拡張機能がインストールした gem が記録されるためです。ホスト側のファイルには手を加えません。

#### Ruby のバージョンを変える

イメージのビルド時に Ruby 3.3.14 がインストールされ、コンテナ作成時には `.ruby-version` に従います。コンテナ内で別のバージョンに切り替えるには次を実行します。

```console
$ rbenv install 3.4.13
$ rbenv local 3.4.13    # .ruby-version を書き込む（gitignore 済み）
$ bundle install
```

`rbenv install` に `sudo` は不要で、ビルドに必要な依存関係はイメージに入っています。イメージに入れる Ruby のバージョンを変える場合は、`.devcontainer/compose.yaml` のビルド引数 `RUBY_VERSION` を変えてリビルドします。

### Dev Container を使わない場合

リポジトリをチェックアウトしたら、`bin/setup` を実行して依存関係をインストールします。その後 `rake test` でテストを実行します。`bin/console` で、試しながら使える対話的なプロンプトも起動できます。

テストには MySQL サーバーが必要です。リポジトリ直下の `docker-compose.yml` で適切なものを起動できます（`docker compose up -d mysql`）。

テストプロセスはそれぞれ専用のデータベース（`resizing_gem_test_<host>_<pid>`）を作成し、実行が終わると削除します。そのため、複数のテストプロセスが 1 つの MySQL サーバーを共有しても、互いのテーブルを壊しません。強制終了したプロセスが残したデータベースは、次回の実行時に掃除されます。

接続先の既定値は `root:secret@127.0.0.1:3306` で、環境変数 `MYSQL_HOST`、`MYSQL_PORT`、`MYSQL_USER`、`MYSQL_PASSWORD` で上書きできます。`MYSQL_DATABASE` を指定すると、そのデータベースをそのまま使い、削除もしません。その場合、並行して実行するテストプロセスにはそれぞれ別の名前を付けてください。同じ名前だと互いのテーブルを上書きしてしまいます。

この gem をローカルマシンにインストールするには `bundle exec rake install` を実行します。新しいバージョンをリリースするには、`version.rb` のバージョン番号を更新してから `bundle exec rake release` を実行します。バージョンの git タグが作成され、git のコミットとタグが push され、`.gem` ファイルが [rubygems.org](https://rubygems.org) に公開されます。

## コントリビュート

バグ報告やプルリクエストは GitHub（https://github.com/jksy/resizing-gem ）で受け付けています。

## ライセンス

この gem は [MIT License](https://opensource.org/licenses/MIT) のもとでオープンソースとして公開しています。
