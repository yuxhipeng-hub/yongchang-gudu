-- Upgraded Multi-Zone & Multi-Shot Live Dora SSR Capture Harness for 《永昌古渡》
local Dora = require("Dora")
local json = require("json")
local Director, View, Content, Path = Dora.Director, Dora.View, Dora.Content, Dora.Path

local wp = Content.writablePath
local cfgPath = Path(wp, "zone_cap_cfg.json")
local logPath = Path(wp, "zone_cap_log.txt")

local logLines = { "WP=" .. tostring(wp) }
local function flushLog()
  Content:save(logPath, table.concat(logLines, "\n"))
end

local cfg = {}
if Content:exist(cfgPath) then
  local ok, parsed = pcall(json.decode, Content:load(cfgPath) or "{}")
  if ok and type(parsed) == "table" then cfg = parsed end
end

local gameRoot = cfg.gameRoot or "d:/开源游戏大赛/永昌古渡/game"
pcall(function() Content:insertSearchPath(1, gameRoot) end)
package.path = gameRoot .. "/?.lua;" .. gameRoot .. "/?/init.lua;" .. package.path

local okInit, errInit = pcall(dofile, gameRoot .. "/init.lua")
logLines[#logLines + 1] = "INIT=" .. tostring(okInit) .. " ERR=" .. tostring(errInit)
flushLog()

local dev = package.loaded.__yg_dev
local shots = cfg.shots or {}
local shotIdx = 1
local stage = "setup"
local waitFrames = 0

local helper = Dora.Node()
Director.ui:addChild(helper)

helper:schedule(function()
  if not dev or shotIdx > #shots then
    logLines[#logLines + 1] = "ALL_DONE=" .. tostring(#shots)
    flushLog()
    return true
  end

  local shot = shots[shotIdx]
  if stage == "setup" then
    dev.setStarted(true)
    if shot.hideUI ~= false and dev.hud and dev.hud.root then
      dev.hud.root.visible = false
    elseif dev.hud and dev.hud.root then
      dev.hud.root.visible = true
    end
    if shot.zone then
      dev.teleport(shot.zone, shot.spawn)
    end
    if shot.atmosphere then
      dev.setAtmosphere(shot.atmosphere)
    end
    if shot.season then
      dev.setSeason(shot.season)
    end
    if shot.emote then
      dev.spriteLayer:showEmote(dev.player, shot.emote, 4.0, 38)
    end
    waitFrames = shot.warmup or 24
    stage = "wait"
    return false
  elseif stage == "wait" then
    waitFrames = waitFrames - 1
    if waitFrames <= 0 then
      stage = "capture"
    end
    return false
  elseif stage == "capture" then
    local wr = dev.worldRoot
    local outW = shot.width or math.floor(View.size.width)
    local outH = shot.height or math.floor(View.size.height)
    local savedScaleX, savedScaleY = wr.scaleX, wr.scaleY
    local savedPos = wr.position

    local zoom = shot.zoom or 1.0
    local cx = shot.camX or (dev.world:current().w * 16)
    local cy = shot.camY or (dev.world:current().h * 16)
    wr.scaleX, wr.scaleY = zoom, zoom
    wr.position = Dora.Vec2(math.floor(outW * 0.5 - cx * zoom + 0.5), math.floor(outH * 0.5 - cy * zoom + 0.5))

    local targetNode = (shot.includeScreenOverlay and Director.ui) or wr
    local rt = Dora.RenderTarget(outW, outH)
    rt:renderWithClear(targetNode, Director.clearColor)

    wr.scaleX, wr.scaleY = savedScaleX, savedScaleY
    wr.position = savedPos

    local outFile = Path(wp, shot.file or ("shot_" .. shotIdx .. ".png"))
    stage = "saving"
    Dora.thread(function()
      local okSave = rt:saveAsync(outFile)
      logLines[#logLines + 1] = "SHOT_" .. shotIdx .. "=" .. tostring(okSave) .. " FILE=" .. tostring(outFile)
      flushLog()
      shotIdx = shotIdx + 1
      stage = "setup"
    end)
    return false
  end
  return false
end)
