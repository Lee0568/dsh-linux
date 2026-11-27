# DeepSeek Harness 桌面版 · Linux 支持补丁

官方 DeepSeek Harness 自带 Electron 桌面壳（`apps/desktop`），但只发布 macOS 和 Windows，
打包脚本也拒绝 Linux。这个仓库只放**让它在 Linux 上跑起来所需的改动**，不含源码、不含二进制、
不含构建产物。

适用：上游 `dsh-v0.2.2-rc.5`（其他版本需自行核对冲突）。

## 包含什么

| 文件 | 作用 |
|---|---|
| `dsh-desktop-linux.patch` | 6 个文件的改动：允许 `linux-x64` 目标、窗口图标、应用标识、隐藏无效的检查更新、运行时复用判断、对应测试 |
| `switch-to-rc5.sh` | 一键：备份 → 切到 rc.5 → 打补丁 → `pnpm install` → `pnpm run build` |
| `launcher/deepseek-harness` | 启动器脚本，无终端时把日志写到 `~/.local/state/deepseek-harness/launch.log` |
| `launcher/deepseek-harness.desktop` | 应用菜单项，配 `StartupWMClass=deepseek-harness` |

## 需要什么

1. Node.js ≥ 24.9 和 pnpm（仓库钉 `pnpm@11.28.5`）
2. 官方源码：`git clone https://github.com/deepseek-ai/deepseek-harness.git ~/dsh/deepseek-harness`
3. Electron 二进制：在仓库里执行 `pnpm --filter @deepseek-ai/dsh-desktop exec install-electron`
   （沙箱里 `/tmp` 很小的话，先 `export TMPDIR=/某个磁盘目录`）
4. 内置运行时：首次启动自动下载（Node 24.21 + Python 3.12 + 若干个 Python 包，约 400MB），之后复用

## 步骤

```sh
# 1. 拿到源码并切到 rc.5，同时打补丁、装依赖、构建
bash switch-to-rc5.sh          # 默认仓库路径 ~/dsh/deepseek-harness

# 2. 装启动器与菜单项
install -m755 launcher/deepseek-harness ~/.local/bin/
mkdir -p ~/.local/share/icons/hicolor/{32x32,48x48,64x64,96x96,128x128,256x256,512x512,scalable}/apps
R=~/dsh/deepseek-harness/apps/desktop/resources
for s in 32 48 64 96 128 256 512; do
  convert "$R/icon.png" -resize "${s}x${s}" ~/.local/share/icons/hicolor/${s}x${s}/apps/deepseek-harness.png
done
cp "$R/icon.svg" ~/.local/share/icons/hicolor/scalable/apps/deepseek-harness.svg
install -m644 launcher/deepseek-harness.desktop ~/.local/share/applications/
update-desktop-database ~/.local/share/applications

# 3. 启动（终端里能看到实时日志）
deepseek-harness
```

## 已知坑

- **不要用 `sudo`**：`~/.dsh`、`node_modules` 都应是当前用户所有。
- **插件用符号链接安装时依赖找不到**：`@lee0568/dsh-pentest` 这类插件若以 `link:` 装进 profile，
  Node 会从其真实路径解析依赖；请保证插件仓库自己有 `node_modules`（`js-yaml`、`zod`、
  `@deepseek-ai/schemastery`），否则它的存储后端会失败，进而拖垮 `storageDomain`，
  连带 `sessionController`、`workspaceRegistry`、目录选择器全部不可用。
- **`developerTools` 偏好关闭时会隐藏 PTC 和极简模式**，而且设置页入口也一起消失；
  在 profile 的 `cordis.patch.yml` 里把 `- id: ui-settings / config: enabled` 设回 `true`。
- **首次启动慢是正常的**：内置运行时首次解压约一分钟；之后靠 `payloadDigest` 复用，几秒启动。
- **Linux 没有原生文件夹对话框**：装了 `zenity` 会走系统对话框，没装则用应用内浏览模式。
- 更新 DSH 源码后要重新打补丁（`git apply --3way`）并重新 `pnpm run build`。

## 打包成 AppImage

上游的 `apps/desktop/scripts/package-target.ts` 只接受 mac/win 目标，而
`scripts/electron-builder-config.mjs` 里已有 `linux: { target: ['AppImage'] }`。
需要另写一个绕过白名单的打包脚本；本仓库暂不包含。
