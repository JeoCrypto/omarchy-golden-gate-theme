-- Titlebars on every window, tiled ones included.
-- Omarchy only loads hyprbars for floating workspaces, and an empty
-- workspace_tag is what lets the bar stay on a tiled window. Buttons are
-- added once per config load: a later floating workspace would append its
-- own set, and nothing clears them until the next reload.

local TITLEBARS = "/usr/lib/omarchy-hyprland-titlebars/titlebars.so"
local MINIMIZE = (os.getenv("HOME") or "") .. "/.local/bin/jeo-window-minimize"

local M = {}

local function theme_colors()
  local colors = {}
  local file = io.open((os.getenv("HOME") or "") .. "/.local/state/omarchy/current/theme/colors.toml", "r")

  if file then
    for line in file:lines() do
      local key, value = line:match('^%s*([%w_]+)%s*=%s*"#(%x%x%x%x%x%x)"')
      if key then
        colors[key] = "rgb(" .. value .. ")"
      end
    end
    file:close()
  end

  local background = colors.background or "rgb(1a1b26)"
  local titlebar = colors.lighter_background
  if not titlebar or titlebar == background then
    titlebar = colors.selection or background
  end

  -- A step back from the raised bar, so the focused window is the bright one.
  local inactive = colors.darker_background
  if not inactive or inactive == titlebar then
    inactive = colors.dark_background or titlebar
  end

  return {
    foreground = colors.foreground or "rgb(c0caf5)",
    titlebar = titlebar,
    inactive = inactive,
  }
end

local function plugin_ready()
  local file = io.open(TITLEBARS, "r")
  if not file then
    return false
  end
  file:close()
  return true
end

function M.configure()
  if not hl.plugin.hyprbars then
    return
  end

  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]

  hl.config({
    plugin = {
      hyprbars = {
        enabled = true,
        workspace_tag = "",
        bar_height = 40,
        bar_color = colors.titlebar,
        bar_color_inactive = colors.inactive,
        col = { text = colors.foreground },
        bar_text_font = "Inter",
        bar_text_size = 11,
        bar_text_weight = "400",
        bar_text_align = "left",
        bar_title_enabled = true,
        bar_buttons_alignment = "right",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
        bar_padding = 10,
        bar_button_padding = 8,
        button_rounding = 0,
        icon_on_hover = false,
        inactive_button_color = colors.inactive,
        on_double_click = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\", " .. window .. " })'",
      },
    },
  })

  -- Chromium browsers get the bar only when set to "Use system title bar and borders"
  -- (no own frame then); other self-framed apps keep theirs.
  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = "csd" })
end

local function add_buttons()
  local bars = hl.plugin.hyprbars
  if not bars then
    return
  end

  local real = _G.jeo_hyprbars_add_button
  if type(real) ~= "function" then
    real = bars.add_button
    _G.jeo_hyprbars_add_button = real
  end

  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]
  -- First button added is the rightmost. Left to right: arrange, expand, minimize, close.
  local buttons = {
    { icon = "", action = "hyprctl dispatch 'hl.dsp.window.close({ " .. window .. " })'" },
    { icon = "", action = MINIMIZE .. " %WINDOW%" },
    { icon = "", action = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \"maximized\", action = \"toggle\", " .. window .. " })'" },
    {
      icon = "",
      action = "hyprctl dispatch 'hl.dsp.focus({ " .. window .. " })'; omarchy-shell shell toggle io.github.jeocrypto.snap-layouts",
    },
  }

  for _, button in ipairs(buttons) do
    real({
      bg_color = colors.titlebar,
      fg_color = colors.foreground,
      size = 20,
      icon = button.icon,
      action = button.action,
    })
  end

  pcall(function()
    bars.add_button = function() end
  end)
end

local function keep_tiled_bars()
  if _G.jeo_hl_config_original then
    return
  end

  _G.jeo_hl_config_original = hl.config
  local real = hl.config

  hl.config = function(...)
    local opts = ...
    if type(opts) == "table" then
      local hyprbars = opts.plugin and opts.plugin.hyprbars
      if type(hyprbars) == "table" and hyprbars.workspace_tag ~= nil then
        hyprbars.workspace_tag = ""
      end
    end
    return real(...)
  end
end

function M.install()
  if not plugin_ready() then
    return false
  end

  -- A floating workspace sets this tag and would hide bars on tiled windows.
  keep_tiled_bars()

  hl.plugin.load(TITLEBARS)
  if not hl.plugin.hyprbars then
    return false
  end

  M.configure()
  add_buttons()
  return true
end

function M.finish()
  if not hl.plugin.hyprbars then
    return
  end

  M.configure()

  -- workspace_mode is a function, so the wrap flag lives beside it. Each
  -- reload defines a new function; wrap that one, and skip a second finish
  -- in the same pass.
  if o.workspace_mode and o.workspace_mode ~= _G.jeo_workspace_mode_wrapped then
    local original = o.workspace_mode
    local wrapped = function(spec)
      original(spec)
      M.configure()
    end
    _G.jeo_workspace_mode_wrapped = wrapped
    o.workspace_mode = wrapped
  end
end

return M
