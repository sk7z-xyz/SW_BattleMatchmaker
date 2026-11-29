#!/usr/bin/env bash
# Claudeの実行ログから、API換算の費用の目安(total_cost_usd)を取り出し、円にも換算する。
# この値はClaude Codeが手元で計算した推定値で、実際の請求額ではない。
set -euo pipefail

usd=""
if [[ -n "${EXECUTION_FILE:-}" && -f "${EXECUTION_FILE}" ]]; then
  # ファイルが配列でも単一オブジェクトでも、type が result のものを探す
  usd="$(jq -r '[.. | objects | select(.type? == "result") | .total_cost_usd? // empty] | last // empty' "${EXECUTION_FILE}" 2>/dev/null || true)"
fi

# 使ったモデルとトークン数(入力はキャッシュの読み書きを含めた合計)
if [[ -n "${EXECUTION_FILE:-}" && -f "${EXECUTION_FILE}" ]]; then
  # モデルが記録されていなければ何も出さない。モデルは出力の多い順(主に使ったものが先)
  usage="$(jq -r '[.. | objects | select(.type? == "result") | .modelUsage? // empty] | last // {}
    | select(length > 0)
    | [ (to_entries | sort_by(-(.value.outputTokens // 0)) | map(.key) | join(",")),
        ([.[] | (.inputTokens // 0) + (.cacheReadInputTokens // 0) + (.cacheCreationInputTokens // 0)] | add // 0),
        ([.[] | .cacheReadInputTokens // 0] | add // 0),
        ([.[] | .outputTokens // 0] | add // 0) ] | @tsv' "${EXECUTION_FILE}" 2>/dev/null || true)"
  if [[ -n "${usage}" ]]; then
    IFS=$'\t' read -r model tokens_in tokens_cached tokens_out <<< "${usage}"
    if [[ -n "${model}" ]]; then
      {
        echo "model=${model}"
        echo "tokens_in=${tokens_in}"
        echo "tokens_cached=${tokens_cached}"
        echo "tokens_out=${tokens_out}"
      } >> "${GITHUB_OUTPUT}"
      echo "モデル: ${model} / トークン: 入力 ${tokens_in}(うちキャッシュ ${tokens_cached})・出力 ${tokens_out}" >> "${GITHUB_STEP_SUMMARY}"
    fi
  fi
fi

if [[ -z "${usd}" ]]; then
  echo "API換算の費用: 取得できませんでした" >> "${GITHUB_STEP_SUMMARY}"
  exit 0
fi

usd_fmt="$(printf '%.4f' "${usd}")"
echo "usd=${usd_fmt}" >> "${GITHUB_OUTPUT}"

# 為替レート(1ドルあたりの円)。欧州中央銀行の参考レートを無料のAPIから取る。
# 取れなければ、リポジトリ変数 USD_JPY_RATE、それもなければ 150 を使う。
rate_note="ECB参考レート"
rate="$(curl -fsSL --max-time 10 'https://api.frankfurter.dev/v1/latest?base=USD&symbols=JPY' 2>/dev/null \
  | jq -er '.rates.JPY' 2>/dev/null || true)"
if [[ -z "${rate}" ]]; then
  rate="${USD_JPY_RATE:-150}"
  rate_note="固定レート"
fi

jpy="$(awk -v u="${usd}" -v r="${rate}" 'BEGIN { printf "%.1f", u * r }')"
echo "jpy=${jpy}" >> "${GITHUB_OUTPUT}"
echo "rate=${rate}" >> "${GITHUB_OUTPUT}"

{
  echo "API換算の費用の目安: 約${jpy}円(\$${usd_fmt}、1ドル=${rate}円・${rate_note})"
} >> "${GITHUB_STEP_SUMMARY}"
