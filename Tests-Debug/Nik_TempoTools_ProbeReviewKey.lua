local SECTION = "NikTempoToolsProbeReviewKey"
local KEY = "snapshot"

local function snapshot()
  local rows = {}
  for i = 0, reaper.CountTempoTimeSigMarkers(0) - 1 do
    local _, pos, measure, beat, bpm = reaper.GetTempoTimeSigMarker(0, i)
    rows[#rows + 1] = string.format("%d;%.6f;%.6f;%.6f;%.6f;%.6f", i, pos, measure, beat,
      reaper.TimeMap2_timeToQN(0, pos), bpm)
  end
  return table.concat(rows, "|")
end

local function parse(text)
  local rows, n = {}, 0
  for line in text:gmatch("[^|]+") do
    local i, pos, measure, beat, qn, bpm =
      line:match("^(%d+);([^;]+);([^;]+);([^;]+);([^;]+);([^;]+)$")
    rows[tonumber(i)] = {
      pos = tonumber(pos), measure = tonumber(measure), beat = tonumber(beat),
      qn = tonumber(qn), bpm = tonumber(bpm),
    }
    n = n + 1
  end
  return rows, n
end

local function say(text)
  reaper.ShowConsoleMsg(text .. "\n")
end

local saved = reaper.GetExtState(SECTION, KEY)
if saved == "" then
  local _, n = parse(snapshot())
  reaper.SetExtState(SECTION, KEY, snapshot(), false)
  say(string.format("foto guardada: %d markers de tempo. Arrastra uno y vuelve a correr la sonda.", n))
  return
end

local before, nb = parse(saved)
local after, na = parse(snapshot())
reaper.DeleteExtState(SECTION, KEY, false)
if nb ~= na then
  say(string.format("cambio la cantidad de markers (%d -> %d): sin comparacion", nb, na))
  return
end

local changed, max_dqn = 0, 0
for i = 0, nb - 1 do
  local a, b = before[i], after[i]
  local dt = (b.pos - a.pos) * 1000
  local dqn = b.qn - a.qn
  max_dqn = math.max(max_dqn, math.abs(dqn))
  if math.abs(dt) > 0.5 or math.abs(b.bpm - a.bpm) > 0.001 then
    changed = changed + 1
    say(string.format("marker %d: tiempo %+.1f ms | QN %+.6f | compas %+.0f | beat %+.6f | bpm %.3f -> %.3f",
      i, dt, dqn, b.measure - a.measure, b.beat - a.beat, a.bpm, b.bpm))
  end
end
say(string.format("markers con cambios: %d de %d | mayor variacion de QN en todo el mapa: %.6f", changed, nb, max_dqn))