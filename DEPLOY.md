# 部署运维手册

本手册针对本仓库的 Docker 部署包。业务功能与模型说明请看
[上游 README](https://github.com/wy51ai/weduboard#readme)。

## 目录结构

```
weduboard-docker/
├── Dockerfile           # 多阶段构建：npm ci + build → 精简运行镜像
├── prepare.sh           # 在宿主机把上游源码拉到 ./src/（构建容器 DNS 不通）
├── docker-compose.yml   # 容器编排（构建用 host 网络）
├── .dockerignore        # 构建上下文排除项
├── .env.example         # 环境变量模板（复制为 .env）
├── .gitignore
├── README.md            # 仓库说明
├── DOCKER-CHANGES.md    # 相对上游改动了什么
├── DEPLOY.md            # 本文件
└── src/                 # 上游源码副本（prepare.sh 生成，不入库）
```

运行后生成：

```
data/                   # 数据卷（SQLite 数据库 + API Key 主密钥）
└── weduboard.sqlite
```

## 常用命令

```bash
docker compose up -d                 # 启动（首次会自动构建）
docker compose logs -f weduboard     # 跟踪日志
docker compose ps                    # 查看状态与健康检查
docker compose restart weduboard     # 重启
docker compose down                  # 停止并移除容器
docker compose build --no-cache      # 换上游版本后重新构建
```

### 首次部署

```bash
./prepare.sh          # 拉上游 v0.2.8 到 ./src/（宿主机执行，只需一次）
cp .env.example .env  # 填体验码
docker compose up -d
```

`prepare.sh` 必须在**宿主机**跑：不少 NAS 的构建容器 DNS 解析不到 github.com /
codeload.github.com，`npm ci` 也会随机 `EAI_AGAIN`。把拉源码放到宿主机最稳。
compose 里已给 build 配置 `network: host`，让 npm 走宿主机 DNS。

## 访问地址

- 容器内 / 本机回环：`http://127.0.0.1:8788`
- Docker 网桥：`http://172.17.0.1:8788`（以 `docker network inspect bridge` 为准）
- 局域网：用主机实际的对外 IP 与端口 `8788`

> 若本机访问自己的 LAN IP 会话超时，而访问 `127.0.0.1` 正常，那是主机侧 hairpin / 防火墙策略，
> 与本服务无关（同一台机器上其它容器发布端口也表现一致）。

## 配置模型

两种方式，任选其一。

### 方式 A（推荐）：前端「设置 → 模型路由中心」

打开页面 → 设置 → 开通 AI 识图与出题 → 选择服务商 → 填接口地址、API Key、模型名 → 测试并启用。

- API Key 在服务端用 **AES-256-GCM** 加密后存入 SQLite
- 主密钥文件 `data/weduboard.secret`（权限 0600），与数据库同目录
- 浏览器永远拿不到明文 Key，前端只显示掩码
- 支持多供应商并存、各任务槽位（识图 / 推理 / 快速 / 生图）独立路由，带 Token 用量统计

### 方式 B：环境变量直连

在 `docker-compose.yml` 里取消注释并填写：

```yaml
WEDUBOARD_AI_BASE_URL: "https://api.deepseek.com/v1"
WEDUBOARD_AI_API_KEY: "sk-..."
WEDUBOARD_AI_MODEL: "deepseek-chat"
```

改完执行 `docker compose up -d --force-recreate`（环境变量在容器创建时注入，`restart` 不会重读）。

服务端**只读** `WEDUBOARD_*` 与 `PORT` / `HOST` 变量，不会读取 `OPENAI_API_KEY` 等通用环境变量。

未配置模型时：白板书写、题卡管理、投屏、组卷、导出、演示教程均可离线使用，
AI 接口返回 `MODEL_NOT_CONFIGURED`，且不会外发任何请求。

## 体验码（访问门禁）

`WEDUBOARD_ACCESS_CODES` 是逗号分隔的体验码列表。

- **留空 = 不校验**，仅适合本机开发。上游 SECURITY.md 要求：一旦设 `HOST=0.0.0.0`
  供局域网或教室一体机访问，**必须**配置强随机体验码。
- 前端在需要时弹窗让用户输入，存进浏览器 localStorage（键 `wb:accessCode`），
  请求头 `X-Access-Code` 携带。
- 服务端用 sha256 + 常量时间比较（`timingSafeEqual`）校验，**不保存明文**，
  只留哈希前 10 位作为用量计量标识。

### 覆盖的接口范围

| 接口 | 是否需要体验码 |
|---|---|
| `/api/data/*` 板书 / 试卷 / 图片 / 题库 | ✅ |
| `/api/recognize` `/api/generate` `/api/figure` AI | ✅ |
| `/api/bank/*` 题库导入 | ✅ |
| `/api/settings` `/api/harness` 模型配置 | ✅ |
| `/api/usage` 用量统计 | ✅ |
| `/api/health` 健康检查 | ❌ |
| `/api/version/latest` 版本检查 | ❌ |

### 两个容易忽略的副作用

1. **体验码 ≈ 模型配置的管理权限**。开启体验码后，`/api/settings` 的鉴权分支从
   「仅允许 127.0.0.1 回环」放宽为「持有有效体验码即可」，所以拿到码的人能改模型路由和 API Key。
2. **配额按码计量**（`server/src/usage.ts`，进程内计数，重启清零）：
   - 每码每日 200 次模型调用（识别 1 次；出题每题 1 次 + 自检 1 次）
   - 全平台每日 2000 次调用 / 300 万 token
   - 每分钟 20 次识别/出题请求
   - 超限返回 429 `QUOTA_EXCEEDED` / `RATE_LIMITED`

另外，`local_dir` 模式的本机文件夹扫描始终只允许回环地址或桌面端令牌，
远程访问只能用「选择文件夹上传」。

## 更换体验码

```bash
vi .env                    # 改 WEDUBOARD_ACCESS_CODES，多个用逗号分隔
docker compose up -d --force-recreate  # 必须重建容器，restart 不会重读环境变量
```

## 反向代理

如果前面挂 Nginx / Caddy：

- `proxy_read_timeout` 不小于 `WEDUBOARD_JOB_TIMEOUT_MS`（默认 900000 ms = 15 分钟），
  因为一次出题任务可能包含多次模型调用与 SSE 流式输出
- 关闭 `proxy_buffering`，否则流式响应会被缓冲到任务结束才吐出
- 建议启用 HTTPS
- 不要额外加一层会吞掉 `X-Access-Code` 头的路径重写

## 数据备份

`data/weduboard.sqlite` 就是全部数据（板书、题卡、试卷、图片资源、快照、历史版本、模型配置）。
备份时连同同目录的 `weduboard.secret` 一起复制，否则备份里的 API Key 无法解密。

```bash
# 停机备份（最稳妥）
docker compose down
cp -a data/ /path/to/backup/
docker compose up -d
```

热备份需要用 `sqlite3 .backup` 或 `VACUUM INTO`，直接复制正在写入的 sqlite 文件可能得到不一致快照。

## 已知限制

- **本机 OCR 不可用**：题库图片导入的「零依赖本机 OCR」依赖 macOS 内置 Apple Vision 框架，
  Linux 上没有。需要给「板书/截屏识别（Vision）」槽位配置支持图像输入的多模态模型。
- **PDF / PNG 导出依赖浏览器**：导出在浏览器端用 html2canvas + jsPDF 完成，不受服务端影响；
  中文与 KaTeX 公式通过栅格化保证不丢字。
- **用量统计不持久化**：`server/src/usage.ts` 的计数在内存里，容器重启清零。

## 上游

- 源码：<https://github.com/wy51ai/weduboard>
- 官网：<https://weduboard.com>
