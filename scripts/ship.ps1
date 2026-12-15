<#
.SYNOPSIS
    Fast, trackable, verified deploy pipeline for petro-shield -> Netlify (petroshield-hub).
    Supports -Mode preview (default, reversible draft URL) or -Mode prod.
#>
param(
    [ValidateSet("preview", "prod")]
    [string]$Mode = "preview",
    [switch]$SkipGit,
    [string]$Message = "chore: verified deploy"
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $RepoRoot

if (-not $SkipGit) {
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
}

Write-Host "==> Running lint, test, build & verify-dist" -ForegroundColor Cyan
node scripts/lint.mjs
if ($LASTEXITCODE -ne 0) { throw "lint failed" }
node scripts/test.mjs
if ($LASTEXITCODE -ne 0) { throw "test failed" }
node scripts/build.mjs
if ($LASTEXITCODE -ne 0) { throw "build failed" }
node scripts/verify-dist.mjs
if ($LASTEXITCODE -ne 0) { throw "verify-dist failed" }

if (-not $SkipGit) {
    git add central/AXE-Guard_Muilti_Agents-Shell central/PetroShield_Finance-CyberSec central/SOC-sys_Dashboard scripts/
    $pending = git status --porcelain
    if ($pending) {
        git -c user.name="Matheus Mendes." -c user.email="datamaster720@gmail.com" commit -m $Message
        if ($LASTEXITCODE -ne 0) { throw "commit failed" }
    }
    git push origin HEAD
    if ($LASTEXITCODE -ne 0) { throw "push failed" }
}

$branch = (git rev-parse --abbrev-ref HEAD).Trim()
$sha = (git rev-parse --short HEAD).Trim()
$deployMsg = "[$branch@$sha] $Message"

Write-Host "==> Deploying dist/ to Netlify ($Mode)..." -ForegroundColor Cyan
$netlifyArgs = @("deploy", "--dir=dist", "--no-build", "--json", "--message", $deployMsg)
if ($Mode -eq "prod") {
    $netlifyArgs += "--prod"
}
$rawJson = (& netlify @netlifyArgs | Out-String)
if ($LASTEXITCODE -ne 0) { throw "netlify deploy failed: $rawJson" }

$deployInfo = $rawJson | ConvertFrom-Json
$targetUrl = if ($Mode -eq "prod") { $deployInfo.ssl_url } else { $deployInfo.deploy_url }
if (-not $targetUrl) { $targetUrl = "https://petroshield-hub.netlify.app" }
$targetUrl = $targetUrl.TrimEnd('/')

$logsDir = Join-Path $RepoRoot ".logs"
New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
$auditEntry = [ordered]@{
    timestamp = (Get-Date).ToUniversalTime().ToString("o")
    mode = $Mode
    branch = $branch
    gitSha = $sha
    deployId = $deployInfo.deploy_id
    url = $targetUrl
    message = $deployMsg
} | ConvertTo-Json -Compress
Add-Content -Path (Join-Path $logsDir "deploys.jsonl") -Value $auditEntry -Encoding UTF8

Write-Host "==> Probing live endpoints on $targetUrl" -ForegroundColor Cyan
$probePaths = @("/", "/axe-guard/", "/petroshield-finance/", "/petroshield-finance/world.geojson", "/soc-sys/", "/docs/", "/deploy-manifest.json")
foreach ($p in $probePaths) {
    $u = "$targetUrl$p"
    $resp = Invoke-WebRequest -Uri $u -UseBasicParsing -TimeoutSec 15
    if ($resp.StatusCode -ne 200) { throw "Probe failed ($($resp.StatusCode)) on $u" }
    if ($p -eq "/") {
        $csp = $resp.Headers["Content-Security-Policy"]
        $xfo = $resp.Headers["X-Frame-Options"]
        if ($xfo -eq "SAMEORIGIN") { throw "Live header still has X-Frame-Options: SAMEORIGIN" }
        if (-not ($csp -like "*matheusmendes720.github.io*")) { throw "Live CSP missing frame-ancestors for matheusmendes720.github.io: $csp" }
    }
    if ($p -eq "/petroshield-finance/world.geojson") {
        $geoText = if ($resp.Content -is [byte[]]) { [System.Text.Encoding]::UTF8.GetString($resp.Content) } else { [string]$resp.Content }
        $geo = $geoText | ConvertFrom-Json
        if ($geo.type -ne "FeatureCollection") { throw "world.geojson did not return FeatureCollection" }
    }
    if ($p -eq "/deploy-manifest.json") {
        $man = $resp.Content | ConvertFrom-Json
        if ($man.gitSha -ne $sha) { throw "Manifest SHA mismatch: expected $sha, got $($man.gitSha)" }
    }
    Write-Host "  ✓ 200 OK $u" -ForegroundColor Green
}

Write-Host "`n✓ Deploy verified ($Mode): $targetUrl (deploy_id=$($deployInfo.deploy_id))" -ForegroundColor Green
