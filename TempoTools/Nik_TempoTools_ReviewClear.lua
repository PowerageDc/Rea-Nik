local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Review = dofile(script_dir .. "TempoTapReview_common_logic.lua")
Review.clear_confirm()