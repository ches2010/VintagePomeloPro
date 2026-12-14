#!/usr/bin/env bash
# ModelScope notebook 构建脚本：SDK 已预装，跳过下载。
#
# 用法（在仓库根目录）：
#   bash scripts/notebook-build.sh            # 子模块 + 无签名 profile
#   bash scripts/notebook-build.sh --build    # 上面做完再跑 hap-unsigned
#
# SDK 检测顺序：PATH 里的 hvigorw → $DEVECO_SDK_HOME → 常见预装路径。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
LOG="${LOG:-build.log}"

log() { printf '\033[32m[notebook]\033[0m %s\n' "$*"; }
die() { printf '\033[31m[notebook] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

[ -f build.sh ] || die "请在 VintagePomeloPro 仓库根目录运行"

# ── 0. 环境快照（notebook 磁盘/内存有限，先看清楚）──────────
log "磁盘:"; df -h . | tail -1
log "内存:"; free -g 2>/dev/null | awk 'NR==2{print "  total "$2"G used "$3"G"}' || true
log "CPU : $(nproc 2>/dev/null || echo '?') cores"

# ── 1. SDK ─────────────────────────────────────────────────
SDK_TOOLS=""
if command -v hvigorw >/dev/null 2>&1; then
  SDK_TOOLS="$(cd "$(dirname "$(command -v hvigorw)")/.." && pwd)"
elif [ -n "${DEVECO_SDK_HOME:-}" ]; then
  SDK_TOOLS="$(cd "$DEVECO_SDK_HOME/.." && pwd)"
else
  for c in /mnt/workspace/command-line-tools /mnt/workspace/sdk \
           /opt/command-line-tools /opt/harmony /root/command-line-tools; do
    if [ -x "$c/bin/hvigorw" ]; then SDK_TOOLS="$c"; break; fi
  done
fi
[ -n "$SDK_TOOLS" ] || die "未找到 SDK：请 export DEVECO_SDK_HOME=<...>/sdk 或把 command-line-tools/bin 加进 PATH"
[ -x "$SDK_TOOLS/bin/hvigorw" ] || die "hvigorw 不在 $SDK_TOOLS/bin"

export DEVECO_SDK_HOME="${DEVECO_SDK_HOME:-$SDK_TOOLS/sdk}"
export OHOS_SDK="$SDK_TOOLS/sdk/default/openharmony"
export PATH="$SDK_TOOLS/bin:$PATH"
log "SDK: $SDK_TOOLS"
log "DEVECO_SDK_HOME=$DEVECO_SDK_HOME"
hvigorw --version || true

# ── 2. 子模块（winehua/* 全部公开，无需 PAT）────────────────
log "初始化子模块"
git config --global --add safe.directory "$ROOT"
git config --global url."https://github.com/".insteadOf "git@github.com:"
git submodule sync --recursive
git submodule update --init --recursive --depth 1

# ── 3. 无签名 profile ──────────────────────────────────────
log "生成无签名 build-profile.json5"
python3 - <<'PY'
import json, pathlib, re
src = pathlib.Path('build-profile.json5.example').read_text(encoding='utf-8')
text = re.sub(r'(?m)^\s*//.*$', '', src)
text = re.sub(r',(\s*[}\]])', r'\1', text)
data = json.loads(text)
app = data.setdefault('app', {})
app['signingConfigs'] = []
for product in app.get('products', []):
    product.pop('signingConfig', None)
pathlib.Path('build-profile.json5').write_text(
    json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
print('  signingConfigs:', app['signingConfigs'])
PY

if [ "${1:-}" = "--build" ]; then
  log "开始构建（日志同时写入 $LOG）"
  ./build.sh hap-unsigned arm64 2>&1 | tee "$LOG"
  log "产物:"
  ls -lh entry/build/default/outputs/default/*.hap 2>/dev/null || die "未找到 HAP"
else
  log "环境就绪。下一步：bash scripts/notebook-build.sh --build"
fi
