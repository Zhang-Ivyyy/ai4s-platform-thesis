#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

SERVER="${1:-root@84.32.55.10}"
START_PORT="${2:-18082}"
BIND_HOST="${3:-0.0.0.0}"
REMOTE_DIR="/opt/qingzhitanda-v12"
PID_FILE="${REMOTE_DIR}/.server.pid"
LOG_FILE="/var/log/qingzhitanda_v12.log"

if [ ! -f "${SCRIPT_DIR}/index.html" ]; then
  echo "[ERROR] 未在脚本目录找到 index.html：${SCRIPT_DIR}" >&2
  exit 1
fi

echo "[1/5] 准备远端目录并上传 index.html、assets/、pdfs/ 及配套文件到 ${SERVER}:${REMOTE_DIR} ..."
ssh "$SERVER" "mkdir -p '${REMOTE_DIR}/pdfs' '${REMOTE_DIR}/assets/cif' '${REMOTE_DIR}/vendor'"
scp "${SCRIPT_DIR}/index.html" "${SERVER}:${REMOTE_DIR}/index.html"

if [ -f "${SCRIPT_DIR}/HANDOFF_API_CONTRACT.md" ]; then
  scp "${SCRIPT_DIR}/HANDOFF_API_CONTRACT.md" "${SERVER}:${REMOTE_DIR}/HANDOFF_API_CONTRACT.md"
fi

if [ -d "${SCRIPT_DIR}/assets" ]; then
  echo "    -> 上传本地 assets/ 目录（含 CIF 结构文件）..."
  scp -r "${SCRIPT_DIR}/assets/." "${SERVER}:${REMOTE_DIR}/assets/"
fi

if [ -d "${SCRIPT_DIR}/structure_supplement_20261215" ]; then
  echo "    -> 上传 structure_supplement_20261215/ 增补包..."
  scp -r "${SCRIPT_DIR}/structure_supplement_20261215" "${SERVER}:${REMOTE_DIR}/"
fi

if [ -d "${SCRIPT_DIR}/pdfs" ] && compgen -G "${SCRIPT_DIR}/pdfs/*.pdf" > /dev/null; then
  echo "    -> 上传本地 pdfs/*.pdf 论文原文..."
  scp "${SCRIPT_DIR}/pdfs/"*.pdf "${SERVER}:${REMOTE_DIR}/pdfs/"
else
  echo "    -> 本地脚本目录未发现 pdfs/*.pdf，将自动检查并复用服务器既有目录的 pdfs/"
fi

echo "[2/5] 远端复用/补齐 pdfs/、assets/cif/ 与同源 PDF.js 依赖..."
ssh "$SERVER" bash -s "$REMOTE_DIR" << 'VENDOR_EOF'
set -euo pipefail
REMOTE_DIR="$1"

# 若本次未从本地上传 pdfs，自动尝试从服务器既有目录复用 P01~P10.pdf
if ! compgen -G "${REMOTE_DIR}/pdfs/*.pdf" > /dev/null; then
  for OLD_DIR in "/opt/qingzhitanda-v12-dev" "/opt/qingzhitanda-demo"; do
    if [ -d "${OLD_DIR}/pdfs" ] && compgen -G "${OLD_DIR}/pdfs/*.pdf" > /dev/null; then
      cp -n "${OLD_DIR}/pdfs/"*.pdf "${REMOTE_DIR}/pdfs/"
      echo "    [OK] 已从 ${OLD_DIR}/pdfs/ 复用论文 PDF 文件"
      break
    fi
  done
fi

# 若 assets/cif 为空但 structure_supplement_20261215/cif 存在，自动同步补齐
if ! compgen -G "${REMOTE_DIR}/assets/cif/*.cif" > /dev/null && [ -d "${REMOTE_DIR}/structure_supplement_20261215/cif" ]; then
  cp -n "${REMOTE_DIR}/structure_supplement_20261215/cif/"*.cif "${REMOTE_DIR}/assets/cif/"
  echo "    [OK] 已从 structure_supplement_20261215/cif/ 补齐 assets/cif/"
