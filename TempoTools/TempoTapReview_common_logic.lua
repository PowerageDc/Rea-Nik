local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Fix = dofile(script_dir .. "TempoTapFix_common_logic.lua")

local M = {}

local SECTION = "NikTempoTapReview"
local KEY = "list"
local TITLE = "Lista de revision"
local POS_EPS = 1e-6
local QN_EPS = 0.01
local QN_MATCH = 0.001
local DRAG_EPS = 0.001
local STILL_EPS = 0.0005

-- Motivo por el que un punto con tap propio entra a la lista: sin respaldo de un
-- ataque. "i" interpolado, "k" sin ataque (queda el tap), "l" baja confianza.
local function reason_of(p)
  if p.inert or p.locked or p.origin ~= "tapped" then return nil end
  if p.status == "interpolated" then return "i" end
  if p.status == "kept" then return "k" end
  if p.low then return "l" end
  return nil
end

local function split(item)
  local fields = {}
  for f in (item .. ";"):gmatch("([^;]*);") do fields[#fields + 1] = f end
  return fields
end

-- Entradas guardadas en el proyecto, separadas por "|": "qn;codigo;ratio;tiempo;
-- tiempo del marker siguiente;revisado". Los dos ultimos campos pueden faltar.
local function read()
  local _, text = reaper.GetProjExtState(0, SECTION, KEY)
  local list = {}
  for item in (text or ""):gmatch("[^|]+") do
    local f = split(item)
    if #f >= 4 and tonumber(f[1]) and tonumber(f[4]) then
      list[#list + 1] = {
        qn = tonumber(f[1]), code = f[2], ratio = tonumber(f[3]), time = tonumber(f[4]),
        ntime = tonumber(f[5] or ""), reviewed = f[6] == "1",
      }
    end
  end
  return list
end

local function write(list)
  table.sort(list, function(a, b) return a.qn < b.qn end)
  local parts = {}
  for i, e in ipairs(list) do
    parts[i] = string.format("%.6f;%s;%s;%.6f;%s;%s", e.qn, e.code,
      e.ratio and string.format("%.1f", e.ratio) or "", e.time,
      e.ntime and string.format("%.6f", e.ntime) or "", e.reviewed and "1" or "")
  end
  reaper.SetProjExtState(0, SECTION, KEY, table.concat(parts, "|"))
end

-- Tiempo del marker de tempo que sigue al que esta en pos, o nil si no hay.
local function next_marker_time(pos)
  local idx = reaper.FindTempoTimeSigMarker(0, pos + 0.0005)
  local ok, t = reaper.GetTempoTimeSigMarker(0, idx + 1)
  return ok and t or nil
end

-- Arma la lista despues de escribir el mapa. points: puntos anotados de la vista
-- previa. plan: el plan aplicado. Cada punto entra solo si tiene un marker de
-- tempo en el plan (los beats interiores de un compas por compas no lo tienen) y se
-- identifica por la posicion musical de ese marker, que no cambia al arrastrarlo.
-- Con plan.continuing se reemplazan las entradas del tramo reescrito y se
-- conservan las demas; si no, se reemplaza toda la lista.
-- Devuelve la cantidad de entradas nuevas.
function M.arm(points, plan)
  local fresh = {}
  local markers, mi = plan.markers, 1
  for _, p in ipairs(points) do
    local code = reason_of(p)
    if code then
      local target = p.pos + plan.delta
      while markers[mi] and markers[mi].pos < target - POS_EPS do mi = mi + 1 end
      local mk = markers[mi]
      if mk and math.abs(mk.pos - target) <= POS_EPS then
        fresh[#fresh + 1] = {
          qn = reaper.TimeMap2_timeToQN(0, mk.pos),
          code = code,
          ratio = code == "l" and p.ratio or nil,
          time = mk.pos,
          ntime = next_marker_time(mk.pos),
        }
      end
    end
  end

  local list = fresh
  if plan.continuing then
    local lo = reaper.TimeMap2_timeToQN(0, plan.first_pos) - QN_EPS
    local hi = reaper.TimeMap2_timeToQN(0, plan.last_pos) + QN_EPS
    list = {}
    for _, e in ipairs(read()) do
      if e.qn < lo or e.qn > hi then list[#list + 1] = e end
    end
    for _, e in ipairs(fresh) do list[#list + 1] = e end
  end
  write(list)
  return #fresh
end

-- Entradas de la lista con su estado en el mapa vigente: now es el tiempo actual
-- de su marker y valid indica si hay un marker de tempo en su posicion musical.
-- Al deshacer la aplicacion o borrar markers, las entradas sin marker quedan
-- invalidas; se validan al leer y no se borran, para que rehacer las recupere.
-- Las entradas pendientes cuyo marker cambio de tiempo mientras el siguiente no se
-- dan por revisadas (arrastre con Ctrl+Alt) y se guardan asi.
function M.entries()
  local qns = {}
  for i = 0, reaper.CountTempoTimeSigMarkers(0) - 1 do
    local _, pos = reaper.GetTempoTimeSigMarker(0, i)
    qns[#qns + 1] = reaper.TimeMap2_timeToQN(0, pos)
  end
  local list, k = read(), 1
  local detected = false
  for _, e in ipairs(list) do
    while qns[k] and qns[k] < e.qn - QN_MATCH do k = k + 1 end
    e.valid = qns[k] ~= nil and math.abs(qns[k] - e.qn) <= QN_MATCH
    e.now = reaper.TimeMap2_QNToTime(0, e.qn)
    if e.valid and not e.reviewed and e.ntime and math.abs(e.now - e.time) > DRAG_EPS then
      local nxt = next_marker_time(e.now)
      if nxt and math.abs(nxt - e.ntime) <= STILL_EPS then
        e.reviewed = true
        detected = true
      end
    end
  end
  if detected then write(list) end
  return list
end

-- Marca o desmarca como revisada la entrada con esa posicion musical.
function M.set_reviewed(qn, value)
  local list = read()
  for _, e in ipairs(list) do
    if math.abs(e.qn - qn) < 1e-5 then e.reviewed = value and true or false end
  end
  write(list)
end

-- Lleva el cursor al punto de revision siguiente (dir = 1) o previo (dir = -1)
-- respecto de su posicion, en el tiempo actual de cada marker.
function M.go(dir)
  local all = M.entries()
  local times, valid = {}, 0
  for _, e in ipairs(all) do
    if e.valid then
      valid = valid + 1
      if not e.reviewed then times[#times + 1] = e.now end
    end
  end
  local empty = "No hay lista de revisión: se arma al aplicar el mapa."
  if #all > 0 and valid == 0 then
    empty = "La lista de revisión no corresponde al mapa actual (¿se deshizo la aplicación?). ReviewClear la descarta."
  elseif valid > 0 then
    empty = "No quedan puntos de revisión pendientes."
  end
  Fix.go_list(times, dir, {
    title = TITLE,
    empty = empty,
    ahead = "No hay más puntos de revisión pendientes adelante.",
    behind = "No hay más puntos de revisión pendientes atrás.",
  })
end

function M.clear()
  reaper.SetProjExtState(0, SECTION, KEY, "")
end

function M.clear_confirm()
  local n = #read()
  if n == 0 then
    reaper.ShowMessageBox("No hay lista de revisión.", TITLE, 0)
    return
  end
  local text = string.format("¿Borrar la lista de revisión (%d puntos)?", n)
  if reaper.ShowMessageBox(text, TITLE, 1) == 1 then M.clear() end
end

return M