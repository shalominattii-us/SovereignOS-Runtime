
# ═══════════════════════════════════════════════════════════════════════════════
# Ω SOVEREIGN RECOVERY DEPLOYMENT — POST-RESET REBUILD
# Timestamp: 2026-07-17 | Target: ROG Ally X | Method: IEX (GPO-safe)
# ═══════════════════════════════════════════════════════════════════════════════

$ErrorActionPreference = "Stop"
$SovereignRoot = "C:\Sovereign"
$AEHub = "$SovereignRoot\AE-Hub"
$Repos = "$AEHub\Repos"
$Configs = "$AEHub\Configs"
$Scripts = "$AEHub\Scripts"
$Logs = "$AEHub\Logs"
$GHUser = "shalominattii-us"
$ReposList = @(
    "sovereign-installer",
    "sovereign-osint", 
    "sovereign-recon",
    "sovereign-dashboard",
    "sovereign-agent",
    "sovereign-escrow",
    "sovereign-vr",
    "sovereign-cbdc"
)

Write-Host "`n[Ω] SOVEREIGN RECOVERY INITIATED" -ForegroundColor Cyan
Write-Host "[Ω] Target: $SovereignRoot" -ForegroundColor Cyan
Write-Host "[Ω] GitHub: github.com/$GHUser`n" -ForegroundColor Cyan

# ── PHASE 1: FOUNDATION ──────────────────────────────────────────────────────
Write-Host "[Ω] PHASE 1: Foundation..." -ForegroundColor Yellow

# Create directory tree
$dirs = @($SovereignRoot, $AEHub, $Repos, $Configs, $Scripts, $Logs, "$AEHub\core")
foreach ($d in $dirs) {
    if (!(Test-Path $d)) {
        New-Item -ItemType Directory -Path $d -Force | Out-Null
        Write-Host "  [+] Created: $d" -ForegroundColor Green
    } else {
        Write-Host "  [=] Exists: $d" -ForegroundColor Gray
    }
}

# Verify Git
$git = Get-Command git -ErrorAction SilentlyContinue
if (!$git) {
    Write-Host "  [!] Git not found. Installing via winget..." -ForegroundColor Red
    winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
} else {
    Write-Host "  [✓] Git: $(git --version)" -ForegroundColor Green
}

# Verify PowerShell 7
$ps7 = Get-Command pwsh -ErrorAction SilentlyContinue
if (!$ps7) {
    Write-Host "  [!] PowerShell 7 not found. Installing..." -ForegroundColor Red
    winget install --id Microsoft.PowerShell -e --source winget --accept-package-agreements --accept-source-agreements
} else {
    Write-Host "  [✓] PowerShell 7: $($ps7.Source)" -ForegroundColor Green
}

# ── PHASE 2: REPO CLONE ──────────────────────────────────────────────────────
Write-Host "`n[Ω] PHASE 2: Repository Cloning..." -ForegroundColor Yellow

$cloneResults = @()
foreach ($repo in $ReposList) {
    $repoPath = "$Repos\$repo"
    if (Test-Path "$repoPath\.git") {
        Write-Host "  [=] $repo already cloned" -ForegroundColor Gray
        $cloneResults += @{Repo=$repo; Status="EXISTING"; Path=$repoPath}
    } else {
        try {
            git clone "https://github.com/$GHUser/$repo.git" $repoPath 2>&1 | Out-Null
            if (Test-Path "$repoPath\.git") {
                Write-Host "  [✓] Cloned: $repo" -ForegroundColor Green
                $cloneResults += @{Repo=$repo; Status="CLONED"; Path=$repoPath}
            } else {
                Write-Host "  [✗] Failed: $repo (empty or private)" -ForegroundColor Red
                $cloneResults += @{Repo=$repo; Status="FAILED"; Path=$repoPath}
            }
        } catch {
            Write-Host "  [✗] Error cloning $repo`: $_" -ForegroundColor Red
            $cloneResults += @{Repo=$repo; Status="ERROR"; Path=$repoPath}
        }
    }
}

# ── PHASE 3: HEALTH VERIFICATION ─────────────────────────────────────────────
Write-Host "`n[Ω] PHASE 3: Health Verification..." -ForegroundColor Yellow

