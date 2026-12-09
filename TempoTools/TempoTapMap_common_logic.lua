local M = {}

local EPS = 1e-6
local POS_TOLERANCE = 0.001
local BEAT_TOLERANCE = 0.01
local CONTINUE_EPS = 0.01
local MIN_SPAN = 0.05
local SHIFT_EPS = 0.0005

local function read_markers()
  local list = {}
  for i = 0, reaper.CountTempoTimeSigMarkers(0) - 1 do
    local _, pos, _, _, bpm, num, den, linear = reaper.GetTempoTimeSigMarker(0, i)
    list[#list + 1] = { idx = i, pos = pos, bpm = bpm, num = num, den = den, linear = linear }
  end
  return list
end

-- Posición desde la que se reemplazan los markers del mapa.
local function lower_bound(plan)
  if not plan.continuing then return EPS end
  local t = plan.first_pos
  if plan.prev_adjust then t = math.min(t, plan.prev_adjust.bar_time) end
  return t - CONTINUE_EPS
end

-- Continuación: el último marker previo al tramo se recalcula para que la línea de
-- compás de la grilla vigente (bar_time) caiga en el primer downbeat del plan, con la
-- misma cantidad de negras entre ambos. Devuelve el ajuste, o nil y el motivo.
-- No modifica el proyecto.
function M.prepare_continue(plan, bar_time)
  local lower = math.min(plan.first_pos, bar_time) - CONTINUE_EPS
  local prev
  for _, mk in ipairs(read_markers()) do
    if mk.pos < lower then prev = mk end
  end

  local adjust = {
    bar_time = bar_time,
    shift = plan.first_pos - bar_time,
  }
  if prev then
    if prev.linear then
      return nil, "El marker de tempo previo al tramo tiene transición lineal: no se puede reajustar."
    end
    adjust.pos, adjust.old_bpm = prev.pos, prev.bpm
    adjust.qn_prev = reaper.TimeMap2_timeToQN(0, prev.pos)
  else
    local num, den, bpm = reaper.TimeMap_GetTimeSigAtTime(0, 0)
    adjust.pos, adjust.old_bpm, adjust.num, adjust.den = 0, bpm, num, den
    adjust.qn_prev = 0
  end

  adjust.span = plan.first_pos - adjust.pos
  local qn = reaper.TimeMap2_timeToQN(0, bar_time) - adjust.qn_prev
  if adjust.span < MIN_SPAN or qn <= 0 then
    return nil, "El primer downbeat queda demasiado cerca del marker de tempo previo para reajustarlo."
  end
  adjust.new_bpm = qn * 60 / adjust.span
  adjust.skip = math.abs(adjust.shift) < SHIFT_EPS
  return adjust
end

-- Reemplaza el mapa de tempo desde el inicio (o desde el primer downbeat del plan,
-- si es una continuación) hasta el último downbeat del plan.
-- Los markers posteriores se conservan y se vuelven a su posición original
-- en una segunda pasada. Devuelve esos markers posteriores tal como estaban.
function M.apply(plan)
  local existing = read_markers()
  local in_range, tail = {}, {}
  local has_zero = false
  local lower = lower_bound(plan)
  for _, mk in ipairs(existing) do
    if mk.pos <= EPS then
      has_zero = true
    elseif mk.pos < lower then
      -- anterior al tramo: se conserva
    elseif mk.pos <= plan.last_pos + EPS then
      in_range[#in_range + 1] = mk.idx
    else
      tail[#tail + 1] = mk
    end
  end

  for k = #in_range, 1, -1 do
    reaper.DeleteTempoTimeSigMarker(0, in_range[k])
  end

  local adjust = plan.prev_adjust
  if plan.continuing and adjust and not adjust.skip then
    local found
    for i = 0, reaper.CountTempoTimeSigMarkers(0) - 1 do
      local _, pos, _, _, _, num, den, linear = reaper.GetTempoTimeSigMarker(0, i)
      if math.abs(pos - adjust.pos) < POS_TOLERANCE then
        found = { idx = i, num = num, den = den, linear = linear }
        break
      end
    end
    if found then
      reaper.SetTempoTimeSigMarker(0, found.idx, adjust.pos, -1, -1,
        adjust.new_bpm, found.num, found.den, found.linear)
    else
      reaper.SetTempoTimeSigMarker(0, -1, 0, -1, -1,
        adjust.new_bpm, adjust.num, adjust.den, false)
    end
  end

  if not plan.continuing then
    reaper.SetTempoTimeSigMarker(0, has_zero and 0 or -1, 0, -1, -1,
      plan.init.bpm, plan.init.num, plan.init.den, false)
  end

  for _, mk in ipairs(plan.markers) do
    reaper.SetTempoTimeSigMarker(0, -1, mk.pos, -1, -1, mk.bpm, mk.num or 0, mk.den or 0, false)
  end

  local first_tail = reaper.CountTempoTimeSigMarkers(0) - #tail
  for k, mk in ipairs(tail) do
    reaper.SetTempoTimeSigMarker(0, first_tail + k - 1, mk.pos, -1, -1,
      mk.bpm, mk.num, mk.den, mk.linear)
  end

  return tail
end

-- Compara el mapa resultante con el plan. No modifica nada.
function M.verify(plan, tail)
  local report = {
    inserted = 0,
    expected = #plan.markers,
    max_dev = 0,
    off_grid = 0,
    bad_seq = 0,
    tail_dev = 0,
  }

  local current = read_markers()
  local lower = lower_bound(plan)
  for _, mk in ipairs(current) do
    if mk.pos > lower and mk.pos <= plan.last_pos + POS_TOLERANCE then
      report.inserted = report.inserted + 1
      local planned = plan.markers[report.inserted]
      if planned then
        report.max_dev = math.max(report.max_dev, math.abs(mk.pos - planned.pos))
      end
    end
  end

  local prev_measure
  for _, t in ipairs(plan.downbeats) do
    local beats, measure, cml = reaper.TimeMap2_timeToBeats(0, t)
    local off = beats
    if cml and cml > 0 and beats > cml / 2 then
      off = cml - beats
    end
    if off > BEAT_TOLERANCE then
      report.off_grid = report.off_grid + 1
    end
    if prev_measure and measure - prev_measure ~= 1 then
      report.bad_seq = report.bad_seq + 1
    end
    prev_measure = measure
  end

  local n = #current
  for k, mk in ipairs(tail) do
    local now = current[n - #tail + k]
    if now then
      report.tail_dev = math.max(report.tail_dev, math.abs(now.pos - mk.pos))
    end
  end

  return report
end

return M