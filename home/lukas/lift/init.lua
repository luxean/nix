local wm = require("lift")
local bind, action = wm.bind, wm.action

local function context(key, name)
    wm.context(name)
    bind("Super+" .. key, action.toggle_context(name))
    bind("Super+Shift+" .. key, action.move_to_context(name))
end

context("A", "a")
context("W", "w")
context("D", "d")
context("C", "c")
context("S", "music")

wm.config({
    binding_layout = 0,
    mouse_accel_profile = "flat",
    mouse_sensitivity = -0.5,
    inner_gap = 0,
    outer_gap = 0,
    border_width = 1,
    smart_borders = true,
    focus_stripe = 2,
    border_active = "#b4befe",
    border_inactive = "#6c7086",
})

wm.spawn_once("dbus-update-activation-environment --systemd WAYLAND_DISPLAY DISPLAY && exec lift-unlock-keyring")
wm.spawn_once("exec lift-game-caps-lock")
wm.spawn_once("exec channel")
wm.spawn_once("exec kanshi")
wm.spawn_once("exec wl-paste --watch clipvault store --ignore-pattern '^<meta http-equiv='")
wm.spawn_once("exec wl-paste --type image --watch clipvault store")

wm.rule({ app_id = "dropdown", floating = true, floating_size = { 0.75, 0.5 } })

bind("Super+Tab", action.previous_workspace())
for i = 1, 9 do
    bind("Super+" .. i, action.workspace(i))
    bind("Super+Shift+" .. i, action.move_to_workspace(i))
end

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
    for _, alias in ipairs({ key, direction }) do
        bind("Super+" .. alias, action.focus(direction))
        bind("Super+Shift+" .. alias, action.move(direction))
    end
    bind("Super+Ctrl+" .. key, action.resize(direction))
end

bind("Super+Ctrl+Q", action.close())
bind("Super+Shift+E", action.exit_session())
bind("Super+Ctrl+F", action.toggle_floating())
bind("Super+MouseLeft", action.drag_move())
bind("Super+MouseRight", action.drag_resize())

local function run(keys, command)
    bind(keys, action.exec(command))
end

run("Super+T", "foot")
run("Super+E", "foot -e yazi")
run("Super+R", "foot --app-id=dropdown")

local toggle = [[pkill -x -s 0 --env "WAYLAND_DISPLAY=$WAYLAND_DISPLAY" fuzzel || ]]
run("Super+F", toggle .. "fuzzel")
run("Super+G", toggle .. "niri-quicksearch")
run("Super+V", toggle .. [[{
    entry=$(clipvault list | fuzzel --dmenu --with-nth 2) || exit 0
    printf '%s\n' "$entry" | clipvault get | wl-copy
}]])

run("Print", "lift-screenshot region")
run("Super+Print", "lift-screenshot window")
run("Super+Shift+Print", "lift-screenshot screen")

run("XF86AudioRaiseVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.02+")
run("XF86AudioLowerVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.02-")
run("XF86AudioMute", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
run("XF86AudioPlay", "playerctl --ignore-player=firefox play-pause")
run("XF86AudioStop", "playerctl --all-players stop")
run("XF86AudioPrev", "playerctl previous")
run("XF86AudioNext", "playerctl next")
run("XF86MonBrightnessUp", "brightnessctl --class=backlight set +10%")
run("XF86MonBrightnessDown", "brightnessctl --class=backlight set 10%-")
