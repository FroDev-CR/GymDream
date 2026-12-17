# Créditos de assets

| Asset | Ruta | Autor | Licencia | Fuente |
|---|---|---|---|---|
| Outfit (interfaz, variable) | assets/fonts/Outfit.ttf | The Outfit Project Authors | SIL Open Font License 1.1 (ver assets/fonts/Outfit-OFL.txt) | https://github.com/google/fonts/tree/main/ofl/outfit |
| Fredoka (fuente variable) | assets/fonts/Fredoka.ttf | The Fredoka Project Authors | SIL Open Font License 1.1 (ver assets/fonts/OFL.txt) | https://github.com/google/fonts/tree/main/ofl/fredoka |
| Logotipos de marcas ficticias (kora, NEXO, Vértice, ASTER, marea, SENDA, Roble, sorbo, crujo) | assets/brands/*.png | Creados para GymDream con tools/brand_logos.gd; la tipografía es Fredoka | Originales del proyecto; Fredoka bajo SIL OFL 1.1 | docs/marcas.md |
| Game Icons (20 íconos: flechas de planta, cerrar, construir, catálogo, estilos, pausa, velocidad, girar, vender, deshacer, reparar, reiniciar, confirmar, meta, trofeo, medalla, aviso) | assets/icons/*.png | Kenney Vleugels (kenney.nl) | CC0 1.0 (ver assets/icons/LICENSE-kenney.txt) | https://kenney.nl/assets/game-icons |
| Low Poly Gym Set (caminadora, bicicletas con bielas y pedales, remo, banca, press de banca con barra y discos, estante horizontal de mancuernas, estante, pesas, planta decorativa y pantalla mural; `palette_soft.png` es una adaptación de la paleta) | assets/models/vnb/*.fbx, assets/models/vnb/*.png | VNB (Leo) | CC BY 4.0; atribución requerida (ver assets/licenses/vnb-gym-readme.txt) | https://vnbp.itch.io/low-poly-gym-set |
| Wood Floor 051 (piso de madera de la recepción) | assets/floors/WoodFloor051_* | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/view?id=WoodFloor051 |
| Rubber 004 (piso de goma de la zona de máquinas) | assets/floors/Rubber004_* | ambientCG (Lennart Demes) | CC0 1.0 | https://ambientcg.com/view?id=Rubber004 |
| Vending Machine (expendedora de bebidas y snacks; bebidas.png y snacks.png adaptan los tonos dorados de su textura original; se agregan productos) | assets/models/vending/vending_machine.glb | J-Toastie | CC BY 3.0; atribución requerida (ver assets/licenses/jtoastie-vending-CC-BY-3.0.txt) | https://poly.pizza/m/ZhziWexNWk |
| Ultimate Modular Men (clientes y recepcionista: casual, beach, hoodie, punk; se repintan ropa, piel y pelo y se ajustan las poses) | assets/models/quaternius/{casual,beach,hoodie,punk}.glb | Quaternius (quaternius.com) | CC0 1.0 (ver assets/licenses/quaternius-characters-CC0.txt) | https://poly.pizza/m/kZ3DmIoGip, https://poly.pizza/m/DojKLcO34E, https://poly.pizza/m/gKLBoRsyKe, https://poly.pizza/m/BTALZymknF |
| Ultimate Modular Women (clientas: woman-a; se repintan ropa, piel y pelo y se ajustan las poses) | assets/models/quaternius/woman-a.glb | Quaternius (quaternius.com) | CC0 1.0 (ver assets/licenses/quaternius-characters-CC0.txt) | https://poly.pizza/m/qJ2gsTUBHL |

| 20 efectos de edición, materiales, compras, recepción y expendedoras | assets/audio/club/*.wav | Originales de GymDream, sintetizados con tools/sonidos_club.py | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Síntesis local sin muestras externas. |
| Música de fondo «Pasos de luz» (deep house, 120 BPM), ambiente, pasos, motor, pedales, remo, pesas, moneda, botón, meta, nivel y colocar | assets/audio/*.wav | Originales de GymDream, sintetizados por scripts/synthesize-gym.py | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Síntesis local, sin muestras externas. |

## Bibliotecas web de cuentas

Se cargan en el navegador solo cuando hay claves configuradas (ver docs/cuentas-setup.md); no se incluyen en el repositorio.

| Biblioteca | Uso | Autor | Licencia | Fuente |
|---|---|---|---|---|
| ClerkJS 6 y Clerk UI 1 | Inicio de sesión y registro (desde el Frontend API de la aplicación de Clerk) | Clerk, Inc. | MIT | https://github.com/clerk/javascript |
| supabase-js 2.120.0 | Partida en la nube (desde jsDelivr) | Supabase, Inc. | MIT | https://github.com/supabase/supabase-js |

El cielo, los elementos geométricos restantes, las caritas de ánimo, el shader de ropa y los ajustes de color son propios del proyecto.

La insignia del club, la moneda, los letreros y las ilustraciones de cosméticos de la interfaz son dibujos originales de GymDream ([CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)), generados en Godot por `scripts/club_art.gd`.

Los mapas de mármol, laja, fresno, estuco, prado, metal satinado, sarga y banda de rodadura de `acabados/` son originales de GymDream ([CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)). Se preparan en Godot con `tools/hornear_acabados.gd`. También son originales CC0 los gráficos SVG de Sorbo, Crujo, el panel de ventilación y la rejilla del remo, y el adoquín de `scripts/room.gd`. Los bancos, el mostrador, los marcos y las escaleras reutilizan Wood Floor 051 de ambientCG.

La fachada superior, la losa con su hueco y baranda y las escaleras son geometría original de GymDream (CC0 1.0), creada en `scripts/upper_storey.gd`. El entablado comparte el material Wood Floor 051 acreditado arriba.

Los detalles de fachada, las jardineras, el paso peatonal, la señal y los vehículos del parqueo son originales de GymDream (CC0 1.0). Reutilizan los materiales y la fuente acreditados arriba.

Compacto y familiar de la avenida y del estacionamiento (modelos originales de GymDream, CC0 1.0, `models/barrio/`). Comparten acabados y materiales del club.

### Fuerza y poleas

Las bancas A, C y D, torres E 1–5, rodillos, Smith, soporte, brazos de pec deck, barras de polea, barra EZ, pesa rusa y textura de pantalla proceden de [Low Poly Gym Set de VNB (Leo)](https://vnbp.itch.io/low-poly-gym-set), CC BY 4.0. Se ajustaron la escala uniforme, los materiales, el montaje y los puntos de giro. Las plataformas, los cables, las guías y los apoyos adicionales son originales de GymDream.
