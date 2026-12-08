local ENV = (getgenv and getgenv()) or shared
if ENV.BF_Monitor and type(ENV.BF_Monitor.Destroy) == "function" then
    pcall(ENV.BF_Monitor.Destroy)
end
ENV.BF_Monitor = nil

local CONFIG = {
    KEYS = {
        Toggle   = Enum.KeyCode.Insert,
        HideUI   = Enum.KeyCode.PageUp,
        Render3D = Enum.KeyCode.Delete,
        LowGfx   = Enum.KeyCode.M,
        Reset    = Enum.KeyCode.U,
    },
    FPS_MODES        = { LOW = 30, SUPER = 15 },
    DEFAULT_FPS_MODE = "DEFAULT",
    DEFAULT_CUSTOM   = 45,
    CUSTOM_MIN       = 5,
    CUSTOM_MAX       = 240,
    RESTORE_FPS      = 60,
    FPS_SAMPLE       = 0.5,

    RAM_LEVELS    = { L1 = 1800, L2 = 2400, L3 = 3200 },
    DEFAULT_LEVEL = "L3",

    CLEAN = { WINDOW = 8, MAX_WINDOW = 30, COOLDOWN = 30 },

    LOW = {
        BUDGET = 28,
        SWEEP_BUDGET = 40,
        FRAME_TIME_BUDGET = 0.0008,
        LOW_FPS_BUDGET = 0.0004,
        FAINT = 0.3,
        FAINT_RADIUS = 150,
        INCLUDE_PLAYERS = true,
        INCLUDE_SELF = false,
        ENFORCE_SECONDS = 15,
        STEALTH = true,
        FX_GLOW_VISIBLE = 0.45,
        HIDE_SPARKS = true,
        NEON_PLASTIC_MAX = 20,
    },

    SAVE_FILE = "KatoMonitorAFK_Config.json",
    SCRIPT_FILE = "KatoMonitorPC.lua",
    RAW_URL = "https://raw.githubusercontent.com/KatoYeager-sketch/KatoHub/refs/heads/master/KatoMonitorPC.lua",
    AUTO_STOP = false,
    ANTI_AFK = true,
}

local USE_EXTERNAL_RAM = false

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local Stats            = game:GetService("Stats")
local HttpService      = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local GuiService       = game:GetService("GuiService")
local Lighting         = game:GetService("Lighting")
local CoreGui          = game:GetService("CoreGui")

if not game:IsLoaded() then game.Loaded:Wait() end
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do task.wait(0.2); LocalPlayer = Players.LocalPlayer end

local alive = true
local connections = {}
local function track(c) connections[#connections + 1] = c; return c end

local HAS_FPSCAP = (typeof(setfpscap) == "function")

if not ENV.BF_OrigFps then
    local ok, v = pcall(function() return getfpscap() end)
    ENV.BF_OrigFps = (ok and tonumber(v) and tonumber(v) > 0) and tonumber(v) or CONFIG.RESTORE_FPS
end

local function copyLevels()
    return { L1 = CONFIG.RAM_LEVELS.L1, L2 = CONFIG.RAM_LEVELS.L2, L3 = CONFIG.RAM_LEVELS.L3 }
end

local State = {
    enabled = true,
    render3d = true,
    lowGfx = false,
    graySky = false,
    plasticSkills = false,
    level = CONFIG.DEFAULT_LEVEL,
    fpsMode = CONFIG.DEFAULT_FPS_MODE,
    customFps = CONFIG.DEFAULT_CUSTOM,
    levels = copyLevels(),
    counts = { L1 = 0, L2 = 0, L3 = 0 },
    freed = { L1 = 0, L2 = 0, L3 = 0 },
    lastClean = {},
    uiHidden = false,
    subOpen = false,
    subExpanded = false,
    mode = "Combat",
    modeSettings = {
        Combat = { lowGfx = false, graySky = false },
        Scenery = { lowGfx = false, graySky = false },
    },
    gfxLevel = "AUTO",
    fps = 0,
    overSince = nil,
    stripped = 0,
    faint = 0,
    parts = 0,
    pending = 0,
    saveStatusUntil = 0,
    autoLoad = false,
    uiScaleMain = 1,
    uiScaleSub = 1,
}

local Clean = { active = false, level = nil, base = 0, gain = 0, before = 0, start = 0, nextAllowed = 0 }

local LowGfx = {
    queue = {}, head = 1, tail = 0, active = false,
    scanStack = {}, scanHead = 1, scanTail = 0, sweeping = false,
    restoreQueue = {}, restoreHead = 1, restoreTail = 0, restoring = false,
    fastQueue = {}, fastHead = 1, fastTail = 0,
}
local Mods = setmetatable({}, { __mode = "k" })
local DetachedMods = {}
local Missing = setmetatable({}, { __mode = "k" })
local Done = setmetatable({}, { __mode = "k" })
local Counted = setmetatable({}, { __mode = "k" })
LowGfx.Restoring = setmetatable({}, { __mode = "k" })

function LowGfx.origValue(obj, name)
    local props = Mods[obj] or LowGfx.Restoring[obj]
    local rec = props and props[name]
    if rec then return rec.orig end
    local ok, v = pcall(function() return obj[name] end)
    if ok then return v end
    return nil
end

function LowGfx.scale()
    local f = State.fps or 0
    local s = 1
    if f > 0 and f < 20 then s = 0.45
    elseif f > 0 and f < 30 then s = 0.65
    elseif f > 0 and f < 45 then s = 0.85 end
    if os.clock() < (LowGfx.settleUntil or 0) then s = s * 0.6 end
    return s
end
local GraySkyOrig = {}
local GrayAtmOrig = {}
local GrayCloudsOrig = {}
local GrayCreatedSky = nil
local GrayCreatedAtm = nil
local GrayLightOrig = nil
local grayUpdating = false
local graySkyAssetUrl = nil
local GRAY_SKY_PNG_B64 = "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAGUlEQVR4nGOMiU9hIAUwkaR6VMOohiGlAQCg5wE/MpQzQAAAAABJRU5ErkJggg=="

local function getGraySkyAsset()
    if graySkyAssetUrl ~= nil then return graySkyAssetUrl end
    local assetFn = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset)
    if assetFn and type(writefile) == "function" then
        local fileName = "KatoGraySky16.png"
        local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        local data = string.gsub(GRAY_SKY_PNG_B64, "[^" .. b .. "=]", "")
        local decoded = (data:gsub(".", function(x)
            if x == "=" then return "" end
            local r, f = "", (b:find(x, 1, true) - 1)
            for i = 6, 1, -1 do
                r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0")
            end
            return r
        end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
            if #x ~= 8 then return "" end
            local c = 0
            for i = 1, 8 do
                c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0)
            end
            return string.char(c)
        end))
        pcall(writefile, fileName, decoded)
        local okAsset, url = pcall(assetFn, fileName)
        if okAsset and type(url) == "string" and #url > 0 then
            graySkyAssetUrl = url
            return graySkyAssetUrl
        end
    end
    graySkyAssetUrl = ""
    return ""
end

local EFFECT = {
    ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true,
    Sparkles = true, PointLight = true, SpotLight = true, SurfaceLight = true, Highlight = true, Explosion = true,
}
local STRIP = {
    Decal = { "Transparency", 1 },
    Texture = { "Transparency", 1 },
    Shirt = { "ShirtTemplate", "" },
    Pants = { "PantsTemplate", "" },
    ShirtGraphic = { "Graphic", "" },
    Accessory = { "Parent", nil },
    Hat = { "Parent", nil },
    SurfaceAppearance = { "Parent", nil },
    MaterialVariant = { "Parent", nil },
}

local BOSS_NAMES = {
    "leviathan", "seabeast", "sea beast", "terror shark", "terrorshark",
    "piranha", "ship", "ghost ship", "kracken", "kraken", "boss",
}

LowGfx.bossCache = LowGfx.bossCache or setmetatable({}, { __mode = "k" })

LowGfx.bossSeen = {}
local function isSpecialBossObject(inst)
    local cur = inst
    local vn = 0
    local cache = LowGfx.bossCache
    local result = false
    for _ = 1, 6 do
        if not cur or cur == workspace then break end
        local cached = cache[cur]
        if cached ~= nil then result = cached; break end
        local n = string.lower(cur.Name)
        local hit = false
        for _, kw in ipairs(BOSS_NAMES) do
            if string.find(n, kw, 1, true) then hit = true; break end
        end
        vn = vn + 1
        LowGfx.bossSeen[vn] = cur
        if hit then result = true; break end
        cur = cur.Parent
    end
    for i = 1, vn do
        cache[LowGfx.bossSeen[i]] = result
        LowGfx.bossSeen[i] = nil
    end
    return result
end

local function isShaderObject(inst)
    local p = inst
    for _ = 1, 3 do
        if not p then return false end
        local n = p.Name
        if n:sub(1, 4) == "BFS_" or n:sub(1, 5) == "KATO_" or n:sub(1, 4) == "BFM_" then return true end
        p = p.Parent
    end
    return false
end

local function setFpsCap(n)
    if HAS_FPSCAP then pcall(setfpscap, n) end
end

local function targetFps()
    if State.fpsMode == "DEFAULT" then return ENV.BF_OrigFps end
    if State.fpsMode == "CUSTOM" then return State.customFps end
    return CONFIG.FPS_MODES[State.fpsMode]
end

local function applyFps()
    LowGfx.settleUntil = math.max(LowGfx.settleUntil or 0, os.clock() + 1.5)
    setFpsCap(State.enabled and targetFps() or ENV.BF_OrigFps)
end

local function setFpsMode(mode)
    State.fpsMode = mode
    applyFps()
end

local function setRender3D(v)
    State.render3d = v and true or false
    pcall(function() RunService:Set3dRenderingEnabled(State.render3d) end)
end

local SKY_GRAY_PROPS = {
    "CelestialBodiesShown", "StarCount",
    "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp",
}
local ATM_GRAY_PROPS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }

local GrayConns = {}
local grayLoopToken = 0
local GraySkyAppliedTex = setmetatable({}, { __mode = "k" })

local function colorClose(a, b)
    return math.abs(a.R - b.R) < 0.015 and math.abs(a.G - b.G) < 0.015 and math.abs(a.B - b.B) < 0.015
end

local function clearGrayConns()
    grayLoopToken = grayLoopToken + 1
    GraySkyAppliedTex = setmetatable({}, { __mode = "k" })
    pcall(function() RunService:UnbindFromRenderStep("KatoGraySkyLock") end)
    for _, c in ipairs(GrayConns) do
        pcall(function() c:Disconnect() end)
    end
    GrayConns = {}
end

local enforceGraySkyObjects

local function applyGrayToSkyObj(sky)
    if not sky or not sky:IsA("Sky") or sky == GrayCreatedSky then return end
    if not GraySkyOrig[sky] then
        local t = {}
        for _, prop in ipairs(SKY_GRAY_PROPS) do
            local ok, val = pcall(function() return sky[prop] end)
            if ok then t[prop] = val end
        end
        GraySkyOrig[sky] = t
    end
    pcall(function() sky.CelestialBodiesShown = false end)
    pcall(function() sky.StarCount = 0 end)
    local tex = getGraySkyAsset()
    if tex ~= "" then
        for _, face in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
            pcall(function() sky[face] = tex end)
        end
    end
    pcall(function() GraySkyAppliedTex[sky] = sky.SkyboxBk end)
end

local function applyGrayToAtmosphere(atm)
    if not atm or not atm:IsA("Atmosphere") or atm == GrayCreatedAtm then return end
    if not GrayAtmOrig[atm] then
        local t = {}
        for _, prop in ipairs(ATM_GRAY_PROPS) do
            local val = LowGfx.origValue(atm, prop)
            if val ~= nil then t[prop] = val end
        end
        GrayAtmOrig[atm] = t
    end
    local hasTex = getGraySkyAsset() ~= ""
    pcall(function()
        atm.Density = hasTex and 0 or 0.45
        atm.Offset = 0
        atm.Haze = hasTex and 0 or 2.2
        atm.Glare = 0
        atm.Color = Color3.fromRGB(108, 110, 114)
        atm.Decay = Color3.fromRGB(92, 94, 98)
    end)
end

local function floorGrayColor(c, minR, minG, minB)
    return Color3.new(math.max(c.R, minR / 255), math.max(c.G, minG / 255), math.max(c.B, minB / 255))
end

local function applyGrayLightingFloor()
    if not State.graySky or grayUpdating then return end
    grayUpdating = true
    if not GrayLightOrig then
        GrayLightOrig = {
            Ambient = Lighting.Ambient,
            OutdoorAmbient = Lighting.OutdoorAmbient,
            ColorShift_Top = Lighting.ColorShift_Top,
            ColorShift_Bottom = Lighting.ColorShift_Bottom,
            Brightness = LowGfx.origValue(Lighting, "Brightness"),
            ExposureCompensation = LowGfx.origValue(Lighting, "ExposureCompensation"),
            FogColor = Lighting.FogColor,
            FogStart = Lighting.FogStart,
            FogEnd = Lighting.FogEnd,
        }
    end
    pcall(function()
        Lighting.ColorShift_Top = Color3.fromRGB(108, 110, 114)
        Lighting.ColorShift_Bottom = Color3.fromRGB(92, 94, 98)
        Lighting.Ambient = Color3.fromRGB(134, 136, 140)
        Lighting.OutdoorAmbient = Color3.fromRGB(160, 162, 166)
        Lighting.Brightness = math.clamp(GrayLightOrig.Brightness, 1.05, 1.35)
        Lighting.ExposureCompensation = math.clamp(GrayLightOrig.ExposureCompensation, 0.05, 0.25)
        Lighting.FogColor = Color3.fromRGB(108, 110, 114)
        Lighting.FogStart = 900
        Lighting.FogEnd = 3000
    end)
    grayUpdating = false
end

local applyLowEnv

enforceGraySkyObjects = function()
    if not State.graySky then return end
    local hasAtm = false
    for _, child in ipairs(Lighting:GetChildren()) do
        if child:IsA("Sky") and child ~= GrayCreatedSky then
            applyGrayToSkyObj(child)
        elseif child:IsA("Atmosphere") then
            hasAtm = true
            if child == GrayCreatedAtm then
                local hasTex = getGraySkyAsset() ~= ""
                pcall(function()
                    child.Density = hasTex and 0 or 0.45
                    child.Offset = 0
                    child.Haze = hasTex and 0 or 2.2
                    child.Glare = 0
                    child.Color = Color3.fromRGB(108, 110, 114)
                    child.Decay = Color3.fromRGB(92, 94, 98)
                end)
            else
                applyGrayToAtmosphere(child)
            end
        end
    end
    if not hasAtm and not GrayCreatedAtm then
        local a = Instance.new("Atmosphere")
        a.Name = "BFM_GraySky_Atm"
        local hasTex = getGraySkyAsset() ~= ""
        a.Density = hasTex and 0 or 0.45
        a.Offset = 0
        a.Haze = hasTex and 0 or 2.2
        a.Glare = 0
        a.Color = Color3.fromRGB(108, 110, 114)
        a.Decay = Color3.fromRGB(92, 94, 98)
        a.Parent = Lighting
        GrayCreatedAtm = a
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for _, c in ipairs(terrain:GetChildren()) do
            if c:IsA("Clouds") then
                if GrayCloudsOrig[c] == nil then GrayCloudsOrig[c] = LowGfx.origValue(c, "Enabled") end
                pcall(function() c.Enabled = false end)
            end
        end
    end
    applyGrayLightingFloor()
end

local function restoreAllGraySky()
    grayUpdating = true
    clearGrayConns()
    for sky, props in pairs(GraySkyOrig) do
        if sky and sky.Parent then
            local origParent = sky.Parent
            for prop, val in pairs(props) do
                pcall(function() sky[prop] = val end)
            end
            pcall(function()
                sky.Parent = nil
                sky.Parent = origParent
            end)
        end
    end
    GraySkyOrig = {}
    if GrayCreatedSky then
        pcall(function() GrayCreatedSky:Destroy() end)
        GrayCreatedSky = nil
    end
    for atm, props in pairs(GrayAtmOrig) do
        if atm and atm.Parent then
            for prop, val in pairs(props) do
                pcall(function() atm[prop] = val end)
            end
        end
    end
    GrayAtmOrig = {}
    if GrayCreatedAtm then
        pcall(function() GrayCreatedAtm:Destroy() end)
        GrayCreatedAtm = nil
    end
    for _, child in ipairs(Lighting:GetChildren()) do
        if child.Name == "BFM_GraySky" or child.Name == "BFM_GraySky_Atm" then
            pcall(function() child:Destroy() end)
        end
    end
    for cl, origEnabled in pairs(GrayCloudsOrig) do
        if cl and cl.Parent then
            pcall(function() cl.Enabled = origEnabled end)
        end
    end
    GrayCloudsOrig = {}
    if GrayLightOrig then
        for prop, val in pairs(GrayLightOrig) do
            pcall(function() Lighting[prop] = val end)
        end
        GrayLightOrig = nil
    end
    grayUpdating = false
    if LowGfx.active and applyLowEnv then
        pcall(applyLowEnv)
    end
end

