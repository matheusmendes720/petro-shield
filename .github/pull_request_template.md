## O que muda
<!-- Hub, SOC-sys, AXE-Guard, Finance-CyberSec, /docs/ ou CI/CD — 1 a 3 linhas -->

## Cluster / Issue(s)
Closes #
<!-- cluster:ux-ui | cluster:data-product | cluster:ci-cd -->

## Preview
- Netlify preview / produção: <!-- URL -->
- Screenshot ou gravação: <!-- anexar -->

## Checklist
- [ ] `node scripts/lint.mjs` (tsc nos 4 apps) passa
- [ ] `node scripts/test.mjs` (Vitest nos 4 apps) passa
- [ ] `node scripts/build.mjs` + `node scripts/verify-dist.mjs` passam
- [ ] CSP `frame-ancestors` mantém `https://matheusmendes720.github.io` (iframes do deck)
- [ ] Sem `<title>` padrão do AI Studio; sem scroll horizontal em iframe 1080×580
- [ ] Números do Finance-CyberSec vêm de `petroshieldModel.generated.ts` (sem mock)
- [ ] Rollback conhecido (`scripts/rollback.ps1 -Previous`)
