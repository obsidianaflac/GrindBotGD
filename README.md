# GD Grind Macro (AutoHotkey v2)

Macro modular para automatizar un ciclo de grind en Geometry Dash (con Instant Complete activo). Sin librerías externas: solo `PixelSearch`, `PixelGetColor`, `Click`, `Send`, `IniRead`, `SetTimer`.

## Archivos

| Archivo | Función |
|---|---|
| `main.ahk` | Lógica principal |
| `config.ini` | Coordenadas, regiones, colores y tiempos |

## Requisitos

- Windows + [AutoHotkey v2](https://www.autohotkey.com/)
- Geometry Dash en la pantalla **Online Levels**
- Si GD corre como administrador, ejecutar el script como administrador

## Uso

1. Abrir GD en la lista de niveles.
2. Ejecutar `main.ahk`.
3. `F2` sobre cada botón/región para calibrar (copia `X, Y, 0xRRGGBB` al portapapeles) y pegar en `config.ini`.
4. `F8` inicia / pausa al instante. Al reanudar, el ciclo empieza en el paso 1: dejar el juego en la lista.

## Calibración

- Coordenadas relativas al **área cliente** de la ventana de GD (base 1920x1080).
- Regiones = `x1,y1,x2,y2`: usar `F2` en esquina superior izquierda e inferior derecha.
- Los colores por defecto son aproximados: recalibrar con `F2` y ajustar `ColorVariation`.
- Mantener las regiones pequeñas para evitar falsos positivos con decoraciones de niveles.

## Flujo

1. Lista → clic en Get it / View del nivel 1.
2. Espera botón Play verde.
3. Like/Dislike → pulgar arriba.
4. Rate Stars → botón `10` → verifica cara Demon → Submit.
5. Play.
6. Espera `Level Complete!` → botón menú.
7. `Esc` (o flecha verde) → lista.
8. Repite 1–7 con el nivel 2.
9. Refresh → espera → scroll abajo → scroll arriba → reinicia.

Nota: en el modal Rate Stars la cara solo es indicador (se vuelve Demon al elegir `10`). El script hace clic en `10` y confirma la cara roja en su región. `ClickDemonFace=1` añade clic sobre la cara.

## Manejo de errores

Un `SetTimer` vigila el modal `ERROR: Level download failed`: fondo azul oscuro + botón OK verde, ambos en regiones acotadas. Al detectarlo: interrumpe el flujo → OK → 1 s → `Esc` → cooldown (`ErrorCooldownMs`, 20000 por defecto) → Refresh → reinicia desde el paso 1.

Si una espera supera su timeout, el macro se pausa con aviso en lugar de seguir clicando a ciegas.

## Recuperacion y log

Ante un timeout el macro no pausa: registra el fallo, vuelve a la lista (Esc, o OK si hay modal ERROR) y reinicia el ciclo. Tras `MaxConsecutiveFails` fallos seguidos sin completar un ciclo, pausa con aviso.

Todo queda en `gd_macro.log` junto al script (ciclos OK, fallos y pausas con hora). `F3` muestra que detecta ahora mismo: ListHeader, PlayGreen, ErrorBg, ErrorOk.

## Aviso

Uso bajo tu propio riesgo. Automatizar el juego y votar/calificar en masa puede ir contra las reglas de los servidores; un delay no garantiza nada.
