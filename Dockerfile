# ============================================
# Stage 1: 构建 Caddy（含自定义插件）
# ============================================
FROM --platform=$BUILDPLATFORM golang:1.27-alpine AS builder

ARG TARGETOS
ARG TARGETARCH

ENV GOPROXY=https://proxy.golang.org,direct

RUN apk update && apk add --no-cache git ca-certificates curl \
    && go install github.com/caddyserver/xcaddy/cmd/xcaddy@latest \
    && rm -rf /var/cache/apk/*

RUN CGO_ENABLED=0 GOOS=${TARGETOS:-linux} GOARCH=${TARGETARCH} \
    xcaddy build \
    --with github.com/tailscale/caddy-tailscale \
    --with github.com/zhangjiayin/caddy-geoip2 \
    --with github.com/fabriziosalmi/caddy-waf \
    --with github.com/mholt/caddy-ratelimit \
    --with github.com/ysicing/caddy2-geocn \
    --with github.com/caddy-dns/cloudflare \
    --with github.com/mholt/caddy-webdav \
    --output /src/caddy

# ============================================
# Stage 2: 运行时镜像
# ============================================
FROM alpine:3.21 AS runner

LABEL maintainer="sunqida@foxmail.com"
LABEL description="Caddy v2 with geoip2, WAF, rate-limit, Cloudflare DNS, WebDAV"

ENV TZ=Asia/Shanghai

# 【关键修复】安装 libcap 以提供 setcap/getcap 工具
RUN apk add --no-cache ca-certificates libcap && \
    addgroup -S caddy && adduser -S -G caddy caddy

COPY --from=builder /src/caddy /usr/bin/caddy
COPY geoip2 /etc/caddy/
COPY Caddyfile /etc/caddy/Caddyfile

# 【关键修复】赋予 caddy 二进制绑定特权端口的能力
RUN setcap 'cap_net_bind_service=+ep' /usr/bin/caddy && \
    caddy version && \
    chown -R caddy:caddy /etc/caddy

WORKDIR /etc/caddy
USER caddy

EXPOSE 80 443 2019

CMD ["caddy", "run", "--config", "/etc/caddy/Caddyfile"]