# 清智探达 V1.2 最终演示环境部署说明

本部署包将 **清智探达 V1.2** 静态原型、`assets/cif/` 晶胞文件、`structure_supplement_20261215/` 增补包及论文 PDF 原件部署到独立目录 `/opt/qingzhitanda-v12`。

默认起始端口为 **`18082`**（紧邻 `18080`），并自动避让 **`80 / 443 / 8080 / 8081 / 18080 / 18081`** 及任何已被占用的端口，绝不干扰服务器上既有的其他服务。

## 1. 推荐一键部署（公网演示直连，在 Git Bash 中执行）

> 如需随包一并上传本地 `P01.pdf`～`P10.pdf`，请先将本压缩包解压并覆盖到你本地已有 `pdfs/` 文件夹的目录（如 `qingzhitanda_v1.2_server_bundle/`），或直接运行脚本——若本地无 `pdfs/`，脚本会自动复用服务器上 `/opt/qingzhitanda-v12-dev/pdfs/` 中已有的 10 篇 PDF。

```bash
chmod +x deploy_to_server.sh
./deploy_to_server.sh root@84.32.55.10 18082 0.0.0.0
```

部署完成后直接访问终端打印的地址（默认 `http://84.32.55.10:18082/`；若 `18082` 被占用则自动顺延至 `18083` 等）。

## 2. 如需私密部署（仅本机 SSH 隧道访问）

```bash
./deploy_to_server.sh root@84.32.55.10 18082 127.0.0.1
```

随后在本地 Git Bash 建立隧道并访问 `http://127.0.0.1:18082/`：

```bash
ssh -N -L 18082:127.0.0.1:18082 root@84.32.55.10
```

## 3. 运维与完整性核验保障

- **版本统一**：`index.html`、`HANDOFF_API_CONTRACT.md`、`README_DEPLOY.md` 中所有版本号已统一为 `V1.2`。
- **资产与原文全量同步**：自动上传 `assets/cif/`（`UIO-66.cif`、`ZIF-7.cif`、`ZIF-9.cif`）、`pdfs/P01.pdf`～`P10.pdf`、`structure_supplement_20261215/` 及 `HANDOFF_API_CONTRACT.md`。
- **精准进程管理**：通过 `/opt/qingzhitanda-v12/.server.pid` 仅停止本目录旧进程，绝不误杀其他端口服务。
- **自动自检输出**：部署结束自动校验 `index.html` 版本、`assets/cif/*.cif`、`pdfs/P01.pdf`～`P10.pdf` 的数量与 HTTP 200 状态。
