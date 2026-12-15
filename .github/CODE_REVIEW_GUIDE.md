# Guia de Code Review — petro-shield (Hub + 3 apps + Docs)

## Checagens obrigatórias
1. **Gates**: `node scripts/lint.mjs`, `node scripts/test.mjs`, `node scripts/build.mjs`, `node scripts/verify-dist.mjs` verdes.
2. **Iframe**: o CSP `frame-ancestors` em `netlify.toml` continua permitindo `https://matheusmendes720.github.io`; nenhum `X-Frame-Options: SAMEORIGIN` ativo.
3. **Base paths**: cada app mantém seu `base` do Vite (`/axe-guard/`, `/petroshield-finance/`, `/soc-sys/`); `dist/<app>/index.html` referencia `/<app>/assets/`.
4. **Dados**: Finance-CyberSec lê só do modelo gerado; `safeFetchJson` nunca faz `res.json()` em HTML.
5. **Mapa offline**: `public/world.geojson` presente e carregado via `BASE_URL`.

## Estilo de revisão
- Prefira comentários com o efeito visível ("em 1080×580 o KPI some") a opinião de estilo.
- Mudanças visuais pedem screenshot ou URL de preview.
- Merge por squash; um tema por PR.

## Reversão
- Netlify: `scripts/rollback.ps1 -Previous` restaura o deploy anterior sem rebuild.
- Git: `git revert <sha>` do squash; o commit do manifesto (`/deploy-manifest.json`) identifica o SHA em produção.
