local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Ui = dofile(script_dir .. "TempoTapReviewUi_common_logic.lua")
Ui.run()