# WeduBoard Docker 部署

[![基于上游](https://img.shields.io/badge/基于上游-wy51ai%2Fweduboard-blue)](https://github.com/wy51ai/weduboard)
[![上游版本](https://img.shields.io/badge/上游版本-v0.2.8-green)](https://github.com/wy51ai/weduboard/releases/tag/v0.2.8)

**WeduBoard 的 Docker 化部署包（Web 版）。**

> ⚠️ **本仓库不是 WeduBoard 官方仓库。**
>
> WeduBoard 是一个开源的教师白板与教研工作台（写写画画就能出题），官方仓库在
> **<https://github.com/wy51ai/weduboard>**，官网 <https://weduboard.com>。
>
> 本仓库只提供 Docker 部署所需的编排文件（Dockerfile / docker-compose.yml 等），
> **业务源码全部来自上游**，由 `./prepare.sh` 在宿主机拉取上游 `v0.2.8` tag 到 `./src/`（不入库），再由 Dockerfile 构建镜像。
>
> 上游许可：[AGPL-3.0](https://github.com/wy51ai/weduboard/blob/main/LICENSE) +
> [商业双许可](https://github.com/wy51ai/weduboard/blob/main/COMMERCIAL-LICENSE.md)。
> 个人学习、教师日常非营利备课与遵守 AGPL-3.0 的开源项目可免费使用；
> **闭源商用、教培机构闭源定制、闭源 SaaS 托管或商业产品集成需向上游作者获取商业授权。**

---

## 这是什么

WeduBoard 让老师在无限白板上写例题、画图或贴入题目截图，套索一圈，AI 读懂板书并流式生成可审核的题目草稿，一键保留为题卡；并贯通课堂投屏保护、题目扩展树、AI 确定性作图、全屏组卷工作台、题库批量导入与知识图谱。

本仓库把它变成一条命令就能跑起来的 Docker 服务：

```bash
cp .env.example .env   # 填一个体验码
docker compose up -d
```

访问 `http://<主机地址>:8788` 即可使用完整 Web 版（白板、出题、组卷、题库、知识点）。

## 目录内容

| 文件 | 说明 |
|---|---|
| `Dockerfile` | 多阶段构建：`npm ci` + `npm run build` → 运行阶段只留 server 生产依赖与构建产物 |
| `prepare.sh` | 在**宿主机**把上游源码拉到 `./src/`（构建容器 DNS 解析不到 github.com，见下） |
| `docker-compose.yml` | 容器编排：端口 `8788:8787`、数据卷 `./data`、环境变量入口 |
| `.env.example` | 环境变量模板（体验码等），复制为 `.env` 使用 |
| `.dockerignore` | 排除 `node_modules` / `data` / `.env` / `src`，避免把密钥和数据库打进镜像 |
| `DOCKER-CHANGES.md` | 相对上游改动了什么的完整说明 |
| `DEPLOY.md` | 部署运维手册（命令、访问地址、模型配置、体验码机制、注意事项） |

`src/` 是上游源码的副本，**不入库**（见 `.gitignore`），由 `./prepare.sh` 生成。

## 技术要点

- **基础镜像** `node:24-alpine`。项目要求 Node ≥ 22.13，用的是内置 `node:sqlite`，**没有任何原生编译依赖**，Alpine 上直接跑。
- **单端口托管**：后端 Fastify 直接托管构建好的前端静态文件，前端与 `/api` 同源，不需要额外部署 Nginx。
- **数据持久化**：SQLite 数据库（板书 / 题卡 / 试卷 / 图片 / 设置）与 API Key 主密钥都落在挂载卷 `./data`，容器重建不丢数据。
- **密钥不进镜像**：`.env` 被 `.dockerignore` 与 `.gitignore` 双重排除，只在运行时经 compose 的 `environment` 注入。

## 快速开始

```bash
git clone <本仓库地址>
cd weduboard-docker
cp .env.example .env
# 编辑 .env，填一个随机体验码

./prepare.sh          # 拉上游源码到 ./src/（v0.2.8），只需执行一次
docker compose up -d --build
docker compose logs -f weduboard
```

健康检查通过后打开 `http://<主机地址>:8788`。

> **为什么需要 `prepare.sh`**：不少 NAS 的 Docker 构建容器 DNS 解析不到
> `github.com` / `codeload.github.com`，`npm ci` 也会随机 `EAI_AGAIN`。
> 所以把「拉上游源码」放到宿主机（宿主机 DNS 通常正常），构建阶段只消费本地源码。
> 如果你的环境容器内网络通畅，也可以把 `Dockerfile` 改回在构建阶段自行 clone。

首次进入前端会提示「尚未配置 AI 模型」，按引导填入 OpenAI 兼容服务商的接口地址、API Key 和模型名即可；
模型配置由服务端 AES-256-GCM 加密后存入 SQLite，**浏览器永远拿不到明文 Key**。

## 常用命令

```bash
docker compose up -d            # 启动
docker compose logs -f           # 日志
docker compose restart           # 重启（改 .env 后需 up -d 才会重读）
docker compose down              # 停止
docker compose build --no-cache  # 换上游版本后重新构建
```

更多细节见 [DEPLOY.md](DEPLOY.md)。

## 换上游版本

```bash
./prepare.sh v0.2.9        # 拉指定版本到 ./src/
docker compose build --no-cache && docker compose up -d
```

可用版本见上游 Releases：<https://github.com/wy51ai/weduboard/releases>。

## 安全须知

- 体验码（`WEDUBOARD_ACCESS_CODES`）**必须设置**。上游 SECURITY.md 明确要求：一旦把服务开到 `0.0.0.0` 供局域网访问，就要配强随机体验码。
- 体验码同时是**模型配置的管理权限**：开启后，持有码的人就能改模型路由和 API Key。
- **不要直接暴露到公网**。项目自带模型接口自定义 `baseUrl` 的能力（可指向本机 Ollama / LM Studio 等），未加网关鉴权与网络隔离时不应让不可信公网用户访问。
- 建议在前面套一层反向代理并启用 HTTPS，`proxy_read_timeout` 不小于 900 秒（`WEDUBOARD_JOB_TIMEOUT_MS` 默认值），并关闭 `proxy_buffering`。

## 已知限制

- 题库图片导入的「零依赖本机 OCR」依赖 macOS 内置 Apple Vision 框架；**Linux 上没有**，需要为「板书/截屏识别（Vision）」槽位配置支持图像输入的多模态模型。
- 桌面端（Electrobun 打包）不在本仓库范围内，本仓库只做 Web 版。

## 上游

- 源码：<https://github.com/wy51ai/weduboard>
- 官网：<https://weduboard.com>
- 问题反馈与商业授权：上游 README 里的联系方式
