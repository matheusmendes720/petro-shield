#!/usr/bin/env node
/**
 * Verifies the unified ./dist/ build tree and writes dist/deploy-manifest.json
 * so every Netlify deploy (preview or prod) is 100% trackable and auditable.
 */

import { execSync } from 'node:child_process'
import { existsSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const __filename = fileURLToPath(import.meta.url)
const __dirname = dirname(__filename)
const repoRoot = resolve(__dirname, '..')
const distDir = join(repoRoot, 'dist')

function fail(msg) {
  process.stderr.write(`✗ verify-dist failed: ${msg}\n`)
  process.exit(1)
}

function safeGit(cmd, cwd = repoRoot) {
  try {
    return execSync(cmd, { cwd, stdio: ['ignore', 'pipe', 'ignore'] })
      .toString('utf8')
      .trim()
  } catch {
    return 'unknown'
  }
}

const requiredFiles = [
  'index.html',
  'axe-guard/index.html',
  'petroshield-finance/index.html',
  'petroshield-finance/world.geojson',
  'soc-sys/index.html',
  'docs/index.html',
]

for (const rel of requiredFiles) {
  if (!existsSync(join(distDir, rel))) {
    fail(`missing dist/${rel}`)
  }
}

const geoRaw = readFileSync(join(distDir, 'petroshield-finance/world.geojson'), 'utf8')
let geo
try {
  geo = JSON.parse(geoRaw)
} catch (err) {
  fail(`invalid JSON in dist/petroshield-finance/world.geojson: ${err.message}`)
}
if (geo?.type !== 'FeatureCollection' || !Array.isArray(geo.features) || geo.features.length <= 50) {
  fail(`world.geojson invalid FeatureCollection (features=${geo?.features?.length ?? 0})`)
}

const finHtml = readFileSync(join(distDir, 'petroshield-finance/index.html'), 'utf8')
if (!finHtml.includes('/petroshield-finance/assets/')) {
  fail('dist/petroshield-finance/index.html missing /petroshield-finance/assets/ base path')
}
if (finHtml.includes('My Google AI Studio App')) {
  fail('dist/petroshield-finance/index.html still contains stale AI Studio title')
}

const axeHtml = readFileSync(join(distDir, 'axe-guard/index.html'), 'utf8')
if (!axeHtml.includes('/axe-guard/assets/')) {
  fail('dist/axe-guard/index.html missing /axe-guard/assets/ base path')
}
if (axeHtml.includes('My Google AI Studio App')) {
  fail('dist/axe-guard/index.html still contains stale AI Studio title')
}

const socHtml = readFileSync(join(distDir, 'soc-sys/index.html'), 'utf8')
if (socHtml.includes('My Google AI Studio App')) {
  fail('dist/soc-sys/index.html still contains stale AI Studio title')
}

const netlifyToml = readFileSync(join(repoRoot, 'netlify.toml'), 'utf8')
const netlifyActive = netlifyToml.replace(/^\s*#.*$/gm, '')
if (netlifyActive.includes('X-Frame-Options = "SAMEORIGIN"')) {
  fail('netlify.toml must not block cross-origin GitHub Pages iframes with X-Frame-Options = "SAMEORIGIN"')
}
if (!netlifyActive.includes('https://matheusmendes720.github.io')) {
  fail('netlify.toml Content-Security-Policy frame-ancestors must allow https://matheusmendes720.github.io')
}

const manifest = {
  project: 'petro-shield-monorepo',
  gitSha: safeGit('git rev-parse --short HEAD'),
  gitShaFull: safeGit('git rev-parse HEAD'),
  branch: safeGit('git rev-parse --abbrev-ref HEAD'),
  builtAt: new Date().toISOString(),
  submodules: {
    'axe-guard': safeGit('git rev-parse --short HEAD', join(repoRoot, 'central/AXE-Guard_Muilti_Agents-Shell')),
    'petroshield-finance': safeGit('git rev-parse --short HEAD', join(repoRoot, 'central/PetroShield_Finance-CyberSec')),
    'soc-sys': safeGit('git rev-parse --short HEAD', join(repoRoot, 'central/SOC-sys_Dashboard')),
  },
  worldGeojsonFeatures: geo.features.length,
  verified: true,
}

writeFileSync(join(distDir, 'deploy-manifest.json'), JSON.stringify(manifest, null, 2) + '\n', 'utf8')
process.stdout.write(`✓ verify-dist passed (${manifest.branch}@${manifest.gitSha}) -> dist/deploy-manifest.json\n`)
