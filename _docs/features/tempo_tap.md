# TempoTap — mapeo de tempo por taps

Mapeo de tempo de una canción tocando el pulso en vivo (markers) y convirtiendo
los taps en tempo markers, con alineación del contenido y snap opcional a los
ataques del audio. Alternativa a ReaBeat más edición manual (ver
`features/tempo_mapping.md`). Dominio: `TempoTools/`.

## 1. Flujo

```
taps en vivo (TAP / TAP1)
        │
        ▼
Read.group   → compases (modo bar o beat, compás declarado o inferido)
        │
        ▼
Snap.run     → ajusta a los ataques del audio (en memoria)
        │
        ▼
Vista previa → revisión del resultado: bloqueos, política y casillas (ReaImGui)
        │
        ▼
Plan.build   → tempo inicial, pre-roll, desplazamiento y tempo markers
        │
        ▼
Apply        → mueve stems y taps, ajusta el click, mapa de tempo, verificación
        │
        ▼
Revisión     → lista de puntos sin respaldo de un ataque, para la segunda pasada
```

`Nik_TempoTools_Apply.lua` abre la vista previa, que corre el snap por pasos; al 
aplicar, `Plan.build` recibe los compases resultantes y siguen el diálogo de pre-roll
y la confirmación. Cancelar cualquiera de los dos reabre la vista previa con el 
mismo estado; cancelar o cerrar la ventana termina el script sin tocar el proyecto.

Al aplicar con éxito, `Apply` arma además la lista de revisión (§7) con los puntos que
quedaron sin el respaldo de un ataque, para la segunda pasada.

## 2. Taps

Markers del proyecto con nombre fijo y color propio (no se mezclan con los
markers de sección):

| Nombre | Qué es | Color |
|---|---|---|
| `TAP` | beat | azul |
| `TAP1` | downbeat (el uno del compás) | naranja |
| `TAP1 6/8` | downbeat que declara el compás desde ahí | naranja |

- El tramo es por beat o por compás según lo que se toque entre dos downbeats:
  taps de beat en medio dan un tempo marker por beat; solo downbeats, uno por compás.
- Sin compás declarado, el compás de un tramo por beat se infiere por conteo de
  taps (un 3/4 suelto dentro de un 4/4 vuelve solo a 4/4 en el compás siguiente).
  En un tramo por compás el compás se hereda hasta que se declare otro.
- Una pasada termina con un downbeat: los taps antes del primero y después del
  último se ignoran; `Read.group` devuelve el aviso, que `Apply` no muestra.

### Repaso de taps con atajos

Acciones sin UI para corregir los taps con el cursor detenido antes de correr
`Apply`. Se asignan a teclas y se combinan con las acciones nativas 40375 y 40376
(cursor al transiente siguiente o previo en los items). Ciclo por tap:

1. `TapGoNext` o `TapGoPrev` llevan el cursor al tap (`MarkGoNext` o `MarkGoPrev`, solo
   a los marcados de la vista previa).
2. 40375 o 40376 recorren los transientes del item seleccionado hasta dar con el
   ataque correcto.
3. Si el track de batería no sirve (sin pico definido, corrido o inexistente),
   `StemNext` o `StemPrev` pasan la selección al stem vecino y se repite el paso 2.
4. `TapToCursor` mueve el tap más cercano al cursor.

| Acción | Comportamiento |
|---|---|
| `Nik_TempoTools_TapGoNext/TapGoPrev` | Saltan solo entre `TAP` y `TAP1`, sin pasar por los markers de sección. Navegan solo por la posición del cursor: el siguiente es el primer tap a más de 1 ms después y el previo, el último a más de 1 ms antes. Con el cursor a unos ms del tap, tras auditar el transiente, el tap vuelve a ser el destino |
| `Nik_TempoTools_MarkGoNext/MarkGoPrev` | Como `TapGo`, pero solo entre los taps marcados que publica la vista previa del snap (ver §7). Sin la ventana abierta, sin marcados o al pasar el último o el primero avisan con un cuadro de mensaje |
| `Nik_TempoTools_TapToCursor` | Mueve al cursor de edición el tap más cercano, con nombre y color intactos, en un bloque de deshacer. No mueve y avisa si el tap está más lejos que el tope, si hay un segundo tap a menos de `tapfix_ambiguity` veces la distancia del primero, o si el cursor dejaría el tap a menos de `snap_min_gap` de un vecino |
| `Nik_TempoTools_StemNext/StemPrev` | Recorren los hijos del Stem Bus con items (los folders padre sin items se saltan), con vuelta en los extremos; el instrumental, que está fuera del bus, no entra. Parten del track del primer item seleccionado o, si no hay, del primer track seleccionado. Dejan seleccionados solo ese track y su item: el que cubre el cursor o, si ninguno, el de borde más cercano. Traen el track a la vista (acción 40913) y no abren bloque de deshacer |

- **Tope de `TapToCursor`:** `tapfix_window_ratio` por la distancia al tap vecino más
  cercano, acotado entre `tapfix_window_min` y `tapfix_window_max`. Es más ancho que
  la ventana del snap porque el cursor lo pone el usuario a propósito y el tope solo
  protege de mover un tap equivocado.

## 3. Archivos

