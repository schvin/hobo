-- hobo/mac/hammerspoon/roam_days.lua -> ~/.hammerspoon/roam_days.lua
-- Yesterday / today / tomorrow keys for Roam. Quick presses add up, then it jumps once.
-- Needs env.lua, and ROAM_GRAPH=your-graph in ~/.hammerspoon/.env
-- Optional in .env: ROAM_MODE=desktop or ROAM_MODE=browser (default: desktop if it's running)

local env = require("env")

local MODS     = { "ctrl", "alt", "cmd" }
local SETTLE   = 0.25   -- wait this long after the last press before jumping
local REMEMBER = 60     -- seconds a later press keeps going from the last day shown
local ROAM_APP = "Roam Research"

local offset, lastPress, pending = 0, 0, nil

local function dayTime(n)
  local t = os.date("*t")
  return os.time({ year = t.year, month = t.month, day = t.day + n, hour = 12 })
end

local function after(delay, fn)
  if pending then pending:stop() end
  pending = hs.timer.doAfter(delay, fn)
end

local function desktopApp()
  if env.ROAM_MODE == "browser" then return nil end
  return hs.application.get(ROAM_APP)
end

local function jump()
  local graph = env.ROAM_GRAPH
  if not graph or graph == "" then
    return hs.alert.show("Set ROAM_GRAPH in ~/.hammerspoon/.env")
  end
  local path = "#/app/" .. graph .. "/page/" .. os.date("%m-%d-%Y", dayTime(offset))
  if desktopApp() or env.ROAM_MODE == "desktop" then
    hs.urlevent.openURL("roam://" .. path)
  else
    -- Reuse the front browser tab instead of opening a new one each time
    hs.eventtap.keyStroke({ "cmd" }, "l", 0)
    after(0.08, function()
      hs.eventtap.keyStrokes("https://roamresearch.com/" .. path)
      after(0.05, function() hs.eventtap.keyStroke({}, "return", 0) end)
    end)
  end
end

local function step(d)
  return function()
    local now = hs.timer.secondsSinceEpoch()
    if now - lastPress > REMEMBER then offset = 0 end
    lastPress = now
    offset = offset + d
    local t = dayTime(offset)
    hs.alert.closeAll()
    hs.alert.show(os.date("%a %b ", t) .. tonumber(os.date("%d", t))
      .. string.format("  (%+d)", offset), 1)
    after(SETTLE, jump)
  end
end

local function today()
  offset, lastPress = 0, 0
  local app = desktopApp()
  if app then app:activate() end
  after(app and 0.1 or 0.02, function() hs.eventtap.keyStroke({ "ctrl", "shift" }, "d", 0) end)
end

hs.hotkey.bind(MODS, "f16", step(-1))
hs.hotkey.bind(MODS, "f17", today)
hs.hotkey.bind(MODS, "f18", step(1))
