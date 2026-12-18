#!/usr/bin/env bash
# hooks/notify-slack.sh（opt-in の Notification hook）の振る舞いテスト。
# curl を偽物に差し替えて、送るかどうかと送る中身を確かめる。実際の通信はしない。
#   送る: 確認待ち（permission_prompt）と入力待ち（idle_prompt）
#   送らない: 設定が無い / 他の通知 / subagent / URL が Slack の webhook でない
#   どの場合も exit 0（通知の失敗で Claude を止めない）
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HOOK="${HOOK_UNDER_TEST:-$ROOT/hooks/notify-slack.sh}"
URL='https://hooks.slack.com/services/T000/B000/dummy-token_1'
failures=0

tmp="$(mktemp -d "${TMPDIR:-/tmp}/notify-slack.XXXXXX")" || exit 1
cleanup() { if [ -n "$tmp" ] && [ -d "$tmp" ]; then rm -rf -- "$tmp"; fi; }
trap cleanup EXIT

# 偽の curl: 呼ばれた回数、引数（1 行 1 個）、stdin を記録する
mkdir "$tmp/bin"
cat > "$tmp/bin/curl" <<'EOF'
#!/bin/bash
echo x >> "$FAKE_CURL_DIR/calls"
printf '%s\n' "$@" > "$FAKE_CURL_DIR/args"
cat > "$FAKE_CURL_DIR/stdin"
exit "${FAKE_CURL_EXIT:-0}"
EOF
chmod +x "$tmp/bin/curl"
export FAKE_CURL_DIR="$tmp/curl"

# jq を含まない PATH
mkdir "$tmp/nojq"
for c in cat tr cut basename; do ln -s "$(command -v "$c")" "$tmp/nojq/$c"; done
ln -s "$tmp/bin/curl" "$tmp/nojq/curl"

export XDG_CONFIG_HOME="$tmp/config"
url_file="$XDG_CONFIG_HOME/cc-notify/slack-webhook-url"

reset() {
  rm -rf "$FAKE_CURL_DIR" "$XDG_CONFIG_HOME"
  mkdir -p "$FAKE_CURL_DIR" "$XDG_CONFIG_HOME/cc-notify"
  unset FAKE_CURL_EXIT
}
set_url() { printf '%s\n' "$1" > "$url_file"; }

# 入力 JSON は jq で組み立てる
notif() { jq -nc --arg t "$1" --arg m "$2" --arg d "${3:-/work/my-project}" \
  '{hook_event_name: "Notification", notification_type: $t, message: $m, cwd: $d, session_id: "s1"}'; }

run_hook() { # $1 = stdin, $2 = PATH（省略時は偽 curl を先頭に置いた PATH）
  status=0
  printf '%s' "$1" | PATH="${2:-$tmp/bin:$PATH}" "$HOOK" > "$tmp/stdout" 2> "$tmp/stderr" || status=$?
}
calls() { if [ -f "$FAKE_CURL_DIR/calls" ]; then wc -l < "$FAKE_CURL_DIR/calls" | tr -d ' '; else echo 0; fi; }
payload() { # --data-binary の次の引数
  awk 'found { print; exit } $0 == "--data-binary" { found = 1 }' "$FAKE_CURL_DIR/args"
}
sent_text() { payload | jq -r '.text' 2>/dev/null; }

pass() { echo "ok   - $1"; }
fail() { echo "FAIL - $1: $2"; failures=$((failures + 1)); }

expect_not_sent() { # $1 = 名前, $2 = stdin, $3 = stderr に含まれるべき語（省略可）
  run_hook "$2" "${4:-}"
  if [ "$status" -ne 0 ]; then fail "$1" "exit ${status}（0 のはず）"; return; fi
  if [ "$(calls)" != "0" ]; then fail "$1" "curl が呼ばれた"; return; fi
  if [ -n "${3:-}" ]; then
    if ! grep -q -- "$3" "$tmp/stderr"; then fail "$1" "stderr に「${3}」が無い: $(cat "$tmp/stderr")"; return; fi
  elif [ -s "$tmp/stderr" ]; then fail "$1" "stderr が空でない: $(cat "$tmp/stderr")"; return
  fi
  pass "$1"
}

