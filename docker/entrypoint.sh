#!/bin/sh
set -e
export TZ=Asia/Shanghai

apk add --no-cache git tzdata >/dev/null 2>&1 || apk add --no-cache git tzdata

cd /app
# 仓库根目录已挂载到 /app；若目录为空则自动拉取上游代码
if [ ! -f smzdm_checkin.js ]; then
  git init .
  git remote add origin https://github.com/hex-ci/smzdm_script.git 2>/dev/null || true
  git fetch origin main && git checkout -f FETCH_HEAD || true
fi

# 安装脚本依赖（原仓库 package.json 未声明 got，bot.js 实际依赖 got@11）
if ! node -e "require('got');require('crypto-js')" >/dev/null 2>&1; then
  npm install --no-save --omit=dev --no-audit --no-fund --registry=https://registry.npmmirror.com got@11 crypto-js
fi

# 导出环境变量供 crond 子进程读取（crond 默认不会继承 PID 1 环境变量）
: > /etc/smzdm.env
chmod 600 /etc/smzdm.env
export_env() {
  key="$1"
  val="$(printenv "$key" || true)"
  if [ -n "$val" ]; then
    esc="$(printf '%s' "$val" | sed 's/\\/\\\\/g; s/"/\\"/g; s/\$/\\$/g; s/`/\\`/g')"
    printf 'export %s="%s"\n' "$key" "$esc" >> /etc/smzdm.env
  fi
}
for k in $(printenv | cut -d= -f1 | grep -E '^(SMZDM_|PUSH_PLUS_|SC_KEY|TG_BOT_|WECOM_BOT_|BARK_|SERVERCHAN_|PUSHME_|QYWX_|QL_)' || true); do
  export_env "$k"
done

# 每天 07:00 触发，run-daily.sh 内随机 sleep 0~SMZDM_MAX_DELAY 秒
cat > /etc/crontabs/root <<CRON
TZ=Asia/Shanghai
0 7 * * * TZ=Asia/Shanghai . /etc/smzdm.env && /usr/local/bin/run-daily.sh >> /logs/cron.log 2>&1
CRON

echo "smzdm container ready. crond started."
exec crond -f -l 8
