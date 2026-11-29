#!/usr/bin/env bash
# コメントされたのが PR なら、その PR が対応している issue を探す。
# Discord のスレッドの目印・費用の記録・作成者の確認は、どれも元の issue を見るため。
#   PR のブランチ名 claude/issue-<番号>-… から読む。なければ PR 本文の「Closes #<番号>」から読む。
# 出力(GITHUB_OUTPUT): issue_number, issue_url, issue_author, issue_body, pr_url(PR のときだけ)
set -euo pipefail

number="${COMMENTED_NUMBER}"
pr_url=""
if [[ -n "${IS_PR:-}" ]]; then
  pr_url="$(gh api "repos/${REPO}/pulls/${number}" --jq '.html_url')"
  head_ref="$(gh api "repos/${REPO}/pulls/${number}" --jq '.head.ref')"
  pr_body="$(gh api "repos/${REPO}/pulls/${number}" --jq '.body // ""')"
  issue=""
  if [[ "${head_ref}" =~ ^claude/issue-([0-9]+)- ]]; then
    issue="${BASH_REMATCH[1]}"
  elif [[ "${pr_body}" =~ ([Cc]loses|[Ff]ixes|[Rr]esolves)[[:space:]]+#([0-9]+) ]]; then
    issue="${BASH_REMATCH[2]}"
  fi
  if [[ -z "${issue}" ]]; then
    echo "PR #${number} に対応する issue が分かりません(通知と費用の記録はしません)"
    exit 0
  fi
  number="${issue}"
fi

issue_json="$(gh api "repos/${REPO}/issues/${number}")"
delimiter="EOF_$(openssl rand -hex 8)"
{
  echo "issue_number=${number}"
  echo "issue_url=$(jq -r '.html_url' <<< "${issue_json}")"
  echo "issue_author=$(jq -r '.user.login' <<< "${issue_json}")"
  echo "pr_url=${pr_url}"
  echo "issue_body<<${delimiter}"
  jq -r '.body // ""' <<< "${issue_json}"
  echo "${delimiter}"
} >> "${GITHUB_OUTPUT}"
echo "対応する issue: #${number}${pr_url:+(PR ${pr_url})}"