| Archivo | Rol |
|---|---|
| `TempoTools/TempoTools_common_logic.lua` | nombres y colores de los taps, alta (`add_tap` en el cursor, `add_downbeat_at` en una posición y con nombre dados), borrado (`clear_taps` con su bloque de deshacer, `delete_taps` sin él) y `shift_taps` |
| `TempoTools/Nik_TempoTools_TapBeat.lua`, `Nik_TempoTools_TapDownbeat.lua` | acciones de tap, asignables a teclas |
| `TempoTools/Nik_TempoTools_TapClear.lua` | borra todos los taps tras confirmar |
| `TempoTools/TempoTapRead_common_logic.lua` | `read_taps` (con el id de cada marker), `signature` (huella para detectar taps movidos), `group` (compases, con los ids de los markers y de los beats interpolados, y avisos), `pulses` |
| `TempoTools/TempoTapPlan_common_logic.lua` | `build`: tempo inicial, pre-roll, desplazamiento y markers |
| `TempoTools/TempoTapItems_common_logic.lua` | `collect`, `evaluate`, `apply` y `fit_click` sobre los items |
| `TempoTools/TempoTapMap_common_logic.lua` | `prepare_continue` (reajuste del marker previo en modo continuar), `apply` y `verify` del mapa de tempo |
| `TempoTools/TempoTapOnset_common_logic.lua` | detector de ataques: `candidates`, `resolve` y `prefetch` (decodifica un trozo de audio en el cache) |
| `TempoTools/TempoTapSnap_common_logic.lua` | `run`: snap en memoria, con regla de rechazo, puntos bloqueados, caché de detección y de envolvente (`opts.env`) y los ganchos `opts.fetch` y `opts.progress` del escaneo por pasos |
| `TempoTools/TempoTapPreview_common_logic.lua` | modelo de la vista previa, sin ImGui: `new`, `step`, `recompute`, `refresh`, `toggle_lock`, `clear_locks`, `forget_locks`, `set_policy`, `set_interp_max`, `set_inner_beats`, `go_to`, `go_to_alt`, `index_at`, `is_marked`, `publish_marks`, `clear_marks`, `measures` |
| `TempoTools/TempoTapPreviewUi_common_logic.lua` | ventana ReaImGui de la vista previa: `run`, con la barra de progreso del escaneo y el refresco automático |
| `TempoTools/Nik_TempoTools_Apply.lua` | acción principal: snap, vista previa, plan, aplicación y modo continuar |
| `TempoTools/TempoTapGhost_common_logic.lua` | `ghost`: posición del downbeat de un compás que empieza en silencio, a partir de los downbeats a tempo que siguen a la pausa; `parse_timesig`, `following_downbeats` y `previous_pos` |
| `TempoTools/Nik_TempoTools_GhostBar.lua` | acción sin UI: con el cursor en la pausa, crea el `TAP1 N/D` del fantasma |
| `TempoTools/TempoTapFix_common_logic.lua` | repaso de taps: `go` (cursor al tap siguiente o previo), `go_list` (navegación por posición sobre una lista ordenada, que también usa la lista de revisión), `go_mark` (al marcado siguiente o previo) y `to_cursor` (mueve el tap más cercano al cursor, con tope y aviso de ambigüedad) |
| `TempoTools/Nik_TempoTools_TapGoNext.lua`, `Nik_TempoTools_TapGoPrev.lua`, `Nik_TempoTools_MarkGoNext.lua`, `Nik_TempoTools_MarkGoPrev.lua`, `Nik_TempoTools_TapToCursor.lua` | acciones del repaso de taps, asignables a teclas |
| `TempoTools/TempoTapStemStep_common_logic.lua` | `step`: selecciona el item del stem siguiente o previo del Stem Bus, según el cursor |
| `TempoTools/Nik_TempoTools_StemNext.lua`, `Nik_TempoTools_StemPrev.lua` | acciones del selector de stems, asignables a teclas |
| `TempoTools/TempoTapReview_common_logic.lua` | lista de revisión: `arm` (la arma al aplicar), `entries` (con `valid`, `now` y la detección de arrastres), `set_reviewed`, `go`, `clear` y `clear_confirm` |
| `TempoTools/TempoTapReviewUi_common_logic.lua` | ventana ReaImGui de la lista de revisión: `run` |
| `TempoTools/Nik_TempoTools_ReviewNext.lua`, `Nik_TempoTools_ReviewPrev.lua`, `Nik_TempoTools_ReviewClear.lua`, `Nik_TempoTools_ReviewPanel.lua` | acciones de la lista de revisión, asignables a teclas |
| `TempoTools/TempoTools_config.lua` | config en código |
| `_Shared/ImGuiButtonStyle_common_logic.lua`, `_Shared/ImGuiEditorFocus_common_logic.lua` | botones de la ventana y foco de vuelta a REAPER |
| `Tests-Debug/Nik_TempoTools_Probe*.lua` | sondas de solo lectura (Read, Plan, Items, Map, SigBpm, Onset, Snap, Preview, ScanCost, ScanEnv, Coroutine, Marks, ReviewKey, Review); `ProbePreviewUi` abre la ventana sin aplicar y solo mueve el cursor; `ProbeScanCost` mide por etapas el costo de leer una ventana de audio en cinco posiciones, `ProbeScanEnv` imprime stems, referencias y un `Snap.run` completo, `ProbeCoroutine` compara el detector directo contra el detector dentro de una corrutina, `ProbeMarks` imprime la lista de taps marcados que publica la vista previa, `ProbeReviewKey` compara el QN, el compás y el beat de los markers de tempo antes y después de un arrastre (dos corridas) y `ProbeReview` imprime la lista de revisión con su validez y su estado |

## 4. Plan de tempo

