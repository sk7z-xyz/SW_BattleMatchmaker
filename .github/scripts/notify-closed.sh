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

# 記録した費用を合計する。
# - Actions の実行: issue の本文の `<!-- claude-cost-usd:<ドル> run:<ID> -->`
# - 手元(メインPC)の Claude Code: 開発者(OWNER_LOGIN)のコメントの `<!-- swbm-local-cost:v1 session=<ID> usd=<ドル> -->`
#   (tools/local-cost.mjs がセッションごとに1つのコメントに累計を書き直す。同じセッションが複数あれば最後のものを使う)
#   公開リポジトリなので、ほかの人のコメントの目印は数えない
sum_usd() { awk '{ s += $1; n += 1 } END { if (n > 0) printf "%.4f %d", s, n }'; }
actions_usd="$({ printf '%s\n' "${body}" | grep -oE '<!-- claude-cost-usd:[0-9.]+ run:' || true; } \
  | sed -E 's/.*claude-cost-usd:([0-9.]+).*/\1/' | sum_usd)"
# 前の版のフックが issue の本文に足した `<!-- claude-cost-usd:<ドル> local:<セッションの先頭8文字> -->` も数える(移行の間だけ)。
# 新しい版は、前の版が本文に足した分を引き継がず、移ってからの分だけをコメントに書くので、金額は両方を足す。
# 同じセッションが両方にあっても1セッションとして数える(セッションの ID の先頭8文字でまとめる)
# 1行に「種類 セッション ドル」を出し、新しい形は同じセッションの最後の値、前の形はそのまま足す
local_rows="$(
  if [[ -n "${OWNER_LOGIN:-}" ]]; then
    gh api --paginate "repos/${REPO}/issues/${ISSUE_NUMBER}/comments?per_page=100" \
        --jq ".[] | select((.user.login | ascii_downcase) == (\"${OWNER_LOGIN}\" | ascii_downcase)) | .body" 2>/dev/null \
      | { grep -oE '<!-- swbm-local-cost:v1 session=[0-9A-Za-z-]+ usd=[0-9.]+' || true; } \
      | sed -E 's/.*session=([0-9A-Za-z-]+) usd=([0-9.]+).*/new \1 \2/' || true
  fi
  { printf '%s\n' "${body}" | grep -oE '<!-- claude-cost-usd:[0-9.]+ local:[0-9A-Za-z-]+' || true; } \
    | sed -E 's/.*claude-cost-usd:([0-9.]+) local:([0-9A-Za-z-]+).*/old \2 \1/'
)"
local_usd="$(printf '%s\n' "${local_rows}" | awk '
  NF == 3 {
    key = substr($2, 1, 8); seen[key] = 1
    if ($1 == "new") last[$2] = $3; else s += $3
  }
  END {
    for (k in last) s += last[k]
    n = 0; for (k in seen) n++
    if (n > 0) printf "%.4f %d", s, n
  }')"
total_usd="$(printf '%s\n%s\n' "${actions_usd%% *}" "${local_usd%% *}" | { grep -E '^[0-9.]+$' || true; } | sum_usd)"

message="【対応終了】${status}(#${ISSUE_NUMBER})
issue: ${ISSUE_URL}"
if [[ -n "${pr_url}" ]]; then
  message="${message}
修正のPR: ${pr_url}"
fi

if [[ -n "${total_usd}" ]]; then
  read -r usd _ <<< "${total_usd}"
  rate="$(curl -fsSL --max-time 10 'https://api.frankfurter.dev/v1/latest?base=USD&symbols=JPY' 2>/dev/null \
    | jq -er '.rates.JPY' 2>/dev/null || true)"
  [[ -z "${rate}" ]] && rate="${USD_JPY_RATE:-150}"
  to_jpy() { awk -v u="$1" -v r="${rate}" 'BEGIN { printf "%.1f", u * r }'; }
  message="${message}
Claudeの費用の合計(API換算の目安): 約$(to_jpy "${usd}")円(\$${usd}、1ドル=${rate}円)"
  if [[ -n "${actions_usd}" ]]; then
    read -r ausd aruns <<< "${actions_usd}"
    message="${message}
- GitHub Actions: 約$(to_jpy "${ausd}")円(\$${ausd}、${aruns}回)"
  fi
  if [[ -n "${local_usd}" ]]; then
    read -r lusd lsessions <<< "${local_usd}"
    message="${message}
- 手元の Claude Code: 約$(to_jpy "${lusd}")円(\$${lusd}、${lsessions}セッション。サブスクリプションなら実際の支払いは月額のまま)"
  fi
fi

# メンションが飛ばないよう allowed_mentions を空にする(報告者への連絡はbotがする)
# flags: 4(SUPPRESS_EMBEDS)で、リンクのプレビュー(OGP)を出さない
payload="$(jq -n --arg content "${message}" '{content: $content, allowed_mentions: {parse: []}, flags: 4}')"

curl -fsS -X POST \
  -H "Content-Type: application/json" \
  -d "${payload}" \
  "${DISCORD_WEBHOOK_URL}?thread_id=${thread_id}" > /dev/null

echo "Discordのスレッド ${thread_id} に対応終了を通知しました"