local function setGraySky(on)
    State.graySky = on and true or false
    if State.modeSettings and State.modeSettings[State.mode] then
        State.modeSettings[State.mode].graySky = State.graySky
    end

    if State.graySky then
        local hasSky = false
        for _, child in ipairs(Lighting:GetChildren()) do
            if child:IsA("Sky") and child ~= GrayCreatedSky then
                hasSky = true
                break
            end
        end
        if not hasSky and not GrayCreatedSky then
            local s = Instance.new("Sky")
            s.Name = "BFM_GraySky"
            s.CelestialBodiesShown = false
            s.StarCount = 0
            local tex = getGraySkyAsset()
            if tex ~= "" then
                for _, face in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
                    pcall(function() s[face] = tex end)
                end
            end
            s.Parent = Lighting
            GrayCreatedSky = s
        end
        clearGrayConns()
        local myGrayToken = grayLoopToken
        local gTop = Color3.fromRGB(108, 110, 114)
        local gBot = Color3.fromRGB(92, 94, 98)
        GrayConns[#GrayConns + 1] = Lighting.ChildAdded:Connect(function(ch)
            if State.graySky and myGrayToken == grayLoopToken and (ch:IsA("Sky") or ch:IsA("Atmosphere") or ch:IsA("Clouds")) then
                if enforceGraySkyObjects then pcall(enforceGraySkyObjects) end
            end
        end)
        local cachedTerrain = workspace:FindFirstChildOfClass("Terrain")
        local lastGrayScan = 0
        RunService:BindToRenderStep("KatoGraySkyLock", Enum.RenderPriority.Last.Value + 100, function()
            if not alive or not State.graySky or myGrayToken ~= grayLoopToken or grayUpdating then return end
            grayUpdating = true
            local nowG = os.clock()
            local scanChildren = (nowG - lastGrayScan) >= 0.25
            if scanChildren then lastGrayScan = nowG end
            pcall(function()
                if scanChildren and cachedTerrain and cachedTerrain.Parent then
                    for _, tc in ipairs(cachedTerrain:GetChildren()) do
                        if tc:IsA("Clouds") and tc.Enabled then
                            if GrayCloudsOrig[tc] == nil then GrayCloudsOrig[tc] = LowGfx.origValue(tc, "Enabled") end
                            tc.Enabled = false
                        end
                    end
                end
                if not colorClose(Lighting.FogColor, gTop) then Lighting.FogColor = gTop end
                if math.abs(Lighting.FogStart - 900) > 1 then Lighting.FogStart = 900 end
                if math.abs(Lighting.FogEnd - 3000) > 1 then Lighting.FogEnd = 3000 end
                if not colorClose(Lighting.ColorShift_Top, gTop) then Lighting.ColorShift_Top = gTop end
                if not colorClose(Lighting.ColorShift_Bottom, gBot) then Lighting.ColorShift_Bottom = gBot end
                local gAmb = Color3.fromRGB(134, 136, 140)
                local gOutAmb = Color3.fromRGB(160, 162, 166)
                if not colorClose(Lighting.OutdoorAmbient, gOutAmb) then Lighting.OutdoorAmbient = gOutAmb end
                if not colorClose(Lighting.Ambient, gAmb) then Lighting.Ambient = gAmb end
                if GrayLightOrig then
                    local mb = math.clamp(GrayLightOrig.Brightness, 1.05, 1.35)
                    local me = math.clamp(GrayLightOrig.ExposureCompensation, 0.05, 0.25)
                    if math.abs(Lighting.Brightness - mb) > 0.02 then Lighting.Brightness = mb end
                    if math.abs(Lighting.ExposureCompensation - me) > 0.02 then Lighting.ExposureCompensation = me end
                end
                if scanChildren then
                local tex = getGraySkyAsset()
                local targetDens = (tex ~= "") and 0 or 0.45
                local targetHaze = (tex ~= "") and 0 or 2.2
                for _, ch in ipairs(Lighting:GetChildren()) do
                    if ch:IsA("Atmosphere") then
                        if not GrayAtmOrig[ch] and ch ~= GrayCreatedAtm then
                            applyGrayToAtmosphere(ch)
                        else
                            if not colorClose(ch.Color, gTop) then ch.Color = gTop end
                            if not colorClose(ch.Decay, gBot) then ch.Decay = gBot end
                            if math.abs(ch.Density - targetDens) > 0.02 then ch.Density = targetDens end
                            if math.abs(ch.Haze - targetHaze) > 0.08 then ch.Haze = targetHaze end
                            if math.abs(ch.Glare) > 0.02 then ch.Glare = 0 end
                            if math.abs(ch.Offset) > 0.02 then ch.Offset = 0 end
                        end
                    elseif ch:IsA("Sky") and ch ~= GrayCreatedSky then
                        if not GraySkyOrig[ch] then
                            applyGrayToSkyObj(ch)
                        else
                            if ch.CelestialBodiesShown then ch.CelestialBodiesShown = false end
                            if ch.StarCount ~= 0 then ch.StarCount = 0 end
                            if tex ~= "" and GraySkyAppliedTex[ch] ~= ch.SkyboxBk then
                                for _, face in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do
                                    ch[face] = tex
                                end
                                GraySkyAppliedTex[ch] = ch.SkyboxBk
                            end
                        end
                    end
                end
                end
            end)
            grayUpdating = false
        end)
        enforceGraySkyObjects()
    else
        restoreAllGraySky()
    end
end

local function readStatsRam()
    local ok, v = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
    return ok and tonumber(v) or 0
end

local function readExternalRam()
    local f = ENV.BF_ProcessRamReader
    if type(f) ~= "function" then return nil end
    local ok, v = pcall(f)
    return ok and tonumber(v) or nil
end

local function currentRam()
    local statsRam = readStatsRam()
    local extRam = readExternalRam()
    return (USE_EXTERNAL_RAM and extRam) or statsRam, extRam
end

LowGfx.rawGet = function(obj, name) return obj[name] end
LowGfx.rawSet = function(obj, name, value) obj[name] = value end

local function readProp(obj, name)
    local ok, v = pcall(LowGfx.rawGet, obj, name)
    if ok then return true, v, false end
    if type(gethiddenproperty) == "function" then
        local ok2, v2 = pcall(gethiddenproperty, obj, name)
        if ok2 then return true, v2, true end
    end
    return false
end

local function writeProp(obj, name, value, hidden)
    if hidden then
        if type(sethiddenproperty) == "function" then pcall(sethiddenproperty, obj, name, value) end
    elseif not pcall(LowGfx.rawSet, obj, name, value) and type(sethiddenproperty) == "function" then
        pcall(sethiddenproperty, obj, name, value)
    end
end

local function same(a, b)
    if a == b then return true end
    return typeof(a) == "NumberSequence" and typeof(b) == "NumberSequence" and tostring(a) == tostring(b)
end

LowGfx.ScArr = setmetatable({}, { __mode = "v" })
LowGfx.ScN = 0
LowGfx.ScSeen = setmetatable({}, { __mode = "k" })
LowGfx.sc = false

local function setProp(obj, name, value, sc)
    local props = Mods[obj]
    if not props then
        local pend = LowGfx.Restoring[obj]
        if pend then
            LowGfx.Restoring[obj] = nil
            Mods[obj] = pend
            props = pend
        end
    end
    local rec = props and props[name]
    if rec and same(rec.set, value) then return end
    local ok, current, hidden = readProp(obj, name)
    if not ok then return end
    if not props then
        props = {}
        Mods[obj] = props
    end
    if not rec then
        rec = { orig = current, hidden = hidden }
        props[name] = rec
    elseif not same(current, rec.set) then
        rec.orig = current
    end
    if same(current, value) then
        rec.set = current
        return
    end
    if name == "Parent" and value == nil then
        DetachedMods[obj] = true
    end
    writeProp(obj, name, value, rec.hidden)
    rec.set = value
    if sc or LowGfx.sc then
        rec.sc = true
        if not LowGfx.ScSeen[obj] then
            LowGfx.ScSeen[obj] = true
            LowGfx.ScN = LowGfx.ScN + 1
            LowGfx.ScArr[LowGfx.ScN] = obj
        end
    else
        rec.sc = nil
    end
end

local function restoreOneMod(obj, props)
    if not obj or type(props) ~= "table" then return end
    local pRec = props.Parent
    if pRec then
        local okDesc, inGame = pcall(function() return pRec.orig and pRec.orig:IsDescendantOf(game) end)
        if okDesc and inGame then
            writeProp(obj, "Parent", pRec.orig, pRec.hidden)
        end
        DetachedMods[obj] = nil
    end
    for name, rec in pairs(props) do
        if name ~= "Parent" then
            writeProp(obj, name, rec.orig, rec.hidden)
        end
    end
end

local function restoreAllMods(immediate)
    if immediate then
        for obj, props in pairs(Mods) do
            pcall(restoreOneMod, obj, props)
        end
        for obj, props in pairs(LowGfx.Restoring) do
            pcall(restoreOneMod, obj, props)
        end
        LowGfx.restoreQueue, LowGfx.restoreHead, LowGfx.restoreTail, LowGfx.restoring = {}, 1, 0, false
        DetachedMods = {}
        LowGfx.Restoring = setmetatable({}, { __mode = "k" })
        Mods = setmetatable({}, { __mode = "k" }); Missing = setmetatable({}, { __mode = "k" }); Done = setmetatable({}, { __mode = "k" }); Counted = setmetatable({}, { __mode = "k" })
        return
    end
    local rq, t = {}, 0
    local oq = LowGfx.restoreQueue
    for i = LowGfx.restoreHead, LowGfx.restoreTail do
        local o = oq[i]
        if o and LowGfx.Restoring[o] then
            t = t + 1
            rq[t] = o
        end
    end
    for obj, props in pairs(Mods) do
        local old = LowGfx.Restoring[obj]
        if old then
            for name, rec in pairs(props) do
                if not old[name] then old[name] = rec end
            end
        else
            LowGfx.Restoring[obj] = props
            t = t + 1
            rq[t] = obj
        end
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if LowGfx.Restoring[Lighting] then
        local lp = LowGfx.Restoring[Lighting]
        LowGfx.Restoring[Lighting] = nil
        pcall(restoreOneMod, Lighting, lp)
    end
    if terrain and LowGfx.Restoring[terrain] then
        local tp = LowGfx.Restoring[terrain]
        LowGfx.Restoring[terrain] = nil
        pcall(restoreOneMod, terrain, tp)
    end
    if LowGfx.rsRef and LowGfx.Restoring[LowGfx.rsRef] then
        local rp = LowGfx.Restoring[LowGfx.rsRef]
        LowGfx.Restoring[LowGfx.rsRef] = nil
        pcall(restoreOneMod, LowGfx.rsRef, rp)
    end
    for _, lc in ipairs(Lighting:GetChildren()) do
        if LowGfx.Restoring[lc] then
            local cp = LowGfx.Restoring[lc]
            LowGfx.Restoring[lc] = nil
            pcall(restoreOneMod, lc, cp)
        end
    end
    local cam = workspace.CurrentCamera
    if cam then
        for _, cc in ipairs(cam:GetChildren()) do
            if LowGfx.Restoring[cc] then
                local cp = LowGfx.Restoring[cc]
                LowGfx.Restoring[cc] = nil
                pcall(restoreOneMod, cc, cp)
            end
        end
    end
    if t > 1 then
        local prio, rest, pn, rn = {}, {}, 0, 0
        for i = 1, t do
            local o = rq[i]
            local props = o and LowGfx.Restoring[o]
            if props then
                if props.Parent or o:IsA("Shirt") or o:IsA("Pants") or o:IsA("ShirtGraphic") then
                    pn = pn + 1
                    prio[pn] = o
                else
                    rn = rn + 1
                    rest[rn] = o
                end
            end
        end
        for i = 1, pn do rq[i] = prio[i] end
        for i = 1, rn do rq[pn + i] = rest[i] end
        t = pn + rn
    end
    LowGfx.restoreQueue, LowGfx.restoreHead, LowGfx.restoreTail = rq, 1, t
    LowGfx.restoring = t > 0
    DetachedMods = {}
    Mods = setmetatable({}, { __mode = "k" }); Missing = setmetatable({}, { __mode = "k" }); Done = setmetatable({}, { __mode = "k" }); Counted = setmetatable({}, { __mode = "k" })
end

local function processRestoreQueue()
    if not LowGfx.restoring then return end
    local rq = LowGfx.restoreQueue
    local budgetTime = (State.fps > 0 and State.fps < 20) and 0.010 or 0.020
    local t0 = os.clock()
    local n = 0
    while LowGfx.restoreHead <= LowGfx.restoreTail do
        local obj = rq[LowGfx.restoreHead]
        rq[LowGfx.restoreHead] = nil
        LowGfx.restoreHead = LowGfx.restoreHead + 1
        local props = obj and LowGfx.Restoring[obj]
        if props then
            LowGfx.Restoring[obj] = nil
            pcall(restoreOneMod, obj, props)
        end
        n = n + 1
        if n >= 4000 or (os.clock() - t0) >= budgetTime then break end
    end
    if LowGfx.restoreHead > LowGfx.restoreTail then
        LowGfx.restoreQueue, LowGfx.restoreHead, LowGfx.restoreTail, LowGfx.restoring = {}, 1, 0, false
    end
end

