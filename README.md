# GymDream

Construí y administrá tu gimnasio en un diorama 3D isométrico. Distribuí las máquinas, ajustá la cuota y seguí las opiniones de tus socios. También podés recorrer el gimnasio como entrenador, ayudar con las rutinas y reparar el equipo con minijuegos.

**[Jugar en el navegador](https://gymdream.centralia.network/)** · [Créditos de recursos](game/assets/CREDITS.md) · [Configuración de cuentas](docs/cuentas-setup.md)

![Vista de la recepción, la caminadora y la zona de pesas en GymDream](docs/screens/codex-obras-tarde-novedades.png)

## Jugar en local

Abrí [game/project.godot](game/project.godot) con **Godot 4.7.2**, esperá a que termine la importación y pulsá **F5**. Podés jugar sin configurar una cuenta. Las máquinas, personajes, texturas, fuentes y sonidos que usa el juego están incluidos.

## Exportar para la web en Windows

Usá PowerShell y Node.js 22 o posterior desde la raíz del repositorio. El primer comando descarga Godot y las plantillas web desde la distribución oficial.

```powershell
node scripts/setup-godot.mjs
Expand-Archive -LiteralPath .tools/Godot_v4.7.2-stable_win64.exe.zip -DestinationPath .tools/godot
powershell -ExecutionPolicy Bypass -File scripts/build.ps1
node scripts/serve.mjs
```

Abrí [la demo local](http://127.0.0.1:8765/). Para usar Clerk y Supabase con tus propios servicios, seguí la [guía de cuentas](docs/cuentas-setup.md).

## Pruebas

Después de importar el proyecto, ejecutá las pruebas de Godot y del puente web de cuentas desde la raíz.

```powershell
.tools/godot/Godot_v4.7.2-stable_win64_console.exe --headless --path game --script res://tests/smoke.gd
node --test game/tests/web/gym-auth.test.mjs
```

## Recursos

Los [créditos](game/assets/CREDITS.md) identifican a los autores, las licencias y las adaptaciones de los recursos. Los scripts de generación de audio están en `scripts/` y `tools/`. Las migraciones de base de datos incluyen el esquema y las políticas de acceso, sin datos de jugadores.
