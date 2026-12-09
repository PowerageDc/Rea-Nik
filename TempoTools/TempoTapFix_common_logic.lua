local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local cfg = dofile(script_dir .. "TempoTools_config.lua")
local Base = dofile(script_dir .. "TempoTools_common_logic.lua")

local M = {}

local EXT_SECTION = "NikTempoTapFix"
local EXT_LAST = "last_id"
local EPS = 0.001
local TITLE = "Tap al cursor"

local function clamp(v, lo, hi)
  return math.max(lo, math.min(hi, v))
end

local function warn(text)
  reaper.ShowMessageBox(text, TITLE, 0)
end

local function list_taps()
  local taps = {}
  local i = 0
  while true do
    local ret, is_region, pos, _, name, idx, color = reaper.EnumProjectMarkers3(0, i)
    if ret == 0 then break end
    if not is_region and Base.is_tap_name(name) then
      taps[#taps + 1] = { id = idx, pos = pos, name = name, color = color }
    end
    i = i + 1
  end
  table.sort(taps, function(a, b) return a.pos < b.pos end)
  return taps
end

-- Devuelve los dos taps más cercanos a pos como { k = índice, d = distancia }.
local function nearest(taps, pos)
  local best, second
  for k, t in ipairs(taps) do
    local d = math.abs(t.pos - pos)
    if not best or d < best.d then
      second = best
      best = { k = k, d = d }
    elseif not second or d < second.d then
      second = { k = k, d = d }
    end
  end
  return best, second
end

-- El último tap visitado se recuerda para que, tras alejar el cursor con los
-- atajos de transiente, "siguiente" avance desde ese tap y no vuelva a caer en él.
local function last_id()
  return tonumber(reaper.GetExtState(EXT_SECTION, EXT_LAST))
end

local function remember(id)
  reaper.SetExtState(EXT_SECTION, EXT_LAST, tostring(id), false)
end

-- Ventana proporcional al intervalo con los taps vecinos, acotada por el config.
local function window_at(taps, k)
  local pos = taps[k].pos
  local before = taps[k - 1] and pos - taps[k - 1].pos or math.huge
  local after = taps[k + 1] and taps[k + 1].pos - pos or math.huge
  local spacing = math.min(before, after)
  return clamp(cfg.tapfix_window_ratio * spacing, cfg.tapfix_window_min, cfg.tapfix_window_max)
end

-- Lleva el cursor al tap siguiente (dir = 1) o previo (dir = -1).
function M.go(dir)
  local taps = list_taps()
  if #taps == 0 then return end
  local cur = reaper.GetCursorPosition()
  local near = nearest(taps, cur)
  local target

  if taps[near.k].id == last_id() then
    target = near.k + dir
  elseif dir > 0 then
    for k, t in ipairs(taps) do
      if t.pos > cur + EPS then
        target = k
        break
      end
    end
  else
    for k = #taps, 1, -1 do
      if taps[k].pos < cur - EPS then
        target = k
        break
      end
    end
  end

  local t = taps[target or 0]
  if not t then
    reaper.Help_Set(dir > 0 and "No hay más taps adelante" or "No hay más taps atrás", false)
    return
  end
  remember(t.id)
  reaper.SetEditCurPos2(0, t.pos, true, false)
end

-- Mueve al cursor de edición el tap más cercano, conservando nombre y color.
function M.to_cursor()
  local taps = list_taps()
  if #taps == 0 then
    warn("No hay taps en el proyecto.")
    return
  end

  local cur = reaper.GetCursorPosition()
  local best, second = nearest(taps, cur)
  local t = taps[best.k]
  if best.d < EPS then
    remember(t.id)
    return
  end

  local hw = window_at(taps, best.k)
  if best.d > hw then
    warn(string.format("El tap más cercano (%s en %.3f s) está a %.0f ms del cursor; el tope es %.0f ms.",
      t.name, t.pos, best.d * 1000, hw * 1000))
    return
  end

  if second and second.d < cfg.tapfix_ambiguity * best.d then
    warn(string.format("Hay dos taps cerca del cursor: %s en %.3f s (%.0f ms) y %s en %.3f s (%.0f ms).",
      t.name, t.pos, best.d * 1000, taps[second.k].name, taps[second.k].pos, second.d * 1000))
    return
  end

  local before, after = taps[best.k - 1], taps[best.k + 1]
  if (before and cur < before.pos + cfg.snap_min_gap)
      or (after and cur > after.pos - cfg.snap_min_gap) then
    warn("El cursor deja el tap pegado o por detrás de su vecino.")
    return
  end

  reaper.Undo_BeginBlock2(0)
  reaper.SetProjectMarker3(0, t.id, false, cur, 0, t.name, t.color)
  reaper.Undo_EndBlock2(0, "Tempo tap: mover tap al cursor", -1)
  remember(t.id)
  reaper.UpdateArrange()
end

return M