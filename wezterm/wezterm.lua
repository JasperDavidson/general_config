local wezterm = require("wezterm")
local act = wezterm.action
local config = wezterm.config_builder()

-- Cancel save timers left in the currently running process by the old config.
wezterm.GLOBAL.resurrect_save_timer_generation =
  (wezterm.GLOBAL.resurrect_save_timer_generation or 0) + 1

config.font = wezterm.font({
  family = "JetBrainsMono Nerd Font Mono",
  weight = "Medium",
})
-- Disable ligatures so operators like <= render literally (not as ≤).
config.harfbuzz_features = { "calt=0", "clig=0", "liga=0" }
config.font_size = 14
config.line_height = 1.05

config.colors = {
  foreground = "#e6d5c2",
  background = "#171311",
  cursor_bg = "#ea9875",
  cursor_border = "#ea9875",
  cursor_fg = "#171311",
  selection_bg = "#2f1e17",
  selection_fg = "#e6d5c2",
  ansi = {
    "#201b19",
    "#d1766e",
    "#99af6b",
    "#fcba81",
    "#58bdff",
    "#9480ba",
    "#4e89a2",
    "#a09384",
  },
  brights = {
    "#73665b",
    "#d25780",
    "#43b16a",
    "#f4a21c",
    "#8bcfff",
    "#a692cd",
    "#20c9cb",
    "#e6d5c2",
  },
}

-- Neovim writes its active colorscheme here (nvim/lua/core/terminal-sync.lua).
-- nvim sets the nvim_theme user var after writing it, which reloads every window.
local theme_file = wezterm.home_dir .. "/.local/state/nvim/theme/wezterm.json"
wezterm.add_to_config_reload_watch_list(theme_file)
wezterm.on("user-var-changed", function(_, _, name)
  if name == "nvim_theme" then
    wezterm.reload_configuration()
  end
end)
local theme = io.open(theme_file, "r")
if theme then
  local ok, colors = pcall(wezterm.json_parse, theme:read("*a"))
  theme:close()
  if ok and type(colors) == "table" then
    config.colors = colors
  end
end

config.window_padding = {
  left = 14,
  right = 14,
  top = 14,
  bottom = 14,
}
config.window_background_opacity = 1
config.window_decorations = "RESIZE"
config.enable_tab_bar = false
config.default_cursor_style = "BlinkingBar"
config.cursor_blink_rate = 650

-- tmux owns session persistence, windows, and panes. WezTerm is the GUI.
config.default_prog = {
  "/opt/homebrew/bin/tmux",
  "new-session",
  "-A",
  "-s",
  "main",
}

local function tmux_key(key, mods)
  return act.Multiple({
    act.SendKey({ key = "b", mods = "CTRL" }),
    act.SendKey({ key = key, mods = mods or "NONE" }),
  })
end

config.keys = {
  -- Cmd-e is the tmux prefix, matching the old WezTerm leader.
  { key = "e", mods = "CMD", action = act.SendKey({ key = "b", mods = "CTRL" }) },
  { key = "t", mods = "CMD", action = tmux_key("c") },
  { key = "w", mods = "CMD", action = tmux_key("&") },
  { key = "[", mods = "CMD|SHIFT", action = tmux_key("p") },
  { key = "]", mods = "CMD|SHIFT", action = tmux_key("n") },
  { key = "d", mods = "CMD", action = tmux_key("%") },
  { key = "d", mods = "CMD|SHIFT", action = tmux_key('"') },
  { key = "LeftArrow", mods = "CMD|ALT", action = tmux_key("LeftArrow") },
  { key = "RightArrow", mods = "CMD|ALT", action = tmux_key("RightArrow") },
  { key = "UpArrow", mods = "CMD|ALT", action = tmux_key("UpArrow") },
  { key = "DownArrow", mods = "CMD|ALT", action = tmux_key("DownArrow") },
}

for index = 1, 9 do
  table.insert(config.keys, {
    key = tostring(index),
    mods = "CMD",
    action = tmux_key(tostring(index)),
  })
end

return config
