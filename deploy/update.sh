#!/usr/bin/env bash
# 또박 업데이트: GitHub main 코드를 받아 빌드하고 서버를 다시 켠다. 사용: ddobak-update
set -euo pipefail
APP=/opt/ddobak
SRC=$APP/src
WEB=/var/www/ddobak
GH=https://github.com/Junyeong0721
step() { echo; echo "[또박] $*"; }

fetch() { # fetch <폴더> <저장소>
  if [ -d "$SRC/$1/.git" ]; then
    git -C "$SRC/$1" fetch -q origin main
    git -C "$SRC/$1" reset -q --hard origin/main
  else
    git clone -q --depth 50 "$GH/$2.git" "$SRC/$1"
  fi
  echo "  $1: $(git -C "$SRC/$1" log --oneline -1)"
}

step "코드 받기"
fetch backend NOTE_DDOBAK_BACKEND
fetch frontend NOTE_DDOBAK_FRONTEND

step "서버 빌드 (처음엔 몇 분 걸려요)"
cd "$SRC/backend"
./gradlew -q --no-daemon bootJar -x test
JAR=$(ls build/libs/*.jar | grep -v -- '-plain.jar' | head -1)
sudo install -o ddobak -g ddobak -m 644 "$JAR" "$APP/app.jar"

step "화면 빌드"
cd "$SRC/frontend"
npm ci --no-audit --no-fund --loglevel=error
npm run build --silent
sudo rsync -a --delete dist/ "$WEB/"

step "서버 다시 켜기"
sudo systemctl restart ddobak
for i in $(seq 1 60); do
  code=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8081/api/auth/me || true)
  if [ "$code" = "401" ] || [ "$code" = "200" ]; then
    echo "  서버가 켜졌어요 (${i}초)"
    exit 0
  fi
  sleep 1
done
echo "  서버가 60초 안에 안 켜졌어요. 원인 보기: sudo journalctl -u ddobak -n 80 --no-pager"
exit 1