local function pruneMods()
    Missing = {}
    if #LowGfx.plasticConns > 0 then
        local aliveConns = {}
        for _, entry in ipairs(LowGfx.plasticConns) do
            if type(entry) == "table" then
                local c, inst = entry.conn, entry.inst
                if c and c.Connected and inst and inst.Parent then
                    aliveConns[#aliveConns + 1] = entry
                else
                    if c then pcall(function() c:Disconnect() end) end
                    if inst then LowGfx.PlasticLocks[inst] = nil end
                end
            elseif entry and entry.Connected then
                aliveConns[#aliveConns + 1] = entry
            end
        end
        LowGfx.plasticConns = aliveConns
    end
    for obj in pairs(DetachedMods) do
        local props = Mods[obj]
        local pRec = props and props.Parent
        local origParent = pRec and pRec.orig
        local inGame = false
        if origParent then
            local okD, resD = pcall(function() return origParent:IsDescendantOf(game) end)
            inGame = okD and resD
        end
        if not inGame then
            DetachedMods[obj] = nil
            Mods[obj] = nil
        end
    end
    if LowGfx.ScN > 0 and not LowGfx.retreat then
        local old = LowGfx.ScArr
        local out, m = setmetatable({}, { __mode = "v" }), 0
        for i = 1, LowGfx.ScN do
            local o = old[i]
            if o and o.Parent then
                m = m + 1
                out[m] = o
            end
        end
        LowGfx.ScArr, LowGfx.ScN = out, m
    end
end

local function renderingSettings()
    local ok, s = pcall(function() return settings().Rendering end)
    if ok and s then
        LowGfx.rsRef = s
        return s
    end
    return LowGfx.rsRef
end

local OrigSavedQuality = nil
local OrigRenderQuality = nil
local OrigRenderDetail = nil

local SAVED_QUALITY_MAP = {
    AUTO = Enum.SavedQualitySetting.Automatic,
    [1] = Enum.SavedQualitySetting.QualityLevel1,
    [2] = Enum.SavedQualitySetting.QualityLevel2,
    [3] = Enum.SavedQualitySetting.QualityLevel3,
    [4] = Enum.SavedQualitySetting.QualityLevel4,
    [5] = Enum.SavedQualitySetting.QualityLevel5,
    [6] = Enum.SavedQualitySetting.QualityLevel6,
    [7] = Enum.SavedQualitySetting.QualityLevel7,
    [8] = Enum.SavedQualitySetting.QualityLevel8,
    [9] = Enum.SavedQualitySetting.QualityLevel9,
    [10] = Enum.SavedQualitySetting.QualityLevel10,
}

local RENDER_QUALITY_MAP = {
    AUTO = Enum.QualityLevel.Automatic,
    [1] = Enum.QualityLevel.Level01,
    [2] = Enum.QualityLevel.Level02,
    [3] = Enum.QualityLevel.Level04,
    [4] = Enum.QualityLevel.Level06,
    [5] = Enum.QualityLevel.Level08,
    [6] = Enum.QualityLevel.Level10,
    [7] = Enum.QualityLevel.Level12,
    [8] = Enum.QualityLevel.Level15,
    [9] = Enum.QualityLevel.Level18,
    [10] = Enum.QualityLevel.Level21,
}

local function captureOrigGfxQuality()
    if LowGfx.gfxTouched then return end
    LowGfx.gfxTouched = true
    OrigSavedQuality, OrigRenderQuality = nil, nil
    pcall(function()
        local ugs = UserSettings():GetService("UserGameSettings")
        if ugs then OrigSavedQuality = ugs.SavedQualityLevel end
    end)
    local rs = renderingSettings()
    if rs then
        pcall(function() OrigRenderQuality = rs.QualityLevel end)
    end
end

LowGfx.gfxApplyToken = 0

local function applyRobloxGfxLevel(lvl)
    captureOrigGfxQuality()
    local savedEnum = SAVED_QUALITY_MAP[lvl]
    local renderEnum = RENDER_QUALITY_MAP[lvl]
    LowGfx.gfxApplyToken = (LowGfx.gfxApplyToken or 0) + 1
    local myTok = LowGfx.gfxApplyToken
    task.spawn(function()
        if savedEnum then
            pcall(function()
                local ugs = UserSettings():GetService("UserGameSettings")
                if ugs and ugs.SavedQualityLevel ~= savedEnum then
                    ugs.SavedQualityLevel = savedEnum
                end
            end)
        end
        task.wait()
        if not alive or myTok ~= LowGfx.gfxApplyToken then return end
        if renderEnum then
            local rs = renderingSettings()
            if rs then
                pcall(function()
                    if rs.QualityLevel ~= renderEnum then
                        rs.QualityLevel = renderEnum
                    end
                end)
            end
        end
    end)
end

local function restoreRobloxGfxLevel()
    if not LowGfx.gfxTouched then return end
    LowGfx.gfxApplyToken = (LowGfx.gfxApplyToken or 0) + 1
    local myTok = LowGfx.gfxApplyToken
    local savedAuto = (OrigSavedQuality ~= nil) and (OrigSavedQuality == Enum.SavedQualitySetting.Automatic)
    task.spawn(function()
        if OrigSavedQuality ~= nil then
            pcall(function()
                local ugs = UserSettings():GetService("UserGameSettings")
                if ugs and ugs.SavedQualityLevel ~= OrigSavedQuality then
                    ugs.SavedQualityLevel = OrigSavedQuality
                end
            end)
        end
        task.wait()
        if myTok ~= LowGfx.gfxApplyToken then return end
        local rs = renderingSettings()
        if rs then
            pcall(function()
                local target = savedAuto and Enum.QualityLevel.Automatic or OrigRenderQuality
                if target ~= nil and rs.QualityLevel ~= target then
                    rs.QualityLevel = target
                end
            end)
        end
        LowGfx.gfxTouched = false
    end)
end

LowGfx.postLocks = LowGfx.postLocks or setmetatable({}, { __mode = "k" })

local function muteLightingChild(e)
    if isShaderObject(e) then return end
    if e:IsA("PostEffect") then
        setProp(e, "Enabled", false)
        if not LowGfx.postLocks[e] then
            LowGfx.postLocks[e] = true
            track(e:GetPropertyChangedSignal("Enabled"):Connect(function()
                if alive and LowGfx.active and e.Enabled then
                    setProp(e, "Enabled", false)
                end
            end))
        end
    elseif e:IsA("Atmosphere") then
        if State.graySky then return end
        setProp(e, "Density", 0)
        setProp(e, "Haze", 0)
        setProp(e, "Glare", 0)
    end
end

applyLowEnv = function()
    setProp(Lighting, "GlobalShadows", false)
    setProp(Lighting, "EnvironmentDiffuseScale", 0)
    setProp(Lighting, "EnvironmentSpecularScale", 0)
    if not State.graySky then
        pcall(function()
            if Lighting.Brightness > 1.15 then setProp(Lighting, "Brightness", 1.15) end
            if Lighting.ExposureCompensation > -0.1 then setProp(Lighting, "ExposureCompensation", -0.1) end
        end)
    end

    for _, e in ipairs(Lighting:GetChildren()) do
        pcall(muteLightingChild, e)
    end
    local cam = workspace.CurrentCamera
    if cam then
        for _, e in ipairs(cam:GetChildren()) do
            if e:IsA("PostEffect") then
                pcall(muteLightingChild, e)
            end
        end
    end

    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        if terrain.WaterWaveSize ~= 0 then setProp(terrain, "WaterWaveSize", 0) end
        if terrain.WaterWaveSpeed ~= 0 then setProp(terrain, "WaterWaveSpeed", 0) end
        if terrain.WaterReflectance ~= 0 then setProp(terrain, "WaterReflectance", 0) end
        if terrain.WaterTransparency ~= 0 then setProp(terrain, "WaterTransparency", 0) end
        pcall(function() if terrain.Decoration then setProp(terrain, "Decoration", false) end end)
        for _, c in ipairs(terrain:GetChildren()) do
            if c:IsA("Clouds") and not State.graySky then
                setProp(c, "Enabled", false)
            end
        end
    end

    if State.gfxLevel == "AUTO" then
        captureOrigGfxQuality()
        local rs = renderingSettings()
        if rs then
            task.spawn(function()
                if not alive or not LowGfx.active or State.gfxLevel ~= "AUTO" then return end
                local okQ, curQ = pcall(function() return rs.QualityLevel end)
                if okQ and curQ ~= Enum.QualityLevel.Level01 then
                    pcall(function() rs.QualityLevel = Enum.QualityLevel.Level01 end)
                    task.wait()
                end
                if not alive or not LowGfx.active or State.gfxLevel ~= "AUTO" then return end
                local okM, curM = pcall(function() return rs.MeshPartDetailLevel end)
                if okM and curM ~= Enum.MeshPartDetailLevel.Level04 then
                    setProp(rs, "MeshPartDetailLevel", Enum.MeshPartDetailLevel.Level04)
                end
            end)
        end
    end
end

LowGfx.CharCacheV = setmetatable({}, { __mode = "k" })
LowGfx.CharCacheT = setmetatable({}, { __mode = "k" })
local function charModel(inst)
    local p = inst.Parent
    local now = os.clock()
    while p and p ~= workspace do
        local isChar
        local t = LowGfx.CharCacheT[p]
        if t and now - t < 2 then
            isChar = LowGfx.CharCacheV[p]
        else
            isChar = p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") ~= nil
            LowGfx.CharCacheV[p] = isChar
            LowGfx.CharCacheT[p] = now
        end
        if isChar then return p end
        p = p.Parent
    end
    return nil
end

local cachedChar = nil
local WATER_FX_KEYWORDS = { "splash", "foam", "ripple", "wake", "bubble", "spray", "mist", "waterfall", "surf", "droplet" }
local WATER_SURFACE_KEYWORDS = { "water", "sea", "ocean", "river", "lake", "pond", "pool", "wave" }

LowGfx.nameCache = {}
LowGfx.nameCacheN = 0
local function nameHasKeyword(name, list)
    local key = tostring(list) .. name
    local hit = LowGfx.nameCache[key]
    if hit ~= nil then return hit end
    local spaced = string.lower((string.gsub(string.gsub(name, "(%l)(%u)", "%1 %2"), "[^%a]+", " ")))
    local joined = string.gsub(spaced, " ", "")
    hit = false
    for _, kw in ipairs(list) do
        if joined == kw or joined == kw .. "s" then hit = true; break end
        for tok in string.gmatch(spaced, "%a+") do
            if tok == kw or tok == kw .. "s" then hit = true; break end
        end
        if hit then break end
    end
    if LowGfx.nameCacheN > 4000 then LowGfx.nameCache, LowGfx.nameCacheN = {}, 0 end
    LowGfx.nameCache[key] = hit
    LowGfx.nameCacheN = LowGfx.nameCacheN + 1
    return hit
end

LowGfx.TransCacheV = setmetatable({}, { __mode = "k" })
LowGfx.TransCacheT = setmetatable({}, { __mode = "k" })
LowGfx.FRUIT_TRANS_NAMES = {
    "dragon", "kitsune", "leopard", "yeti", "mammoth", "trex", "t-rex",
    "buddha", "venom", "gas", "phoenix", "control", "wolf", "transformed", "transformation", "beast",
}
function LowGfx.isTransformedChar(char)
    if not char or not char.Parent then return false end
    local now = os.clock()
    local t = LowGfx.TransCacheT[char]
    if t and now - t < 1.5 then
        return LowGfx.TransCacheV[char]
    end
    local res = false
    local attr = char.GetAttribute and char:GetAttribute("Transformed")
    if attr then
        res = true
    else
        local children = char:GetChildren()
        for i = 1, #children do
            local ch = children[i]
            local ln = string.lower(ch.Name)
            for j = 1, #LowGfx.FRUIT_TRANS_NAMES do
                if string.find(ln, LowGfx.FRUIT_TRANS_NAMES[j], 1, true) then
                    res = true
                    break
                end
            end
            if res then break end
            if (ch.Name == "Head" or ch.Name == "Torso" or ch.Name == "UpperTorso") and ch:IsA("BasePart") and ch.Transparency >= 0.99 then
                for k = 1, #children do
                    local c2 = children[k]
                    if c2:IsA("MeshPart") and math.max(c2.Size.X, c2.Size.Y, c2.Size.Z) > 6 then
                        res = true
                        break
                    end
                end
                if res then break end
            end
        end
    end
    LowGfx.TransCacheV[char] = res
    LowGfx.TransCacheT[char] = now
    return res
end

local function skipObject(inst)
    if not CONFIG.LOW.INCLUDE_SELF then
        local c = cachedChar or LocalPlayer.Character
        if c and inst:IsDescendantOf(c) then return true end
    end
    if not CONFIG.LOW.INCLUDE_PLAYERS then
        local m = charModel(inst)
        if m and Players:GetPlayerFromCharacter(m) then return true end
    end
    return false
end

local function fadeSeq(seq, k)
    local pts = {}
    for _, kp in ipairs(seq.Keypoints) do
        pts[#pts + 1] = NumberSequenceKeypoint.new(kp.Time, 1 - (1 - kp.Value) * k)
    end
    return NumberSequence.new(pts)
end

LowGfx.FX_INVISIBLE = NumberSequence.new(1)

local function hideEffect(inst)
    local cls = inst.ClassName
    if cls == "ParticleEmitter" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
        setProp(inst, "Rate", 0)
        setProp(inst, "Transparency", LowGfx.FX_INVISIBLE)
    elseif cls == "Beam" or cls == "Trail" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
        setProp(inst, "Transparency", LowGfx.FX_INVISIBLE)
    elseif cls == "Smoke" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
        setProp(inst, "Opacity", 0)
    elseif cls == "Fire" or cls == "Sparkles" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
    elseif cls == "Highlight" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
        setProp(inst, "FillTransparency", 1)
        setProp(inst, "OutlineTransparency", 1)
    elseif cls == "Explosion" then
        if inst.Visible then setProp(inst, "Visible", false) end
    else
        if inst.Enabled then setProp(inst, "Enabled", false) end
        if inst.Brightness ~= 0 then setProp(inst, "Brightness", 0) end
    end
end

LowGfx.SPARK_MAX_SIZE = 1.2

function LowGfx.maxSeq(seq)
    local m = 0
    for _, kp in ipairs(seq.Keypoints) do
        if kp.Value > m then m = kp.Value end
    end
    return m
end

function LowGfx.softenEffect(inst)
    local cls = inst.ClassName
    if cls == "ParticleEmitter" then
        setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.25))
        setProp(inst, "Rate", inst.Rate * 0.22)
        if inst.Brightness > 0.45 then setProp(inst, "Brightness", 0.45) end
    elseif cls == "Beam" or cls == "Trail" then
        setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.30))
        if inst.Brightness > 0.45 then setProp(inst, "Brightness", 0.45) end
    elseif cls == "Smoke" then
        setProp(inst, "Opacity", inst.Opacity * 0.20)
    elseif cls == "Fire" then
        setProp(inst, "Size", math.max(1.2, inst.Size * 0.35))
    else
        hideEffect(inst)
    end
end

function LowGfx.treatEffect(inst)
    if State.plasticSkills and not isSpecialBossObject(inst) then
        local cls = inst.ClassName
        if cls == "ParticleEmitter" then
            setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.25))
            setProp(inst, "Rate", math.min(inst.Rate * 0.3, 12))
            if inst.Brightness > 0.8 then setProp(inst, "Brightness", 0.8) end
        elseif cls == "Beam" or cls == "Trail" then
            setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.45))
            if inst.Brightness > 1 then setProp(inst, "Brightness", 1) end
        elseif cls == "Smoke" then
            setProp(inst, "Opacity", inst.Opacity * 0.2)
        elseif cls == "Fire" then
            setProp(inst, "Size", math.max(1.2, inst.Size * 0.35))
        else
            hideEffect(inst)
        end
    elseif State.mode == "Combat" and not isSpecialBossObject(inst) then
        LowGfx.softenEffect(inst)
    else
        LowGfx.sc = (State.mode == "Scenery")
        pcall(hideEffect, inst)
        LowGfx.sc = false
    end
end

local function effectPosition(inst)
    local par = inst.Parent
    if par then
        if par:IsA("BasePart") then return par.Position end
        if par:IsA("Attachment") then return par.WorldPosition end
    end
    if inst:IsA("Beam") or inst:IsA("Trail") then
        local a = inst.Attachment0
        if a then return a.WorldPosition end
    end
    return nil
end

local function nearPlayer(inst)
    local now = os.clock()
    if now - (LowGfx.cachedRootClock or 0) >= 0.08 then
        LowGfx.cachedRootClock = now
        local char = LocalPlayer.Character
        local root = char and char:FindFirstChild("HumanoidRootPart")
        LowGfx.cachedRootPos = root and root.Position or nil
    end
    if not LowGfx.cachedRootPos then return true end
    local pos = effectPosition(inst)
    if not pos then return false end
    return (pos - LowGfx.cachedRootPos).Magnitude <= CONFIG.LOW.FAINT_RADIUS
end

LowGfx.PlasticLocks = setmetatable({}, { __mode = "k" })
LowGfx.plasticConns = LowGfx.plasticConns or {}
function LowGfx.clearPlasticLocks()
    for _, entry in ipairs(LowGfx.plasticConns) do
        local c = (type(entry) == "table") and entry.conn or entry
        if c then pcall(function() c:Disconnect() end) end
    end
    LowGfx.plasticConns = {}
    LowGfx.PlasticLocks = setmetatable({}, { __mode = "k" })
