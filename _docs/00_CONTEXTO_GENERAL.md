# Contexto General — Proyecto REAPER Practice Rig / Stems Player

## Setup técnico
- REAPER v7.82
- SWS/S&M Extensions
- Windows 10

## Entorno de desarrollo
Repo real (`.git`, historial completo) vive en `C:\dev\Rea-Nik\`, **fuera**
de `%APPDATA%\REAPER` — decisión tomada para resolver dos problemas a la
vez: categorías cortas en ReaPack (`reapack-index` deriva la categoría de
la ruta relativa a la raíz del repo — con el repo afuera, las carpetas de
dominio quedan directamente en la raíz, sin el prefijo `Scripts/Custom/`
de antes) y una raíz de repo real abierta en VS Code (el workspace viejo
abría subcarpetas sueltas vía `.gitignore` allow-list, lo cual rompía el
refresh automático de extensiones como GitGraph).

Estructura de carpetas: ver "Estructura de subcarpetas" en
`01_CONVENCIONES.md`. Además de esas carpetas, la raíz del repo tiene
`Rea-Nik.code-workspace`, y `web\` es el contenido servido como
`reaper_www_root`.

Los scripts Lua **no** requieren estar físicamente bajo `Scripts\` del
resource path de REAPER — el Command ID se asigna según dónde REAPER
encuentra el archivo al registrarlo ("Load ReaScript..."), sin importar
la ubicación. Se registran directo contra `C:\dev\Rea-Nik\<Dominio>\...`.

`web\` sí necesita vivir en una ruta fija (`reaper_www_root`, requerida
por el servidor web embebido de REAPER) — se resuelve con un **junction**:

```
%APPDATA%\REAPER\reaper_www_root → (junction) → C:\dev\Rea-Nik\web
```

Creado con `New-Item -ItemType Junction` (no symlink — no requiere admin
en Windows 10). Transparente para REAPER: lee/escribe como si fuera una
carpeta normal.

**Importante:** el Command ID de cada script es específico de esta PC de
dev — no tiene relación con el Command ID que un script recibe en una PC
de destino tras un deploy vía ReaPack (ver `05_REAPACK_DEPLOY.md`), ya
que ReaPack instala en `Scripts\Rea-Nik\<categoría>\...`, una ruta
distinta. Son independientes por diseño, no hay sincronización posible
entre ambos.

## Modo de trabajo (aplica a toda sesión de scripting/documentación)
- Resolver por pasos, esperando confirmación antes de avanzar al siguiente.
- Advertir antes de escribir más de 300 líneas de código.
- Al debuguear o modificar código existente: **no regenerar archivos completos**.
  Entregar diffs en formato listo para buscar/copiar/pegar. El bloque de código
  debe contener solo el código a buscar y reemplazar, sin comentarios extra
  dentro del bloque.
- Desarrollo iterativo y modular: construir y testear en etapas, no de una vez.
- Conversaciones en español.

## Propósito general del proyecto
Flujo de trabajo centrado en un proyecto plantilla ("Practice Rig - Stems
Player") para transformar canciones separadas en stems (Drums, Bass, Guitar,
Piano, Other, Vocals) en pistas de práctica: renders de secciones específicas
con combinaciones de stems adaptadas (un instrumento protagonista, o la mezcla
completa menos un instrumento), incluyendo un count-in de metrónomo grabado en
el archivo final.

## Mapa del ecosistema de funcionalidades

Cada funcionalidad tiene su propio doc en `features/`, pero todas comparten
las convenciones de `01_CONVENCIONES.md`. Relación entre ellas:

```
MVSEP Importer  →  llena el folder "Stem Bus" con los 6 stems
                         │
                         ▼
                Sistema de Snapshots (SN_*)
                (ya implementado, script custom)
                         │
                         ▼
                Render Workflow
        (regiones nombradas + count-in + preset)
                         │
                         ▼
        Batch Script (EN DESARROLLO)
   vincula región ↔ snapshot ↔ render automático
