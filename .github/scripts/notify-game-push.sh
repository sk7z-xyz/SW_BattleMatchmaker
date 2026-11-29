#!/usr/bin/env bash
# push に含まれるコミットのうち、ゲームのファイルを変えたものだけを Discord に通知する。
# マージのコミットは出さない(中身のコミットを出す)。
set -euo pipefail

if [[ -z "${DISCORD_WEBHOOK_URL:-}" ]]; then
  echo "DISCORD_PUSH_WEBHOOK_URL が未設定なので通知しません"
  exit 0
fi

# 範囲: 前の先頭から今の先頭まで。前の先頭が分からない(強制 push など)ときは今のコミットだけ
if [[ -n "${BEFORE:-}" && ! "${BEFORE}" =~ ^0+$ ]] && git cat-file -e "${BEFORE}^{commit}" 2>/dev/null; then
  range="${BEFORE}..${AFTER}"
else
  range="${AFTER}^!"
fi

game_paths=(playlist.xml script.lua ':(glob)vehicle_*' ':(glob)vehicle_*/**')
mapfile -t lines < <(git log --no-merges --reverse --format='%h%x09%H%x09%an%x09%s' "${range}" -- "${game_paths[@]}")
if [[ ${#lines[@]} -eq 0 ]]; then
  echo "ゲームのファイルを変えたコミットはありません"
  exit 0
fi

message="📦 **${REPO##*/}** の main に、ゲームの変更が ${#lines[@]} 件入りました"
shown=0
for line in "${lines[@]}"; do
  IFS=$'\t' read -r short full author subject <<< "${line}"
  entry="
[\`${short}\`](<${SERVER_URL}/${REPO}/commit/${full}>) ${subject} - ${author}"
  # Discord の上限(2000字)を超えないようにする
  if (( ${#message} + ${#entry} > 1850 )); then
    message+="
ほか $(( ${#lines[@]} - shown )) 件"
    break
  fi
  message+="${entry}"
  shown=$((shown + 1))
done

# メンションは飛ばさず、リンクのプレビュー(OGP)も出さない(flags: 4)
payload="$(jq -n --arg content "${message}" '{content: $content, allowed_mentions: {parse: []}, flags: 4}')"
curl -fsS -X POST -H 'Content-Type: application/json' -d "${payload}" "${DISCORD_WEBHOOK_URL}" > /dev/null
echo "Discord に ${#lines[@]} 件を通知しました"
