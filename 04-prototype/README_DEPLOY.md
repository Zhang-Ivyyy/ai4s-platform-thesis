# 清智探达 V1.0 静态演示站部署说明

## 一键部署到 `root@84.32.55.10`（自动避开端口冲突）
在本地终端进入解压目录后执行：
```bash
chmod +x deploy_to_server.sh
./deploy_to_server.sh root@84.32.55.10 18080
```
脚本会自动上传 `index.html` 到 `/opt/qingzhitanda-demo`，自动检测 `18080` 起第一个未被占用的非 80 端口，并用 `python3 -m http.server` 在后台常驻提供访问。

## 若直接上传到服务器手动启动
```bash
mkdir -p /opt/qingzhitanda-demo
# 将 index.html 放入 /opt/qingzhitanda-demo
nohup python3 -m http.server 18080 --bind 0.0.0.0 --directory /opt/qingzhitanda-demo >/var/log/qingzhitanda_demo.log 2>&1 &
```
