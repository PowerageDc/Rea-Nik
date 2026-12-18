-- TempoTapPreview_common_logic.lua
-- Modelo de la vista previa del snap: corre Snap.run con los bloqueos del
-- usuario y la politica de puntos sin ataque, y deja los puntos anotados y
-- resumidos para que una UI los dibuje. No usa ImGui ni modifica el proyecto,
-- salvo el cursor de edicion en goto.

local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Snap = dofile(script_dir .. "TempoTapSnap_common_logic.lua")
local Onset = dofile(script_dir .. "TempoTapOnset_common_logic.lua")

local M = {}

local INTERP_MAX_LIMIT = 16
M.INTERP_MAX_LIMIT = INTERP_MAX_LIMIT

local INDEX_EPS = 0.001

-- Cede el control al terminar el paso del escaneo en curso. Fuera de una corrutina o
-- sin paso activo no hace nada.
local function maybe_yield(S)
  if S.slice_end and reaper.time_precise() >= S.slice_end and coroutine.isyieldable() then
    coroutine.yield()
  end
end

local function view_cfg(S)
  return setmetatable({
    snap_unanchored = S.policy,
    snap_interp_max = S.interp_max,
    snap_inner_beats = S.inner_beats,
  }, { __index = S.cfg })
end

local EXT_SECTION = "NikTempoTapLocks"
local EXT_KEY = "keys"
local MARKS_SECTION = "NikTempoTapMarks"
local MARKS_KEY = "pos"

-- Bloqueos guardados en el proyecto: claves de marker separadas por coma.
local function load_locks()
  local _, text = reaper.GetProjExtState(0, EXT_SECTION, EXT_KEY)
  local set = {}
  for key in (text or ""):gmatch("[^,]+") do set[key] = true end
  return set
end