- Tempo inicial (`init_source`, hoy `"first_bar"` en el config): con `"first_bar"`,
  la duración del primer compás solo, para canciones donde ese compás difiere del
  tempo de la entrada; con `"median4"` (también el valor de respaldo si el config no
  lo define), mediana de la duración de los primeros 4 compases con el mismo compás
  que el primero, más robusta ante un primer compás atípico. Define el largo del
  pre-roll y el desplazamiento; los markers del plan salen de los taps y no cambian.
  En modo continuar no interviene.
- Pre-roll: cantidad de compases del count-in. `Apply` la pide en un diálogo,
  cargada con `preroll_bars_default` si los stems están recién importados (en 0)
  o deducida de la posición actual si ya están alineados.
- Desplazamiento: lo que hay que mover el contenido para que el primer downbeat
  caiga tras el pre-roll a la duración de compás del tempo inicial.
- El compás se anota solo en el marker donde cambia; un marker de cierre en el
  último downbeat sostiene el último tempo.
- Compases omitidos con aviso: sin conversión validada (solo denominador 4 y
  compuestos ternarios sobre 8) o con cantidad de beats distinta de la esperada.

## 5. REAPER: compás y BPM (medido)

`Nik_TempoTools_ProbeSigBpm.lua` en un proyecto vacío, a 120 bpm: el BPM va en
negras por minuto aunque el denominador sea 8.

| Compás | Duración | Negras |
|---|---|---|
| 4/4 | 2,00 s | 4,0 |
| 3/4 | 1,50 s | 3,0 |
| 2/4 | 1,00 s | 2,0 |
| 6/8 | 1,50 s | 3,0 |
| 9/8 | 2,25 s | 4,5 |
| 12/8 | 3,00 s | 6,0 |
| 5/8 | 1,25 s | 2,5 |
| 2/2 | 2,00 s | 4,0 |

Un pulso compuesto ternario es una negra con puntillo (1,5 negras), por lo que el
BPM de un marker compuesto es 1,5 × pulsos por minuto (`COMPOUND_FACTOR`). Con
0,75 el compás duraba el doble de lo tapeado (visto con 6/8 en `Nik_TempoTools_ProbeMap.lua`).
Con 1,5 el 6/8 quedó alineado (grilla, metrónomo nativo y oído).

## 6. Aplicación

Un solo bloque de deshacer; una segunda corrida sobre un proyecto ya alineado da
desplazamiento cero.

- **Stems:** items de los tracks hijos del Stem Bus (`StemBus_common_logic.lua`) y
  el track de instrumental (`Mvsep.is_instrumental`, hermano del folder). Se mueven
  por el desplazamiento, igual que los taps.
- **Click:** track `Beep`, primer item. Cambia solo su largo: el final anterior más
  el desplazamiento, fijado con `Items.fit_click` después de aplicar el mapa de
  tempo. Un item en timebase beats guarda su largo en beats y lo recalcula con cada
  cambio del mapa; fijarlo antes lo deformaba (de 2:23.293 a 1:52.090 en una
  canción rápida).
- **Taps:** se mueven con el contenido. Con "Borrar los taps al aplicar"
  (`clear_taps_after`, apagado por defecto) se borran al final con `delete_taps`,
  dentro del mismo bloque de deshacer; sin taps no hay segunda corrida, y un
  Ctrl+Z los devuelve.
- **Count-in:** track `COUNT IN`. Se pasa a timebase beats si no lo está y se avisa
  si su largo no coincide con los compases del pre-roll. No se mueve.
- **Otros items:** no se tocan. Un item MIDI en timebase Time conserva sus posiciones
  al cambiar el mapa, pero no se mueve con el desplazamiento: hay que correrlo a mano
  la misma cantidad que los stems. En timebase beats cambia de largo y de posición con
  cada cambio del mapa. El MIDI transcrito a tempo fijo (Prism) queda sincronizado con
  el audio en segundos; solo su grilla es la equivocada.
- **Mapa de tempo:** se borran los markers entre el inicio y el último downbeat,
  se fija el tempo inicial en un marker en 0, se insertan los del plan y se
  restituye en una segunda pasada la posición de los markers posteriores
  (restitución sin probar).
- **Verificación:** posiciones contra el plan, downbeats en inicio de compás y
  numeración de compases consecutiva. Validado con pasadas por downbeats y por
  beat, 6/8 declarado y 3/4 inferido antes del snap, y con el snap integrado en un
  12/8 de una canción real, un 6/8 declarado y un 3/4 suelto sin declarar.

### Modo continuar

Con una time selection activa, `Apply` procesa solo los taps de esa selección y
continúa el mapa existente en lugar de rehacerlo.

- **Ancla:** el primer `TAP1` del tramo conserva la posición que le dio el snap (la que
  muestra la vista previa) y ahí cae el primer marker. El inicio de compás más cercano
  del mapa (`nearest_bar_start`, con `TimeMap2_timeToBeats` y `TimeMap2_beatsToTime`)
  identifica qué compás es el ancla; si el `TAP1` está a más de `continue_anchor_tolerance`
  de él se avisa y no se aplica.
- **Marker previo:** como el ancla se corre del inicio de compás vigente a la posición
  del `TAP1`, `Map.prepare_continue` recalcula el tempo del último marker anterior al
  tramo para que ese compás termine justo en el `TAP1` con las mismas negras:
  `(negras hasta el inicio de compás − negras del marker) × 60 / (TAP1 − posición del
  marker)`, con `TimeMap2_timeToQN`. Equivale a arrastrar el marker con Ctrl+Alt, pero
  calculado. Sin marker previo crea uno en 0 con el tempo del proyecto; si el previo
  tiene transición lineal no se continúa. El diálogo de confirmación muestra el reajuste
  (posición del marker, largo del tramo, bpm antes y después, en porcentaje); si el
  `TAP1` está a menos de 0,5 ms del inicio de compás no se toca nada.
