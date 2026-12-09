local script_dir = debug.getinfo(1, "S").source:match("@(.*[/\\])")
local Fix = dofile(script_dir .. "TempoTapFix_common_logic.lua")
Fix.to_cursor()