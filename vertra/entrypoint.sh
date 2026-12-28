#!/bin/sh
# Entrypoint da camada Vertra. Sem segredos aqui: token do gateway e
# chave do provedor vêm das variáveis do app na Vertra.
set -eu

mkdir -p /app/.openclaw/workspace

if [ -z "${OPENCLAW_GATEWAY_TOKEN:-}" ]; then
  echo "OPENCLAW_GATEWAY_TOKEN não definido nas variáveis do app" >&2
  exit 1
fi

# Onboarding headless só na primeira vez (config ainda não existe).
# TODO: confirmar as flags contra `openclaw onboard --help` no primeiro
# boot real; se divergirem, o gateway sobe mesmo assim e o provedor é
# configurado pelo painel (Settings > Models).
# Provedor/chave vêm do ambiente: OPENAI_API_KEY, ANTHROPIC_API_KEY,
# GEMINI_API_KEY, OPENROUTER_API_KEY ou OPENAI_COMPAT_*.
if [ ! -f /app/.openclaw/openclaw.json ]; then
  echo "primeiro boot: onboarding headless"
  openclaw onboard --non-interactive --accept-risk \
    --gateway-port 18789 --gateway-bind lan \
    --gateway-auth token --gateway-token "$OPENCLAW_GATEWAY_TOKEN" \
    --skip-channels --skip-skills --skip-health || true
fi

exec openclaw gateway run --port 18789 --bind lan