- **Compás vigente:** el compás en el ancla sale del mapa (`TimeMap_GetTimeSigAtTime`)
  y es el de partida de `Read.group`. El compás justo antes del ancla (`prev_num`,
  `prev_den`) decide si el primer marker lleva compás. Un tramo que cambia de compás
  respecto del anterior declara `TAP1 N/D` en el ancla.
- **No se toca:** desplazamiento (cero), pre-roll, tempo inicial, stems, count-in ni lo
  anterior al ancla, salvo el tempo del marker previo. Sí se ajusta el largo del click
  (`fit_click`).
- **Mapa:** `Map.apply` reajusta el marker previo y borra y reescribe solo entre el
  ancla (la más temprana entre el `TAP1` y el inicio de compás vigente, con
  `CONTINUE_EPS` de margen) y el último downbeat; el marker de cierre de la corrida
  anterior, que cae en el inicio de compás, se reemplaza. `verify` usa el mismo límite.
- **Encadenar tramos:** cada tramo arranca en el último downbeat del anterior, sin
  superponerse, así que los ajustes manuales de markers de tramos previos se conservan.
  Los taps no se borran: el ancla es un `TAP1` que tiene que seguir existiendo. Una
  time selection olvidada activa este modo.
- **Tempo libre:** un compás se declara con la cantidad de pulsos que haga falta
  (`TAP1 9/8`, `TAP1 2/4`) para que las barras caigan en puntos musicales. Un downbeat
  sin ataque (compás que empieza en silencio) lo crea `Nik_TempoTools_GhostBar.lua`
  con el cursor en la pausa. Su duración es la del primer compás a tempo, escalada por
  la longitud en negras de cada compás (`2·T1 − T2` si miden lo mismo), con T1 y T2 los
  dos downbeats siguientes, ya a tempo; avisa si el tempo del segundo compás difiere
  más de `ghost_tempo_warn`. Se marca "Sin snap". No conviene
  calcularlo desde la frase de la voz: en el caso probado la voz no estaba sobre la
  grilla y ese cálculo daba un tempo un 21 % más lento que el medido tras la entrada
  del piano, con el fantasma 0,7 s corrido.
- **Validado** en una canción en 12/8 con un tramo de tempo libre (calderón con
  arpegio de velocidad variable y pausa): repetición de tres compases ya mapeados,
  tramo con compases de 12/8, 9/8 y 2/4 con cierre calculado, y los tramos siguientes
  (6/8, 9/8, 2/4 y 4/4 con rallentando final), sin desvíos en la consola.
  `Nik_TempoTools_GhostBar.lua` recreó el mismo fantasma sobre un respaldo y el mapa
  aplicado quedó idéntico.
- **Validado el ancla en el `TAP1`:** dos continuaciones, una con el `TAP1` antes y otra
  después del inicio de compás vigente. El primer marker cae en el `TAP1` de la vista
  previa, la verificación no reporta desvíos y Ctrl+Z devuelve el tempo del marker
  previo.

## 7. Snap a transientes

- **Detector** (`TempoTapOnset_common_logic.lua`): amplitud por bloques de 44 muestras
  a 22 050 Hz (1,9955 ms) en una grilla fija de tiempo de proyecto, calculada con un
  `AudioAccessor` por trozos de 2000 bloques (unos 4 s) de cada item, una sola vez por
  item y trozo (`opts.env`, que `Snap` y la vista previa conservan entre corridas). Cada
  tap recorta su ventana de esa envolvente; el ataque es la subida de amplitud contra
  los bloques previos, normalizada por la amplitud mediana local (`ratio`). Se acepta
  desde `snap_min_ratio`. Las posiciones salen de esa grilla: antes cada bloque se
  rotulaba con 2 ms en lugar de 1,9955 ms y quedaban ~1 ms tarde cerca del centro de la
  ventana.
- **Referencias** (`snap_references`): lista en orden de prioridad de nombres de
  track, `@instrumental` o `@all` (suma de todos los stems). Para cada tap gana la
  primera con un ataque en la ventana, aunque el item exista y esté en silencio.
- **Ventana:** `snap_window_ratio` por el intervalo local, entre `snap_window_min`
  y `snap_window_max`. Se elige el ataque más cercano al tap, no el más fuerte.
- **Orden de pasos** (`Snap.run`): downbeats, reparto uniforme de los beats
  interiores de los compases por compás, beats, e interpolación de tramos cortos
  sin ataque entre dos anclas, repartidos en proporción a la separación de los taps
  originales (`snap_unanchored`, `snap_interp_max`). Un compás por compás pasa a un
  marker por beat si algún beat interior se ancla (con `snap_inner_beats` en `"all"`,
  el valor por defecto).
- **Marcas:** baja confianza (ratio menor a `snap_high_ratio`) y dudoso (desvío
  mayor a `snap_outlier_k` veces la mediana de desvíos). Marcan, salvo un caso: un 
  punto de baja confianza y dudoso a la vez no se ancla (regla de rechazo, abajo).