end
function LowGfx.lockPlastic(inst)
    if LowGfx.PlasticLocks[inst] then return end
    local cm = charModel(inst)
    local isTrans = cm and LowGfx.isTransformedChar(cm)
    if cm and not State.plasticSkills and not isTrans then return end
    if #LowGfx.plasticConns >= 250 and not isTrans then return end
    LowGfx.PlasticLocks[inst] = true
    local okSig, sig = pcall(inst.GetPropertyChangedSignal, inst, "Material")
    if okSig and sig then
        local c
        c = sig:Connect(function()
            if not alive or not LowGfx.active or not inst.Parent then
                if c then pcall(function() c:Disconnect() end) end
                return
            end
            local m = charModel(inst)
            if (State.plasticSkills or not m or LowGfx.isTransformedChar(m)) and inst.Material ~= Enum.Material.SmoothPlastic then
                setProp(inst, "Material", Enum.Material.SmoothPlastic)
                if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
            end
        end)
        LowGfx.plasticConns[#LowGfx.plasticConns + 1] = { conn = c, inst = inst }
    end
end

LowGfx.GLOW_MATERIALS = { [Enum.Material.Neon] = true, [Enum.Material.ForceField] = true, [Enum.Material.Glass] = true }

LowGfx.NeonKept = setmetatable({}, { __mode = "k" })

function LowGfx.plasticize(inst, mat, sc)
    local wasGlow = LowGfx.GLOW_MATERIALS[inst.Material]
    if wasGlow and not State.plasticSkills and not charModel(inst) then
        local sz = inst.Size
        if math.max(sz.X, sz.Y, sz.Z) > CONFIG.LOW.NEON_PLASTIC_MAX then
            LowGfx.NeonKept[inst] = true
            return
        end
    end
    if inst.Material ~= mat then setProp(inst, "Material", mat, sc) end
    if wasGlow or State.plasticSkills then
        if wasGlow then
            local h, sat, v = inst.Color:ToHSV()
            if v > 0.12 and v < 0.999 then
                setProp(inst, "Color", Color3.fromHSV(h, sat, 1))
            end
        end
        if not inst.CanCollide then
            LowGfx.lockPlastic(inst)
        end
    end
end

function LowGfx.isFxPart(p)
    return p ~= nil and p:IsA("BasePart") and not p.CanCollide and not charModel(p)
end

local SAFE_SKIP_CLASSES = {
    Script = true, LocalScript = true, ModuleScript = true,
    RemoteEvent = true, RemoteFunction = true, BindableEvent = true, BindableFunction = true,
    Humanoid = true, Animator = true, Sound = true,
    Attachment = true, Weld = true, WeldConstraint = true, Motor6D = true, Snap = true,
    Glue = true, ManualWeld = true, BodyVelocity = true, BodyPosition = true, BodyGyro = true,
    BodyForce = true, BodyThrust = true, LinearVelocity = true, AngularVelocity = true,
    AlignPosition = true, AlignOrientation = true, VectorForce = true, Torque = true,
    BoolValue = true, IntValue = true, NumberValue = true, StringValue = true,
    ObjectValue = true, CFrameValue = true, Vector3Value = true, Color3Value = true,
    BrickColorValue = true, RayValue = true, Configuration = true, PackageLink = true,
    ProximityPrompt = true, ClickDetector = true, TouchTransmitter = true,
}

local function reduce(inst)
    if not LowGfx.active or Done[inst] or Counted[inst] or SAFE_SKIP_CLASSES[inst.ClassName] or isShaderObject(inst) then return end
    local cls = inst.ClassName

    if EFFECT[cls] then
        if Done[inst] then return end
        Done[inst] = true
        LowGfx.treatEffect(inst)
        State.stripped = State.stripped + 1
        return
    end
    local rule = STRIP[cls]
    if rule then
        if (cls == "Decal" or cls == "Texture") and LowGfx.isFxPart(inst.Parent) then
            Done[inst] = true
            return
        end
        if skipObject(inst) then return end
        if not Done[inst] then
            Done[inst] = true
            State.stripped = State.stripped + 1
        end
        setProp(inst, rule[1], rule[2])
        return
    end
    if inst:IsA("BasePart") and not inst:IsA("Terrain") then
        if skipObject(inst) then return end
        local isBoss = isSpecialBossObject(inst)
        local isCharPart = charModel(inst) ~= nil
        local isWaterFx = (not isCharPart) and (not inst.CanCollide) and nameHasKeyword(inst.Name, WATER_FX_KEYWORDS)
        local isWaterSurf = nameHasKeyword(inst.Name, WATER_SURFACE_KEYWORDS)
        if isWaterFx then
            if inst.Transparency < 1 then setProp(inst, "Transparency", 1) end
            if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
            if inst.CastShadow then setProp(inst, "CastShadow", false) end
        elseif isWaterSurf then
            if inst.Material ~= Enum.Material.SmoothPlastic then setProp(inst, "Material", Enum.Material.SmoothPlastic) end
            if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
            if inst.CastShadow then setProp(inst, "CastShadow", false) end
            if inst:IsA("MeshPart") and inst.TextureID ~= "" then setProp(inst, "TextureID", "") end
        elseif isBoss and State.mode ~= "Scenery" then
            if inst.Material ~= Enum.Material.Plastic then setProp(inst, "Material", Enum.Material.Plastic) end
            if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
            if inst.CastShadow then setProp(inst, "CastShadow", false) end
        else
            LowGfx.plasticize(inst, Enum.Material.SmoothPlastic, isBoss)
            if State.mode == "Scenery" then
                pcall(function()
                    if inst.MaterialVariant ~= "" then setProp(inst, "MaterialVariant", "", true) end
                end)
            end
            if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
            if inst.CastShadow then setProp(inst, "CastShadow", false) end
            if inst:IsA("MeshPart") then
                if inst.TextureID ~= "" then
                    setProp(inst, "TextureID", "")
                end
                if State.mode == "Scenery" then
                    pcall(function()
                        if inst.RenderFidelity ~= Enum.RenderFidelity.Performance then
                            setProp(inst, "RenderFidelity", Enum.RenderFidelity.Performance, true)
                        end
                    end)
                end
            end

        end
        if not Counted[inst] then
            Counted[inst] = true
            State.parts = State.parts + 1
        end
    elseif inst:IsA("DataModelMesh") then
        if not skipObject(inst) then
            pcall(function()
                if inst:IsA("FileMesh") and inst.TextureId ~= "" then
                    setProp(inst, "TextureId", "")
                end
            end)
        end
    elseif State.mode == "Scenery" then
        if inst:IsA("Model") then
            pcall(function()
                if inst.LevelOfDetail ~= Enum.ModelLevelOfDetail.StreamingMesh then
                    setProp(inst, "LevelOfDetail", Enum.ModelLevelOfDetail.StreamingMesh, true)
                end
            end)
        end
    end
end

local function push(inst)
    LowGfx.tail = LowGfx.tail + 1
    LowGfx.queue[LowGfx.tail] = inst
end

local function clearQueue()
    LowGfx.queue, LowGfx.head, LowGfx.tail = {}, 1, 0
    LowGfx.fastQueue, LowGfx.fastHead, LowGfx.fastTail = {}, 1, 0
    LowGfx.scanStack, LowGfx.scanHead, LowGfx.scanTail = {}, 1, 0
    LowGfx.sweeping = false
    State.pending = 0
end

local function pushScan(inst)
    LowGfx.scanTail = LowGfx.scanTail + 1
    LowGfx.scanStack[LowGfx.scanTail] = inst
end

local function sweep()
    clearQueue()
    LowGfx.sweeping = true
    for _, ch in ipairs(workspace:GetChildren()) do
        push(ch)
        pushScan(ch)
    end
    local cam = workspace.CurrentCamera
    if cam then
        for _, ch in ipairs(cam:GetChildren()) do
            push(ch)
            pushScan(ch)
        end
    end
    for _, ch in ipairs(Lighting:GetChildren()) do
        pcall(muteLightingChild, ch)
    end
    State.pending = LowGfx.tail - LowGfx.head + 1
end

function LowGfx.stepRetreat(deadline, limit)
    local R = LowGfx.retreat
    if not R then return end
    local arr = LowGfx.ScArr
    local n = 0
    while R.i <= R.n and n < limit do
        if os.clock() >= deadline then break end
        local obj = arr[R.i]
        arr[R.i] = nil
        R.i = R.i + 1
        n = n + 1
        if obj then
            LowGfx.ScSeen[obj] = nil
            local props = Mods[obj]
            if props then
                for name, rec in pairs(props) do
                    if rec.sc then
                        writeProp(obj, name, rec.orig, rec.hidden)
                        props[name] = nil
                    end
                end
            end
            if obj.Parent then
                if Done[obj] then
                    Done[obj] = nil
                    State.stripped = math.max(0, State.stripped - 1)
                end
                if Counted[obj] then
                    Counted[obj] = nil
                    State.parts = math.max(0, State.parts - 1)
                end
                pcall(reduce, obj)
            end
        end
    end
    if R.i > R.n then
        LowGfx.retreat = nil
        LowGfx.ScArr, LowGfx.ScN = setmetatable({}, { __mode = "v" }), 0
        LowGfx.ScSeen = setmetatable({}, { __mode = "k" })
    end
end

function LowGfx.switchMode(newMode)
    if newMode ~= "Combat" and newMode ~= "Scenery" then return end
    if newMode == State.mode then return end
    State.mode = newMode
    for _, m in ipairs({ "Combat", "Scenery" }) do
        State.modeSettings[m] = { lowGfx = State.lowGfx and true or false, graySky = State.graySky and true or false }
    end
    if not (LowGfx.active and State.enabled) then return end
    LowGfx.settleUntil = math.max(LowGfx.settleUntil or 0, os.clock() + 3)
    if newMode == "Combat" then
        if LowGfx.ScN > 0 then
            LowGfx.retreat = { i = 1, n = LowGfx.ScN }
        end
    else
        LowGfx.retreat = nil
        Done = setmetatable({}, { __mode = "k" })
        Counted = setmetatable({}, { __mode = "k" })
        State.stripped, State.faint, State.parts = 0, 0, 0
        sweep()
    end
end

local function stepSweep(deadline, sweepBudget)
    if not LowGfx.sweeping then return end
    local st = LowGfx.scanStack
    local lim = sweepBudget or CONFIG.LOW.SWEEP_BUDGET
    local n = 0
    while n < lim and LowGfx.scanHead <= LowGfx.scanTail do
        if os.clock() >= deadline then break end
        local parentInst = st[LowGfx.scanHead]
        st[LowGfx.scanHead] = nil
        LowGfx.scanHead = LowGfx.scanHead + 1
        n = n + 1
        if parentInst and parentInst.Parent and not isShaderObject(parentInst) then
            local children = parentInst:GetChildren()
            for i = 1, #children do
                local ch = children[i]
                if not Done[ch] and not Counted[ch] then
                    push(ch)
                end
                local cls = ch.ClassName
                if cls ~= "Terrain" and not SAFE_SKIP_CLASSES[cls] and not EFFECT[cls] and not STRIP[cls] and ch:FindFirstChildWhichIsA("Instance") ~= nil then
                    pushScan(ch)
                end
            end
        end
    end
    if LowGfx.scanHead > LowGfx.scanTail then
        LowGfx.scanStack, LowGfx.scanHead, LowGfx.scanTail = {}, 1, 0
        LowGfx.sweeping = false
    end
end

local function processQueue()
    local fHead, fTail = LowGfx.fastHead or 1, LowGfx.fastTail or 0
    if not LowGfx.sweeping and LowGfx.head > LowGfx.tail and fHead > fTail and not LowGfx.retreat then
        State.pending = 0
        return
    end
    if os.clock() < (LowGfx.pauseUntil or 0) then return end
    cachedChar = LocalPlayer.Character
    do
        local now = os.clock()
        if now - (LowGfx.cachedRootClock or 0) >= 0.08 then
            LowGfx.cachedRootClock = now
            local root = cachedChar and cachedChar:FindFirstChild("HumanoidRootPart")
            LowGfx.cachedRootPos = root and root.Position or nil
        end
    end
    local curFps = State.fps or 0
    local budgetTime = CONFIG.LOW.FRAME_TIME_BUDGET
    local itemBudget = CONFIG.LOW.BUDGET
    local sweepBudget = CONFIG.LOW.SWEEP_BUDGET
    if curFps > 0 and curFps < 45 then
        budgetTime = CONFIG.LOW.LOW_FPS_BUDGET
        itemBudget = 16
        sweepBudget = 20
    elseif curFps >= 110 then
        budgetTime = 0.0005
        itemBudget = 24
        sweepBudget = 18
    elseif curFps >= 55 then
        budgetTime = 0.0009
        itemBudget = 36
        sweepBudget = 30
    end
    if os.clock() < (LowGfx.settleUntil or 0) then
        budgetTime = budgetTime * 0.5
        itemBudget = math.max(6, math.floor(itemBudget * 0.5))
        sweepBudget = math.max(6, math.floor(sweepBudget * 0.5))
    end
    local deadline = os.clock() + budgetTime
    if LowGfx.retreat then LowGfx.stepRetreat(deadline, itemBudget) end
    if LowGfx.sweeping then stepSweep(deadline, sweepBudget) end
    local fq, n = LowGfx.fastQueue, 0
    if fq then
        while n < itemBudget and LowGfx.fastHead <= LowGfx.fastTail do
            if os.clock() >= deadline then break end
            local inst = fq[LowGfx.fastHead]
            fq[LowGfx.fastHead] = nil
            LowGfx.fastHead = LowGfx.fastHead + 1
            n = n + 1
            if inst and inst.Parent then pcall(reduce, inst) end
        end
        if LowGfx.fastHead > LowGfx.fastTail then
            LowGfx.fastHead, LowGfx.fastTail = 1, 0
        end
    end
    local q = LowGfx.queue
    while n < itemBudget and LowGfx.head <= LowGfx.tail do
        if os.clock() >= deadline then break end
        local inst = q[LowGfx.head]
        q[LowGfx.head] = nil
        LowGfx.head = LowGfx.head + 1
        n = n + 1
        if inst and inst.Parent then pcall(reduce, inst) end
    end
    if LowGfx.head > LowGfx.tail then
        LowGfx.head, LowGfx.tail = 1, 0
    end
    local remScan = LowGfx.sweeping and math.max(0, LowGfx.scanTail - LowGfx.scanHead + 1) or 0
    local remFast = math.max(0, (LowGfx.fastTail or 0) - (LowGfx.fastHead or 1) + 1)
    State.pending = math.max(0, (LowGfx.tail - LowGfx.head + 1) + remFast + remScan)
end

local addedBurstFrame = 0
local addedBurstCount = 0

local function onAdded(inst)
    if not LowGfx.active or SAFE_SKIP_CLASSES[inst.ClassName] or isShaderObject(inst) then return end
    if (Done[inst] or Counted[inst]) and not (inst:IsA("Model") and inst:FindFirstChildOfClass("Humanoid") ~= nil) then return end
    local nowClock = os.clock()
    if nowClock - addedBurstFrame > 0.016 then
        addedBurstFrame = nowClock
        addedBurstCount = 0
    end
    addedBurstCount = addedBurstCount + 1
    local cls = inst.ClassName
    if cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" or cls == "Highlight" or cls == "Sparkles" then
        Done[inst] = true
        if inst.Enabled then setProp(inst, "Enabled", false) end
        if cls == "Highlight" then
            setProp(inst, "FillTransparency", 1)
            setProp(inst, "OutlineTransparency", 1)
        elseif cls ~= "Sparkles" and inst.Brightness ~= 0 then
            setProp(inst, "Brightness", 0)
        end
        State.stripped = State.stripped + 1
    elseif cls == "Explosion" then
        Done[inst] = true
        if inst.Visible then setProp(inst, "Visible", false) end
        State.stripped = State.stripped + 1
    elseif EFFECT[cls] then
        Done[inst] = true
        LowGfx.treatEffect(inst)
        State.stripped = State.stripped + 1
    elseif STRIP[cls] then
        if (cls == "Decal" or cls == "Texture") and not State.plasticSkills and LowGfx.isFxPart(inst.Parent) then
            Done[inst] = true
        elseif not skipObject(inst) then
            Done[inst] = true
            State.stripped = State.stripped + 1
            setProp(inst, STRIP[cls][1], STRIP[cls][2])
        end
    elseif inst:IsA("DataModelMesh") then
        if not skipObject(inst) then
            if inst:IsA("FileMesh") and inst.TextureId ~= "" then
                setProp(inst, "TextureId", "")
            end
            if State.mode == "Combat" or State.plasticSkills then
                local okV, vc = pcall(LowGfx.rawGet, inst, "VertexColor")
                if okV and typeof(vc) == "Vector3" and (vc.X > 1 or vc.Y > 1 or vc.Z > 1) then
                    setProp(inst, "VertexColor", Vector3.new(math.min(vc.X, 1), math.min(vc.Y, 1), math.min(vc.Z, 1)))
                end
            end
        end
    elseif addedBurstCount > 40 and inst:IsA("BasePart") and inst.CanCollide and not inst:IsA("Terrain") then
        LowGfx.fastTail = (LowGfx.fastTail or 0) + 1
        LowGfx.fastQueue[LowGfx.fastTail] = inst
    elseif inst:IsA("BasePart") and not inst:IsA("Terrain") and (State.mode == "Combat" or State.plasticSkills or inst.Material == Enum.Material.Neon or charModel(inst) ~= nil) then
        local selfSkill = (State.plasticSkills or inst.Material == Enum.Material.Neon) and (not inst:FindFirstAncestorOfClass("Accessory")) and (not inst.CanCollide)
        if selfSkill or not skipObject(inst) then
            local mat = isSpecialBossObject(inst) and Enum.Material.Plastic or Enum.Material.SmoothPlastic
            LowGfx.plasticize(inst, mat)
            if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
            if inst.CastShadow then setProp(inst, "CastShadow", false) end
            if inst:IsA("MeshPart") and inst.TextureID ~= "" then
                setProp(inst, "TextureID", "")
            end
            Counted[inst] = true
            State.parts = State.parts + 1
        end
    elseif inst:IsA("Model") then
        if not skipObject(inst) then
            if inst:FindFirstChildOfClass("Humanoid") ~= nil then
                local desc = inst:GetDescendants()
                for i = 1, #desc do
                    local d = desc[i]
                    if not Done[d] and not Counted[d] then
                        LowGfx.fastTail = (LowGfx.fastTail or 0) + 1
                        LowGfx.fastQueue[LowGfx.fastTail] = d
                    end
                end
            elseif State.mode == "Scenery" then
                push(inst)
            end
        end
    elseif State.mode == "Combat" then
        LowGfx.fastTail = (LowGfx.fastTail or 0) + 1
        LowGfx.fastQueue[LowGfx.fastTail] = inst
    else
        push(inst)
    end
end

local function startClean(ram)
    local key = State.level
    Clean.active = true
    Clean.level = key
    Clean.base = ram
    Clean.gain = 0
    Clean.before = State.freed[key]
    Clean.start = tick()
    State.counts[key] = State.counts[key] + 1
    State.lastClean[key] = os.date("%H:%M:%S")
    pcall(pruneMods)
    if type(collectgarbage) == "function" then
        pcall(collectgarbage, "step", 250)
    end
    if not LowGfx.sweeping and LowGfx.head > LowGfx.tail and not (DeepScan and DeepScan.done) then
        sweep()
    end
end

local function updateClean(ram)
    if not Clean.active then return end
    Clean.gain = math.max(Clean.gain, Clean.base - ram)
    State.freed[Clean.level] = Clean.before + Clean.gain
    local elapsed = tick() - Clean.start
    if (elapsed >= CONFIG.CLEAN.WINDOW and State.pending == 0) or elapsed >= CONFIG.CLEAN.MAX_WINDOW then
        Clean.active = false
        Clean.nextAllowed = tick() + CONFIG.CLEAN.COOLDOWN
    end
end

function LowGfx.queueCharDescendants(char)
    if not char or skipObject(char) then return end
    local desc = char:GetDescendants()
    if type(desc) == "table" then
        for i = 1, #desc do
            local d = desc[i]
            if not Done[d] and not Counted[d] then
                LowGfx.fastTail = (LowGfx.fastTail or 0) + 1
                LowGfx.fastQueue[LowGfx.fastTail] = d
            end
        end
    end
end

function LowGfx.queueAllCharsFast()
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl.Character then LowGfx.queueCharDescendants(pl.Character) end
    end
    for _, folderName in ipairs({ "NPCs", "Enemies", "Characters" }) do
        local f = workspace:FindFirstChild(folderName)
        if f then
            for _, ch in ipairs(f:GetChildren()) do
                if ch:IsA("Model") then LowGfx.queueCharDescendants(ch) end
            end
        end
    end
    for _, ch in ipairs(workspace:GetChildren()) do
        if ch:IsA("Model") and ch:FindFirstChildOfClass("Humanoid") then
            LowGfx.queueCharDescendants(ch)
        end
    end
end

local function startLow()
    if LowGfx.active then return end
    LowGfx.retreat = nil
    LowGfx.active = true
    LowGfx.settleUntil = os.clock() + 2
    pcall(LowGfx.queueAllCharsFast)
    task.defer(function()
        if not alive or not LowGfx.active then return end
        pcall(applyLowEnv)
        if DeepScan and DeepScan.savedCache and #DeepScan.savedCache.targets > 0 and applyDeepScanResults then
            pcall(applyDeepScanResults)
        elseif DeepScan and #DeepScan.targets > 0 and applyDeepScanResults then
            pcall(applyDeepScanResults)
        else
            sweep()
        end
    end)
end

local function stopLow(immediate)
    LowGfx.active = false
    LowGfx.retreat = nil
    LowGfx.ScArr, LowGfx.ScN = setmetatable({}, { __mode = "v" }), 0
    LowGfx.ScSeen = setmetatable({}, { __mode = "k" })
    clearQueue()
    if LowGfx.clearPlasticLocks then pcall(LowGfx.clearPlasticLocks) end
    restoreAllMods(immediate)
    pcall(restoreRobloxGfxLevel)
    State.gfxLevel = "AUTO"
    State.stripped, State.faint, State.parts = 0, 0, 0
end

local function setLowGfx(on)
    State.lowGfx = on and true or false
    if State.modeSettings then
        for _, m in ipairs({ "Combat", "Scenery" }) do
            if State.modeSettings[m] then State.modeSettings[m].lowGfx = State.lowGfx end
        end
    end
    if State.lowGfx and State.enabled then
        startLow()
    else
        Clean.active = false
        stopLow(false)
    end
    if refreshUI then pcall(refreshUI) end
end

local function applyEnabled(on)
    State.enabled = on and true or false
    if State.enabled then
        applyFps()
        if State.lowGfx then startLow() end
    else
        applyFps()
        setRender3D(true)
        State.overSince = nil
        Clean.active = false
        stopLow(false)
    end
end

local gui

local function destroy()
    if not alive then return end
    alive = false
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    table.clear(connections)
    Clean.active = false
    pcall(stopLow, true)
    pcall(setGraySky, false)
    setRender3D(true)
    setFpsCap(ENV.BF_OrigFps)
    pcall(restoreRobloxGfxLevel)
    if gui then pcall(function() gui:Destroy() end) end
    ENV.BF_Monitor = nil
end

local function onExit()
    destroy()
end

ENV.BF_Monitor = { Destroy = destroy, State = State }

track(workspace.DescendantAdded:Connect(function(inst)
    if LowGfx.active then pcall(onAdded, inst) end
end))

track(Lighting.ChildAdded:Connect(function(e)
    if LowGfx.active then
        task.defer(function()
            if LowGfx.active then pcall(muteLightingChild, e) end
        end)
    end
    if State.graySky and (e:IsA("Sky") or e:IsA("Atmosphere")) then
        task.defer(function()
            if not State.graySky then return end
            if e:IsA("Sky") then pcall(applyGrayToSkyObj, e)
            elseif e:IsA("Atmosphere") then pcall(applyGrayToAtmosphere, e) end
        end)
    end
end))

if workspace.CurrentCamera then
    track(workspace.CurrentCamera.ChildAdded:Connect(function(e)
        if LowGfx.active and e:IsA("PostEffect") then
            task.defer(function()
                if LowGfx.active then pcall(muteLightingChild, e) end
            end)
        end
    end))
end

track(Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
    if alive and State.graySky then
        pcall(applyGrayLightingFloor)
    end
end))

