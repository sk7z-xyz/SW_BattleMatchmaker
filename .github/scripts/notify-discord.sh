#!/usr/bin/env bash
# Claudeの実行結果を、issueに対応するDiscordのスレッドに通知する。
# 本文は流さず、リンクと一言だけを送る(個人情報やコードが流れないようにするため)。
# スレッドIDは、botがissue本文に埋め込んだ <!-- discord-thread:数字 --> から読む。
set -euo pipefail

if [[ -z "${DISCORD_WEBHOOK_URL:-}" ]]; then
  echo "DISCORD_WEBHOOK_URL が未設定なので通知しません"
  exit 0
fi

thread_id=""
marker_re='<!-- discord-thread:([0-9]+) -->'
if [[ "${ISSUE_BODY:-}" =~ ${marker_re} ]]; then
  thread_id="${BASH_REMATCH[1]}"
fi

if [[ -z "${thread_id}" ]]; then
  echo "issue本文にスレッドIDがないので通知しません"
  exit 0
fi

case "${RESULT:-}" in
  success) status="Claudeが返信しました" ;;
  failure) status="Claudeの実行が失敗しました" ;;
  cancelled) status="Claudeの実行が中止されました" ;;
  *) status="Claudeの実行が終わりました" ;;
esac

message="${status}(#${ISSUE_NUMBER})
issue: ${ISSUE_URL}"
if [[ -n "${PR_URL:-}" ]]; then
  message="${message}
PR: ${PR_URL}"
fi
message="${message}
実行ログ: ${RUN_URL}"

if [[ -n "${COST_JPY:-}" ]]; then
  message="${message}
API換算の目安: 約${COST_JPY}円(\$${COST_USD}、1ドル=${COST_RATE}円)"
elif [[ -n "${COST_USD:-}" ]]; then
  message="${message}
API換算の目安: \$${COST_USD}"
fi

if [[ -n "${MODEL:-}" ]]; then
  message="${message}
モデル: ${MODEL} / トークン: 入力 ${TOKENS_IN}(うちキャッシュ ${TOKENS_CACHED})・出力 ${TOKENS_OUT}"
fi

# Claudeが「このまま実装できる」と判断したら、実装するかを聞く。
# 判定は Claude(CLAUDE_BOT_LOGIN)のコメントの最後の行だけを見る。
# 他の人がコメントに同じ文を書いても、聞かないようにするため。
ready=""
if [[ "${RESULT:-}" == "success" && -n "${GH_TOKEN:-}" && -n "${REPO:-}" ]]; then
  bot_login="${CLAUDE_BOT_LOGIN:-claude[bot]}"
  last_body="$(gh api --paginate "repos/${REPO}/issues/${COMMENTED_NUMBER:-${ISSUE_NUMBER}}/comments?per_page=100" \
      --jq ".[] | select(.user.login == \"${bot_login}\") | .body | @base64" 2>/dev/null \
    | tail -n 1 | base64 -d 2>/dev/null || true)"
  # 「実装準備: OK / NG」だけの行のうち、最後のものを使う。
  # (claude-code-action がコメントの末尾にリンクなどを足しても読めるようにする)
  last_line="$(printf '%s\n' "${last_body}" \
    | sed -e 's/\r$//' -e 's/^[[:space:]`*>-]*//' -e 's/[[:space:]`*]*$//' \
    | grep -E '^実装準備: (OK|NG)$' | tail -n 1 || true)"
  if [[ "${last_line}" == "実装準備: OK" ]]; then
    ready="yes"
  fi
fi

if [[ -n "${ready}" ]]; then
  # この文を、Discordのbotが目印にして 🆗/🆖 を付ける
  message="${message}

Claudeは、このまま実装できると判断しました。
実装しますか？ 🆗(実装してPRを作る) / 🆖(まだ相談を続ける)
選べるのは開発者だけです。"
fi

# メンションが飛ばないよう allowed_mentions を空にする
# flags: 4(SUPPRESS_EMBEDS)で、リンクのプレビュー(OGP)を出さない
payload="$(jq -n --arg content "${message}" '{content: $content, allowed_mentions: {parse: []}, flags: 4}')"

curl -fsS -X POST \
  -H "Content-Type: application/json" \
  -d "${payload}" \
  "${DISCORD_WEBHOOK_URL}?thread_id=${thread_id}" > /dev/null

echo "Discordのスレッド ${thread_id} に通知しました"
