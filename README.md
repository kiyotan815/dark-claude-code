# dark-claude-code

Claude Code 用の個人キット。Claude ⇔ Codex のハイブリッド開発ワークフローと、レビューゲート・チーム規約 skill を **plugin（`dcc@dark-claude-code`）** として配る。
[`affaan-m/everything-claude-code`](https://github.com/affaan-m/everything-claude-code) の fork から派生し、2026-10 に使用ログをもとに棚卸しして plugin 化した。

## 方針

- **使われているものだけ残す** — 1 年分の入力履歴とセッション記録で使用回数を数え、使われていない command / agent は消す。迷ったら消して git 履歴で戻す
- **plugin で配る** — 各プロジェクトの `.claude/` へコピーする方式は廃止。host は `dcc link-host`、コンテナは `postCreate.sh` が install する
- **モデルに任せる** — 計画・探索・ビルド修正は組み込み agent（`Plan` / `Explore`）と Fable 級モデルで足りるので専用 agent は持たない。残す agent はレビューゲート（code / security / spec / Codex 監査）だけ
- **upstream 非追従** — `everything-claude-code` の更新は手動で差分取込

## セットアップ

### host（コンテナ無し）

```bash
ln -sf <このリポジトリ>/bin/dcc ~/.local/bin/dcc   # PATH 上の任意の場所
dcc link-host
```

`link-host` は `~/.claude/CLAUDE.md` / `~/.claude/rules/` / `~/.claude/statusline.sh` / `~/.codex/AGENTS.md` をキットへの symlink にし、`settings.json` / `config.toml` は無ければ初期値をコピーする。続けてキットのローカルパスを marketplace として登録し `dcc@dark-claude-code` を install する。**ローカルパス由来でも、読み込まれるのは install / update した時点のコピー**（`~/.claude/plugins/cache/` 配下。版は commit の SHA）なので、キットの command / skill / agent を変えたら `dcc sync` を実行し、セッションを起動し直す（起動中のセッションは `/reload-plugins`）。`rules/` とグローバル `CLAUDE.md` は symlink なので、保存した時点で次のセッションから効く。

plugin は user scope に入るので、**各プロジェクトに置くものは無い**。`cd <project> && claude` で `/dcc:*` と agent / skill が使える。プロジェクト固有の指示は `AGENTS.md` に書く（`CLAUDE.md` は symlink。`dcc init` が作る）。

既存プロジェクトの `.claude/` との関係は「上書きではなく共存」。plugin は `dcc:` 名前空間なので、プロジェクト独自の command / agent / rules / hook はそのまま並んで動く。ただし旧 `dcc sync` がコピーしたキット由来のファイルが `.claude/commands` 等に残っていると `/code-review` と `/dcc:code-review` が二重に出る。**旧 `dcc init` で作ったプロジェクトでは `dcc init` をもう一度実行する**と移行できる:

- `.claude/` のうちキットが過去に配布したファイル（キット repo の git 履歴で判定）を一覧表示し、確認後に削除する。プロジェクト独自のファイル、`settings.json` から参照されている hook、プロジェクト側で改変されたファイルは残す（改変分は警告のみ。plugin と二重なので不要なら手で消す）
- `.devcontainer/postCreate.sh` をキットの新版（plugin install 入り）に差し替える。改変されていれば上書きせず警告。`devcontainer.json` は触らない
- `.claude/` 配下が symlink（dotfiles 共有など）のパスは削除先がプロジェクト外になるので対象外。キット repo が shallow clone だと由来を判定できないので掃除をスキップする（`git fetch --unshallow` で解消）
- 何度実行しても安全。確認を省略するなら `dcc init -y`

### devcontainer

```bash
npm install -g @devcontainers/cli
cd <target-project>
dcc init   # .devcontainer/ + AGENTS.md / CLAUDE.md（symlink）を配置
dcc        # devcontainer up + claude 起動
```

コンテナ内の `postCreate.sh` が CLI を `@latest` で入れ、`rules/` / `claude-global/` / `codex-global/` を `~/.claude` `~/.codex` volume に配り、plugin を GitHub（`kiyotan815/dark-claude-code`）から install する。volume は全プロジェクト共有なので一度で済む。

### 他のマシン

フル構成（グローバル `CLAUDE.md` / `rules/` / Codex 用 `AGENTS.md` を含む）にするなら clone して `dcc link-host`。上の host セットアップと同じ挙動（Codex への自動委譲ルール込み）になる:

```bash
git clone https://github.com/kiyotan815/dark-claude-code ~/dark-claude-code
ln -sf ~/dark-claude-code/bin/dcc ~/.local/bin/dcc
dcc link-host
```

command / agent / skill だけでよければ clone 不要で 2 行:

```bash
claude plugin marketplace add kiyotan815/dark-claude-code
claude plugin install dcc@dark-claude-code
```

この場合 `rules/` と `claude-global/CLAUDE.md` は入らないので、Codex 自動委譲の方針は効かない。更新は `claude plugin update dcc@dark-claude-code`（キットの clone がある環境は `dcc sync`）。一時的に試すだけなら `claude --plugin-dir <このリポジトリ>`。

前提:

- Codex への委譲を使うマシンには `codex` CLI と認証（`~/.codex/auth.json` か `OPENAI_API_KEY`）が必要
- リポジトリが private なら、GitHub 経由の install（上の 2 行と devcontainer の postCreate）にそのマシンの GitHub 認証が必要。clone 経由（`dcc link-host`）は clone できれば動く

### dcc サブコマンド

| コマンド | 動作 |
|---|---|
| `dcc` | devcontainer up + claude 起動（`dcc --continue` 等、引数は claude へ透過） |
| `dcc shell` | devcontainer up + bash で入る |
| `dcc up` | コンテナ起動のみ |
| `dcc rebuild` | コンテナ作り直し + claude 起動 |
| `dcc init [-y]` | `.devcontainer/` + `AGENTS.md` / `CLAUDE.md`（symlink）をカレントプロジェクトへ展開。旧 init 済みなら移行（`.claude/` のキット由来コピーを確認の上で削除、`postCreate.sh` 更新）。`-y` で確認省略 |
| `dcc link-host` | host のグローバル設定をキット参照にし、plugin を登録・install |
| `dcc sync` | marketplace と plugin を更新（GitHub 経由で install した環境向け） |
| `dcc kit` | キット repo で claude を起動（改善・PR 作成用） |

認証（volume 永続化なので一度やれば全プロジェクト共有）:

- **Claude**: host に `ANTHROPIC_API_KEY` があれば `remoteEnv` で引き継ぐ。無ければコンテナ内で `claude` を起動してブラウザログイン
- **Codex**: host に `OPENAI_API_KEY` があれば引き継ぐ。ChatGPT アカウントの場合は host の `~/.codex/auth.json` を volume へコピー:

  ```bash
  docker run --rm -v dcc-codex-home:/v -v ~/.codex:/host:ro alpine cp /host/auth.json /v/auth.json
  ```

> イメージは Node 24 固定。Ruby / PHP プロジェクトでは `devcontainer.json` の `image` を差し替える。

## 中身

plugin 名が `dcc` なので、command は `/dcc:<name>`、agent / skill は `dcc:<name>` で参照する。

### command（7）

| コマンド | 用途 |
|---|---|
| `/dcc:codex-flow <タスク>` | 設計 → Codex 委譲実装 → 監査を 1 コマンドで。レビューポイントは設計書ゲートと PR |
| `/dcc:codex-spec <要件>` | Codex 向け設計書を作成（ユニット分割・受け入れ条件・境界・並列マップ） |
| `/dcc:codex-impl <設計書>` | 設計書のユニットを `codex exec` に委譲し、監査まで |
| `/dcc:code-review` | 未コミット差分を `dcc:code-reviewer` でレビュー。要注意差分は `dcc:security-reviewer` へ |
| `/dcc:plan <要件>` | 要件整理・リスク・フェーズ分割。確認を待ってから実装 |
| `/dcc:vuln-fix` | GitHub Security アラート（Dependabot / code scanning / secret scanning）から修正 PR を作る。`--report` は routine 化向き |
| `/dcc:security-audit` | Supabase + Vercel 構成の漏洩リスクを横断監査し `docs/security/` にレポート。RLS・GRANT・鍵露出・cron / preview 保護・外形からの anon 列挙。`--probe` で外形確認、`--compare` で複数リポジトリ横並び |

### agent（4）

| agent | 役割 |
|---|---|
| `dcc:code-reviewer` | 品質・エラー処理・規約のレビュー |
| `dcc:security-reviewer` | 入力・認証・シークレット・OWASP の観点。Supabase / Vercel 構成では `supabase-vercel-audit` skill を併用 |
| `dcc:spec-reviewer` | Codex 委譲前の設計書審査 |
| `dcc:codex-auditor` | Codex 成果物の監査（境界逸脱・受け入れ条件・テスト再実行） |

いずれも `model: inherit`（セッションのモデルを使う）と `effort: high`。Write / Edit ツールを持たない（Bash は調査とテスト再実行のために残る）。code / security / spec-reviewer は所見ごとに Verdict（`verified` = 証拠で確認、`incorrect` = 対象の主張が証拠で否定された欠陥で所見の撤回ではない、`unresolved` = 未確認）と Evidence / Missing evidence を返す。codex-auditor は受け入れ条件ごとに PASS / FAIL / UNVERIFIABLE と Evidence / Missing evidence を返し、FIX REQUIRED なら新規 `codex exec` 用の再委譲プロンプトを書く。修正は本体が行い、修正したファイルだけを再レビューする。

### skill（15）

- ワークフロー: `codex-spec` / `codex-delegate` / `commit-helper` / `pr-helper` / `tdd-workflow` / `security-review` / `supabase-vercel-audit`（Supabase + Vercel の設定監査。`queries.sql` と read-only の `probe.sh` を同梱）
- 規約: `coding-standards` / `backend-patterns` / `frontend-patterns` / `postgres-patterns`、Ruby（`ruby-patterns` / `ruby-testing`）、PHP（`php-patterns` / `php-testing`）

## Claude ⇔ Codex ハイブリッド運用

役割分担: **Claude Code = 司令塔（設計・タスク分割・監査）、Codex = 実行部隊（実装・テスト・環境構築）**。ルーティング基準はグローバル `CLAUDE.md`（`claude-global/CLAUDE.md`）にある。

- 委譲の基本形: `codex exec -s workspace-write -C <dir> -o <最終メッセージ> "$(cat <プロンプト>)" < /dev/null > <進捗ログ> 2>&1 &`。stdin を閉じないと background でハングする。`--dangerously-bypass-approvals-and-sandbox` は使わない
- 作法の全体（background 実行・worktree 並列・統合手順・監査ループ・sandbox 制約）は `skills/codex-delegate`、設計書の書き方は `skills/codex-spec`。3 か月分の運用で学習した instinct（341 件）のうち高信頼のものを 2026-10 に折り込んだ
- プロジェクト指示は `AGENTS.md`（`CLAUDE.md` は symlink）が Claude / Codex の両方に効く
- 長いタスクの状態は設計書の隣の `<設計書名>.progress.md`（Task / Outputs / Completed / Decisions / Open issues / Next action）に置く。新しいセッションでは `/dcc:codex-impl <progress ファイル>` で Next action から再開する。progress ファイルは commit しない
- MCP 方式（従）: `claude mcp add -s user --transport stdio codex -- codex mcp-server`（`mcp-configs/` に定義あり）。ブロッキングでコンテキストも消費するため skill 方式を推奨

## ディレクトリ構成

| パス | 役割 |
|---|---|
| `.claude-plugin/` | `plugin.json`（plugin 名 `dcc`）と `marketplace.json`（marketplace 名 `dark-claude-code`、source はこのリポジトリのルート） |
| `commands/` `agents/` `skills/` | plugin の中身（上記） |
| `hooks/` | opt-in の hook スクリプト（`check-sensitive-paths.sh` と、それが読み込む `check-sensitive-paths-bash.sh`、Slack へ知らせる `notify-slack.sh`）。plugin としては常時有効にしない |
| `rules/` | 共通ルール。plugin には含めず `~/.claude/rules/` へ symlink / コピー |
| `claude-global/` | グローバル設定（`CLAUDE.md` / `settings.json` / `statusline.sh` → `~/.claude/`） |
| `codex-global/` | Codex CLI グローバル設定（`config.toml` / `AGENTS.md` → `~/.codex/`）。`AGENTS.md` は `claude-global/CLAUDE.md` への symlink |
| `mcp-configs/` | MCP サーバ設定例 |
| `scripts/ci/` | agent / command / skill / rule の構造チェック |
| `bin/` | host 側 wrapper `dcc`（plugin 有効時は Bash の PATH にも乗る） |
| `.devcontainer/` | devcontainer 定義 |
| `docs/` `examples/` | Notion Company OS playbook、プロジェクト CLAUDE.md の例 |

## hook

`claude-global/settings.json` は `permissions.deny`（8 件）で、作業ディレクトリ配下の任意の深さの `.env` / `.env.local` / `.env.*.local`、`*.pem` / `*.key` / `secrets.json`、`~/.ssh`、`~/.codex/auth.json` の読み取りを塞ぐ。範囲は `.gitignore` と同じで、`.env.example` や `.env.production` などは対象外。親ディレクトリや worktree 並列（`../<proj>-uN/.env`）の `.env` も対象外。[Claude Code の docs](https://code.claude.com/docs/en/permissions) によると、Read の deny は同じパスの Read / Edit / Write ツールと、Bash の `cat` / `head` / `tail` / `sed` と入力リダイレクトに効く。`grep -r` のようにファイル名を書かないコマンドや、スクリプトが自前で開くファイルには効かない。そこは Bash sandbox が担うが、雛形は sandbox を有効にしないので `/sandbox`（または settings の `"sandbox": {"enabled": true}`）で有効にする。

`dcc link-host` は live の `~/.claude/settings.json` が無いときに初期値をコピーするだけなので、既存環境では同じ deny を手で足し、廃止済みの continuous-learning hook を消す。

キットは常時有効の hook を持たない。`hooks/check-sensitive-paths.sh`（親ディレクトリ・ホーム・作業ディレクトリ外の絶対パス・origin 以外への git 操作をブロック）を使いたいプロジェクトだけ、隣の `hooks/check-sensitive-paths-bash.sh`（Bash コマンドの判定。無いと全呼び出しを拒否する）と一緒に `.claude/hooks/` にコピーし、`.claude/settings.json` に登録する。`jq` が必要で、無いときや入力を読めないときは exit 2 で全呼び出しを拒否する（fail closed）。出力は PreToolUse の `hookSpecificOutput.permissionDecision` 形式で、振る舞いは `scripts/ci/test-check-sensitive-paths.sh` が `npm test` で確かめる:

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash|Read|Edit|Write|Grep|Glob|NotebookEdit",
        "hooks": [
          {
            "type": "command",
            "command": "${CLAUDE_PROJECT_DIR}/.claude/hooks/check-sensitive-paths.sh",
            "args": [],
            "onFailure": "block"
          }
        ]
      }
    ]
  }
}
```

`"onFailure": "block"`（Claude Code v2.1.295 以降）が無いと、スクリプトが見つからない・実行権が無い・タイムアウトしたときに hook は素通しになる。パスは `${CLAUDE_PROJECT_DIR}` で書き、`args` を付けた exec 形式にして、セッション中に `cd` しても解決できるようにする（[hooks docs](https://code.claude.com/docs/en/hooks)）。

Bash のコマンドは bash 3.2 の規則（引用符・エスケープ・`;` `|` `&`・リダイレクト・ヒアドキュメント・ヒアストリング・`$(...)`・バッククォート・`sh -c`・`eval`）で単純コマンドと語に分けてから見る。git は許可リスト方式で、知らないサブコマンド（`send-email` など。利用者の alias は展開して見る）、許可リストに無いグローバルオプション・push のオプション（`--rep=` のような省略形や `-uo` のような束ね書きを含む）、許可リストに無い設定キーへの `-c` / `--config-env` / `git config` での書き込み（remote・url・branch・alias・include・`core.pager` など）、許可リストに無い `GIT_*` 環境変数、`HOME` / `XDG_CONFIG_HOME` の差し替えを拒否する。あわせて、origin 以外への push、`remote add` / `set-url` / `rename`、URL からの clone / fetch / pull / submodule add も拒否し、`rebase -x`・`submodule foreach`・`GIT_PAGER` などに渡すコマンド文字列も同じ規則で見る。`.git`・`.git/config`・`.git/hooks`・`.claude/hooks`・`.claude/settings*.json` は Bash からの参照と file ツールでの書き込みを拒否する（大文字小文字・`//`・`/./` の違いも同一視）。絶対パスは先頭の要素が実在するもの（`/etc/...`、`/usr/bin/env` など）だけを拒否し、`grep '/api/'` のような正規表現の語は通す。実在するパスや symlink のディレクトリの下のパスは、symlink をたどった先も見る。64 KB を超えるコマンドは調べずに拒否する。この hook は補助の検知であって防御の本体ではない。何も評価しないので、次は防げない: 実行時にしか決まらない値（変数・コマンドの出力・glob・`xargs` の入力。`bash -c "$(cat <<'EOF' ... EOF)"` のように出力をコマンドにする形も含む）とスクリプト経由の操作、実際のシェル（Claude Code の Bash ツールは利用者のシェルで動き、多くは zsh）が bash 3.2 と違って読む構文（zsh 固有の展開、`$(...)` の中の `case` のパターン、計算式の中の `<<`、改行をまたいでシェルに渡すヒアドキュメント）、別の場所に書いた git ディレクトリの origin への push（`git -C <dir> push origin`。origin という名前を信用しているため）、curl などによる一般的な外部送信。これらを止めるのは deny と sandbox（ネットワーク制限を含む）なので、この hook を入れるプロジェクトでも `/sandbox` を有効にする。判定中に bash がクラッシュしたときは、素通しにせず exit 2 で拒否する。誤検知として、macOS はパスの大文字小文字を区別しないので `/users` のような語も拒否される。sandbox 有効時は一時ファイルを `/tmp` ではなく `$TMPDIR`（`/tmp/claude-*`）に置く（sandbox 無効時の `$TMPDIR` は `/var/folders/...` なので拒否される）。