```

Funcionalidades independientes (no articulan directamente con el flujo de
render, pero conviven en el mismo proyecto/entorno):
- **Auto-color system**: colorea tracks por familia de instrumento.
- **Tempo mapping / ReaBeat**: detección de tempo y corrección de mapa de
  tempo para intros atípicas.
- **TempoTap (mapeo de tempo por taps)**: se toca el pulso con dos teclas (beat y
  downbeat) y un script convierte los markers en tempo markers, desplaza stems y
  taps tras el count-in y ajusta el click. Un snap con vista previa ReaImGui 
  alinea los taps a los ataques del audio. Acciones de atajo para repasar los taps
  contra los transientes (ir al tap, mover al cursor, selector de stems) y saltar
  solo entre los marcados por la vista previa. Al aplicar arma una lista de 
  revisión de los puntos sin respaldo de un ataque, con acciones y panel para la
  segunda pasada. Ver `features/tempo_tap.md`.
- **Panel ReaPitch (Stem Bus)**: control nativo de semitonos ReaPitch vía
  ReaImGui, ver `03_PANEL_REAPITCH_KNOB.md`.
- **A/B de tracks (ABPair)**: alterna por solo entre dos tracks (ej. MIDI
  corregido vs WAV original) con un atajo, también desde el Piano Roll. El
  contrato vive en el encabezado de los scripts; hoy solo uso local.
- **Control remoto web**: interfaz HTML para controlar REAPER desde el
  celular en ensayos (transporte, faders, markers, playrate, semitonos
  ReaPitch), ver `features/remote_control.md`.
- **MusicState (armonía, cues, prompter y letra)**: el Helper (ReaImGui)
  carga los datos musicales por proyecto y UIs web de celular (prompter
  de instrumentista, UI de cantante) los muestran sincronizados con el
  transporte. Punto de entrada e índice de docs de la feature:
  `features/musicstate_data_model.md`. Qué adjuntar según la tarea:
  sección "Qué adjuntar según la tarea (MusicState y Monitor Mix)", al
  final de este doc.
- **Monitor Mix (monitoreo por músico)**: mezcla personal del baterista
  (a futuro, de otros músicos) por un bus hacia el par de salidas
  secundario de la placa, con interfaz web propia y una capa PA en el
  remoto principal para cortar tracks del PA sin alterar esa mezcla. Ver
  `features/monitor_mix.md` (ruteo, filtro y datos),
  `features/monitor_mix_ui.md` (interfaz) y `features/monitor_mix_pa.md`
  (capa PA).
- **MidiNav (navegación en el MIDI Editor)**: acciones one-shot para asignar
  a atajos (cursor por gaps, compases y eventos CC, selección de notas y de
  CC, foco entre la ventana principal y el MIDI Editor). Sin UI, con config
  en código. Ver `features/midi_nav.md`.
- **MidiEdit (edición MIDI sobre la selección)**: acciones one-shot que
  modifican lo seleccionado (igualar inicios y finales de un acorde, mover
  CC al cursor) y un rasguido de acordes con panel ReaImGui (presets de
  tiempo y dinámica). Se combinan con las de selección de MidiNav. Config
  en código. Ver `features/midi_edit.md`.
- **MidiGen (generación de eventos MIDI)**: scripts que crean eventos nuevos
  en el MIDI Editor. Un panel para dibujar curvas de CC y pitch bend
  (campana, rampas, osciladores y bends en tres etapas) sobre una time
  selection o las notas seleccionadas, y un panel de glissando de teclado
  (teclas blancas o negras, gesto de pulgar o de palma) entre dos notas, hacia
  una nota o sobre una time selection, y un panel del pedal de sustain (CC64)
  que levanta y vuelve a bajar el pedal con los acordes o los compases (con
  medio pedal, y presionar o soltar en el cursor), cada uno con su one-shot.
  Config en código. Ver `features/midi_gen.md`.
- **FxWindow (ventana flotante de VSTi para grabar en OBS)**: acomoda la
  ventana flotante de un VSTi según un config por nombre de FX, para que el
  recorte de la captura de OBS caiga siempre igual en cualquier proyecto.
  Requiere JS_ReaScriptAPI. Ver `features/fxwindow.md`.
- **SubtitleExport (subtítulos de armonía para videos de piano)**: genera un
  SRT con la armonía del proyecto (transpuesta si hay ReaPitch), recortado al
  item MIDI seleccionado, para quemarlo con Subtitle Edit sobre el video de
  KeySight. Estilo por perfil (posición, fuente, color, efectos). Ver
  `features/subtitle_export.md`.
- **ProjectFolder (carpetas del proyecto y samples)**: abre la raíz, Media o
  Render del proyecto activo desde el Action List y copia a `Media\Samples` los
  archivos que usan los FX (sample del Count In), para que viajen en el zip de la
  sala. Ver `features/project_folder.md`.
- **ProjectPack (zip con clave para la sala)**: comprime con clave las carpetas de
  proyecto para subirlas a Drive, en lote desde las pestañas abiertas de REAPER o
  con una acción de menú contextual de Windows. Ver `features/project_pack.md`.
- **MusicVideo (videos de instrumento y letra)**: pipeline para grabar videos de
  práctica de VSTi sin equivalente a KeySight (MODO Bass, Ample Guitar) y de letra:
  OBS compone la escena (captura del plugin con recorte y máscara, fondo y la UI de
  acordes o de letra como Browser Source), el audio entra por ReaRoute y `ffmpeg`
  agrega los fades. Herramienta de escritorio, no script de REAPER. Ver
  `features/music_video.md`.
- **VstiControl (keyswitches y curvas CC por VSTi)**: UI ReaImGui que inserta en
  el MIDI Editor activo keyswitches y curvas de CC o pitch wheel de un VSTi
  (hoy MODO Bass 2 y Ample Guitar), según el cursor y la selección de tiempo o
  de notas. Los controles de cada VSTi salen de un config propio. Ver
  `features/vsti_control.md`.
- **GainRide (riding de ganancia por nivel de audio)**: crea los puntos del
  envelope Volume (Pre-FX) de un track a partir del nivel real de sus items (items
  seleccionados, tracks seleccionados o time selection), con piezas por silencios,
  cambios de nivel y clase (voz, sibilante, plosivo), rampas y offsets por clase. Un
  panel ReaImGui ajusta los parámetros con vista previa (regiones y curva de nivel y
  ganancia) y los guarda en el proyecto. Ver `features/gain_ride.md`.
- **Deploy vía ReaPack**: empaquetado y distribución de un subconjunto de scripts 
  (hoy: Control remoto + Auto-color + MusicState + MonitorMix + ProjectFolder) a
  PCs de ensayo sin git ni editor de código, vía repo propio `Rea-Nik` en GitHub. 
  Ver `05_REAPACK_DEPLOY.md`; los cambios en espera de deploy viven en
  `_docs/DEPLOY_PENDIENTE.md`.

## Estado general (ver detalle en cada doc de feature)
| Funcionalidad           | Estado                                        |
|--------------------------|------------------------------------------------|
| Auto-color system        | Confirmado funcionando                         |
| MVSEP stem importer      | Importer base y script de voces separadas (lead/back), con módulo y config compartidos. Pendientes en `features/mvsep_importer.md` |
| Sistema de Snapshots      | Implementado (script custom, prefijo SN_)      |
| Render Workflow           | Regiones, count-in y preset implementados; batch render pendiente |
| Tempo mapping / ReaBeat   | Diagnóstico en curso                           |
| TempoTap (taps de tempo)  | Taps, plan de tempo y aplicación validados; snap a transientes integrado, con vista previa ReaImGui (bloqueos por marker guardados en el proyecto, política de sin ataque, tempo por compás, borrado de taps opcionales, seguimiento de la reproducción, refresco automático al mover taps y escaneo con barra de progreso) modo continuar por time selection (mapa por tramos encadenados) acción del downbeat fantasma tras una pausa y repaso de taps con atajos (ir al tap, mover al cursor, selector de stems), marca de ambiguo en la vista previa (columna Alt. y copiar ambiguos), filtro de solo marcados con atajos para saltar entre ellos, lista de revisión para la segunda pasada (armada al aplicar, con navegación, panel y revisado por arrastre). Pendientes en `features/tempo_tap.md` §8 |
| Panel ReaPitch (Stem Bus) | Funcional, pulido visual pendiente             |
| A/B de tracks (ABPair)    | Funcional, uso local (contrato en el encabezado de los scripts) |
| MidiNav                   | Doce acciones funcionando y validadas (cursor, selección de notas y de CC, y el toggle de foco). Pendientes en `features/midi_nav.md` |
| MidiEdit                  | Alinear acordes, mover CC al cursor y rasguido de acordes con panel. Pendientes en `features/midi_edit.md` |
| MidiGen                   | Curvas de CC y pitch bend con panel (cuatro motores, bend en tres etapas, punto en el cursor, En vivo), glissando de teclado con panel (vista previa de piano roll, En vivo) y pedal de sustain con panel (vista previa de notas y pedal, legato o sostenido, medio pedal, presionar y soltar en el cursor, En vivo). Pendientes en `features/midi_gen.md` |
| Control remoto web        | Funcional. Pendientes por capa en `features/remote_control.md` §5 |
| MusicState / Prompter     | Helper (cues con posición y duración libres, roles desde un catálogo), prompter de instrumentista (vertical y landscape), sincronización y UI de cantante (letra). Pendientes en `features/musicstate_helper.md` §8, `features/musicstate_instrumentista.md` §5 y `features/musicstate_cantante.md` §6 |
| Deploy vía ReaPack        | Publicado: AutoColor, RemoteControl, MusicState (con lyrics y UI de cantante), MonitorMix y ProjectFolder, vía metapaquetes + .www. Pendientes en `05_REAPACK_DEPLOY.md` |
| Monitor Mix               | Ruteo, filtro, bus y sends, canal de datos (ExtState más feed nativo), UI web del baterista (layout según el espacio), capa PA con modo PA en el remoto principal. Pendientes en sus docs. Ver `features/monitor_mix.md`, `features/monitor_mix_ui.md` y `features/monitor_mix_pa.md` |
| FxWindow                  | Apply validado con Modo Bass 2; Capture con Modo Bass 2 y Ample Guitar L. Pendientes en `features/fxwindow.md` §6 |
| SubtitleExport            | Export de SRT con armonía transpuesta, perfiles de estilo y efectos. Pendientes en `features/subtitle_export.md` §10 |
| ProjectFolder             | Abrir carpetas del proyecto y juntar samples de los FX en `Media\Samples`. Pendientes en `features/project_folder.md` §7 |
| ProjectPack               | Zip con clave en lote desde REAPER y por menú contextual, clave fuera del repo. Pendientes en `features/project_pack.md` §6 |
| MusicVideo                | Escena de OBS, audio por ReaRoute y máscara validados con MODO Bass; Pendientes en `features/music_video.md` §13 |
| VstiControl               | MODO Bass 2 y Ample Guitar funcionando y validados (keyswitches en tres modos, curvas con escala, posiciones, variantes por velocity). Pendientes en `features/vsti_control.md` §7 |
| GainRide                  | Fuente, análisis, segmentación por clase, escritura de puntos y panel ReaImGui (parámetros con tooltips, vista previa en regiones y curva, ajustes por proyecto, copiar a config) validados; calibración de sibilantes y plosivos con más material pendiente. Pendientes en `features/gain_ride.md` §9 |

## Pendientes generales (horizonte, no bloqueantes)
- Count-in con offset negativo de render: **evaluado y descartado** como forma
  de evitar el track de count-in — el track propio sigue siendo necesario por
  calidad de sonido y porque el patrón rítmico del conteo varía (4 negras, o
  2 blancas + 4 negras en tempos rápidos).
- Pitch-shift toggle script (per-stem, mapeable a footswitch MIDI).
- Migrar la vista de Explorer (`desktop.ini`) y el ejecutor de PowerShell de
  `MvsepImporter_common_logic.lua` y `ProjectFolder_common_logic.lua` a
  `_Shared/FolderView_common_logic.lua`. Detalle en `features/project_folder.md` §7
  y `features/mvsep_importer.md` §7.
- Parser de nomenclatura alternativa de secciones (V1, V2, PC, C1...) usada en
  otros proyectos — no bloqueante.

## Qué adjuntar según la tarea (MusicState y Monitor Mix)

Punto de partida: el doc principal de la tarea y lo que ese doc cita como dependencia. Docs en `_docs/features/`; código de las UIs en `web/musicstate-ui/`.

| Tarea | Docs | Código |
|---|---|---|
| UI de prompter | `musicstate_instrumentista.md` | `instrumentista/`, `nsaudio_prompter.html` |
| UI de cantante | `musicstate_cantante.md` | `cantante/`, `nsaudio_cantante.html` |
| UI de Monitor Mix | `monitor_mix_ui.md`, `musicstate_shared_ui.md` | `monitor/`, `nsaudio_monitor.html` |
| Módulo compartido (fila de sección, cabecera, sin señal) | `musicstate_shared_ui.md` y el de la UI | `shared/ms-*.js` |
| Sync (posición, lookahead, tempo, playrate, polls) | `musicstate_sync.md`, `musicstate_client.md`, `musicstate_testing.md` | `core/music-state.js`, `shared/ms-tempo.js`, `shared/ms-beat.js`, `shared/ms-dispatch.js` |
| Ruteo, filtro y datos de Monitor Mix | `monitor_mix.md`, `musicstate_sync.md` | `MonitorMix/*.lua`, `monitor/monitor.js`, `shared/ms-dispatch.js`, `config.js` |
| Capa PA (corte del PA, modo PA del remoto) | `monitor_mix_pa.md`, `monitor_mix.md` | `MonitorMix/MonitorMixPa_common_logic.lua`, `MonitorMix/Nik_MonitorMix_PaRoute.lua`, `core/pa-mode.js`, `core/wwr-dispatch.js`, `config.js` |
| Reutilizar la tira de acordes | `musicstate_instrumentista.md`, `musicstate_shared_ui.md`, `musicstate_sync.md`, `musicstate_client.md` | `instrumentista/`, `shared/ms-beat.js`, `shared/ms-section-row.js` (ejemplo de extracción) |
| Key nueva publicada desde el Helper | `musicstate_data_model.md`, `musicstate_bridge.md`, `musicstate_helper.md` | `MusicState/*.lua` |
| Cues y roles (tabs del Helper) | `musicstate_helper.md`, `musicstate_data_model.md` | `MusicState/MusicStateCues*_common_logic.lua`, `MusicState/MusicStateRoles*`, `MusicState/MusicStateJson_common_logic.lua`, `Tests-Debug/Nik_Test_Cues*.lua` |
| Letras (ingreso y publicación) | `musicstate_lyrics.md`, `musicstate_lyrics_helper.md` | `MusicState/Nik_MusicState_PublishLyrics.lua` |

## Qué adjuntar según la tarea (Control remoto)

Punto de entrada: `remote_control.md` (arquitectura e índice). Docs en `_docs/features/`; código en `web/`.

| Tarea | Docs | Código |
|---|---|---|
| Popup nuevo, estilos, OptionsBar, posición del transporte | `remote_control_ui.md` | `modals/<nombre>/`, `modal-loader.js`, `styles.css`, `nsaudio_remote_control.html` |
| Lectura de estado nueva (poll, `ExtState`, `CMDSTATE`), dispatch del feed | `remote_control_protocol.md` | `RemoteControl/Nik_RemoteState_Poll.lua`, `core/wwr-dispatch.js`, `config.js` |
| Memoria de UI por proyecto, selector de tabs, watchdog | `remote_control_projects.md` | `core/tab-ui-memory.js`, `modals/project-tabs/`, `core/init.js` |
| Markers (seeker, popup, colores, seek relativo) | `remote_control_markers.md`, `remote_control_ui.md` | `modals/marker-browser/`, `markers/markers.js`, `RemoteControl/MarkerBars_common_logic.lua` |
| Playrate, ReaPitch, fader vertical y knob | `remote_control_faders.md`, `remote_control_ui.md` | `core/vertical-fader.js`, `core/fader-knob-svg.js`, `modals/playrate/`, `modals/reapitch/` |

## Qué adjuntar según la tarea (MidiNav y MidiEdit)

Docs en `_docs/features/`; código en `MidiNav/` y `MidiEdit/`.

| Tarea | Docs | Código |
|---|---|---|
| Navegación y selección (cursor, gaps, notas, CC) | `midi_nav.md` | `MidiNav/*.lua`, `MidiNav_config.lua` |
| Edición sobre la selección (alinear notas, mover CC) | `midi_edit.md`, `midi_nav.md` | `MidiEdit/*.lua`, `MidiEdit_config.lua` |
| Panel de Strum (ReaImGui) | `midi_edit.md`, `08_REAIMGUI_PATTERNS.md` | `MidiEdit/Nik_MidiEdit_StrumPanel.lua`, `MidiEdit/MidiEditStrum_common_logic.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua`, `_Shared/ImGuiButtonStyle_common_logic.lua` |

## Qué adjuntar según la tarea (MidiGen)

Docs en `_docs/features/`; código en `MidiGen/` y `_Shared/`.

| Tarea | Docs | Código |
|---|---|---|
| Curvas de CC y pitch bend (módulo y panel) | `midi_gen.md`, `08_REAIMGUI_PATTERNS.md` | `MidiGen/MidiGenCcCurve_common_logic.lua`, `MidiGen/MidiGenCc_common_logic.lua`, `MidiGen/Nik_MidiGen_CcCurve.lua`, `MidiGen/Nik_MidiGen_CcCurvePanel.lua`, `MidiGen_config.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua`, `_Shared/ImGuiButtonStyle_common_logic.lua` |
| Glissando de teclado (módulo y panel) | `midi_gen.md`, `08_REAIMGUI_PATTERNS.md` | `MidiGen/MidiGenGliss_common_logic.lua`, `MidiGen/Nik_MidiGen_Gliss.lua`, `MidiGen/Nik_MidiGen_GlissPanel.lua`, `MidiGen_config.lua`, `Tests-Debug/Nik_MidiGen_ProbeGlissRerun.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua`, `_Shared/ImGuiButtonStyle_common_logic.lua` |
| Pedal de sustain (módulo, panel y cursor) | `midi_gen.md`, `08_REAIMGUI_PATTERNS.md` | `MidiGen/MidiGenPedal_common_logic.lua`, `MidiGen/MidiGenCc_common_logic.lua`, `MidiGen/Nik_MidiGen_Pedal.lua`, `MidiGen/Nik_MidiGen_PedalPanel.lua`, `MidiGen/Nik_MidiGen_PedalPress.lua`, `MidiGen/Nik_MidiGen_PedalRelease.lua`, `MidiGen_config.lua`, `Tests-Debug/Nik_MidiGen_ProbePedalPlan.lua`, `Tests-Debug/Nik_MidiGen_ProbePedalRerun.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua`, `_Shared/ImGuiButtonStyle_common_logic.lua` |

## Qué adjuntar según la tarea (SubtitleExport)

Docs en `_docs/features/`; código en `SubtitleExport/` y `_Shared/`.

| Tarea | Docs | Código |
|---|---|---|
| Estilos, efectos, perfiles, formato de acordes | `subtitle_export.md` | `SubtitleExport/*.lua` |
| Transposición (paridad con el JS) | `subtitle_export.md`, `musicstate_client.md` | `_Shared/MusicTranspose_common_logic.lua`, `web/core/music-transpose.js` |
| Secciones y cues como subtítulos | `subtitle_export.md`, `musicstate_data_model.md` | `SubtitleExport/*.lua` |

## Qué adjuntar según la tarea (ProjectFolder y ProjectPack)

Docs en `_docs/features/`; código en `ProjectFolder/`, `ProjectPack/` y `_Shared/`.

| Tarea | Docs | Código |
|---|---|---|
| Abrir carpetas, juntar samples, vista de Explorer | `project_folder.md` | `ProjectFolder/*`, `_Shared/ProjectPaths_common_logic.lua`, `_Shared/ProjectSamples_common_logic.lua`, `_Shared/FolderView_common_logic.lua` |
| Menú contextual, clave, empaquetado en lote | `project_pack.md`, `project_folder.md` | `ProjectPack/*`, `_Shared/ProjectPaths_common_logic.lua`, `_Shared/ProjectSamples_common_logic.lua`, `_Shared/FolderView_common_logic.lua` |

## Qué adjuntar según la tarea (MusicVideo)

Docs en `_docs/features/`; código en `MusicVideo/` y `web/musicstate-ui/`.

| Tarea | Docs | Código |
|---|---|---|
| Escena de OBS, recorte, máscaras, audio, perfil | `music_video.md` | `MusicVideo/obs/` (`scenes/`, `profile/`), `MusicVideo/masks/` |
| Fades y mp4 final | `music_video.md` | `MusicVideo/MusicVideo_Fades.bat` |
| CSS del Browser Source de acordes | `music_video.md`, `musicstate_instrumentista.md`, `musicstate_shared_ui.md` | `MusicVideo/obs/css/chords_*.css`, `web/musicstate-ui/instrumentista/` |
| Videos de letra | `music_video.md`, `musicstate_cantante.md` | `MusicVideo/obs/css/lyrics.css`, `web/musicstate-ui/cantante/`, `nsaudio_cantante.html` |

## Qué adjuntar según la tarea (VstiControl)

Docs en `_docs/features/`; código en `VstiControl/` y `_Shared/`.

| Tarea | Docs | Código |
|---|---|---|
| Inserción (keyswitches, CC, pitch wheel, modos) | `vsti_control.md` | `VstiControl/VstiControl_common_logic.lua`, `Tests-Debug/Nik_VstiControl_ProbeInsert.lua` |
| Escala y posiciones | `vsti_control.md` | `VstiControl/VstiControlMap_common_logic.lua`, config del VSTi |
| UI (controles, estado, foco) | `vsti_control.md`, `08_REAIMGUI_PATTERNS.md` | `VstiControl/VstiControlUi_common_logic.lua`, `_Shared/ImGuiButtonStyle_common_logic.lua`, `_Shared/ImGuiHostFocus_common_logic.lua` |
| VSTi nuevo o ajuste de uno existente | `vsti_control.md` | `VstiControl/VstiControl_<Vsti>_config.lua`, `VstiControl/Nik_VstiControl_<Vsti>.lua` |

## Qué adjuntar según la tarea (TempoTap)

Docs en `_docs/features/`; código en `TempoTools/`, `_Shared/` y `Tests-Debug/`.

| Tarea | Docs | Código |
|---|---|---|
| Taps, lectura y plan de tempo | `tempo_tap.md` | `TempoTools/TempoTools_common_logic.lua`, `TempoTools/TempoTapRead_common_logic.lua`, `TempoTools/TempoTapPlan_common_logic.lua`, `TempoTools_config.lua` |
| Aplicación (items y mapa de tempo) | `tempo_tap.md` | `TempoTools/Nik_TempoTools_Apply.lua`, `TempoTools/TempoTapItems_common_logic.lua`, `TempoTools/TempoTapMap_common_logic.lua`, `TempoTools_config.lua`, `_Shared/StemBus_common_logic.lua` |
| Detector y snap | `tempo_tap.md` | `TempoTools/TempoTapOnset_common_logic.lua`, `TempoTools/TempoTapSnap_common_logic.lua`, `TempoTools_config.lua`, `Tests-Debug/Nik_TempoTools_ProbeOnset.lua`, `Tests-Debug/Nik_TempoTools_ProbeSnap.lua`, `Tests-Debug/Nik_TempoTools_ProbeScanCost.lua`, `Tests-Debug/Nik_TempoTools_ProbeScanEnv.lua`, `Tests-Debug/Nik_TempoTools_ProbeCoroutine.lua` |
| Vista previa ReaImGui del snap e integración | `tempo_tap.md`, `08_REAIMGUI_PATTERNS.md` | lo de las dos filas anteriores, `TempoTools/TempoTapRead_common_logic.lua` (contrato de los compases), `TempoTools/TempoTapPreview_common_logic.lua`, `TempoTools/TempoTapPreviewUi_common_logic.lua`, `_Shared/ImGuiButtonStyle_common_logic.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua`, `Tests-Debug/Nik_TempoTools_ProbePreview.lua`, `Tests-Debug/Nik_TempoTools_ProbePreviewUi.lua` |
| Compases compuestos y fórmula de ReaBeat | `tempo_tap.md`, `tempo_mapping.md` | `TempoTools/TempoTapPlan_common_logic.lua`, `convert_simple_to_compound.lua`, `Tests-Debug/Nik_TempoTools_ProbeSigBpm.lua` |
| Modo continuar (tramos encadenados) | `tempo_tap.md` | `TempoTools/Nik_TempoTools_Apply.lua`, `TempoTools/TempoTapPlan_common_logic.lua`, `TempoTools/TempoTapMap_common_logic.lua`, `TempoTools/TempoTapRead_common_logic.lua`, `TempoTools/TempoTapItems_common_logic.lua`, `TempoTools_config.lua` |
| Repaso de taps (ir al tap, mover al cursor, selector de stems) | `tempo_tap.md` | `TempoTools/TempoTapFix_common_logic.lua`, `TempoTools/TempoTapStemStep_common_logic.lua`, `TempoTools/Nik_TempoTools_TapGoNext.lua`, `TempoTools/Nik_TempoTools_TapGoPrev.lua`, `TempoTools/Nik_TempoTools_MarkGoNext.lua`, `TempoTools/Nik_TempoTools_MarkGoPrev.lua`, `TempoTools/Nik_TempoTools_TapToCursor.lua`, `TempoTools/Nik_TempoTools_StemNext.lua`, `TempoTools/Nik_TempoTools_StemPrev.lua`, `TempoTools_config.lua`, `_Shared/StemBus_common_logic.lua` |
| Filtro de marcados (lista publicada y atajos) | `tempo_tap.md` | `TempoTools/TempoTapPreview_common_logic.lua`, `TempoTools/TempoTapPreviewUi_common_logic.lua`, `TempoTools/TempoTapFix_common_logic.lua`, `TempoTools/Nik_TempoTools_MarkGoNext.lua`, `TempoTools/Nik_TempoTools_MarkGoPrev.lua`, `TempoTools_config.lua`, `Tests-Debug/Nik_TempoTools_ProbeMarks.lua` |
| Lista de revisión (segunda pasada) | `tempo_tap.md`, `08_REAIMGUI_PATTERNS.md` | `TempoTools/TempoTapReview_common_logic.lua`, `TempoTools/TempoTapReviewUi_common_logic.lua`, `TempoTools/Nik_TempoTools_ReviewNext.lua`, `TempoTools/Nik_TempoTools_ReviewPrev.lua`, `TempoTools/Nik_TempoTools_ReviewClear.lua`, `TempoTools/Nik_TempoTools_ReviewPanel.lua`, `TempoTools/TempoTapFix_common_logic.lua`, `TempoTools/Nik_TempoTools_Apply.lua`, `_Shared/ImGuiButtonStyle_common_logic.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua`, `Tests-Debug/Nik_TempoTools_ProbeReview.lua`, `Tests-Debug/Nik_TempoTools_ProbeReviewKey.lua` |
| Downbeat fantasma tras una pausa | `tempo_tap.md` | `TempoTools/Nik_TempoTools_GhostBar.lua`, `TempoTools/TempoTapGhost_common_logic.lua`, `TempoTools/TempoTapRead_common_logic.lua`, `TempoTools/TempoTools_common_logic.lua`, `TempoTools_config.lua` |

## Qué adjuntar según la tarea (GainRide)

Docs en `_docs/features/`; código en `GainRide/`, `_Shared/` y `Tests-Debug/`.

| Tarea | Docs | Código |
|---|---|---|
| Fuente y lectura de nivel | `gain_ride.md` | `GainRide/GainRideSource_common_logic.lua`, `GainRide/GainRideAnalysis_common_logic.lua`, `GainRide/GainRide_config.lua`, `Tests-Debug/Nik_GainRide_ProbeLevels.lua` |
| Segmentación y clases | `gain_ride.md` | `GainRide/GainRideSegment_common_logic.lua`, `GainRide/GainRideAnalysis_common_logic.lua`, `GainRide/GainRide_config.lua`, `Tests-Debug/Nik_GainRide_ProbeSegments.lua` |
| Escritura de puntos (plan, rampas, offsets, formas) | `gain_ride.md` | `GainRide/GainRideApply_common_logic.lua`, `GainRide/GainRideRun_common_logic.lua`, `GainRide/Nik_GainRide_Apply.lua`, `GainRide/GainRide_config.lua`, `Tests-Debug/Nik_GainRide_ProbeShapes.lua` |
| Panel (UI, vista previa, ajustes por proyecto, tooltips) | `gain_ride.md`, `08_REAIMGUI_PATTERNS.md` | todo `GainRide/`, `_Shared/ImGuiButtonStyle_common_logic.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua`, `_Shared/ImGuiHostFocus_common_logic.lua` |

## Qué adjuntar según la tarea (Deploy ReaPack)

Docs en `_docs/`; código en la raíz del repo.

| Tarea | Docs | Código |
|---|---|---|
| Terminar un cambio en un dominio deployable (agregar su línea) | `DEPLOY_PENDIENTE.md` | — |
| Deployar (bumps, `@changelog`, índice) | `05_REAPACK_DEPLOY.md`, `DEPLOY_PENDIENTE.md` | anclas de los paquetes afectados, `Tests-Debug/check_deploy.ps1` |
| Archivo nuevo, movido o borrado en un dominio deployable | `05_REAPACK_DEPLOY.md` | ancla del paquete (`@provides`) |
| UI web que dispara un script nuevo por Command ID | `05_REAPACK_DEPLOY.md`, `remote_control.md` | `RemoteControl/Nik_RemoteControl_GenerateConfig.lua`, `web/config.js` |