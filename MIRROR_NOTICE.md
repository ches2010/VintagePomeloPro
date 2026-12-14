# 镜像说明（非上游官方发布）

本仓库是 `ches2010` 个人维护的**源码镜像**，用于自建 CI，不是 VintagePomeloPro 的官方发布渠道。

## 来源

- 上游：<https://github.com/yifengling0/VintagePomeloPro>
- 快照提交：`70f9dd72e11a79516a179738d2e1d58b31849a1c`（2026-12-12，"Prepare Wayland dependencies before CI display stack"）
- 快照方式：上游 `main` 分支工作区导出；**不含 git 历史**，仅保留 28 个子模块的 gitlink（提交指针与上游一致）

## 许可

- 根 `LICENSE`：LGPL-2.1-or-later（保留 winehua 原声明）
- `LICENSING.md`：许可范围与分发者义务（上游原文，未修改）
- `THIRD_PARTY_NOTICES.md`、`licenses/`、`entry/src/main/ets/steam/vendor/NOTICE.md`：随源码保留

分发二进制时须按 `LICENSING.md` 第 4 节履行：随包附许可全文与声明、提供对应源码、满足 LGPL 的修改/替换/重链接要求。

## 本镜像的修改

1. 新增 `.github/workflows/build-hap.yml`：不依赖私有构建环境的轻量 HAP 构建。
2. 新增战网（Battle.net）库接入（参考 DroidDeck 的 `stores/battlenet/BattleNetStore.kt` 与
   `tools/linuxfs/overlay/usr/local/bin/droiddeck-battlenet`）：
   - `entry/src/main/ets/service/battlenet/BattleNetRules.ets`：product.db（protobuf）解析、
     system.reg 回退、产品表、路径换算
   - `entry/src/main/ets/service/battlenet/BattleNetLocalService.ets`：扫描 prefix 并生成 `AppDescriptor`
   - `entry/src/test/BattleNetRules.test.ets`：规则单测
   - `entry/src/main/ets/service/AppCatalogService.ets`：`scan()` 合并战网卡片
   启动沿用现有 `WINE_EXE` 通道：`Battle.net Launcher.exe --exec=launch <product>`。

3. 将上游两个 workflow 移至 `.github/workflows-disabled/`：
   - `build.yml`、`build-arm64-native.yml` 都依赖 `ghcr.io/panedioic/winehua-buildenv`（作者的私有镜像）与 `winehua/wine`、`winehua/box64`、`winehua/mesa-ohos` 三个私有子模块。本镜像没有这些访问权，直接运行必然失败，故默认停用。取得授权后移回 `.github/workflows/` 即可恢复。

## 未关闭的许可问题

- `entry/src/main/resources/rawfile/winehua-gm.sf2` 的内嵌信息指向 Chaos Bank V1.9 / Cyber Punk Yun / Chaos Club(1999)，`LICENSING.md` 第 5 节记录其再分发许可**未确认**。本镜像为与上游保持一致而保留该文件，分发责任由本仓库维护者承担。
- 上游 `LICENSING.md` 第 5 节其余问题（FFmpeg 修订未固定、Steam vendor 快照不完整等）同样适用于本镜像。
