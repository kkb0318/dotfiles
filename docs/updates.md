# パッケージ更新

CLIとHomebrew本体はNix、Fish / Neovimプラグインは固定したコミットから適用する。MacのCaskはアプリ一覧だけを宣言し、更新は別に実行する。

```fish
update-nix personal-mac --build-only
update-nix personal-mac
update-brew --dry-run
update-brew
update --dry-run
update
```

`update-nix`は既存の`home-manager/flake.lock`を適用する。Macではnix-darwinとHomebrew本体を適用し、不足しているCaskも導入する。Tapの更新、既存Caskのアップグレード、宣言外のアプリの削除は行わない。初回セットアップは`bash scripts/setup-nix.sh <構成名>`を使う。詳細は[セットアップ手順](../home-manager/README.md)を参照。

`update-brew`は週1回程度、手動で実行する。`--dry-run`は`brew outdated --cask`で候補を表示する。通常実行では`brew update`でTapとメタデータを更新してから`brew upgrade --cask`を実行するため、候補が変わることがある。手動追加したCaskも対象に含み、`--greedy`は指定しない。アプリ自身の自動更新は許可する。公開直後の版が入る可能性があり、公開後7日の待機は保証しない。

`update`は導入済みFisher / Lazyプラグインを復元する。`--dry-run`は適用先を表示するだけで、取得・変更をしない。失敗や不正な固定情報は終了コード1、引数の誤りは2。未導入の管理ツールはスキップする。

## 更新候補の選択

- RenovateのNix managerで毎日午前6時前（日本時間）にFlake入力の更新を確認する。待機とCIを通過した更新PRはRenovateが自動マージする。
- NixはPRの内容をCI初回実行から3日（72時間）待機させ、macOS ARM・Linuxのビルド後に採用する。追加コミットで待機を再開し、期限後は毎日の処理で自動再チェックする。GitHubで `Nix CI` を必須チェックにする必要がある。[詳細と導入手順](nix-update-design.md)を参照。
- 他のRenovate対象は `minimumReleaseAge: "7 days"`、`timestamp-required`、`internalChecksFilter: "strict"`を維持する。
- Nixの待機は採用前の猶予であり、個々のパッケージの公開後7日や安全性は保証しない。
- Fisher / LazyのSHAは必要時に差分と公開日時を確認し、公開から7日程度を目安に採用する。リリースがない場合は候補SHAを記録した日を基準にする。コミット日時だけを公開日時の根拠にしない。
- 脆弱性対応は自動マージせず、緊急時の待機例外は対象SHAと理由を記録して管理者が承認する。

ローカル適用時には公開日時を再取得しない。待機は候補を採用する工程で守る方針であり、安全性を保証するものではない。既知の悪意ある版や撤回された版は採用しない。

## 固定するファイル

| 対象 | ファイル |
|---|---|
| Nixpkgs / Home Manager / nix-darwin / nix-homebrew / Homebrew本体 | `home-manager/flake.lock` |
| Fisher本体とFishプラグイン | `fish/fish_plugins`（完全なコミットSHA） |
| lazy.nvim本体とNeovimプラグイン | `nvim/lua/plugins/lazy-lock.json` |
| Neovimプラグインの取得元 | `nvim/plugin-sources.json` |

Fisherは有効な`fish_plugins`がこのリポジトリを指すことを確認する。取得の失敗や一覧の部分的な書き換えを検出し、元の一覧を維持する。

Neovimの復元では通常の設定、プラグインのinit/config、ビルドフックを実行しない。取得済みlazy.nvimが固定SHAと異なる場合は停止する。初回導入・未導入プラグイン・管理ツール自身の更新には次を使う。

```sh
python3 scripts/bootstrap-plugins.py --check
python3 scripts/bootstrap-plugins.py
```

LuaSnipのjsregexpやMarkdown Preview等、追加ビルドが必要な機能は依存と取得元を確認して別途ビルドする。通常起動時のLazyの不足プラグイン取得とMasonの自動導入は無効。

Homebrew、Krew、Rustup/Cargo、Go、Volta、pyenv、Masonの一括更新は`update`から呼ばない。追加ツールは用途別Nixモジュールやプロジェクトの環境で管理する。

参照: [Renovate Nix manager](https://docs.renovatebot.com/modules/manager/nix/)、[旧セットアップの移行表](legacy-setup-migration.md)。