do
    local frames, last = 0, tick()
    track(RunService.Heartbeat:Connect(function(dt)
        frames = frames + 1
        if dt and dt > 0 then
            local ema = LowGfx.dtEma
            LowGfx.dtEma = ema and (ema * 0.92 + dt * 0.08) or dt
            if ema and dt > 0.045 and dt > ema * 1.8 then
                LowGfx.pauseUntil = os.clock() + 0.12
            end
        end
        local now = tick()
        if now - last >= CONFIG.FPS_SAMPLE then
            local rawFps = frames / (now - last)
            State.fps = (State.fps <= 0) and rawFps or (State.fps * 0.7 + rawFps * 0.3)
            frames, last = 0, now
        end
        if LowGfx.active then processQueue() elseif LowGfx.restoring then processRestoreQueue() end
    end))
end

local saveSettings
local teleportQueued = false

local function getQueueOnTeleport()
    if type(queue_on_teleport) == "function" then return queue_on_teleport end
    if type(queueonteleport) == "function" then return queueonteleport end
    if syn and type(syn.queue_on_teleport) == "function" then return syn.queue_on_teleport end
    if fluxus and type(fluxus.queue_on_teleport) == "function" then return fluxus.queue_on_teleport end
    return nil
end

local function queueAutoLoad()
    if not State.autoLoad or teleportQueued then return end
    local qot = getQueueOnTeleport()
    if not qot then return end
    local baseCode = nil
    if type(ENV.BF_Monitor_AutoLoadCode) == "string" and #ENV.BF_Monitor_AutoLoadCode > 0 then
        baseCode = ENV.BF_Monitor_AutoLoadCode
    elseif type(isfile) == "function" and type(readfile) == "function" then
        for _, path in ipairs({ CONFIG.SCRIPT_FILE, "scripts/" .. CONFIG.SCRIPT_FILE, "Kato/" .. CONFIG.SCRIPT_FILE }) do
            local okEx, ex = pcall(isfile, path)
            if okEx and ex then
                baseCode = ('loadstring(readfile(%q))()'):format(path)
                break
            end
        end
    end
    if not baseCode and type(CONFIG.RAW_URL) == "string" and #CONFIG.RAW_URL > 0 then
        baseCode = ('loadstring(game:HttpGet(%q))()'):format(CONFIG.RAW_URL)
    end
    if baseCode then
        ENV.BF_Monitor_AutoLoadCode = baseCode
        local payload = ('local E=(getgenv and getgenv())or shared;E.BF_Monitor_AutoLoadCode=%q;task.spawn(function()if not game:IsLoaded()then game.Loaded:Wait()end;if type(isfile)=="function" and type(readfile)=="function" then local ok,ex=pcall(isfile,%q);if ok and ex then local okR,raw=pcall(readfile,%q);if okR and type(raw)=="string" and raw:find(%q,1,true) then return end end end;local f=loadstring(E.BF_Monitor_AutoLoadCode);if f then pcall(f)end end)'):format(baseCode, CONFIG.SAVE_FILE, CONFIG.SAVE_FILE, '"autoLoad":false')
        teleportQueued = true
        pcall(qot, payload)
    end
end

pcall(function()
    track(LocalPlayer.OnTeleport:Connect(function(state)
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
            if State.autoLoad then
                if saveSettings then pcall(saveSettings) end
                queueAutoLoad()
            end
        elseif state == Enum.TeleportState.Failed then
            teleportQueued = false
        end
    end))
end)

pcall(function()
    track(game.Close:Connect(onExit))
end)
if CONFIG.AUTO_STOP then
    pcall(function()
        if type(game.BindToClose) == "function" then
            game:BindToClose(onExit)
        end
    end)
end

pcall(function()
    local VirtualUser = game:GetService("VirtualUser")
    track(LocalPlayer.Idled:Connect(function()
        if not alive or not CONFIG.ANTI_AFK then return end
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end))
end)

if CONFIG.AUTO_STOP then
    pcall(function()
        track(Players.PlayerRemoving:Connect(function(p)
            if p == LocalPlayer then onExit() end
        end))
    end)
    pcall(function()
        track(LocalPlayer.AncestryChanged:Connect(function(_, parent)
            if not parent then onExit() end
        end))
    end)
    pcall(function()
        track(GuiService.ErrorMessageChanged:Connect(function(msg)
            if tostring(msg) ~= "" then onExit() end
        end))
    end)
    pcall(function()
        track(game:GetService("NetworkClient").ChildRemoved:Connect(onExit))
    end)
    task.spawn(function()
        pcall(function()
            local overlay = CoreGui:WaitForChild("RobloxPromptGui", 5):WaitForChild("promptOverlay", 5)
            if not alive then return end
            track(overlay.ChildAdded:Connect(function(child)
                if child.Name == "ErrorPrompt" then onExit() end
            end))
        end)
    end)
end

local C = {
    bg = Color3.fromRGB(18, 19, 26), bar = Color3.fromRGB(28, 30, 40),
    card = Color3.fromRGB(24, 26, 36), btn = Color3.fromRGB(44, 48, 64),
    on = Color3.fromRGB(34, 120, 76), off = Color3.fromRGB(150, 50, 56),
    sel = Color3.fromRGB(52, 96, 190), reset = Color3.fromRGB(184, 112, 26),
    save = Color3.fromRGB(42, 118, 152),
    text = Color3.fromRGB(230, 232, 240), dim = Color3.fromRGB(160, 165, 185),
}
local FONT = Enum.Font.SourceSansSemibold
local PANEL_W, PANEL_H = 590, 360
local SUB_W, SUB_H_COLLAPSED, SUB_H_EXPANDED = 264, 236, 502
local START_POS = UDim2.fromOffset(60, 40)
local SUB_START_POS = UDim2.fromOffset(666, 40)
local MINI_POS = UDim2.fromOffset(8, 64)

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

gui = Instance.new("ScreenGui")
gui.Name = "BFM_" .. HttpService:GenerateGUID(false):sub(1, 6)
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function mountGui()
    if not alive or not gui then return end
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
    local mounted = false
    if type(gethui) == "function" then
        mounted = pcall(function() gui.Parent = gethui() end) and gui.Parent ~= nil
    end
    if not mounted then
        mounted = pcall(function() gui.Parent = CoreGui end) and gui.Parent ~= nil
    end
    if not mounted then
        pcall(function() gui.Parent = LocalPlayer:WaitForChild("PlayerGui", 3) end)
    end
end
mountGui()
track(gui.AncestryChanged:Connect(function(_, parent)
    if alive and not parent then
        task.defer(mountGui)
    end
end))

local function isPointer(t)
    return t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1
end

local function place(target, x, y)
    local screen = gui.AbsoluteSize
    local s = target:FindFirstChildOfClass("UIScale")
    local k = s and s.Scale or 1
    if screen.X > 0 and screen.Y > 0 then
        x = math.clamp(x, 0, math.max(0, screen.X - target.Size.X.Offset * k))
        y = math.clamp(y, 0, math.max(0, screen.Y - target.Size.Y.Offset * k))
    end
    target.Position = UDim2.fromOffset(x, y)
end

local function makeDraggable(handle, target, onTap)
    local active, dragStart, startPos, moved = nil, nil, nil, false
    local function mine(i, mouseType)
        if i == active then return true end
        return active and active.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == mouseType
    end
    track(handle.InputBegan:Connect(function(i)
        if not isPointer(i.UserInputType) then return end
        active, dragStart, startPos, moved = i, i.Position, target.Position, false
    end))
    track(UserInputService.InputChanged:Connect(function(i)
        if not active then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        if i.UserInputType == Enum.UserInputType.Touch and i ~= active then return end
        local dx, dy = i.Position.X - dragStart.X, i.Position.Y - dragStart.Y
        if not moved and math.abs(dx) + math.abs(dy) < 10 then return end
        moved = true
        place(target, startPos.X.Offset + dx, startPos.Y.Offset + dy)
    end))
    track(UserInputService.InputEnded:Connect(function(i)
        if not active then return end
        if not (mine(i, Enum.UserInputType.MouseButton1) or (active.UserInputType == Enum.UserInputType.Touch and i.UserInputType == Enum.UserInputType.Touch)) then
            return
        end
        local wasMoved = moved
        active = nil
        moved = false
        if onTap and not wasMoved then pcall(onTap) end
    end))
end

local function onClick(b, _, fn)
    track(b.Activated:Connect(function()
        pcall(fn)
    end))
end

local main = new("Frame", {
    Name = "Main", Size = UDim2.fromOffset(PANEL_W, PANEL_H), Position = START_POS,
    BackgroundColor3 = C.bg, BorderSizePixel = 0, Active = true,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, main)
new("UIStroke", { Color = Color3.fromRGB(70, 74, 96), Thickness = 1 }, main)
local mainScale = new("UIScale", { Scale = 1 }, main)

local titleBar = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = C.bar, BorderSizePixel = 0,
    Font = FONT, TextSize = 17, TextColor3 = C.text, AutoButtonColor = false,
    Text = "  KATO MONITOR AFK  (kéo để di chuyển)", TextXAlignment = Enum.TextXAlignment.Left,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, titleBar)

local pinnedNotice = new("TextLabel", {
    Name = "PinnedNotice",
    Position = UDim2.fromOffset(8, 38),
    Size = UDim2.new(1, -16, 0, 26),
    BackgroundColor3 = Color3.fromRGB(28, 34, 52),
    BorderSizePixel = 0,
    Font = FONT,
    TextSize = 12,
    TextWrapped = true,
    TextColor3 = Color3.fromRGB(255, 224, 130),
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Center,
    Text = "Có hỗ trợ Fixlag mọi game trên Roblox (không áp dụng cho game có BOT hoặc AI có chức năng ANTI BYPASS CHEATING)",
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, pinnedNotice)

local function column(x, w)
    return new("ScrollingFrame", {
        Position = UDim2.fromOffset(x, 68), Size = UDim2.fromOffset(w, PANEL_H - 76),
        BackgroundTransparency = 1, BorderSizePixel = 0, Active = true,
        ScrollBarThickness = 6, ScrollBarImageColor3 = Color3.fromRGB(118, 132, 174),
        CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }, main)
end
local left = column(8, 298)
local right = column(314, PANEL_W - 322)

local function label(y, h, text, color)
    return new("TextLabel", {
        Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(284, h),
        BackgroundTransparency = 1, Font = FONT, TextSize = 15,
        RichText = true, TextColor3 = color or C.text, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, Text = text,
    }, left)
end

local info = new("TextLabel", {
    Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1, Font = FONT, TextSize = 14, RichText = true, TextWrapped = true,
    TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, Text = "",
}, right)

local function makeButton(text, x, y, w, h, fn)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = C.btn, BorderSizePixel = 0, Font = FONT, TextSize = 14,
        TextWrapped = true, TextColor3 = C.text, Text = text, AutoButtonColor = true,
    }, left)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
    onClick(b, left, fn)
    return b
end

local mini
local subFrame
local subScale
local subStroke
local subTitleBar
local subScroll
local subStatsCard
local subActionCard
local subInfo
local subResetBtn
local subSaveBtn
local subExpandBtn
local subExtraHolder
local refreshUI

local function applySubVisuals()
    if not subFrame then return end
    local expanded = State.subExpanded
    subFrame.BackgroundTransparency = expanded and 0.05 or 0.58
    subTitleBar.BackgroundTransparency = expanded and 0.05 or 0.50
    subStroke.Transparency = expanded and 0.12 or 0.45
    subScroll.ScrollBarImageTransparency = expanded and 0.10 or 0.52
    subStatsCard.BackgroundTransparency = expanded and 0.04 or 0.52
    subActionCard.BackgroundTransparency = expanded and 0.04 or 0.52
    subInfo.TextTransparency = expanded and 0 or 0.25
    subResetBtn.BackgroundTransparency = 0.06
    subResetBtn.TextTransparency = 0
    subSaveBtn.BackgroundTransparency = 0.06
    subSaveBtn.TextTransparency = 0
    subExpandBtn.BackgroundTransparency = 0.06
    subExpandBtn.TextTransparency = 0
end

local function applySubLayout()
    if not subFrame then return end
    subExtraHolder.Visible = State.subExpanded
    subExpandBtn.Text = State.subExpanded and "▲ Thu gọn điều khiển" or "▼ Mở rộng điều khiển"
    subFrame.Size = UDim2.fromOffset(SUB_W, State.subExpanded and SUB_H_EXPANDED or SUB_H_COLLAPSED)
    applySubVisuals()
    place(subFrame, subFrame.Position.X.Offset, subFrame.Position.Y.Offset)
end

local function setHidden(v)
    State.uiHidden = v and true or false
    if State.uiHidden and gfxDropdown then gfxDropdown.Visible = false end
    main.Visible = not State.uiHidden
    if not State.uiHidden then
        ENV.Kato_Z = (ENV.Kato_Z or 1000) + 1
        gui.DisplayOrder = ENV.Kato_Z
    end
    if refreshUI then pcall(refreshUI) end
end

local function setSubOpen(v)
    State.subOpen = v and true or false
    if subFrame then
        subFrame.Visible = State.subOpen
        if State.subOpen then
            applySubLayout()
        end
    end
    if refreshUI then pcall(refreshUI) end
end

local function actToggle() applyEnabled(not State.enabled) end
local function actRender() setRender3D(not State.render3d) end
local function actLow()
    LowGfx.userTouched = true
    setLowGfx(not State.lowGfx)
end
local function actAutoLoad()
    State.autoLoad = not State.autoLoad
    if saveSettings then pcall(saveSettings) end
    if State.autoLoad then
        pcall(queueAutoLoad)
    end
    if refreshUI then pcall(refreshUI) end
end
local function actGraySky()
    setGraySky(not State.graySky)
    if refreshUI then pcall(refreshUI) end
end

LowGfx.DEEP_SPEED = 2.0

local DeepScan = {
    scanning = false,
    done = false,
    elapsed = 0,
    duration = 15,
    total = 0,
    models = 0,
    fx = 0,
    tex = 0,
    token = 0,
    targets = {},
    savedCache = nil,
    n = 0,
}

local function saveDeepScanCache()
    DeepScan.savedCache = {
        total = DeepScan.total,
        models = DeepScan.models,
        fx = DeepScan.fx,
        tex = DeepScan.tex,
        targets = DeepScan.targets,
        n = DeepScan.n,
    }
end

local deepApplyToken = 0

local function applyDeepScanResults()
    if not (LowGfx.active and State.enabled) then return end
    local targets = (DeepScan.savedCache and DeepScan.savedCache.targets) or DeepScan.targets
    local n = (DeepScan.savedCache and DeepScan.savedCache.n) or DeepScan.n or #targets
    if n == 0 then return end
    deepApplyToken = deepApplyToken + 1
    local myApplyToken = deepApplyToken
    task.spawn(function()
        local i = 1
        local tStart = os.clock()
        local totalDur = 5.0
        while alive and LowGfx.active and State.enabled and myApplyToken == deepApplyToken and i <= n do
            local elapsed = os.clock() - tStart
            local targetIdx = math.min(n, math.max(i + 24, math.floor(n * math.min(1, (elapsed + 0.03) / totalDur))))
            local deadline = os.clock() + ((State.fps > 0 and State.fps < 22) and 0.0009 or 0.0025)
            while i <= targetIdx and os.clock() < deadline do
                local inst = targets[i]
                i = i + 1
                if inst and inst.Parent and not SAFE_SKIP_CLASSES[inst.ClassName] and not isShaderObject(inst) then
                    if inst.Parent == Lighting then
                        pcall(muteLightingChild, inst)
                    elseif not Done[inst] and not Counted[inst] then
                        reduce(inst)
                    end
                end
            end
            task.wait()
        end
        if alive and LowGfx.active and State.enabled and myApplyToken == deepApplyToken then
            pcall(applyLowEnv)
        end
    end)
end

