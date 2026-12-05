# 清智探达 V1.0 静态演示站部署说明

## 一键部署到远端服务器（自动避开端口冲突）
在本地终端进入 `04-prototype` 目录后执行（将 `<你的服务器IP>` 替换为实际地址）：
```bash
chmod +x deploy_to_server.sh
./deploy_to_server.sh root@<你的服务器IP> 18080