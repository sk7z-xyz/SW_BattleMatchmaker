#!/usr/bin/env bash
# Claudeの実行ログから、API換算の費用の目安(total_cost_usd)を取り出す。
# この値はClaude Codeが手元で計算した推定値で、実際の請求額ではない。
# Proの枠で動かしている場合、この金額を払うわけではない。
set -euo pipefail

usd=""
if [[ -n "${EXECUTION_FILE:-}" && -f "${EXECUTION_FILE}" ]]; then
  # ファイルが配列でも単一オブジェクトでも、type が result のものを探す
  usd="$(jq -r '[.. | objects | select(.type? == "result") | .total_cost_usd? // empty] | last // empty' "${EXECUTION_FILE}" 2>/dev/null || true)"
fi

if [[ -n "${usd}" ]]; then
  formatted="$(printf '%.4f' "${usd}")"
  echo "usd=${formatted}" >> "${GITHUB_OUTPUT}"
  echo "API換算の費用の目安: \$${formatted}(推定値。Proの枠で実行している場合は請求されません)" >> "${GITHUB_STEP_SUMMARY}"
else
  echo "API換算の費用: 取得できませんでした" >> "${GITHUB_STEP_SUMMARY}"
fi