local function startDeepScan()
    DeepScan.token = DeepScan.token + 1
    local myToken = DeepScan.token
    DeepScan.scanning = true
    DeepScan.done = false
    DeepScan.elapsed = 0
    DeepScan.total = 0
    DeepScan.models = 0
    DeepScan.fx = 0
    DeepScan.tex = 0
    DeepScan.targets = setmetatable({}, { __mode = "v" })
    DeepScan.n = 0
    LowGfx.userTouched = false
    if refreshUI then pcall(refreshUI) end

    task.spawn(function()
        local bfs = {}
        local head, tail = 1, 0
        local function getCh(o) return o:GetChildren() end
        local function pushChildren(root)
            if not root then return end
            local ok, ch = pcall(getCh, root)
            if ok and type(ch) == "table" then
                for i = 1, #ch do
                    tail = tail + 1
                    bfs[tail] = ch[i]
                end
            end
        end
        pushChildren(workspace)
        pushChildren(Lighting)
        pushChildren(workspace.CurrentCamera)

        local startT = tick()
        local lastUiT = 0

        while alive and DeepScan.scanning and DeepScan.token == myToken do
            local dt = tick() - startT
            DeepScan.elapsed = math.min(DeepScan.duration, dt)
            local dsScale = LowGfx.scale()
            local budgetDeadline = os.clock() + dsScale * ((State.fps > 0 and State.fps < 25) and 0.0007 or 0.0011)
            local processed = 0
            local maxBatch = math.floor(48 * LowGfx.DEEP_SPEED)

            maxBatch = math.max(4, math.floor(maxBatch * dsScale))
            if os.clock() < (LowGfx.pauseUntil or 0) then maxBatch = 0 end
            while head <= tail and processed < maxBatch do
                if os.clock() >= budgetDeadline then break end
                local inst = bfs[head]
                bfs[head] = nil
                head = head + 1
                processed = processed + 1
                if inst and inst.Parent and not SAFE_SKIP_CLASSES[inst.ClassName] and not isShaderObject(inst) then
                    DeepScan.total = DeepScan.total + 1
                    DeepScan.n = DeepScan.n + 1
                    DeepScan.targets[DeepScan.n] = inst
                    local cls = inst.ClassName
                    if cls == "Model" or inst:IsA("BasePart") then
                        DeepScan.models = DeepScan.models + 1
                    elseif EFFECT[cls] or inst:IsA("PostEffect") or cls == "Atmosphere" or cls == "Clouds" then
                        DeepScan.fx = DeepScan.fx + 1
                    elseif STRIP[cls] or inst:IsA("DataModelMesh") then
                        DeepScan.tex = DeepScan.tex + 1
                    end
                    if cls ~= "Terrain" and not EFFECT[cls] and not STRIP[cls] then
                        local okC, children = pcall(getCh, inst)
                        if okC and type(children) == "table" then
                            for j = 1, #children do
                                tail = tail + 1
                                bfs[tail] = children[j]
                            end
                        end
                    end
                    if LowGfx.active and State.enabled then
                        if inst.Parent == Lighting then
                            pcall(muteLightingChild, inst)
                        else
                            pcall(reduce, inst)
                        end
                    end
                end
            end

            if head > tail and dt >= DeepScan.duration then
                DeepScan.scanning = false
                DeepScan.done = true
                saveDeepScanCache()
                if State.enabled then
                    if not State.lowGfx and not LowGfx.userTouched and setLowGfx then
                        pcall(setLowGfx, true)
                    elseif LowGfx.active then
                        pcall(applyLowEnv)
                    end
                end
                if refreshUI then pcall(refreshUI) end
                break
            end

            if math.floor(dt) > math.floor(lastUiT) then
                lastUiT = dt
                if DeepScan.n > 0 then saveDeepScanCache() end
                if refreshUI then pcall(refreshUI) end
            end
            task.wait(0.03)
        end
    end)
end

local ModeScan = {
    scanning = false,
    done = false,
    elapsed = 0,
    duration = 15,
    recommended = nil,
    reason = "",
    token = 0,
    lastClock = nil,
    clockDelta = 0,
    sunDelta = 0,
    lastSunY = nil,
    fxCount = 0,
    toolCount = 0,
}

local function startModeScan()
    ModeScan.token = ModeScan.token + 1
    local myToken = ModeScan.token
    ModeScan.scanning = true
    ModeScan.done = false
    ModeScan.elapsed = 0
    ModeScan.recommended = nil
    ModeScan.reason = ""
    ModeScan.clockDelta = 0
    ModeScan.sunDelta = 0
    ModeScan.fxCount = 0
    ModeScan.toolCount = 0
    pcall(function()
        ModeScan.lastClock = Lighting.ClockTime
        ModeScan.lastSunY = Lighting:GetSunDirection().Y
    end)
    if refreshUI then pcall(refreshUI) end

    task.spawn(function()
        local startT = tick()
        while alive and ModeScan.scanning and ModeScan.token == myToken do
            local dt = tick() - startT
            ModeScan.elapsed = math.min(ModeScan.duration, dt)

            pcall(function()
                local curClock = Lighting.ClockTime
                if ModeScan.lastClock ~= nil then
                    local d = math.abs(curClock - ModeScan.lastClock)
                    if d > 12 then d = 24 - d end
                    ModeScan.clockDelta = ModeScan.clockDelta + d
                end
                ModeScan.lastClock = curClock

                local sunY = Lighting:GetSunDirection().Y
                if ModeScan.lastSunY ~= nil then
                    ModeScan.sunDelta = ModeScan.sunDelta + math.abs(sunY - ModeScan.lastSunY)
                end
                ModeScan.lastSunY = sunY
            end)

            local fx, tools = 0, 0
            pcall(function()
                local top = workspace:GetChildren()
                local lim = math.min(#top, 120)
                for i = 1, lim do
                    local o = top[i]
                    local cls = o.ClassName
                    if cls == "ParticleEmitter" or cls == "Beam" or cls == "Trail" or cls == "Highlight" then
                        fx = fx + 1
                    elseif cls == "Folder" or cls == "Model" then
                        local sub = o:GetChildren()
                        for j = 1, math.min(#sub, 16) do
                            local scls = sub[j].ClassName
                            if scls == "ParticleEmitter" or scls == "Beam" or scls == "Trail" or scls == "Highlight" then
                                fx = fx + 1
                            end
                        end
                    end
                end
                local lp = Players.LocalPlayer
                if lp then
                    local bp = lp:FindFirstChildOfClass("Backpack")
                    if bp then tools = tools + #bp:GetChildren() end
                    if lp.Character then
                        for _, ch in ipairs(lp.Character:GetChildren()) do
                            if ch:IsA("Tool") then tools = tools + 1 end
                        end
                    end
                end
            end)
            ModeScan.fxCount = math.max(ModeScan.fxCount, fx)
            ModeScan.toolCount = math.max(ModeScan.toolCount, tools)

            if dt >= ModeScan.duration then
                ModeScan.scanning = false
                ModeScan.done = true
                local hasDayNight = (ModeScan.clockDelta > 0.01) or (ModeScan.sunDelta > 0.005)
                if ModeScan.toolCount >= 2 or ModeScan.fxCount >= 18 then
                    ModeScan.recommended = "Combat"
                    ModeScan.reason = hasDayNight and "Nhiều chiêu thức + có ngày/đêm" or "Nhiều chiêu thức/hiệu ứng"
                elseif hasDayNight then
                    ModeScan.recommended = "Scenery"
                    ModeScan.reason = "Ít chiêu thức, có chu kỳ ngày/đêm"
                else
                    ModeScan.recommended = "Scenery"
                    ModeScan.reason = "Ít chiêu thức, ưu tiên giảm toàn map"
                end
                if refreshUI then pcall(refreshUI) end
                break
            end

            if refreshUI then pcall(refreshUI) end
            task.wait(1)
        end
    end)
end

local function actMode()
    LowGfx.switchMode((State.mode == "Combat") and "Scenery" or "Combat")
    if refreshUI then pcall(refreshUI) end
end

local gfxDropdown
local gfxOptionBtns = {}

local GFX_LEVEL_OPTIONS = {
    { value = "AUTO", label = "Tự động (Auto)" },
    { value = 1, label = "Mức 1 (Thấp nhất)" },
    { value = 2, label = "Mức 2" },
    { value = 3, label = "Mức 3" },
    { value = 4, label = "Mức 4" },
    { value = 5, label = "Mức 5 (Trung bình)" },
    { value = 6, label = "Mức 6" },
    { value = 7, label = "Mức 7" },
    { value = 8, label = "Mức 8" },
    { value = 9, label = "Mức 9" },
    { value = 10, label = "Mức 10 (Cao nhất)" },
}

local function setGfxLevel(lvl)
    State.gfxLevel = lvl
    if lvl == "AUTO" then
        restoreRobloxGfxLevel()
    else
        applyRobloxGfxLevel(lvl)
    end
    if LowGfx.active and State.enabled then
        task.delay(0.1, function()
            if alive and LowGfx.active and State.enabled then
                pcall(applyLowEnv)
            end
        end)
    end
    if gfxDropdown then gfxDropdown.Visible = false end
    if refreshUI then pcall(refreshUI) end
end

local function toggleGfxDropdown()
    if not gfxDropdown then return end
    local nextState = not gfxDropdown.Visible
    if nextState then
        local yPos = math.clamp(108 - left.CanvasPosition.Y, 68, PANEL_H - 220)
        gfxDropdown.Position = UDim2.fromOffset(154, yPos)
    end
    gfxDropdown.Visible = nextState
    if refreshUI then pcall(refreshUI) end
end

saveSettings = function()
    local payload = {
        enabled = State.enabled,
        render3d = State.render3d,
        lowGfx = State.lowGfx,
        graySky = State.graySky,
        level = State.level,
        fpsMode = State.fpsMode,
        customFps = State.customFps,
        levels = { L1 = State.levels.L1, L2 = State.levels.L2, L3 = State.levels.L3 },
        subOpen = State.subOpen,
        subExpanded = State.subExpanded,
        autoLoad = State.autoLoad,
        uiScaleMain = State.uiScaleMain,
        uiScaleSub = State.uiScaleSub,
        mode = State.mode,
        modeSettings = {
            Combat = { lowGfx = State.modeSettings.Combat.lowGfx, graySky = State.modeSettings.Combat.graySky },
            Scenery = { lowGfx = State.modeSettings.Scenery.lowGfx, graySky = State.modeSettings.Scenery.graySky },
        },
        gfxLevel = State.gfxLevel,
        plasticSkills = State.plasticSkills,
    }
    local okJson, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if okJson and type(encoded) == "string" then
        ENV.BF_Monitor_SavedConfig = encoded
        if type(writefile) == "function" then
            task.defer(pcall, writefile, CONFIG.SAVE_FILE, encoded)
        end
        State.saveStatusUntil = tick() + 1.8
    end
    if refreshUI then pcall(refreshUI) end
end

local function loadSavedSettings()
pcall(fit)
    local raw = nil
    if type(isfile) == "function" and type(readfile) == "function" then
        local okExists, exists = pcall(isfile, CONFIG.SAVE_FILE)
        if okExists and exists then
            local okRead, content = pcall(readfile, CONFIG.SAVE_FILE)
            if okRead and type(content) == "string" and #content > 0 then
                raw = content
            end
        end
    end
    if not raw and type(ENV.BF_Monitor_SavedConfig) == "string" then
        raw = ENV.BF_Monitor_SavedConfig
    end
    if not raw then return end

    local okDec, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okDec or type(data) ~= "table" then return end

    if type(data.levels) == "table" then
        for _, k in ipairs({ "L1", "L2", "L3" }) do
            local v = tonumber(data.levels[k])
            if v then
                State.levels[k] = math.clamp(math.floor(v), 200, 64000)
            end
        end
    end
    if data.level == "L1" or data.level == "L2" or data.level == "L3" then
        State.level = data.level
    end
    if data.fpsMode == "DEFAULT" or data.fpsMode == "LOW" or data.fpsMode == "SUPER" or data.fpsMode == "CUSTOM" then
        State.fpsMode = data.fpsMode
    end
    if tonumber(data.customFps) then
        State.customFps = math.clamp(math.floor(tonumber(data.customFps)), CONFIG.CUSTOM_MIN, CONFIG.CUSTOM_MAX)
    end
    if type(data.lowGfx) == "boolean" then
        State.lowGfx = data.lowGfx
    end
    if type(data.render3d) == "boolean" then
        State.render3d = data.render3d
    end
    if type(data.graySky) == "boolean" then
        State.graySky = data.graySky
    end
    if type(data.enabled) == "boolean" then
        State.enabled = data.enabled
    end
    if type(data.subExpanded) == "boolean" then
        State.subExpanded = data.subExpanded
    end
    if type(data.subOpen) == "boolean" then
        State.subOpen = data.subOpen
    end
    if type(data.modeSettings) == "table" then
        for _, m in ipairs({ "Combat", "Scenery" }) do
            if type(data.modeSettings[m]) == "table" then
                State.modeSettings[m].lowGfx = data.modeSettings[m].lowGfx == true
                State.modeSettings[m].graySky = data.modeSettings[m].graySky == true
            end
        end
    end
    if data.mode == "Combat" or data.mode == "Scenery" then
        State.mode = data.mode
    end
    if State.modeSettings and State.modeSettings[State.mode] then
        if type(data.modeSettings) == "table" then
            State.lowGfx = State.modeSettings[State.mode].lowGfx
            State.graySky = State.modeSettings[State.mode].graySky
        else
            State.modeSettings[State.mode].lowGfx = State.lowGfx
            State.modeSettings[State.mode].graySky = State.graySky
        end
    end
    if data.gfxLevel == "AUTO" or (tonumber(data.gfxLevel) and tonumber(data.gfxLevel) >= 1 and tonumber(data.gfxLevel) <= 10) then
        State.gfxLevel = (data.gfxLevel == "AUTO") and "AUTO" or math.floor(tonumber(data.gfxLevel))
    end
    if type(data.plasticSkills) == "boolean" then
        State.plasticSkills = data.plasticSkills
    end
    if type(data.autoLoad) == "boolean" then
        State.autoLoad = data.autoLoad
    end
    if tonumber(data.uiScaleMain) then
        State.uiScaleMain = math.clamp(math.floor(tonumber(data.uiScaleMain) * 100 + 0.5) / 100, 0.5, 1.4)
    end
    if tonumber(data.uiScaleSub) then
        State.uiScaleSub = math.clamp(math.floor(tonumber(data.uiScaleSub) * 100 + 0.5) / 100, 0.5, 1.4)
    end
end

local levelBoxes = {}
local fpsBox
local subFpsBox
local subLevelBoxes = {}

local function actReset()
    applyEnabled(false)
    setGraySky(false)
    State.level = CONFIG.DEFAULT_LEVEL
    State.fpsMode = CONFIG.DEFAULT_FPS_MODE
    State.customFps = CONFIG.DEFAULT_CUSTOM
    fpsBox.Text = tostring(State.customFps)
    if subFpsBox then subFpsBox.Text = tostring(State.customFps) end
    State.levels = copyLevels()
    State.counts = { L1 = 0, L2 = 0, L3 = 0 }
    State.freed = { L1 = 0, L2 = 0, L3 = 0 }
    State.lastClean = {}
    State.stripped, State.faint, State.parts = 0, 0, 0
    State.lowGfx = false
    State.uiScaleMain = 1
    State.uiScaleSub = 1
    State.mode = "Combat"
    State.modeSettings = {
        Combat = { lowGfx = false, graySky = false },
        Scenery = { lowGfx = false, graySky = false },
    }
    restoreRobloxGfxLevel()
    State.gfxLevel = "AUTO"
    if gfxDropdown then gfxDropdown.Visible = false end
    Clean.nextAllowed = 0
    for key, box in pairs(levelBoxes) do box.Text = tostring(State.levels[key]) end
    for key, box in pairs(subLevelBoxes) do box.Text = tostring(State.levels[key]) end
    place(main, START_POS.X.Offset, START_POS.Y.Offset)
    place(subFrame, SUB_START_POS.X.Offset, SUB_START_POS.Y.Offset)
    place(mini, MINI_POS.X.Offset, MINI_POS.Y.Offset)
    setHidden(false)
    setRender3D(true)
    applyEnabled(true)
    if refreshUI then pcall(refreshUI) end
end

local btnToggle = makeButton("", 0, 0, 142, 38, actToggle)
local btnGfxLevel = makeButton("", 146, 0, 142, 38, toggleGfxDropdown)
local btnRender = makeButton("", 0, 42, 142, 38, actRender)
local btnLow = makeButton("", 146, 42, 142, 38, actLow)
local btnGraySky = makeButton("", 0, 84, 142, 38, actGraySky)
local btnSave = makeButton("Lưu cài đặt", 146, 84, 142, 38, saveSettings)
btnSave.BackgroundColor3 = C.save
local btnSubPanel = makeButton("", 0, 126, 142, 38, function()
    setSubOpen(not State.subOpen)
end)
local btnAutoLoad = makeButton("", 146, 126, 142, 38, actAutoLoad)
local btnMode = makeButton("", 0, 168, 142, 38, actMode)
local btnScanMode = makeButton("Quét chế độ (15s)", 146, 168, 142, 38, startModeScan)
local btnDeepScan = makeButton("Quét toàn game", 0, 210, 142, 38, startDeepScan)
LowGfx.btnPlasticize = makeButton("Nhựa hóa: OFF", 146, 210, 142, 38, function()
    State.plasticSkills = not State.plasticSkills
    if LowGfx.active and State.enabled then
        stopLow(false)
        startLow()
    end
    if refreshUI then pcall(refreshUI) end
end)
local btnHide = makeButton("Ẩn UI", 0, 252, 288, 38, function() setHidden(not State.uiHidden) end)

label(296, 20, "CHẾ ĐỘ FPS", C.dim)

local fpsButtons = {}
for i, item in ipairs({
    { "DEFAULT", "Mặc định" },
    { "LOW", "Low " .. CONFIG.FPS_MODES.LOW },
    { "SUPER", "Super Low " .. CONFIG.FPS_MODES.SUPER },
    { "CUSTOM", "Tùy chỉnh" },
}) do
    local mode = item[1]
    fpsButtons[mode] = makeButton(item[2], ((i - 1) % 2) * 146, 318 + math.floor((i - 1) / 2) * 42, 142, 38,
        function() setFpsMode(mode) end)
end

label(406, 34, "FPS tùy chỉnh (gõ số):", C.dim)
fpsBox = new("TextBox", {
    Position = UDim2.fromOffset(198, 406), Size = UDim2.fromOffset(90, 34),
    BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = FONT, TextSize = 15,
    TextColor3 = C.text, ClearTextOnFocus = false, Text = tostring(State.customFps),
}, left)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, fpsBox)
track(fpsBox.FocusLost:Connect(function(enterPressed)
    local n = tonumber(fpsBox.Text)
    if n then
        n = math.clamp(math.floor(n), CONFIG.CUSTOM_MIN, CONFIG.CUSTOM_MAX)
        local edited = n ~= State.customFps
        State.customFps = n
        if enterPressed or edited then setFpsMode("CUSTOM") end
    end
    fpsBox.Text = tostring(State.customFps)
end))

label(446, 20, "RAM WARNING  (ngưỡng cảnh báo)", C.dim)

local levelButtons = {}
for i, key in ipairs({ "L1", "L2", "L3" }) do
    local x = (i - 1) * 97
    levelButtons[key] = makeButton(key, x, 468, 94, 38, function()
        if State.level == key then return end
        State.level = key
        State.overSince = nil
        Clean.nextAllowed = 0
    end)
    local box = new("TextBox", {
        Position = UDim2.fromOffset(x, 510), Size = UDim2.fromOffset(94, 34),
        BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = FONT, TextSize = 15,
        TextColor3 = C.text, ClearTextOnFocus = false, Text = tostring(State.levels[key]),
    }, left)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, box)
    track(box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then
            State.levels[key] = math.clamp(math.floor(n), 200, 64000)
            State.overSince = nil
        end
        box.Text = tostring(State.levels[key])
    end))
    levelBoxes[key] = box
