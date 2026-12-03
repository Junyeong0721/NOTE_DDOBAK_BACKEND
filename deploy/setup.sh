#!/usr/bin/env bash
# 또박 서버 처음 설치 (Ubuntu 24.04 / Oracle Cloud ARM). 한 번만 실행한다.
#   사용: curl -fsSL https://raw.githubusercontent.com/Junyeong0721/NOTE_DDOBAK_BACKEND/main/deploy/setup.sh | bash -s -- <주소>
#   예:   ... | bash -s -- ddobak.duckdns.org
# 하는 일: Java 21·MySQL·Node 22·Caddy(https 자동) 설치 → 방화벽 80·443 열기 → DB·계정 만들기
#          → 코드 받아 빌드(update.sh) → 서비스 등록 → https 주소로 열기
set -euo pipefail

DOMAIN="${1:-}"
if [ -z "$DOMAIN" ]; then
  echo "[또박] 주소를 같이 적어 주세요. 예: bash setup.sh ddobak.duckdns.org"
  exit 1
fi
APP=/opt/ddobak          # 서버 프로그램(app.jar)·설정(secret.yaml)
SRC=$APP/src             # 받은 코드 (백엔드·프론트)
WEB=/var/www/ddobak      # 화면 파일 (프론트 빌드 결과)
RAW=https://raw.githubusercontent.com/Junyeong0721/NOTE_DDOBAK_BACKEND/main/deploy
step() { echo; echo "[또박] $*"; }

step "1/7 프로그램 설치 (Java 21, MySQL, Node 22, Caddy) — 몇 분 걸려요"
sudo apt-get update -y
echo iptables-persistent iptables-persistent/autosave_v4 boolean true | sudo debconf-set-selections
echo iptables-persistent iptables-persistent/autosave_v6 boolean true | sudo debconf-set-selections
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  openjdk-21-jdk-headless mysql-server git curl rsync openssl gnupg iptables-persistent
if ! node -v 2>/dev/null | grep -qE '^v(2[2-9]|[3-9][0-9])'; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y nodejs
fi
# Caddy(웹서버·https 자동)는 Ubuntu 기본 저장소 것을 쓴다
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y caddy

step "2/7 서버 방화벽에서 80·443(웹) 열기"
# Oracle의 Ubuntu는 기본으로 22(SSH) 말고는 막는 규칙(REJECT)이 있어서, 그 앞에 허용 규칙을 넣는다
for port in 443 80; do
  if ! sudo iptables -C INPUT -p tcp -m state --state NEW --dport "$port" -j ACCEPT 2>/dev/null; then
    line=$(sudo iptables -L INPUT --line-numbers | awk '/REJECT/ {print $1; exit}')
    if [ -n "$line" ]; then
      sudo iptables -I INPUT "$line" -p tcp -m state --state NEW --dport "$port" -j ACCEPT
    else
      sudo iptables -A INPUT -p tcp -m state --state NEW --dport "$port" -j ACCEPT
    fi
  fi
done
sudo netfilter-persistent save >/dev/null

step "3/7 앱 계정·폴더·설정 파일"
id ddobak >/dev/null 2>&1 || sudo useradd --system --home-dir "$APP" --shell /usr/sbin/nologin ddobak
sudo mkdir -p "$APP" "$SRC" "$WEB"
sudo chown "$(id -un)": "$SRC"
if ! sudo test -f "$APP/secret.yaml"; then
  DB_PW=$(openssl rand -hex 20)
  sudo tee "$APP/secret.yaml" >/dev/null <<YAML
# 또박 서버 비밀 설정 (이 파일은 서버에만 있음). 바꾼 뒤: sudo systemctl restart ddobak
spring:
  datasource:
    password: "$DB_PW"
ddobak:
  ocr:
    google:
      api-key: ""   # Google Vision 키 (글씨 보정)
  advice:
    gemini:
      api-key: ""   # Gemini 키 (연습 조언·노트 요약)
YAML
fi
sudo chown ddobak:ddobak "$APP/secret.yaml"
sudo chmod 600 "$APP/secret.yaml"

step "4/7 MySQL: ddobak DB·계정"
DB_PW=$(sudo awk -F'"' '/password:/ {print $2; exit}' "$APP/secret.yaml")
sudo mysql <<SQL
CREATE DATABASE IF NOT EXISTS ddobak CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
CREATE USER IF NOT EXISTS 'ddobak'@'localhost' IDENTIFIED BY '$DB_PW';
ALTER USER 'ddobak'@'localhost' IDENTIFIED BY '$DB_PW';
GRANT ALL PRIVILEGES ON ddobak.* TO 'ddobak'@'localhost';
FLUSH PRIVILEGES;
SQL

step "5/7 서비스 등록 (서버가 꺼져도 자동으로 다시 켜짐)"
curl -fsSL "$RAW/ddobak.service" | sudo tee /etc/systemd/system/ddobak.service >/dev/null
curl -fsSL "$RAW/update.sh" | sudo tee /usr/local/bin/ddobak-update >/dev/null
sudo chmod +x /usr/local/bin/ddobak-update
sudo systemctl daemon-reload
sudo systemctl enable ddobak >/dev/null

step "6/7 코드 받기·빌드·켜기"
ddobak-update

step "7/7 웹서버(Caddy): https://$DOMAIN"
curl -fsSL "$RAW/Caddyfile" | sed "s/{\$DDOBAK_DOMAIN}/$DOMAIN/" | sudo tee /etc/caddy/Caddyfile >/dev/null
sudo systemctl enable caddy >/dev/null
sudo systemctl reload caddy || sudo systemctl restart caddy

echo
echo "============================================================"
echo " [또박] 설치 끝!  https://$DOMAIN"
echo "  - 처음 열 때 https 인증서를 받느라 1분쯤 걸릴 수 있어요"
echo "  - AI 키 넣기: sudo nano $APP/secret.yaml → 저장 → sudo systemctl restart ddobak"
echo "  - 코드 업데이트: ddobak-update"
echo "============================================================"
