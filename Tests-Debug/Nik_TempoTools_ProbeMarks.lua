local _, v = reaper.GetProjExtState(0, "NikTempoTapMarks", "pos")
local n = 0
for _ in v:gmatch("[^,]+") do n = n + 1 end
reaper.ShowConsoleMsg(string.format("marcados con tap propio: %d\n%s\n", n, v))