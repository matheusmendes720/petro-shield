<#
.SYNOPSIS
    Git worktree + PR + Netlify preview helper for safe, isolated parallel development.
#>
param(
    [ValidateSet("create", "list", "pr", "clean")]
    [string]$Action = "list",
    [string]$Branch = ""
)

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
Set-Location $RepoRoot

switch ($Action) {
    "list" {
        git worktree list
    }
    "create" {
        if (-not $Branch) { throw "Specify -Branch <name>" }
        $safe = $Branch -replace '[^a-zA-Z0-9_-]', '-'
        $wtPath = Join-Path (Split-Path $RepoRoot -Parent) "petro-shield-wt-$safe"
        git worktree add -b $Branch $wtPath main
        if ($LASTEXITCODE -ne 0) { throw "git worktree add failed" }
        Write-Host "✓ Worktree created at: $wtPath (branch: $Branch)" -ForegroundColor Green
    }
    "pr" {
        $curr = (git rev-parse --abbrev-ref HEAD).Trim()
        if ($curr -eq "main") { throw "Switch to a feature branch/worktree before opening a PR." }
        git push -u origin $curr
        if ($LASTEXITCODE -ne 0) { throw "git push failed" }
        powershell -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "ship.ps1") -Mode preview -SkipGit -Message "PR preview for $curr"
        if ($LASTEXITCODE -ne 0) { throw "preview deploy failed" }
        $lastLog = Get-Content (Join-Path $RepoRoot ".logs\deploys.jsonl") -Tail 1 | ConvertFrom-Json
        $body = "Automated PR from ``$curr``.`n`n- Netlify Preview: $($lastLog.url)`n- Git SHA: ``$($lastLog.gitSha)```n- Verified via ``lint``, ``test``, ``build``, and ``verify-dist``."
        gh pr create --base main --head $curr --title "feat: $curr" --body $body
    }
    "clean" {
        if (-not $Branch) { throw "Specify -Branch <name>" }
        $safe = $Branch -replace '[^a-zA-Z0-9_-]', '-'
        $wtPath = Join-Path (Split-Path $RepoRoot -Parent) "petro-shield-wt-$safe"
        git worktree remove --force $wtPath
        Write-Host "✓ Removed worktree $wtPath" -ForegroundColor Green
    }
}
