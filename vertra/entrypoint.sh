#!/bin/sh
# Entrypoint da camada Vertra. Sem segredos aqui: token do gateway e
# chave do OpenRouter vêm das variáveis do app na Vertra
# (OPENCLAW_GATEWAY_TOKEN, OPENROUTER_API_KEY).
# Flags conferidas em docs/install/docker.md e docs/cli/onboard.md
# da branch main do fork.
set -eu

BIN=/opt/openclaw/dist/index.js

if [ -z "${OPENCLAW_GATEWAY_TOKEN:-}" ]; then
  echo "OPENCLAW_GATEWAY_TOKEN não definido nas variáveis do app" >&2
  exit 1
fi
if [ -z "${OPENROUTER_API_KEY:-}" ]; then
  echo "OPENROUTER_API_KEY não definido nas variáveis do app" >&2
  exit 1
fi

# Estado persistente em /app (disco da Vertra). O runtime não é root;
# se /app não for gravável, falha cedo com mensagem clara em vez de
# crash-loop críptico do gateway.
mkdir -p /app/.openclaw/workspace /app/.openclaw-auth-profile-secrets || {
  echo "sem permissão de escrita em /app (disco persistente)" >&2
  exit 1
}
chmod 700 /app/.openclaw /app/.openclaw-auth-profile-secrets 2>/dev/null || true

# Onboarding headless só na primeira vez (config ainda não existe).
# --secret-input-mode ref: a config guarda referência às variáveis de
# ambiente, nunca a chave/token em texto puro.
if [ ! -f /app/.openclaw/openclaw.json ]; then
  echo "primeiro boot: onboarding headless (OpenRouter)"
  node "$BIN" onboard --non-interactive --accept-risk --skip-health \
    --mode local \
    --auth-choice openrouter-api-key \
    --secret-input-mode ref \
    --gateway-port 18789 --gateway-bind lan \
    --gateway-auth token \
    --gateway-token-ref-env OPENCLAW_GATEWAY_TOKEN \
    --workspace /app/.openclaw/workspace \
    --skip-channels --skip-skills \
    --no-install-daemon
fi

# Origem pública (Control UI atrás do proxy da Vertra). Opcional:
# defina OPENCLAW_PUBLIC_ORIGIN=https://<app>.sp1.vertraweb.app nas
# variáveis do app; sem isso só localhost/127.0.0.1 são aceitos.
if [ -n "${OPENCLAW_PUBLIC_ORIGIN:-}" ]; then
  node "$BIN" config set gateway.publicOrigin "$OPENCLAW_PUBLIC_ORIGIN" || true
  node "$BIN" config set gateway.controlUi.allowedOrigins \
    "[\"$OPENCLAW_PUBLIC_ORIGIN\",\"http://localhost:18789\",\"http://127.0.0.1:18789\"]" \
    --strict-json || true
fi

exec node "$BIN" gateway --bind lan --port 18789
