local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Review = dofile(script_dir .. "TempoTapReview_common_logic.lua")
local ButtonStyle = dofile(script_dir .. "../_Shared/ImGuiButtonStyle_common_logic.lua")
local EditorFocus = dofile(script_dir .. "../_Shared/ImGuiEditorFocus_common_logic.lua")

local M = {}

local TITLE = "Revision de tempo###tempotap_review"
local FOOTER_H = 44
local BUTTON_W = 120
local REFRESH_INTERVAL = 0.25
local CURSOR_EPS = 0.001
local BAND = 0.25
local STRIPE_W = 4
local GUTTER_W = STRIPE_W + 6

local COLORS = {
  dim = 0x888888FF,
  warn = 0xFF4040FF,
  play = 0x30D060FF,
  cursor = 0xA0A0A0FF,
}

local CODE_LABELS = { i = "interpolado", k = "sin ataque", l = "baja confianza" }

local COLUMNS = {
  { "", GUTTER_W }, { "#", 32 }, { "Cmp.Beat", 70 }, { "Motivo", 190 },
  { "Tiempo", 76 }, { "Movido ms", 84 }, { "Revisado", 70 },
}

local overlap = reaper.ImGui_SelectableFlags_AllowOverlap or reaper.ImGui_SelectableFlags_AllowItemOverlap
local SELECT_FLAGS = reaper.ImGui_SelectableFlags_SpanAllColumns() | (overlap and overlap() or 0)

local function setup_columns(ctx)
  local fixed = reaper.ImGui_TableColumnFlags_WidthFixed()
  for _, c in ipairs(COLUMNS) do
    reaper.ImGui_TableSetupColumn(ctx, c[1], fixed, c[2])
  end
end

local function refresh(st, now)
  st.entries = Review.entries()
  st.valid_count, st.pending = 0, 0
  for _, e in ipairs(st.entries) do
    if e.valid then
      st.valid_count = st.valid_count + 1
      if not e.reviewed then st.pending = st.pending + 1 end
    end
  end
  st.next_refresh = now + REFRESH_INTERVAL
end

-- La fila se dibuja salvo que el filtro oculte las ya revisadas.
local function shown(st, e)
  return not (st.only_pending and e.reviewed)
end

-- Ultima entrada valida y visible cuyo marker esta en t o antes.
local function current_index(st, t)
  local cur
  for k, e in ipairs(st.entries) do
    if e.valid and shown(st, e) and e.now <= t + CURSOR_EPS then cur = k end
  end
  return cur
end

-- Posicion de referencia: la que se escucha reproduciendo o en pausa; detenido, el
-- cursor de edicion.
local function read_transport(st)
  local now = reaper.time_precise()
  if now >= st.next_refresh then refresh(st, now) end
  local state = reaper.GetPlayState()
  st.playing = (state & 1) ~= 0
  local t = (state & 3) ~= 0 and reaper.GetPlayPosition() or reaper.GetCursorPosition()
  st.cur = current_index(st, t)
end

-- Marca de la fila actual sobre el rect del ultimo item: franja y marco verdes
-- reproduciendo, solo un marco gris en el resto.
local function draw_current_mark(ctx, st)
  local x1, y1 = reaper.ImGui_GetItemRectMin(ctx)
  local x2, y2 = reaper.ImGui_GetItemRectMax(ctx)
  local dl = reaper.ImGui_GetWindowDrawList(ctx)
  if not st.playing then
    reaper.ImGui_DrawList_AddRect(dl, x1, y1, x2, y2, COLORS.cursor)
    return
  end
  reaper.ImGui_DrawList_AddRectFilled(dl, x1, y1, x1 + STRIPE_W, y2, COLORS.play)
  reaper.ImGui_DrawList_AddRect(dl, x1, y1, x2, y2, COLORS.play)
end

-- Fila actual, justo despues de su Selectable: si cambio y no esta en la parte
-- superior del cuerpo, la deja a BAND del borde superior.
local function track_current(ctx, st)
  if not st.scroll_wanted then return end
  local _, y1 = reaper.ImGui_GetItemRectMin(ctx)
  local _, y2 = reaper.ImGui_GetItemRectMax(ctx)
  local top, h = st.body_y, st.body_h
  if y1 >= top and y2 <= top + h * (1 - BAND) then return end
  reaper.ImGui_SetScrollY(ctx, reaper.ImGui_GetScrollY(ctx) + (y1 - top) - h * BAND)
end