end

label(548, 20, "chọn ngưỡng cảnh báo", C.dim)
local btnResetMain = makeButton("RESET cài đặt đã thay đổi (" .. CONFIG.KEYS.Reset.Name .. ")", 0, 572, 288, 38, actReset)
btnResetMain.BackgroundColor3 = C.reset

local fit
local mainSizeLbl
local subSizeLbl

local function adjustUiScale(which, delta)
    if which == "main" then
        State.uiScaleMain = math.clamp(math.floor((State.uiScaleMain + delta) * 100 + 0.5) / 100, 0.5, 1.4)
    else
        State.uiScaleSub = math.clamp(math.floor((State.uiScaleSub + delta) * 100 + 0.5) / 100, 0.5, 1.4)
    end
    if fit then pcall(fit) end
    if refreshUI then pcall(refreshUI) end
end

label(616, 20, "KÍCH THƯỚC UI (50% - 140%)", C.dim)

new("TextLabel", {
    Position = UDim2.fromOffset(2, 640), Size = UDim2.fromOffset(116, 32),
    BackgroundTransparency = 1, Font = FONT, TextSize = 14,
    TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Size Bảng chính:",
}, left)
makeButton("-", 122, 640, 44, 32, function() adjustUiScale("main", -0.05) end)
mainSizeLbl = new("TextLabel", {
    Position = UDim2.fromOffset(170, 640), Size = UDim2.fromOffset(68, 32),
    BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = FONT, TextSize = 14,
    TextColor3 = C.text, Text = "100%",
}, left)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, mainSizeLbl)
makeButton("+", 242, 640, 46, 32, function() adjustUiScale("main", 0.05) end)

new("TextLabel", {
    Position = UDim2.fromOffset(2, 678), Size = UDim2.fromOffset(116, 32),
    BackgroundTransparency = 1, Font = FONT, TextSize = 14,
    TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Size Bảng phụ:",
}, left)
makeButton("-", 122, 678, 44, 32, function() adjustUiScale("sub", -0.05) end)
subSizeLbl = new("TextLabel", {
    Position = UDim2.fromOffset(170, 678), Size = UDim2.fromOffset(68, 32),
    BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = FONT, TextSize = 14,
    TextColor3 = C.text, Text = "100%",
}, left)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, subSizeLbl)
makeButton("+", 242, 678, 46, 32, function() adjustUiScale("sub", 0.05) end)
gfxDropdown = new("Frame", {
    Name = "GfxDropdown",
    Position = UDim2.fromOffset(154, 108),
    Size = UDim2.fromOffset(152, 214),
    BackgroundColor3 = Color3.fromRGB(22, 26, 38),
    BorderSizePixel = 0,
    Active = true,
    Visible = false,
    ZIndex = 60,
    ClipsDescendants = true,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, gfxDropdown)
new("UIStroke", { Color = Color3.fromRGB(108, 126, 178), Thickness = 1.4 }, gfxDropdown)

new("TextButton", {
    Name = "TouchShield",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "",
    Active = true,
    AutoButtonColor = false,
    ZIndex = 60,
}, gfxDropdown)

local gfxScroll = new("ScrollingFrame", {
    Name = "GfxScroll",
    Position = UDim2.fromOffset(4, 4),
    Size = UDim2.new(1, -8, 1, -8),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = true,
    ScrollingEnabled = true,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = Color3.fromRGB(130, 146, 196),
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ZIndex = 61,
}, gfxDropdown)
new("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, gfxScroll)

for idx, item in ipairs(GFX_LEVEL_OPTIONS) do
    local val = item.value
    local optBtn = new("TextButton", {
        Name = "GfxOpt_" .. tostring(val),
        Size = UDim2.new(1, -6, 0, 28),
        BackgroundColor3 = C.btn,
        BorderSizePixel = 0,
        Font = FONT,
        TextSize = 13,
        TextColor3 = C.text,
        AutoButtonColor = false,
        Active = true,
            ZIndex = 62,
        LayoutOrder = idx,
        Text = item.label,
    }, gfxScroll)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, optBtn)
    onClick(optBtn, nil, function()
        setGfxLevel(val)
    end)
    gfxOptionBtns[val] = optBtn
end

local function isPosInGfxDropdown(pos)
    if not gfxDropdown or not gfxDropdown.Visible then return false end
    local ap = gfxDropdown.AbsolutePosition
    local as = gfxDropdown.AbsoluteSize
    return pos.X >= ap.X and pos.X <= (ap.X + as.X) and pos.Y >= ap.Y and pos.Y <= (ap.Y + as.Y)
end

local activeGfxLockInputs = {}
track(UserInputService.InputBegan:Connect(function(input)
    if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and isPosInGfxDropdown(input.Position) then
        activeGfxLockInputs[input] = true
        left.ScrollingEnabled = false
        right.ScrollingEnabled = false
    end
end))
track(UserInputService.InputEnded:Connect(function(input)
    if activeGfxLockInputs[input] then
        activeGfxLockInputs[input] = nil
        if next(activeGfxLockInputs) == nil then
            left.ScrollingEnabled = true
            right.ScrollingEnabled = true
        end
    end
end))


subFrame = new("Frame", {
    Name = "SubPanel",
    Size = UDim2.fromOffset(SUB_W, SUB_H_COLLAPSED),
    Position = SUB_START_POS,
    BackgroundColor3 = C.bg,
    BackgroundTransparency = 0.58,
    BorderSizePixel = 0,
    Visible = false,
    Active = true,
    ZIndex = 20,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, subFrame)
subStroke = new("UIStroke", { Color = Color3.fromRGB(92, 102, 136), Thickness = 1.3 }, subFrame)
subScale = new("UIScale", { Scale = 1 }, subFrame)

subTitleBar = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 30),
    BackgroundColor3 = C.bar,
    BorderSizePixel = 0,
    Font = FONT,
    TextSize = 14,
    TextColor3 = C.text,
    AutoButtonColor = false,
    Text = "  BẢNG PHỤ AFK",
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 21,
}, subFrame)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, subTitleBar)

local subCloseBtn = new("TextButton", {
    Position = UDim2.new(1, -28, 0, 3),
    Size = UDim2.fromOffset(24, 24),
    BackgroundColor3 = C.off,
    BorderSizePixel = 0,
    Font = FONT,
    TextSize = 13,
    TextColor3 = C.text,
    Text = "X",
    AutoButtonColor = true,
    ZIndex = 22,
}, subTitleBar)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, subCloseBtn)
onClick(subCloseBtn, nil, function() setSubOpen(false) end)

subScroll = new("ScrollingFrame", {
    Position = UDim2.fromOffset(8, 35),
    Size = UDim2.new(1, -16, 1, -42),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = true,
    ScrollBarThickness = 5,
    ScrollBarImageColor3 = Color3.fromRGB(118, 132, 174),
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
    ZIndex = 21,
}, subFrame)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, subScroll)
new("UIPadding", { PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, subScroll)

subStatsCard = new("Frame", {
    LayoutOrder = 1,
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundColor3 = C.card,
    BorderSizePixel = 0,
    ZIndex = 22,
}, subScroll)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, subStatsCard)
new("UIStroke", { Color = Color3.fromRGB(58, 64, 88), Thickness = 1 }, subStatsCard)
new("UIPadding", {
    PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7),
    PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
}, subStatsCard)

subInfo = new("TextLabel", {
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    Font = FONT,
    TextSize = 12,
    RichText = true,
    TextWrapped = true,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    Text = "",
    ZIndex = 23,
}, subStatsCard)

subActionCard = new("Frame", {
    LayoutOrder = 2,
    Size = UDim2.new(1, 0, 0, 64),
    BackgroundColor3 = C.card,
    BorderSizePixel = 0,
    ZIndex = 22,
}, subScroll)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, subActionCard)
new("UIStroke", { Color = Color3.fromRGB(58, 64, 88), Thickness = 1 }, subActionCard)

subResetBtn = new("TextButton", {
    Position = UDim2.fromOffset(6, 6),
    Size = UDim2.new(0.5, -9, 0, 25),
    BackgroundColor3 = C.reset,
    BorderSizePixel = 0,
    Font = FONT,
    TextSize = 12,
    TextColor3 = C.text,
    Text = "RESET cài đặt",
    AutoButtonColor = true,
    ZIndex = 23,
}, subActionCard)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, subResetBtn)
onClick(subResetBtn, subScroll, actReset)

subSaveBtn = new("TextButton", {
    Position = UDim2.new(0.5, 3, 0, 6),
    Size = UDim2.new(0.5, -9, 0, 25),
    BackgroundColor3 = C.save,
    BorderSizePixel = 0,
    Font = FONT,
    TextSize = 12,
    TextColor3 = C.text,
    Text = "Lưu cài đặt",
    AutoButtonColor = true,
    ZIndex = 23,
}, subActionCard)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, subSaveBtn)
onClick(subSaveBtn, subScroll, saveSettings)

subExpandBtn = new("TextButton", {
    Position = UDim2.fromOffset(6, 35),
    Size = UDim2.new(1, -12, 0, 23),
    BackgroundColor3 = C.sel,
    BorderSizePixel = 0,
    Font = FONT,
    TextSize = 12,
    TextColor3 = C.text,
    Text = "▼ Mở rộng điều khiển",
    AutoButtonColor = true,
    ZIndex = 23,
}, subActionCard)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, subExpandBtn)

subExtraHolder = new("Frame", {
    LayoutOrder = 3,
    Size = UDim2.new(1, 0, 0, 300),
    BackgroundColor3 = C.card,
    BorderSizePixel = 0,
    Visible = false,
    ZIndex = 22,
}, subScroll)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, subExtraHolder)
new("UIStroke", { Color = Color3.fromRGB(58, 64, 88), Thickness = 1 }, subExtraHolder)

local function makeSubBtn(text, x, y, w, h, fn)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = C.btn, BorderSizePixel = 0, Font = FONT, TextSize = 12,
        TextWrapped = true, TextColor3 = C.text, Text = text, AutoButtonColor = true,
        ZIndex = 23,
    }, subExtraHolder)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
    onClick(b, subScroll, fn)
    return b
end

local subBtnToggle = makeSubBtn("", 6, 6, 114, 28, actToggle)
local subBtnHide = makeSubBtn("Ẩn UI", 124, 6, 114, 28, function() setHidden(not State.uiHidden) end)
local subBtnRender = makeSubBtn("", 6, 38, 114, 28, actRender)
local subBtnLow = makeSubBtn("", 124, 38, 114, 28, actLow)
local subBtnGraySky = makeSubBtn("", 6, 70, 114, 28, actGraySky)
local subBtnAutoLoad = makeSubBtn("", 124, 70, 114, 28, actAutoLoad)
local subBtnMode = makeSubBtn("", 6, 102, 232, 28, actMode)

local subFpsBtns = {}
for i, item in ipairs({
    { "DEFAULT", "Mặc định" },
    { "LOW", "Low " .. CONFIG.FPS_MODES.LOW },
    { "SUPER", "Super Low " .. CONFIG.FPS_MODES.SUPER },
    { "CUSTOM", "Tùy chỉnh" },
}) do
    local mode = item[1]
    subFpsBtns[mode] = makeSubBtn(item[2], 6 + ((i - 1) % 2) * 118, 136 + math.floor((i - 1) / 2) * 32, 114, 28,
        function() setFpsMode(mode) end)
end

new("TextLabel", {
    Position = UDim2.fromOffset(6, 202), Size = UDim2.fromOffset(114, 26),
    BackgroundTransparency = 1, Font = FONT, TextSize = 12, TextColor3 = C.dim,
    TextXAlignment = Enum.TextXAlignment.Left, Text = "FPS tùy chỉnh:", ZIndex = 23,
}, subExtraHolder)

subFpsBox = new("TextBox", {
    Position = UDim2.fromOffset(124, 202), Size = UDim2.fromOffset(114, 26),
    BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = FONT, TextSize = 12,
    TextColor3 = C.text, ClearTextOnFocus = false, Text = tostring(State.customFps),
    ZIndex = 23,
}, subExtraHolder)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, subFpsBox)
track(subFpsBox.FocusLost:Connect(function(enterPressed)
    local n = tonumber(subFpsBox.Text)
    if n then
        n = math.clamp(math.floor(n), CONFIG.CUSTOM_MIN, CONFIG.CUSTOM_MAX)
        local edited = n ~= State.customFps
        State.customFps = n
        fpsBox.Text = tostring(n)
        if enterPressed or edited then setFpsMode("CUSTOM") end
    end
    subFpsBox.Text = tostring(State.customFps)
end))

local subLevelBtns = {}
for i, key in ipairs({ "L1", "L2", "L3" }) do
    local x = 6 + (i - 1) * 78
    subLevelBtns[key] = makeSubBtn(key, x, 234, 74, 28, function()
        if State.level == key then return end
        State.level = key
        State.overSince = nil
        Clean.nextAllowed = 0
    end)
    local b = new("TextBox", {
        Position = UDim2.fromOffset(x, 266), Size = UDim2.fromOffset(74, 26),
        BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = FONT, TextSize = 12,
        TextColor3 = C.text, ClearTextOnFocus = false, Text = tostring(State.levels[key]),
        ZIndex = 23,
    }, subExtraHolder)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
    track(b.FocusLost:Connect(function()
        local n = tonumber(b.Text)
        if n then
            State.levels[key] = math.clamp(math.floor(n), 200, 64000)
            State.overSince = nil
            if levelBoxes[key] then levelBoxes[key].Text = tostring(State.levels[key]) end
        end
        b.Text = tostring(State.levels[key])
    end))
    subLevelBoxes[key] = b
end

onClick(subExpandBtn, subScroll, function()
    State.subExpanded = not State.subExpanded
    applySubLayout()
    if refreshUI then pcall(refreshUI) end
end)

local KATO_AVATAR_B64 = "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"

local function decodeBase64(data)
    local B64_INDEX = {}
    do
        local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        for i = 1, #alphabet do B64_INDEX[string.byte(alphabet, i)] = i - 1 end
    end
    data = string.gsub(data, "[^%w%+/=]", "")
    local out, n = {}, 0
    local acc, bits = 0, 0
    for i = 1, #data do
        local v = B64_INDEX[string.byte(data, i)]
        if v then
            acc = acc * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local p = 2 ^ bits
                local byte = math.floor(acc / p)
                acc = acc - byte * p
                n = n + 1
                out[n] = string.char(byte)
            end
        end
        if i % 3000 == 0 and task and task.wait then task.wait() end
    end
    return table.concat(out)
end

local function loadKatoAvatarAsset()
    local assetFn = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset)
    if assetFn and type(writefile) == "function" then
        local fileName = "KatoAvatar.png"
        local needWrite = true
        if type(isfile) == "function" then
            local okEx, ex = pcall(isfile, fileName)
            if okEx and ex then needWrite = false end
        end
        if needWrite then
            pcall(writefile, fileName, decodeBase64(KATO_AVATAR_B64))
        end
        local okAsset, assetUrl = pcall(assetFn, fileName)
        if okAsset and type(assetUrl) == "string" and #assetUrl > 0 then
            return assetUrl
        end
    end
    local okThumb, thumbUrl = pcall(function()
        return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.AvatarBust, Enum.ThumbnailSize.Size150x150)
    end)
    if okThumb and type(thumbUrl) == "string" and #thumbUrl > 0 then
        return thumbUrl
    end
    return ""
end

mini = new("TextButton", {
    Name = "Mini", Position = MINI_POS, Size = UDim2.fromOffset(58, 58),
    BackgroundColor3 = Color3.fromRGB(16, 18, 28), BorderSizePixel = 0,
    Text = "", AutoButtonColor = true, Active = true, ZIndex = 30,
}, gui)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, mini)
new("UIStroke", { Color = Color3.fromRGB(218, 178, 92), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, mini)

local miniImg = new("ImageLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ScaleType = Enum.ScaleType.Crop,
    Image = "",
    ZIndex = 31,
}, mini)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, miniImg)

local miniTag = new("TextLabel", {
    Position = UDim2.new(0, 2, 1, -20),
    Size = UDim2.new(1, -4, 0, 18),
    BackgroundColor3 = Color3.fromRGB(12, 14, 22),
    BackgroundTransparency = 0.22,
    Font = Enum.Font.SourceSansBold,
    TextSize = 14,
    TextColor3 = Color3.fromRGB(255, 226, 148),
    Text = "Kato",
    ZIndex = 32,
}, mini)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, miniTag)
new("UIStroke", { Color = Color3.fromRGB(0, 0, 0), Thickness = 1.6 }, miniTag)

task.delay(0.8, function()
    if not alive then return end
    local url = loadKatoAvatarAsset()
    if alive and url ~= "" then
        miniImg.Image = url
    end
end)

makeDraggable(titleBar, main)
makeDraggable(subTitleBar, subFrame)
makeDraggable(mini, mini, function()
    setHidden(not State.uiHidden)
end)

track(UserInputService.InputBegan:Connect(function(input)
    if not alive then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if UserInputService:GetFocusedTextBox() then return end
    local k = input.KeyCode
    if k == CONFIG.KEYS.Toggle then actToggle()
    elseif k == CONFIG.KEYS.HideUI then setHidden(not State.uiHidden)
    elseif k == CONFIG.KEYS.Render3D then actRender()
    elseif k == CONFIG.KEYS.LowGfx then setSubOpen(not State.subOpen)
    elseif k == CONFIG.KEYS.Reset then actReset()
    end
end))

