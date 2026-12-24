---------------------
---- KEYBINDINGS ----
---------------------
local terminal = "kitty"
local fileManager = "dolphin"
local launcher = "vicinae toggle"
local lock = "hyprlock"
local powerctl = "wlogout"

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/configuring/core/binds/ for more
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd(launcher))
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
local closeWindowBind = hl.bind(mainMod .. " + Q", hl.dsp.window.close())
-- closeWindowBind:set_enabled(false)
-- hl.bind(
-- 	mainMod .. " + M",
-- 	hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'")
-- )
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + Shift + F", hl.dsp.window.fullscreen({ action = "toggle" }))

-- macOS-style shortcuts: Super+C copies and Super+V pastes in every app.
local terminalClasses = {
    kitty = true,
    alacritty = true,
    foot = true,
    footclient = true,
    wezterm = true,
    ["org.wezfurlong.wezterm"] = true,
}

local function clipboardShortcut(key)
    return function()
        local window = hl.get_active_window()
        if not window then
            return
        end

        local isTerminal = terminalClasses[(window.class or ""):lower()]
        hl.dispatch(hl.dsp.send_shortcut({
            mods = isTerminal and "CTRL SHIFT" or "CTRL",
            key = key,
            window = window,
        }))
    end
end

hl.bind(mainMod .. " + C", clipboardShortcut("C"))
hl.bind(mainMod .. " + V", clipboardShortcut("V"))
hl.bind(mainMod .. " + X", clipboardShortcut("X"))
hl.bind(mainMod .. " + F", clipboardShortcut("F"))
hl.bind(mainMod .. " + A", hl.dsp.send_shortcut({ mods = "CTRL", key = "A" }))

hl.bind("ALT + Tab", hl.dsp.window.cycle_next())
hl.bind(mainMod .. " + R", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit")) -- dwindle only

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true }
)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("code:191", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind("code:192", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("code:193", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

-- 将当前窗口“最小化”到特殊工作区，再按一次则恢复
hl.bind(mainMod .. " + H", function()
    -- 检查特殊工作区是否已存在（即已有最小化的窗口）
    if hl.get_workspace("special:minimized") then
        -- 拖拽 = 移动窗口
        hl.bind("ALT + mouse:272", hl.dsp.window.drag(), { mouse = true })
        -- 单纯点击（不拖动）= 切换悬浮
        hl.bind("ALT + mouse:272", hl.dsp.window.float({ action = "toggle" }), { click = true })
        -- 恢复：将带 "minimized" 标签的窗口移回当前工作区，并清除标签
        hl.dispatch(hl.dsp.window.move({
            workspace = hl.get_active_workspace(),
            window = "tag:minimized",
        }))
        hl.dispatch(hl.dsp.window.clear_tags({ window = "tag:minimized" }))
    else
        -- 最小化：给当前窗口打上标签，并移动到特殊工作区（不跟随切换）
        hl.dispatch(hl.dsp.window.tag({
            tag = "minimized",
            window = hl.get_active_window(),
        }))
        hl.dispatch(hl.dsp.window.move({
            workspace = "special:minimized",
            follow = false,
        }))
    end
end)

-- hl.bind("F1", hl.dsp.exec_cmd("omasnap --editor=overlay"), { description = "Screenshot" })
hl.bind("F1", hl.dsp.exec_cmd("$HOME/.local/bin/pinmark"), { description = "Region Screenshot" })
hl.bind(
    "F2",
    hl.dsp.exec_cmd("vicinae deeplink vicinae://launch/clipboard/history"),
    { description = "Clipboard History" }
)
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(lock))
-- Super + . 将窗口移动到下一个工作区
hl.bind(mainMod .. " + period", hl.dsp.window.move({ workspace = "+1", follow = true }))
-- Super + , 将窗口移动到上一个工作区
hl.bind(mainMod .. " + comma", hl.dsp.window.move({ workspace = "-1", follow = true }))
hl.bind(mainMod .. " + bracketright", hl.dsp.focus({ workspace = "+1" }), { repeating = true })
hl.bind(mainMod .. " + bracketleft", hl.dsp.focus({ workspace = "-1" }), { repeating = true })
hl.bind(mainMod .. " + Tab", hl.dsp.window.cycle_next())
-- 将物理电源键 (XF86PowerOff) 绑定到 wlogout
hl.bind("XF86PowerOff", hl.dsp.exec_cmd(powerctl))
-- 拖拽 = 移动窗口
hl.bind("ALT + mouse:272", hl.dsp.window.drag(), { mouse = true })
-- 单纯点击（不拖动）= 切换悬浮
hl.bind("ALT + mouse:272", hl.dsp.window.float({ action = "toggle" }), { click = true })
-- Alt + 右键：任意位置拖动缩放浮动窗口 ✅
hl.bind("ALT + mouse:273", hl.dsp.window.resize(), { mouse = true })
