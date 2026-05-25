FROM debian:bookworm-slim

ARG LLS_VERSION=3.18.2
ARG STYLUA_VERSION=2.5.2

RUN apt-get update && apt-get install -y --no-install-recommends \
        lua5.1 liblua5.1-0-dev luarocks \
        build-essential libssl-dev \
        ca-certificates curl unzip zip rsync \
    && luarocks --lua-version=5.1 install busted \
    && ARCH="$(dpkg --print-architecture)" \
    && case "$ARCH" in \
         arm64) LLS_ARCH=linux-arm64; STYLUA_ARCH=linux-aarch64 ;; \
         amd64) LLS_ARCH=linux-x64;   STYLUA_ARCH=linux-x86_64 ;; \
         *) echo "unsupported arch: $ARCH"; exit 1 ;; \
       esac \
    && mkdir -p /opt/lua-language-server \
    && curl -fsSL "https://github.com/LuaLS/lua-language-server/releases/download/${LLS_VERSION}/lua-language-server-${LLS_VERSION}-${LLS_ARCH}.tar.gz" \
        | tar -xz -C /opt/lua-language-server \
    && ln -s /opt/lua-language-server/bin/lua-language-server /usr/local/bin/lua-language-server \
    && curl -fsSL -o /tmp/stylua.zip "https://github.com/JohnnyMorganz/StyLua/releases/download/v${STYLUA_VERSION}/stylua-${STYLUA_ARCH}.zip" \
    && unzip /tmp/stylua.zip -d /usr/local/bin/ \
    && chmod +x /usr/local/bin/stylua \
    && rm /tmp/stylua.zip \
    && rm -rf /var/lib/apt/lists/*

COPY tests/package.sh /usr/local/bin/package
COPY tests/dev /usr/local/bin/dev
RUN sed -i 's/\r$//' /usr/local/bin/package /usr/local/bin/dev \
    && chmod +x /usr/local/bin/package /usr/local/bin/dev

WORKDIR /work
ENTRYPOINT ["/usr/local/bin/dev"]
CMD ["test"]
