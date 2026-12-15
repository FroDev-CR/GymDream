$ErrorActionPreference = 'Stop'
$taskRoot = Split-Path $PSScriptRoot -Parent
$engine = Join-Path $taskRoot '.tools\godot\Godot_v4.7.2-stable_win64_console.exe'
if (-not (Test-Path -LiteralPath $engine)) { throw 'Ejecuta primero node scripts/setup-godot.mjs y extrae el ZIP de Godot dentro de .tools/godot.' }
New-Item -ItemType File -Force -Path (Join-Path (Split-Path $engine -Parent) '_sc_') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $taskRoot 'build\web') | Out-Null
& $engine --headless --path (Join-Path $taskRoot 'game') --editor --import
if ($LASTEXITCODE -ne 0) { throw 'Falló la importación.' }
& $engine --headless --path (Join-Path $taskRoot 'game') --export-release Web (Join-Path $taskRoot 'build\web\index.html')
if ($LASTEXITCODE -ne 0) { throw 'Falló la exportación web.' }
# Cuentas: el puente web y las claves públicas viajan junto a la exportación.
$web = Join-Path (Join-Path $taskRoot 'game') 'web'
$out = Join-Path (Join-Path $taskRoot 'build') 'web'
Copy-Item -LiteralPath (Join-Path $web 'gym-auth.js') -Destination $out -Force
# Páginas legales que piden Google y Clerk para el inicio con Google.
foreach ($page in 'privacidad.html','terminos.html') { Copy-Item -LiteralPath (Join-Path $web $page) -Destination $out -Force }
$config = Join-Path $web 'auth-config.local.js'
if (-not (Test-Path -LiteralPath $config)) { $config = Join-Path $web 'auth-config.js' }
Copy-Item -LiteralPath $config -Destination (Join-Path $out 'auth-config.js') -Force