- **Ambiguo** (`snap_ambig_factor`, 3,0 por defecto): un punto anclado es ambiguo si el
  ataque más fuerte entre los demás de su ventana tiene un `ratio` de al menos esa
  cantidad de veces el del elegido. Solo cuentan los alternativos válidos como posición
  (con `snap_min_gap` contra los vecinos) y de la referencia que ganó; los puntos
  interpolados, sin cambio, bloqueados o rechazados no tienen ambigüedad. Solo marca: el
  snap sigue tomando el ataque más cercano. Sale en `points[k].ambiguous`, `alt_pos` y
  `alt_ratio`, sin lecturas de audio extra (reusa la caché de candidatos); sin la clave
  en el config no se calcula.
  - *Calibración (una canción):* con 0,7 salían 14 ambiguos por compás. En el hi-hat
    solo de la intro (4 filas) el alternativo tenía de 15 a 49 veces el `ratio` del
    elegido y era el mejor en las cuatro (el tap caía tarde en un hueco entre golpes). Con
    batería completa el cociente quedaba entre 0,8 y 1,5 y el resultado se repartía (kick
    más crash: 2 y 2; kick más hi-hat: 0 de 6). La distancia entre los dos ataques
    (8 a 24 ms) no separaba los casos. Con 3,0 se marcan solo las cuatro del hi-hat.
- **Regla de rechazo:** el "dudoso" depende de la mediana de desvíos de toda la
  corrida, así que se decide en dos pasadas. En la primera se calculan las marcas y
  los puntos de baja confianza y dudosos a la vez pasan a un conjunto de rechazados;
  en la segunda se tratan como puntos sin ataque y siguen la política de interpolar
  o dejar el tap. Conservan la posición y el ratio del ataque descartado
  (`rejected_pos`, `rejected_ratio`) y las marcas finales se recalculan sobre la
  segunda pasada. En una canción de tempo medio rechazó dos puntos (x2,7 con −35,6 ms
  y x3,1 con −33,9 ms); en la rápida no había ninguno dudoso.
- **Puntos bloqueados:** `opts.locked` (índices de `points`) deja un punto como se
  tocó; no se interpola y sirve de ancla para sus vecinos. El índice es estable
  mientras los compases de entrada no cambien.
- **Caché:** `opts.cache` conserva la detección entre corridas (clave: referencia,
  posición y ventana) y `opts.env`, la envolvente de amplitud de cada item. Los
  recálculos son milisegundos y cambiar la política de sin ataque no vuelve a detectar
  ni a leer audio.
- **Costo de la corrida inicial** (canción de 143 s con 6 stems MP3 a 44,1 kHz, 174 taps
  y 465 puntos): leer una ventana de 0,8 s cuesta ~7,5 ms (decodificar ~6, pasar a
  tabla ~0,7 y calcular la amplitud ~0,9), igual en cualquier posición del archivo y con
  un acceso por lectura o uno reusado. El costo es puntos × referencias probadas ×
  lectura:
  - con `snap_inner_beats` en `"all"`, cada compás por compás suma sus beats interiores
    (tres en un 4/4), así que 30 taps por compás son ~120 puntos y no 30;
  - un punto sin ataque en `Drums` sigue por `Bass`, `@instrumental` y `@all`, lo que lo
    multiplica por ~5 con la lista completa.

  Con esa lista: 16,7 s leyendo cada ventana, ~9 s con la envolvente (decodificar un
  stem entero ronda 1,4 s) y 11,7 a 12,1 s con el escaneo por pasos.
- **Escaneo por pasos:** `Preview.new` con `opts.async` corre `recompute` dentro de una
  corrutina y `Preview.step` la reanuda en cada frame durante `scan_slice` segundos;
  mientras tanto la ventana muestra la barra de la pasada (downbeats y beats) y el botón
  Cancelar. La lectura de audio de REAPER no funciona dentro de una corrutina: con el
  mismo punto, `Nik_TempoTools_ProbeCoroutine.lua` da 4 candidatos leyendo directo y 0,
  con los trozos "sin audio", dentro de ella. Por eso, cuando falta un trozo, el detector
  cede un pedido (`opts.fetch`) y `step`, en el hilo principal, lo decodifica con
  `Onset.prefetch` y reanuda; fuera de una corrutina `fetch` no hace nada y el detector
  decodifica solo. Un trozo ya iniciado no se interrumpe (~40 ms).
- **Beats internos** (`snap_inner_beats`, `true` por defecto; tres botones en la vista
  previa). `Snap.inner_mode` normaliza el valor:
  - `true` o `"all"`: los beats interiores, tocados o según los ataques, dan un marker
    por beat.
  - `"tapped"`: los beats con tap propio se tratan normal y los `beat*` de los compases
    por compás quedan `inert`: no se ajustan, no se interpolan y su compás no pasa a
    un marker por beat. Sirve para mezclar tramos por beat y por compás sin bloquear
    filas a mano.
  - `false` u `"off"`: todos los compases se tratan como compases por compás. Los beats
    interiores, tocados o no, no se ajustan ni se interpolan (`inert`), quedan en el
    reparto uniforme entre los downbeats ya ajustados y el plan da un solo tempo por
    compás. Permite comparar una pasada por beat contra un tempo por compás.

  Con `"tapped"` y `"off"` la interpolación cuenta downbeats seguidos sin ataque, no
  puntos, y los `beat*` se reparten otra vez al final, porque la interpolación puede
  mover downbeats.
- **Resultados de las sondas:** el ruido de los taps ronda los 15 a 20 ms. En una
  canción rápida por beat la irregularidad de intervalos bajó de 39,5 a 10,8 ms
  con mediana de desplazamiento de −0,4 ms; en otra con taps solo de downbeats se
  ancló el 82 % de los downbeats y el 85 % de los beats. No hay sesgo global que
  corregir con un offset: cambia de canción a canción.
