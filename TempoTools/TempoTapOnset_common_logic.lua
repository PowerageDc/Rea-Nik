local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Mvsep = dofile(script_dir .. "../MvsepImporter/MvsepImporter_common_logic.lua")

local M = {}

local SR = 22050
local HOP = 0.002
local PER_BLOCK = math.floor(SR * HOP + 0.5)
local BLOCK = PER_BLOCK / SR
local CHUNK_BLOCKS = 2000
local CONTEXT = 0.3
local MEDIAN_EPS = 1e-4
local PEAK_RADIUS = 2
local PAST_BLOCKS = 3

local DEFAULTS = { min_ratio = 2.5, abs_floor = 0.003 }

local function median_of(list)
  local s = {}
  for i, v in ipairs(list) do s[i] = v end
  table.sort(s)
  local n = #s
  if n == 0 then return 0 end
  if n % 2 == 1 then return s[(n + 1) // 2] end
  return (s[n // 2] + s[n // 2 + 1]) / 2
end

-- Amplitud (valor eficaz) por bloques de BLOCK segundos en una grilla fija de tiempo
-- de proyecto: el bloque b cubre [b * BLOCK, (b + 1) * BLOCK). Se calcula por trozos de
-- CHUNK_BLOCKS bloques, una sola vez por item y trozo, y se guarda en env.
-- Devuelve el trozo, o false si el item no tiene audio ahí.
local function decode_chunk(info, c)
  local chunk
  local take = reaper.GetActiveTake(info.item)
  if take and not reaper.TakeIsMIDI(take) then
    local start = c * CHUNK_BLOCKS * BLOCK - info.pos
    local lead = 0
    if start < 0 then
      lead = math.min(CHUNK_BLOCKS, math.ceil(-start / BLOCK))
      start = start + lead * BLOCK
    end
    local blocks = CHUNK_BLOCKS - lead
    if blocks > 0 then
      local n = blocks * PER_BLOCK
      local acc = reaper.CreateTakeAudioAccessor(take)
      local buf = reaper.new_array(n * 2)
      local ok = reaper.GetAudioAccessorSamples(acc, SR, 2, start, n, buf)
      reaper.DestroyAudioAccessor(acc)
      if ok == 1 then
        local s = buf.table()
        local amp = {}
        for b = 1, lead do amp[b] = 0 end
        local idx = 1
        for b = lead + 1, CHUNK_BLOCKS do
          local sum = 0
          for _ = 1, PER_BLOCK do
            local m = (s[idx] + s[idx + 1]) * 0.5
            sum = sum + m * m
            idx = idx + 2
          end
          amp[b] = math.sqrt(sum / PER_BLOCK)
        end
        chunk = amp
      end
    end
  end
  return chunk or false
end

-- Trozo de audio de un item desde env. Si falta y hay fetch, lo pide a quien maneja el
-- escaneo, que lo decodifica y lo guarda en env antes de volver; si no, lo decodifica acá.
local function load_chunk(info, env, c, fetch)
  local entry = env[info.item]
  if not entry then
    entry = {}
    env[info.item] = entry
  end
  local chunk = entry[c]
  if chunk == nil and fetch then
    fetch(info, c)
    chunk = entry[c]
  end
  if chunk == nil then
    chunk = decode_chunk(info, c)
    entry[c] = chunk
  end
  return chunk
end

-- Decodifica y guarda en env el trozo c del item si todavía no está.
function M.prefetch(env, info, c)
  local entry = env[info.item]
  if not entry then
    entry = {}
    env[info.item] = entry
  end
  if entry[c] == nil then
    entry[c] = decode_chunk(info, c)
  end
end

-- Suma de la amplitud de los items entre t0 y t1. Devuelve la lista de bloques y el
-- índice global del primero, o nil si ningún item tiene audio en ese rango.
local function summed_amplitude(items, env, fetch, t0, t1)
  local first = math.floor(t0 / BLOCK)
  local n = math.floor((t1 - t0) / BLOCK)
  if n < 8 then return nil end
  local last = first + n - 1

  local total = {}
  for i = 1, n do total[i] = 0 end
  local found = false
  for _, info in ipairs(items) do
    for c = first // CHUNK_BLOCKS, last // CHUNK_BLOCKS do
      local chunk = load_chunk(info, env, c, fetch)
      if chunk then
        found = true
        local base = c * CHUNK_BLOCKS
        for g = math.max(first, base), math.min(last, base + CHUNK_BLOCKS - 1) do
          total[g - first + 1] = total[g - first + 1] + chunk[g - base + 1]
        end
      end
    end
  end
  if not found then return nil end
  return total, first
end

-- Ataques cerca de t_center, dentro de ±half_window, ordenados por cercanía.
-- items: lista de items de audio cuya amplitud se suma.
-- opts.env: tabla que se conserva entre llamadas para no volver a leer el audio.
-- opts.fetch(info, c): pide un trozo de audio que falta en env; quien lo maneja lo
-- decodifica y lo guarda en env antes de volver.
-- Cada ataque: { t, ratio }. ratio = subida de amplitud / amplitud mediana local.
function M.candidates(items, t_center, half_window, opts)
  opts = opts or {}
  local min_ratio = opts.min_ratio or DEFAULTS.min_ratio
  local floor = opts.abs_floor or DEFAULTS.abs_floor

  local t0 = t_center - half_window - CONTEXT
  local t1 = t_center + half_window + CONTEXT
  local amp, first = summed_amplitude(items, opts.env or {}, opts.fetch, t0, t1)
  if not amp then return {} end

  local level = median_of(amp) + MEDIAN_EPS
  local flux = {}
  for k = 1, #amp do
    local past, count = 0, 0
    for j = math.max(1, k - PAST_BLOCKS), k - 1 do
      past = past + amp[j]
      count = count + 1
    end
    local base = count > 0 and past / count or amp[k]
    flux[k] = math.max(0, amp[k] - base)
  end

  local out = {}
  for k = 1, #flux do
    local t = (first + k - 0.5) * BLOCK
    if flux[k] > 0 and amp[k] >= floor and math.abs(t - t_center) <= half_window then
      local is_peak = true
      for j = math.max(1, k - PEAK_RADIUS), math.min(#flux, k + PEAK_RADIUS) do
        if flux[j] > flux[k] then
          is_peak = false
          break
        end
      end
      local ratio = flux[k] / level
      if is_peak and ratio >= min_ratio then
        out[#out + 1] = { t = t, ratio = ratio }
      end
    end
  end
  table.sort(out, function(a, b)
    return math.abs(a.t - t_center) < math.abs(b.t - t_center)
  end)
  return out
end

-- Items de stems que corresponden a una referencia del config: nombre de track
-- (sin distinguir mayúsculas), "@instrumental" o "@all".
function M.resolve(coll, token)
  local list = {}
  local wanted = token:lower()
  for _, s in ipairs(coll.stems) do
    if token == "@all"
      or (token == "@instrumental" and Mvsep.is_instrumental(s.track))
      or s.track:lower() == wanted then
      list[#list + 1] = s
    end
  end
  return list
end

return M