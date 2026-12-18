local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local cfg = dofile(script_dir .. "TempoTools_config.lua")
local Base = dofile(script_dir .. "TempoTools_common_logic.lua")
local Read = dofile(script_dir .. "TempoTapRead_common_logic.lua")
local Plan = dofile(script_dir .. "TempoTapPlan_common_logic.lua")
local Items = dofile(script_dir .. "TempoTapItems_common_logic.lua")
local Map = dofile(script_dir .. "TempoTapMap_common_logic.lua")
local Review = dofile(script_dir .. "TempoTapReview_common_logic.lua")
local Preview = dofile(script_dir .. "TempoTapPreview_common_logic.lua")
local PreviewUi = dofile(script_dir .. "TempoTapPreviewUi_common_logic.lua")

local TITLE = "Tempo taps"

local function show(text, kind)
  return reaper.ShowMessageBox(text, TITLE, kind or 0)
end

local function warnings_text(list)
  local lines = {}
  for _, w in ipairs(list) do
    lines[#lines + 1] = "- " .. (type(w) == "table" and w.text or w)
  end
  return table.concat(lines, "\n")
end

local coll = Items.collect(cfg)
local scoped = false
local ts_start, ts_end = reaper.GetSet_LoopTimeRange(false, false, 0, 0, false)
if ts_end - ts_start > 0.001 then
  scoped = true
end

-- Lee los taps (los del time selection que habia al abrir, si lo hubo) y los agrupa.
local function read_measures()
  local taps = Read.read_taps()
  if scoped then
    local inside = {}
    for _, t in ipairs(taps) do
      if t.pos >= ts_start and t.pos <= ts_end then inside[#inside + 1] = t end
    end
    taps = inside
  end
  local group_opts
  if scoped and #taps > 0 then
    local num, den = reaper.TimeMap_GetTimeSigAtTime(0, taps[1].pos)
    group_opts = { num = num, den = den }
  end
  return Read.group(taps, group_opts)
end

local tapped, group_warnings = read_measures()
if #tapped == 0 then
  show("No hay compases para mapear:\n" .. warnings_text(group_warnings))
  return
end
local proj_num, proj_den, proj_bpm = reaper.TimeMap_GetTimeSigAtTime(0, 0)

local function build(measures, preroll_bars, prev)
  return Plan.build(measures, {
    proj_num = proj_num,
    proj_den = proj_den,
    proj_bpm = proj_bpm,
    preroll_bars = preroll_bars,
    init_source = cfg.init_source,
    continuing = scoped,
    prev_num = prev and prev.num,
    prev_den = prev and prev.den,
  })
end

local function nearest_bar_start(t)
  local beats, measure, cml = reaper.TimeMap2_timeToBeats(0, t)
  local m = measure
  if cml and cml > 0 and beats > cml / 2 then m = measure + 1 end
  return reaper.TimeMap2_beatsToTime(0, 0, m)
end

-- Número de compás que muestra REAPER en la posición t (respeta el offset de compases del proyecto).
local function bar_number_at(t)
  local text = reaper.format_timestr_pos(t, "", 2)
  return tonumber(text:match("^(-?%d+)"))
end

-- Compases que se suman a la numeracion de la tabla en modo continuar.
local function bar_offset_of(measures)
  if not scoped then return 0 end
  local anchor_bar = bar_number_at(nearest_bar_start(measures[1].start) + 0.001)
  return anchor_bar and anchor_bar - 1 or 0
end

local function finish_continue(measures, snap, clear_taps, points)
  local head = measures[1]
  local bar_t = nearest_bar_start(head.start)
  if math.abs(head.start - bar_t) > cfg.continue_anchor_tolerance then
    show(string.format(
      "El primer TAP1 del tramo (%.3f s) no está cerca de un inicio de compás (el más cercano: %.3f s)",
      head.start, bar_t))
    return false
  end

  local prev_num, prev_den = reaper.TimeMap_GetTimeSigAtTime(0, bar_t - 0.001)
  local plan, plan_warnings = build(measures, 0, { num = prev_num, den = prev_den })
  if not plan then
    show("No se pudo calcular el plan:\n" .. warnings_text(plan_warnings))
    return false
  end
  local adjust, adjust_reason = Map.prepare_continue(plan, bar_t)
  if not adjust then
    show("No se puede continuar el mapa:\n" .. adjust_reason)
    return false
  end
  plan.prev_adjust = adjust

  local function count(k) return snap.down[k] + snap.beat[k] end
  local lines = {
    string.format("Continuar el mapa desde %.3f s (la grilla actual lo tenía en %.3f s: %+.0f ms)",
      head.start, bar_t, (head.start - bar_t) * 1000),
    string.format("Snap: %d ajustados, %d interpolados, %d sin cambio (%d bloqueados, %d rechazados)",
      count("snapped"), count("interpolated"), count("kept"), snap.locked, snap.rejected),
    string.format("Tempo markers a insertar: %d (se reemplazan los existentes entre %.3f s y %.3f s)",
      #plan.markers, plan.first_pos, plan.last_pos),
    "Stems, count-in y tempo inicial no se tocan",
  }
  if not adjust.skip then
    lines[#lines + 1] = string.format(
      "Se reajusta el tempo del marker previo (%.3f s, tramo de %.1f s): %.2f -> %.2f bpm (%+.2f %%)",
      adjust.pos, adjust.span, adjust.old_bpm, adjust.new_bpm,
      (adjust.new_bpm / adjust.old_bpm - 1) * 100)
  end
  if clear_taps then
    lines[#lines + 1] = "Se borran los markers TAP y TAP1 al terminar"
  end
  local text = table.concat(lines, "\n")
  if #plan_warnings > 0 then
    text = text .. "\n\nAvisos:\n" .. warnings_text(plan_warnings)
  end
  if show(text .. "\n\n¿Aplicar?", 1) ~= 1 then return false end

  reaper.Undo_BeginBlock2(0)
  reaper.PreventUIRefresh(1)
  local tail = Map.apply(plan)
  local armed = Review.arm(points, plan)
  Items.fit_click(coll, plan)
  local cleared = clear_taps and Base.delete_taps() or 0
  reaper.PreventUIRefresh(-1)
  reaper.UpdateTimeline()
  reaper.UpdateArrange()
  reaper.Undo_EndBlock2(0, "Tempo taps: continuar mapa de tempo", -1)

  local v = Map.verify(plan, tail)
  reaper.ShowConsoleMsg(string.format("taps borrados: %d | puntos de revisión: %d\n", cleared, armed))
  reaper.ShowConsoleMsg(string.format(
    "tempo markers: %d insertados (esperados %d) | desvío máximo de posición: %.4f s\n",
    v.inserted, v.expected, v.max_dev))
  reaper.ShowConsoleMsg(string.format(
    "downbeats fuera de inicio de compás: %d | saltos de compás irregulares: %d | desvío de markers posteriores: %.4f s\n",
    v.off_grid, v.bad_seq, v.tail_dev))
  return true
end

-- measures: compases ya ajustados por el snap. snap: resumen de la vista previa.
-- clear_taps: borrar los markers TAP y TAP1 dentro del mismo bloque de deshacer.
-- points: puntos anotados de la vista previa, de donde sale la lista de revisión.
-- Devuelve true si se aplicó; false si se canceló o no se pudo, para volver a la vista previa.
local function finish(measures, snap, clear_taps, points)
  if scoped then
    return finish_continue(measures, snap, clear_taps, points)
  end
  local suggested = cfg.preroll_bars_default
  if not coll.fresh then
    local detected = build(measures, nil)
    if detected then suggested = detected.preroll_bars end
  end

  local ok, input = reaper.GetUserInputs(TITLE, 1, "Compases de pre-roll:", tostring(suggested))
  if not ok then return false end
  local n_bars = math.floor(tonumber(input) or 0)
  if n_bars < 1 or n_bars > 8 then
    show("Cantidad de compases no válida: " .. input)
    return false
  end

  local plan, plan_warnings = build(measures, n_bars)
  if not plan then
    show("No se pudo calcular el plan:\n" .. warnings_text(plan_warnings))
    return false
  end

  local ev = Items.evaluate(coll, plan)
  if ev.blocking then
    show("No se aplica nada:\n" .. warnings_text(ev.warnings))
    return false
  end

  local function count(k) return snap.down[k] + snap.beat[k] end
  local lines = {
    string.format("Snap: %d ajustados, %d interpolados, %d sin cambio (%d bloqueados, %d rechazados)",
      count("snapped"), count("interpolated"), count("kept"), snap.locked, snap.rejected),
    string.format("Pre-roll: %d compases de %d/%d a %.2f bpm",
      plan.preroll_bars, plan.init.num, plan.init.den, plan.init.bpm),
    string.format("Desplazamiento: %+.3f s", plan.delta),
    string.format("Items de stems a mover: %d", #ev.stems),
    string.format("Items del count-in a pasar a beats: %d", ev.to_convert or 0),
    string.format("Tempo markers a insertar: %d (se reemplazan los existentes hasta el último downbeat)", #plan.markers),
  }
  if ev.click then
    lines[#lines + 1] = string.format("Click: largo %.3f -> %.3f s", ev.click.len, ev.click.new_len)
  end
  if clear_taps then
    lines[#lines + 1] = "Se borran los markers TAP y TAP1 al terminar"
  end

  local all = {}
  for _, w in ipairs(plan_warnings) do all[#all + 1] = w end
  for _, w in ipairs(ev.warnings) do all[#all + 1] = w end
  local text = table.concat(lines, "\n")
  if #all > 0 then
    text = text .. "\n\nAvisos:\n" .. warnings_text(all)
  end

  if show(text .. "\n\n¿Aplicar?", 1) ~= 1 then return false end

  reaper.Undo_BeginBlock2(0)
  reaper.PreventUIRefresh(1)
  local converted = Items.apply(coll, plan)
  local moved_taps = Base.shift_taps(plan.delta)
  local tail = Map.apply(plan)
  local armed = Review.arm(points, plan)
  Items.fit_click(coll, plan)
  local cleared = clear_taps and Base.delete_taps() or 0
  reaper.PreventUIRefresh(-1)
  reaper.UpdateTimeline()
  reaper.UpdateArrange()
  reaper.Undo_EndBlock2(0, "Tempo taps: alinear contenido y mapear tempo", -1)

  local v = Map.verify(plan, tail)
  reaper.ShowConsoleMsg(string.format(
    "stems movidos: %d | taps movidos: %d | taps borrados: %d | count-in convertidos: %d | delta %+.3f s | puntos de revisión: %d\n",
    #ev.stems, moved_taps, cleared, converted, plan.delta, armed))
  reaper.ShowConsoleMsg(string.format(
    "tempo markers: %d insertados (esperados %d) | desvío máximo de posición: %.4f s\n",
    v.inserted, v.expected, v.max_dev))
  reaper.ShowConsoleMsg(string.format(
    "downbeats fuera de inicio de compás: %d | saltos de compás irregulares: %d | desvío de markers posteriores: %.4f s\n",
    v.off_grid, v.bad_seq, v.tail_dev))
  return true
end

local S = Preview.new(tapped, coll, cfg, { bar_offset = bar_offset_of(tapped), async = true })

local function open_preview()
  PreviewUi.run(S, {
    signature = function()
      return Read.signature(Read.read_taps())
    end,
    reload = function()
      local measures, warnings = read_measures()
      if #measures == 0 then
        return measures, nil, warnings[1] and warnings[1].text or "sin compases"
      end
      return measures, bar_offset_of(measures)
    end,
    on_apply = function(measures)
      if finish(measures, S.summary, S.clear_taps, S.res.points) then
        Preview.forget_locks(S)
      else
        open_preview()
      end
    end,
    on_cancel = function() end,
  })
end

open_preview()