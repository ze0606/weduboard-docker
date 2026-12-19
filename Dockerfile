# syntax=docker/dockerfile:1

# WeduBoard Docker 镜像（Web 版）
#
# 上游源码仓库：https://github.com/wy51ai/weduboard
# 本 Dockerfile 在构建阶段从上游拉取源码（默认 v0.2.8），因此本仓库不需要内嵌上游代码。
# 想改成构建本地源码：把下面 FROM alpine/git 的 RUN 换成 COPY . /src，
# 并删掉 /app/package.json 等覆盖步骤即可。

ARG WEDUBOARD_VERSION=v0.2.8
ARG WEDUBOARD_REPO=https://github.com/wy51ai/weduboard.git

# ---- 阶段 0：拉取上游源码 ----
FROM alpine/git:2.45.2 AS source
ARG WEDUBOARD_VERSION
ARG WEDUBOARD_REPO
RUN git clone --depth 1 --branch "${WEDUBOARD_VERSION}" "${WEDUBOARD_REPO}" /src \
 && cd /src \
 && test -f package.json \
 && test -f server/package.json \
 && test -f web/package.json

# ---- 阶段 1：构建 ----
FROM node:24-alpine AS build
WORKDIR /app
COPY --from=source /src/package.json /src/package-lock.json ./
COPY --from=source /src/server/package.json server/package.json
COPY --from=source /src/web/package.json web/package.json
RUN npm ci --no-audit --no-fund

COPY --from=source /src/ ./
RUN npm run build

# ---- 阶段 2：运行 ----
FROM node:24-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=8787 \
    WEDUBOARD_WEB_DIST=/app/web/dist \
    WEDUBOARD_DB_PATH=/app/data/weduboard.sqlite \
    LOG_LEVEL=info

COPY --from=build /app/package.json /app/package-lock.json ./
COPY --from=build /app/server/package.json server/package.json
COPY --from=build /app/web/package.json web/package.json
RUN npm ci --omit=dev --no-audit --no-fund -w server && npm cache clean --force

COPY --from=build /app/server/dist server/dist
COPY --from=build /app/web/dist web/dist

RUN mkdir -p /app/data
VOLUME ["/app/data"]
EXPOSE 8787

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:'+(process.env.PORT||8787)+'/api/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

CMD ["node", "server/dist/index.js"]
