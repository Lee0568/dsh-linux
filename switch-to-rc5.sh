#!/usr/bin/env bash
# 把 DeepSeek Harness 切换到 dsh-v0.2.2-rc.5，并恢复 Linux 桌面版补丁。
# 用法：bash ~/dsh/switch-to-rc5.sh
set -euo pipefail

REPO="${DSH_REPO:-$HOME/dsh/deepseek-harness}"
TAG="dsh-v0.2.2-rc.5"
PATCH="${DSH_DESKTOP_PATCH:-$HOME/dsh/dsh-desktop-linux.patch}"

step() { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
fail() { printf '\n\033[31m中止：%s\033[0m\n' "$*" >&2; exit 1; }

cd "$REPO" || fail "找不到仓库 $REPO"
[ -f "$PATCH" ] || fail "找不到补丁 $PATCH"
git rev-parse --verify --quiet "$TAG" >/dev/null || fail "本地没有标签 $TAG"

step "1/6 检查工作区"
others="$(git status --porcelain --untracked-files=no | grep -v '^ M apps/desktop/' || true)"
[ -z "$others" ] || { printf '%s\n' "$others" >&2; fail "apps/desktop 之外有未提交改动，先处理。"; }
if [ "$(git rev-parse --short HEAD)" = "$(git rev-parse --short "$TAG")" ]; then
  echo "已经在 $TAG，无需切换。"
  exit 0
fi

step "2/6 备份当前改动"
BACKUP="before-$(date +%Y%m%d-%H%M%S)"
git stash push -u -q -m "$BACKUP" -- apps/desktop
echo "   已备份为 stash：$BACKUP"

step "3/6 切换到 $TAG"
git checkout -q "$TAG"
git log -1 --format='   当前：%h %s'

step "4/6 打回 Linux 桌面版补丁（6 个文件）"
git apply --check "$PATCH" || fail "补丁与 $TAG 冲突；工作区停在 $TAG，用 git checkout master 可回退。"
git apply "$PATCH"
echo "   已应用 $(grep -c '^diff --git' "$PATCH") 个文件"

step "5/6 安装依赖（几分钟）"
pnpm install || fail "依赖安装失败。先修好再运行 pnpm run build；要放弃就 git checkout master && git stash pop"

step "6/6 重新构建（几分钟）"
pnpm run build || fail "构建失败。源码已切到 $TAG；回退：git checkout master && git stash pop"

printf '\n\033[32m完成：%s\033[0m\n' "$TAG"
printf '启动：点应用菜单的 DeepSeek Harness，或终端执行 deepseek-harness\n'
printf '第一次启动会重新准备内置运行时（约一分钟），之后恢复几秒\n\n'
printf '回退到主线：\n  cd %s && git checkout master && git stash pop\n' "$REPO"
