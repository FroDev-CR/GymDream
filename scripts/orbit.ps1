# Run in a dedicated checkout. Keep all demo state in ignored directories.
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath (Split-Path $PSScriptRoot -Parent)
if (Test-Path game/web/auth-config.local.js) { throw 'Use a clean checkout without production configuration.' }
$engine = '.tools/godot/Godot_v4.7.2-stable_win64_console.exe'
if (!(Test-Path $engine) -or !(Test-Path .tools/web_nothreads_release.zip)) {
    node scripts/setup-godot.mjs
    if ($LASTEXITCODE) { throw 'Godot download failed' }
    $zip = '.tools/Godot_v4.7.2-stable_win64.exe.zip'
    if ((Get-FileHash $zip).Hash -ne '731980F9608D61333E5BAF54A2EF17210ACC7A538446C0CB9969F002ACA1E953') { throw 'Unexpected Godot ZIP' }
    Expand-Archive -LiteralPath $zip -DestinationPath .tools/godot -Force
}
if ((Get-FileHash .tools/web_nothreads_release.zip).Hash -ne 'D3EE2F08CEF0CF3CF6678A6355A92A8DB48CCDD35CBD2E8BFD5F0E8A0B4032A0') { throw 'Unexpected web template' }
& "$PSScriptRoot/build.ps1"
if ($LASTEXITCODE) { throw 'Web build failed' }
npm.cmd --prefix orbit ci --ignore-scripts --no-fund --no-audit
if ($LASTEXITCODE) { throw 'npm ci failed' }
node orbit/deploy.mjs
if ($LASTEXITCODE) { throw 'Testnet deployment failed' }
node orbit/server.mjs
