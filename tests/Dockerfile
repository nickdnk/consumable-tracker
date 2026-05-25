FROM debian:bookworm-slim

ARG LLS_VERSION=3.18.2

RUN apt-get update && apt-get install -y --no-install-recommends \
        lua5.1 liblua5.1-0-dev luarocks \
        build-essential libssl-dev \
        ca-certificates curl \
    && luarocks --lua-version=5.1 install busted \
    && ARCH="$(dpkg --print-architecture)" \
    && case "$ARCH" in \
         arm64) LLS_ARCH=linux-arm64 ;; \
         amd64) LLS_ARCH=linux-x64 ;; \
         *) echo "unsupported arch: $ARCH"; exit 1 ;; \
       esac \
    && mkdir -p /opt/lua-language-server \
    && curl -fsSL "https://github.com/LuaLS/lua-language-server/releases/download/${LLS_VERSION}/lua-language-server-${LLS_VERSION}-${LLS_ARCH}.tar.gz" \
        | tar -xz -C /opt/lua-language-server \
    && ln -s /opt/lua-language-server/bin/lua-language-server /usr/local/bin/lua-language-server \
    && apt-get purge -y build-essential libssl-dev curl \
    && apt-get autoremove -y \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /work
ENTRYPOINT ["busted"]
CMD ["--pattern=_spec", "tests/spec/"]