- **La irregularidad** solo es comparable en pasadas por beat; en una pasada por
  compás los beats interiores ya estaban repartidos y la métrica "antes" sale baja.
- Sin ataque en ninguna referencia hay canciones enteras de tramos (acordes
  sostenidos, intro de guitarra sola): el detector no inventa uno y el punto queda
  como tap o se interpola.

### Vista previa

`Nik_TempoTools_Apply.lua` abre la ventana antes de calcular el plan
(`TempoTapPreviewUi_common_logic.lua`, con el estado en `TempoTapPreview_common_logic.lua`). 
La corrida inicial del snap corre por pasos con la ventana abierta, que muestra una
barra de progreso en lugar de la tabla.

- **Resumen:** conteos de ajustados, interpolados, sin cambio y sin marker; baja
  confianza, ambiguos, dudosos, rechazados y bloqueados (en gris los que están en cero);
  mediana del desvío, irregularidad de intervalos antes y después, y compases que
  pasan a un marker por beat.
- **Controles:** política de los puntos sin ataque (interpolar o dejar el tap),
  largo máximo de tramo (1 a 16) y los tres botones de los beats internos. Cada cambio
  recalcula la vista sobre la caché.
- **Tabla:** una fila por punto con compás y beat (numerados desde 1 el primer compás
  del tramo; en modo continuar, desde el número que el ancla tiene en el proyecto,
  `bar_number_at` con `format_timestr_pos`, que respeta el offset de compases), 
  tipo (`down`, `beat` o `beat*`, un beat sin tap propio), posición tocada y nueva, 
  desvío, estado, referencia, ratio, marca (bloqueado, rechazado con el ataque 
  descartado, dudoso, baja confianza, o "sin marker" en los beats ignorados) y la 
  casilla "Sin snap". Clic en una fila mueve el cursor de edición a la posición resultante.
  La columna "Alt." (antes de las marcas) muestra, en los puntos ambiguos, el desvío del
  ataque alternativo contra el tap y su ratio; un clic en esa celda lleva el cursor ahí
  (`Preview.go_to_alt`) para comparar las dos posiciones. "Ambiguo" es la última marca
  en la prioridad (bloqueado, rechazado, dudoso, baja confianza, ambiguo): con otra
  marca, el alternativo se ve igual en "Alt.". "Copiar ambiguos" (junto a "Quitar
  bloqueos") pone en el portapapeles una línea por punto ambiguo (fila, compás y beat,
  tipo, referencia, tocado, nuevo, desvío, ratio, alternativo y distancia), para calibrar
  el umbral con otras canciones.
- **Sin snap:** deja el punto como se tocó y no se interpola. En un beat sin tap
  propio, de un compás por compás, vuelve al reparto uniforme. No está disponible
  para los beats ignorados.
- **Solo marcados:** la casilla "Solo marcados (N)", siempre apagada al abrir, deja en la
  tabla los puntos que `Preview.is_marked` da por marcados: rechazados, dudosos, de baja
  confianza o ambiguos. No cuentan los bloqueados, los sin marker (`inert`) ni los puntos
  sin ataque (sin cambio o interpolados) que no tengan otra marca: se revisan en la
  segunda pasada, y no hay ataque al que llevar el tap. Con el filtro activo, la fila
  actual del seguimiento es el último punto marcado anterior o igual a la posición.
- **Lista de marcados:** en cada recálculo y al abrir la ventana, la vista previa publica
  en el proyecto (`ProjExtState`, sección `NikTempoTapMarks`, clave `pos`) la posición
  tocada de cada marcado con tap propio, en orden y separadas por coma. Los `beat*` están
  en la tabla pero no en la lista, porque no hay marker que mover. Se vacía al aplicar,
  cancelar o cerrar con la X. `MarkGoNext` y `MarkGoPrev` recorren esa lista desde el
  cursor; el refresco la actualiza al mover un tap con `TapToCursor`.
- **Fila actual con el transporte detenido:** se compara contra la menor entre la
  posición tocada y la resultante, para que el cursor sobre el tap (tras `TapGo` o
  `MarkGo`) y sobre la posición resultante (clic en la fila) caigan en la misma fila;
  reproduciendo o en pausa se sigue comparando contra `pos`. Un clic en una fila o en
  "Alt." fija esa fila mientras el cursor siga donde lo dejó el clic.
- **Borrar los taps al aplicar:** casilla con estado inicial `clear_taps_after`.
- **Foco:** al soltar un control y al sacar el mouse de la ventana, el foco vuelve a
  la ventana principal (`ImGuiEditorFocus_common_logic.lua`), para usar los atajos de
  REAPER mientras se revisa; no mientras hay un control activo o un popup abierto.