expect_sent() { # $1 = 名前, $2 = stdin, 以降 = text に含まれるべき語
  local name="$1" input="$2" text word
  shift 2
  run_hook "$input"
  if [ "$status" -ne 0 ]; then fail "$name" "exit ${status}（0 のはず）"; return; fi
  if [ "$(calls)" != "1" ]; then fail "$name" "curl の呼び出しが $(calls) 回（1 回のはず）: $(cat "$tmp/stderr")"; return; fi
  if ! grep -qF -- "$URL" "$FAKE_CURL_DIR/stdin"; then fail "$name" "URL が stdin で渡されていない"; return; fi
  if grep -qF -- "$URL" "$FAKE_CURL_DIR/args"; then fail "$name" "URL が引数に出ている（プロセス一覧から見える）"; return; fi
  text="$(sent_text)"
  if [ -z "$text" ] || [ "$text" = "null" ]; then fail "$name" "payload が {\"text\": ...} の JSON でない: $(payload)"; return; fi
  for word in "$@"; do
    case "$text" in *"$word"*) ;; *) fail "$name" "text に「${word}」が無い: $text"; return ;; esac
  done
  pass "$name"
}

# --- 送らない場合 ---
reset
expect_not_sent "設定ファイルが無ければ何もしない" "$(notif idle_prompt 'Claude is waiting for your input')"

reset; set_url "$URL"
expect_not_sent "対象外の通知（auth_success）は送らない" "$(notif auth_success 'ok')"
expect_not_sent "Notification 以外のイベントは送らない" \
  "$(jq -nc '{hook_event_name: "Stop", cwd: "/work/my-project", last_assistant_message: "done"}')"
expect_not_sent "subagent の通知（agent_id あり）は送らない" \
  "$(notif idle_prompt 'waiting' | jq -c '. + {agent_id: "a1"}')"
expect_not_sent "入力が JSON でなければ送らず、理由を stderr に出す" 'not json' 'notify-slack'
expect_not_sent "jq が無ければ送らず、理由を stderr に出す" "$(notif idle_prompt 'waiting')" 'jq' "$tmp/nojq"

for bad in 'http://hooks.slack.com/services/T000/B000/x' \
           'https://example.com/services/T000/B000/x' \
           'https://hooks.slack.com.example.com/services/x' \
           'https://hooks.slack.com/services/T000/B000/x" --output /tmp/x'; do
  reset; set_url "$bad"
  expect_not_sent "Slack の webhook でない URL は送らない: ${bad:0:44}" "$(notif idle_prompt 'waiting')" 'URL'
done

# --- 送る場合 ---
reset; set_url "$URL"
expect_sent "入力待ち（idle_prompt）を送る" "$(notif idle_prompt 'Claude is waiting for your input')" \
  'my-project' '入力待ち'

reset; set_url "$URL"
expect_sent "確認待ち（permission_prompt）を、通知の文面つきで送る" \
  "$(notif permission_prompt 'Claude needs your permission to use Bash')" \
  'my-project' '確認待ち' 'permission to use Bash'

reset; printf '  %s  \n\n' "$URL" > "$url_file"
expect_sent "URL の前後の空白と改行は無視する" "$(notif idle_prompt 'waiting')" '入力待ち'

reset; set_url "$URL"
expect_sent "引用符・改行を含む文面でも JSON が壊れない" \
  "$(notif permission_prompt $'run "rm" now\nsecond line\\end')" 'run "rm" now second line'

reset; set_url "$URL"
long="$(printf 'x%.0s' $(seq 1 600))"
run_hook "$(notif permission_prompt "$long")"
len="$(sent_text | wc -m | tr -d ' ')"
if [ "$(calls)" = "1" ] && [ "$len" -le 300 ]; then pass "長い文面は切り詰める（${len} 文字）"
else fail "長い文面は切り詰める" "calls=$(calls) len=$len"; fi

reset; set_url "$URL"
run_hook "$(notif idle_prompt 'waiting')"
if grep -qx -- '--max-time' "$FAKE_CURL_DIR/args"; then pass "curl に時間制限を付ける"
else fail "curl に時間制限を付ける" "--max-time が無い: $(tr '\n' ' ' < "$FAKE_CURL_DIR/args")"; fi

# --- 送信に失敗しても Claude を止めない ---
reset; set_url "$URL"
export FAKE_CURL_EXIT=22
run_hook "$(notif idle_prompt 'waiting')"
if [ "$status" -eq 0 ] && [ "$(calls)" = "1" ] && grep -q '送信に失敗' "$tmp/stderr"; then
  pass "curl が失敗しても exit 0 で、失敗を stderr に出す"
else
  fail "curl が失敗しても exit 0 で、失敗を stderr に出す" "exit=$status calls=$(calls) stderr=$(cat "$tmp/stderr")"
fi
if grep -qF -- "$URL" "$tmp/stderr"; then fail "失敗の記録に URL を出さない" "stderr に URL がある"
else pass "失敗の記録に URL を出さない"; fi
unset FAKE_CURL_EXIT

if [ "$failures" -gt 0 ]; then
  echo "$failures test(s) failed"
  exit 1
fi
echo "all notify-slack tests passed"
