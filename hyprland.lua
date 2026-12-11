local active_border_color = "rgb(a7c957)"
local inactive_border_color = "rgba(4e5544aa)"
local home = os.getenv("HOME")
local shader_dir = home .. "/.config/omarchy/themes/asciing/shaders"

local function resolve_shader()
  local fallback = shader_dir .. "/1-lighthouse-cliff-ascii-art.glsl"
  local handle = io.popen('readlink -f "' .. home .. '/.local/state/omarchy/current/background" 2>/dev/null')
  if not handle then return fallback end
  local bg = handle:read("*l") or ""
  handle:close()

  local name = bg:match("([^/]+)$") or ""
  local stem = name:gsub("%.[^.]+$", "")
  if stem ~= "" then
    local candidate = shader_dir .. "/" .. stem .. ".glsl"
    local f = io.open(candidate, "r")
    if f then
      f:close()
      return candidate
    end
  end
  return fallback
end

hl.config({
  general = {
    col = {
      active_border = active_border_color,
      inactive_border = inactive_border_color,
    },
  },

  group = {
    col = {
      border_active = active_border_color,
      border_inactive = inactive_border_color,
    },
  },

  decoration = {
    screen_shader = resolve_shader(),
    active_opacity = 0.92,
    inactive_opacity = 0.86,
  },

  debug = {
    damage_tracking = 0,
    vfr = false,
  },
})
