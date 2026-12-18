# Convenciones Compartidas

Fuente única de verdad para nomenclatura usada por más de una funcionalidad.
Si una convención cambia, editar **solo acá** — el resto de los documentos
deben referenciar este archivo, no duplicar las tablas.

## Tracks de stems (nombres en inglés, en el proyecto)
```
Drums
Bass
Guitar
Piano
Other
Vocals
```

## Tracks de voz separada (importer de MVSEP)
Nombres: `Vocals Lead` y `Vocals Back`, hijos del Stem Bus, debajo de `Vocals`
(que queda silenciado al crearlos). Los define la receta `vocal_split` de
`MvsepImporter_config.lua`. No son stems de la tabla siguiente: no tienen
snapshots `SN_*` propios (pendiente en `features/mvsep_importer.md`).

## Correspondencia: Track (inglés) ↔ Instrumento (español, usado en render) ↔ Snapshot

| Track (inglés) | Instrumento (español) | Snapshot protagonista | Snapshot "muted" (sin instrumento) |
|-----------------|-------------------------|--------------------------|--------------------------------------|
| Drums           | Batería                 | SN_Drums                 | SN_Drums_Muted                        |
| Bass            | Bajo                     | SN_Bass                  | SN_Bass_Muted                         |
| Guitar          | Guitarra                 | SN_Guitar                | SN_Guitar_Muted                       |
| Piano           | Piano                    | SN_Piano                 | SN_Piano_Muted                        |
| Other           | Otros                    | SN_Other                 | SN_Other_Muted                        |
| Vocals          | Voz                      | SN_Vocals                | SN_Instrumental *(excepción, nombre legado — caso "sin Voz")* |

Snapshot adicional: `SN_Base` = mix base (referencia, no protagonista de
ningún instrumento en particular).

**Nota:** `SN_Instrumental` no sigue el patrón `_Muted` porque ya existía con
ese nombre antes de definir la convención `_Muted`. Se documenta como
excepción deliberada, no se renombra.

## Nomenclatura de snapshots (regla general)
- Prefijo fijo: `SN_`
- Protagonista: `SN_<Track>` (nombre de track en inglés, sin espacios)
- Sin instrumento: `SN_<Track>_Muted`
- Separador: guion bajo (`_`), consistente con el prefijo.

## Nomenclatura de regiones de render = nombre de archivo final

Regla: **el nombre de la región es idéntico al nombre de archivo final**
(sin extensión). Esto es necesario porque el wildcard `$region` en el render
toma el nombre tal cual está escrito, sin transformación posible.

### Canción completa
```
🎵 Audio - Master (<Tonalidad> - <BPM> BPM)
🎵 Audio - <Instrumento> (<Tonalidad> - <BPM> BPM)
🎵 Audio - Sin <Instrumento> (<Tonalidad> - <BPM> BPM)
```
Ejemplo: `🎵 Audio - Bajo (G - 95 BPM)`, `🎵 Audio - Sin Batería (G - 95 BPM)`

### Por sección (fragmento con protagonista)
```
🎵 Audio - <Instrumento> - <Sección>
```
Ejemplo: `🎵 Audio - Bajo - Coro 1`

### Por sección (mezcla completa menos un instrumento)
```
🎵 Audio - Sin <Instrumento> - <Sección>
```
Ejemplo: `🎵 Audio - Sin Batería - Coro 1`

### Notas sobre estas regiones
- Estas regiones **no son la sección "limpia"** — incluyen el count-in previo
  más 1 segundo de padding de silencio al inicio y al final (ver
  `features/render_workflow.md`).
- Las secciones limpias (para navegación) se manejan con **markers** simples
  (o, alternativamente, regiones en un lane separado y oculto, gracias a la
  feature de region lanes de REAPER 7.76).

## Nombres de secciones (markers)
Nomenclatura estándar usada en el proyecto actual:
```
INTRO, VERSO 1, PRECORO, CORO 1, INTRO, VERSO 2, PRECORO, CORO 2, PUENTE, PRECODA, CODA
```
Nota: existe una nomenclatura alternativa abreviada usada en otros proyectos
(V1, V2, PC, C1, etc.) — pendiente de considerar un parser a futuro, no
bloqueante hoy.

