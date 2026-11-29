#!/usr/bin/env bash
# issueが閉じられたことを、対応するDiscordのスレッドに通知する。
# 先頭の「【対応終了】」を目印に、Discordのbotが報告者へ知らせてスレッドをアーカイブする。
# あわせて、このissueでClaudeを動かした費用(API換算)の合計を円で出す。
set -euo pipefail

if [[ -z "${DISCORD_WEBHOOK_URL:-}" ]]; then
  echo "DISCORD_WEBHOOK_URL が未設定なので通知しません"
  exit 0
fi

body="$(gh api "repos/${REPO}/issues/${ISSUE_NUMBER}" --jq '.body // ""')"

thread_id=""
marker_re='<!-- discord-thread:([0-9]+) -->'
if [[ "${body}" =~ ${marker_re} ]]; then
  thread_id="${BASH_REMATCH[1]}"
fi
if [[ -z "${thread_id}" ]]; then
  echo "Discordから作ったissueではないので通知しません"
  exit 0
fi

case "${STATE_REASON:-}" in
  not_planned) status="この報告は、対応しないことになりました" ;;
  duplicate) status="この報告は、ほかの報告と同じ内容としてまとめられました" ;;
  *) status="この報告の対応が終わりました" ;;
esac

# このissueを閉じたPRを探す。
# 最後の「閉じた」記録にコミットがあれば、そのコミットを含むPRが閉じたもの。
# 手で閉じたとき(コミットなし)は、PRは出さない。
pr_url=""
close_commit="$(gh api --paginate "repos/${REPO}/issues/${ISSUE_NUMBER}/timeline?per_page=100" \
  --jq '.[] | select(.event == "closed") | .commit_id // ""' 2>/dev/null | tail -n 1 || true)"
if [[ -n "${close_commit}" ]]; then
  pr_url="$(gh api "repos/${REPO}/commits/${close_commit}/pulls" \
    --jq '[.[] | select(.merged_at != null)] | first | .html_url // ""' 2>/dev/null || true)"
fi

# 実行ごとに記録した費用を合計する
total_usd="$( { printf '%s\n' "${body}" | grep -oE '<!-- claude-cost-usd:[0-9.]+' || true; } | sed 's/.*://' \
  | awk '{ s += $1; n += 1 } END { if (n > 0) printf "%.4f %d", s, n }')"

message="【対応終了】${status}(#${ISSUE_NUMBER})
issue: ${ISSUE_URL}"
if [[ -n "${pr_url}" ]]; then
  message="${message}
修正のPR: ${pr_url}"
fi

if [[ -n "${total_usd}" ]]; then
  read -r usd runs <<< "${total_usd}"
  rate="$(curl -fsSL --max-time 10 'https://api.frankfurter.dev/v1/latest?base=USD&symbols=JPY' 2>/dev/null \
    | jq -er '.rates.JPY' 2>/dev/null || true)"
  [[ -z "${rate}" ]] && rate="${USD_JPY_RATE:-150}"
  jpy="$(awk -v u="${usd}" -v r="${rate}" 'BEGIN { printf "%.1f", u * r }')"
  message="${message}
Claudeの費用の合計(API換算の目安): 約${jpy}円(\$${usd}、${runs}回、1ドル=${rate}円)"
fi

# メンションが飛ばないよう allowed_mentions を空にする(報告者への連絡はbotがする)
# flags: 4(SUPPRESS_EMBEDS)で、リンクのプレビュー(OGP)を出さない
payload="$(jq -n --arg content "${message}" '{content: $content, allowed_mentions: {parse: []}, flags: 4}')"

curl -fsS -X POST \
  -H "Content-Type: application/json" \
  -d "${payload}" \
  "${DISCORD_WEBHOOK_URL}?thread_id=${thread_id}" > /dev/null

echo "Discordのスレッド ${thread_id} に対応終了を通知しました"
