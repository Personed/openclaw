# Camada Vertra do fork Personed/openclaw (branch `vertra`).
#
# Sem workflow próprio: a imagem base é a oficial do OpenClaw, pinada
# numa tag estável com Chromium (`-browser`). Atualizar = bump desta
# tag (ver vertra/README.md). Nada é compilado aqui: o build do fonte
# pede 6 GB+ e o builder da Vertra trava em 4 GB.
#
# A Vertra monta o disco persistente por cima de /app em runtime, e o
# código da imagem oficial mora justamente em /app. Por isso o código
# é copiado para /opt/openclaw no build e o estado vive em
# /app/.openclaw (persistente). Sem VOLUME/HEALTHCHECK/--platform:
# a Vertra recusa essas instruções.
FROM ghcr.io/openclaw/openclaw:2026.12.21-browser

USER root
RUN mkdir -p /opt/openclaw && cp -a /app/. /opt/openclaw/ && chmod -R a+rX /opt/openclaw

# GitHub CLI: a Control UI (Settings → Profile → GitHub accounts) exige
# `gh` no host do gateway (src/gateway/github-cli-preflight.ts na main:
# resolve o executável no PATH). A imagem oficial (Debian trixie-slim)
# já traz git, curl e ca-certificates, mas não o gh. Instalamos o
# binário oficial pinado, com checksum verificado por arquitetura.
ARG GH_VERSION=2.108.0
RUN set -eu; \
    arch="$(dpkg --print-architecture)"; \
    case "$arch" in \
      amd64) sha=09e70fd99387e52be0194131aafbac111d3404970ccc0a936f77654bba5f691e ;; \
      arm64) sha=46bb1b078dc84ce817b6a14dc1eeb3e1d7c7e6c16f61a84b73ed8a2f4466df02 ;; \
      *) echo "arquitetura sem gh pinado: $arch" >&2; exit 1 ;; \
    esac; \
    curl -fsSL --connect-timeout 10 --max-time 300 \
      -o /tmp/gh.tar.gz \
      "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${arch}.tar.gz"; \
    echo "${sha}  /tmp/gh.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/gh.tar.gz -C /tmp; \
    install -m 0755 "/tmp/gh_${GH_VERSION}_linux_${arch}/bin/gh" /usr/local/bin/gh; \
    rm -rf /tmp/gh.tar.gz "/tmp/gh_${GH_VERSION}_linux_${arch}"; \
    gh --version; git --version

COPY vertra/entrypoint.sh /usr/local/bin/vertra-entrypoint.sh
RUN chmod 0755 /usr/local/bin/vertra-entrypoint.sh

ENV HOME=/home/node \
    OPENCLAW_HOME=/app \
    OPENCLAW_STATE_DIR=/app/.openclaw \
    OPENCLAW_CONFIG_DIR=/app/.openclaw \
    OPENCLAW_CONFIG_PATH=/app/.openclaw/openclaw.json \
    OPENCLAW_WORKSPACE_DIR=/app/.openclaw/workspace \
    OPENCLAW_AUTH_PROFILE_SECRET_DIR=/app/.openclaw-auth-profile-secrets \
    OPENCLAW_GATEWAY_PORT=18789 \
    GH_CONFIG_DIR=/app/.openclaw/gh \
    GIT_CONFIG_GLOBAL=/app/.openclaw/gitconfig

WORKDIR /opt/openclaw
EXPOSE 18789
ENTRYPOINT ["tini", "-s", "--", "/bin/sh", "/usr/local/bin/vertra-entrypoint.sh"]
