# Marcas de GymDream

Todas las marcas son **ficticias y originales**: no representan fabricantes reales y sus emblemas son figuras geométricas propias. Los logotipos se generan con [brand_logos.gd](../game/tools/brand_logos.gd) a partir de los datos de [brands.gd](../game/scripts/brands.gd) y se guardan como insignias de 512 × 128 px con fondo transparente en `game/assets/brands/`. La tipografía es Fredoka (OFL), la misma de la interfaz.

| Marca | Logo | Emblema | Placa · texto · acento | Máquinas |
|---|---|---|---|---|
| kora | ![kora](../game/assets/brands/kora.png) | Aro con un punto | `#f2ead8` · `#2f3d3a` · `#48978c` | Bicicleta Kora Inicio |
| NEXO | ![nexo](../game/assets/brands/nexo.png) | Dos nodos unidos | `#34413f` · `#eef0e6` · `#7fc0cf` | Bicicleta Nexo Urban |
| Vértice | ![vertice](../game/assets/brands/vertice.png) | Dos cumbres | `#f2ead8` · `#33403e` · `#d98671` | Bicicleta Vértice Pro |
| ASTER | ![aster](../game/assets/brands/aster.png) | Estrella de cuatro puntas | `#2b3433` · `#f3e0ac` · `#e0b45f` | Bicicleta Aster Élite |
| marea | ![marea](../game/assets/brands/marea.png) | Dos olas | `#eaf1ec` · `#29433f` · `#3fa7a0` | Remo Aire |
| SENDA | ![senda](../game/assets/brands/senda.png) | Doble flecha de avance | `#3a4644` · `#f4ece0` · `#ec8d72` | Caminadora |
| Roble | ![roble](../game/assets/brands/roble.png) | Disco hexagonal | `#efe3cc` · `#394634` · `#a5784b` | Banca y estante de mancuernas |
| sorbo | ![sorbo](../game/assets/brands/sorbo.png) | Gota | `#f6f3ea` · `#24525a` · `#4aa9b4` | Expendedora de bebidas |
| crujo | ![crujo](../game/assets/brands/crujo.png) | Galleta mordida | `#fbefd9` · `#5a3a2a` · `#dc9a3a` | Expendedora de snacks |

Las marcas en minúscula usan placa redonda; las de mayúsculas, placa de esquinas suaves.

## Dónde aparecen

- **Bicicletas:** una insignia a cada lado del carenado y una consola con pantalla de brillo bajo. Por gama se suman piezas: Nexo agrega bidón en el soporte, Vértice tapizado del color de la marca y tapas mate en el volante de inercia, y Aster líneas doradas en el carenado y la pantalla más grande.
- **Caminadora:** insignia en los dos rieles laterales.
- **Remo:** insignia sobre el riel, detrás del asiento.
- **Banca:** insignia a cada lado del tapizado.
- **Estante de mancuernas:** insignia vertical en el poste. Ahora tres pares cuelgan de los ganchos y uno queda en el piso a cada lado.
- **Expendedoras:** insignia sobre el vidrio y una más grande en el costado.
- **Catálogo:** cada tarjeta de máquina muestra el logo arriba a la derecha.

Las insignias son planos con material mate (sin brillo ni emisión) que comparten una textura por marca, con mipmaps para que se lean de lejos. Las nueve texturas ocupan unos 2,4 MB sin comprimir en memoria de video.

## Cambiar una marca

1. Editar el nombre, emblema o colores en `brands.gd`.
2. Regenerar los logos con una ventana (sin `--headless`):

   ```powershell
   & .\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path game --script res://tools/brand_logos.gd
   ```

3. Volver a importar el proyecto y revisar los primeros planos:

   ```powershell
   & .\.tools\godot\Godot_v4.7.2-stable_win64_console.exe --path game --resolution 900x700 --script res://tools/brand_views.gd -- "$PWD\docs\screens" marcas
   ```

Capturas: [Kora](screens/marcas-bici-kora.png) · [Nexo](screens/marcas-bici-nexo.png) · [Vértice](screens/marcas-bici-vertice.png) · [Aster](screens/marcas-bici-aster.png) · [Caminadora](screens/marcas-caminadora.png) · [Remo](screens/marcas-remo.png) · [Banca](screens/marcas-banca.png) · [Mancuernas](screens/marcas-pesas.png) · [Bebidas](screens/marcas-bebidas.png) · [Snacks](screens/marcas-snacks.png) · [Catálogo](screens/marcas-catalogo.png) · [En el gimnasio](screens/marcas-en-el-gimnasio.png)