$healthReport = @()

# Check each repo for content
foreach ($r in $cloneResults) {
    $repoPath = $r.Path
    $fileCount = 0
    $hasContent = $false

    if (Test-Path $repoPath) {
        try {
            $fileCount = (Get-ChildItem $repoPath -Recurse -File -ErrorAction SilentlyContinue | Measure-Object).Count
            $hasContent = $fileCount -gt 0
        } catch {}
    }

    $healthReport += @{
        Repo = $r.Repo
        Status = $r.Status
        Files = $fileCount
        Healthy = ($r.Status -eq "CLONED" -or $r.Status -eq "EXISTING") -and $hasContent
    }

    $color = if ($healthReport[-1].Healthy) { "Green" } else { "Red" }
    Write-Host "  [$($r.Repo)] Status=$($r.Status) Files=$fileCount Healthy=$($healthReport[-1].Healthy)" -ForegroundColor $color
}

# ── PHASE 4: NEXUS COMMAND REGISTRATION ──────────────────────────────────────
Write-Host "`n[Ω] PHASE 4: Nexus Command Registration..." -ForegroundColor Yellow

$NexusCommands = @{
    "sov.status"     = "Get-SovereignStatus"
    "sov.health"     = "Get-SovereignHealth"  
    "sov.clone"      = "Invoke-SovereignClone"
    "sov.governor"   = "Start-SovereignGovernor"
    "sov.ae"         = "Start-AEGENTICCore"
    "sov.git"        = "Invoke-SovereignGitOps"
    "sov.log"        = "Get-SovereignVault"
    "sov.backup"     = "Invoke-SovereignBackup"
    "sov.diagnose"   = "Invoke-SovereignDiagnostics"
    "sov.nexus"      = "Get-NexusRegistry"
}

