# CLAUDE.md — resizing-gem

[Resizing](https://www.resizing.net/) の Ruby クライアント gem（rubygems.org に `resizing` として公開）。

## 開発環境

devcontainer（`.devcontainer/`）を用意してある。VS Code の "Reopen in Container"、または `devcontainer up --workspace-folder .` で、Ruby・MySQL・`bundle install` まで揃った状態になる。compose のプロジェクト名はチェックアウトのフォルダ名から決まる（`<フォルダ名>_devcontainer`）ので、git worktree ごとに別のコンテナと MySQL が立つ。gem や MySQL のデータの volume も worktree ごとに分かれる（使い終わった worktree の分は `docker compose -p <フォルダ名>_devcontainer -f .devcontainer/compose.yaml down -v` で消す）。

Ruby は rbenv 管理で `.ruby-version` に従う。別バージョンを試す場合はコンテナ内で `rbenv install <version>` → `rbenv local <version>` → `bundle install`（sudo 不要）。イメージに焼くバージョンを変える場合は `.devcontainer/compose.yaml` の `RUBY_VERSION` を変更してリビルドする。

devcontainer を使わない場合はテスト用に MySQL を自前で起動する（`docker compose up -d mysql`）。接続先は `MYSQL_HOST` / `MYSQL_PORT` / `MYSQL_USER` / `MYSQL_PASSWORD` で上書きでき、既定は `root:secret@127.0.0.1:3306`。

データベースはテストプロセスごとに `resizing_gem_test_<ホスト識別子>_<pid>` を作成し、終了時に破棄する（並行実行しても壊れないようにするため。強制終了で残ったものは次回実行時に掃除する）。`MYSQL_DATABASE` を指定した場合はそのデータベースをそのまま使い破棄もしないので、並行実行するときは名前を分ける。

## テスト・Lint

外部 API 呼び出しは `test/vcr/` のカセットを使い、実 API を叩くテストは追加しない。

```bash
bundle exec rake ci                                         # RuboCop + テスト（push 前チェックと同じ）
bundle exec rake test                                       # 全件
bundle exec ruby -Itest -Ilib test/resizing/client_test.rb  # 単一ファイル
RAILS_VERSION=8.0 bundle exec rake test                     # Rails バージョンを変えて実行（既定は 8.1）
CARRIERWAVE_VERSION=3.1 bundle exec rake test              # CarrierWave を変えて実行（既定は最新。切り替えたら先に bundle install）
bundle exec rubocop
```

ローカルで実行できない場合、確認は CI に任せてよい。テストは `.github/workflows/test.yml`（Ruby 3.3〜4.1 × Rails 8.0〜8.1）、RuboCop は `.github/workflows/lint.yml`（Ruby 3.3）で走る。

## push 前チェック

`git push` すると `git-hooks/pre-push` が `bundle exec rake ci`（RuboCop + テスト）を実行し、失敗した時点で push を中断する。**CI が落ちる前に気づくための仕組みなので、`--no-verify` で飛ばさないこと**（飛ばした場合はその旨を報告する）。

有効化はクローンごとに一度だけ必要で、`bin/setup` が `git config core.hooksPath git-hooks` を設定する。設定済みかは `git config core.hooksPath` で確認できる（worktree でも設定は共有される）。

```bash
bin/setup                        # bundle install + git hooks の有効化
PRE_PUSH_SKIP_TESTS=1 git push   # RuboCop だけにしてテストを省く
```

チェックは gem が入っている環境で走る。`bundle check` が通る環境（devcontainer の中、または `bundle install` 済みのホスト）ならそのまま、通らなければそのチェックアウト用に起動した devcontainer の中で実行する（コンテナの `devcontainer.local_folder` ラベルで探すので、別の worktree のコンテナは使わない）。見つからなければ `devcontainer up --workspace-folder .` を促して中断する。

## PR 運用

- `master` に直接 push しない。feature ブランチ（`claude/` プレフィックス可）から PR を出す
- **PR には種別ラベルを必ず 1 つ付ける**（`enhancement` / `improvement` / `bug` / `security` / `documentation` / `housekeeping` / `breaking change` のいずれか）。リリースノートのカテゴリ分け（`.github/release.yml`）に使われる
  - `improvement` は gem の機能改善。CI・開発環境の整備など利用者に見えない変更は `housekeeping`
  - バージョンバンプだけの PR には `release` を付ける（リリースノートから除外される）
  - `ruby` / `tests` / `github_actions` / `documentation` / `dependencies` は `.github/labeler.yml` で自動付与される。種別ラベルは自動では付かない。fork からの PR では動かないので、すべて手で付ける
- Issue 番号は PR タイトルに含めず、PR 説明に `Closes #N` と書く
- 公開 API を変える場合は `breaking change` ラベルを付け、README も更新する。利用者側で対応が要る変更は、README（英・日）の「アップグレード」節に、バージョン未定の見出し（`### To x.x.x (unreleased)` / `### x.x.x へのアップグレード（未リリース）`）で移行方法を書く

## リリース手順

1. `lib/resizing/version.rb` を更新する PR に `release` ラベルを付けてマージする。README（英・日）の「アップグレード」節に未リリースの項目があれば、同じ PR で `x.x.x` をリリースするバージョンに置き換え、見出しの `(unreleased)` / `（未リリース）` を外す
2. `master` で `bundle exec rake release`（rubygems.org への公開と `v<version>` タグの push）
3. GitHub の Releases で該当タグを選び、"Generate release notes" で本文を生成して公開する

`CHANGELOG.md` は v0.8.2 で更新を止めており、リリースノートは GitHub Releases に一本化している。

### 旧バージョン系列のリリース

旧系列への修正は保守用ブランチ `release/v<major>.<minor>.x`（例 `release/v1.3.x`）で行う。積極的には保守しておらず、必要になったときだけ使う。

1. 保守用ブランチがなければ、その系列の最新タグから作る（`git branch release/v1.2.x v1.2.2` → push）
2. `master` にマージした修正を cherry-pick し、保守用ブランチ向けの PR を出す。バージョンバンプも同じ手順で、`release` ラベルを付けた PR にする
3. 保守用ブランチで `bundle exec rake release`
4. GitHub の Releases で、"Previous tag" にその系列のひとつ前のタグを指定して "Generate release notes" を実行する。**"Set as the latest release" は外す**（最新版の表示が旧系列に変わらないようにするため）

## 言語ルール

| 場所 | 言語 |
|------|------|
| コミットメッセージ | 英語（Issue 番号は含めない） |
| ソースコード内コメント | 英語 |
| PR タイトル・説明 | 日本語 |
| コードレビューコメント | 日本語 |
| 人間とのやり取り全般 | 日本語 |
