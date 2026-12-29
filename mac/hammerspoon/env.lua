-- hobo/mac/hammerspoon/env.lua -> ~/.hammerspoon/env.lua
-- Reads KEY=VALUE lines from ~/.hammerspoon/.env (untracked; see env.example)
local env = {}
local f = io.open(os.getenv("HOME") .. "/.hammerspoon/.env", "r")
if f then
  for line in f:lines() do
    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if k then env[k] = v:match('^"(.*)"$') or v:match("^'(.*)'$") or v end
  end
  f:close()
end
return env
