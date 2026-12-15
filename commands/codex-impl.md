---
description: 設計書またはタスクを codex exec に委譲し、Claude が git diff とテスト再実行で監査するまでを一括実行（dcc:codex-delegate skill 準拠）。
---

# Codex Implement

$ARGUMENTS で渡された設計書（ファイルパス）またはタスク説明を、Codex に委譲して実装する。

**再開**: `$ARGUMENTS` が `*.progress.md`、または設計書の隣に `<設計書名>.progress.md` があれば先に読み、Next action から続ける。Completed にあるユニットは再委譲しない（規約は dcc:codex-delegate skill の「進捗ファイル」節）。

手順:

1. **dcc:codex-delegate skill を使用する**（委譲の作法・監査ループはすべて skill に従う）
2. 設計書 / タスクを読み、独立した実装単位に分割する
3. 分割結果と委譲計画（並列にするか、順次か）を短く提示してから実行する。設計書があって progress ファイルがまだ無ければ、ここで設計書の隣に `<設計書名>.progress.md` を作る（タスク説明だけのときは作らず、報告は会話から作る）
4. 各タスクを `codex exec` で委譲する（競合しない場合は worktree で並列）
5. 成果物を監査する — **dcc:codex-auditor agent** を使う（境界逸脱の検出・受け入れ条件との突合・テストの再実行・並列ユニット間の整合確認）。FIX REQUIRED なら auditor が書いた再委譲プロンプトで再委譲
6. 委譲結果・監査所見・残課題を報告する（progress ファイルがあれば、その Completed / Decisions / Open issues から作る）

注意:

- 設計が曖昧なまま委譲しない。分割できないほど要件が不明瞭なら、先に設計を固めることを提案する
- 作業ブランチへの merge・commit は Claude が行う。全ユニットが監査 APPROVE なら、確認を待たずに merge・commit する。統合ブランチのフルテスト・tsc・lint が通ってから、グローバル `CLAUDE.md` の「完了の定義」どおり push と PR 作成へ進む。FIX REQUIRED のユニットや Open issues が残っている場合は、commit せずに報告する（worktree 委譲のユニット branch `codex/uN` 上の commit は監査 APPROVE 後に行ってよい）
