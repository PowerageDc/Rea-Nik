local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Step = dofile(script_dir .. "TempoTapStemStep_common_logic.lua")
Step.step(-1)