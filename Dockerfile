FROM nginx:1.28.3-alpine@sha256:a8b39bd9cf0f83869a2162827a0caf6137ddf759d50a171451b335cecc87d236 AS builder
RUN apk add --no-cache curl build-base linux-headers openssl-dev pcre2-dev zlib-dev patch
WORKDIR /src
RUN curl -fsSL --retry 4 https://nginx.org/download/nginx-1.28.3.tar.gz -o nginx.tgz && \
    echo "2c96a946bfb0882a21744ed429770a2123ae1828c7c48665092993ddee91a918  nginx.tgz" | sha256sum -c - && \
    mkdir nginx && tar -xzf nginx.tgz --strip-components=1 -C nginx
RUN curl -fsSL --retry 4 https://codeload.github.com/chobits/ngx_http_proxy_connect_module/tar.gz/refs/tags/v0.0.7 -o connect.tgz && \
    echo "b1502309b0afc3e24bdfb02aa8e7028014d06f3f4e3c99a4a867de81d9c0e47d  connect.tgz" | sha256sum -c - && \
    mkdir connect && tar -xzf connect.tgz --strip-components=1 -C connect
WORKDIR /src/nginx
RUN patch --batch -p1 < ../connect/patch/proxy_connect_rewrite_102101.patch && \
    ./configure --prefix=/etc/nginx --sbin-path=/usr/sbin/nginx \
      --modules-path=/usr/lib/nginx/modules --conf-path=/etc/nginx/nginx.conf \
      --pid-path=/var/run/nginx.pid --lock-path=/var/run/nginx.lock \
      --error-log-path=/var/log/nginx/error.log --http-log-path=/var/log/nginx/access.log \
      --http-client-body-temp-path=/var/cache/nginx/client_temp \
      --http-proxy-temp-path=/var/cache/nginx/proxy_temp \
      --http-fastcgi-temp-path=/var/cache/nginx/fastcgi_temp \
      --http-uwsgi-temp-path=/var/cache/nginx/uwsgi_temp \
      --http-scgi-temp-path=/var/cache/nginx/scgi_temp \
      --user=nginx --group=nginx --with-compat --with-http_ssl_module \
      --add-dynamic-module=../connect && make -j2

FROM nginx:1.28.3-alpine@sha256:a8b39bd9cf0f83869a2162827a0caf6137ddf759d50a171451b335cecc87d236
COPY --from=builder /src/nginx/objs/ngx_http_proxy_connect_module.so /usr/lib/nginx/modules/
COPY --from=builder /src/nginx/objs/nginx /usr/sbin/nginx
COPY conf/nginx.conf /etc/nginx/nginx.conf
RUN nginx -t
