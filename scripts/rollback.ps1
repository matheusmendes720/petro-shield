<#
.SYNOPSIS
    Instant (<3s) Netlify deploy listing and zero-rebuild rollback for petroshield-hub.
#>
param(
    [switch]$List,
    [switch]$Previous,
    [string]$DeployId = ""
)

$ErrorActionPreference = "Stop"
$SiteId = "717766b8-34af-4457-8371-a13c33f19ff9"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path

$payload = "{`"site_id`":`"$SiteId`"}" -replace '"', '\"'
$raw = (netlify api listSiteDeploys --data $payload | Out-String)
if ($LASTEXITCODE -ne 0) { throw "listSiteDeploys failed" }
$deploys = $raw | ConvertFrom-Json

$siteRaw = (netlify api getSite --data $payload | Out-String) | ConvertFrom-Json
$liveDeployId = $siteRaw.published_deploy.id

if ($List -or (-not $Previous -and -not $DeployId)) {
    Write-Host "=== Recent Netlify Deploys for petroshield-hub ($SiteId) ===" -ForegroundColor Cyan
    $deploys | Select-Object -First 10 | ForEach-Object -Begin { $i = 0 } -Process {
        $isLive = if ($_.id -eq $liveDeployId) { "LIVE" } else { "" }
        [PSCustomObject]@{
            Idx = $i++
            Live = $isLive
            State = $_.state
            DeployId = $_.id
            CreatedAt = $_.created_at
            Title = $_.title
        }
    } | Format-Table -AutoSize
    exit 0
}

$targetId = $DeployId
if ($Previous) {
    $candidates = $deploys | Where-Object { $_.state -eq "ready" -and $_.id -ne $liveDeployId }
    $prev = $candidates | Select-Object -First 1
    if (-not $prev) { throw "No previous ready deploy found to roll back to." }
    $targetId = $prev.id
}

Write-Host "==> Restoring petroshield-hub to deploy_id=$targetId ..." -ForegroundColor Yellow
$restorePayload = "{`"site_id`":`"$SiteId`",`"deploy_id`":`"$targetId`"}" -replace '"', '\"'
$restoreRaw = (netlify api restoreSiteDeploy --data $restorePayload | Out-String)
if ($LASTEXITCODE -ne 0) { throw "restoreSiteDeploy failed: $restoreRaw" }

$logsDir = Join-Path $RepoRoot ".logs"
New-Item -ItemType Directory -Path $logsDir -Force | Out-Null
$auditEntry = [ordered]@{
    timestamp = (Get-Date).ToUniversalTime().ToString("o")
    mode = "rollback"
    restoredDeployId = $targetId
    previousLiveDeployId = $liveDeployId
} | ConvertTo-Json -Compress
Add-Content -Path (Join-Path $logsDir "deploys.jsonl") -Value $auditEntry -Encoding UTF8

try {
    $man = (Invoke-WebRequest -Uri "https://petroshield-hub.netlify.app/deploy-manifest.json" -UseBasicParsing -TimeoutSec 10).Content | ConvertFrom-Json
    Write-Host "✓ Rollback live! Current manifest: $($man.branch)@$($man.gitSha) (deploy_id=$targetId)" -ForegroundColor Green
} catch {
    Write-Host "✓ Rollback completed to deploy_id=$targetId (older deploy had no deploy-manifest.json)" -ForegroundColor Green
}
