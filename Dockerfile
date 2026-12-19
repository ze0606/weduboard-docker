# WeduBoard Docker 镜像（Web 版）
#
# 上游源码仓库：https://github.com/wy51ai/weduboard
# 本仓库不内嵌上游代码：构建前先把上游源码放到 ./src/（执行 ./prepare.sh），
# 本 Dockerfile 只负责把 ./src 构建成镜像。
#
# 为什么不在镜像构建阶段联网拉源码：构建容器的 DNS 解析不到
# codeload.github.com / github.com（很多 NAS 的容器 DNS 被污染或无外网出口），
# 把拉源码这一步交给宿主机更可靠。

FROM node:24-alpine AS build
WORKDIR /app

COPY src/package.json src/package-lock.json ./
COPY src/server/package.json server/package.json
COPY src/web/package.json web/package.json
RUN npm ci --no-audit --no-fund

COPY src/ ./
RUN npm run build

FROM node:24-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=8787 \
    WEDUBOARD_WEB_DIST=/app/web/dist \
    WEDUBOARD_DB_PATH=/app/data/weduboard.sqlite \
    LOG_LEVEL=info

COPY src/package.json src/package-lock.json ./
COPY src/server/package.json server/package.json
COPY src/web/package.json web/package.json
RUN npm ci --omit=dev --no-audit --no-fund -w server && npm cache clean --force

COPY --from=build /app/server/dist server/dist
COPY --from=build /app/web/dist web/dist

RUN mkdir -p /app/data
VOLUME ["/app/data"]
EXPOSE 8787

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||8787)+'/api/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "server/dist/index.js"]
