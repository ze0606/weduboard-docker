# 本仓库相对上游的改动

## 上游

- 仓库：<https://github.com/wy51ai/weduboard>
- 官网：<https://weduboard.com>
- 本仓库锁定版本：`v0.2.8`（上游 commit `7cdebf2`）
- 上游许可：[AGPL-3.0](https://github.com/wy51ai/weduboard/blob/main/LICENSE) +
  [商业双许可](https://github.com/wy51ai/weduboard/blob/main/COMMERCIAL-LICENSE.md)

**本仓库不包含上游任何业务源码。** 上游源码由 `prepare.sh` 在宿主机拉到 `./src/`（不入库），
Dockerfile 只消费本地这份源码。

## 改动清单

本仓库只新增部署编排文件，业务源码零改动：

| 文件 | 说明 |
|---|---|
| `Dockerfile` | 两阶段构建：`node:24-alpine` 安装依赖并 `npm run build` → 运行阶段只保留 server 生产依赖与 `server/dist`、`web/dist` |
| `prepare.sh` | 在**宿主机**拉取上游源码到 `./src/`（构建容器 DNS 解析不到 github.com，见下） |
| `docker-compose.yml` | 容器编排：端口 `8788:8787`、数据卷 `./data:/app/data`、`HOST=0.0.0.0`、体验码与模型环境变量入口 |
| `.dockerignore` | 排除 `node_modules`、`data`、`.env`、`dist`、`.git` 等，缩小构建上下文，避免把密钥与数据库打进镜像 |
| `.env.example` | 环境变量模板（体验码等），复制为 `.env` 使用；含随机码生成命令 |
| `README.md` | 仓库说明：上游出处、用途、快速开始、换版本方法、安全须知、已知限制 |
| `DEPLOY.md` | 部署运维手册：命令、访问地址、模型配置、体验码机制与副作用、反代要求、备份、已知限制 |
| `DOCKER-CHANGES.md` | 本文件 |
| `LICENSE` | 本仓库部署文件的许可声明 |

## 关键技术决策

- **拉源码放宿主机，而不是在镜像构建阶段联网**：不少 NAS 的构建容器 DNS 解析不到
  `github.com` / `codeload.github.com`，`npm ci` 也会随机 `EAI_AGAIN`。
  `prepare.sh` 在宿主机把上游拉到 `./src/`，构建只消费本地源码；compose 里给 build 配
  `network: host`，让 npm 走宿主机 DNS。
- **基础镜像 `node:24-alpine`**：项目要求 Node ≥ 22.13，用内置 `node:sqlite`，
  没有任何原生编译依赖，Alpine 上直接跑。
- **单端口托管**：后端 Fastify 直接托管构建好的前端静态文件，前端与 `/api` 同源，
  不需要额外 Nginx，也就不会有跨域与 Cookie 问题。
- **数据持久化**：SQLite 数据库（板书 / 题卡 / 试卷 / 图片 / 设置）与 API Key 主密钥
  都落在挂载卷 `/app/data`，容器重建不丢数据。
- **密钥不进镜像**：`.env` 被 `.dockerignore` 与 `.gitignore` 双重排除，
  只在运行时经 compose 的 `environment` 注入。

## 与上游同步

上游仍在活跃更新。同步方式：

```bash
./prepare.sh v0.2.9                 # 拉指定上游版本到 ./src/
docker compose build --no-cache && docker compose up -d
```

可用版本见上游 Releases：<https://github.com/wy51ai/weduboard/releases>

## 关于上游功能

白板引擎、AI 出题、组卷、题库导入、知识图谱、模型路由中心等全部功能均由上游提供，
本仓库不做任何功能性改动。使用说明与功能列表请看
[上游 README](https://github.com/wy51ai/weduboard#readme)。
