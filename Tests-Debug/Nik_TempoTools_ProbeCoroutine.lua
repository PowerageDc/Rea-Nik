local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local cfg = dofile(script_dir .. "../TempoTools/TempoTools_config.lua")
local Items = dofile(script_dir .. "../TempoTools/TempoTapItems_common_logic.lua")
local Read = dofile(script_dir .. "../TempoTools/TempoTapRead_common_logic.lua")
local Onset = dofile(script_dir .. "../TempoTools/TempoTapOnset_common_logic.lua")

local function say(fmt, ...)
  reaper.ShowConsoleMsg(string.format(fmt, ...) .. "\n")
end

local function chunk_stats(env)
  local loaded, empty = 0, 0
  for _, entry in pairs(env) do
    for _, chunk in pairs(entry) do
      if chunk then loaded = loaded + 1 else empty = empty + 1 end
    end
  end
  return loaded, empty
end

reaper.ClearConsole()
local coll = Items.collect(cfg)
local drums = Onset.resolve(coll, "Drums")
local measures = Read.group(Read.read_taps())
if #drums == 0 or #measures == 0 then
  say("faltan stems de Drums o taps")
  return
end
local pos = measures[#measures // 2 + 1].start

local direct_env = {}
local direct = #Onset.candidates(drums, pos, 0.1, { env = direct_env })
local loaded, empty = chunk_stats(direct_env)
say("directo: %d candidatos | trozos con audio %d, sin audio %d", direct, loaded, empty)

local co_env = {}
local yields = 0
local co = coroutine.create(function()
  return #Onset.candidates(drums, pos, 0.1, {
    env = co_env,
    tick = function()
      yields = yields + 1
      coroutine.yield()
    end,
  })
end)

local function pump()
  local ok, result = coroutine.resume(co)
  if not ok then
    say("corrutina: error: %s", tostring(result))
    return
  end
  if coroutine.status(co) == "dead" then
    local l, e = chunk_stats(co_env)
    say("corrutina: %d candidatos | trozos con audio %d, sin audio %d | cortes %d",
      result, l, e, yields)
    return
  end
  reaper.defer(pump)
end
reaper.defer(pump)