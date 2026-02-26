# Sync agent_sandbox_linked junction to the most recent main sandbox

param(
    [string]$WorkspaceRoot = "E:\Workspace\Openclaw",
    [string]$StateRoot = "$env:USERPROFILE\.openclaw"
)

$ErrorActionPreference = 'Stop'
$ConfirmPreference = 'None'

function Get-MostRecentMainSandboxPath {
    param([string]$StateRoot)

    $sandboxesRoot = Join-Path $StateRoot "sandboxes"
    if (-not (Test-Path $sandboxesRoot)) { return $null }

    $registryPath = Join-Path $StateRoot "sandbox\containers.json"
    if (Test-Path $registryPath) {
        try {
            $registry = Get-Content $registryPath -Raw | ConvertFrom-Json
            $candidates = @($registry.entries | Where-Object { $_.sessionKey -eq "agent:main" } | Sort-Object lastUsedAtMs -Descending)
            foreach ($entry in $candidates) {
                if (-not $entry.containerName) { continue }
                if ($entry.containerName -match '^openclaw-sbx-agent-main-(.+)$') {
                    $suffix = $Matches[1]
                    $candidate = Join-Path $sandboxesRoot ("agent-main-" + $suffix)
                    if (Test-Path $candidate) { return $candidate }
                }
            }
        } catch {
            # fall through to directory-based discovery
        }
    }

    $dirs = Get-ChildItem -Path $sandboxesRoot -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'agent-main-*' } |
        Sort-Object LastWriteTime -Descending
    if ($dirs -and $dirs.Count -gt 0) { return $dirs[0].FullName }

    return $null
}

$target = Get-MostRecentMainSandboxPath -StateRoot $StateRoot
if (-not $target) {
    Write-Host "[sync-link] No se encontro sandbox main para enlazar" -ForegroundColor Yellow
    exit 0
}

$linkPath = Join-Path $WorkspaceRoot "agent_sandbox_linked"
$linkExists = Test-Path $linkPath

if ($linkExists) {
    $item = Get-Item $linkPath -Force
    $isLink = ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0
    if ($isLink) {
        $currentTarget = $item.Target
        if ($currentTarget -is [array]) { $currentTarget = $currentTarget[0] }
        if ($currentTarget -and ([System.IO.Path]::GetFullPath($currentTarget) -eq [System.IO.Path]::GetFullPath($target))) {
            Write-Host "[sync-link] agent_sandbox_linked ya apunta al sandbox actual" -ForegroundColor Gray
            Write-Host "[sync-link] -> $target" -ForegroundColor Gray
            exit 0
        }
        cmd /c rmdir "$linkPath" | Out-Null
        if (Test-Path $linkPath) {
            Remove-Item -LiteralPath $linkPath -Force -Recurse -Confirm:$false
        }
    } else {
        $backup = "${linkPath}_backup_" + (Get-Date -Format "yyyyMMdd-HHmmss")
        Move-Item -Path $linkPath -Destination $backup -Force
        Write-Host "[sync-link] Carpeta existente movida a: $backup" -ForegroundColor Yellow
    }
}

New-Item -ItemType Junction -Path $linkPath -Target $target | Out-Null
Write-Host "[sync-link] Junction actualizado" -ForegroundColor Green
Write-Host "[sync-link] $linkPath -> $target" -ForegroundColor Green
