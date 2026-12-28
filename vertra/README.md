# Fork Personed/openclaw — camada Vertra

Versão nossa do OpenClaw, mantida junto ao upstream
(`openclaw/openclaw`, MIT). Sem template da Vertra.

## Branches

- `main` — espelho do upstream. **Nunca editar.** Sync = botão
  "Sync fork" do GitHub ou merge de `upstream/main`.
- `vertra` — só a nossa camada: `Dockerfile` (raiz), `vertra/`
  (entrypoint + este README) e `.github/workflows/vertra-image.yml`.
  Nenhum arquivo do upstream é alterado além do `Dockerfile` da raiz,
  que na branch `vertra` é o adaptador (o build real usa o Dockerfile
  oficial da `main`).

## Atualizar com o upstream

1. Sync da `main` com `openclaw/openclaw`.
2. `git checkout vertra && git merge main` — conflito esperado só no
   `Dockerfile` da raiz: manter a versão da `vertra` (adaptador).
3. Push na `vertra`: o Actions builda a imagem da `main`
   (com Chromium, `OPENCLAW_INSTALL_BROWSER=1`) e publica
   `ghcr.io/personed/openclaw:vertra`; a Vertra rebuilda o adaptador
   e atualiza o app pelo auto-update.

Por que build no Actions: o build do fonte pede 6 GB+ de RAM
(`--max-old-space-size=8192` no Dockerfile oficial) e o builder da
Vertra trava em 4 GB. O Dockerfile da `vertra` não compila nada.

## Runtime na Vertra

- Porta 18789 (gateway + Control UI).
- Estado persistente em `/app/.openclaw` (config, workspace,
  credenciais) — sobrevive a rebuild; rollback da Vertra apaga junto.
- Variáveis do app (nunca no repo):
  - `OPENCLAW_GATEWAY_TOKEN` — token forte gerado na criação.
  - Chave do provedor: `OPENAI_API_KEY`, `ANTHROPIC_API_KEY`,
    `GEMINI_API_KEY`, `OPENROUTER_API_KEY` ou endpoint compatível.
- Memória: 3 GB mínimo com navegador, 4 GB recomendado.
- Canais (Telegram/WhatsApp/Discord) entram depois, pelo painel.
