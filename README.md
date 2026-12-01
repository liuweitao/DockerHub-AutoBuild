# 自用 Docker 镜像构建仓库

这个仓库包含了我个人使用的 Docker 镜像的自动构建配置。所有的构建过程都是开源的，并且由 GitHub Actions 自动完成，确保了构建的安全性和透明度。这个项目旨在提供一系列易于使用、自动更新的 Docker 镜像，适用于各种自托管服务。

## 支持的镜像

- [PHPCMS PHP](./php/phpcms): 保留旧部署标签的 PHP 7.4 安全回补镜像
- [Nextcloud](./nextcloud): 私有云存储解决方案
- [CoreDNS](./coredns): 灵活可扩展的 DNS 服务器
- [FRP](./frp)（服务器端和客户端）: 快速反向代理
- [Endlessh](./endlessh): SSH 蜜罐
- [Realm](./realm): 轻量级代理服务器
- [Caddy-CF](./caddy/variants/cf)（带有 Cloudflare DNS 插件的 Caddy）: 现代化 Web 服务器
- [Caddy-WebDAV](./caddy/variants/webdav)（带有 Cloudflare DNS 和 WebDAV 模块的 Caddy）: 支持 WebDAV 的现代化 Web 服务器
- [Caddy-Naïve](./caddy/variants/naive)（带有 NaïveProxy `forward_proxy` 模块的 Caddy）: NaïveProxy 服务端
- [Laravel](./laravel): PHP 框架开发环境
  - [Nginx](./laravel/nginx): 针对 Laravel 优化的 Nginx 服务器
  - [PHP 7.4](./laravel/php7.4): Laravel PHP 7.4 运行环境
  - [PHP 8](./laravel/php8): Laravel PHP 8 运行环境
- [Paperless-ngx](./paperless-ngx): 支持中文 OCR 的文档管理系统
- [ADB](./adb): Android Debug Bridge 工具集

## 特性

- 每日自动检查软件的新版本
- 多架构构建（支持 amd64 和 arm64）
- 自动将新镜像推送到 Docker Hub
- 为每个软件进行版本跟踪

## 自动更新策略

全部 14 个镜像工作流每天错峰运行，计划时间为北京时间 08:07–09:19。
GitHub 的定时调度可能延迟；每日检查不能保证在官方发布后立即完成构建。
构建文件、公共脚本或工作流变更会触发构建，所有镜像工作流也支持手动强制重建。只有默认分支可以发布镜像和写回发布状态。其他分支的手动运行可以构建和验证镜像。
文档和部署示例变更会触发独立的配置检查。

各入口工作流调用 `build-images.yml`，由 `scripts/resolve-upstream.py` 统一解析上游：

- PHP 8、Nextcloud、Caddy、Nginx 先解析官方稳定版别名，再分页查找相同摘要的版本标签；Caddy 也允许总 manifest 因架构集合不同而变化，但须确认 amd64、arm64、arm/v7 三个构建架构的摘要全部一致，并锁定版本标签自身的 manifest 摘要。自动任务拒绝低于已发布记录的版本。
- CoreDNS、FRP、Realm、NaiveProxy 跟踪官方稳定 Release 和各架构附件 SHA256，下载时校验摘要。
- Xray 锁定官方稳定 Release 的源码提交，按该版本 `go.mod` 选择并锁定 Go 构建镜像，在宿主架构交叉编译 amd64、arm64、ARMv7；GeoIP/GeoSite 使用上游同源的 XTLS/Xray-rules-dat，锁定提交并校验 SHA256。源码、编译器和规则数据变化都会触发重建。
- Paperless-ngx 同时跟踪 Release 和 GHCR 镜像摘要；Caddy 同时跟踪插件提交及构建器、运行时镜像摘要；Endlessh 跟踪源码提交。
- 所有基础镜像按解析到的 manifest 摘要锁定，并在构建时拉取、禁用旧层缓存。版本、附件或基础镜像摘要变化会触发重新构建。
- ADB、PHP 8、Nextcloud 和两个 PHP 7.4 镜像每天完整重建，以刷新其安装的发行版软件包或扩展。ADB 使用 Alpine 的 `android-tools` 软件包，更新速度取决于 Alpine 仓库。
- 发布状态同时记录相关源码的指纹，覆盖 Dockerfile、镜像使用的源码、公共脚本、测试、相关工作流和共享 PHP 回补文件。仅修改源码后的构建若失败，下次定时任务仍会重试。版本记录、说明文档和部署示例不会改变源码指纹。
- PHP 8 和 Nextcloud 保留 PHP 8.2–8.5 各分支的安全版本下限，并允许后续稳定 PHP 8.x 分支。RC、beta、dev 版本和 PHP 9 等其他主版本不自动准入；扩展和运行时检查仍须通过。

