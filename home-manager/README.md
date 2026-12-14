# Nix / Home Manager / nix-darwin

MacとWSL内の開発環境を管理する。Fish・Herdr・Neovim本体はNix、プラグインはLazy / Fisherで管理する。

## セットアップ

Nixをインストールし、`nix-command flakes`を有効にする。リポジトリを取得したら、`hosts/`のユーザー名・ホームディレクトリと、`flake.nix`のCPUアーキテクチャを環境に合わせる。

Macでは先に[Homebrewの移行とCask一覧](#macのhomebrew)を確認する。リポジトリのルートで一般ユーザーとして実行する。

```sh
# ビルド確認
bash scripts/setup-nix.sh personal-mac --build-only

# パッケージ適用・設定配置・固定プラグインの復元
bash scripts/setup-nix.sh personal-mac
```

| 構成 | OS | 用途 |
|---|---|---|
| `personal-mac` | macOS / Apple Silicon | 私用 |
| `work-mac` | macOS / Apple Silicon | 社用 |
| `personal-wsl` | WSL / x86_64 Linux | 私用 |
| `work-wsl` | WSL / x86_64 Linux | 社用 |

`config-links.json`に従い設定をチェックアウトへリンクする。別の設定がある場合は上書きせず停止する。適用後はFishを起動し直す。MacではFinder / Dock等のユーザー設定も適用する。ログインシェルとWindowsホストは変更しない。

## MacのHomebrew

MacではHome Managerと同じアカウントでnix-darwinを構成する。`--build-only`は両方をビルドし、設定適用やアプリのインストールは行わない。通常の適用ではロックした`darwin-rebuild`がシステムの切り替え時に`sudo`を使う。nix-darwinはNixデーモンやシステムのシェル設定も管理する。WSLではHome Managerだけを適用する。

[darwin/homebrew.nix](darwin/homebrew.nix)で共通・私用・社用のCaskを編集する。

| 構成 | 導入するアプリ |
|---|---|
| 両方 | Ghostty、Visual Studio Code、Raycast、Contexts、CleanShot X、Rectangle |
| 私用のみ | Tailscale（`tailscale-app`）、ChatGPT |
| 社用のみ | 追加なし |

新規Macではnix-homebrewがHomebrew本体を導入する。適用時に不足しているCaskをインストールし、既存のCaskのアップグレードや宣言外のアプリの削除は行わない。リストから外したアプリも残る。

### 既存のHomebrewを移行する場合

通常は`autoMigrate = false`。通常のHomebrewが既にある場合はシステムの切り替え前に停止する。移行するとHomebrew本体がNix管理のものに置き換わる。

1. `brew tap`、`brew list --formula`、`brew list --cask`で現状を記録し、必要なデータをバックアップする。手動で配置した同名のアプリがある場合は競合することがあるため、一覧を確認する。
2. 移行を行うときだけ[darwin/homebrew.nix](darwin/homebrew.nix)の`autoMigrate`を一時的に`true`にして、対象の構成でセットアップを実行する。
3. 移行後は`autoMigrate = false`に戻す。この一時変更はコミットしない。`brew list --cask`で結果を確認する。

## パッケージの追加

- `modules/common.nix`: 全端末で使うパッケージと設定。
- `modules/work.nix`: 社用のみの追加。
- `modules/personal.nix`: 私用のみの追加。
- `modules/platforms/`: OS固有の設定。
- `hosts/`: 端末ごとの組み合わせとアカウント情報。

Mac・WSLの全構成に[共通のCLI](modules/common.nix)と、[flake.nix](flake.nix)で指定したHerdr・[Sofka](https://github.com/nklmilojevic/sofka)を導入する。
Codex CLI（`pkgs.codex`）は[私用Mac](hosts/personal-mac.nix)だけに導入する。既存のHomebrew版は自動削除しないため、移行後はFishで`type -a codex`を実行して参照先を確認する。

用途別ファイルの`home.packages`に追加すると、共通構成へ合成される。

```nix
{ pkgs, ... }: {
  home.packages = [ pkgs.google-cloud-sdk ];
}
```

Goやgoplsなどプロジェクトに依存するツールはプロジェクト別のFlakeで固定する。

## 更新と復元

```fish
update-nix personal-mac --build-only
update-nix personal-mac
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
bash scripts/setup-nix.sh personal-mac --build-only
```

Macでビルドと隔離環境でのプラグイン復元・起動を確認済み。WSLは構成評価までで、実機検証は未実施。