### 席を外しているときの通知（`hooks/notify-slack.sh`）

Claude が確認待ち（権限の確認が約 6 秒待たされた）か入力待ち（応答が終わって約 60 秒、入力が無い）になったとき、Slack の webhook へ 1 行で知らせる。スマホへのプッシュ通知は Remote Control かクラウドのセッションが要るので、どちらも使えない環境向けの代わり。

- 送る内容: 作業ディレクトリの名前、状態（確認待ち / 入力待ち）、通知の文面の先頭 200 文字。応答の本文は送らない。`&` `<` `>` は置き換えるので、文面が Slack のメンションやリンクとして解釈されることはない
- 送らない場合: 設定ファイルが無い、subagent の通知、ほかの種類の通知、URL が `https://hooks.slack.com/` に英数字と `/` `_` `-` が続く形でない（`?` や `%` を含む URL も送らない）
- 送信に失敗しても Claude は止まらない（理由を stderr に出して exit 0）
- `jq` と `curl` が要る

使うには:

1. Slack で自分宛ての webhook を作る（Incoming Webhook、またはワークフロービルダーの webhook トリガーで `text` 変数を受けて自分に送る）。作業ディレクトリの名前が Slack に残るので、送り先は自分宛ての DM か非公開チャンネルにする
2. URL をクリップボードにコピーしてから、下のコマンドで設定ファイルに置く。URL は secret なので repo に入れず、コマンドにも書かない（shell の履歴に残る）。`XDG_CONFIG_HOME` を設定している場合の置き場所は `$XDG_CONFIG_HOME/cc-notify/slack-webhook-url`

   ```bash
   mkdir -p -m 700 ~/.config/cc-notify && (umask 077; pbpaste > ~/.config/cc-notify/slack-webhook-url)
   ```

