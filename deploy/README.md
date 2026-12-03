# 또박 배포 (Oracle Cloud 무료 서버 + 무료 주소 + https)

서버 한 대(Ubuntu 24.04, Oracle Always Free ARM)에 전부 올린다.

```
iPad / 브라우저 ──https──▶ Caddy(80·443, 인증서 자동)
                              ├─ /api/*  → Spring Boot (127.0.0.1:8081, systemd: ddobak)
                              └─ 그 밖   → /var/www/ddobak (프론트 빌드 결과)
                                              Spring Boot ─▶ MySQL (같은 서버)
```

| 파일 | 하는 일 |
|---|---|
| `setup.sh` | 처음 한 번: Java 21·MySQL·Node 22·Caddy 설치, 서버 방화벽 80·443 열기, DB·계정·`/opt/ddobak/secret.yaml` 만들기, 서비스 등록, 빌드·켜기, https 설정 |
| `update.sh` | 업데이트 (`ddobak-update` 명령으로 설치됨): GitHub main 코드를 받아 빌드하고 다시 켬. DB 변경(Flyway V7…)은 켜질 때 자동 적용 |
| `ddobak.service` | Spring Boot 서비스 (꺼지면 자동 재시작, 로그인 쿠키 Secure) |
| `Caddyfile` | 웹서버: https, `/api`는 서버로, 나머지는 화면 파일 |

## 처음 설치
1. Oracle 콘솔: Compute → Instances → Create instance (Ubuntu 24.04, `VM.Standard.A1.Flex` 2 OCPU·12GB, public IPv4, SSH 키 저장)
2. Oracle 콘솔: 인스턴스 → Subnet → Security List → **Add Ingress Rules**: 소스 `0.0.0.0/0`, TCP, 포트 `80`, `443`
3. DuckDNS: 주소(예: `ddobak.duckdns.org`)의 IP를 서버의 Public IP로 저장
4. PC PowerShell에서 접속: `ssh -i <키 파일> ubuntu@<Public IP>`
5. 서버에서 한 줄:
   ```bash
   curl -fsSL https://raw.githubusercontent.com/Junyeong0721/NOTE_DDOBAK_BACKEND/main/deploy/setup.sh | bash -s -- ddobak.duckdns.org
   ```
6. `https://ddobak.duckdns.org` 열기 → iPad Safari 공유 → **홈 화면에 추가**

## 자주 쓰는 명령 (서버에서)
| 하고 싶은 것 | 명령 |
|---|---|
| 새 코드로 업데이트 | `ddobak-update` |
| AI 키 넣기 | `sudo nano /opt/ddobak/secret.yaml` → 저장 → `sudo systemctl restart ddobak` |
| 서버 로그 보기 | `sudo journalctl -u ddobak -n 100 --no-pager` |
| 상태 보기 | `systemctl status ddobak caddy mysql --no-pager` |
| 시연 데이터 넣기 | PC에서 `scp -i <키> seed.sql ubuntu@<IP>:~` → 서버에서 `sudo mysql --default-character-set=utf8mb4 ddobak < ~/seed.sql` |

## 확인한 것 (2026-12-03, Ubuntu 24.04 + MySQL 8.0 + Caddy 2.6)
- MySQL 8.0에서 Flyway V1~V6 적용·서버 켜짐, 시연 데이터 `seed.sql` 넣기(두 번 넣어도 중복 없음)
- Caddy 설정 검사 통과, `/`·깊은 주소 200, `/api/auth/me` 401(서버 연결), 빌드 파일 gzip·1년 캐시, index.html no-cache
- 화면에서 로그인 → 새로고침 뒤 로그인 유지 → 커뮤니티 20개 + 더 보기
- `update.sh`: 코드 받기·화면 빌드·복사·켜짐 확인 (Gradle 빌드는 실제 서버에서 처음 확인)