- **Seguimiento de la reproducción:** la fila actual es la del último punto con
  posición resultante (`pos`) menor o igual a la de referencia (`Preview.index_at`,
  tolerancia de 1 ms). Antes del primer punto no hay fila actual y pasado el último
  queda el último. La referencia es `GetPlayPosition` reproduciendo o en pausa y el
  cursor de edición detenido. Se compara contra `pos` y no contra la posición
  tocada: el audio sigue en su lugar hasta aplicar, y la fila se enciende cuando
  suena el ataque que eligió el snap.
  - *Marca:* franja de 4 px y marco verdes sobre el rect de la fila (draw list), sin
    tocar el fondo ni el color del texto, así que no se mezcla con el tinte de las
    marcas, el texto atenuado ni la selección. En pausa va a media opacidad y
    detenido es solo un marco gris. La primera columna es un gutter vacío (con el
    `Selectable` de la fila) para que la franja no tape el número.
  - *Autoscroll:* solo cuando cambia la fila actual y esta sale de la parte superior
    del body (`1 - follow_band`); la deja a `follow_band` del borde superior.
    La casilla "Seguir la reproduccion" (`follow_default`) lo activa; el botón
    "Ir a la reproduccion" desplaza una vez y se habilita si la fila actual no se ve.
  - *Scroll manual:* cualquier cambio de `ScrollY` que no hizo el propio seguimiento
    (rueda, barra, carril) lo suspende `follow_suspend` segundos, con un texto gris
    en los controles. Solo reproduciendo o en pausa: detenido, un cambio del cursor
    lleva la tabla a su fila de inmediato, y al pasar de stop a play se descarta la
    suspensión y se desplaza en el primer frame. La rueda llega a la tabla con el
    foco devuelto a la ventana principal.
  - Un clic en una fila detenido mueve el cursor sin desplazar la tabla; durante el
    play, sin buscar la reproducción.
- **Aplicar y cancelar:** Aplicar entrega `Preview.measures` a `Plan.build`;
  cancelar o cerrar con la X termina el script (también durante el escaneo inicial). La
  ventana recuerda posición y tamaño para reabrirse donde estaba (ver §1).
- **Refresco:** la ventana compara cada 0,25 s la huella de los taps (`Read.signature`:
  id, posición, tipo y compás) y, cuando cambia y queda estable `refresh_debounce`
  segundos, relee, reagrupa y recalcula sobre las cachés, así que mover, agregar o borrar
  taps en el arrange no obliga a cerrar la ventana (`refresh_auto` lo activa; el botón
  "Releer taps" lo hace a mano). Con menos de dos downbeats se conserva el resultado
  anterior, aparece un aviso rojo y Aplicar queda deshabilitado.
- **Bloqueos por marker:** cada punto se identifica por el id de su marker de REAPER
  (`t<id>`), o por el del downbeat que reparte el beat y su número (`i<id>.<j>`), así que
  el bloqueo sigue a su tap aunque se mueva. Se guardan en el proyecto (`ProjExtState`,
  sección `NikTempoTapLocks`, clave `keys`), sobreviven a cerrar la ventana y se borran
  al aplicar con éxito o con el botón "Quitar bloqueos".
- **Tiempos:** la ventana muestra el escaneo inicial (tiempo real, con los cortes) y la
  duración del último cálculo.
- La casilla "Borrar los taps al aplicar" no se guarda en el proyecto.

### Lista de revisión

Para la segunda pasada: escuchar el click del mapa aplicado contra la música y arrastrar
con Ctrl+Alt los markers de tempo imprecisos. Es distinta de la lista de marcados, que es
de la primera pasada y se vacía al cerrar la ventana.

- **Qué entra:** puntos con tap propio (no `beat*`, no `inert`, no bloqueados) que
  terminaron interpolados (`i`), sin cambio (`k`, sin ataque) o de baja confianza (`l`, con
  su ratio), y solo si el plan tiene un marker de tempo en su posición (`pos` más
  `plan.delta`): quedan fuera los beats interiores de compases por compás y los compases
  que el plan omite. Los rechazados entran por el camino de sin cambio o interpolado. No
  entran los ambiguos ni los dudosos con ataque, porque tienen uno que los respalda, ni
  los bloqueados, que se verificaron a mano.
- **Armado:** `Review.arm`, que `Apply` llama justo después de `Map.apply`, en la corrida
  completa y en el modo continuar, y que informa el conteo en la consola. La corrida
  completa reemplaza toda la lista; el modo continuar reemplaza las entradas cuyo QN cae en
  el tramo reescrito y conserva las demás con su estado.
- **Identificación:** por la posición musical (QN) del marker, no por su tiempo ni su
  índice. Medido con `ProbeReviewKey` en un mapa de 23 markers: el QN, el compás y el beat
  no cambian ni con Ctrl+Alt (cambia el tiempo del marker arrastrado y el bpm del previo)
  ni con el arrastre simple (se desplazan en tiempo todos los posteriores). Por eso la
  navegación va al tiempo actual del marker aunque se lo haya arrastrado.
- **Guardado:** `ProjExtState`, sección `NikTempoTapReview`, clave `list`: entradas
  separadas por `|`, cada una `qn;código;ratio;tiempo;tiempo del marker siguiente;revisado`
  (los dos últimos pueden faltar en listas armadas antes). No son markers, porque el
  control remoto web los lista. Persiste con el proyecto y se vacía con `ReviewClear` o con
  una corrida que no continúa.
- **Validez:** Ctrl+Z no restaura el `ProjExtState`, así que tras deshacer un `Apply` la
  lista queda apuntando a markers que ya no existen. `Review.entries` marca cada entrada
  `valid` si hay hoy un marker de tempo en su QN (`QN_MATCH`) y no borra las inválidas:
  rehacer las recupera. Sin ninguna válida, `ReviewNext` y `ReviewPrev` avisan que la lista
  no corresponde al mapa actual.
- **Revisado:** una entrada pendiente y válida pasa a revisada si su marker cambió de tiempo
  (más de `DRAG_EPS`) y el siguiente no (menos de `STILL_EPS`), que es la firma del
  Ctrl+Alt; con el arrastre simple se mueven los dos y no se marca. Se guarda al
  detectarse y no se deshace con Ctrl+Z, porque es una decisión sobre el punto y no sobre
  el mapa. No lo detecta en el último marker (no tiene siguiente), en listas armadas antes
  de esta versión ni en un punto cuyo siguiente ya se había movido por un arrastre simple;
  en esos casos queda la casilla del panel.
