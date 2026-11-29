param(
    [string]$Zone = "mountain",
    [string]$OutDir = "d:\开源游戏大赛\永昌古渡\实验_岩壁管线_20261126\exp_V22_yaoxi\captures",
    [string]$Atmosphere = "morning_jade",
    [string]$DoraUrl = "http://127.0.0.1:8866"
)
$ErrorActionPreference = "Stop"
$wp = Join-Path $env:APPDATA "IppClub\DoraSSR"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$logFile = Join-Path $wp "zone_cap_log.txt"
if (Test-Path $logFile) { Remove-Item $logFile -Force }

$shots = @()
if ($Zone -eq "mountain") {
    $shots = @(
        @{ file = "v22_full_panorama.png"; zone = "mountain"; spawn = @(56, 12); atmosphere = $Atmosphere; camX = 1792; camY = 1408; zoom = 0.48; width = 1720; height = 1360; hideUI = $true; warmup = 24 },
        @{ file = "v22_waterfall_stele_bridge.png"; zone = "mountain"; spawn = @(47, 50); atmosphere = $Atmosphere; camX = 1780; camY = 1920; zoom = 1.15; width = 1280; height = 840; hideUI = $true; emote = "sparkle"; warmup = 24 },
        @{ file = "v22_south_gate_bridge.png"; zone = "mountain"; spawn = @(56, 16); atmosphere = $Atmosphere; camX = 1860; camY = 640; zoom = 1.25; width = 1280; height = 840; hideUI = $true; emote = "music"; warmup = 24 },
        @{ file = "v22_quarry_tier2.png"; zone = "mountain"; spawn = @(24, 62); atmosphere = $Atmosphere; camX = 760; camY = 2040; zoom = 1.25; width = 1280; height = 840; hideUI = $true; emote = "happy"; warmup = 24 },
        @{ file = "v22_dragon_kiln_tier2.png"; zone = "mountain"; spawn = @(85, 29); atmosphere = $Atmosphere; camX = 2860; camY = 1120; zoom = 1.35; width = 1280; height = 840; hideUI = $true; emote = "happy"; warmup = 24 },
        @{ file = "v22_summit_pagoda_dusk.png"; zone = "mountain"; spawn = @(85, 65); atmosphere = "golden_dusk"; camX = 2820; camY = 2240; zoom = 1.25; width = 1280; height = 840; hideUI = $true; includeScreenOverlay = $true; emote = "heart"; warmup = 24 }
    )
} else {
    $shots = @(
        @{ file = "${Zone}_full.png"; zone = $Zone; atmosphere = $Atmosphere; camX = 1280; camY = 1040; zoom = 0.62; width = 1600; height = 1300; hideUI = $true; warmup = 24 }
    )
}

foreach ($s in $shots) {
    $f = Join-Path $wp $s.file
    if (Test-Path $f) { Remove-Item $f -Force }
}

$cfg = @{ gameRoot = "d:/开源游戏大赛/永昌古渡/game"; shots = $shots }
[System.IO.File]::WriteAllText((Join-Path $wp "zone_cap_cfg.json"), ($cfg | ConvertTo-Json -Depth 6), [System.Text.UTF8Encoding]::new($false))
Copy-Item "d:\开源游戏大赛\永昌古渡\实验_岩壁管线_20261126\scripts\dora_zone_capture.lua" (Join-Path $wp "dora_zone_capture.lua") -Force

$script = (Join-Path $wp "dora_zone_capture.lua").Replace('\', '/')
$headers = @{'Sec-Fetch-Site' = 'same-origin'}
try { Invoke-RestMethod "$DoraUrl/stop" -Method Post -Headers $headers -ContentType 'application/json' -Body '{}' | Out-Null } catch {}
$body = @{ file = $script; asProj = $false; waitForFrame = $true } | ConvertTo-Json -Compress
$body = [regex]::Replace($body, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
$result = Invoke-RestMethod "$DoraUrl/run" -Method Post -Headers $headers -ContentType 'application/json' -Body $body
if (-not $result.success) { throw "Dora zone capture failed: $($result.err)" }
Invoke-RestMethod "$DoraUrl/ide" -Method Post -Headers $headers -ContentType 'application/json' -Body '{"action":"hide"}' | Out-Null

for ($i = 0; $i -lt 200; $i++) {
    if ((Test-Path $logFile) -and ((Get-Content $logFile -Raw) -match "ALL_DONE=")) { break }
    Start-Sleep -Milliseconds 150
}
Get-Content $logFile
foreach ($s in $shots) {
    $src = Join-Path $wp $s.file
    if (Test-Path $src) {
        Copy-Item $src (Join-Path $OutDir $s.file) -Force
        Write-Output "SAVED => $(Join-Path $OutDir $s.file)"
    }
}
