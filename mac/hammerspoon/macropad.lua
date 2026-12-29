-- hobo/mac/hammerspoon/macropad.lua -> ~/.hammerspoon/macropad.lua
-- DOIO KB16 (mac/doio/kb16_macropad.layout.json) sends Hyper+F13..F20 (layer 0)
-- and Meh+F13..F20 (layer 1). Ctrl+Alt+Cmd+F16..F18 are the Roam keys (roam_days.lua).
-- Needs HA_WEBHOOK=<Home Assistant webhook URL> in ~/.hammerspoon/.env

local env = require("env")
local HA_WEBHOOK = env.HA_WEBHOOK

local HYPER = { "cmd", "alt", "ctrl", "shift" }
local MEH   = { "alt", "ctrl", "shift" }

local function ha(action, n)
  if not HA_WEBHOOK or HA_WEBHOOK == "" then
    return hs.alert.show("Set HA_WEBHOOK in ~/.hammerspoon/.env")
  end
  hs.http.asyncPost(HA_WEBHOOK, hs.json.encode({ action = action, n = n or 0 }),
    { ["Content-Type"] = "application/json" },
    function(code)
      if code ~= 200 then hs.alert.show("HA: no response (" .. tostring(code) .. ")") end
    end)
end

-- Knobs fire once per detent. Collect detents for 150 ms, then send one request.
local pending, timers = {}, {}
local function knob(action, delta)
  pending[action] = (pending[action] or 0) + delta
  if timers[action] then return end
  timers[action] = hs.timer.doAfter(0.15, function()
    local n = pending[action]
    pending[action], timers[action] = 0, nil
    if n ~= 0 then ha(action, n) end
  end)
end

-- System-level mic mute: works in Teams, Zoom, FaceTime, anything.
local function toggleMic()
  local mic = hs.audiodevice.defaultInputDevice()
  if not mic then return hs.alert.show("No input device") end
  local target = not mic:inputMuted()
  mic:setInputMuted(target)
  if mic:inputMuted() ~= target then
    return hs.alert.show("This mic can't be muted by macOS")
  end
  hs.alert.show(target and "Mic muted" or "MIC LIVE")
  if HA_WEBHOOK then ha(target and "mic_muted" or "mic_live") end  -- mic works without HA
end

local function send(action) return function() ha(action) end end
local function turn(action, d) return function() knob(action, d) end end

-- Layer 0
hs.hotkey.bind(HYPER, "f13", toggleMic)
-- Hyper+F14 is left free: assign it as Todoist's own Quick Add shortcut
hs.hotkey.bind(HYPER, "f15", function() hs.application.launchOrFocus("Ghostty") end)
hs.hotkey.bind(HYPER, "f16", send("lights_toggle"))
hs.hotkey.bind(HYPER, "f17", send("scene_work"))
hs.hotkey.bind(HYPER, "f18", send("scene_movie"))
hs.hotkey.bind(HYPER, "f19", turn("dim", -1))
hs.hotkey.bind(HYPER, "f20", turn("dim", 1))

-- Layer 1
hs.hotkey.bind(MEH, "f13", send("ride_start"))
hs.hotkey.bind(MEH, "f14", send("ride_end"))
hs.hotkey.bind(MEH, "f15", send("hold_lights"))
hs.hotkey.bind(MEH, "f16", send("all_off"))
hs.hotkey.bind(MEH, "f17", turn("temp", -1))
hs.hotkey.bind(MEH, "f18", turn("temp", 1))
hs.hotkey.bind(MEH, "f19", turn("fan", -1))
hs.hotkey.bind(MEH, "f20", turn("fan", 1))