local function save_locks(S)
  local keys = {}
  for key in pairs(S.lock_keys) do
    if key:match("^[ti]") then keys[#keys + 1] = key end
  end
  table.sort(keys)
  reaper.SetProjExtState(0, EXT_SECTION, EXT_KEY, table.concat(keys, ","))
end

-- Una etiqueta por punto, en el orden de Snap.run: compas, beat, origen y la clave
-- estable del punto. La clave es el id del marker de su tap o, si no tiene tap
-- propio, el del downbeat que lo reparte con su numero de beat. Sin ids (compases
-- armados a mano) cae a una clave por indice, que no se guarda.
local function build_labels(S)
  local labels = {}
  local function add(bar, beat, origin, key)
    labels[#labels + 1] = {
      bar = bar, beat = beat, origin = origin, key = key or ("k" .. (#labels + 1)),
    }
  end
  for i, m in ipairs(S.measures) do
    for j, b in ipairs(m.beats) do
      local key
      if b.id then
        key = "t" .. b.id
      elseif b.owner then
        key = "i" .. b.owner .. "." .. j
      end
      add(i, j, b.origin, key)
    end
  end
  local last = S.measures[#S.measures]
  add(#S.measures + 1, 1, "tapped", last.close_id and ("t" .. last.close_id) or nil)
  return labels
end

-- Agrega a cada punto el compas, el beat, el origen y las marcas de lectura.
local function annotate(S, res)
  for k, p in ipairs(res.points) do
    local l = S.labels[k]
    p.bar, p.beat, p.origin = l.bar + S.bar_offset, l.beat, l.origin
    p.low = p.status == "snapped" and p.ratio < S.cfg.snap_high_ratio
  end
end

-- Punto que pide revision en la primera pasada: tiene una marca de lectura y se
-- puede corregir moviendo su tap. Los rechazados cuentan; no cuentan los
-- bloqueados, los sin marker ni los puntos sin ataque que no tienen marca.
function M.is_marked(p)
  if p.inert or p.locked then return false end
  return (p.rejected or p.outlier or p.low or p.ambiguous) and true or false
end

-- Publica en el proyecto la posicion tocada de cada punto marcado con tap propio,
-- en orden y separadas por coma. Un beat sin tap propio no tiene marker que mover.
function M.publish_marks(S)
  if not S.res then return end
  local list = {}
  for _, p in ipairs(S.res.points) do
    if M.is_marked(p) and p.origin == "tapped" then
      list[#list + 1] = string.format("%.6f", p.raw)
    end
  end
  reaper.SetProjExtState(0, MARKS_SECTION, MARKS_KEY, table.concat(list, ","))
end

function M.clear_marks()
  reaper.SetProjExtState(0, MARKS_SECTION, MARKS_KEY, "")
end

local function summarize(S, res)
  local s = {
    total = #res.points,
    down = { snapped = 0, interpolated = 0, kept = 0 },
    beat = { snapped = 0, interpolated = 0, kept = 0 },
    low = 0, outlier = 0, rejected = 0, locked = 0, to_beat = 0, inert = 0,
    ambiguous = 0, marked = 0,
    median_shift = res.median_shift,
    irregularity_raw = res.irregularity_raw,
    irregularity_new = res.irregularity_new,
  }
  for _, p in ipairs(res.points) do
    if p.inert then
      s.inert = s.inert + 1
    else
      s[p.kind][p.status] = s[p.kind][p.status] + 1
    end
    if p.low then s.low = s.low + 1 end
    if p.ambiguous then s.ambiguous = s.ambiguous + 1 end
    if M.is_marked(p) then s.marked = s.marked + 1 end
    if p.outlier then s.outlier = s.outlier + 1 end
    if p.rejected then s.rejected = s.rejected + 1 end
    if p.locked and not p.inert then s.locked = s.locked + 1 end
  end
  for i, m in ipairs(res.measures) do
    if m.mode == "beat" and S.measures[i].mode == "bar" then
      s.to_beat = s.to_beat + 1
    end
  end
  return s
end

function M.recompute(S)
  local t0 = reaper.time_precise()
  S.labels = build_labels(S)
  local locked = {}
  for k, l in ipairs(S.labels) do
    if S.lock_keys[l.key] then locked[k] = true end
  end
  S.locked = locked
  local res = Snap.run(S.measures, S.coll, view_cfg(S), {
    locked = locked, cache = S.cache, env = S.env, fetch = S.fetch, progress = S.report,
  })
  annotate(S, res)
  S.res = res
  S.summary = summarize(S, res)
  M.publish_marks(S)
  S.last_ms = (reaper.time_precise() - t0) * 1000
end

-- measures: salida de Read.group. coll: salida de Items.collect.
-- opts.bar_offset: compases que se suman a la numeración de la tabla (0: el primer
-- compás del tramo es el 1).
-- Estado: { res, summary, policy, interp_max, inner_beats, clear_taps, locked, ... }
--   S.res      resultado de Snap.run con puntos anotados (bar, beat, origin, low)
--   S.summary  conteos por tipo y estado, marcas, desplazamiento y irregularidad
function M.new(measures, coll, cfg, opts)
  opts = opts or {}
  local S = {
    measures = measures,
    coll = coll,
    cfg = cfg,
    bar_offset = opts.bar_offset or 0,
    lock_keys = load_locks(),
    cache = {},
    env = {},
    policy = cfg.snap_unanchored,
    interp_max = cfg.snap_interp_max,
    inner_beats = Snap.inner_mode(cfg.snap_inner_beats),
    clear_taps = cfg.clear_taps_after and true or false,
  }
  S.fetch = function(info, c)
    if coroutine.isyieldable() then
      coroutine.yield({ info = info, c = c })
    end
  end
  S.report = function(kind, k, n)
    S.pass = { kind = kind, k = k, n = n }
    maybe_yield(S)
  end
  if opts.async then
    S.pass = { kind = "down", k = 0, n = 0 }
    S.scan_started = reaper.time_precise()
    S.scan = coroutine.create(function() M.recompute(S) end)
  else
    M.recompute(S)
    S.first_ms = S.last_ms
  end
  return S
end

-- Avanza el escaneo inicial durante cfg.scan_slice segundos como máximo (un trozo de
-- audio ya iniciado no se interrumpe). Requiere Preview.new con opts.async.
-- Devuelve true mientras siga en curso. El estado S.res y S.summary existe recién
-- cuando termina.
function M.step(S)
  if not S.scan then return false end
  S.slice_end = reaper.time_precise() + S.cfg.scan_slice
  while true do
    local ok, request = coroutine.resume(S.scan)
    if not ok then
      local trace = debug.traceback(S.scan, tostring(request))
      S.scan = nil
      S.slice_end = nil
      error(trace, 0)
    end
    if coroutine.status(S.scan) == "dead" then
      S.scan = nil
      S.slice_end = nil
      S.first_ms = (reaper.time_precise() - S.scan_started) * 1000
      return false
    end
    if request then
      Onset.prefetch(S.env, request.info, request.c)
    end
    if reaper.time_precise() >= S.slice_end then
      S.slice_end = nil
      return true
    end
  end
end

-- Deja el punto k como se toco (o lo vuelve a anclar).
function M.toggle_lock(S, k)
  local p = S.res.points[k]
  if not p or p.inert then return end
  local key = S.labels[k].key
  S.lock_keys[key] = (not S.lock_keys[key]) or nil
  save_locks(S)
  M.recompute(S)
end

-- Reemplaza los compases de entrada (taps movidos, agregados o borrados) y
-- recalcula sobre la cache y los bloqueos, que siguen a su marker. Sin compases no
-- hay snap posible: se conserva el resultado anterior y el motivo queda en
-- S.refresh_error. Devuelve true si recalculo.
function M.refresh(S, measures, bar_offset, reason)
  if not measures or #measures == 0 then
    S.refresh_error = reason or "sin compases"
    return false
  end
  S.measures = measures
  S.bar_offset = bar_offset or S.bar_offset
  S.refresh_error = nil
  M.recompute(S)
  return true
end

function M.clear_locks(S)
  S.lock_keys = {}
  save_locks(S)
  M.recompute(S)
end

-- Descarta los bloqueos guardados sin recalcular.
function M.forget_locks(S)
  S.lock_keys = {}
  save_locks(S)
end

-- policy: "interpolate" o "keep".
function M.set_policy(S, policy)
  if policy ~= "interpolate" and policy ~= "keep" then return end
  if S.policy == policy then return end
  S.policy = policy
  M.recompute(S)
end

-- mode: "all" (los beats interiores, tocados o segun los ataques, dan un marker por
-- beat), "tapped" (solo los beats con tap propio; el resto queda repartido) u "off"
-- (se ignoran todos y cada compas queda con un tempo). Acepta tambien true y false.
function M.set_inner_beats(S, mode)
  mode = Snap.inner_mode(mode)
  if S.inner_beats == mode then return end
  S.inner_beats = mode
  M.recompute(S)
end

function M.set_interp_max(S, n)
  n = math.max(1, math.min(INTERP_MAX_LIMIT, math.floor(n)))
  if S.interp_max == n then return end
  S.interp_max = n
  M.recompute(S)
end

-- Mueve el cursor de edicion al punto k, en su posicion resultante.
function M.go_to(S, k)
  local p = S.res.points[k]
  if p then reaper.SetEditCurPos(p.pos, true, false) end
end

-- Mueve el cursor de edicion al ataque alternativo del punto k.
function M.go_to_alt(S, k)
  local p = S.res.points[k]
  if p and p.alt_pos then reaper.SetEditCurPos(p.alt_pos, true, false) end
end

-- Indice del ultimo punto cuya posicion resultante es <= t, con INDEX_EPS de
-- tolerancia. nil si t esta antes del primero; pasado el ultimo, el ultimo.
-- Supone posiciones no decrecientes. Con by_tap, la referencia de cada punto es la
-- menor entre su posicion tocada y la resultante, para que un cursor sobre el tap o
-- sobre la posicion resultante caiga en la misma fila.
function M.index_at(S, t, by_tap)
  local pts = S.res.points
  local lo, hi, found = 1, #pts, nil
  while lo <= hi do
    local mid = (lo + hi) // 2
    local p = pts[mid]
    local at = by_tap and math.min(p.raw, p.pos) or p.pos
    if at <= t + INDEX_EPS then
      found = mid
      lo = mid + 1
    else
      hi = mid - 1
    end
  end
  return found
end

-- Compases resultantes, para Plan.build.
function M.measures(S)
  return S.res.measures
end

return M