## Track de letra (MusicState)
Nombre fijo: `🎤 Lyrics` (constante `DEFAULT_TRACK_NAME` en
`MusicStateLyrics_common_logic.lua`). Se descubre por nombre, sin distinguir
mayúsculas, y la letra vive en eventos lyric MIDI de sus items. No es un
track de stems: no pertenece al Stem Bus ni a la tabla de snapshots.
Contrato y publicación: `features/musicstate_lyrics.md`; ingreso y tab del
Helper: `features/musicstate_lyrics_helper.md`.

## Convención de nombres de scripts Lua (raíz del repo, `C:\dev\Rea-Nik\`)

Dos categorías, para poder distinguirlas a simple vista (y para poder
filtrar solo lo ejecutable si algún día se importa la carpeta al Action
List):

**Scripts ejecutables** (se registran en el Action List, se disparan desde
ahí o desde un footswitch MIDI): `Nik_<Dominio>_<Acción>.lua`
- `Nik_` fijo al principio — permite filtrar el catálogo propio en el
  Action List tipeando "nik".
- `<Dominio>` en PascalCase (`ReaPitchBus`, `TabCycle`, `StemFragment`...).
- `<Acción>` el verbo o qué hace (`Next`, `Read`, `SetSemitones`,
  `ToggleEnable`...).

**Módulos de soporte** (solo se cargan vía `dofile`, nunca se registran
como acción): `<Dominio>_common_logic.lua`, **sin** prefijo `Nik_` — así
quedan separados alfabéticamente de los ejecutables.

**Config en código** (valores que el coordinador edita a mano, sin UI):
`<Dominio>_config.lua`, también **sin** prefijo `Nik_`. Devuelve una
tabla (`return { ... }`), se carga con `dofile` y no contiene lógica.
Casos: `MonitorMix_config.lua`, `MidiNav_config.lua` (tolerancias y
comportamiento de las acciones de navegación; ver `features/midi_nav.md`),
`MvsepImporter_config.lua` (patrones de nombres de MVSEP y recetas de import;
ver `features/mvsep_importer.md`), `MusicStateKeys_config.lua` (atajos de
teclado del Helper, con los ids de binding como `<área>.<acción>`; ver
`features/musicstate_keys.md`), `MusicStateRoles_config.lua` (catálogo de
roles del proyecto y cuáles arrancan tildados; ver
`features/musicstate_helper.md`), `FxWindow_config.lua` (posición y tamaño de
la ventana flotante de cada VSTi; ver `features/fxwindow.md`),
`MidiEdit_config.lua` (opciones de las acciones de edición MIDI sobre la
selección; ver `features/midi_edit.md`) y `MidiGen_config.lua` (opciones y 
presets de las curvas de CC y pitch bend, del glissando y del pedal de sustain; ver `features/midi_gen.md`). 
Y `SubtitleExport_config.lua` (perfiles de estilo, efectos y formato de acordes
del SRT de armonía; ver `features/subtitle_export.md`). 
Y `VstiControl_<Vsti>_config.lua`, uno por VSTi (`VstiControl_ModoBass_config.lua`, 
`VstiControl_AmpleGuitar_config.lua`: controles, octavas y rangos propios de
cada VSTi; ver `features/vsti_control.md`).
Y `TempoTools_config.lua` (pre-roll por defecto, origen del tempo inicial (`init_source`), 
nombres de los tracks de click y count-in, parámetros del detector y del snap a
transientes, tolerancia del ancla del modo continuar, umbral de aviso del
downbeat fantasma y valores iniciales de la vista previa (beats internos, borrado
de los taps y seguimiento de la reproducción) y tope de distancia del repaso de
taps (`tapfix_*`), refresco de la vista previa (`refresh_*`) y paso del escaneo
(`scan_slice`); ver `features/tempo_tap.md`). 
Y `GainRide_config.lua` (ventana de análisis, umbrales de segmentación y de 
clasificación en sibilantes y plosivos, y parámetros del apply: topes de ganancia, 
rampas y offset por clase; vive dentro de `GainRide/`, el panel parte de estos 
valores y los ajustes los guarda por proyecto; ver `features/gain_ride.md`).

