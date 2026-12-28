# Camada Vertra do fork Personed/openclaw (branch `vertra`).
# A imagem real é buildada no GitHub Actions a partir da branch `main`
# (upstream puro, Dockerfile oficial com OPENCLAW_INSTALL_BROWSER=1) e
# publicada em ghcr.io/personed/openclaw. Aqui só adaptamos o runtime
# para a Vertra: estado persistente em /app/.openclaw e gateway na 18789.
# O builder da Vertra tem 4 GB; o build do fonte pede 6 GB+, por isso
# nada é compilado neste Dockerfile.
FROM ghcr.io/personed/openclaw:vertra

ENV OPENCLAW_STATE_DIR=/app/.openclaw \
    OPENCLAW_CONFIG_PATH=/app/.openclaw/openclaw.json \
    OPENCLAW_GATEWAY_PORT=18789

COPY vertra/entrypoint.sh /usr/local/bin/vertra-entrypoint.sh

EXPOSE 18789
ENTRYPOINT ["/bin/sh", "/usr/local/bin/vertra-entrypoint.sh"]
