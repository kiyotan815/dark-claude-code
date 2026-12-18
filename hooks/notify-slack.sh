#!/bin/bash
# opt-in の Notification hook: 確認待ち（permission_prompt）と入力待ち（idle_prompt）を
# Slack の webhook へ 1 行で知らせる。席を外している間に、止まったセッションに気づくためのもの。
#
# 設定: ${XDG_CONFIG_HOME:-~/.config}/cc-notify/slack-webhook-url に webhook の URL を 1 行で置く
#       （chmod 600）。ファイルが無ければ何もしない。jq と curl が要る。
# 送る内容: 作業ディレクトリの名前、状態、通知の文面（先頭 200 文字）。応答の本文は送らない。
# 通知の失敗で Claude を止めないよう、どの場合も exit 0 で終わる。理由は stderr に出す。
set -uo pipefail

readonly NAME="notify-slack"
readonly URL_FILE="${XDG_CONFIG_HOME:-${HOME:-}/.config}/cc-notify/slack-webhook-url"
readonly URL_PATTERN='^https://hooks\.slack\.com/[A-Za-z0-9/_-]+$'
readonly MAX_MESSAGE_CHARS=200
readonly MAX_PROJECT_CHARS=80
readonly TIMEOUT_SECONDS=5

# 対象の通知だけ {"text": "..."} にする。対象外なら何も出力しない。入力を解釈できなければ失敗する。
# oneline: 文字列でなければ空にする。空白の整形は長さに対して遅いので、先に切ってから行う。
#          Slack の記法（<!channel>、<url|表示>）にならないよう、最後に & < > を置き換える。
readonly PAYLOAD_FILTER='
def oneline($max):
  if type == "string" then
    .[0:($max * 4)] | gsub("\\s+"; " ") | .[0:$max]
    | gsub("&"; "&amp;") | gsub("<"; "&lt;") | gsub(">"; "&gt;")
  else "" end;
def text_or_empty: if type == "string" then . else "" end;

select(.hook_event_name == "Notification")
| select((.agent_id // "") == "")
| {permission_prompt: "確認待ち", idle_prompt: "入力待ち"}[.notification_type | text_or_empty] as $label
| select($label != null)
| (.cwd | text_or_empty | split("/") | map(select(. != "")) | last // "?" | oneline($max_project)) as $project
| (.message | oneline($max_message)) as $message
| {text: ("[" + $project + "] " + $label + (if $message == "" then "" else ": " + $message end))}
'

warn() { echo "${NAME}: $1" >&2; }

# 設定ファイルの最初の空でない行を、前後の空白を除いて返す
read_url() {
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    if [ -n "$line" ]; then
      printf '%s' "$line"
      return 0
    fi
  done < "$URL_FILE"
}

# URL は引数に出さず、curl の設定として stdin で渡す（プロセス一覧から見えないようにする）。
# curl のエラー文に URL が入ることがあるので、stderr は捨てて終了コードだけを記録する。
send() {
  local url="$1" payload="$2" status=0
  printf 'url = "%s"\n' "$url" | curl --silent --fail --max-time "$TIMEOUT_SECONDS" \
    --output /dev/null --config - --header 'Content-Type: application/json' \
    --data-binary "$payload" 2>/dev/null || status=$?
  if [ "$status" -ne 0 ]; then
    warn "送信に失敗しました（curl の終了コード ${status}）"
  fi
}

main() {
  [ -e "$URL_FILE" ] || return 0
  if ! command -v jq >/dev/null 2>&1; then
    warn "jq が見つからないので送りません"
    return 0
  fi

  local payload url
  if ! payload="$(jq -c --argjson max_message "$MAX_MESSAGE_CHARS" \
    --argjson max_project "$MAX_PROJECT_CHARS" "$PAYLOAD_FILTER" 2>/dev/null)"; then
    warn "入力を解釈できないので送りません"
    return 0
  fi
  [ -n "$payload" ] || return 0

  if ! [ -r "$URL_FILE" ]; then
    warn "設定ファイルを読めないので送りません"
    return 0
  fi
  url="$(read_url)"
  if [ -z "$url" ]; then
    warn "設定ファイルが空なので送りません（webhook の URL を 1 行で置く）"
    return 0
  fi
  if ! [[ "$url" =~ $URL_PATTERN ]]; then
    warn "設定ファイルの URL が Slack の webhook（https://hooks.slack.com/ に英数字と / _ - が続く形）ではないので送りません"
    return 0
  fi
  send "$url" "$payload"
}

main
exit 0
