-- Pull in the wezterm API
local wezterm = require("wezterm")

-- This will hold the configuration.
local config = wezterm.config_builder()

if wezterm.hostname() == "surface" then
    config.front_end = "WebGpu"
    config.dpi = 192
end

config.window_background_opacity = 1.0

local is_macos = wezterm.target_triple:find("darwin") ~= nil

config.font = wezterm.font("JetBrainsMono Nerd Font")
config.font_size = is_macos and 14.0 or 11.0
if is_macos then
    config.initial_cols = 100
    config.window_decorations = "INTEGRATED_BUTTONS|RESIZE"
    config.window_frame = {
        active_titlebar_bg = "#161828",
        inactive_titlebar_bg = "#161828",
    }
    config.window_padding = {
        top = "28pt",
    }
end

config.default_cursor_style = "BlinkingBar"

-- tabs
config.hide_tab_bar_if_only_one_tab = true
config.use_fancy_tab_bar = false

-- This is where you actually apply your config choices

config.colors = {
background = "#161828",
foreground = "#FFFFFF",
cursor_border = "#FFFFFF",
cursor_bg = "#FFFFFF",
    tab_bar = {
        background = "#161828",
        active_tab = {
            bg_color = "#161828",
            fg_color = "#FFFFFF",
            intensity = "Normal",
            underline = "None",
            italic = false,
            strikethrough = false,
        },
        inactive_tab = {
            bg_color = "#161828",
            fg_color = "#FFFFFF",
            intensity = "Normal",
            underline = "None",
            italic = false,
            strikethrough = false,
        },
        new_tab = {
            bg_color = "#161828",
            fg_color = "#FFFFFF",
        },
    },
}

-- and finally, return the configuration to wezterm

return config
