#!/bin/sh
# 拉取上游 WeduBoard 源码到 ./src，供 Dockerfile 构建使用。
#
# 用法：
#   ./prepare.sh              # 拉默认版本 v0.2.8
#   ./prepare.sh v0.2.9       # 拉指定 tag
#
# 之所以单独做成脚本而不是在 Dockerfile 里联网拉：很多 NAS 的构建容器
# DNS 解析不到 github.com / codeload.github.com，宿主机反而能通。
set -eu

VERSION="${1:-v0.2.8}"
REPO="https://github.com/wy51ai/weduboard.git"
DIR="$(cd "$(dirname "$0")" && pwd)/src"

if [ -d "$DIR/.git" ]; then
  echo "==> src/ 已是 git 仓库，切到 $VERSION"
  git -C "$DIR" fetch --tags --depth 1 origin
  git -C "$DIR" checkout --force "tags/$VERSION"
else
  echo "==> 克隆上游 $VERSION 到 $DIR"
  rm -rf "$DIR"
  git clone --depth 1 --branch "$VERSION" "$REPO" "$DIR"
fi

for f in package.json package-lock.json server/package.json web/package.json; do
  [ -f "$DIR/$f" ] || { echo "错误：$DIR/$f 缺失，上游结构可能变了" >&2; exit 1; }
done

echo "==> 完成：$DIR（上游 $VERSION）"
git -C "$DIR" log -1 --format='    commit %H  %ci' 2>/dev/null || true
