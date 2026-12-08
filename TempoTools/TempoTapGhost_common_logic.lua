local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Plan = dofile(script_dir .. "TempoTapPlan_common_logic.lua")

local M = {}

local MIN_GAP = 0.08

local function quarters(num, den)
  return num * 4 / den
end

-- "12/8" -> 12, 8. Devuelve nil si no es un compás con conversión de BPM validada.
function M.parse_timesig(text)
  local n, d = text:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
  n, d = tonumber(n), tonumber(d)
  if n and d and n >= 1 and Plan.bpm_factor(n, d) then
    return n, d
  end
  return nil
end

-- Los primeros `count` downbeats con posición mayor a pos. taps: salida de read_taps.
function M.following_downbeats(taps, pos, count)
  local found = {}
  for _, t in ipairs(taps) do
    if t.is_down and t.pos > pos then
      found[#found + 1] = t
      if #found == count then break end
    end
  end
  return found
end

-- Posición del último tap anterior a pos, o nil.
function M.previous_pos(taps, pos)
  local prev
  for _, t in ipairs(taps) do
    if t.pos < pos then prev = t.pos end
  end
  return prev
end

-- Downbeat de un compás que empieza en silencio y que, a igual tempo, dura lo que
-- corresponde a su compás comparado con el del primer compás a tempo.
-- downs: los downbeats a tempo que siguen a la pausa (dos como mínimo), cada uno con
-- pos y su compás declarado (num, den) o nil.
-- ghost_sig, next_sig: { num, den } del fantasma y del primer compás a tempo.
-- Devuelve { pos, dur, bpm, drift } o (nil, motivo). drift es la variación relativa del
-- tempo del segundo compás a tempo respecto del primero (nil con solo dos downbeats).
function M.ghost(downs, prev_pos, ghost_sig, next_sig)
  local per_quarter = (downs[2].pos - downs[1].pos) / quarters(next_sig.num, next_sig.den)
  local dur = per_quarter * quarters(ghost_sig.num, ghost_sig.den)
  local pos = downs[1].pos - dur
  if prev_pos and pos - prev_pos < MIN_GAP then
    return nil, "el fantasma cae sobre el último tap anterior o antes de él"
  end
  local res = { pos = pos, dur = dur, bpm = 60 / per_quarter }
  if downs[3] then
    local sig = downs[2].num and downs[2] or next_sig
    local second = (downs[3].pos - downs[2].pos) / quarters(sig.num, sig.den)
    res.drift = second / per_quarter - 1
  end
  return res
end

return M