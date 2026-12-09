local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local cfg = dofile(script_dir .. "../TempoTools/TempoTools_config.lua")
local Items = dofile(script_dir .. "../TempoTools/TempoTapItems_common_logic.lua")
local Onset = dofile(script_dir .. "../TempoTools/TempoTapOnset_common_logic.lua")

local SR = 22050
local HOP = 0.002
local WINDOW = 0.8
local FRACTIONS = { 0.05, 0.25, 0.5, 0.75, 0.95 }
local REPS = 3

local per_block = math.floor(SR * HOP + 0.5)
local n_blocks = math.floor(WINDOW / HOP)
local n = n_blocks * per_block

local function now_ms()
  return reaper.time_precise() * 1000
end

local function say(fmt, ...)
  reaper.ShowConsoleMsg(string.format(fmt, ...) .. "\n")
end

local function rms(s)
  local idx, acc = 1, 0
  for _ = 1, n_blocks do
    local sum = 0
    for _ = 1, per_block do
      local m = (s[idx] + s[idx + 1]) * 0.5
      sum = sum + m * m
      idx = idx + 2
    end
    acc = acc + math.sqrt(sum / per_block)
  end
  return acc
end

reaper.ClearConsole()
local coll = Items.collect(cfg)
local refs = Onset.resolve(coll, "Drums")
if #refs == 0 then
  say("No hay item de Drums")
  return
end

local info = refs[1]
local take = reaper.GetActiveTake(info.item)
local src = reaper.GetMediaItemTake_Source(take)
local len = reaper.GetMediaItemInfo_Value(info.item, "D_LENGTH")
say("fuente: %s", tostring(reaper.GetMediaSourceFileName(src)))
say("tipo %s | %d Hz | %d canales | playrate %.3f | FX del take %d | largo %.1f s",
  tostring(reaper.GetMediaSourceType(src)), reaper.GetMediaSourceSampleRate(src),
  reaper.GetMediaSourceNumChannels(src),
  reaper.GetMediaItemTakeInfo_Value(take, "D_PLAYRATE"), reaper.TakeFX_GetCount(take), len)

say("--- un acceso nuevo por lectura ---")
for _, f in ipairs(FRACTIONS) do
  local rel = len * f
  for rep = 1, REPS do
    local a = now_ms()
    local acc = reaper.CreateTakeAudioAccessor(take)
    local b = now_ms()
    local buf = reaper.new_array(n * 2)
    reaper.GetAudioAccessorSamples(acc, SR, 2, rel, n, buf)
    local c = now_ms()
    reaper.DestroyAudioAccessor(acc)
    local s = buf.table()
    local d = now_ms()
    rms(s)
    local e = now_ms()
    say("%3.0f%% (%.1f s) rep %d: crear %.1f | leer %.1f | tabla %.1f | rms %.1f ms",
      f * 100, rel, rep, b - a, c - b, d - c, e - d)
  end
end

say("--- un solo acceso, lecturas en orden creciente ---")
local acc = reaper.CreateTakeAudioAccessor(take)
for rep = 1, REPS do
  for _, f in ipairs(FRACTIONS) do
    local buf = reaper.new_array(n * 2)
    local a = now_ms()
    reaper.GetAudioAccessorSamples(acc, SR, 2, len * f, n, buf)
    say("rep %d, %3.0f%%: leer %.1f ms", rep, f * 100, now_ms() - a)
  end
end
reaper.DestroyAudioAccessor(acc)