fit = function()
    local screen = gui.AbsoluteSize
    if screen.X <= 0 or screen.Y <= 0 then return end
    local baseMain = math.clamp(math.min((screen.X - 72) / PANEL_W, (screen.Y - 16) / PANEL_H), 0.4, 1)
    mainScale.Scale = math.clamp(baseMain * (State.uiScaleMain or 1), 0.3, 1.5)
    if subScale then
        local targetH = State.subExpanded and SUB_H_EXPANDED or SUB_H_COLLAPSED
        local baseSub = math.clamp(math.min((screen.X - 24) / SUB_W, (screen.Y - 24) / targetH), 0.45, 1)
        subScale.Scale = math.clamp(baseSub * (State.uiScaleSub or 1), 0.3, 1.5)
    end
    place(main, main.Position.X.Offset, main.Position.Y.Offset)
    place(subFrame, subFrame.Position.X.Offset, subFrame.Position.Y.Offset)
    place(mini, mini.Position.X.Offset, mini.Position.Y.Offset)
end
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
fit()

local function syncShiftLockPassthrough()
    local locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
    local allow = not locked
    if main then main.Active = allow end
    if subFrame then subFrame.Active = allow end
    if left then
        left.Active = allow
        left.ScrollingEnabled = allow
    end
    if right then
        right.Active = allow
        right.ScrollingEnabled = allow
    end
    if subScroll then
        subScroll.Active = allow
        subScroll.ScrollingEnabled = allow
    end
end
track(UserInputService:GetPropertyChangedSignal("MouseBehavior"):Connect(syncShiftLockPassthrough))
syncShiftLockPassthrough()

local function col(hex, text) return ('<font color="%s">%s</font>'):format(hex, text) end
local GREEN, RED, YELLOW, GRAY, BLUE = "#4ade80", "#f87171", "#fbbf24", "#9ca3af", "#93c5fd"

local lastInfoRendered = ""
refreshUI = function(ram, threshold, extRam)
    if State.uiHidden then return end
    local r = ram or currentRam()
    local key = State.level
    local th = threshold or State.levels[key]

    local capText
    if not HAS_FPSCAP then capText = col(YELLOW, "N/A")
    elseif State.enabled and State.fpsMode == "DEFAULT" then capText = col(GREEN, "theo game")
    elseif State.enabled then capText = col(GREEN, targetFps() .. " khóa")
    else capText = col(GRAY, "nhả") end

    local ramLine = ("RAM: %s / %d MB (%s)"):format(
        col(r >= th and RED or GREEN, ("%d"):format(r)), th, key)
    if extRam then ramLine = ramLine .. (" | Tiến trình: %d MB"):format(extRam) end

    local holdLine
    if Clean.active then
        holdLine = col(YELLOW, ("ĐANG DỌN (%s)"):format(Clean.level))
    elseif State.overSince and not LowGfx.active then
        holdLine = col(RED, ("VƯỢT %s (bật Giảm ĐH)"):format(key))
    elseif State.overSince then
        holdLine = col(RED, ("VƯỢT %s (%.0fs)"):format(key, tick() - State.overSince))
    else
        holdLine = col(GREEN, "Ổn định")
    end

    local lowOn = State.lowGfx and State.enabled
    local statsText = table.concat({
        col(GREEN, "HIỆU NĂNG") .. " | " .. (State.enabled and col(GREEN, "BẬT") or col(RED, "TẮT")) .. " | 3D: " .. (State.render3d and col(GREEN, "ON") or col(RED, "OFF")),
        ("FPS: %s | Khóa: %s"):format(col(BLUE, ("%.0f"):format(State.fps)), capText),
        ramLine,
        "Cảnh báo: " .. holdLine,
        ("Đã dọn (%s): %s MB | %s lần | %s"):format(
            key, col(GREEN, ("%.1f"):format(State.freed[key])), col(BLUE, State.counts[key]), State.lastClean[key] or "--:--:--"),
        "Chế độ: " .. col(BLUE, State.mode) .. " | Giảm ĐH: " .. (lowOn and col(GREEN, "ON") or col(RED, "OFF")) .. " | Bầu trời xám: " .. (State.graySky and col(GREEN, "ON") or col(GRAY, "OFF")),
        ("Chờ: %s | Ẩn: %s | Nhạt: %s | Part: %s"):format(
            col(State.pending > 0 and YELLOW or GREEN, State.pending),
            col(BLUE, State.stripped), col(BLUE, State.faint), col(BLUE, State.parts)),
    }, "\n")

    local savedFlash = tick() < State.saveStatusUntil

    if subInfo then
        subInfo.Text = statsText
    end

    if State.subOpen then
        subBtnToggle.Text = "Hệ thống: " .. (State.enabled and "ON" or "OFF") .. " (" .. CONFIG.KEYS.Toggle.Name .. ")"
        subBtnToggle.BackgroundColor3 = State.enabled and C.on or C.off
        subBtnHide.Text = (State.uiHidden and "Hiện UI" or "Ẩn UI") .. " (" .. CONFIG.KEYS.HideUI.Name .. ")"
        subBtnHide.BackgroundColor3 = State.uiHidden and C.sel or C.btn
        subBtnRender.Text = "Render 3D: " .. (State.render3d and "ON" or "OFF") .. " (" .. CONFIG.KEYS.Render3D.Name .. ")"
        subBtnRender.BackgroundColor3 = State.render3d and C.on or C.off
        subBtnLow.Text = "Giảm đồ họa: " .. (State.lowGfx and "ON" or "OFF")
        subBtnLow.BackgroundColor3 = State.lowGfx and C.on or C.off
        subBtnGraySky.Text = "Xám bầu trời: " .. (State.graySky and "ON" or "OFF")
        subBtnGraySky.BackgroundColor3 = State.graySky and C.on or C.btn
        subBtnAutoLoad.Text = "Auto Load: " .. (State.autoLoad and "ON" or "OFF")
        subBtnMode.Text = "Chế độ: " .. State.mode
        subBtnMode.BackgroundColor3 = C.sel
        subBtnAutoLoad.BackgroundColor3 = State.autoLoad and C.on or C.btn
        subSaveBtn.Text = savedFlash and "Đã lưu ✓" or "Lưu cài đặt"
        subSaveBtn.BackgroundColor3 = savedFlash and C.on or C.save
        for mode, b in pairs(subFpsBtns) do
            b.BackgroundColor3 = (State.fpsMode == mode) and C.sel or C.btn
        end
        for k, b in pairs(subLevelBtns) do
            b.BackgroundColor3 = (State.level == k) and C.sel or C.btn
        end
        if not subFpsBox:IsFocused() then subFpsBox.Text = tostring(State.customFps) end
        for k, b in pairs(subLevelBoxes) do
            if not b:IsFocused() then b.Text = tostring(State.levels[k]) end
        end
    end

    if State.uiHidden then return end
    local hotkeyNotes = table.concat({
        "",
        col(YELLOW, "PHÍM TẮT"),
        ("Hệ thống: %s | Ẩn/Hiện UI: %s"):format(col(BLUE, CONFIG.KEYS.Toggle.Name), col(BLUE, CONFIG.KEYS.HideUI.Name)),
        ("Render 3D: %s | Bảng phụ: %s | Reset: %s"):format(
            col(BLUE, CONFIG.KEYS.Render3D.Name), col(BLUE, CONFIG.KEYS.LowGfx.Name), col(BLUE, CONFIG.KEYS.Reset.Name)),
    }, "\n")
    local scanLine
    if ModeScan.scanning then
        scanLine = "Khuyến khích: " .. col(YELLOW, ("Đang quét game (%d/%ds)..."):format(math.min(ModeScan.duration, math.floor(ModeScan.elapsed + 0.5)), ModeScan.duration))
    elseif ModeScan.done and ModeScan.recommended then
        scanLine = "Khuyến khích: " .. col(GREEN, ModeScan.recommended) .. " (" .. ModeScan.reason .. ")"
    else
        scanLine = "Khuyến khích: " .. col(GRAY, "Chưa quét")
    end

    local deepLine
    if DeepScan.scanning then
        deepLine = "Quét toàn game (" .. DeepScan.duration .. "s): " .. col(YELLOW, ("%ds"):format(math.max(0, math.ceil(DeepScan.duration - DeepScan.elapsed))))
    elseif DeepScan.done then
        deepLine = "Quét toàn game (" .. DeepScan.duration .. "s): " .. col(GREEN, ("Xong (%d mục: %d Model/Part, %d FX, %d Tex)"):format(DeepScan.total, DeepScan.models, DeepScan.fx, DeepScan.tex))
    else
        deepLine = "Quét toàn game (" .. DeepScan.duration .. "s): " .. col(GRAY, "Chờ quét")
    end

    local guideNotes = table.concat({
        "",
        col(YELLOW, "GHI CHÚ CHẾ ĐỘ & HƯỚNG DẪN"),
        col(GREEN, "- Chỉnh sửa (Mobile):") .. " OFF Giảm ĐH trả đúng cài đặt gốc của game (kể cả mức ĐH Roblox, không mất giá trị gốc khi bật/tắt nhanh); đổi Combat/Scenery giữ nguyên nút Giảm ĐH, không tắt-bật lại map mà chỉ áp dụng phần khác biệt chia nhỏ từng frame nên không lag; thêm bộ điều tiết frame-time giữ FPS ổn định khi load script/đổi chế độ (quét toàn game bắt đầu muộn & nhẹ hơn, giải mã ảnh chia nhỏ); quét xong không tự bật lại Giảm ĐH nếu bạn đã bấm tay; sửa ô vuông đen nháy do hiệu ứng ẩn; OFF trả TOÀN BỘ cài đặt gốc (kể cả khi bấm lúc đang quét toàn game): giữ giá trị gốc của object bị gỡ tạm, giữ tham chiếu RenderSettings, khôi phục nhanh hơn không bị tạm dừng.",
        col(GREEN, "- Chỉnh sửa (PC):") .. " chia hiệu ứng thành 2 chế độ Combat/Scenery như bản Mobile (không còn ô vuông đen nháy); OFF Giảm ĐH trả đúng cài đặt gốc của game; đổi chế độ không lag, nút Giảm ĐH giữ nguyên; quét toàn game 15s, tốc độ 200% (Mobile: 12s, 250%); OFF trả TOÀN BỘ cài đặt gốc (kể cả khi bấm lúc đang quét toàn game).",
        col(BLUE, "• Combat:") .. " Khi bật sẽ chỉ giữ lại hiệu ứng cần thiết, cắt bỏ toàn bộ hiệu ứng dư thừa, phù hợp cho đi PVP.",
        col(BLUE, "• Scenery:") .. " Khi bật sẽ giảm đồ họa toàn diện, xóa bớt các hiệu ứng chiêu thức của 1 số vũ khí, phù hợp khi FARM/TREO FARM.",
        col(BLUE, "• RAM WARNING:") .. " Có thể chỉnh sửa số, chọn cấp L1/L2/L3; vượt ngưỡng cảnh báo hiện bot dọn RAM tự động.",
    }, "\n")

    local nextInfoTxt = statsText .. "\n" .. scanLine .. "\n" .. deepLine .. "\n" .. guideNotes .. "\n\n" .. hotkeyNotes
    if nextInfoTxt ~= lastInfoRendered then
        lastInfoRendered = nextInfoTxt
        info.Text = nextInfoTxt
    end

    btnToggle.Text = "Hệ thống: " .. (State.enabled and "ON" or "OFF") .. " (" .. CONFIG.KEYS.Toggle.Name .. ")"
    btnToggle.BackgroundColor3 = State.enabled and C.on or C.off
    btnHide.Text = (State.uiHidden and "Hiện UI" or "Ẩn UI") .. " (" .. CONFIG.KEYS.HideUI.Name .. ")"
    btnRender.Text = "Render 3D: " .. (State.render3d and "ON" or "OFF") .. " (" .. CONFIG.KEYS.Render3D.Name .. ")"
    btnRender.BackgroundColor3 = State.render3d and C.on or C.off
    btnLow.Text = "Giảm đồ họa: " .. (State.lowGfx and "ON" or "OFF")
    btnLow.BackgroundColor3 = State.lowGfx and C.on or C.off
    btnGraySky.Text = "Xám bầu trời: " .. (State.graySky and "ON" or "OFF")
    btnGraySky.BackgroundColor3 = State.graySky and C.on or C.btn
    btnAutoLoad.Text = "Auto Load: " .. (State.autoLoad and "ON" or "OFF")
    btnAutoLoad.BackgroundColor3 = State.autoLoad and C.on or C.btn
    btnSave.Text = savedFlash and "Đã lưu ✓" or "Lưu cài đặt"
    btnSave.BackgroundColor3 = savedFlash and C.on or C.save
    btnSubPanel.Text = "Bảng phụ: " .. (State.subOpen and "ĐANG MỞ" or "ĐÓNG") .. " (" .. CONFIG.KEYS.LowGfx.Name .. ")"
    btnSubPanel.BackgroundColor3 = State.subOpen and C.on or C.sel
    local gfxStr = (State.gfxLevel == "AUTO") and "Auto" or ("Mức " .. tostring(State.gfxLevel) .. "/10")
    btnGfxLevel.Text = "Mức ĐH: " .. gfxStr .. (gfxDropdown and gfxDropdown.Visible and " ▲" or " ▼")
    btnGfxLevel.BackgroundColor3 = (State.gfxLevel == "AUTO") and C.btn or C.sel
    for val, ob in pairs(gfxOptionBtns) do
        ob.BackgroundColor3 = (State.gfxLevel == val) and C.sel or C.btn
    end
    btnMode.Text = "Chế độ: " .. State.mode
    btnMode.BackgroundColor3 = C.sel
    btnScanMode.Text = ModeScan.scanning and ("Đang quét (%ds)"):format(math.max(0, math.ceil(ModeScan.duration - ModeScan.elapsed))) or "Quét chế độ (15s)"
    btnScanMode.BackgroundColor3 = ModeScan.scanning and C.reset or C.btn
    btnDeepScan.Text = DeepScan.scanning and ("Quét toàn game (%ds)"):format(math.max(0, math.ceil(DeepScan.duration - DeepScan.elapsed))) or "Quét toàn game"
    btnDeepScan.BackgroundColor3 = DeepScan.scanning and C.reset or C.btn
    if LowGfx.btnPlasticize then
        LowGfx.btnPlasticize.Text = "Nhựa hóa: " .. (State.plasticSkills and "ON" or "OFF")
        LowGfx.btnPlasticize.BackgroundColor3 = State.plasticSkills and C.on or C.btn
    end
    for mode, b in pairs(fpsButtons) do
        b.BackgroundColor3 = (State.fpsMode == mode) and C.sel or C.btn
    end
    for k, b in pairs(levelButtons) do
        b.BackgroundColor3 = (State.level == k) and C.sel or C.btn
    end
    if not fpsBox:IsFocused() then fpsBox.Text = tostring(State.customFps) end
    for k, b in pairs(levelBoxes) do
        if not b:IsFocused() then b.Text = tostring(State.levels[k]) end
    end
    if mainSizeLbl then mainSizeLbl.Text = ("%d%%"):format(math.floor((State.uiScaleMain or 1) * 100 + 0.5)) end
    if subSizeLbl then subSizeLbl.Text = ("%d%%"):format(math.floor((State.uiScaleSub or 1) * 100 + 0.5)) end
end

loadSavedSettings()
if State.autoLoad then pcall(queueAutoLoad) end
LowGfx.settleUntil = os.clock() + 5
setRender3D(State.render3d)
setSubOpen(State.subOpen)
task.delay(0.15, function()
    if not alive then return end
    setGraySky(State.graySky)
    applyEnabled(State.enabled)
    if State.gfxLevel ~= "AUTO" then pcall(applyRobloxGfxLevel, State.gfxLevel) end
    pcall(refreshUI)
end)
task.delay(1.8, function() if alive then startModeScan() end end)
task.delay(3.5, function() if alive then startDeepScan() end end)

local lastLoopBeat = os.clock()
local loopToken = 0
local function startMainLoop()
    loopToken = loopToken + 1
    local myToken = loopToken
    task.spawn(function()
        task.wait(0.25)
        local lastCap, lastEnforce, lastPrune = 0, tick(), tick()
        while alive and myToken == loopToken do
            lastLoopBeat = os.clock()
        pcall(function()
        local threshold = State.levels[State.level]
        local ram, extRam = currentRam()

        if State.enabled and State.fpsMode ~= "DEFAULT" and tick() - lastCap >= 10 then
            if type(getfpscap) == "function" then
                local tgt = targetFps()
                local okC, curC = pcall(getfpscap)
                local numC = tonumber(curC)
                if okC and numC and numC > 0 and tgt and math.abs(numC - tgt) >= 1 then
                    applyFps()
                end
            end
            lastCap = tick()
        end

        if State.enabled and State.lowGfx and LowGfx.active and tick() - lastEnforce >= CONFIG.LOW.ENFORCE_SECONDS then
            lastEnforce = tick()
            pcall(applyLowEnv)
        end

        if tick() - lastPrune >= 20 then
            lastPrune = tick()
            pcall(pruneMods)
        end

        updateClean(ram)

        if State.enabled and ram >= threshold then
            State.overSince = State.overSince or tick()
            if LowGfx.active and not Clean.active and tick() >= Clean.nextAllowed then
                pcall(startClean, ram)
            end
        else
            State.overSince = nil
        end

        if State.graySky then
            pcall(enforceGraySkyObjects)
        end

        if not State.uiHidden then
            pcall(refreshUI, ram, threshold, extRam)
        end
        end)
        lastLoopBeat = os.clock()
        task.wait(1.0)
    end
end)
end
startMainLoop()

do
    local lastWatch = 0
    track(RunService.Heartbeat:Connect(function()
        if not alive then return end
        local now = os.clock()
        if now - lastWatch < 3 then return end
        lastWatch = now
        if gui and not gui.Parent then pcall(mountGui) end
        if gui and not gui.Enabled then pcall(function() gui.Enabled = true end) end
        if mini and not mini.Visible then pcall(function() mini.Visible = true end) end
        if now - lastLoopBeat > 6 then
            pcall(startMainLoop)
        end
    end))
end