local function draw_row(ctx, st, k, e)
  reaper.ImGui_PushID(ctx, k)
  reaper.ImGui_TableNextRow(ctx)
  if not e.valid then
    reaper.ImGui_PushStyleColor(ctx, reaper.ImGui_Col_Text(), COLORS.dim)
  end

  reaper.ImGui_TableSetColumnIndex(ctx, 0)
  if reaper.ImGui_Selectable(ctx, "##row", false, SELECT_FLAGS) and e.valid then
    reaper.SetEditCurPos(e.now, true, false)
  end
  if st.cur == k then
    draw_current_mark(ctx, st)
    track_current(ctx, st)
  end

  local label = CODE_LABELS[e.code] or e.code
  if e.ratio then label = string.format("%s x%.1f", label, e.ratio) end
  if not e.valid then label = label .. " - sin marker" end
  local cells = {
    tostring(k),
    reaper.format_timestr_pos(e.now, "", 2),
    label,
    string.format("%.3f", e.now),
    string.format("%+.1f", (e.now - e.time) * 1000),
  }
  for i, text in ipairs(cells) do
    reaper.ImGui_TableSetColumnIndex(ctx, i)
    reaper.ImGui_Text(ctx, text)
  end

  reaper.ImGui_TableSetColumnIndex(ctx, 6)
  if not e.valid then reaper.ImGui_BeginDisabled(ctx) end
  local changed, value = reaper.ImGui_Checkbox(ctx, "##reviewed", e.reviewed == true)
  if not e.valid then reaper.ImGui_EndDisabled(ctx) end
  if changed then
    Review.set_reviewed(e.qn, value)
    st.next_refresh = 0
  end

  if not e.valid then reaper.ImGui_PopStyleColor(ctx) end
  reaper.ImGui_PopID(ctx)
end

local function draw_summary(ctx, st)
  local total = #st.entries
  reaper.ImGui_Text(ctx, string.format(
    "Pendientes %d de %d | revisados %d | sin marker %d",
    st.pending, st.valid_count, st.valid_count - st.pending, total - st.valid_count))
  if total > 0 and st.valid_count == 0 then
    reaper.ImGui_TextColored(ctx, COLORS.warn,
      "La lista no corresponde al mapa actual (se deshizo la aplicacion?)")
  end
  local changed, v = reaper.ImGui_Checkbox(ctx, "Solo pendientes###only_pending", st.only_pending)
  if changed then
    st.only_pending = v
    st.last_cur = nil
  end
end

-- Header fijo y cuerpo en un child propio con NoNav; ninguna tabla lleva ScrollY.
local function draw_table(ctx, st)
  local flags = reaper.ImGui_TableFlags_SizingFixedFit()
  local n = #COLUMNS

  if reaper.ImGui_BeginTable(ctx, "rev_header", n, flags) then
    setup_columns(ctx)
    reaper.ImGui_TableHeadersRow(ctx)
    reaper.ImGui_EndTable(ctx)
  end

  local _, avail_h = reaper.ImGui_GetContentRegionAvail(ctx)
  local body_h = math.max(80, avail_h - FOOTER_H)
  reaper.ImGui_BeginChild(ctx, "rev_body", 0, body_h, 0, reaper.ImGui_WindowFlags_NoNav())
  local _, wy = reaper.ImGui_GetWindowPos(ctx)
  local _, wh = reaper.ImGui_GetWindowSize(ctx)
  st.body_y, st.body_h = wy, wh
  st.scroll_wanted = st.cur ~= nil and st.cur ~= st.last_cur

  if reaper.ImGui_BeginTable(ctx, "rev_rows", n, flags) then
    setup_columns(ctx)
    for k, e in ipairs(st.entries) do
      if shown(st, e) then draw_row(ctx, st, k, e) end
    end
    reaper.ImGui_EndTable(ctx)
  end
  st.last_cur = st.cur
  reaper.ImGui_EndChild(ctx)
end

local function draw_footer(ctx, st)
  reaper.ImGui_Separator(ctx)
  if ButtonStyle.button(ctx, "Limpiar lista", "neutral", BUTTON_W) then
    st.want_clear = true
  end
end

-- Devuelve false cuando se cierra la ventana.
local function frame(ctx, st)
  reaper.ImGui_SetNextWindowSize(ctx, 640, 420, reaper.ImGui_Cond_FirstUseEver())
  local flags = reaper.ImGui_WindowFlags_NoNav() | reaper.ImGui_WindowFlags_NoCollapse()
  local visible, open = reaper.ImGui_Begin(ctx, TITLE, true, flags)
  if visible then
    read_transport(st)
    draw_summary(ctx, st)
    reaper.ImGui_Separator(ctx)
    draw_table(ctx, st)
    draw_footer(ctx, st)
    st.focus_tick()
    reaper.ImGui_End(ctx)
  end
  return open
end

function M.run()
  local ctx = reaper.ImGui_CreateContext("Revision de tempo", 0)
  local st = {
    focus_tick = EditorFocus.new(ctx, reaper.GetMainHwnd),
    next_refresh = 0,
    entries = {},
    only_pending = true,
    pending = 0,
    valid_count = 0,
  }

  local function loop()
    local open = frame(ctx, st)
    if st.want_clear then
      st.want_clear = false
      Review.clear_confirm()
      st.next_refresh = 0
    end
    if open then reaper.defer(loop) end
  end
  reaper.defer(loop)
end

return M