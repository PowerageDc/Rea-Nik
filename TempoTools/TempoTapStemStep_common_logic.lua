local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local StemBus = dofile(script_dir .. "../_Shared/StemBus_common_logic.lua")

local M = {}

local TITLE = "Selector de stems"
local CMD_SCROLL_SELECTED_INTO_VIEW = 40913

-- Tracks del Stem Bus que tienen al menos un item, en el orden del proyecto.
local function stem_tracks(bus)
  local list = {}
  for _, tr in ipairs(StemBus.get_folder_children(bus)) do
    if reaper.CountTrackMediaItems(tr) > 0 then
      list[#list + 1] = tr
    end
  end
  return list
end

-- Track de partida: el del primer item seleccionado; si no hay, el primer track
-- seleccionado.
local function current_track()
  if reaper.CountSelectedMediaItems(0) > 0 then
    return reaper.GetMediaItem_Track(reaper.GetSelectedMediaItem(0, 0))
  end
  if reaper.CountSelectedTracks(0) > 0 then
    return reaper.GetSelectedTrack(0, 0)
  end
  return nil
end

local function index_of(list, track)
  for i, tr in ipairs(list) do
    if tr == track then return i end
  end
  return nil
end

-- Item que cubre el cursor; si ninguno lo cubre, el de borde más cercano.
-- Entre varios que lo cubren gana el que empezó más tarde.
local function pick_item(track, cur)
  local covering, covering_start
  local closest, closest_dist
  for i = 0, reaper.CountTrackMediaItems(track) - 1 do
    local item = reaper.GetTrackMediaItem(track, i)
    local pos = reaper.GetMediaItemInfo_Value(item, "D_POSITION")
    local fin = pos + reaper.GetMediaItemInfo_Value(item, "D_LENGTH")
    if cur >= pos and cur <= fin then
      if not covering_start or pos > covering_start then
        covering, covering_start = item, pos
      end
    else
      local d = math.min(math.abs(cur - pos), math.abs(cur - fin))
      if not closest_dist or d < closest_dist then
        closest, closest_dist = item, d
      end
    end
  end
  return covering or closest
end

-- Pasa al stem siguiente (dir = 1) o previo (dir = -1), con vuelta en los
-- extremos, y deja seleccionados solo ese track y su item bajo el cursor.
function M.step(dir)
  local bus = StemBus.find_bus_track()
  if not bus then
    reaper.ShowMessageBox("No se encontró el Stem Bus.", TITLE, 0)
    return
  end
  local list = stem_tracks(bus)
  if #list == 0 then
    reaper.ShowMessageBox("El Stem Bus no tiene tracks con items.", TITLE, 0)
    return
  end

  local from = index_of(list, current_track())
  local target
  if from then
    target = (from - 1 + dir) % #list + 1
  else
    target = dir > 0 and 1 or #list
  end

  local track = list[target]
  local item = pick_item(track, reaper.GetCursorPosition())
  if not item then return end

  reaper.SelectAllMediaItems(0, false)
  reaper.SetMediaItemSelected(item, true)
  reaper.SetOnlyTrackSelected(track)
  reaper.Main_OnCommand(CMD_SCROLL_SELECTED_INTO_VIEW, 0)
  reaper.UpdateArrange()

  local _, name = reaper.GetTrackName(track)
  reaper.Help_Set("Stem: " .. name, false)
end

return M