3. `~/.claude/settings.json` の `hooks.Notification` に足す（パスはキットの場所に合わせる）

```json
{
  "hooks": {
    "Notification": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "h=\"$HOME/dark-claude-code/hooks/notify-slack.sh\"; [ -x \"$h\" ] && \"$h\"; exit 0",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

確かめるには、次を実行して Slack に `[test] 入力待ち: テスト` が届くかを見る。

```bash
echo '{"hook_event_name":"Notification","notification_type":"idle_prompt","message":"テスト","cwd":"/tmp/test"}' | ~/dark-claude-code/hooks/notify-slack.sh
```

## MCP 注意点

`mcp-configs/mcp-servers.json` は API トークンが必要な MCP（GitHub, Supabase, Vercel など）を含む。プロジェクトで使うときは不要なものを `disabledMcpServers` で無効化し、必要なトークンだけ環境変数で供給する。全 MCP 有効化はコンテキストを圧迫する。

## メンテナンス

- `npm test` = `claude plugin validate .` + 構造チェック + hook テスト + eslint / markdownlint。commit 前に通す
- command / skill / agent を変えたら、commit のあとに `dcc sync` を実行する（`rules/` と `CLAUDE.md` は symlink なので不要）。反映されたかは、`~/.claude/plugins/installed_plugins.json` の `version` が HEAD の SHA と一致するかで確かめる
- 設定（effort / deny / hook）の変更は 1 つずつ入れ、同じタスク・同じ受け入れ条件で progress ファイルの Review time / Fixes を前後比較してから残す
- 使用状況は `/skill-doctor`（skill ごとのトークンコストと未使用）と `claude plugin details dcc@dark-claude-code`（常時コスト）で見る
- 棚卸しは `~/.claude/history.jsonl`（入力履歴、1 年以上残る）と `~/.claude/projects/*/*.jsonl`（直近のセッション記録）で command / Skill / Agent の呼び出し回数を数えて判断する
- 定期実行したいものは routine（`/schedule`）へ。例: `/dcc:vuln-fix --report` を週 1 で回す
- 不要だと感じた command / skill / agent は遠慮なく削除（git 履歴に残る）。大きな変更は branch で試してから main に merge
- upstream を見たいときは `everything-claude-code/`（gitignore 済）を clone する
- deny 導入後の確認（`docs/harness-hardening-spec.md` の「統合後の確認」、2026-12-18）: deny 8 件が `~/.claude/settings.json` に入り、`cp .env` を含むコマンドが拒否されること、4 agent の frontmatter が `effort: high` であることを確認した。`claude doctor`、`/permissions` と `/agents` の表示、progress ファイルからの再開は未確認。sandbox を有効にしたセッションで、`.env` を読むテストを Claude 側で実行できるかも未確認

## カスタマイズ履歴

### 2026-12 E2E の追従、plugin 更新手順の訂正、自律的に進める範囲

- **追従の条件**: E2E スイートがある repo（Playwright などの設定と 1 件以上のテスト）では、利用者の操作の流れを変える変更で、影響する E2E を同じ PR で直す、と `rules/testing.md` に書いた。スイートが無い repo では新設しない。新しいシナリオは、repo のガイドが重要な流れとして挙げるか、利用者が頼んだときだけ足す
- **デプロイ後にしか走らない E2E**: 失敗確認と実行の対象外にした。`codex-spec` の設計書に「E2E への影響」欄を足し、`codex-delegate` と `codex-auditor` は該当するテストを実行しない。マージ前にデプロイ先で落ちても、テストを旧挙動に合わせて直さない
- **レビュー**: `code-reviewer` は、E2E が選択に使う role 名・ラベル・testid の改名や削除を検出する
- **plugin 更新手順の訂正**: ローカルパスの marketplace でも、読み込まれるのは install / update した時点のコピーだった（host の plugin が 10 月の版のまま 2 か月動いていた）。「キットを編集すれば次のセッションで反映される」という説明を直し、変更のたびに `dcc sync` を実行する手順にした
- **自律的に進める範囲**: 3 か月分のセッション記録を数えると、1 回の入力で Claude が動く時間は中央値 65 秒、「進めてよいですか」への返事の 65% が「はい」だけだった。グローバル `CLAUDE.md` に、推奨案があれば確認せず進めること、止まって確認する場合（本番への反映、共有環境の DB・secret の直接変更、他人に届く送信、他者が所有する repo への push、費用、範囲外の見た目の変更、解釈が割れる要件、元に戻せない操作）、完了の定義（テスト → レビュー → commit → push → PR → タスクの更新）を書いた。staging へのマージは、プロジェクトの指示に記載がある repo に限って Claude が行う。あわせて、`pr-helper` の push 前の確認と、`codex-flow` / `codex-impl` / `codex-delegate` の commit 前の確認を外し、人が見る場所を設計書ゲートと PR にした（`/dcc:plan` と `/dcc:vuln-fix` の確認は残している）
- **codex-delegate の `.env`**: worktree の準備で `cp .env` を実行していたが、deny（`Read(**/.env)`）がそのコマンドを丸ごと拒否することを確認した。Claude は `.env` をコピーしない形に変えた。テストが `.env` を必要とするユニットは worktree に出さず、メインの作業ツリーで 1 つずつ委譲する
- **席を外しているときの通知**: opt-in の `hooks/notify-slack.sh` を追加した。確認待ちと入力待ちを Slack の webhook へ知らせる。スマホへのプッシュ通知は Remote Control かクラウドのセッションが要るので、どちらも使えない環境で、止まったセッションに気づくためのもの。手順は「hook」節

### 2026-11 長時間タスク向けハーネス強化

- **実行層**: settings 雛形に `.env` / 鍵ファイルの Read deny を追加し、廃止済み hook 4 本を削除。opt-in hook の出力を PreToolUse の現行形式にし、パスに引用符があると JSON が壊れる不具合を修正。push / PR 作成の失敗時は宛先と既存 PR を確認してから再試行
- **レビューゲート**: 4 agent に `effort: high`、security-reviewer から Write / Edit を外した。code / security / spec-reviewer の所見に Verdict / Evidence / Missing evidence を、codex-auditor の受け入れ条件に Evidence / Missing evidence を付け、修正後は修正ファイルだけを再レビュー
- **引き継ぎ**: Codex 委譲の途中状態を設計書の隣の progress ファイルに置き、`/dcc:codex-impl` で再開できるようにした。設計書は `docs/harness-hardening-spec.md`
- **第 2 段**: opt-in hook を、bash 3.2 の規則でコマンドを語に分けるトークナイザと、git のサブコマンド・オプション・設定キー・環境変数の許可リストで作り直し、レビューで見つかった抜け道（引用符・行継続・`$'...'`・ブレース展開・`sh -c` / `$(...)` / バッククォート / ヒアドキュメントの中の push、branch / alias / include / pager の設定、`HOME` の差し替え、`.git/config` の書き換え、途中の symlink など）を塞いだ。`/dcc:codex-flow` に `/goal` の条件テンプレを追加。statusline のコストを context の token 数 × Sonnet 単価から Claude Code の集計値（`cost.total_cost_usd`）に替え、effort を表示
- **rules の整理**: 毎セッション読み込まれる `rules/` から、README や Agent ツールの一覧と重なる説明（hook の導入手順、agent の一覧表）と手順（Skeleton Projects）を外し、Deep Reasoning を `agents.md` に統合（217 → 174 行）。TDD の手順は plugin だけの環境で skill が唯一の情報源になるため据え置き

### 2026-10 棚卸し・plugin 化

- **使用ログで棚卸し**: 1 年分の入力履歴（`~/.claude/history.jsonl`）と直近のセッション記録で command / skill / agent の呼び出し回数を数え、実際に使われていた Codex 一式・code-review・pr-helper 以外を削除。command 29 → 6、agent 15 → 4、差分 103 ファイル・約 1 万行減。メモリ系 3 コマンドは組み込みの auto-memory に置換
- **plugin 化**: `.claude/` へのコピー配布をやめ `dcc@dark-claude-code` として配る。host は `dcc link-host`（ローカルパス marketplace）、devcontainer は postCreate が GitHub から install。`npm test` に `claude plugin validate` を追加
- **学習系の回収と廃止**: continuous-learning-v2 が貯めた 341 件の instinct から高信頼の 13 項目（`codex exec` の stdin 閉じ・sandbox での失敗検知・worktree 並列と統合手順・設計書の書き方など）を `codex-delegate` / `codex-spec` / `tdd-workflow` skill に書き戻し、observer と hook を廃止。observer の失敗率と未回収が理由
- **設定の現代化**: agent を `model: inherit` にしてモデル固定を外し、rules からモデル tier 指定を削除。`/dcc:plan` は組み込みの Plan agent を使う。rules とグローバル `CLAUDE.md` を `dcc:` 前提に書き直し、`bin/dcc` の pipefail / grep 境界の不具合を修正

### 2026-04

- 実プロジェクト (p-mill / repohub) から `commit-helper` `pr-helper` 等を逆輸入、Python / Go / Java / Spring / Django / ClickHouse 関連と upstream の assets を削除、Ruby / PHP skill を追加

## ライセンス

MIT (upstream 由来)。`LICENSE` 参照。
