# 本机 Linux 构建（未签名 HAP）

目标：在你自己的 Linux 机器上编出 `entry-default-unsigned.hap`，包含本仓库已加入的
战网（Battle.net）库接入。

## 前置条件

| 项 | 要求 |
|---|---|
| 系统 | Ubuntu 22.04 / 24.04（脚本走 apt；其它发行版按下面清单手动装） |
| 磁盘 | ≥ 60 GB（SDK 2.8 GB + 子模块与构建产物） |
| 内存 | ≥ 8 GB |
| 时间 | 首次完整构建 2–6 小时（含 Wine/box64/FEX 交叉编译） |
| 网络 | 能访问 GitHub 与华为 CDN（SDK 下载） |

子模块 `winehua/wine`、`winehua/box64`、`winehua/mesa-ohos` **都是公开仓库**，
不需要 PAT，也不需要 SSH key。

## 一键准备

```bash
git clone https://github.com/ches2010/VintagePomeloPro.git
cd VintagePomeloPro

# 只装环境与 SDK（不构建）
bash scripts/local-build-setup.sh

# 生成无签名 profile 并直接构建
bash scripts/local-build-setup.sh --build
```

脚本做四件事：装系统依赖 → 初始化子模块 → 下载并安装 HarmonyOS command-line tools
（复用仓库自带的 `scripts/prepare_ci_harmony_sdk.py`，带 sha256 校验）→ 生成无签名
`build-profile.json5`。

## 手动步骤（等价）

```bash
# 1. 依赖
sudo apt-get update && sudo apt-get install -y \
  build-essential cmake ninja-build meson pkg-config git curl unzip zip file \
  autoconf automake libtool bison flex gettext gettext-tools xz-utils \
  python3 python3-pip default-jdk glslang-tools spirv-tools \
  gcc-aarch64-linux-gnu g++-aarch64-linux-gnu \
  gcc-mingw-w64-x86-64 g++-mingw-w64-x86-64 \
  gcc-mingw-w64-i686 g++-mingw-w64-i686 mingw-w64-tools

# 2. 子模块（SSH 地址改写成 HTTPS）
git config --global url."https://github.com/".insteadOf "git@github.com:"
git submodule sync --recursive && git submodule update --init --recursive --depth 1

# 3. SDK
mkdir -p .temp/ci-sdk
python3 scripts/prepare_ci_harmony_sdk.py download \
  --archive .temp/ci-sdk/commandline-tools-linux-x64-26.0.1.450.zip
python3 scripts/prepare_ci_harmony_sdk.py install \
  --archive .temp/ci-sdk/commandline-tools-linux-x64-26.0.1.450.zip \
  --destination .temp/harmony

TOOLS=.temp/harmony/command-line-tools
export DEVECO_SDK_HOME="$PWD/$TOOLS/sdk"
export OHOS_SDK="$PWD/$TOOLS/sdk/default/openharmony"
export PATH="$PWD/$TOOLS/bin:$PATH"

# 4. 无签名 profile（脚本里已有同样的 python 片段）
# 5. 构建
./build.sh hap-unsigned arm64
```

## 产物

```
entry/build/default/outputs/default/entry-default-unsigned.hap
```

未签名，安装前需自行签名（DevEco 或 `sign.py`）。签名材料不要提交进仓库。

## 战网库

代码在：

- `entry/src/main/ets/service/battlenet/BattleNetRules.ets`
- `entry/src/main/ets/service/battlenet/BattleNetLocalService.ets`
- `entry/src/main/ets/service/AppCatalogService.ets`（`scan()` 合并战网卡片）

构建出的 HAP 装上后，只要 Wine prefix 里装过战网客户端（存在
`ProgramData/Battle.net/Agent/product.db`），库页就会出现 `Battle.net` 与已安装的游戏，
点击通过 `Battle.net Launcher.exe --exec=launch <product>` 启动。

## 常见问题

| 现象 | 处理 |
|---|---|
| SDK 下载失败 | 华为 CDN 对地区/网络敏感，重试；或手动下载后放进 `.temp/ci-sdk/` |
| `i686-w64-mingw32-widl` 缺失 | 装 `mingw-w64-tools`；部分发行版包名不同 |
| `hvigorw` 找不到 | 确认 `DEVECO_SDK_HOME` 与 `PATH` 已按上面 export |
| 构建中途失败 | 看 `build/` 下日志；`./build.sh deps` 可单独先跑依赖交叉编译 |
| 只改了 ArkTS | 不必全量：`./build.sh pad-hap arm64` 跳过 Wine 重编译 |

## 许可

本工程 LGPL-2.1-or-later。分发你自己编出的 HAP 时，按 `LICENSING.md` 第 4 节随包附
许可全文与声明，并提供对应源码。