### Pendiente (no bloqueante)
Los scripts existentes de la familia `NikRemote_*` (`NikRemote_ReaPitch_*`,
`NikRemote_TabNext/Prev`) no siguen esta convención todavía (usan
`NikRemote_<Dominio>_<Acción>` en vez de `Nik_<Dominio>_<Acción>`).
Convención aplica de acá en adelante para scripts nuevos; evaluar rename de
los existentes en otra sesión, sin apuro.

**Otra excepción documentada:** `Nik_ImGui_Template.lua` (en
`Tests-Debug/ImGui/`) — `Template` no es una acción/verbo, no sigue
`Nik_<Dominio>_<Acción>` al pie de la letra. Detalle de la infraestructura
de testing de ImGui (módulos, workflow, gotchas del lenguaje) en
`02_IMGUI_LUA_NOTAS.md`; patrones y gotchas de ReaImGui para paneles nativos
en `08_REAIMGUI_PATTERNS.md`.

**Otra excepción documentada:** los wrappers de `VstiControl/`
(`Nik_VstiControl_<Vsti>.lua`): `<Acción>` es el nombre del VSTi y no un
verbo, porque hay un wrapper por VSTi que abre la UI con su config.

### Scripts de sonda y diagnóstico (`Tests-Debug/`)

Convención de acá en adelante, no retroactiva:

- **Sondas nuevas:** `Nik_<Dominio>_Probe<Qué>.lua` (ej.
  `Nik_MonitorMix_ProbeBus.lua`). El prefijo de dominio las agrupa junto a los
  scripts reales al filtrar el Action List. `Probe` = prueba exploratoria para
  entender el comportamiento de REAPER o de una API, no una acción de uso
  diario.
- **Familia existente:** `Nik_Test_<Algo>.lua` se mantiene tal cual para las
  pruebas ya hechas y para las que no pertenecen a ningún dominio.
- **Sin prefijo `Nik_`** (`diagnostico_*`, `test_*`): legado. No registrarlos en
  el Action List; renombrar solo si hace falta.
- **Reorganización futura:** si se ordena la carpeta, hacerlo con subcarpetas
  por dominio dentro de `Tests-Debug/` (precedente: `Tests-Debug/ImGui/`), y
  renombrar y mover en la misma pasada para re-registrar en el Action List una
  sola vez. El nombre de archivo es lo único que muestra el Action List, por
  eso el prefijo se conserva aunque la carpeta ya diga "Tests-Debug".

## Estructura de subcarpetas (raíz del repo, `C:\dev\Rea-Nik\`)

