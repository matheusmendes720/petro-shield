<#
.SYNOPSIS
    One-command release script for petro-shield unified monorepo.
    Updates sub-app clones to origin/main, runs lint + test + build,
    verifies dist/, commits submodule pointer bumps, and pushes main to trigger Netlify.
#>
param(
    [string]$Message = "chore: update sub-apps & harden unified Netlify build"
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $RepoRoot

$subDirs = @(
    "central\AXE-Guard_Muilti_Agents-Shell",
    "central\PetroShield_Finance-CyberSec",
    "central\SOC-sys_Dashboard"
)

foreach ($dir in $subDirs) {
    $full = Join-Path $RepoRoot $dir
    if (Test-Path $full) {
        Write-Host "==> Pulling latest main in $dir" -ForegroundColor Cyan
        git -C $full pull origin main
        if ($LASTEXITCODE -ne 0) { throw "git pull failed in $dir" }
    }
}

Write-Host "==> Running lint, test, and unified build" -ForegroundColor Cyan
node scripts/lint.mjs
if ($LASTEXITCODE -ne 0) { throw "lint failed" }
node scripts/test.mjs
if ($LASTEXITCODE -ne 0) { throw "test failed" }
node scripts/build.mjs
if ($LASTEXITCODE -ne 0) { throw "build failed" }

git add central/AXE-Guard_Muilti_Agents-Shell central/PetroShield_Finance-CyberSec central/SOC-sys_Dashboard scripts/build.mjs scripts/ship.ps1
$pending = git status --porcelain
if ($pending) {
    git -c user.name="Matheus Mendes." -c user.email="datamaster720@gmail.com" commit -m $Message
    if ($LASTEXITCODE -ne 0) { throw "commit failed" }
} else {
    Write-Host "No git changes to commit." -ForegroundColor Yellow
}

git push origin main
if ($LASTEXITCODE -ne 0) { throw "push failed" }
Write-Host "✓ Pushed petro-shield main -> Netlify auto-deploy triggered." -ForegroundColor Green
