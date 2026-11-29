param([string]$DoraUrl = 'http://127.0.0.1:8866')
$ErrorActionPreference = 'Stop'
$project = (Join-Path $PSScriptRoot 'game').Replace('\','/')
$headers = @{'Sec-Fetch-Site' = 'same-origin'}
try { Invoke-RestMethod "$DoraUrl/stop" -Method Post -Headers $headers -ContentType 'application/json' -Body '{}' | Out-Null } catch {}
$body = @{file="$project/init.lua";projectRoot=$project;asProj=$true;waitForFrame=$true} | ConvertTo-Json -Compress
$body = [regex]::Replace($body, '[^\x00-\x7F]', {param($m) '\u{0:x4}' -f [int][char]$m.Value})
$result = Invoke-RestMethod "$DoraUrl/run" -Method Post -Headers $headers -ContentType 'application/json' -Body $body
if (-not $result.success) { throw "Dora failed to start Yongchang Gudu. $($result.err)" }
Invoke-RestMethod "$DoraUrl/ide" -Method Post -Headers $headers -ContentType 'application/json' -Body '{"action":"hide"}' | Out-Null
Write-Output '《永昌古渡》(温州龙湾宋韵主赛版) 已在 Dora SSR 成功启动！'
