# Caddy-WebDAV Docker 镜像

这是一个包含 Cloudflare DNS 插件和 WebDAV 模块的 Caddy 服务器 Docker 镜像。为兼容已有部署，`latest` 会继续包含这两个模块。

只使用 WebDAV 时，无需设置 Cloudflare API token，也不要在 Caddyfile 中配置 `dns cloudflare`。

## 快速开始

将 Caddyfile 中的 `yourdomain.com` 改为你的域名。运行 `docker run --rm -it --entrypoint caddy liuweitao/caddy-webdav:latest hash-password` 生成密码哈希，并在 Compose 同目录的 `.env` 中设置 `WEBDAV_USERNAME` 和 `WEBDAV_PASSWORD_HASH`。用单引号包住哈希值以保留其中的 `$`。

```bash
docker run -d --network host \
  -e WEBDAV_USERNAME -e WEBDAV_PASSWORD_HASH -e CLOUDFLARE_API_TOKEN \
  -v ./Caddyfile:/etc/caddy/Caddyfile:ro \
  -v ./data:/data \
  -v ./config:/config \
  -v ./webdav_data:/srv/webdav \
  liuweitao/caddy-webdav:latest
```

## Docker Compose

```yaml
services:
  caddy:
    image: liuweitao/caddy-webdav:latest
    network_mode: host
    volumes:
      - ./Caddyfile:/etc/caddy/Caddyfile:ro
      - ./data:/data
      - ./config:/config
      - ./webdav_data:/srv/webdav
    environment:
      CLOUDFLARE_API_TOKEN: ${CLOUDFLARE_API_TOKEN:-}
      WEBDAV_USERNAME: ${WEBDAV_USERNAME:?Set WEBDAV_USERNAME}
      WEBDAV_PASSWORD_HASH: ${WEBDAV_PASSWORD_HASH:?Set WEBDAV_PASSWORD_HASH}
    restart: unless-stopped
```

使用 `docker run` 时，先在当前 Shell 中导出变量，再通过 `-e WEBDAV_USERNAME -e WEBDAV_PASSWORD_HASH` 传入。若使用 Cloudflare DNS，也传入 `-e CLOUDFLARE_API_TOKEN`。

## 注意事项

- 使用 WebDAV 前应启用 HTTPS 和身份验证。
- 定期备份 Caddy 数据、配置和 WebDAV 数据。
- 确保 `./webdav_data` 目录存在，并且容器用户有适当的访问权限。

## 源码

此镜像是 [DockerHub-AutoBuild](https://github.com/liuweitao/DockerHub-AutoBuild/) 项目的一部分。
