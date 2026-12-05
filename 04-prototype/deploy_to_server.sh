#!/usr/bin/env bash
set -euo pipefail

SERVER="${1:?请传入服务器地址，用法：./deploy_to_server.sh <user@服务器IP> [起始端口，默认18080]}"
SERVER_HOST="${SERVER#*@}"
REMOTE_DIR="/opt/qingzhitanda-demo"
START_PORT="${2:-18080}"

echo "[1/3] 上传静态页面到 ${SERVER}:${REMOTE_DIR} ..."
ssh "$SERVER" "mkdir -p ${REMOTE_DIR}"
scp index.html "${SERVER}:${REMOTE_DIR}/index.html"

echo "[2/3] 在远端检测可用非 80 端口并启动 HTTP 服务 ..."
ssh "$SERVER" bash -s "$REMOTE_DIR" "$START_PORT" "$SERVER_HOST" << 'REMOTE_EOF'
set -euo pipefail
REMOTE_DIR="$1"
PORT="$2"
SERVER_HOST="$3"

while ss -tuln 2>/dev/null | grep -q ":${PORT} " || netstat -tuln 2>/dev/null | grep -q ":${PORT} "; do
  PORT=$((PORT + 1))
done

pkill -f "http.server.*${REMOTE_DIR}" 2>/dev/null || true

nohup python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$REMOTE_DIR" >/var/log/qingzhitanda_demo.log 2>&1 &
sleep 1
echo "[3/3] 部署完成！访问地址：http://${SERVER_HOST}:${PORT}/"
echo "日志文件：/var/log/qingzhitanda_demo.log"
REMOTE_EOF