Cada dominio funcional vive en su propia subcarpeta, nombrada en PascalCase
igual que el `<Dominio>` usado en el naming de scripts ejecutables
(`Nik_<Dominio>_<Acción>.lua`), para que carpeta y prefijo de archivo queden
alineados a simple vista. El repo vive fuera de `%APPDATA%\REAPER` (ver
"Entorno de desarrollo" en `00_CONTEXTO_GENERAL.md`) — los scripts se
registran en el Action List apuntando directo a esta ruta, sin necesidad de
vivir bajo `Scripts\` del resource path de REAPER:

```
C:\dev\Rea-Nik\
├── _Shared/ módulos *_common_logic.lua consumidos por más de un dominio, o genéricos pensados para reuso entre UIs
├── RemoteControl/ control remoto web (poll, tabs, playrate, ReaPitch remoto)
├── ReaPitchBus/ panel nativo ReaImGui de ReaPitch
├── MvsepImporter/ importador de stems desde MVSEP
├── MusicState/ Helper ReaImGui (armonía, cues, roles) y publicación a ExtState
├── MonitorMix/ mezcla de monitoreo por músico (filtro de tracks, bus y sends de monitoreo)
├── MidiNav/ acciones de navegación en el MIDI Editor (cursor, gaps, CC, selección de notas y de CC, foco entre ventanas)
├── MidiEdit/ acciones de edición MIDI sobre la selección (alinear notas, mover CC al cursor, rasguido de acordes)
├── MidiGen/ generación de eventos MIDI nuevos: curvas de CC y pitch bend, glissando de teclado y pedal de sustain
├── RenderWorkflow/ generación de regiones + batch render
├── TempoTools/ utilidades de tempo/compás y mapeo de tempo por taps (taps, plan de tempo, aplicación, snap a transientes y su vista previa ReaImGui, repaso de taps con atajos, lista de revisión de la segunda pasada; ver `features/tempo_tap.md`)
├── ProjectFolder/ abrir carpetas del proyecto (raíz, Media, Render) desde el Action List y juntar en Media\Samples los archivos que usan los FX
├── ProjectPack/ zip con clave de las carpetas de proyecto: acción de lote de REAPER (`Nik_ProjectPack_*.lua`) y menú contextual de Windows (`.bat`, `.vbs` y `.reg`, que no siguen `Nik_<Dominio>_<Acción>`)
├── FxWindow/ posición y tamaño de la ventana flotante de un VSTi según config, para la captura de OBS
├── SubtitleExport/ SRT con la armonía del proyecto, para quemar en los videos de piano de KeySight
├── MusicVideo/ pipeline de videos de instrumento y letra: escenas de OBS, máscaras, CSS de los Browser Source y fades con ffmpeg (`.bat`, `.ps1` y archivos de OBS, no scripts de REAPER: no siguen `Nik_<Dominio>_<Acción>`)
├── VstiControl/ UI ReaImGui que inserta keyswitches y curvas CC de un VSTi en el MIDI Editor activo, con un config por VSTi (wrappers `Nik_VstiControl_<Vsti>.lua`)
├── GainRide/ riding de ganancia por nivel de audio: puntos del envelope Pre-FX según el audio de los items (fuente, análisis, segmentación en piezas con clase, escritura con rampas y panel ReaImGui)
├── ABPair/ alternar por solo entre dos tracks (par guardado en el proyecto)
├── AutoColor/ auto-color de tracks
├── StemFragment/ captura/UI de fragmentos de stem
├── Tests-Debug/ scripts de diagnóstico y prueba (sin dominio propio)
├── web/ control remoto web y prompter de MusicState, servidos como `reaper_www_root` (vía junction)
└── _docs/ documentación del proyecto (este archivo y los demás `.md`)
```

`_Shared/` lleva el prefijo `_` para ordenar primero en el explorador y para
poder excluirla fácilmente si algún día se importa la carpeta completa al
Action List (no contiene scripts ejecutables, solo módulos).

Un módulo entra a `_Shared/` cuando lo consume más de un dominio (ejemplos,
no inventario: el inventario es la carpeta; hoy: `StemBus_common_logic.lua` y 
`ReaPitchBus_common_logic.lua`, usados por `RemoteControl/` y por `ReaPitchBus/`; 
`StemBus_common_logic.lua` también por `MvsepImporter/`), o cuando es genérico y 
está pensado para reusarse entre UIs de dominios distintos aunque hoy lo consuma 
uno solo (`ImGuiInputCommit_common_logic.lua`, patrones de input; 
`ImGuiHostFocus_common_logic.lua`, foco del teclado entre una ventana ReaImGui y 
REAPER; `ImGuiConfirmModal_common_logic.lua`, ciclo de vida de un modal de 
confirmación: patrones de ReaImGui, hoy solo en el Helper de `MusicState/`; 
`ImGuiButtonStyle_common_logic.lua`, estilo semántico de botones por tipo, hoy en 
las tabs del Helper y en los paneles de Strum (`MidiEdit/`) y de curvas y glissando 
(`MidiGen/`), en la vista previa del snap y en el panel de la lista de revisión (`TempoTools/`) 
y en el panel de GainRide (`GainRide/`); `ImGuiEditorFocus_common_logic.lua`, 
devolución del foco a una ventana (un MIDI Editor o la principal de REAPER) tras 
interactuar con un panel; `MusicTranspose_common_logic.lua`, port a Lua
de `nikTranspose`: transposición de acordes y tonalidad, hoy solo en `SubtitleExport/`; 
`FolderView_common_logic.lua`, vista de Explorer de una carpeta y PowerShell sin 
ventana, hoy en `ProjectFolder/` y `ProjectPack/`; `ProjectPaths_common_logic.lua`, 
rutas de un proyecto, y `ProjectSamples_common_logic.lua`, recolección de samples 
de sus FX, también por ambos). Un módulo usado por un solo dominio se queda dentro 
de la carpeta de ese dominio (ej. `ActiveProject_common_logic.lua`, 
`ProjectTabs_common_logic.lua` y `MarkerBars_common_logic.lua` viven dentro de 
`RemoteControl/`, y `MusicStateBridge_common_logic.lua` y `MusicStateRowInputs_common_logic.lua` 
dentro de `MusicState/`, y `MidiNav_common_logic.lua`, `MidiNavGap_common_logic.lua` y 
`MidiNavSelect_common_logic.lua` dentro de `MidiNav/`, no en `_Shared/`, porque 
solo los consume ese dominio).

**Importante:** mover o renombrar un script ya registrado en el Action List
(o mapeado a un footswitch MIDI) invalida su Command ID — hay que sacarlo
de la lista y volver a hacer "Load ReaScript" desde la ubicación nueva.
Esto es aparte de git; git solo versiona el archivo, no el registro interno
de REAPER.

## Patrón de módulos de lógica compartida (`dofile`)

Para centralizar lógica usada por más de un script (evitar copiar/pegar
funciones idénticas en cada uno), el patrón es `dofile` con ruta resuelta
en base al propio archivo — no `require` (depende de `package.path`, que
no apunta a la carpeta del script por defecto en el contexto de REAPER):

```lua
local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Modulo = dofile(script_dir .. "NombreDelModulo_common_logic.lua")
```

Esto resuelve la ruta absoluta del script que lo invoca sin importar desde
dónde se dispare (Action List, footswitch MIDI, etc.).

Cuando el módulo vive en la misma carpeta que quien lo consume, la ruta es
directa. Cuando el módulo vive en `_Shared/` (consumido por más de un
dominio), los scripts consumidores suben un nivel en la ruta relativa:

```lua
local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local StemBus = dofile(script_dir .. "../_Shared/StemBus_common_logic.lua")
```

Cada módulo expone una tabla (`local M = {}` ... `return M`), nunca
funciones/variables sueltas en el entorno global, para no contaminar el
namespace de los scripts que lo cargan.

Caso implementado: `StemBus_common_logic.lua` (discovery genérico del Stem
Bus y sus tracks hijos) + `ReaPitchBus_common_logic.lua` (específico de
ReaPitch, consume el módulo anterior). Ambos viven en `_Shared/`, consumidos
por `RemoteControl/NikRemote_ReaPitch_Read/SetSemitones/ToggleEnable.lua` y
por `ReaPitchBus/Nik_ReaPitchBus_Knob.lua` (ver `03_PANEL_REAPITCH_KNOB.md`).

## Clonar elementos DOM con `id` (control remoto web, JS)

Regla general, no específica de un dominio: **todo `cloneNode(true)` de un
elemento HTML/SVG que tenga `id` debe limpiar ese `id` (`removeAttribute
("id")`) antes de insertar el clon en el documento**, salvo que el clon
vaya a reemplazar por completo al original.

Motivo: `document.getElementById()` devuelve siempre el **primer** match
en orden de documento. Un clon con el mismo `id` que su plantilla, una vez
insertado, puede terminar antes que la plantilla en el DOM — a partir de
ahí, cualquier código que siga buscando la plantilla por
`getElementById()` empieza a recibir el clon en su lugar (con el estado
que ese clon tenga en ese momento), de forma silenciosa y sin error en
consola. Caso en el proyecto: templates `trackRow1Svg`/`trackRow2Svg`/
`trackSendSvg` de `core/wwr-dispatch.js` (ver
`features/remote_control_ui.md` §3).

Aplica a cualquier patrón de clonado de templates por instancia (tracks, 
sends, o UI repetida en otros paneles), no solo a ese caso.

## FLIP de texto con cambio de tamaño (animación por `transform`)

Regla general para animar un nodo de texto que cambia de posición **y** de
tamaño de fuente (tira de acordes y fila de sección del prompter, futuras
UIs de lyrics; cualquier UI web del proyecto): técnica FLIP — medir antes,
mutar el DOM, medir después, disfrazar con `transform` sin transición, un
solo flush por lote, soltar en el frame siguiente — animando solo
`transform`/`opacity`, nunca `font-size`/`flex-basis` (fuerzan layout por
frame).

- **Escala uniforme** derivada del alto de los rects
  (`s = alto_antes / alto_después`), no `scaleX`/`scaleY` por separado por
  el ratio de rects: el alto sigue al `font-size`, pero el ancho depende de
  flex/contenido y deforma el texto.
- **Alinear por centros** (`translate` entre centros de rect +
  `transform-origin: 50% 50%`), no por esquina: los textos están centrados
  en cajas de ancho distinto.
- **Guard:** si algún rect mide alto 0 (nodo vacío), no aplicar transform.
- Implementaciones: `nikInstrumentistaShiftChordSlots` (la técnica; ver
  `features/musicstate_instrumentista.md` §2) y `nikMsSectionRowShift`
  (`musicstate-ui/shared/ms-section-row.js`; escala uniforme por centros;
  ver `features/musicstate_shared_ui.md`).

## Patrón de módulos JS de puro cálculo (wrapper de objeto único)

Convención nueva — no retroactiva, no implica reescribir `state.js` ni
otros archivos existentes que usan variables/funciones sueltas en global
scope. Aplica de acá en adelante para módulos JS nuevos que sean **puro
cálculo** (sin estado propio, sin dependencia de DOM): en vez de N
funciones sueltas en global scope, se agrupan en un único objeto global:

```js
var nikNombreDelModulo = {
    funcionUno: function(args) { ... },
    funcionDos: function(args) { ... }
};
```

Motivo: mantiene el criterio ya usado en todo el control remoto (sin
bundler, sin `import`/`export`, orden de carga vía `<script>` tags — ver
`core/state.js`), pero evita ensuciar el global scope con un nombre por
función a medida que el proyecto escala. Paralelo del lado Lua: `dofile`
+ `local M = {}` ... `return M` (ver "Patrón de módulos de lógica
compartida" más arriba en este documento) — mismo espíritu, mecanismo
distinto porque el contexto de carga es distinto (Lua resuelve ruta
relativa bajo demanda; JS depende de que el script tag ya se haya cargado
antes en el documento).

Casos implementados:
- `nikTranspose` (`core/music-transpose.js`) — transposición de
  tonalidad/acordes para la feature MusicState (ver
  `features/musicstate_client.md` §2).
- `nikBeat` (`musicstate-ui/shared/ms-beat.js`) — pulso por compás y
  distancia al próximo evento de armonía para el indicador de pulso del
  prompter de instrumentista (ver `features/musicstate_instrumentista.md`
  §3).

## Comentarios de código y referencias a docs

- El código no cita secciones de docs (ni número ni título): se desfasan
  con cada reorganización y nadie las revisa desde el código. El comentario
  explica por sí mismo el porqué.
- Tampoco cita historia (sesiones, pasos, "cerrado en…") ni docs
  archivados: eso vive en git.
- La relación es de una sola vía: los docs citan código, el código no cita
  docs (ni siquiera por nombre de archivo).
- Los docs sí citan código (archivos, funciones, constantes): es lo que se
  mantiene con un grep al renombrar.
- Al tocar un archivo con citas viejas, se limpian ahí mismo; no hay barrido
  masivo.
- Los comentarios no hacen afirmaciones temporales ("todavía no existe",
  "pendiente", "por ahora"): caducan sin que nadie lo note. Lo pendiente va
  en la sección de pendientes de un doc.