# Fork Personed/openclaw — camada Vertra

Versão nossa do OpenClaw, mantida junto ao upstream
(`openclaw/openclaw`, MIT). Sem template da Vertra.

## Branches

- `main` — espelho do upstream. **Nunca editar.** Sync = botão
  "Sync fork" do GitHub ou merge de `upstream/main`.
- `vertra` — camada completa sobre a `main`: `Dockerfile` (raiz),
  `.dockerignore` (contexto de build mínimo) e `vertra/`
  (entrypoint + este README). Nenhum outro arquivo do upstream é
  alterado.
- `vertra-deploy` — cópia enxuta gerada para a Vertra, contendo só
  esses 4 arquivos. Existe porque a Vertra recusa o build antes de
  começar quando o repositório passa de 100 MB de contexto, mesmo
  com `.dockerignore`: ela conta o fork inteiro. É esta branch que a
  imagem personalizada da Vertra acompanha.

## Imagem: oficial pinada, sem workflow

Não há build nosso no GitHub Actions (o conector não tem permissão
para `.github/workflows/*`). O `Dockerfile` da `vertra` parte da
imagem oficial pinada numa tag estável com Chromium:

```
FROM ghcr.io/openclaw/openclaw:2026.12.21-browser
```

Nada é compilado na Vertra: o build do fonte pede 6 GB+ de RAM e o
builder da Vertra trava em 4 GB. Nossa camada (entrypoint, estado,
token por variável, onboarding headless) continua nossa, neste fork.

Detalhe de runtime: a Vertra monta o disco persistente por cima de
`/app`, onde mora o código da imagem oficial. O Dockerfile copia o
código para `/opt/openclaw` no build; o estado fica em
`/app/.openclaw`.

## Atualizar com o upstream

1. Sync da `main` com `openclaw/openclaw`.
2. Conferir a nova tag estável `-browser` no GHCR
   (`ghcr.io/openclaw/openclaw`) e fazer o bump da tag pinada no
   `Dockerfile` da `vertra`.
3. `git checkout vertra && git merge main` — conflito esperado só no
   `Dockerfile` (e no `.dockerignore`): manter a versão da `vertra`.
4. Regenerar a `vertra-deploy` a partir da `vertra`: copiar só
   `Dockerfile`, `.dockerignore`, `vertra/entrypoint.sh` e
   `vertra/README.md` para a árvore enxuta e dar push nela.
5. Push na `vertra-deploy`: a Vertra rebuilda a imagem e atualiza o
   app pelo auto-update.

## Runtime na Vertra

- Porta 18789 (gateway + Control UI), bind `lan` atrás do proxy.
- Estado persistente em `/app/.openclaw` (config, workspace,
  credenciais) e segredos de auth em
  `/app/.openclaw-auth-profile-secrets` — sobrevivem a rebuild;
  rollback da Vertra apaga junto.
- Variáveis do app (nunca no repo):
  - `OPENCLAW_GATEWAY_TOKEN` — token forte gerado na criação.
  - `OPENROUTER_API_KEY` — chave do OpenRouter (provedor escolhido).
  - `OPENCLAW_PUBLIC_ORIGIN` — opcional, ex.
    `https://openclaw.sp1.vertraweb.app`; libera a Control UI nessa
    origem. Sem ela, só `localhost`/`127.0.0.1` são aceitos.
- Primeiro boot roda onboarding headless
  (`onboard --non-interactive --accept-risk`, auth
  `openrouter-api-key`, segredos por referência de ambiente).
- Memória: 4096 MB (plano todo). Mínimo com navegador: 3 GB.
- Canais (Telegram/WhatsApp/Discord) entram depois, pelo painel.
