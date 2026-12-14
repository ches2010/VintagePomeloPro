#!/usr/bin/env bash
# 本机 Linux 构建准备：依赖、HarmonyOS SDK、无签名 profile。
# 用法（在仓库根目录）：
#   bash scripts/local-build-setup.sh            # 只装环境与 SDK
#   bash scripts/local-build-setup.sh --profile  # 额外生成无签名 build-profile.json5
#   bash scripts/local-build-setup.sh --build    # 生成 profile 后直接跑 hap-unsigned
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
SDK_VERSION="26.0.1.450"
SDK_ARCHIVE="commandline-tools-linux-x64-${SDK_VERSION}.zip"
SDK_DIR=".temp/ci-sdk"
SDK_ROOT=".temp/harmony"

log() { printf '\033[32m[setup]\033[0m %s\n' "$*"; }
die() { printf '\033[31m[setup] 错误:\033[0m %s\n' "$*" >&2; exit 1; }

[ -f build.sh ] || die "请在 VintagePomeloPro 仓库根目录运行"

# ── 1. 系统依赖（Debian/Ubuntu）────────────────────────────────
install_deps() {
  if ! command -v apt-get >/dev/null 2>&1; then
    log "非 apt 系统，请按 LOCAL_BUILD.md 手动安装等价依赖"
    return 0
  fi
  log "安装系统依赖（需要 sudo）"
  sudo apt-get update
  sudo apt-get install -y \
    build-essential cmake ninja-build meson pkg-config git curl unzip zip file \
    autoconf automake libtool bison flex gettext gettext-tools xz-utils \
    python3 python3-pip default-jdk \
    glslang-tools spirv-tools \
    gcc-aarch64-linux-gnu g++-aarch64-linux-gnu \
    gcc-mingw-w64-x86-64 g++-mingw-w64-x86-64 \
    gcc-mingw-w64-i686 g++-mingw-w64-i686
  # mingw-w64-tools 提供 widl；部分发行版包名不同，缺失时手动补
  sudo apt-get install -y mingw-w64-tools || log "mingw-w64-tools 未装上，i686-w64-mingw32-widl 可能缺失"
}

# ── 2. 子模块 ────────────────────────────────────────────────
init_submodules() {
  log "初始化子模块（winehua/* 全部公开，无需 PAT）"
  git config --global --add safe.directory "$ROOT"
  git config --global url."https://github.com/".insteadOf "git@github.com:"
  git submodule sync --recursive
  git submodule update --init --recursive --depth 1
}

# ── 3. HarmonyOS command-line tools ──────────────────────────
install_sdk() {
  mkdir -p "$SDK_DIR"
  if [ ! -f "$SDK_DIR/$SDK_ARCHIVE" ]; then
    log "下载 HarmonyOS command-line tools ${SDK_VERSION}（约 2.8 GB）"
    python3 scripts/prepare_ci_harmony_sdk.py download --archive "$SDK_DIR/$SDK_ARCHIVE"
  else
    log "SDK 已存在，跳过下载"
  fi
  mkdir -p "$SDK_ROOT"
  if [ ! -d "$SDK_ROOT/command-line-tools" ]; then
    log "安装 SDK"
    python3 scripts/prepare_ci_harmony_sdk.py install \
      --archive "$SDK_DIR/$SDK_ARCHIVE" --destination "$SDK_ROOT"
  fi
  local tools="$SDK_ROOT/command-line-tools"
  [ -x "$tools/bin/hvigorw" ] || die "hvigorw 缺失：$tools"
  export DEVECO_SDK_HOME="$tools/sdk"
  export OHOS_SDK="$tools/sdk/default/openharmony"
  export PATH="$tools/bin:$PATH"
  log "SDK 就绪：$tools"
  hvigorw --version || true
}

# ── 4. 无签名 build-profile.json5 ────────────────────────────
write_unsigned_profile() {
  log "生成无签名 build-profile.json5"
  python3 - <<'PY'
import json, pathlib, re
src = pathlib.Path('build-profile.json5.example').read_text(encoding='utf-8')
text = re.sub(r'(?m)^\s*//.*$', '', src)          # 整行注释
text = re.sub(r',(\s*[}\]])', r'\1', text)        # JSON5 尾随逗号
data = json.loads(text)
app = data.setdefault('app', {})
app['signingConfigs'] = []                        # 无签名：hvigor 跳过 SignHap
for product in app.get('products', []):
    product.pop('signingConfig', None)
pathlib.Path('build-profile.json5').write_text(
    json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
print('  signingConfigs:', app['signingConfigs'])
print('  products:', [p.get('name') for p in app.get('products', [])])
PY
}

install_deps
init_submodules
install_sdk
case "${1:-}" in
  --profile) write_unsigned_profile ;;
  --build)   write_unsigned_profile
             log "开始构建（耗时较长，含交叉编译）"
             ./build.sh hap-unsigned arm64
             ls -lh entry/build/default/outputs/default/*.hap ;;
  *)         log "环境就绪。下一步：bash scripts/local-build-setup.sh --build" ;;
esac
