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

COPY vertra/entrypoint.sh /usr/local/bin/vertra-entrypoint.sh
RUN chmod 0755 /usr/local/bin/vertra-entrypoint.sh

ENV HOME=/home/node \
    OPENCLAW_HOME=/app \
    OPENCLAW_STATE_DIR=/app/.openclaw \
    OPENCLAW_CONFIG_DIR=/app/.openclaw \
    OPENCLAW_CONFIG_PATH=/app/.openclaw/openclaw.json \
    OPENCLAW_WORKSPACE_DIR=/app/.openclaw/workspace \
    OPENCLAW_AUTH_PROFILE_SECRET_DIR=/app/.openclaw-auth-profile-secrets \
    OPENCLAW_GATEWAY_PORT=18789

WORKDIR /opt/openclaw
EXPOSE 18789
ENTRYPOINT ["tini", "-s", "--", "/bin/sh", "/usr/local/bin/vertra-entrypoint.sh"]