- **Acciones:** `ReviewNext` y `ReviewPrev` van al marker pendiente siguiente o previo
  según la posición del cursor (sin memoria del último visitado) y avisan con un cuadro
  si no hay lista, si no corresponde al mapa o si no quedan pendientes. `ReviewClear` la
  borra tras confirmar.
- **Panel** (`ReviewPanel`, `TempoTapReviewUi_common_logic.lua`): tabla con número,
  compás.beat (`format_timestr_pos`), motivo, tiempo actual, desplazamiento desde el armado
  y casilla "Revisado". El encabezado muestra pendientes, revisados y sin marker, y "Solo
  pendientes" (encendido al abrir) oculta los revisados. Un clic en una fila lleva el
  cursor al marker sin buscar la reproducción. La fila actual es el último marker válido
  y visible anterior o igual a la posición (la reproducción si suena o está en pausa; si no,
  el cursor de edición), con franja verde y autoscroll hasta `BAND` del borde superior
  cuando cambia. La tabla se refresca cada 0,25 s, el foco vuelve a REAPER como en la vista
  previa y "Limpiar lista" confirma al terminar el frame.

## 8. Pendientes

- Que el fantasma de `Nik_TempoTools_GhostBar.lua` nazca bloqueado: hoy hay que
  tildar "Sin snap" a mano en la vista previa; queda guardado por marker, así que se
  hace una sola vez, y el propio script podría crear el bloqueo con la clave `t<id>`.
- Transición lineal de tempo en rallentandos largos: el plan escribe todos los markers
  sin tempo lineal.
- Mostrar en la vista previa los avisos de lectura de `Read.group` (compás inferido
  por conteo, taps ignorados antes del primer y después del último downbeat, dobles
  pulsaciones, nombres de compás inválidos), que `Apply` hoy descarta.
- Pre-roll y confirmación dentro de la ventana, en lugar de cuadros nativos, y Esc y
  Enter para cancelar y aplicar.
- Mediana local para la marca de dudoso: la mediana global marca tramos enteros de
  ataques reales cuando el tap venía tarde (seis puntos seguidos de +54 a +69 ms con
  ratio de x12 a x18 en una canción de tempo medio).
- Guardar las envolventes de amplitud en disco (por archivo, tamaño y fecha) para que
  reabrir `Apply` no vuelva a decodificar los stems: la corrida inicial de una canción
  de 2:24 con 6 stems ronda los 12 s. No es urgente.
- Verificar si REAPER reutiliza el número de un marker borrado: un bloqueo guardado
  podría caer en un tap nuevo (el botón "Quitar bloqueos" lo limpia).
- Comparar con más canciones los estados del snap (ajustado, interpolado, sin cambio)
  tras el paso a la grilla de la envolvente: las posiciones pueden diferir ~1 ms.
- **Calibrar la marca de ambiguo** con más canciones: hoy hay una sola (el hi-hat solo de
  la intro daba alternativos de 15 a 49 veces el `ratio` del elegido, todos mejores; con
  batería completa el resultado se repartía). Falta material con hi-hat fuerte y sin
  batería (piano y voz, donde la referencia es `@instrumental` o `@all`). Si el patrón se
  repite, evaluar que el snap elija solo el alternativo cuando es mucho más fuerte, y un
  botón "usar este ataque" para el resto; hoy se corrige moviendo el tap con las acciones
  del repaso.
- Fila actual de la vista previa con el transporte detenido, después de reproducir: en
  los puntos 17 y 21 de la canción de prueba (con "Alt." antes del tap) vuelve a ser la
  fila anterior, y la fijación por clic se pierde al mover el cursor. Pulir la regla.
- Los puntos sin ataque aislados entre dos anclas (sin cambio o interpolados) quedan
  fuera del filtro de marcados: un tap tan corrido que su ataque cae fuera de la ventana
  solo se ve en la segunda pasada. Evaluar un grupo propio si aparece con el uso.
- Lista de revisión: evaluar si deben entrar también los beats sin tap propio (`beat*`) y
  los puntos con ataque ambiguo o dudoso (hoy quedan fuera para no inflarla en canciones
  con pocos ataques), y si la detección de arrastre debe cubrir el último marker, que no
  tiene siguiente.
- Anticipaciones sistemáticas (acordes que entran antes del downbeat): offset
  constante por tramo, o snap desactivado en ese tramo.
- Variante de una sola tecla con anclas (taps de beat y downbeat solo como ancla):
  no implementada.
- Probar un count-in de un compás (`PREROLL_OVERRIDE` en la sonda de items).
- Proyectos con más items, markers o regiones; restitución de tempo markers
  posteriores al último downbeat.
- Generalizar el factor de BPM a todos los denominadores, p. ej. 5/8, que hoy se omite
  aunque la sección 5 lo mide (negras por pulso: 4/den, 1,5 para compuestos).
- Revisar la fórmula de `features/tempo_mapping.md` y `convert_simple_to_compound.lua`
  contra la medición de la sección 5 con un caso real de ReaBeat.
- Mover `is_instrumental` a `_Shared/`: hoy `TempoTools` carga el módulo del importador.
- Actualizar el item de click source de la plantilla (el regenerado sigue tempo y compás).
- Umbrales del detector (`snap_min_ratio`, `snap_abs_floor`): estimados con pocas canciones.

## 9. Qué adjuntar según la tarea

Ver "Qué adjuntar según la tarea (TempoTap)" en `00_CONTEXTO_GENERAL.md`.