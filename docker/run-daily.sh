#!/bin/sh
export TZ=Asia/Shanghai
cd /app

# 手动立即跑可传 --now 跳过随机延时
if [ "$1" != "--now" ]; then
  MAX_DELAY="${SMZDM_MAX_DELAY:-1800}"
  if [ "$MAX_DELAY" -gt 0 ] 2>/dev/null; then
    D=$((RANDOM % MAX_DELAY))
    echo "[$(date '+%F %T')] random delay ${D}s..."
    sleep "$D"
  fi
fi

LOG="/logs/$(date +%F).log"
{
  echo "================ $(date '+%F %T') ================"
  if [ "$SMZDM_AUTO_PULL" = "1" ]; then
    git pull --ff-only || echo "git pull failed, using local code"
  fi
  if ! node -e "require('got');require('crypto-js')" >/dev/null 2>&1; then
    npm install --no-save --omit=dev --no-audit --no-fund --registry=https://registry.npmmirror.com got@11 crypto-js
  fi
  echo "--- checkin ---"
  node smzdm_checkin.js
  if [ "$SMZDM_ENABLE_LOTTERY" = "1" ]; then
    echo "--- lottery ---"
    node smzdm_lottery.js
  fi
  if [ "$SMZDM_ENABLE_TASK" = "1" ]; then
    echo "--- task ---"
    node smzdm_task.js
  fi
} 2>&1 | tee -a "$LOG"
