-- Pull in the wezterm API
local wezterm = require("wezterm")
local act = wezterm.action
-- local mux = wezterm.mux
-- This will hold the configuration.
local config = wezterm.config_builder()
-- local gpus = wezterm.gui.enumerate_gpus()
-- config.webgpu_preferred_adapter = gpus[1]
-- config.front_end = "WebGpu"

config.front_end = "OpenGL"
config.max_fps = 144
config.default_cursor_style = "BlinkingBlock"
config.animation_fps = 1
config.cursor_blink_rate = 500
config.term = "xterm-256color" -- Set the terminal type

-- Custom font temporarily disabled
-- config.font = wezterm.font("Iosevka Custom")
-- config.font = wezterm.font("Monocraft Nerd Font")
-- config.font = wezterm.font("FiraCode Nerd Font Mono")
-- config.font = wezterm.font("JetBrains Mono Regular")

-- Use a safe default font instead
config.font = wezterm.font("JetBrains Mono")

config.cell_width = 0.9
-- The live wallpaper shows through the terminal, darkened by this much (1 is
-- solid; a bright wallpaper needs 0.85 for grey text, a dark one 0.8). For a softly blurred still of it instead, call `backdrop(0.7)` below:
-- frame-rust/blur.py makes that picture. Windows' own blur has one, very strong,
-- setting and vanishes while MotionWM slides the window.
local TINT = 0.85
local function backdrop(tint)
	return {
		{
			source = { File = wezterm.home_dir .. "\\Pictures\\Wallpapers\\terminal-blur.png" },
			width = "Cover",
			height = "Cover",
			horizontal_align = "Center",
			vertical_align = "Middle",
			repeat_x = "NoRepeat",
			repeat_y = "NoRepeat",
		},
		{ source = { Color = "#0c0b0f" }, width = "100%", height = "100%", opacity = tint },
	}
end
config.window_background_opacity = TINT
-- config.background = backdrop(0.7)
config.prefer_egl = true
config.font_size = 18.0
-- GlazeWM sizes the window; zooming the text mustn't fight it.
config.adjust_window_size_when_changing_font_size = false
config.scrollback_lines = 10000
config.audible_bell = "Disabled"
-- The pane that isn't focused fades back a little.
config.inactive_pane_hsb = { saturation = 0.8, brightness = 0.6 }

-- Room between the text and the window border (pixels).
config.window_padding = {
	left = 7,
	right = 7,
	top = 5,
	bottom = 3,
}

-- tabs
config.hide_tab_bar_if_only_one_tab = true
config.use_fancy_tab_bar = false
-- config.tab_bar_at_bottom = true

-- color scheme toggling
wezterm.on("toggle-colorscheme", function(window, pane)
	local overrides = window:get_config_overrides() or {}
	if overrides.color_scheme == "Zenburn" then
		overrides.color_scheme = "Cloud (terminal.sexy)"
	else
		overrides.color_scheme = "Zenburn"
	end
	window:set_config_overrides(overrides)
end)

-- keymaps
config.keys = {
	{
		key = "E",
		mods = "CTRL|SHIFT|ALT",
		action = wezterm.action.EmitEvent("toggle-colorscheme"),
	},
	{
		key = "h",
		mods = "CTRL|SHIFT|ALT",
		action = wezterm.action.SplitPane({
			direction = "Right",
			size = { Percent = 50 },
		}),
	},
	{
		key = "v",
		mods = "CTRL|SHIFT|ALT",
		action = wezterm.action.SplitPane({
			direction = "Down",
			size = { Percent = 50 },
		}),
	},
	{
		key = "U",
		mods = "CTRL|SHIFT",
		action = act.AdjustPaneSize({ "Left", 5 }),
	},
	{
		key = "I",
		mods = "CTRL|SHIFT",
		action = act.AdjustPaneSize({ "Down", 5 }),
	},
	{
		key = "O",
		mods = "CTRL|SHIFT",
		action = act.AdjustPaneSize({ "Up", 5 }),
	},
	{
		key = "P",
		mods = "CTRL|SHIFT",
		action = act.AdjustPaneSize({ "Right", 5 }),
	},
	{ key = "9", mods = "CTRL", action = act.PaneSelect },
	{ key = "L", mods = "CTRL", action = act.ShowDebugOverlay },
	{
		key = "O",
		mods = "CTRL|ALT",
		action = wezterm.action_callback(function(window, _)
			local overrides = window:get_config_overrides() or {}
			-- Solid, and back.
			overrides.window_background_opacity = not overrides.window_background_opacity and 1.0 or nil
			window:set_config_overrides(overrides)
		end),
	},
}

-- For example, changing the color scheme:
config.color_scheme = "Cloud (terminal.sexy)"
config.colors = {
	background = "#0c0b0f", -- dark purple
	-- The desktop's silver (the bar's --silver, GlazeWM's focused border).
	cursor_border = "#d9d7df",
	cursor_bg = "#d9d7df",
	cursor_fg = "#0c0b0f",

	tab_bar = {
		background = "#0c0b0f",
		active_tab = {
			bg_color = "#0c0b0f",
			fg_color = "#d9d7df",
			intensity = "Normal",
			underline = "None",
			italic = false,
			strikethrough = false,
		},
		inactive_tab = {
			bg_color = "#0c0b0f",
			fg_color = "#76747e",
			intensity = "Normal",
			underline = "None",
			italic = false,
			strikethrough = false,
		},
		new_tab = {
			bg_color = "#0c0b0f",
			fg_color = "white",
		},
	},
}

config.window_frame = {
	-- Custom font temporarily disabled
	-- font = wezterm.font({ family = "Iosevka Custom", weight = "Regular" }),
	font = wezterm.font({ family = "JetBrains Mono", weight = "Regular" }),
	active_titlebar_bg = "#0c0b0f",
}

-- config.window_decorations = "INTEGRATED_BUTTONS | RESIZE"
config.window_decorations = "NONE | RESIZE"
-- WSL opens in the dotwin repo. Set here, not in the shell's rc files, which
-- are shared with Linux machines (dotnix).
config.default_prog = { "wsl.exe", "--cd", "/home/ritvik/github/config/dotwin" }
config.initial_cols = 80

-- and finally, return the configuration to wezterm
return config
