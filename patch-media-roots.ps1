<#
.SYNOPSIS
    Patches OpenClaw to allow media sending from sandbox directories.
    
.DESCRIPTION
    OpenClaw's message tool validates media file paths against an allowlist.
    By default, ~/.openclaw/sandboxes/ is NOT included, so the bot can't
    send files generated in the sandbox via WhatsApp.
    
    This script adds "sandboxes" and "workspace" to the allowed roots.
    
    Re-run after every `npm update -g openclaw`.
    
    Source: getDefaultLocalRoots() in src/web/media.ts
#>

$distDir = Join-Path $env:APPDATA "npm\node_modules\openclaw\dist"

if (-not (Test-Path $distDir)) {
    Write-Error "OpenClaw dist not found at $distDir"
    exit 1
}

$nl = [char]10
$tab = [char]9

$oldText = 'path.join(home, ".openclaw", "agents")'
$newText = 'path.join(home, ".openclaw", "agents"),' + $nl + $tab + $tab + 'path.join(home, ".openclaw", "sandboxes"),' + $nl + $tab + $tab + 'path.join(home, ".openclaw", "workspace")'

$allJs = Get-ChildItem $distDir -Filter "*.js" -Recurse

# Newer OpenClaw versions centralize this in local-roots-*.js as getDefaultMediaLocalRoots()
$localRootsFiles = $allJs | Where-Object { $_.Name -like 'local-roots-*.js' }
$supportsBuiltIn = $false
if ($localRootsFiles.Count -gt 0) {
    foreach ($lf in $localRootsFiles) {
        $lc = [System.IO.File]::ReadAllText($lf.FullName)
        if ($lc.Contains('path.join(resolvedStateDir, "workspace")') -and $lc.Contains('path.join(resolvedStateDir, "sandboxes")')) {
            $supportsBuiltIn = $true
            break
        }
    }
}

if ($supportsBuiltIn) {
    Write-Host "[OK] OpenClaw ya incluye soporte nativo para workspace/sandboxes en local-roots." -ForegroundColor Green
    Write-Host "No patch needed on this version." -ForegroundColor Green
    exit 0
}

$files = $allJs |
    Select-String "getDefaultLocalRoots" |
    Select-Object -ExpandProperty Path -Unique

if ($files.Count -eq 0) {
    Write-Warning "No files found with getDefaultLocalRoots. OpenClaw version may have changed."
    exit 1
}

$patched = 0
$skipped = 0

foreach ($f in $files) {
    $content = [System.IO.File]::ReadAllText($f)
    
    if ($content.Contains('".openclaw", "sandboxes"')) {
        Write-Host "[SKIP] Already patched: $(Split-Path $f -Leaf)" -ForegroundColor Yellow
        $skipped++
        continue
    }
    
    if ($content.Contains($oldText)) {
        $content = $content.Replace($oldText, $newText)
        [System.IO.File]::WriteAllText($f, $content)
        Write-Host "[OK]   Patched: $(Split-Path $f -Leaf)" -ForegroundColor Green
        $patched++
    } else {
        Write-Host "[WARN] Pattern not found: $(Split-Path $f -Leaf)" -ForegroundColor Red
    }
}

Write-Host ""
Write-Host "Done. Patched: $patched, Skipped (already done): $skipped" -ForegroundColor Cyan
Write-Host "Restart OpenClaw gateway for changes to take effect."
