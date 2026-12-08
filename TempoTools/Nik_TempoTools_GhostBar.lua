local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local cfg = dofile(script_dir .. "TempoTools_config.lua")
local Base = dofile(script_dir .. "TempoTools_common_logic.lua")
local Read = dofile(script_dir .. "TempoTapRead_common_logic.lua")
local Ghost = dofile(script_dir .. "TempoTapGhost_common_logic.lua")

local TITLE = "Downbeat fantasma"

local function show(text, kind)
  return reaper.ShowMessageBox(text, TITLE, kind or 0)
end

local taps = Read.read_taps()
local following = Ghost.following_downbeats(taps, reaper.GetCursorPosition(), 3)
if #following < 2 then
  show("Hacen falta al menos dos TAP1 después del cursor.")
  return
end
local first = following[1]

local num, den = first.num, first.den
if not num then
  num, den = reaper.TimeMap_GetTimeSigAtTime(0, first.pos)
end
local default = string.format("%d/%d", num, den)
local ok, input = reaper.GetUserInputs(TITLE, 2,
  "Compás del fantasma (N/D),Compás del siguiente (N/D)", default .. "," .. default)
if not ok then return end

local ghost_text, next_text = input:match("^([^,]*),([^,]*)$")
local ghost_sig, next_sig = {}, {}
ghost_sig.num, ghost_sig.den = Ghost.parse_timesig(ghost_text or "")
next_sig.num, next_sig.den = Ghost.parse_timesig(next_text or "")
if not ghost_sig.num or not next_sig.num then
  show("Compás no válido o sin conversión de BPM: " .. input)
  return
end

local g, reason = Ghost.ghost(following, Ghost.previous_pos(taps, first.pos), ghost_sig, next_sig)
if not g then
  show("No se crea el fantasma: " .. reason)
  return
end

local lines = {
  string.format("Primer compás a tempo: %.3f s a %.3f s (%d/%d, %.1f bpm)",
    first.pos, following[2].pos, next_sig.num, next_sig.den, g.bpm),
  string.format("Fantasma %d/%d en %.3f s (dura %.3f s)",
    ghost_sig.num, ghost_sig.den, g.pos, g.dur),
}
if g.drift and math.abs(g.drift) > cfg.ghost_tempo_warn then
  lines[#lines + 1] = string.format(
    "Aviso: el tempo del compás siguiente difiere %+.0f %% del primero; el fantasma puede estar corrido",
    g.drift * 100)
end
if show(table.concat(lines, "\n") .. "\n\n¿Crear el marker?", 1) ~= 1 then return end

Base.add_downbeat_at(g.pos, string.format("%s %d/%d", Base.NAME_DOWNBEAT, ghost_sig.num, ghost_sig.den))