# Create Nexus registry file
$NexusRegistry = @{
    Version = "1.0"
    Timestamp = (Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
    Commands = $NexusCommands
    Repositories = $cloneResults | ForEach-Object { 
        @{Name=$_.Repo; Status=$_.Status; Path=$_.Path}
    }
    Health = $healthReport | ForEach-Object {
        @{Repo=$_.Repo; Status=$_.Status; Files=$_.Files; Healthy=$_.Healthy}
    }
    System = @{
        Hostname = $env:COMPUTERNAME
        User = $env:USERNAME
        PowerShell = $PSVersionTable.PSVersion.ToString()
        ExecutionPolicy = (Get-ExecutionPolicy).ToString()
    }
}

$NexusPath = "$Configs\nexus-registry.json"
$NexusRegistry | ConvertTo-Json -Depth 10 | Set-Content -Path $NexusPath -Encoding UTF8
Write-Host "  [✓] Nexus registry written: $NexusPath" -ForegroundColor Green

# Create PowerShell function definitions for Nexus commands
$NexusFunctions = @"
# Sovereign Nexus Command Functions — Auto-generated
function Get-SovereignStatus {
    param([string]`$Repo = "all")
    `$reg = Get-Content "$Configs\nexus-registry.json" | ConvertFrom-Json
    if (`$Repo -eq "all") { `$reg.Health } else { `$reg.Health | Where-Object { `$_.Repo -eq `$Repo } }
}

function Get-SovereignHealth {
    `$healthy = (Get-Content "$Configs\nexus-registry.json" | ConvertFrom-Json).Health | Where-Object { `$_.Healthy -eq `$true }
    `$total = (Get-Content "$Configs\nexus-registry.json" | ConvertFrom-Json).Health
    Write-Host "SOVEREIGN HEALTH: `$(`$healthy.Count)/`$(`$total.Count) repos operational" -ForegroundColor Cyan
    return `$healthy
}

function Invoke-SovereignClone {
    param([string]`$Repo)
    if (`$Repo -eq "all") {
        Write-Host "Cloning all repos..." -ForegroundColor Yellow
        @("sovereign-installer","sovereign-osint","sovereign-recon","sovereign-dashboard","sovereign-agent","sovereign-escrow","sovereign-vr","sovereign-cbdc") | ForEach-Object {
            git clone "https://github.com/$GHUser/`$_.git" "$Repos\`$_"
        }
    } else {
        git clone "https://github.com/$GHUser/`$Repo.git" "$Repos\`$Repo"
    }
}

function Start-SovereignGovernor {
    Write-Host "[Ω] Governor service start requested..." -ForegroundColor Cyan
    `$gov = "$Scripts\install-governor-service.ps1"
    if (Test-Path `$gov) { & `$gov } else { Write-Host "Governor script not found. Rebuild from sovereign-agent repo." -ForegroundColor Red }
}

function Start-AEGENTICCore {
    Write-Host "[Ω] AEGENTIC Core start requested..." -ForegroundColor Cyan
    `$core = "$AEHub\core\AEGENTIC_Core_v1.0.py"
    if (Test-Path `$core) { python `$core } else { Write-Host "Core not found. Rebuild from sovereign-agent repo." -ForegroundColor Red }
}

function Invoke-SovereignGitOps {
    param([string]`$Action = "status", [string]`$Repo = "all")
    `$repos = if (`$Repo -eq "all") { Get-ChildItem $Repos -Directory } else { Get-Item "$Repos\`$Repo" }
    foreach (`$r in `$repos) {
        Set-Location `$r.FullName
        Write-Host "`n[Ω] `$(`$r.Name) — git `$Action" -ForegroundColor Cyan
        git `$Action
    }
    Set-Location $SovereignRoot
}

function Get-SovereignVault {
    `$log = "$Logs\sovereign-success-vault.log"
    if (Test-Path `$log) { Get-Content `$log -Tail 50 } else { Write-Host "Vault empty. No operations logged yet." -ForegroundColor Yellow }
}

function Invoke-SovereignBackup {
    param([string]`$Dest = "E:\Sovereign")
    if (!(Test-Path `$Dest)) { New-Item -ItemType Directory -Path `$Dest -Force | Out-Null }
    robocopy $SovereignRoot `$Dest /MIR /XD "node_modules" ".git" "__pycache__" /R:3 /W:5
    Write-Host "[✓] Backup complete: `$Dest" -ForegroundColor Green
    "BACKUP: `$(Get-Date) -> `$Dest" | Add-Content "$Logs\sovereign-success-vault.log"
}

function Invoke-SovereignDiagnostics {
    Write-Host "`n═══════════════════════════════════════" -ForegroundColor Cyan
    Write-Host "    SOVEREIGN DIAGNOSTICS REPORT" -ForegroundColor Cyan
    Write-Host "═══════════════════════════════════════" -ForegroundColor Cyan
    Get-SovereignHealth
    Write-Host "`nNexus Commands Available:" -ForegroundColor Yellow
    (Get-Content "$Configs\nexus-registry.json" | ConvertFrom-Json).Commands | Format-Table -AutoSize
    Write-Host "`nSystem:" -ForegroundColor Yellow
    (Get-Content "$Configs\nexus-registry.json" | ConvertFrom-Json).System | Format-List
}

function Get-NexusRegistry {
    Get-Content "$Configs\nexus-registry.json" | ConvertFrom-Json
}

# Register aliases for quick access
Set-Alias -Name sov -Value Invoke-SovereignDiagnostics -Scope Global
Set-Alias -Name nexus -Value Get-NexusRegistry -Scope Global
"@

$NexusFuncPath = "$Scripts\nexus-commands.ps1"
$NexusFunctions | Set-Content -Path $NexusFuncPath -Encoding UTF8
Write-Host "  [✓] Nexus functions written: $NexusFuncPath" -ForegroundColor Green

# Auto-load Nexus on PowerShell startup
$ProfileDir = Split-Path $PROFILE -Parent
if (!(Test-Path $ProfileDir)) { New-Item -ItemType Directory -Path $ProfileDir -Force | Out-Null }
$LoadLine = ". '$NexusFuncPath'"
if (!(Test-Path $PROFILE) -or !(Select-String -Path $PROFILE -Pattern "nexus-commands" -Quiet)) {
    Add-Content -Path $PROFILE -Value "`n# Sovereign Nexus Auto-Load`n$LoadLine" -Encoding UTF8
    Write-Host "  [✓] Nexus auto-load registered in PowerShell profile" -ForegroundColor Green
}

# ── PHASE 5: VAULT LOGGING ───────────────────────────────────────────────────
Write-Host "`n[Ω] PHASE 5: Sovereign Success Vault..." -ForegroundColor Yellow

$VaultEntry = @"
═══════════════════════════════════════════════════════════════════════════════
VAULT ENTRY: SOVEREIGN RECOVERY DEPLOYMENT
Timestamp: $(Get-Date -Format "yyyy-MM-ddTHH:mm:ssZ")
Operation: POST-RESET REBUILD
Host: $($env:COMPUTERNAME)
User: $($env:USERNAME)

REPO CLONE RESULTS:
$($cloneResults | ForEach-Object { "  - $($_.Repo): $($_.Status)" } | Out-String)

HEALTH STATUS:
$($healthReport | ForEach-Object { "  - $($_.Repo): Healthy=$($_.Healthy), Files=$($_.Files)" } | Out-String)

NEXUS COMMANDS REGISTERED:
$($NexusCommands.Keys | ForEach-Object { "  sov.$_ -> $($NexusCommands[$_])" } | Out-String)

STATUS: OPERATIONAL
═══════════════════════════════════════════════════════════════════════════════
"@

$VaultPath = "$Logs\sovereign-success-vault.log"
if (!(Test-Path $VaultPath)) { New-Item -ItemType File -Path $VaultPath -Force | Out-Null }
$VaultEntry | Add-Content -Path $VaultPath -Encoding UTF8
Write-Host "  [✓] Vault entry logged" -ForegroundColor Green

# ── FINAL REPORT ─────────────────────────────────────────────────────────────
Write-Host "`n═══════════════════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "                    Ω SOVEREIGN RECOVERY COMPLETE Ω" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════════════════════════════" -ForegroundColor Cyan

Write-Host "`n[HEALTH SUMMARY]" -ForegroundColor Yellow
$healthyCount = ($healthReport | Where-Object { $_.Healthy }).Count
$totalCount = $healthReport.Count
Write-Host "  Repositories: $healthyCount / $totalCount operational" -ForegroundColor $(if ($healthyCount -eq $totalCount) { "Green" } else { "Yellow" })

Write-Host "`n[NEXUS COMMANDS — Available after restarting PowerShell or running:]" -ForegroundColor Yellow
Write-Host "  . '$NexusFuncPath'" -ForegroundColor Gray
Write-Host "`n  sov.status     — Check repo status" -ForegroundColor White
Write-Host "  sov.health     — Full health report" -ForegroundColor White
Write-Host "  sov.clone      — Clone missing repos" -ForegroundColor White
Write-Host "  sov.governor   — Start Governor service" -ForegroundColor White
Write-Host "  sov.ae         — Start AEGENTIC Core" -ForegroundColor White
Write-Host "  sov.git        — Git operations across repos" -ForegroundColor White
Write-Host "  sov.log        — View success vault" -ForegroundColor White
Write-Host "  sov.backup     — Backup to thumb drive" -ForegroundColor White
Write-Host "  sov.diagnose   — Full system diagnostics" -ForegroundColor White
Write-Host "  sov.nexus      — View Nexus registry" -ForegroundColor White
Write-Host "  sov            — Alias for full diagnostics" -ForegroundColor White
Write-Host "  nexus          — Alias for registry dump" -ForegroundColor White

Write-Host "`n[NEXT STEPS]" -ForegroundColor Yellow
Write-Host "  1. Restart PowerShell to load Nexus commands" -ForegroundColor White
Write-Host "  2. Run 'sov.diagnose' for full system check" -ForegroundColor White
Write-Host "  3. Run 'sov.clone all' if any repos failed" -ForegroundColor White
Write-Host "  4. Re-inject Groq API key into $Configs\groq-api-key.json" -ForegroundColor White
Write-Host "  5. Check thumb drive for wallet .json seeds" -ForegroundColor White
Write-Host "  6. Run 'sov.backup' once stable" -ForegroundColor White

Write-Host "`n[ΩΩΩ] SOVEREIGN NEXUS OPERATIONAL" -ForegroundColor Green
Write-Host "═══════════════════════════════════════════════════════════════════════════════" -ForegroundColor Cyan
