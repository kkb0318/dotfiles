# Nix / Home Manager / nix-darwin

MacとWSL内の開発環境を管理する。パッケージはNixとHomebrew、プラグインはLazy / Fisherで管理する。

## セットアップ

Macでは通常の適用と `--packages-only` で、対象ユーザーのログインシェルを `/run/current-system/sw/bin/fish` に設定する。変更時は sudo を使う。適用後は新しいターミナルを開く。`--build-only` では変更しない。nix-darwin を削除する前に `chsh -s /bin/zsh` で戻す。

Nixをインストールし、`nix-command flakes`を有効にする。リポジトリを取得したら、`hosts/`のユーザー名・ホームディレクトリと、`flake.nix`のCPUアーキテクチャを環境に合わせる。

Macでは適用前に `id -u` と `id -g` を実行し、`darwin/<構成名>.nix` の `uid` と `gid` を既存アカウントに合わせる。nix-darwin は UID が異なる既存ユーザーの更新をスキップし、UID が一致するとシェルと主グループを設定する。既存の `/etc/shells` が競合する場合は、内容を確認して必要なシェルを `environment.shells` に追加し、nix-darwin の案内に従って元ファイルを退避する。

```sh
# ビルド確認
bash scripts/setup-nix.sh env1-mac --build-only

# パッケージ適用・設定配置・固定プラグインの復元
bash scripts/setup-nix.sh env1-mac
```

| 構成 | OS |
|---|---|
| `env1-mac` | macOS / Apple Silicon |
| `env2-mac` | macOS / Apple Silicon |
| `env3-wsl` | WSL / x86_64 Linux |
| `env4-wsl` | WSL / x86_64 Linux |

`config-links.json`に従い設定をチェックアウトへリンクする。別の設定がある場合は上書きせず停止する。適用後はFishを起動し直す。MacではFinder / Dock等のユーザー設定も適用する。WSLのログインシェルとWindowsホストは変更しない。

### Rectangle

Mac のセットアップ時に [modules/apps/rectangle/defaults.json](modules/apps/rectangle/defaults.json) の各キーを Home Manager で適用する。Rectangle の公式インポート用 JSON とは形式が異なる。起動中の場合は適用後に Rectangle を再起動する。

アプリで変更した設定を次回も使うには、Rectangle を終了し、リポジトリのルートで以下を実行する。バージョンや通知履歴なども含まれるため、差分を確認してからコミットする。

```sh
defaults export com.knollsoft.Rectangle - | plutil -convert json -o - - | python3 -m json.tool --sort-keys > home-manager/modules/apps/rectangle/defaults.json
git diff -- home-manager/modules/apps/rectangle/defaults.json
```

### 既存のHomebrewを移行する場合

通常は`autoMigrate = false`。通常のHomebrewが既にある場合はシステムの切り替え前に停止する。移行するとHomebrew本体がNix管理のものに置き換わる。

1. `brew tap`、`brew list --formula`、`brew list --cask`で現状を記録し、必要なデータをバックアップする。手動で配置した同名のアプリがある場合は競合することがあるため、一覧を確認する。
2. 移行を行うときだけ[darwin/homebrew.nix](darwin/homebrew.nix)の`autoMigrate`を一時的に`true`にして、対象の構成でセットアップを実行する。
3. 移行後は`autoMigrate = false`に戻す。この一時変更はコミットしない。`brew list --cask`で結果を確認する。

## パッケージの追加

- `modules/common.nix`: 全端末で使うパッケージと設定。
- `modules/env1-mac.nix`、`modules/env2-mac.nix`、`modules/env3-wsl.nix`、`modules/env4-wsl.nix`: 各環境固有のパッケージと設定。
- `modules/platforms/`: OS固有の設定。
- `hosts/`: 端末ごとの組み合わせとアカウント情報。
- [darwin/homebrew.nix](darwin/homebrew.nix) には全 Mac 共通の cask を追加する。
- Mac 固有の cask は [darwin/env1-mac.nix](darwin/env1-mac.nix) または [darwin/env2-mac.nix](darwin/env2-mac.nix) の `homebrew.casks` に追加する。

[flake.nix](flake.nix) の `checks` は `homeConfigs` と対応する `darwinConfigurations` から自動生成される。Mac の環境を追加するときは、同じ環境名で `darwin/<環境名>.nix` も作成する。

Homebrew から Nix に移行したコマンドは、Fish で `type -a <コマンド名>` を実行して参照先を確認する。

環境別ファイルの`home.packages`に追加すると、共通構成へ合成される。

```nix
{ pkgs, ... }: {
  home.packages = [ pkgs.google-cloud-sdk ];
}
```

Goやgoplsなどプロジェクトに依存するツールはプロジェクト別のFlakeで固定する。

## 更新と復元

```fish
update-nix env1-mac --build-only
update-nix env1-mac
update-nix  # 最後に適用した構成を使用
update-brew --dry-run  # MacでCaskの更新候補を確認
update-brew            # Tapとメタデータを更新し、対象のCaskを更新
update                 # Fisher / Lazyの固定版を復元
```

`update-nix`は既存の`flake.lock`からHome Managerと、Macではnix-darwin・Homebrew本体も適用する。TapとCaskのバージョンは固定しない。初回導入を含むプラグインの復元は次を使う。

```sh
python3 scripts/bootstrap-plugins.py --check
python3 scripts/bootstrap-plugins.py
```

プラグインは`fish/fish_plugins`と`nvim/lua/plugins/lazy-lock.json`のコミットへ固定する。Lazyの追加・削除時は取得元一覧`nvim/plugin-sources.json`も更新する。通常起動時の不足プラグイン取得とMasonの自動インストールは無効。

Neovimプラグインのネイティブビルドは自動実行しない。LuaSnipのjsregexpやMarkdown Previewなどは依存とビルド手順を別途確認する。Fisherのインストールフックは実行する。

NixのロールバックではCaskやプラグインは戻らない。プラグインは対応するGit revisionから復元する。Nix更新PRの3日待機と固定方法は[更新方針](../docs/updates.md)を参照。

旧セットアップからの対応状況とOS側の任意手順は[移行表](../docs/legacy-setup-migration.md)を参照。

## 検証

```sh
python3 -m unittest discover -s tests -p 'test_*.py'
bash scripts/setup-nix.sh env1-mac --build-only
```

Macでビルドと隔離環境でのプラグイン復元・起動を確認済み。WSLは構成評価までで、実機検証は未実施。
