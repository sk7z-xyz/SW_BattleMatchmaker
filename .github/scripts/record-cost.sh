#!/usr/bin/env bash
# この実行のAPI換算の費用(ドル)を、issue本文の末尾に目印として足していく。
# issueが閉じられたとき、notify-closed.sh がこれを合計して通知する。
# 本文を書き換えられるのは作成者と書き込み権限のある人だけなので、他人には偽装できない。
set -euo pipefail

if [[ -z "${COST_USD:-}" ]]; then
  echo "費用が取れなかったので記録しません"
  exit 0
fi

body="$(gh api "repos/${REPO}/issues/${ISSUE_NUMBER}" --jq '.body // ""')"
marker="<!-- claude-cost-usd:${COST_USD} run:${RUN_ID} -->"
new_body="${body}
${marker}"

jq -n --arg body "${new_body}" '{body: $body}' \
  | gh api --method PATCH "repos/${REPO}/issues/${ISSUE_NUMBER}" --input - > /dev/null

echo "issue #${ISSUE_NUMBER} に費用 \$${COST_USD} を記録しました"