fi

JS_OUT="${REMOTE_DIR}/vendor/pdf.min.js"
WK_OUT="${REMOTE_DIR}/vendor/pdf.worker.min.js"

valid_js() {
  [ -f "$1" ] && [ "$(wc -c < "$1")" -gt 50000 ] && ! head -c 64 "$1" | grep -qi "<html"
}

# 优先复用同服务器旧目录中已缓存且有效的 PDF.js
if ! valid_js "$JS_OUT" || ! valid_js "$WK_OUT"; then
  for OLD_DIR in "/opt/qingzhitanda-v12-dev" "/opt/qingzhitanda-demo"; do
    if valid_js "${OLD_DIR}/vendor/pdf.min.js" && valid_js "${OLD_DIR}/vendor/pdf.worker.min.js"; then
      cp -f "${OLD_DIR}/vendor/pdf.min.js" "$JS_OUT"
      cp -f "${OLD_DIR}/vendor/pdf.worker.min.js" "$WK_OUT"
      echo "    [OK] 已复用 ${OLD_DIR}/vendor/ 的本地 PDF.js"
      break
    fi
  done
fi

if ! valid_js "$JS_OUT" || ! valid_js "$WK_OUT"; then
  CACHED=0
  for BASE_URL in \
    "https://cdn.staticfile.net/pdf.js/3.11.174" \
    "https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174" \
    "https://cdn.jsdelivr.net/npm/pdfjs-dist@3.11.174/build"; do
    rm -f "${JS_OUT}.tmp" "${WK_OUT}.tmp"
    if curl -fsSL --connect-timeout 8 --max-time 25 "${BASE_URL}/pdf.min.js" -o "${JS_OUT}.tmp" \
       && curl -fsSL --connect-timeout 8 --max-time 25 "${BASE_URL}/pdf.worker.min.js" -o "${WK_OUT}.tmp" \
       && valid_js "${JS_OUT}.tmp" && valid_js "${WK_OUT}.tmp"; then
      mv -f "${JS_OUT}.tmp" "$JS_OUT"
      mv -f "${WK_OUT}.tmp" "$WK_OUT"
      CACHED=1
      echo "    [OK] 已缓存同源 PDF.js：${BASE_URL}"
      break
    fi
    rm -f "${JS_OUT}.tmp" "${WK_OUT}.tmp"
  done
  if [ "$CACHED" -ne 1 ]; then
    echo "    [WARN] 远端未能缓存 PDF.js，运行时将回退浏览器内嵌视图或「高亮文本」模式" >&2
  fi
fi
VENDOR_EOF

echo "[3/5] 精准停止本目录旧实例并检测可用端口（默认从 ${START_PORT} 起，自动避让 80 / 443 / 8080 / 8081 / 18080 / 18081 及已占用端口）..."
ssh "$SERVER" bash -s "$REMOTE_DIR" "$START_PORT" "$BIND_HOST" "$PID_FILE" "$LOG_FILE" << 'REMOTE_EOF'
set -euo pipefail
REMOTE_DIR="$1"
PORT="$2"
BIND_HOST="$3"
PID_FILE="$4"
LOG_FILE="$5"

# 1) 仅按 PID 文件校验命令行后精准停止本部署目录的旧进程，绝不误杀其他端口服务
if [ -f "$PID_FILE" ]; then
  OLD_PID="$(cat "$PID_FILE" 2>/dev/null || true)"
  if [ -n "$OLD_PID" ] && [ -d "/proc/${OLD_PID}" ] && tr '\0' ' ' < "/proc/${OLD_PID}/cmdline" | grep -q -- "${REMOTE_DIR}"; then
    kill "$OLD_PID" 2>/dev/null || true
    for _ in 1 2 3 4 5 6; do
      [ ! -d "/proc/${OLD_PID}" ] && break
      sleep 0.5
    done
    [ -d "/proc/${OLD_PID}" ] && kill -9 "$OLD_PID" 2>/dev/null || true
  fi
  rm -f "$PID_FILE"
fi