PHP、Nginx、CoreDNS、FRP、Caddy-WebDAV 和 Xray 镜像在发布前执行运行时检查。多架构候选镜像通过全部目标架构的检查后，直接按同一个摘要发布。Xray 检查版本输出及使用 GeoIP/GeoSite 的配置加载。只有目标下全部镜像发布成功，才会记录
`.build-state/<目标>.json` 和兼容的根目录版本文件；其他工作流同时提交时自动 rebase 并重试推送。
失败的任务不会提前标记上游已更新，下次定时任务仍会重试。

Xray、NaiveProxy 手动运行时可以指定历史版本；指定版本仅发布对应版本标签，
不会覆盖 `latest` 或最新版本记录。留空则跟进最新稳定版。

PHP 7.4 已结束官方常规支持；Laravel PHP 7.4 和 PHPCMS 保留 7.4.33 及仓库内安全回补，
每日重建不代表它们能获得新的官方 PHP 7.4 安全支持。

## 项目结构

每类镜像都提供以下构建或使用文件；Caddy 的多个变体共用一个 Dockerfile 和自动构建流程：
- `Dockerfile`: 用于构建 Docker 镜像
- `compose.yaml`: Docker Compose 配置文件
- `README.md`: 项目说明文件
- 配置文件示例（如适用）

## 使用方法

1. 克隆此仓库
2. 进入所需项目的目录
3. 按照项目 README.md 中的说明进行配置
4. 使用 `docker compose up -d` 启动服务

注意：在使用任何镜像之前，请务必仔细阅读相应项目目录下的 README.md 文件，了解具体的配置和使用方法。

## 镜像列表

要使用这些镜像，您可以从 Docker Hub 拉取：

```
docker pull liuweitao/php:7.4.30-phpcms
docker pull liuweitao/nextcloud:latest
docker pull liuweitao/coredns:latest
docker pull liuweitao/frps:latest
docker pull liuweitao/frpc:latest
docker pull liuweitao/endlessh:latest
docker pull liuweitao/realm:latest
docker pull liuweitao/caddy-cf:latest
docker pull liuweitao/caddy-webdav:latest
docker pull liuweitao/caddy-naive:latest
docker pull liuweitao/laravel-nginx:latest
docker pull liuweitao/laravel-php:7.4
docker pull liuweitao/laravel-php:8
docker pull liuweitao/paperless-ngx:latest
docker pull liuweitao/adb:latest
```

## 安全性

所有的构建过程都在 GitHub Actions 中进行，您可以在工作流程文件中查看具体的构建步骤。这确保了构建过程的透明度和安全性。

## 常见问题

如果您在使用过程中遇到任何问题，请先检查以下几点：

1. 确保您使用的是最新版本的镜像
2. 检查您的配置文件是否正确
3. 查看容器的日志以获取更多信息

如果问题仍然存在，请在 Issues 中提出。

## 贡献和需求

这是一个个人使用的项目，但如果您发现任何问题或有改进建议，欢迎提出 Issue 或 Pull Request。

虽然我平时比较忙，但我会尽量抽出时间来满足那些提出需求的人。如果您有任何特殊需求或建议，请随时在 Issues 中提出。我会在有空的时候尽力满足这些需求。

## 许可证

本项目采用 MIT 许可证 - 详情请见 [LICENSE](LICENSE) 文件。

## 致谢

感谢以下开源项目，没有它们就没有这个仓库的存在：

- [Docker](https://www.docker.com/)
- [GitHub Actions](https://github.com/features/actions)
- [Nextcloud](https://nextcloud.com/)
- [CoreDNS](https://coredns.io/)
- [FRP](https://github.com/fatedier/frp)
- [Endlessh](https://github.com/skeeto/endlessh)
- [Realm](https://github.com/zhboner/realm)
- [Caddy](https://caddyserver.com/)
- [Laravel](https://laravel.com/)
- [Nginx](https://nginx.org/)
- [PHP](https://www.php.net/)
- [Paperless-ngx](https://docs.paperless-ngx.com/)
