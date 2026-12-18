local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Review = dofile(script_dir .. "../TempoTools/TempoTapReview_common_logic.lua")

local entries = Review.entries()
local valid = 0
for n, e in ipairs(entries) do
  if e.valid then valid = valid + 1 end
  reaper.ShowConsoleMsg(string.format("%d | %s | %s | guardado %.3f s | ahora %.3f s | %s | %s | %s\n",
    n, e.code, e.ratio and string.format("x%.1f", e.ratio) or "-", e.time, e.now,
    reaper.format_timestr_pos(e.now, "", 2), e.valid and "valida" or "SIN MARKER",
    e.reviewed and "revisado" or "pendiente"))
end
reaper.ShowConsoleMsg(string.format("entradas: %d | validas: %d\n", #entries, valid))