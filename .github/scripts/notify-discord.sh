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
issue: ${ISSUE_URL}
実行ログ: ${RUN_URL}"

if [[ -n "${COST_JPY:-}" ]]; then
  message="${message}
API換算の目安: 約${COST_JPY}円(\$${COST_USD}、1ドル=${COST_RATE}円。Proの枠なので請求なし)"
elif [[ -n "${COST_USD:-}" ]]; then
  message="${message}
API換算の目安: \$${COST_USD}"
fi

# メンションが飛ばないよう allowed_mentions を空にする
payload="$(jq -n --arg content "${message}" '{content: $content, allowed_mentions: {parse: []}}')"

curl -fsS -X POST \
  -H "Content-Type: application/json" \
  -d "${payload}" \
  "${DISCORD_WEBHOOK_URL}?thread_id=${thread_id}" > /dev/null

echo "Discordのスレッド ${thread_id} に通知しました"
