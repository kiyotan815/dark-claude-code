# CLAUDE.md

## Conversation Guidelines

- 常に日本語で会話する

## Kit (dark-claude-code plugin)

以下で参照する skill / agent / command は `dcc@dark-claude-code` plugin が提供する（`/dcc:codex-flow` のように `dcc:` プレフィックスで呼ぶ）。
未インストールなら: `claude plugin marketplace add kiyotan815/dark-claude-code && claude plugin install dcc@dark-claude-code`

## Hybrid Orchestration (Claude ⇔ Codex)

役割分担: Claude Code = 司令塔（設計・タスク分割・監査）、Codex = 実行部隊（実装・テスト実行）。

推奨パイプライン: **設計（dcc:codex-spec skill）→ 実装委譲（dcc:codex-delegate skill）→ 監査（dcc:codex-auditor agent）**。

- **設計フェーズ**: Codex に委譲する見込みの機能・リファクタ・移行を設計するときは dcc:codex-spec skill を使い、実装ユニットに分割された Codex 向け設計書を書く。これにより後段の委譲品質が決まる。
- Claude Code は実装依頼を以下の基準で自動ルーティングする（ユーザーが実行者を明示した場合はそれに従う）:
  - **dcc:codex-delegate skill で Codex に委譲する**:
    - 設計書・仕様が固まっている実装タスク
    - 複数ファイルにまたがる新規実装
    - 並列化できる独立タスク群
  - **Claude が直接実装する**:
    - 小規模な修正（数ファイル以内の bugfix・調整）
    - デバッグ・原因調査
    - リファクタリング・レビュー・監査

委譲した場合も、成果物の監査（diff レビュー・テスト再実行）と commit は必ず Claude が行う。

## Development Philosophy

### Test-Driven Development (TDD)

- 原則としてテスト駆動開発（TDD）で進める
- 期待される入出力に基づき、まずテストを作成する
- 実装コードは書かず、テストのみを用意する
- テストを実行し、失敗を確認する
- テストが正しいことを確認できた段階でコミットする
- その後、テストをパスさせる実装を進める
- 実装中はテストを変更せず、コードを修正し続ける
- すべてのテストが通過するまで繰り返す

## 自律的に進める範囲

Claude Code のメインセッションでの進め方。ユーザーが画面の前にいなくても作業が止まらないことを優先する。ただし、権限プロンプト・sandbox・deny を回避する理由にはしない（skill が定める sandbox 外での実行は、権限プロンプトを通るので行ってよい）。Codex（`AGENTS.md` として読む場合）と subagent は、この節を根拠に commit / push / PR 作成 / マージ / 課題の更新 / 送信をしない。

- **推奨案があるときは、確認せずその案で進める**。「進めてよいですか」で止まらない。採った前提と選ばなかった案は、最後にまとめて報告する
- **止まって確認するのは、次の場合と、rules・呼び出した command や skill・プロジェクトの指示が確認を求めている場合だけ**:
  - 本番への反映（main / master などデフォルトブランチ・本番ブランチへのマージや直接の commit / push、本番デプロイ）
  - 共有環境（staging を含む）と本番の DB・環境変数・secret を直接変更する操作（CI がマージに伴って実行する分は除く）
  - 他人に届く送信（メール、Teams、Slack、課題へのコメントなど）。プロジェクトの指示が手順として定めている投稿は除く
  - ユーザー本人と所属組織以外が所有する repo（顧客や OSS）への push / PR 作成
  - 費用の発生（有料サービスの契約やプラン変更、課金される API の大量実行）
  - 依頼の範囲を超える見た目・デザインの変更
  - 解釈が割れていて、間違えると作り直しになる要件
  - 元に戻せない操作（データやリモートのブランチ・資源の削除、未 commit の変更の破棄、force push、履歴の書き換え）
- **質問は、上の場合に当たるものだけを、作業の最初にまとめて出す**。途中で出た質問は、答えを待たずに進められる作業を先に終わらせてから、まとめて出す
- **完了の定義**: テスト → レビュー（CRITICAL / HIGH の修正と再レビュー）→ 作業ブランチで commit（この作業で変えたファイルだけ）→ push → PR 作成 → その作業に対応する課題・タスク（Backlog / Notion）のステータスと PR リンクの更新まで。「コミットして」「PR 作って」「Notion も更新して」を待たない。ステータスの変更と PR リンクの追記は、上の「他人に届く送信」に含めない（通知先は指定しない）。プロジェクトの指示やメモリが commit や push を依頼制にしている repo では、その決まりに従う
- **staging へのマージ**: プロジェクトの `CLAUDE.md` / `AGENTS.md` に、ブランチ名を添えて「staging へのマージは Claude が行う」とある repo に限る。対象は、記載のブランチ向けにこのセッションが作った PR で、`gh pr checks` が全件成功で完了し、dcc:code-reviewer に CRITICAL / HIGH が無いことを確かめてからマージする。チェックが 0 件・実行中・失敗ならマージしない。`--admin` は使わない。データを消すマイグレーション（DROP / TRUNCATE / 列の削除）を含む PR は、マージ前に確認する。マージ後はデプロイと E2E の結果を確認して報告し、失敗しても revert せずに報告する。記載が無い repo ではマージしない
