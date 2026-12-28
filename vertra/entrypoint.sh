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

# Login do GitHub CLI persistente: HOME=/home/node é efêmero, então
# GH_CONFIG_DIR e GIT_CONFIG_GLOBAL (definidos no Dockerfile) apontam
# para /app/.openclaw. Sem isso, o `gh auth login` feito pela Control
# UI sumiria no restart. Para exec de agente com conta gerenciada, o
# próprio OpenClaw sobrescreve GH_CONFIG_DIR por processo
# (docs/gateway/config-tools/github-identity.md); o login nativo do
# host usa este diretório.
export GH_CONFIG_DIR="${GH_CONFIG_DIR:-/app/.openclaw/gh}"
export GIT_CONFIG_GLOBAL="${GIT_CONFIG_GLOBAL:-/app/.openclaw/gitconfig}"
mkdir -p "$GH_CONFIG_DIR"
chmod 700 "$GH_CONFIG_DIR" 2>/dev/null || true
touch "$GIT_CONFIG_GLOBAL" 2>/dev/null || true
chmod 600 "$GIT_CONFIG_GLOBAL" 2>/dev/null || true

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

# Proxy da Vertra: sem gateway.trustedProxies, toda requisição com
# headers X-Forwarded-* é recusada com proxy_attribution_required
# (docs/gateway/trusted-proxy-auth.md da main: string[] de IPs/CIDRs).
# O IP interno do proxy da Vertra é privado e desconhecido, então
# confiamos só nas faixas privadas/loopback/CGNAT/ULA — nunca
# 0.0.0.0/0. O container só é alcançável pelo proxy da Vertra e a
# autenticação continua sendo o token do gateway.
node "$BIN" config set gateway.trustedProxies \
  '["127.0.0.1","::1","10.0.0.0/8","172.16.0.0/12","192.168.0.0/16","100.64.0.0/10","fc00::/7"]' \
  --strict-json || true

# Pareamento de dispositivo: navegador novo precisa de aprovação uma
# vez (docs/web/control-ui/connect-and-pair.md), e não há shell no
# container da Vertra para rodar `devices approve` na mão. Nesta
# implantação single-user, aprovamos pendentes operator em loop: o
# token do gateway já foi exigido antes do pedido de pareamento, então
# quem chega aqui já tem o segredo. Desligue com
# OPENCLAW_AUTO_APPROVE_DEVICES=0 nas variáveis do app.
# CLI local sem --url usa o fallback de pareamento loopback no host
# do gateway (docs/cli/devices.md).
case "${OPENCLAW_AUTO_APPROVE_DEVICES:-1}" in
  0|false|no|off) ;;
  *)
    (
      while true; do
        sleep 15
        ids=$(node "$BIN" devices list --json 2>/dev/null | node -e '
          let s = "";
          process.stdin.on("data", (d) => (s += d)).on("end", () => {
            try {
              const j = JSON.parse(s);
              const pending = j.pending || j.requests || j.pendingRequests || [];
              for (const p of pending) {
                const id = p.requestId || p.id;
                if (id && (!p.role || p.role === "operator")) console.log(id);
              }
            } catch {}
          });
        ' 2>/dev/null) || ids=""
        for id in $ids; do
          echo "auto-aprovando pareamento de dispositivo: $id"
          node "$BIN" devices approve "$id" || true
        done
      done
    ) &
    ;;
esac

exec node "$BIN" gateway --bind lan --port 18789
