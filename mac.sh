#!/bin/bash
# WISDOM 맥 설치 — 터미널에 한 줄 붙여 넣으면 끝 (2026-12-12 대표 "맥과 맥 칩은 설치 방법이 여전히 어렵다").
#
#   curl -fsSL https://backhung65-cpu.github.io/wisdom-intro/mac.sh | bash
#
# 하는 일: 이 맥의 칩(애플 · 인텔)을 보고 → 맞는 설치 파일을 받아 → 홈페이지의 latest.json 지문(SHA-256)과 맞춰 보고 →
# 응용 프로그램 폴더에 넣고 → 처음 열 때의 '확인되지 않은 개발자' · '손상되었습니다' 막힘을 미리 풀고 → 엽니다.
# 관리자 암호를 묻지 않습니다 (응용 프로그램 폴더에 쓸 수 없으면 내 계정의 응용 프로그램 폴더에 넣습니다).
set -euo pipefail

SITE="https://backhung65-cpu.github.io/wisdom-intro"
ID_ARM="1N2-mMfaHMxg8HVjrvZX5VrRnIuP4RFy9"     # 드라이브 '최신판/바로받기' — 판이 바뀌어도 주소는 그대로 (tools_pack.py)
ID_INTEL="1jWQ5K6unzf87TFseXKDonnCIFrvl4HJV"

say() { printf '\n\033[1m%s\033[0m\n' "$*"; }
fail() { printf '\n\033[31m%s\033[0m\n' "$*"; printf '도움이 필요하시면 카카오톡 문의방: https://open.kakao.com/o/smi51Hqi\n'; exit 1; }

[ "$(uname -s)" = "Darwin" ] || fail "이 설치는 맥 전용입니다."

# 칩 — 로제타로 켠 터미널은 인텔이라고 답하므로 한 번 더 묻는다
CHIP="intel"
if [ "$(uname -m)" = "arm64" ] || [ "$(sysctl -n sysctl.proc_translated 2>/dev/null || echo 0)" = "1" ]; then
  CHIP="arm"
fi
if [ "$CHIP" = "arm" ]; then KEY="mac-arm64"; ID="$ID_ARM"; NAME="애플 칩"; else KEY="mac-x64"; ID="$ID_INTEL"; NAME="인텔"; fi
say "WISDOM 설치를 시작합니다 — 이 맥은 '$NAME' 입니다."
echo "암호를 묻지 않습니다. 글자와 막대가 흘러가도 정상입니다 — '설치가 끝났습니다' 가 나올 때까지 기다려 주세요."

TMP="$(mktemp -d)"
MNT="$TMP/mnt"
cleanup() { hdiutil detach "$MNT" -quiet >/dev/null 2>&1 || true; rm -rf "$TMP"; }
trap cleanup EXIT

# 최신판 정보 — 지문이 있으면 받은 파일과 맞춰 본다 (없으면 넘어간다)
SHA=""
if curl -fsSL "$SITE/latest.json?t=$(date +%s)" -o "$TMP/latest.json" 2>/dev/null; then
  SHA="$(sed -n "/\"$KEY\"/,/}/p" "$TMP/latest.json" | sed -n 's/.*"sha256": *"\([0-9a-f]\{64\}\)".*/\1/p' | head -1)"
  VER="$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' "$TMP/latest.json" | head -1)"
  [ -n "${VER:-}" ] && echo "최신판: $VER"
fi

say "설치 파일을 받는 중입니다 (약 100MB · 1~5분)…"
URL="https://drive.usercontent.google.com/download?id=$ID&export=download&confirm=t"
curl -fL --retry 3 --progress-bar "$URL" -o "$TMP/WISDOM.dmg" || fail "받기에 실패했습니다. 인터넷 연결을 보고 같은 줄을 다시 붙여 넣어 주세요."

if [ -n "$SHA" ]; then
  GOT="$(shasum -a 256 "$TMP/WISDOM.dmg" | awk '{print $1}')"
  [ "$GOT" = "$SHA" ] || fail "받은 파일이 홈페이지의 지문과 다릅니다 (받는 중 끊겼을 수 있습니다). 같은 줄을 다시 붙여 넣어 주세요."
  echo "받은 파일 확인됨 (지문 일치)"
fi

say "응용 프로그램 폴더에 넣는 중입니다…"
mkdir -p "$MNT"
hdiutil attach "$TMP/WISDOM.dmg" -nobrowse -readonly -quiet -mountpoint "$MNT" || fail "설치 파일을 열지 못했습니다. 같은 줄을 다시 붙여 넣어 주세요."
APP="$(find "$MNT" -maxdepth 1 -name '*.app' -print -quit)"
[ -n "$APP" ] || fail "설치 파일 안에서 WISDOM 앱을 찾지 못했습니다."

# 켜져 있으면 닫는다 (업데이트로 다시 까는 경우)
osascript -e 'tell application "WISDOM" to quit' >/dev/null 2>&1 || true
sleep 2
pkill -x WISDOM >/dev/null 2>&1 || true

# 예전에 받아 꽂아 둔 WISDOM 설치 디스크 — 남아 있으면 맥이 그 사본을 열어 '손상되었습니다' 를 띄운다 (2026-12-12)
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
for V in /Volumes/*; do
  if [ -d "$V/WISDOM.app" ] && [ "$V" != "$MNT" ]; then
    "$LSREG" -u "$V/WISDOM.app" >/dev/null 2>&1 || true
    hdiutil detach "$V" -quiet -force >/dev/null 2>&1 || true
  fi
done
# 브라우저로 받아 둔 옛 설치 파일은 휴지통으로 (지우지 않는다 — 휴지통에서 되살릴 수 있다)
for F in "$HOME/Downloads"/WISDOM-설치-맥*.dmg; do
  [ -f "$F" ] && mv "$F" "$HOME/.Trash/" >/dev/null 2>&1 && echo "예전에 받은 설치 파일을 휴지통으로 옮겼습니다: $(basename "$F")"
done

DEST="/Applications"
if [ ! -w "$DEST" ]; then DEST="$HOME/Applications"; mkdir -p "$DEST"; fi
rm -rf "$DEST/WISDOM.app"
ditto "$APP" "$DEST/WISDOM.app" || fail "응용 프로그램 폴더에 넣지 못했습니다."
hdiutil detach "$MNT" -quiet >/dev/null 2>&1 || true

# 처음 열 때의 막힘을 미리 푼다 — 인터넷에서 받았다는 표시를 지우고, 서명이 깨져 있으면 이 맥에서 다시 단다(애플 칩은 서명 없이 못 켠다)
xattr -dr com.apple.quarantine "$DEST/WISDOM.app" >/dev/null 2>&1 || true
if ! codesign --verify --deep "$DEST/WISDOM.app" >/dev/null 2>&1; then
  codesign --force --deep --sign - "$DEST/WISDOM.app" >/dev/null 2>&1 || true
fi

"$LSREG" -f "$DEST/WISDOM.app" >/dev/null 2>&1 || true

say "설치가 끝났습니다. WISDOM 을 엽니다."
echo "다음부터는 응용 프로그램 폴더(또는 Launchpad)의 WISDOM 을 누르세요. 새 판은 WISDOM 이 알아서 받습니다."
open "$DEST/WISDOM.app" || echo "WISDOM 이 바로 열리지 않으면 Launchpad 에서 WISDOM 을 눌러 주세요. 막히면 시스템 설정 → 개인정보 보호 및 보안 → 맨 아래 [그래도 열기]."
echo "이 터미널 창은 닫으셔도 됩니다."