is_blocked() {
  case "$1" in
    80|443|8080|8081|18080|18081) return 0 ;;
    *) return 1 ;;
  esac
}

port_in_use() {
  ss -tuln 2>/dev/null | grep -qE "[:.]${1}[[:space:]]" || netstat -tuln 2>/dev/null | grep -qE "[:.]${1}[[:space:]]"
}

while is_blocked "$PORT" || port_in_use "$PORT"; do
  echo "    [INFO] 端口 ${PORT} 已避让或被占用，尝试 $((PORT + 1))..."
  PORT=$((PORT + 1))
done

nohup python3 -m http.server "$PORT" --bind "$BIND_HOST" --directory "$REMOTE_DIR" >"$LOG_FILE" 2>&1 &
NEW_PID=$!
echo "$NEW_PID" > "$PID_FILE"

echo "[4/5] 执行 HTTP 健康检查与文件完整性核验..."
HEALTH_OK=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if [ -d "/proc/${NEW_PID}" ] && curl -fsS --max-time 2 "http://127.0.0.1:${PORT}/index.html" | grep -q "清智探达 V1.2"; then
    HEALTH_OK=1
    break
  fi
  sleep 0.5
done

if [ "$HEALTH_OK" -ne 1 ]; then
  echo "[ERROR] HTTP 健康检查失败，最近日志如下：" >&2
  tail -n 20 "$LOG_FILE" >&2 || true
  exit 1
fi

echo "    --- 版本号检查 ---"
if grep -qE '1\.2\.[0-9]+' "${REMOTE_DIR}/index.html"; then
  echo "    [WARN] index.html 中仍检测到三位子版本号，请复查！"
else
  echo "    [OK] index.html 已确认为最终 V1.2（无子版本号残留）"
fi

echo "    --- assets/cif 检查 ---"
ls -lh "${REMOTE_DIR}/assets/cif/" 2>/dev/null || echo "    [WARN] assets/cif/ 为空"
for CIF in UIO-66.cif ZIF-7.cif ZIF-9.cif; do
  CODE="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PORT}/assets/cif/${CIF}")"
  echo "    HTTP ${CODE} -> /assets/cif/${CIF}"
done

echo "    --- pdfs/ 检查（P01~P10）---"
PDF_CNT="$(find "${REMOTE_DIR}/pdfs" -maxdepth 1 -name 'P*.pdf' 2>/dev/null | wc -l | tr -d ' ')"
echo "    已就位 PDF 数量：${PDF_CNT} / 10"
ls -lh "${REMOTE_DIR}/pdfs/" 2>/dev/null || true
for NUM in 01 02 03 04 05 06 07 08 09 10; do
  CODE="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${PORT}/pdfs/P${NUM}.pdf")"
  if [ "$CODE" != "200" ]; then
    echo "    [WARN] HTTP ${CODE} -> /pdfs/P${NUM}.pdf 缺失或不可访问！"
  fi
done

echo "    --- vendor/ PDF.js 检查 ---"
ls -lh "${REMOTE_DIR}/vendor/" 2>/dev/null || true

echo ""
echo "[5/5] 清智探达 V1.2 最终部署与自检完成！"
echo "实例 PID  ：${NEW_PID}（记录于 ${PID_FILE}）"
echo "监听地址  ：${BIND_HOST}:${PORT}"
echo "远端目录  ：${REMOTE_DIR}（不影响原 /opt/qingzhitanda-demo、/opt/qingzhitanda-v12-dev 及 80/8080/8081/18080/18081 服务）"
if [ "$BIND_HOST" = "127.0.0.1" ]; then
  echo "访问方式  ：ssh -N -L ${PORT}:127.0.0.1:${PORT} root@84.32.55.10 后打开 http://127.0.0.1:${PORT}/"
else
  echo "公网地址  ：http://84.32.55.10:${PORT}/"
  echo "提示      ：若外网打不开，请检查服务器防火墙或云主机安全组是否放行 TCP ${PORT} 端口。"
fi
echo "日志文件  ：${LOG_FILE}"
REMOTE_EOF
