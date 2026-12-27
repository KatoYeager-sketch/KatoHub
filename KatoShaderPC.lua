local ENV = (getgenv and getgenv()) or shared
if ENV.Kato_Shader and type(ENV.Kato_Shader.Destroy) == "function" then pcall(ENV.Kato_Shader.Destroy) end
ENV.Kato_Shader = nil

local CONFIG = {
    KEYS = {
        Toggle  = Enum.KeyCode.LeftControl,
        Mode    = Enum.KeyCode.P,
        Hide    = Enum.KeyCode.PageDown,
        Scenery = Enum.KeyCode.K,
        Lock    = Enum.KeyCode.L,
        Future      = Enum.KeyCode.M,
        Reset       = Enum.KeyCode.U,
        UnlockMouse = Enum.KeyCode.F4,
    },
    SKILL_RADIUS = 85,
    LIGHT_CAP = 0.65,
    LAMP_CAP = 2.6,
    FPS_PRESETS = { 60, 120, 144, 160, 165, 180, 200, 240 },
    FPS_MIN = 5,
    FPS_MAX = 240,
    DAY_BRIGHT_DEFAULT = -0.04,
    NIGHT_BRIGHT_DEFAULT = 0.20,
    SAVE_FILE = "KatoShader_Config.json",
    KEYS_SAVE_FILE = "KatoShader_Keybinds.json",
    SCRIPT_FILE = "KatoShaderPC.lua",
    RAW_URL = "https://raw.githubusercontent.com/KatoYeager-sketch/KatoHub/refs/heads/master/KatoShaderPC.lua",
    AUTO_STOP = false,
    ANTI_AFK = true,
    VISUAL_TUNING = {
        COMBAT_HAZE_BASE = 0.14,
        COMBAT_HAZE_MULT = 0.65,
        COMBAT_BRIGHT_CAP = 1.75,
        COMBAT_EXP_CAP = -0.06,
        SCENERY_HAZE_CAP = 1.65,
        BLOOM_THR_FLOOR = 1.65,
        BLOOM_INT_CAP = 0.24,
        CC_TINT_STRENGTH = 0.72,
        DLSS5_CC_TINT_SCALE = 0.35,
        EXPOSURE_CAP_GUARD = 0.02,
        BRIGHTNESS_CAP_GUARD = 1.95,
        MASTER_ATM_HAZE_CAP = 1.30,
    },
}

local PRESETS = {
    Combat = {
        bright = 1.42, exposure = -0.18, sat = 0.16, contrast = 0.14,
        bloom = 0.07, bloomSize = 11, bloomThr = 2.15, rays = 0.04, raysSpread = 0.70,
        tint = Color3.fromRGB(250, 252, 255), warm = Color3.fromRGB(255, 232, 204), warmMix = 0.14,
        sunGold = Color3.fromRGB(255, 212, 146), sunMix = 0.12, glare = 0.02,
        ambient = Color3.fromRGB(88, 100, 124), ambMix = 0.20,
        atmDensity = 0.04, atmOffset = 0.05, atmHaze = 0.18, shadowSoft = 0.14,
        envDiff = 0.38, envSpec = 0.24, dof = false, autoFog = false,
    },
    [1] = {
        bright = 1.56, exposure = -0.10, sat = 0.16, contrast = 0.16,
        bloom = 0.13, bloomSize = 15, bloomThr = 1.72, rays = 0.11, raysSpread = 0.75,
        tint = Color3.fromRGB(253, 253, 255), warm = Color3.fromRGB(255, 234, 204), warmMix = 0.18,
        sunGold = Color3.fromRGB(255, 216, 142), sunMix = 0.20, glare = 0.12,
        ambient = Color3.fromRGB(70, 84, 112), ambMix = 0.20,
        atmDensity = 0.12, atmOffset = 0.07, atmHaze = 0.65, shadowSoft = 0.08,
        envDiff = 0.62, envSpec = 0.42, dof = false, autoFog = true,
    },
    [2] = {
        bright = 1.64, exposure = -0.09, sat = 0.20, contrast = 0.20,
        bloom = 0.16, bloomSize = 18, bloomThr = 1.60, rays = 0.16, raysSpread = 0.80,
        tint = Color3.fromRGB(254, 252, 248), warm = Color3.fromRGB(255, 226, 184), warmMix = 0.24,
        sunGold = Color3.fromRGB(255, 208, 126), sunMix = 0.26, glare = 0.20,
        ambient = Color3.fromRGB(62, 78, 108), ambMix = 0.24,
        atmDensity = 0.15, atmOffset = 0.08, atmHaze = 0.86, shadowSoft = 0.04,
        envDiff = 0.76, envSpec = 0.52, dof = true, autoFog = true,
    },
    [3] = {
        bright = 1.70, exposure = -0.08, sat = 0.24, contrast = 0.22,
        bloom = 0.20, bloomSize = 20, bloomThr = 1.50, rays = 0.21, raysSpread = 0.85,
        tint = Color3.fromRGB(255, 250, 244), warm = Color3.fromRGB(255, 220, 170), warmMix = 0.28,
        sunGold = Color3.fromRGB(255, 198, 108), sunMix = 0.30, glare = 0.28,
        ambient = Color3.fromRGB(56, 72, 102), ambMix = 0.28,
        atmDensity = 0.18, atmOffset = 0.09, atmHaze = 1.08, shadowSoft = 0.01,
        envDiff = 0.88, envSpec = 0.62, dof = true, autoFog = true,
    },
}

local SCENERY_NAMES = {
    "Cấp 1 • Thanh Nhẹ",
    "Cấp 2 • Chân Thực",
    "Cấp 3 • Tuyệt Đỉnh 4K",
}

local Players            = game:GetService("Players")
local Lighting           = game:GetService("Lighting")
local MaterialService    = game:GetService("MaterialService")
local RunService         = game:GetService("RunService")
local Stats              = game:GetService("Stats")
local HttpService        = game:GetService("HttpService")
local UserInputService   = game:GetService("UserInputService")
local GuiService         = game:GetService("GuiService")
local CoreGui            = game:GetService("CoreGui")
local MarketplaceService = game:GetService("MarketplaceService")
if not game:IsLoaded() then game.Loaded:Wait() end
local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do task.wait(0.2); LocalPlayer = Players.LocalPlayer end

local alive = true
local startClock = os.clock()
local connections = {}
local function track(c) connections[#connections + 1] = c; return c end

local HAS_FPSCAP = (typeof(setfpscap) == "function")
if not ENV.Kato_OrigFps then
    local ok, v = pcall(function() return getfpscap() end)
    ENV.Kato_OrigFps = (ok and tonumber(v) and tonumber(v) > 0) and tonumber(v) or 60
end

local function makeModeSettings(modeName)
    if modeName == "Combat" then
        return {
            bright = CONFIG.DAY_BRIGHT_DEFAULT,
            brightAuto = true,
            contrast = 0.04,
            vibrance = 0.06,
            skillLight = 1.15,
            skillDetail = 1.18,
            skillRadius = CONFIG.SKILL_RADIUS,
            lightCap = CONFIG.LIGHT_CAP,
            lampCap = CONFIG.LAMP_CAP,
            shadowSoft = PRESETS.Combat.shadowSoft,
            atmDensity = PRESETS.Combat.atmDensity,
            bloomCap = 0.28,
            nightBoost = 0.00,
            sharpness = 1.00,
            lock = false,
            features = {
                bloom = true,
                rays = true,
                color = true,
                atmo = true,
                shadows = false,
                tame = true,
                skillLightOn = true,
                skillDetailOn = true,
                sunset = true,
                warmSunFixed = false,
                blueMoonFixed = false,
                nightVision = true,
            },
        }
    end
    return {
        bright = CONFIG.DAY_BRIGHT_DEFAULT,
        brightAuto = true,
        contrast = 0,
        vibrance = 0,
        scenery = 1,
        shadowSoft = PRESETS[1].shadowSoft,
        atmDensity = PRESETS[1].atmDensity,
        envReflect = 0.45,
        dofFar = 0.08,
        sunRays = 1.00,
        waterReflect = 0.58,
        cloudCover = 0.62,
        fogHaze = 1.00,
        starBoost = 1.00,
        features = {
            bloom = true,
            rays = true,
            color = true,
            atmo = true,
            shadows = true,
            reflect = true,
            aa = true,
            sunset = true,
            warmSunFixed = false,
            blueMoonFixed = false,
            nightVision = true,
        },
    }
end

local State = {
    enabled = false,
    desiredEnabled = true,
    mode = "Combat",
    hidden = false,
    future = false,
    ultraFuture = false,
    dlss5 = false,
    dlss5Preset = "Default",
    dlss5Strength = 0.75,
    dlss5Material = true,
    dlss5PbrReal = false,
    dlss5FullReflect = false,
    dlss5RayTrace = false,
    dlss5AiAuto = false,
    aiParticles = false,
    aiRimLight = false,
    fxGoldenHour = false,
    fxCyberNeon = false,
    fxSoftCinema = false,
    fxCrispHDR = false,
    fxCinema4K = false,
    fxAnime = false,
    fxPastel = false,
    fxNoir = false,
    masterIntensity = 1.0,
    skillFlashGuard = true,
    autoPlaceSave = true,
    showMiniHud = true,
    cloudPack = "Tự động",
    waterEnhance = true,
    showSun = true,
    showMoon = true,
    fxAutumn = false,
    fxOceanBlue = false,
    sharpBoost = false,
    nightBright = false,
    dlss5Lighting = true,
    lockVals = nil,
    Combat = makeModeSettings("Combat"),
    Scenery = makeModeSettings("Scenery"),
    fps = 0,
    ping = 0,
    ram = 0,
    skills = 0,
    fpsCustomActive = false,
    customFps = nil,
    exitReason = nil,
    gameName = tostring(game.Name),
    saveStatusUntil = 0,
    autoLoad = false,
    autoLoadGame = false,
    safeSky = false,
    autoTone = "Tự động",
    uiScaleMain = 1.1,
    dynamicTod = false,
    rimDof = false,
    smartWater = false,
    exposureGuard = false,
    smartSunRays = false,
    pbrPolish = false,
    aerialMist = false,
    cinematicVignette = false,
    lockClockTime = false,
    proClockTime = 14.0,
    proGradeOn = false,
    proFovOn = false,
    proFov = 70,
    proBright = 2.0,
    proExp = 0.0,
    proContrast = 0.0,
    proSat = 0.0,
    proBloom = 0.35,
    weatherType = "",
    lookLut = "",
    filmGrain = false,
    letterboxOn = false,
    motionBlurOn = false,
    volClouds = false,
    stormLightning = false,
    autumnLeaves = false,
    warmLantern = false,
    splitTone = "",
    proClarity = 0.0,
    chromaticOn = false,
    camRoll = 0,
    freecamOn = false,
    cleanPlayers = false,
    hideCoreGui = false,
    autoRealTimeCombo = false,
    moodPack = "",
    robloxGfxAuto = true,
    robloxGfxLevel = 5,
}
task.spawn(function()
    local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
    if ok and type(info) == "table" then
        if info.Name then State.gameName = info.Name end
        if info.Description then State.gameDesc = info.Description end
        if info.Genre then State.gameGenre = tostring(info.Genre) end
    end
end)

local LIGHT_PROPS = {
    "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ColorShift_Bottom",
    "ExposureCompensation", "GlobalShadows", "ShadowSoftness",
    "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
    "FogStart", "FogEnd", "FogColor",
}
local SKY_PROPS = { "StarCount", "CelestialBodiesShown", "SunAngularSize", "MoonAngularSize" }
local ATM_PROPS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }
local CLOUDS_PROPS = { "Cover", "Density", "Color", "Enabled" }
local TERRAIN_PROPS = { "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency", "Decoration", "WaterColor" }

local Orig = setmetatable({}, { __mode = "k" })
local Count = { changed = 0, up = 0, down = 0 }
local Fx = { muted = {}, atmOwn = false, terrainBacked = false, techOn = false, techOrig = nil }

local function setFpsTarget(fpsVal)
    if not HAS_FPSCAP then return end
    if fpsVal and tonumber(fpsVal) then
        local target = math.clamp(math.floor(tonumber(fpsVal)), CONFIG.FPS_MIN, CONFIG.FPS_MAX)
        if Fx.fpsTouched and Fx.lastFpsTarget == target then return end
        Fx.fpsTouched = true
        Fx.lastFpsTarget = target
        pcall(setfpscap, target)
    elseif Fx.fpsTouched then
        Fx.fpsTouched = false
        Fx.lastFpsTarget = nil
        pcall(setfpscap, ENV.Kato_OrigFps)
    end
end

local function applyCustomFps(fpsVal, enableCustom)
    if enableCustom and tonumber(fpsVal) then
        local v = math.clamp(math.floor(tonumber(fpsVal)), CONFIG.FPS_MIN, CONFIG.FPS_MAX)
        State.customFps = v
        State.fpsCustomActive = true
        setFpsTarget(v)
    else
        State.fpsCustomActive = false
        setFpsTarget(nil)
    end
end

local UserGameSettings = nil
pcall(function() UserGameSettings = UserSettings():GetService("UserGameSettings") end)

local function getPingMs()
    local ok, val = pcall(function()
        return Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
    end)
    if ok and tonumber(val) then
        return math.max(0, math.floor(tonumber(val) + 0.5))
    end
    local ok2, p = pcall(function() return LocalPlayer:GetNetworkPing() * 1000 end)
    if ok2 and tonumber(p) then
        return math.max(0, math.floor(tonumber(p) + 0.5))
    end
    return 0
end

local function syncRobloxGraphicsFromGame()
    if not UserGameSettings then return end
    pcall(function()
        local sq = UserGameSettings.SavedQualityLevel
        if sq == Enum.SavedQualitySetting.Automatic then
            State.robloxGfxAuto = true
        else
            local num = tonumber(tostring(sq.Name):match("%d+"))
            if num then
                State.robloxGfxAuto = false
                State.robloxGfxLevel = math.clamp(num, 1, 10)
            end
        end
    end)
end

local function applyRobloxGraphics(isAuto, level)
    State.robloxGfxAuto = isAuto and true or false
    if tonumber(level) then State.robloxGfxLevel = math.clamp(math.floor(tonumber(level)), 1, 10) end
    if UserGameSettings then
        pcall(function()
            if State.robloxGfxAuto then
                UserGameSettings.SavedQualityLevel = Enum.SavedQualitySetting.Automatic
            else
                UserGameSettings.SavedQualityLevel = Enum.SavedQualitySetting["QualityLevel" .. State.robloxGfxLevel]
            end
        end)
    end
    pcall(function()
        if State.robloxGfxAuto then
            settings().Rendering.QualityLevel = Enum.QualityLevel.Automatic
        else
            local lv = math.clamp(State.robloxGfxLevel * 2, 1, 21)
            if State.robloxGfxLevel == 10 then lv = 21 end
            settings().Rendering.QualityLevel = Enum.QualityLevel[("Level%02d"):format(lv)]
        end
    end)
end

local function floorColor(c, fl)
    return Color3.new(math.max(c.R, fl.R), math.max(c.G, fl.G), math.max(c.B, fl.B))
end

local function softenTransparency(inst, props, amount)
    local ok, seq = pcall(function() return inst.Transparency end)
    if not ok or typeof(seq) ~= "NumberSequence" then return end
    props.Transparency = seq
    local kps = {}
    for idx, kp in ipairs(seq.Keypoints) do
        local v = math.clamp(kp.Value + (1 - kp.Value) * amount, 0, 1)
        kps[idx] = NumberSequenceKeypoint.new(kp.Time, v, 0)
    end
    pcall(function() inst.Transparency = NumberSequence.new(kps) end)
end

local function rawGet(obj, name) return obj[name] end
local function rawSet(obj, name, value) obj[name] = value end

local function backup(obj, names)
    if not obj or Orig[obj] then return end
    local t = {}
    for _, n in ipairs(names) do
        local ok, v = pcall(rawGet, obj, n)
        if ok then t[n] = v end
    end
    Orig[obj] = t
end

local function restoreObj(obj)
    if not obj then return end
    local t = Orig[obj]
    if not t then return end
    for n, v in pairs(t) do
        pcall(rawSet, obj, n, v)
    end
end

local function put(obj, name, value)
    if not obj then return end
    local o = Orig[obj]
    local old = o and o[name]
    local okCur, cur = pcall(rawGet, obj, name)
    local needWrite = true
    if okCur then
        if typeof(value) == "number" and typeof(cur) == "number" then
            if math.abs(cur - value) < 0.001 then needWrite = false end
        elseif typeof(value) == "Color3" and typeof(cur) == "Color3" then
            if math.abs(cur.R - value.R) < 0.004 and math.abs(cur.G - value.G) < 0.004 and math.abs(cur.B - value.B) < 0.004 then
                needWrite = false
            end
        elseif cur == value then
            needWrite = false
        end
    end
    if needWrite then pcall(rawSet, obj, name, value) end
    if old ~= nil then
        if typeof(value) == "number" and typeof(old) == "number" then
            if value > old + 0.0001 then
                Count.up = Count.up + 1
                Count.changed = Count.changed + 1
            elseif value < old - 0.0001 then
                Count.down = Count.down + 1
                Count.changed = Count.changed + 1
            end
        elseif value ~= old then
            Count.changed = Count.changed + 1
        end
    end
end

local function ensure(key, class, name)
    local o = Fx[key]
    if o and o.Parent then return o end
    o = Instance.new(class)
    o.Name = name
    o.Parent = Lighting
    Fx[key] = o
    return o
end

local function ensureAtmosphere()
    if Fx.atm and Fx.atm.Parent then return end
    local existing = Lighting:FindFirstChildOfClass("Atmosphere")
    if existing then
        Fx.atm = existing
        Fx.atmOwn = existing.Name == "KATO_Atmosphere"
        if not Fx.atmOwn then backup(existing, ATM_PROPS) end
    else
        local a = Instance.new("Atmosphere")
        a.Name = "KATO_Atmosphere"
        a.Color = Color3.fromRGB(238, 240, 244)
        a.Decay = Color3.fromRGB(218, 222, 228)
        a.Parent = Lighting
        Fx.atm = a
        Fx.atmOwn = true
    end
end

local function makeFx()
    ensure("bloom", "BloomEffect", "KATO_Bloom")
    ensure("cc", "ColorCorrectionEffect", "KATO_Color")
    ensure("rays", "SunRaysEffect", "KATO_Rays")
    ensure("dof", "DepthOfFieldEffect", "KATO_AA_DOF")
    ensure("dlss5CC", "ColorCorrectionEffect", "KATO_DLSS5_CC")
end

local function destroyFx()
    for _, k in ipairs({ "bloom", "cc", "rays", "dof", "dlss5CC" }) do
        if Fx[k] then pcall(function() Fx[k]:Destroy() end) end
        Fx[k] = nil
    end
    if Fx.atm then
        if Fx.atmOwn then
            pcall(function() Fx.atm:Destroy() end)
        else
            restoreObj(Fx.atm)
        end
    end
    Fx.atm = nil
    Fx.atmOwn = false
end

local function muteBlur()
    if State.safeSky then return end
    for _, e in ipairs(Lighting:GetChildren()) do
        if (not e.Name:find("^KatoShader_")) and (((e:IsA("BlurEffect") or e:IsA("DepthOfFieldEffect")) and e.Name ~= "KATO_AA_DOF") or (e:IsA("BloomEffect") and e.Name ~= "KATO_Bloom") or (e:IsA("SunRaysEffect") and e.Name ~= "KATO_Rays")) then
            if not Orig[e] then backup(e, { "Enabled" }) end
            local trackedMute = false
            for _, m in ipairs(Fx.muted) do
                if m == e then trackedMute = true break end
            end
            if not trackedMute then Fx.muted[#Fx.muted + 1] = e end
            put(e, "Enabled", false)
        end
    end
end

local function forceFutureTechnology()
    local applied = false
    if type(sethiddenproperty) == "function" then
        local ok = pcall(function() sethiddenproperty(Lighting, "Technology", Enum.Technology.Future) end)
        if ok then applied = true end
    end
    if not applied and type(setfflag) == "function" then
        pcall(function() setfflag("DebugForceFutureIsBrightPhase3", "True") end)
        pcall(function() setfflag("RenderFIntDebugForceFutureIsBrightPhase", "3") end)
        applied = true
    end
    return applied
end

local function restoreTech()
    if Fx.techOn and Fx.techOrig ~= nil and type(sethiddenproperty) == "function" then
        pcall(function() sethiddenproperty(Lighting, "Technology", Fx.techOrig) end)
    end
    if Fx.techOn and type(setfflag) == "function" then
        pcall(function() setfflag("DebugForceFutureIsBrightPhase3", "False") end)
        pcall(function() setfflag("RenderFIntDebugForceFutureIsBrightPhase", "0") end)
    end

    if Fx.dlss5BounceLight then
        pcall(function() Fx.dlss5BounceLight:Destroy() end)
        Fx.dlss5BounceLight = nil
    end
    Fx.techOn = false
    if Fx.restoreFutureMapLights then pcall(Fx.restoreFutureMapLights) end
    Fx.techOrig = nil
end

local function applyTech()
    if State.enabled and (not State.safeSky) and (State.future or State.ultraFuture or (State.dlss5 and State.dlss5Lighting)) then
        if Fx.techOrig == nil and type(gethiddenproperty) == "function" then
            local ok, v = pcall(function() return gethiddenproperty(Lighting, "Technology") end)
            if ok and v ~= nil then Fx.techOrig = v end
        end
        if Fx.techOn then
            if type(gethiddenproperty) == "function" then
                local ok, curT = pcall(function() return gethiddenproperty(Lighting, "Technology") end)
                if ok and curT == Enum.Technology.Future then return end
            else
                return
            end
        end
        if forceFutureTechnology() then Fx.techOn = true end
        pcall(function() Lighting.GlobalShadows = true end)
    else
        restoreTech()
    end
end

Fx.futureLightOrig = Fx.futureLightOrig or {}
Fx.restoreFutureMapLights = function()
    for light, orig in pairs(Fx.futureLightOrig) do
        if light and light.Parent then
            pcall(function()
                if orig.Shadows ~= nil then light.Shadows = orig.Shadows end
                if orig.Brightness ~= nil then light.Brightness = orig.Brightness end
                if orig.Range ~= nil then light.Range = orig.Range end
            end)
        end
    end
    Fx.futureLightOrig = {}
end

Fx.futureLightToken = 0
Fx.applyFutureMapLights = function()
    Fx.futureLightToken = (Fx.futureLightToken or 0) + 1
    local myTok = Fx.futureLightToken
    if not (State.enabled and (not State.safeSky) and (State.future or State.ultraFuture)) then
        if next(Fx.futureLightOrig) ~= nil then Fx.restoreFutureMapLights() end
        return
    end
    local cam = workspace.CurrentCamera
    local camPos = cam and cam.CFrame.Position or Vector3.new(0, 0, 0)
    if Fx.lastFutureScanPos and (camPos - Fx.lastFutureScanPos).Magnitude < 35 and (os.clock() - (Fx.lastFutureScanAt or 0)) < 45 then
        return
    end
    Fx.lastFutureScanPos = camPos
    Fx.lastFutureScanAt = os.clock()
    local isUltra = (State.ultraFuture == true)
    local maxDist = isUltra and 360 or 220
    local maxLights = isUltra and 120 or 70
    local bMult = isUltra and 1.32 or 1.15
    local rMult = isUltra and 1.35 or 1.18
    local bCap = isUltra and 6.0 or 4.5
    local rCap = isUltra and 48 or 36
    local applied, checked = 0, 0
    local function handleLight(inst)
        if applied >= maxLights then return end
        if inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
            local p = inst.Parent
            local pos = nil
            if p and p:IsA("BasePart") then
                pos = p.Position
            elseif p and p:IsA("Attachment") then
                pos = p.WorldPosition
            end
            if pos and (pos - camPos).Magnitude <= maxDist then
                if not Fx.futureLightOrig[inst] then
                    Fx.futureLightOrig[inst] = {
                        Shadows = inst.Shadows,
                        Brightness = inst.Brightness,
                        Range = inst.Range,
                    }
                end
                local orig = Fx.futureLightOrig[inst]
                pcall(function()
                    if inst:IsA("PointLight") or inst:IsA("SpotLight") then
                        inst.Shadows = true
                    end
                    inst.Brightness = math.min(math.max(orig.Brightness, 0.1) * bMult, bCap)
                    inst.Range = math.min(math.max(orig.Range, 2) * rMult, rCap)
                end)
                applied = applied + 1
            end
        end
    end
    for _, ch in ipairs(workspace:GetChildren()) do
        if not alive or myTok ~= Fx.futureLightToken or applied >= maxLights then break end
        handleLight(ch)
        checked = checked + 1
        if ch:IsA("Model") or ch:IsA("Folder") or ch:IsA("BasePart") then
            for _, inst in ipairs(ch:GetDescendants()) do
                if not alive or myTok ~= Fx.futureLightToken or applied >= maxLights then break end
                handleLight(inst)
                checked = checked + 1
                if checked % 280 == 0 then task.wait() end
            end
        elseif checked % 280 == 0 then
            task.wait()
        end
    end
end

local function activeCfg()
    return State.mode == "Combat" and State.Combat or State.Scenery
end

local function currentPreset()
    if State.mode == "Combat" then return PRESETS.Combat end
    return PRESETS[State.Scenery.scenery]
end

local function computeTimeProfile()
    local clock = Lighting.ClockTime % 24
    local dayFactor = math.clamp(math.sin(math.clamp((clock - 5.5) / 13, 0, 1) * math.pi), 0, 1)
    local duskFactor = math.clamp(1 - math.abs(clock - 18.2) / 2.2, 0, 1) + math.clamp(1 - math.abs(clock - 5.8) / 2.0, 0, 1)
    duskFactor = math.clamp(duskFactor, 0, 1)
    local nightFactor = math.clamp(1 - dayFactor - duskFactor * 0.45, 0, 1)
    return dayFactor, duskFactor, nightFactor
end

local SunsetScan = {
    scanning = false,
    done = false,
    tier = 0,
    startTime = 0,
    elapsed = 0,
    duration = 4,
    token = 0,
    lastClock = nil,
    lastSunY = nil,
    clockDelta = 0,
    sunDelta = 0,
}

local function getSunDir() return Lighting:GetSunDirection() end

local function startSunsetScan()
    SunsetScan.token = SunsetScan.token + 1
    local myToken = SunsetScan.token
    SunsetScan.scanning = true
    SunsetScan.done = false
    SunsetScan.tier = 0
    SunsetScan.startTime = tick()
    SunsetScan.elapsed = 0
    SunsetScan.clockDelta = 0
    SunsetScan.sunDelta = 0
    SunsetScan.lastClock = Lighting.ClockTime % 24
    local okS0, s0 = pcall(getSunDir)
    SunsetScan.lastSunY = (okS0 and typeof(s0) == "Vector3") and s0.Y or nil
    task.spawn(function()
        while alive and myToken == SunsetScan.token and SunsetScan.scanning do
            task.wait(1.0)
            if not alive or myToken ~= SunsetScan.token or not SunsetScan.scanning then break end
            local curClock = Lighting.ClockTime % 24
            if SunsetScan.lastClock ~= nil then
                local d = math.abs(curClock - SunsetScan.lastClock)
                if d > 12 then d = 24 - d end
                SunsetScan.clockDelta = SunsetScan.clockDelta + d
            end
            SunsetScan.lastClock = curClock
            local okS, sd = pcall(getSunDir)
            if okS and typeof(sd) == "Vector3" then
                if SunsetScan.lastSunY ~= nil then SunsetScan.sunDelta = SunsetScan.sunDelta + math.abs(sd.Y - SunsetScan.lastSunY) end
                SunsetScan.lastSunY = sd.Y
            end
            SunsetScan.elapsed = tick() - SunsetScan.startTime
            if SunsetScan.elapsed >= SunsetScan.duration then
                SunsetScan.scanning = false
                SunsetScan.done = true
                if SunsetScan.clockDelta >= 0.005 or SunsetScan.sunDelta >= 0.002 then
                    SunsetScan.tier = 2
                else
                    SunsetScan.tier = 1
                end
                if State.enabled then pcall(applyAll) end
                if refreshUI then pcall(refreshUI) end
                break
            end
        end
    end)
end

local function computeSunsetFactor()
    local clock = Lighting.ClockTime % 24
    local morning = math.clamp(1 - math.abs(clock - 6.35) / 2.25, 0, 1)
    local evening = math.clamp(1 - math.abs(clock - 17.75) / 2.35, 0, 1)
    local isRise = morning > evening
    local timeFactor = isRise and morning or evening
    local okSun, sunDir = pcall(getSunDir)
    if okSun and typeof(sunDir) == "Vector3" then
        local inWindow = (isRise and clock >= 4.2 and clock <= 9.2) or ((not isRise) and clock >= 15.0 and clock <= 20.4)
        if inWindow then
            local elev = math.clamp(1 - math.abs(sunDir.Y - 0.09) / 0.44, 0, 1)
            timeFactor = math.clamp(timeFactor * 0.68 + elev * 0.52, 0, 1)
        end
    end
    return math.clamp(timeFactor, 0, 1), isRise
end

local function getDefaultBrightOffset()
    local dayFactor, _, nightFactor = computeTimeProfile()
    local total = dayFactor + nightFactor
    if total <= 0.001 then
        return (CONFIG.DAY_BRIGHT_DEFAULT + CONFIG.NIGHT_BRIGHT_DEFAULT) * 0.5
    end
    local val = (CONFIG.DAY_BRIGHT_DEFAULT * dayFactor + CONFIG.NIGHT_BRIGHT_DEFAULT * nightFactor) / total
    return math.floor(val * 100 + 0.5) / 100
end

local function getEffectiveBright(cfg)
    if cfg.brightAuto then
        local autoVal = getDefaultBrightOffset()
        cfg.bright = autoVal
        return autoVal
    end
    return cfg.bright
end

local function getFirstPersonFactor()
    local cam = workspace.CurrentCamera
    local char = LocalPlayer.Character
    local head = char and (char:FindFirstChild("Head") or char:FindFirstChild("HumanoidRootPart"))
    if not cam or not head then return 0, false, 18 end
    local dist = (cam.CFrame.Position - head.Position).Magnitude
    if State.mode ~= "Scenery" then return 0, false, dist end
    local isFirstPerson = dist <= 1.85
    local level = State.Scenery.scenery
    local realism = (level == 1 and 0.85) or (level == 2 and 0.96) or 1.12
    if isFirstPerson then
        return realism, true, dist
    end
    local blend = (1 - math.clamp((dist - 1.85) / 4.8, 0, 1)) * 0.42
    return realism * blend, false, dist
end

local function computeAutoFog(p, baseDensity, fpFactor, sunsetFactor, sceneLevel)
    local dayFactor, duskFactor, nightFactor = computeTimeProfile()
    local levelWeight = 0.72 + (sceneLevel or 1) * 0.18
    local cam = workspace.CurrentCamera
    local camY = (cam and cam.CFrame) and cam.CFrame.Position.Y or 25
    local altFactor = 1 - math.clamp((camY - 15) / 220, 0, 0.28)
    local fogColor = Color3.fromRGB(214, 228, 246)
        :Lerp(Color3.fromRGB(220, 236, 252), dayFactor)
        :Lerp(Color3.fromRGB(252, 226, 202), math.clamp(sunsetFactor * 0.34 * levelWeight, 0, 0.42))
        :Lerp(Color3.fromRGB(24, 44, 98), math.clamp(nightFactor * 0.88, 0, 0.92))
    fogColor = floorColor(fogColor, Color3.fromRGB(206, 224, 246):Lerp(Color3.fromRGB(20, 36, 82), nightFactor))
    local decayColor = Color3.fromRGB(232, 236, 244)
        :Lerp(Color3.fromRGB(246, 242, 232), dayFactor)
        :Lerp(Color3.fromRGB(248, 214, 186), math.clamp(sunsetFactor * 0.32 * levelWeight, 0, 0.40))
        :Lerp(Color3.fromRGB(14, 26, 68), math.clamp(nightFactor * 0.88, 0, 0.92))
    decayColor = floorColor(decayColor, Color3.fromRGB(216, 222, 232):Lerp(Color3.fromRGB(12, 22, 56), nightFactor))
    if fpFactor and fpFactor > 0 then
        fogColor = fogColor:Lerp(Color3.fromRGB(234, 244, 255), 0.10 * fpFactor)
        decayColor = decayColor:Lerp(Color3.fromRGB(246, 242, 234), 0.10 * fpFactor)
    end
    if baseDensity <= 0.005 then
        return 0, 0, fogColor, decayColor
    end
    local fogRaw = math.clamp(baseDensity / 1.5, 0, 1)
    local density = math.clamp((0.12 + fogRaw * 0.68 + nightFactor * 0.02 + duskFactor * 0.015 + sunsetFactor * 0.02) * altFactor, 0, 0.85)
    local haze = math.clamp((0.85 + fogRaw * 2.40 + nightFactor * 0.15 + sunsetFactor * 0.18 * levelWeight) * altFactor, 0.25, 3.6)
    if fpFactor and fpFactor > 0 then haze = haze * (1 + 0.08 * fpFactor) end
    return density, haze, fogColor, decayColor
end

local calibrateAiMapBaseline
local function applyAll(fromUserAction)
    if not State.enabled or not alive then return end
    if fromUserAction ~= false then Fx.dlss5SnapExposure = true end
    Count.changed, Count.up, Count.down = 0, 0, 0
    local cfg = activeCfg()
    local p = currentPreset()
    local f = cfg.features
    local combat = State.mode == "Combat"
    local dayFactor, duskFactor, nightFactor = computeTimeProfile()
    local fpFactor, isFirstPerson, camDist = getFirstPersonFactor()
    local closeZoom = math.clamp((12 - (camDist or 18)) / 10, 0, 1)
    local rawSunset, isSunrise = computeSunsetFactor()
    local warmSunFixed = f.warmSunFixed
    local blueMoonFixed = f.blueMoonFixed
    local warmSunFactor = warmSunFixed and 0.95 or 0
    local sunsetFactor = (f.sunset and (not blueMoonFixed)) and rawSunset or 0
    local sunGlow = math.max(sunsetFactor, warmSunFactor)
    local effNight = warmSunFixed and (nightFactor * 0.15) or nightFactor
    local blueMoonFactor = blueMoonFixed and 0.90 or 0
    local sceneLevel = State.Scenery.scenery
    local sceneSunsetMult = (sceneLevel == 1 and 0.78) or (sceneLevel == 2 and 1.00) or 1.24
    local futureBoost = 0
    if State.ultraFuture then
        futureBoost = 2.00
    elseif State.future then
        futureBoost = combat and 0.35 or ((sceneLevel == 1 and 0.42) or (sceneLevel == 2 and 0.50) or 0.70)
    end
    local futureMult = 1 + futureBoost
    local effBright = getEffectiveBright(cfg)
    local b = p.bright + effBright
    local e = p.exposure + effBright * 0.5
    local contrastVal = p.contrast + cfg.contrast
    local satVal = p.sat + cfg.vibrance
    local bloomInt = p.bloom
    local bloomThrVal = p.bloomThr
    local raysInt = p.rays
    local ambMixVal = p.ambMix
    local warmMixVal = p.warmMix
    local nightClear = f.nightVision and nightFactor or 0
    local cNightB = combat and math.clamp(tonumber(cfg.nightBoost) or 0, -0.30, 0.50) or 0
    local cSharpDelta = combat and (math.clamp(tonumber(cfg.sharpness) or 1.0, 0.50, 1.80) - 1.0) or 0
    local cBloomCap = combat and math.clamp(tonumber(cfg.bloomCap) or 0.28, 0.05, 0.60) or 0.34
    local sRayMult = (not combat) and math.clamp(tonumber(cfg.sunRays) or 1.0, 0, 2.5) or 1.0
    local sWaterRef = (not combat) and math.clamp(tonumber(cfg.waterReflect) or 0.70, 0, 1) or nil
    local sCloudCov = (not combat) and math.clamp(tonumber(cfg.cloudCover) or 0.62, 0, 1) or nil
    local sFogHaze = (not combat) and math.clamp(tonumber(cfg.fogHaze) or 1.0, 0, 2.5) or 1.0
    local sStarBoost = (not combat) and math.clamp(tonumber(cfg.starBoost) or 1.0, 0.2, 2.5) or 1.0
    if combat then
        b = b + dayFactor * 0.04 + nightFactor * (f.nightVision and 0.08 or -0.02) - duskFactor * 0.02 + sunsetFactor * 0.06
        e = e + dayFactor * 0.01 + nightClear * 0.14 + sunsetFactor * 0.02
        contrastVal = contrastVal + nightFactor * 0.04 + sunsetFactor * 0.03
        satVal = satVal + dayFactor * 0.03 + nightFactor * 0.05 + sunsetFactor * 0.09
        bloomInt = math.clamp(bloomInt + nightFactor * 0.02 + sunsetFactor * 0.04, 0.05, cBloomCap)
        bloomThrVal = math.max(1.10, bloomThrVal - nightFactor * 0.06 - sunsetFactor * 0.05 - math.max(0, cBloomCap - 0.28) * 1.40)
        raysInt = math.max(raysInt * math.clamp(dayFactor + duskFactor * 0.55, 0.18, 1), sunsetFactor * 0.11)
        ambMixVal = math.clamp(ambMixVal + nightFactor * (f.nightVision and 0.26 or 0.06) + sunsetFactor * 0.10, 0, 0.62)
        warmMixVal = math.clamp(warmMixVal + sunsetFactor * 0.28, 0, 0.68)
    else
        b = b + nightFactor * (f.nightVision and 0.05 or -0.06) + duskFactor * 0.18 + sunsetFactor * 0.08 * sceneSunsetMult
        e = e + nightClear * 0.10 - (f.nightVision and 0 or nightFactor * 0.02) + duskFactor * 0.14 + sunsetFactor * 0.02 * sceneSunsetMult
        contrastVal = contrastVal + nightFactor * 0.04 + duskFactor * 0.02 + sunsetFactor * 0.03 * sceneSunsetMult + fpFactor * 0.05
        satVal = satVal + duskFactor * 0.04 + nightFactor * 0.04 + sunsetFactor * 0.11 * sceneSunsetMult + fpFactor * 0.07
        bloomInt = math.clamp(bloomInt + nightFactor * 0.03 + sunsetFactor * 0.05 * sceneSunsetMult + fpFactor * 0.02, 0.08, 0.34)
        bloomThrVal = math.max(1.36, bloomThrVal - nightFactor * 0.08 - sunsetFactor * 0.06 * sceneSunsetMult)
        raysInt = math.max(
            raysInt * math.clamp(dayFactor + duskFactor * 0.55, 0.18, 1) * (1 + fpFactor * 0.18),
            sunsetFactor * (0.09 + 0.05 * sceneLevel)
        ) * sRayMult
        ambMixVal = math.clamp(ambMixVal + nightFactor * (f.nightVision and 0.28 or 0.05) + sunsetFactor * 0.14 * sceneSunsetMult, 0, 0.68)
        warmMixVal = math.clamp(warmMixVal + duskFactor * 0.10 + sunsetFactor * 0.34 * sceneSunsetMult + fpFactor * 0.05, 0, 0.80)
    end
    if futureBoost > 0 then
        local fbEff = math.min(futureBoost, 2.00)
        if State.ultraFuture then
            b = math.clamp(b * 1.12 + 0.10, -0.5, 0.95)
            e = math.clamp(e + 0.05, -0.8, 0.55)
            contrastVal = math.clamp(contrastVal + 0.18, -0.4, 0.44)
            satVal = math.clamp(satVal + 0.16, -0.4, 0.48)
            bloomInt = math.clamp(bloomInt * 1.50, 0.12, 0.38)
            bloomThrVal = math.max(1.25, bloomThrVal - 0.20)
            raysInt = math.min(raysInt * 1.65, 0.26)
            ambMixVal = math.clamp(ambMixVal * 1.45, 0, 0.85)
            warmMixVal = math.clamp(warmMixVal * 1.38, 0, 0.86)
        else
            b = b * (1 + fbEff * 0.08) + fbEff * 0.10
            e = e + fbEff * 0.04
            contrastVal = contrastVal + fbEff * 0.14
            satVal = satVal + fbEff * 0.11
            bloomInt = math.clamp(bloomInt * (1 + fbEff * 0.55), 0.10, 0.46)
            bloomThrVal = math.max(1.12, bloomThrVal - fbEff * 0.14)
            raysInt = raysInt * (1 + fbEff * 0.65)
            ambMixVal = math.clamp(ambMixVal * futureMult, 0, 0.88)
            warmMixVal = math.clamp(warmMixVal * futureMult, 0, 0.92)
        end
    end
    local dlss5Boost = (State.dlss5 and State.dlss5Lighting) and math.clamp(State.dlss5Strength or 0.75, 0.1, 1) or 0
    local dlss5Mode = State.dlss5Preset or "Default"
    local d5Indoor = 0
    local d5FpsScale = 1
    local aiWater = 0
    local aiBright = 0
    local aiFoliage = 0
    local aiFocus = 120
    local aiAlt = 0
    local aiSunElev = 0.5
    local aiFlash = 0
    local aiSubmerged = 0
    do
        local cam = workspace.CurrentCamera
        local terr = workspace:FindFirstChildOfClass("Terrain")
        if cam and terr then
            local cp = cam.CFrame.Position
            local okV, mats = pcall(function()
                return terr:ReadVoxels(Region3.new(Vector3.new(cp.X - 2, cp.Y - 2, cp.Z - 2), Vector3.new(cp.X + 2, cp.Y + 2, cp.Z + 2)):ExpandToGrid(4), 4)
            end)
            if okV and type(mats) == "table" and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water then
                aiSubmerged = 1
            end
        end
    end
    local aiMapType = "Balanced"
    if dlss5Boost > 0 then
        if State.dlss5AiAuto then
            if not Fx.dlss5ProbedOnce then Fx.dlss5Probe(combat and 42 or 38) end
            d5Indoor = Fx.dlss5Indoor or 0
            aiWater = Fx.aiWater or 0
            aiBright = Fx.aiBrightSurface or 0
            aiFoliage = Fx.aiFoliage or 0
            aiFocus = Fx.aiFocusDist or 120
            aiAlt = Fx.aiAltFactor or 0
            aiSunElev = Fx.aiSunElev or 0.5
            aiFlash = Fx.aiSkillFlash or 0
            aiSubmerged = math.max(aiSubmerged, Fx.aiSubmerged or 0)
            aiMapType = Fx.aiMapType or "Balanced"
        else
            Fx.aiMapType = calibrateAiMapBaseline()
            local okS, sd = pcall(getSunDir)
            if okS and typeof(sd) == "Vector3" then Fx.aiSunElev = math.clamp(sd.Y, 0, 1) end
            aiSunElev = Fx.aiSunElev or 0.5
            aiMapType = Fx.aiMapType or "Balanced"
        end
        local sunDot = 0
        d5FpsScale = Fx.dlss5FpsScale or 1
        local dp = (dlss5Mode == "Natural" and {1.25,1.58,0.16,0.16, 0.14,0.18,0.08, 0.10,0.04, 0.70,0,0.06,0.15, 1.82,0.18, 0.10, 0.42,0.90, 0.25,0.72})
            or (dlss5Mode == "Balance" and {1.30,1.68,0.19,0.18, 0.16,0.20,0.13, combat and 0.14 or 0.18,0.04, 0.76,0.02,0.07,combat and 0.16 or 0.20, 1.76,0.14, 0.19, 0.54,0.92, 0.28,0.72})
            or (dlss5Mode == "Cinematic" and {1.35,1.76,0.22,0.20, 0.18,0.22,0.18, combat and 0.16 or 0.20,0.06, 0.80,0.04,0.08,combat and 0.18 or 0.22, 1.72,0.12, 0.25, 0.60,0.94, 0.30,0.70})
            or {1.30,1.66,0.18,0.18, 0.16,0.20,0.14, combat and 0.14 or 0.17,0.05, 0.75,0.03,0.07,combat and 0.16 or 0.19, 1.76,0.15, 0.18, 0.52,0.92, 0.28,0.72}
        local nBDelta = (combat or f.nightVision) and (nightFactor * 0.04) or (-nightFactor * 0.08 * (1 - d5Indoor * 0.85))
        local nEDelta = (combat or f.nightVision) and (-nightFactor * 0.02) or (-nightFactor * 0.03 * (1 - d5Indoor * 0.90))
        b = math.clamp(b, dp[1], dp[2]) + dlss5Boost * (d5Indoor * dp[3] + nBDelta)
        e = e + dlss5Boost * (d5Indoor * (dp[5] + 0.14) + nEDelta - dp[7] * dayFactor * (1 - d5Indoor * 0.80))
        contrastVal = contrastVal + dlss5Boost * dp[8]
        satVal = satVal - dlss5Boost * dp[9]
        bloomInt = math.clamp(bloomInt * dp[10] + dlss5Boost * dp[11], dp[12], dp[13])
        bloomThrVal = math.max(dp[14], bloomThrVal + dlss5Boost * dp[15])
        raysInt = (raysInt * (1 + dlss5Boost * dp[16])) * (1 - d5Indoor * 0.65)
        ambMixVal = math.clamp(ambMixVal + dlss5Boost * (dp[17] + d5Indoor * 0.14), 0, dp[18])
        warmMixVal = math.clamp(warmMixVal * (1 - dlss5Boost * dp[19] * (1 - sunGlow * 0.88)), 0, dp[20])
    end
    local rtBlocked = (dlss5Boost > 0 and State.dlss5AiAuto and State.dlss5RayTrace) and (Fx.rtSunBlocked or 0) or 0
    local rtBounce = (dlss5Boost > 0 and State.dlss5AiAuto and State.dlss5RayTrace) and Fx.rtBounceColor or nil
    if State.dlss5AiAuto and closeZoom > 0 then
        b = b + closeZoom * 0.04
        e = e + closeZoom * 0.05
    end
    if dlss5Boost > 0 then
        e = e - aiBright * 0.16 * dlss5Boost + aiFoliage * 0.03 * dlss5Boost + rtBlocked * 0.04 * dlss5Boost
        if aiMapType == "Dark" then
            b = b + 0.14 * dlss5Boost
            e = e + 0.12 * dlss5Boost
        elseif aiMapType == "Bright" and d5Indoor < 0.25 then
            e = e - 0.10 * dlss5Boost
            bloomThrVal = bloomThrVal + 0.14 * dlss5Boost
        end
        if aiSubmerged > 0.5 then
            e = e + 0.12
            satVal = satVal + 0.06
        end
        bloomThrVal = math.max(bloomThrVal, 2.55 + aiBright * 0.35 * dlss5Boost + aiFlash * 0.35)
        if aiFlash > 0 then bloomInt = bloomInt * (1 - aiFlash * 0.24) end
        contrastVal = contrastVal + aiBright * 0.08 * dlss5Boost + aiFoliage * 0.04 * dlss5Boost + aiWater * 0.03 * dlss5Boost - closeZoom * 0.06 * dlss5Boost - d5Indoor * 0.24 * dlss5Boost
        if rtBlocked > 0.5 then raysInt = raysInt * 0.30 end
    end
    if combat and cfg.lock then
        if not State.lockVals then State.lockVals = { b = b, e = e, clock = Lighting.ClockTime } end
        b, e = State.lockVals.b, State.lockVals.e
    end
    makeFx()
    local minBrightFloor = (f.nightVision and (1.20 + d5Indoor * 0.16) or (combat and 0.96 or (0.94 + d5Indoor * 0.18))) + duskFactor * 0.18
    local targetB = math.max(b, minBrightFloor)
    local clampedB = math.clamp(targetB, 0.65, 3.2)
    Fx.lastAppliedBright = clampedB
    Fx.lastAppliedClock = Lighting.ClockTime
    local nightFloorE = f.nightVision and (-0.08 + d5Indoor * 0.14) or (combat and -0.24 or (-0.22 + d5Indoor * 0.20))
    local targetExp = math.clamp(math.max(e, nightFloorE * nightFactor), -0.85, 0.95)
    Fx.aiTargetExposure = targetExp
    local o = Orig[Lighting]
    if not State.safeSky then
        put(Lighting, "Brightness", clampedB)
        if not (State.dlss5 and State.dlss5Lighting and not (combat and cfg.lock)) then
            put(Lighting, "ExposureCompensation", targetExp)
        elseif Fx.dlss5SnapExposure or not Fx.dlss5ProbedOnce then
            Fx.dlss5SnapExposure = false
            put(Lighting, "ExposureCompensation", targetExp)
        end
    end
    if o and not State.safeSky then
        local nightAmb = f.nightVision
            and Color3.fromRGB(88, 112, 166)
            or (combat and Color3.fromRGB(60, 78, 122) or Color3.fromRGB(54, 72, 118))
        local sunsetAmb = isSunrise and Color3.fromRGB(178, 142, 138) or Color3.fromRGB(122, 104, 134)
        local dayAmb = combat and Color3.fromRGB(146, 144, 140) or p.ambient
        local targetAmb = dayAmb:Lerp(nightAmb, effNight * (f.nightVision and 0.72 or (combat and 0.45 or 0.58)))
        if sunGlow > 0.03 then
            local ambSunsetWeight = combat and math.clamp(warmSunFactor * 0.48 + sunsetFactor * 0.34, 0, 0.72) or math.clamp(warmSunFactor * 0.48 + sunsetFactor * 0.52 * sceneSunsetMult, 0, 0.72)
            targetAmb = targetAmb:Lerp(sunsetAmb, ambSunsetWeight)
        elseif blueMoonFactor > 0.03 then
            targetAmb = targetAmb:Lerp(Color3.fromRGB(118, 168, 242), blueMoonFactor * (combat and 0.34 or 0.54))
        end
        local ambFloor = f.nightVision
            and (combat
                and Color3.fromRGB(114, 122, 140):Lerp(Color3.fromRGB(78, 92, 126), nightFactor)
                or Color3.fromRGB(68, 78, 100):Lerp(Color3.fromRGB(78, 92, 126), nightFactor))
            or (combat
                and Color3.fromRGB(122, 128, 140):Lerp(Color3.fromRGB(72, 82, 106), nightFactor)
                or Color3.fromRGB(102, 110, 124):Lerp(Color3.fromRGB(68, 78, 104), nightFactor))
        local targetOutAmb = targetAmb
        if dlss5Boost > 0 then
            local nightAmbLift = Color3.fromRGB(40, 56, 102)
            local nightOutLift = Color3.fromRGB(56, 82, 146)
            if dlss5Mode == "Cinematic" then
                local cAmb = Color3.fromRGB(122, 120, 118):Lerp(nightAmbLift, nightFactor * 0.46)
                local cOut = Color3.fromRGB(160, 159, 156):Lerp(nightOutLift, nightFactor * 0.40)
                targetAmb = targetAmb:Lerp(cAmb, 0.30 * dlss5Boost)
                targetOutAmb = targetOutAmb:Lerp(cOut, 0.22 * dlss5Boost)
            elseif dlss5Mode == "Balance" then
                local bAmb = Color3.fromRGB(128, 126, 122):Lerp(nightAmbLift, nightFactor * 0.45)
                local bOut = Color3.fromRGB(168, 166, 162):Lerp(nightOutLift, nightFactor * 0.38)
                targetAmb = targetAmb:Lerp(bAmb, 0.26 * dlss5Boost)
                targetOutAmb = targetOutAmb:Lerp(bOut, 0.20 * dlss5Boost)
            elseif dlss5Mode == "Natural" then
                local nAmb = Color3.fromRGB(132, 130, 126):Lerp(nightAmbLift, nightFactor * 0.42)
                local nOut = Color3.fromRGB(174, 172, 168):Lerp(nightOutLift, nightFactor * 0.34)
                targetAmb = targetAmb:Lerp(nAmb, 0.22 * dlss5Boost)
                targetOutAmb = targetOutAmb:Lerp(nOut, 0.18 * dlss5Boost)
            else
                local dAmb = Color3.fromRGB(126, 124, 120):Lerp(nightAmbLift, nightFactor * 0.45)
                local dOut = Color3.fromRGB(166, 164, 160):Lerp(nightOutLift, nightFactor * 0.38)
                targetAmb = targetAmb:Lerp(dAmb, 0.26 * dlss5Boost)
                targetOutAmb = targetOutAmb:Lerp(dOut, 0.20 * dlss5Boost)
            end
            if d5Indoor > 0 and (f.nightVision or State.nightBright) then
                local inLift = Color3.fromRGB(108, 114, 128)
                targetAmb = targetAmb:Lerp(inLift, math.clamp(d5Indoor * 0.24 * dlss5Boost, 0, 0.28))
                targetOutAmb = targetOutAmb:Lerp(Color3.fromRGB(112, 118, 132), math.clamp(d5Indoor * 0.16 * dlss5Boost, 0, 0.20))
                ambFloor = ambFloor:Lerp(Color3.fromRGB(72, 78, 92), math.clamp(d5Indoor * 0.25 * dlss5Boost, 0, 0.30))
            end
        end
        if duskFactor > 0.05 then
            ambFloor = ambFloor:Lerp(Color3.fromRGB(108, 102, 124), math.clamp(duskFactor * 0.75, 0, 0.85))
        end
        local isGameDark = (aiSubmerged <= 0.5) and (o.Ambient and ((o.Ambient.R + o.Ambient.G + o.Ambient.B) / 3 < 0.22))
        local transAmbFloor = isGameDark
            and Color3.fromRGB(18, 22, 30):Lerp(Color3.fromRGB(12, 16, 26), nightFactor)
            or Color3.fromRGB(96, 104, 120):Lerp(Color3.fromRGB(108, 102, 122), duskFactor):Lerp(Color3.fromRGB(48, 62, 98), nightFactor)
        local transOutFloor = isGameDark
            and Color3.fromRGB(26, 30, 42):Lerp(Color3.fromRGB(16, 22, 36), nightFactor)
            or Color3.fromRGB(116, 126, 142):Lerp(Color3.fromRGB(128, 122, 142), duskFactor):Lerp(Color3.fromRGB(58, 74, 114), nightFactor)
        if isGameDark and not f.nightVision and not State.nightBright then
            ambFloor = Color3.fromRGB(18, 22, 30)
        end
        if o.Ambient then
            local baseAmb = floorColor(o.Ambient, transAmbFloor)
            local effAmbMix = (d5Indoor > 0 and (f.nightVision or State.nightBright) and dlss5Boost > 0) and math.max(ambMixVal, math.clamp(d5Indoor * 0.28 * dlss5Boost, 0, 0.34)) or ambMixVal
            local finalAmb = floorColor(baseAmb:Lerp(targetAmb, effAmbMix), ambFloor)
            if State.fxGoldenHour then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(255, 196, 126), 0.36)
            elseif State.fxCyberNeon then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(76, 98, 178), 0.46)
            elseif State.fxSoftCinema then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(148, 140, 134), 0.40)
            elseif State.fxCrispHDR then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(132, 148, 174), 0.22)
            elseif State.fxCinema4K then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(108, 148, 160), 0.26)
            elseif State.fxAnime then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(142, 186, 224), 0.26)
            elseif State.fxPastel then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(196, 186, 206), 0.34)
            elseif State.fxNoir then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(118, 122, 128), 0.42)
            end
            local _tAmb = State.autoTone or "Tự động"
            if _tAmb == "Ấm áp" then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(255, 224, 184), 0.14)
            elseif _tAmb == "Lạnh sâu" then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(126, 154, 198), 0.18)
            elseif _tAmb == "Trong trẻo" then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(228, 238, 248), 0.12)
            elseif _tAmb == "Rực rỡ" then
                finalAmb = finalAmb:Lerp(Color3.fromRGB(252, 242, 232), 0.08)
            end
            Fx.lastAppliedAmb = finalAmb
            put(Lighting, "Ambient", finalAmb)
        end
        if o.OutdoorAmbient then
            local baseOut = floorColor(o.OutdoorAmbient, transOutFloor)
            local outCol = baseOut:Lerp(targetOutAmb, ambMixVal)
            if rtBounce then outCol = outCol:Lerp(rtBounce, 0.18 * dlss5Boost) end
            local finalOut = floorColor(outCol, ambFloor)
            if State.fxGoldenHour then
                finalOut = finalOut:Lerp(Color3.fromRGB(255, 206, 138), 0.40)
            elseif State.fxCyberNeon then
                finalOut = finalOut:Lerp(Color3.fromRGB(96, 138, 224), 0.46)
            elseif State.fxSoftCinema then
                finalOut = finalOut:Lerp(Color3.fromRGB(156, 148, 140), 0.38)
            elseif State.fxCrispHDR then
                finalOut = finalOut:Lerp(Color3.fromRGB(118, 140, 172), 0.30)
            elseif State.fxCinema4K then
                finalOut = finalOut:Lerp(Color3.fromRGB(162, 174, 182), 0.24)
            elseif State.fxAnime then
                finalOut = finalOut:Lerp(Color3.fromRGB(186, 214, 240), 0.28)
            elseif State.fxPastel then
                finalOut = finalOut:Lerp(Color3.fromRGB(224, 214, 228), 0.36)
            elseif State.fxNoir then
                finalOut = finalOut:Lerp(Color3.fromRGB(152, 156, 162), 0.45)
            end
            local _tOut = State.autoTone or "Tự động"
            if _tOut == "Ấm áp" then
                finalOut = finalOut:Lerp(Color3.fromRGB(255, 228, 192), 0.18)
            elseif _tOut == "Lạnh sâu" then
                finalOut = finalOut:Lerp(Color3.fromRGB(148, 178, 222), 0.22)
            elseif _tOut == "Trong trẻo" then
                finalOut = finalOut:Lerp(Color3.fromRGB(236, 244, 252), 0.14)
            elseif _tOut == "Rực rỡ" then
                finalOut = finalOut:Lerp(Color3.fromRGB(254, 246, 236), 0.10)
            end
            if State.nightBright and nightFactor > 0.15 then finalOut = finalOut:Lerp(Color3.fromRGB(168, 174, 188), math.clamp(nightFactor * 0.48, 0, 0.48)) end
            put(Lighting, "OutdoorAmbient", finalOut)
        end
        if o.ColorShift_Top then
            local nightShift = combat and Color3.fromRGB(116, 158, 240) or Color3.fromRGB(108, 148, 232)
            local sunsetShift = isSunrise and Color3.fromRGB(255, 174, 118) or Color3.fromRGB(255, 142, 86)
            local sunShift = p.warm
                :Lerp(p.sunGold or p.warm, (not combat and f.rays) and (0.42 * math.clamp(dayFactor + duskFactor, 0, 1)) or 0.14)
                :Lerp(nightShift, (not combat) and (effNight * 0.45) or (effNight * 0.34))
            if sunGlow > 0.03 then
                local topWeight = combat and (sunGlow * (warmSunFixed and 0.86 or 0.68)) or math.clamp(sunGlow * (0.66 + 0.14 * sceneLevel), 0, 0.95)
                sunShift = sunShift:Lerp(sunsetShift, topWeight)
            elseif blueMoonFactor > 0.03 then
                sunShift = sunShift:Lerp(Color3.fromRGB(108, 172, 255), blueMoonFactor * (combat and 0.62 or 0.85))
            end
            local shiftMix = sunGlow > 0.03 and math.max(warmMixVal, combat and (sunGlow * (warmSunFixed and 0.78 or 0.58)) or (sunGlow * 0.78)) or warmMixVal
            local topCol = sunGlow > 0.03 and sunShift:Lerp(o.ColorShift_Top, 1 - math.clamp(shiftMix, 0, 0.92)) or o.ColorShift_Top:Lerp(sunShift, warmMixVal)
            if dlss5Boost > 0 and sunsetFactor <= 0.03 then
                local keyCol = (nightFactor > 0.35)
                    and (State.sightsee and Color3.fromRGB(136, 178, 250) or Color3.fromRGB(146, 182, 248))
                    or (State.sightsee and Color3.fromRGB(255, 236, 204) or Color3.fromRGB(255, 244, 218))
                topCol = topCol:Lerp(keyCol, (State.sightsee and 0.30 or 0.24) * dlss5Boost)
            end
            if State.fxGoldenHour then
                topCol = topCol:Lerp(Color3.fromRGB(255, 170, 92), 0.62)
            elseif State.fxCyberNeon then
                topCol = topCol:Lerp(Color3.fromRGB(110, 210, 255), 0.68)
            elseif State.fxSoftCinema then
                topCol = topCol:Lerp(Color3.fromRGB(242, 226, 206), 0.45)
            elseif State.fxCrispHDR then
                topCol = topCol:Lerp(Color3.fromRGB(255, 255, 255), 0.60)
            elseif State.fxCinema4K then
                topCol = topCol:Lerp(Color3.fromRGB(255, 232, 198), 0.44)
            elseif State.fxAnime then
                topCol = topCol:Lerp(Color3.fromRGB(242, 248, 255), 0.46)
            elseif State.fxPastel then
                topCol = topCol:Lerp(Color3.fromRGB(255, 236, 232), 0.52)
            elseif State.fxNoir then
                topCol = topCol:Lerp(Color3.fromRGB(238, 240, 244), 0.55)
            elseif State.fxAutumn then
                topCol = topCol:Lerp(Color3.fromRGB(252, 204, 148), 0.42)
            elseif State.fxOceanBlue then
                topCol = topCol:Lerp(Color3.fromRGB(204, 236, 248), 0.34)
            end
            local _tTop = State.autoTone or "Tự động"
            if _tTop == "Ấm áp" then
                topCol = topCol:Lerp(Color3.fromRGB(255, 206, 152), 0.28)
            elseif _tTop == "Lạnh sâu" then
                topCol = topCol:Lerp(Color3.fromRGB(168, 206, 248), 0.30)
            elseif _tTop == "Trong trẻo" then
                topCol = topCol:Lerp(Color3.fromRGB(248, 252, 255), 0.20)
            elseif _tTop == "Rực rỡ" then
                topCol = topCol:Lerp(Color3.fromRGB(255, 244, 224), 0.16)
            end
            put(Lighting, "ColorShift_Top", topCol)
        end
        if o.ColorShift_Bottom then
            local botSunset = Color3.fromRGB(178, 126, 142)
            local botTarget = combat
                and Color3.fromRGB(140, 138, 134):Lerp(botSunset, sunsetFactor * 0.36)
                or Color3.fromRGB(142, 140, 136):Lerp(Color3.fromRGB(154, 152, 148), fpFactor * 0.20):Lerp(botSunset, math.clamp(sunsetFactor * 0.48 * sceneSunsetMult, 0, 0.72))
            local botMix = combat and (0.18 + sunsetFactor * 0.20) or (0.24 + 0.12 * fpFactor + sunsetFactor * 0.30 * sceneSunsetMult)
            local botCol = o.ColorShift_Bottom:Lerp(botTarget, math.clamp(botMix, 0, 0.62))
            if dlss5Boost > 0 and nightFactor <= 0.45 then
                local fillCol = State.sightsee and Color3.fromRGB(116, 158, 224) or Color3.fromRGB(148, 180, 226)
                botCol = botCol:Lerp(fillCol, (State.sightsee and 0.44 or 0.32) * dlss5Boost)
            end
            if rtBounce then botCol = botCol:Lerp(rtBounce, 0.20 * dlss5Boost) end
            if State.fxGoldenHour then
                botCol = botCol:Lerp(Color3.fromRGB(214, 146, 124), 0.42)
            elseif State.fxCyberNeon then
                botCol = botCol:Lerp(Color3.fromRGB(186, 102, 245), 0.56)
            elseif State.fxSoftCinema then
                botCol = botCol:Lerp(Color3.fromRGB(144, 138, 136), 0.38)
            elseif State.fxCrispHDR then
                botCol = botCol:Lerp(Color3.fromRGB(156, 152, 146), 0.22)
            elseif State.fxCinema4K then
                botCol = botCol:Lerp(Color3.fromRGB(82, 132, 148), 0.46)
            elseif State.fxAnime then
                botCol = botCol:Lerp(Color3.fromRGB(128, 182, 238), 0.42)
            elseif State.fxPastel then
                botCol = botCol:Lerp(Color3.fromRGB(204, 186, 214), 0.44)
            elseif State.fxNoir then
                botCol = botCol:Lerp(Color3.fromRGB(108, 112, 118), 0.48)
            end
            put(Lighting, "ColorShift_Bottom", botCol)
        end
    end
    pcall(rawSet, Lighting, "GlobalShadows", true)
    if f.shadows or State.dlss5 then
        local dlss5S = (State.dlss5 and State.dlss5Lighting) and math.clamp(State.dlss5Strength or 0.75, 0.1, 1) or 0
        local baseSoft = (dlss5S > 0) and ((State.dlss5Preset == "Cinematic" and 0.38) or (State.dlss5Preset == "Balance" and 0.44) or (State.dlss5Preset == "Natural" and 0.50) or 0.44) or math.max(cfg.shadowSoft, 0.38)
        local penumbra = (1.26 - aiSunElev * 0.32) + nightFactor * 0.10
        local softVal = math.clamp(baseSoft * penumbra * (combat and 0.92 or (1 - fpFactor * 0.05)), 0.34, 0.64)
        put(Lighting, "ShadowSoftness", softVal)
    end
    if not State.safeSky then
        local fxSpecBoost = (State.fxCrispHDR and 0.42) or (State.fxCinema4K and 0.24) or (State.fxCyberNeon and 0.22) or (State.fxGoldenHour and 0.10) or 0
        if combat then
            local nvC = f.nightVision and (nightFactor * 0.06) or 0
            local d5m = 1 + ((State.dlss5 and State.dlss5Lighting) and (math.clamp(State.dlss5Strength or 0.75, 0.1, 1) * (0.44 + d5Indoor * 0.16)) or 0)
            local fullRefBoost = (State.dlss5 and State.dlss5FullReflect) and 0.28 or 0
            put(Lighting, "EnvironmentDiffuseScale", math.clamp((p.envDiff - nightFactor * 0.04 + nvC + 0.10 * dlss5Boost + fullRefBoost * 0.5) * futureMult * d5m, 0.42, 1))
            put(Lighting, "EnvironmentSpecularScale", math.clamp((p.envSpec - nightFactor * 0.02 + nvC * 0.5 + (0.14 + aiWater * 0.10) * dlss5Boost + fullRefBoost + fxSpecBoost) * futureMult * d5m, 0.18, 1))
        elseif f.reflect then
            local d5m = 1 + ((State.dlss5 and State.dlss5Lighting) and (math.clamp(State.dlss5Strength or 0.75, 0.1, 1) * (0.38 + d5Indoor * 0.16)) or 0)
            local baseDiff = cfg.envReflect * 0.68 + p.envDiff * 0.68 + fpFactor * 0.06
            local baseSpec = cfg.envReflect * 0.42 + p.envSpec * 0.56 + nightFactor * 0.04
            local nvBoost = f.nightVision and (nightFactor * 0.05) or 0
            local fullRefBoost = (State.dlss5 and State.dlss5FullReflect) and 0.22 or 0
            local wSpecDelta = sWaterRef and ((sWaterRef - 0.70) * 0.45) or 0
            put(Lighting, "EnvironmentDiffuseScale", math.clamp((baseDiff * (1 - nightFactor * 0.06) + nvBoost + 0.16 * dlss5Boost + fullRefBoost * 0.5) * futureMult * d5m, 0, 1))
            put(Lighting, "EnvironmentSpecularScale", math.clamp((baseSpec + nvBoost * 0.3 + (0.18 + aiWater * 0.10) * dlss5Boost + fullRefBoost + fxSpecBoost * 0.7 + wSpecDelta) * futureMult * d5m, 0, 0.85))
        elseif State.ultraFuture or State.future then
            put(Lighting, "EnvironmentDiffuseScale", State.ultraFuture and 1.0 or math.clamp((p.envDiff + 0.25) * futureMult, 0.55, 1))
            put(Lighting, "EnvironmentSpecularScale", State.ultraFuture and 1.0 or math.clamp((p.envSpec + 0.30) * futureMult, 0.55, 1))
        elseif o then
            pcall(function()
                if o.EnvironmentDiffuseScale ~= nil then Lighting.EnvironmentDiffuseScale = o.EnvironmentDiffuseScale end
                if o.EnvironmentSpecularScale ~= nil then Lighting.EnvironmentSpecularScale = o.EnvironmentSpecularScale end
            end)
        end
        if State.ultraFuture then
            put(Lighting, "GlobalShadows", true)
            put(Lighting, "EnvironmentDiffuseScale", 1.0)
            put(Lighting, "EnvironmentSpecularScale", 1.0)
            put(Lighting, "ShadowSoftness", math.clamp(Lighting.ShadowSoftness, 0.36, 0.56))
        elseif State.future then
            put(Lighting, "GlobalShadows", true)
        end
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        if not Fx.terrainBacked then
            backup(terrain, TERRAIN_PROPS)
            Fx.terrainBacked = true
        end
        if (not combat and State.dlss5 and State.dlss5Material) or State.future or State.ultraFuture then put(terrain, "Decoration", true) end
        if not combat and f.reflect then
            local wRef = ((sceneLevel == 3 and 0.72) or (sceneLevel == 2 and 0.62) or 0.50) * (1 + futureBoost * 0.05)
            local wTrans = (sceneLevel == 3 and 0.66) or (sceneLevel == 2 and 0.58) or 0.50
            local wWave = (sceneLevel == 3 and 0.14) or (sceneLevel == 2 and 0.11) or 0.08
            local wSpeed = (sceneLevel == 3 and 10) or (sceneLevel == 2 and 8) or 7
            if State.dlss5 and (State.dlss5Lighting or State.dlss5FullReflect) then
                wRef = State.dlss5FullReflect and 0.38 or math.min(wRef, 0.34)
                wTrans = math.max(wTrans, 0.68)
                put(terrain, "WaterColor", Color3.fromRGB(74, 188, 222))
            end
            if State.sightsee then
                wRef = 0.36
                wTrans = 0.72
                wWave = math.max(wWave, 0.11)
                wSpeed = math.max(wSpeed, 9)
                put(terrain, "WaterColor", Color3.fromRGB(78, 196, 228))
            end
            if State.waterEnhance then
                wRef = math.clamp(wRef, 0.24, 0.38)
                wTrans = math.max(wTrans, 0.70)
                wWave = math.max(wWave, 0.09)
                wSpeed = math.max(wSpeed, 8)
                put(terrain, "WaterColor", Color3.fromRGB(68, 186, 218))
            end
            if sWaterRef then wRef = sWaterRef end
            if State.ultraFuture then
                wRef = 0.42
                wTrans = math.max(wTrans, 0.74)
                wWave = math.max(wWave, 0.18)
                wSpeed = math.max(wSpeed, 12)
            end
            put(terrain, "WaterReflectance", math.clamp(wRef, 0, 1))
            put(terrain, "WaterTransparency", wTrans)
            put(terrain, "WaterWaveSize", wWave)
            put(terrain, "WaterWaveSpeed", wSpeed)
            Fx.terrainModified = true
        elseif combat and State.waterEnhance then
            put(terrain, "WaterColor", Color3.fromRGB(68, 186, 218))
            put(terrain, "WaterReflectance", 0.28)
            put(terrain, "WaterTransparency", 0.72)
            put(terrain, "WaterWaveSize", 0.08)
            put(terrain, "WaterWaveSpeed", 8)
            Fx.terrainModified = true
        elseif Fx.terrainModified then
            Fx.terrainModified = false
            restoreObj(terrain)
        end
        local _cPack = State.cloudPack or "Tự động"
        local clouds = terrain:FindFirstChildOfClass("Clouds")
        if (not clouds) and (not State.safeSky) and f.atmo and _cPack ~= "Tắt" then
            local okNC, nc = pcall(function() return Instance.new("Clouds") end)
            if okNC and nc then
                nc.Name = "KatoClouds"
                nc.Parent = terrain
                clouds = nc
                Fx.cloudsOwn = true
            end
        end
        if clouds then
            if not Fx.cloudsOwn then backup(clouds, CLOUDS_PROPS) end
            if _cPack == "Tắt" or State.safeSky then
                if Fx.cloudsOwn then
                    pcall(function() clouds:Destroy() end)
                    Fx.cloudsOwn = false
                else
                    restoreObj(clouds)
                end
            elseif f.atmo then
                local skyRef = (Fx.atm and Fx.atm.Color) or Lighting.FogColor or Color3.fromRGB(220, 232, 248)
                local dayCloud = Color3.fromRGB(244, 244, 246):Lerp(skyRef, 0.10)
                local riseCloud = Color3.fromRGB(244, 214, 188)
                local setCloud = Color3.fromRGB(236, 192, 160)
                local sunCloud = isSunrise and riseCloud or setCloud
                local moonCloud = Color3.fromRGB(124, 136, 154)
                local nightCloud = Color3.fromRGB(52, 60, 76)
                local cCol = dayCloud
                if sunGlow > 0.02 then
                    cCol = cCol:Lerp(sunCloud, math.clamp(sunGlow * 0.65 + sunsetFactor * 0.25, 0, 0.72))
                end
                if nightFactor > 0.02 then
                    local nTarget = (blueMoonFactor > 0.03) and moonCloud:Lerp(Color3.fromRGB(112, 138, 174), blueMoonFactor * 0.42) or nightCloud:Lerp(moonCloud, math.clamp(0.42 - nightFactor * 0.12, 0.18, 0.42))
                    cCol = cCol:Lerp(nTarget, math.clamp(nightFactor * 0.82, 0, 0.86))
                elseif blueMoonFactor > 0.03 then
                    cCol = cCol:Lerp(Color3.fromRGB(118, 146, 184), blueMoonFactor * 0.46)
                end
                local dayCov = State.sightsee and 0.48 or ((State.dlss5 or sceneLevel == 3) and 0.44 or (sceneLevel == 2 and 0.40 or 0.36))
                local dayDens = State.sightsee and 0.26 or ((State.dlss5 or sceneLevel == 3) and 0.22 or 0.18)
                local cCov = sCloudCov or (dayCov * (1 - nightFactor * 0.22) + sunsetFactor * 0.04)
                local cDens = sCloudCov and math.clamp(0.14 + sCloudCov * 0.24, 0.12, 0.32) or math.clamp(dayDens * (1 - nightFactor * 0.28) + sunsetFactor * 0.04, 0.14, 0.28)
                if _cPack == "Mây Xanh" then
                    cCol = Color3.fromRGB(246, 248, 250):Lerp(skyRef, 0.08)
                    cCov = math.max(cCov, 0.46)
                    cDens = 0.24
                elseif _cPack == "Hoàng Hôn" then
                    cCol = Color3.fromRGB(240, 200, 168)
                    cCov = 0.48
                    cDens = 0.26
                elseif _cPack == "Đêm Sao" then
                    cCol = Color3.fromRGB(68, 82, 108)
                    cCov = 0.30
                    cDens = 0.18
                end
                put(clouds, "Enabled", cCov > 0.02)
                put(clouds, "Cover", math.clamp(cCov, 0, 1))
                put(clouds, "Density", math.clamp(cDens, 0.12, 0.34))
                put(clouds, "Color", cCol)
            else
                if Fx.cloudsOwn then
                    pcall(function() clouds:Destroy() end)
                    Fx.cloudsOwn = false
                else
                    restoreObj(clouds)
                end
            end
        end
    end
    pcall(function()
        local _toneNow = State.autoTone or "Tự động"
        local toneBloomAdd = (_toneNow == "Rực rỡ" and 0.02) or (_toneNow == "Ấm áp" and 0.015) or 0
        local toneThrDelta = (_toneNow == "Rực rỡ" and -0.08) or (_toneNow == "Ấm áp" and -0.05) or 0
        local toneConAdd = (_toneNow == "Lạnh sâu" and 0.07) or (_toneNow == "Rực rỡ" and 0.06) or (_toneNow == "Trong trẻo" and 0.04) or (_toneNow == "Ấm áp" and 0.02) or 0
        local toneSatAdd = (_toneNow == "Rực rỡ" and 0.16) or (_toneNow == "Ấm áp" and 0.06) or (_toneNow == "Trong trẻo" and 0.03) or (_toneNow == "Lạnh sâu" and -0.04) or 0
        local toneBriAdd = (_toneNow == "Trong trẻo" and 0.018) or (_toneNow == "Ấm áp" and 0.012) or (_toneNow == "Rực rỡ" and 0.01) or (_toneNow == "Lạnh sâu" and -0.018) or 0

        local _mInt = math.clamp(tonumber(State.masterIntensity) or 1.0, 0, 1)
        local _flashOn = State.skillFlashGuard and (Fx.flashGuardUntil or 0) > os.clock()
        local sharedBloomAdd = ((State.fxCyberNeon and 0.18) or (State.fxGoldenHour and 0.08) or (State.fxCinema4K and 0.08) or (State.fxCrispHDR and 0.06) or (State.fxAnime and 0.05) or (State.fxPastel and 0.02) or (State.fxSoftCinema and -0.03) or 0) + toneBloomAdd
        local sharedThrDelta = ((State.fxCyberNeon and -0.78) or (State.fxGoldenHour and -0.35) or (State.fxCrispHDR and -0.25) or (State.fxCinema4K and -0.20) or (State.fxAnime and -0.14) or (State.fxSoftCinema and 0.25) or 0) + toneThrDelta
        local _sharpCon = State.sharpBoost and 0.08 or 0
        local _nightLift = (State.nightBright and nightFactor > 0.2) and (0.065 * nightFactor) or 0
        local sharedConAdd = _sharpCon + ((State.fxAutumn and 0.08) or (State.fxOceanBlue and 0.10) or (State.fxNoir and 0.26) or (State.fxCrispHDR and 0.30) or (State.fxCyberNeon and 0.26) or (State.fxCinema4K and 0.20) or (State.fxGoldenHour and 0.12) or (State.fxAnime and 0.08) or (State.fxPastel and -0.12) or (State.fxSoftCinema and -0.14) or 0) + toneConAdd
        local sharedSatAdd = ((State.fxAutumn and 0.14) or (State.fxOceanBlue and 0.10) or (State.fxNoir and -0.96) or (State.fxCyberNeon and 0.42) or (State.fxCrispHDR and 0.26) or (State.fxGoldenHour and 0.20) or (State.fxAnime and 0.18) or (State.fxCinema4K and 0.14) or (State.fxPastel and -0.18) or (State.fxSoftCinema and -0.26) or 0) + toneSatAdd
        local sharedBriAdd = _nightLift + ((State.fxAutumn and 0.02) or (State.fxOceanBlue and 0.015) or (State.fxSoftCinema and 0.045) or (State.fxPastel and 0.03) or (State.fxGoldenHour and 0.03) or (State.fxAnime and 0.02) or (State.fxCrispHDR and 0.015) or (State.fxCinema4K and -0.005) or (State.fxNoir and -0.01) or (State.fxCyberNeon and -0.045) or 0) + toneBriAdd
        local anySharedFx = State.fxGoldenHour or State.fxCyberNeon or State.fxSoftCinema or State.fxCrispHDR or State.fxCinema4K or State.fxAnime or State.fxPastel or State.fxNoir or State.fxAutumn or State.fxOceanBlue

        Fx.bloom.Enabled = f.bloom or (blueMoonFactor > 0.03) or State.fxCyberNeon
        local baseBloomCap = combat and math.min(cBloomCap, 0.15) or ((dlss5Boost > 0) and ((nightFactor > 0.35) and 0.17 or 0.13) or ((nightFactor > 0.35) and 0.16 or 0.12))
        local futBloomAdd = State.ultraFuture and 0.16 or (State.future and 0.08 or 0)
        local futThrCut = State.ultraFuture and 0.95 or (State.future and 0.42 or 0)
        local bloomCap = math.clamp(baseBloomCap + math.max(0, sharedBloomAdd) + futBloomAdd, 0.05, 0.85)
        local bloomTarget = (combat and (bloomInt + math.max(0, cBloomCap - 0.28) * 0.65) or bloomInt) + sharedBloomAdd + (futBloomAdd * 0.72)
        if dlss5Boost > 0 and not combat and not State.ultraFuture then bloomTarget = math.min(bloomTarget, bloomCap) end
        Fx.bloom.Intensity = math.clamp((blueMoonFactor > 0.03 and math.max(bloomTarget, 0.10) or bloomTarget) * _mInt * (_flashOn and 0.45 or 1.0), 0, bloomCap)
        local baseBloomSize = dlss5Boost > 0 and (dlss5Mode == "Cinematic" and 14 or 12) or math.clamp(math.floor(((blueMoonFactor > 0.03 and math.max(p.bloomSize, 14) or p.bloomSize) + fpFactor) * d5FpsScale), 10, 16)
        Fx.bloom.Size = State.ultraFuture and 22 or (State.fxCyberNeon and 18 or (State.future and math.max(baseBloomSize + 3, 16) or (State.fxGoldenHour and math.max(baseBloomSize + 2, 14) or baseBloomSize)))
        local combatThrCut = combat and (math.max(0, cBloomCap - 0.28) * 1.45 + cSharpDelta * 0.35) or 0
        local thrFloor = math.clamp(((dlss5Boost > 0) and ((nightFactor > 0.35) and 2.25 or 2.55) or ((nightFactor > 0.35) and 2.35 or 2.65)) - combatThrCut * 0.4 + sharedThrDelta * 0.4 - futThrCut * 0.35, 1.90, 3.20)
        Fx.bloom.Threshold = math.max(thrFloor, (blueMoonFactor > 0.03 and math.min(bloomThrVal, 2.00) or bloomThrVal) - combatThrCut + sharedThrDelta - futThrCut) + (_flashOn and 0.55 or 0)
        Fx.cc.Enabled = f.color or (sunGlow > 0.03) or (blueMoonFactor > 0.03) or anySharedFx or (cSharpDelta ~= 0) or (cNightB ~= 0)
        local cNightEff = combat and (cNightB * (0.28 + 0.72 * math.max(nightFactor, duskFactor * 0.75))) or 0
        local futCcBri = (dlss5Boost == 0) and (State.ultraFuture and 0.035 or (State.future and 0.015 or 0)) or 0
        local futCcCon = (dlss5Boost == 0) and (State.ultraFuture and 0.24 or (State.future and 0.11 or 0)) or 0
        local futCcSat = (dlss5Boost == 0) and (State.ultraFuture and 0.22 or (State.future and 0.11 or 0)) or 0
        Fx.cc.Brightness = (combat and 0.00 or -0.02) + (d5Indoor * 0.015 * dlss5Boost) + (f.nightVision and (nightFactor * 0.07) or (nightFactor * 0.02)) + ((not combat) and (fpFactor * 0.005) or (nightFactor * 0.02 + sunsetFactor * 0.005)) + cNightEff * 0.22 + sharedBriAdd + futCcBri
        local _rawCon = math.clamp(contrastVal + cSharpDelta * 0.22 + sharedConAdd * 0.62 + futCcCon * 0.48, -0.28, 0.28)
        local _rawSat = State.fxNoir and -0.96 or math.clamp(satVal + cSharpDelta * 0.05 + sharedSatAdd * 0.52 + futCcSat * 0.42, -0.35, 0.24)
        Fx.cc.Contrast = _rawCon * _mInt
        Fx.cc.Saturation = _rawSat * _mInt
        local tintCol = p.tint
        if not combat and f.rays and p.sunGold then tintCol = tintCol:Lerp(p.sunGold, 0.07 * math.clamp(dayFactor + duskFactor * 0.6, 0, 1)) end
        if not combat then
            tintCol = tintCol:Lerp(Color3.fromRGB(204, 220, 250), effNight * 0.24)
            if sunsetFactor > 0.03 then
                tintCol = tintCol:Lerp(Color3.fromRGB(255, 192, 146), math.clamp(sunsetFactor * (0.28 + 0.06 * sceneLevel), 0, 0.46))
            elseif blueMoonFactor > 0.03 then
                tintCol = tintCol:Lerp(Color3.fromRGB(136, 190, 255), math.clamp(blueMoonFactor * (0.34 + 0.08 * sceneLevel), 0, 0.58))
            end
            if fpFactor > 0 then tintCol = tintCol:Lerp(Color3.fromRGB(255, 250, 238), 0.08 * fpFactor) end
        else
            local moonBlue = Color3.fromRGB(184, 214, 252)
            local sunsetTint = Color3.fromRGB(255, 194, 148)
            tintCol = tintCol:Lerp(moonBlue, effNight * 0.22)
            if sunGlow > 0.03 then
                tintCol = tintCol:Lerp(sunsetTint, math.clamp(sunGlow * (warmSunFixed and 0.42 or 0.32), 0, 0.48))
            elseif blueMoonFactor > 0.03 then
                tintCol = tintCol:Lerp(Color3.fromRGB(142, 194, 255), blueMoonFactor * 0.32)
            end
        end
        if dlss5Boost > 0 then
            if dlss5Mode == "Natural" then
                tintCol = tintCol:Lerp(Color3.fromRGB(252, 253, 255), 0.14 * dlss5Boost)
            elseif dlss5Mode == "Cinematic" then
                local warmOrCool = (sunsetFactor > 0.1) and Color3.fromRGB(255, 236, 210) or Color3.fromRGB(236, 244, 252)
                tintCol = tintCol:Lerp(warmOrCool, 0.22 * dlss5Boost)
            else
                tintCol = tintCol:Lerp(Color3.fromRGB(245, 249, 255), 0.16 * dlss5Boost)
            end
        end
        if State.fxGoldenHour then
            tintCol = tintCol:Lerp(Color3.fromRGB(254, 214, 162), 0.65)
        elseif State.fxCyberNeon then
            tintCol = tintCol:Lerp(Color3.fromRGB(154, 198, 255), 0.55)
        elseif State.fxSoftCinema then
            tintCol = tintCol:Lerp(Color3.fromRGB(244, 228, 208), 0.46)
        elseif State.fxCrispHDR then
            tintCol = tintCol:Lerp(Color3.fromRGB(252, 251, 248), 0.20)
        elseif State.fxCinema4K then
            tintCol = tintCol:Lerp(Color3.fromRGB(255, 244, 228), 0.38)
        elseif State.fxAnime then
            tintCol = tintCol:Lerp(Color3.fromRGB(234, 246, 255), 0.34)
        elseif State.fxPastel then
            tintCol = tintCol:Lerp(Color3.fromRGB(255, 238, 242), 0.38)
        elseif State.fxNoir then
            tintCol = tintCol:Lerp(Color3.fromRGB(236, 238, 242), 0.42)
        elseif State.fxAutumn then
            tintCol = tintCol:Lerp(Color3.fromRGB(255, 214, 168), 0.36)
        elseif State.fxOceanBlue then
            tintCol = tintCol:Lerp(Color3.fromRGB(214, 240, 250), 0.32)
        end
        local _autoTone = State.autoTone or "Tự động"
        if _autoTone == "Ấm áp" then
            tintCol = tintCol:Lerp(Color3.fromRGB(255, 224, 186), 0.24)
        elseif _autoTone == "Lạnh sâu" then
            tintCol = tintCol:Lerp(Color3.fromRGB(186, 214, 248), 0.24)
        elseif _autoTone == "Trong trẻo" then
            tintCol = tintCol:Lerp(Color3.fromRGB(244, 250, 255), 0.16)
        elseif _autoTone == "Rực rỡ" then
            tintCol = tintCol:Lerp(Color3.fromRGB(255, 248, 238), 0.14)
        end
        do
            local _ts = (CONFIG.VISUAL_TUNING and CONFIG.VISUAL_TUNING.CC_TINT_STRENGTH) or 0.72
            Fx.cc.TintColor = State.fxGoldenHour and tintCol or Color3.new(1, 1, 1):Lerp(tintCol, _ts)
        end
        if Fx.dlss5CC then
            if dlss5Boost > 0 then
                Fx.dlss5CC.Enabled = true
                local nightConScale = 1 - math.clamp(nightFactor * 0.65, 0, 0.68)
                local nightBrightBias = math.clamp(nightFactor * 0.024, 0, 0.024)
                if dlss5Mode == "Natural" then
                    Fx.dlss5CC.Brightness = (0.008 + nightBrightBias) * dlss5Boost
                    Fx.dlss5CC.Contrast = 0.07 * nightConScale * dlss5Boost
                    Fx.dlss5CC.Saturation = 0.05 * dlss5Boost
                    Fx.dlss5CC.TintColor = (nightFactor > 0.4) and Color3.fromRGB(238, 244, 252) or Color3.fromRGB(253, 251, 248)
                elseif dlss5Mode == "Balance" then
                    Fx.dlss5CC.Brightness = (0.006 + nightBrightBias) * dlss5Boost
                    Fx.dlss5CC.Contrast = 0.10 * nightConScale * dlss5Boost
                    Fx.dlss5CC.Saturation = 0.07 * dlss5Boost
                    Fx.dlss5CC.TintColor = (nightFactor > 0.4) and Color3.fromRGB(234, 242, 254) or Color3.fromRGB(253, 250, 245)
                elseif dlss5Mode == "Cinematic" then
                    Fx.dlss5CC.Brightness = (0.002 + nightBrightBias) * dlss5Boost
                    Fx.dlss5CC.Saturation = 0.08 * dlss5Boost
                    local isWarmSun = sunsetFactor > 0.1
                    Fx.dlss5CC.Contrast = 0.12 * nightConScale * dlss5Boost
                    Fx.dlss5CC.TintColor = isWarmSun and Color3.fromRGB(254, 240, 220) or ((nightFactor > 0.4) and Color3.fromRGB(232, 240, 252) or Color3.fromRGB(252, 248, 242))
                else
                    Fx.dlss5CC.Brightness = (0.006 + nightBrightBias) * dlss5Boost
                    Fx.dlss5CC.Contrast = 0.09 * nightConScale * dlss5Boost
                    Fx.dlss5CC.Saturation = 0.06 * dlss5Boost
                    Fx.dlss5CC.TintColor = (nightFactor > 0.4) and Color3.fromRGB(236, 242, 252) or Color3.fromRGB(253, 250, 245)
                end
                if _autoTone == "Ấm áp" then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(255, 224, 186), 0.28)
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + 0.01
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.02
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.06
                elseif _autoTone == "Lạnh sâu" then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(186, 214, 248), 0.30)
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness - 0.015
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.06
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation - 0.04
                elseif _autoTone == "Trong trẻo" then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(244, 250, 255), 0.18)
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + 0.015
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.03
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.04
                elseif _autoTone == "Rực rỡ" then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(255, 248, 238), 0.16)
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + 0.01
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.05
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.14
                end
                if State.fxGoldenHour then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(255, 198, 128), 0.68)
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + 0.02
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.08
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.16
                elseif State.fxCyberNeon then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(148, 196, 255), 0.65)
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness - 0.03
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.18
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.28
                elseif State.fxSoftCinema then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(244, 226, 204), 0.55)
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + 0.035
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast - 0.14
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation - 0.22
                elseif State.fxCrispHDR then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(238, 248, 255), 0.32)
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.06
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.04
                elseif State.fxCinema4K then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(255, 240, 218), 0.36)
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.04
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.02
                elseif State.fxAnime then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(234, 246, 255), 0.32)
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.03
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.05
                elseif State.fxPastel then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(255, 238, 242), 0.34)
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast - 0.05
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation - 0.08
                elseif State.fxNoir then
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(236, 238, 242), 0.38)
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.08
                end
                if aiSubmerged > 0.5 then Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(190, 238, 255), 0.45) end
                if closeZoom > 0 then
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + closeZoom * 0.008
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast * (1 - closeZoom * 0.10)
                end
                if d5Indoor > 0 then
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + d5Indoor * 0.008 * dlss5Boost
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast * (1 - d5Indoor * 0.22)
                end
                if State.ultraFuture then
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + 0.015
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.06
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.04
                    Fx.dlss5CC.TintColor = Fx.dlss5CC.TintColor:Lerp(Color3.fromRGB(255, 246, 232), 0.14)
                elseif State.future then
                    Fx.dlss5CC.Brightness = Fx.dlss5CC.Brightness + 0.008
                    Fx.dlss5CC.Contrast = Fx.dlss5CC.Contrast + 0.03
                    Fx.dlss5CC.Saturation = Fx.dlss5CC.Saturation + 0.02
                end
                Fx.dlss5CC.Brightness = math.clamp(Fx.dlss5CC.Brightness, -0.04, 0.04) * _mInt
                Fx.dlss5CC.Contrast = math.clamp(Fx.dlss5CC.Contrast, -0.10, 0.14) * _mInt
                Fx.dlss5CC.Saturation = State.fxNoir and 0 or (math.clamp(Fx.dlss5CC.Saturation, -0.16, 0.10) * _mInt)
            else
                Fx.dlss5CC.Enabled = false
            end
        end
        local ghRayBoost = State.fxGoldenHour and 0.10 or 0
        local futRayAdd = State.ultraFuture and 0.09 or (State.future and 0.04 or 0)
        Fx.rays.Enabled = (State.ultraFuture or f.rays or warmSunFixed or State.fxGoldenHour or (f.sunset and sunsetFactor > 0.05) or (blueMoonFactor > 0.03)) and (not combat or sunsetFactor > 0.05 or warmSunFixed or dayFactor > 0.25 or State.fxGoldenHour or State.ultraFuture) and (raysInt + ghRayBoost + futRayAdd >= 0.02 or warmSunFixed or (f.sunset and sunsetFactor > 0.05) or blueMoonFactor > 0.03 or (not combat and sRayMult > 0.05))
        local rayCap = (not combat) and math.clamp(0.08 * math.max(sRayMult, 0.35) + ghRayBoost * 0.35 + futRayAdd * 0.6, 0.03, 0.14) or ((dlss5Boost > 0) and 0.045 or 0.04) + ghRayBoost * 0.25 + futRayAdd * 0.5
        local rayTarget = (not combat) and (math.min(raysInt, 0.09) + ghRayBoost * 0.5 + futRayAdd * 0.65) or ((dlss5Boost > 0) and (math.min(raysInt, 0.045 * (1 - nightFactor * 0.85)) + ghRayBoost * 0.4 + futRayAdd * 0.55) or (math.min(raysInt, 0.04 * (1 - nightFactor * 0.85)) + ghRayBoost * 0.4 + futRayAdd * 0.55))
        Fx.rays.Intensity = math.clamp(rayTarget * _mInt * (_flashOn and 0.45 or 1.0), 0, rayCap)
        local raySpreadShift = (not combat) and math.clamp(sRayMult - 1.0, -0.20, 0.35) * 0.14 or 0
        Fx.rays.Spread = math.clamp((dlss5Boost > 0 and 0.42 or (p.raysSpread or 0.46)) + sunsetFactor * 0.06 + raySpreadShift + (State.fxGoldenHour and 0.10 or 0) + (State.ultraFuture and 0.12 or (State.future and 0.06 or 0)), 0.18, 0.72)
        local useAA = (not combat) and (f.aa and (cfg.dofFar > 0.005) and (p.dof or cfg.dofFar > 0.08))
        Fx.dof.Enabled = useAA
        if useAA then
            if dlss5Boost > 0 and dlss5Mode ~= "Natural" then
                Fx.dof.FocusDistance = math.clamp(aiFocus, 10, 180)
                Fx.dof.InFocusRadius = math.clamp(aiFocus * 1.70, 56, 280)
            else
                Fx.dof.FocusDistance = math.max(18, (camDist or 18) + 55)
                Fx.dof.InFocusRadius = 480
            end
            Fx.dof.NearIntensity = 0
            local dofBase = State.sightsee and math.max(cfg.dofFar, 0.28) or ((dlss5Boost > 0 and dlss5Mode ~= "Natural") and math.max(cfg.dofFar, 0.18) or cfg.dofFar)
            Fx.dof.FarIntensity = math.clamp(dofBase * (State.sightsee and 1.0 or 0.65) * d5FpsScale, 0, State.sightsee and 0.28 or 0.32)
        else
            Fx.dof.FarIntensity = 0
        end
    end)
    local sky = Lighting:FindFirstChildOfClass("Sky")
    local wantSun = (State.showSun ~= false)
    local wantMoon = (State.showMoon ~= false)
    if (not wantSun) and (not wantMoon) then
        if sky then
            if Fx.skyOwn then
                pcall(function() sky:Destroy() end)
                sky = nil
                Fx.skyOwn = false
            else
                backup(sky, SKY_PROPS)
                put(sky, "CelestialBodiesShown", false)
            end
        end
    else
        if not sky and not State.safeSky then
            local okNS, ns = pcall(function() return Instance.new("Sky") end)
            if okNS and ns then
                ns.Name = "KatoSky"
                ns.CelestialBodiesShown = true
                ns.SunAngularSize = wantSun and 11 or 0
                ns.MoonAngularSize = wantMoon and 13 or 0
                if wantSun then pcall(function() ns.SunTextureId = "rbxasset://sky/sun.jpg" end) end
                if wantMoon then pcall(function() ns.MoonTextureId = "rbxasset://sky/moon.jpg" end) end
                ns.Parent = Lighting
                sky = ns
                Fx.skyOwn = true
            end
        elseif sky and not State.safeSky then
            backup(sky, SKY_PROPS)
            put(sky, "CelestialBodiesShown", true)
            put(sky, "SunAngularSize", wantSun and math.max(tonumber(sky.SunAngularSize) or 11, (sunGlow > 0.15) and 14 or 10) or 0)
            put(sky, "MoonAngularSize", wantMoon and math.max(tonumber(sky.MoonAngularSize) or 11, (blueMoonFactor > 0.03) and 14 or 12) or 0)
            if wantSun and (not sky.SunTextureId or sky.SunTextureId == "") then pcall(rawSet, sky, "SunTextureId", "rbxasset://sky/sun.jpg") end
            if wantMoon and (not sky.MoonTextureId or sky.MoonTextureId == "") then pcall(rawSet, sky, "MoonTextureId", "rbxasset://sky/moon.jpg") end
        end
    end
    local allowSkyEdit = (not State.safeSky) and (Fx.userTouchedAtmo or warmSunFixed or blueMoonFixed)
    if sky and allowSkyEdit and (wantSun or wantMoon) then
        backup(sky, SKY_PROPS)
        local so = Orig[sky]
        local starTarget = combat and 2500 or ((State.Scenery.scenery == 3 and 4800) or (State.Scenery.scenery == 2 and 3400) or 2200)
        local starBase = (so and tonumber(so.StarCount)) or tonumber(sky.StarCount) or 1500
        put(sky, "SunAngularSize", wantSun and ((sunGlow > 0.15) and 14 or (combat and 8 or 10)) or 0)
        put(sky, "MoonAngularSize", wantMoon and ((blueMoonFactor > 0.03) and 13 or 10) or 0)
        if f.atmo and (nightFactor > 0.03 or combat) then
            local weight = combat and math.max(nightFactor, 0.35) or nightFactor
            local cappedTarget = math.min(starTarget, math.max(starBase, 2400))
            local countVal = math.floor(math.max(starBase, starBase + (cappedTarget - starBase) * weight))
            put(sky, "StarCount", math.clamp(math.floor(countVal * sStarBoost), 0, 5000))
            put(sky, "CelestialBodiesShown", true)
        elseif so then
            pcall(function()
                if so.StarCount ~= nil then sky.StarCount = so.StarCount end
                if so.CelestialBodiesShown ~= nil then sky.CelestialBodiesShown = so.CelestialBodiesShown end
            end)
        end
    end
    if (not State.safeSky) and (f.atmo or allowSkyEdit or aiSubmerged > 0.5) then
        ensureAtmosphere()
    end
    if Fx.atm and (not State.safeSky) and (f.atmo or allowSkyEdit or aiSubmerged > 0.5) then
        if aiSubmerged > 0.5 then
            put(Fx.atm, "Density", 0.22)
            put(Fx.atm, "Offset", 0.15)
            put(Fx.atm, "Haze", 0.65)
            put(Fx.atm, "Glare", 0)
            put(Fx.atm, "Color", Color3.fromRGB(92, 184, 224))
            put(Fx.atm, "Decay", Color3.fromRGB(58, 138, 182))
            put(Lighting, "FogColor", Color3.fromRGB(88, 178, 218))
            put(Lighting, "FogStart", 45)
            put(Lighting, "FogEnd", 420)
            if Fx.cc then Fx.cc.TintColor = Fx.cc.TintColor:Lerp(Color3.fromRGB(188, 232, 250), 0.28) end
        elseif f.atmo then
            local atmOff = math.clamp(0.18 - math.min(cfg.atmDensity, 1.0) * 0.14, 0.02, 0.18)
            if p.autoFog then
                local dens, hz, fogCol, decayCol = computeAutoFog(p, cfg.atmDensity, fpFactor, sunsetFactor, sceneLevel)
                if dlss5Boost > 0 and sunsetFactor <= 0.03 and blueMoonFactor <= 0.03 then
                    local skyHarm = (nightFactor > 0.4) and Color3.fromRGB(26, 40, 76) or Color3.fromRGB(218, 226, 236)
                    fogCol = fogCol:Lerp(skyHarm, (nightFactor > 0.4 and 0.54 or 0.22) * dlss5Boost)
                    decayCol = decayCol:Lerp((nightFactor > 0.4) and Color3.fromRGB(16, 30, 74) or Color3.fromRGB(204, 216, 234), (nightFactor > 0.4 and 0.54 or 0.20) * dlss5Boost)
                end
                local ao = Orig[Fx.atm]
                if not Fx.atmOwn and ao and nightFactor > 0.35 and sunsetFactor <= 0.03 and blueMoonFactor <= 0.03 then
                    if ao.Color then fogCol = ao.Color:Lerp(fogCol, 0.35) end
                    if ao.Decay then decayCol = ao.Decay:Lerp(decayCol, 0.35) end
                    if tonumber(ao.Density) then dens = math.max(dens, tonumber(ao.Density) * 0.90) end
                    if tonumber(ao.Haze) then hz = math.max(hz, tonumber(ao.Haze) * 0.90) end
                end
                local altDensMult = (dlss5Boost > 0) and (1 - aiAlt * 0.10) or 1
                local altHazeMult = (dlss5Boost > 0) and (1 - aiAlt * 0.12) or 1
                put(Fx.atm, "Density", math.clamp(dens * altDensMult, 0, 1))
                put(Fx.atm, "Offset", atmOff)
                put(Fx.atm, "Color", fogCol)
                put(Fx.atm, "Decay", decayCol)
                put(Fx.atm, "Haze", math.clamp(hz * (1 + futureBoost * 0.10) * altHazeMult * sFogHaze * (State.sharpBoost and 0.62 or 1), 0, 5.0))
                local gStrength = isSunrise and 0.20 or 0.28
                put(Fx.atm, "Glare", (sunsetFactor > 0.04 or State.fxGoldenHour) and (gStrength * math.max(sunsetFactor, State.fxGoldenHour and 0.55 or 0)) or 0)
            else
                local fogRaw = math.clamp(cfg.atmDensity / 1.5, 0, 1)
                local cDens = (cfg.atmDensity <= 0.005) and 0 or math.clamp(0.12 + fogRaw * 0.68 + sunsetFactor * 0.02, 0, 0.85)
                local vt = CONFIG.VISUAL_TUNING
                local cHaze = (cfg.atmDensity <= 0.005) and 0 or math.clamp(((vt and vt.COMBAT_HAZE_BASE or 0.22) + fogRaw * (vt and vt.COMBAT_HAZE_MULT or 0.85) + sunsetFactor * 0.12) * sFogHaze, 0, vt and vt.SCENERY_HAZE_CAP or 1.65)
                put(Fx.atm, "Density", cDens)
                put(Fx.atm, "Offset", atmOff)
                put(Fx.atm, "Haze", cHaze)
                do
                    local colVal = Color3.fromRGB(212, 224, 238):Lerp(Color3.fromRGB(26, 40, 76), math.clamp(nightFactor * 0.88, 0, 0.92))
                    local decCol = Color3.fromRGB(236, 236, 234):Lerp(Color3.fromRGB(16, 26, 58), math.clamp(nightFactor * 0.88, 0, 0.92))
                    if sunsetFactor > 0.03 then
                        local sCol = isSunrise and Color3.fromRGB(248, 218, 192) or Color3.fromRGB(248, 196, 152)
                        local dCol = isSunrise and Color3.fromRGB(244, 204, 178) or Color3.fromRGB(240, 172, 134)
                        colVal = colVal:Lerp(sCol, math.clamp(sunsetFactor * 0.62, 0, 0.72))
                        decCol = decCol:Lerp(dCol, math.clamp(sunsetFactor * 0.66, 0, 0.76))
                    elseif blueMoonFactor > 0.03 then
                        colVal = colVal:Lerp(Color3.fromRGB(62, 108, 196), blueMoonFactor * 0.45)
                        decCol = decCol:Lerp(Color3.fromRGB(36, 68, 138), blueMoonFactor * 0.45)
                    end
                    put(Fx.atm, "Color", colVal)
                    put(Fx.atm, "Decay", decCol)
                end
                put(Fx.atm, "Glare", (sunsetFactor > 0.04) and ((isSunrise and 0.16 or 0.24) * sunsetFactor) or 0)
            end
            if o then
                local softWhiteFog = Color3.fromRGB(216, 228, 240)
                if sunGlow > 0.03 then
                    softWhiteFog = softWhiteFog:Lerp(isSunrise and Color3.fromRGB(246, 224, 206) or Color3.fromRGB(246, 208, 178), math.clamp(sunGlow * 0.65, 0, 0.72))
                end
                if nightFactor > 0.05 then
                    softWhiteFog = softWhiteFog:Lerp(Color3.fromRGB(26, 40, 76), math.clamp(nightFactor * 0.90, 0, 0.92))
                end
                put(Lighting, "FogColor", softWhiteFog)
                if cfg.atmDensity <= 0.005 then
                    put(Lighting, "FogEnd", math.max(tonumber(o.FogEnd) or 10000, 10000))
                    put(Lighting, "FogStart", math.max(tonumber(o.FogStart) or 500, 1200))
                else
                    local fogT = math.clamp(cfg.atmDensity / 2.2, 0, 1)
                    local fogEndVal = math.max(220, math.floor(10000 * ((1 - fogT) ^ 1.45) + 220))
                    put(Lighting, "FogEnd", fogEndVal)
                    put(Lighting, "FogStart", math.max(60, math.floor(fogEndVal * 0.28)))
                end
            end
        else
            pcall(rawSet, Fx.atm, "Density", 0)
            pcall(rawSet, Fx.atm, "Haze", 0)
            pcall(rawSet, Fx.atm, "Glare", 0)
            pcall(rawSet, Lighting, "FogEnd", math.max((o and tonumber(o.FogEnd)) or 10000, 10000))
            pcall(rawSet, Lighting, "FogStart", math.max((o and tonumber(o.FogStart)) or 500, 1200))
        end
    end
    if false then
        local ch = LocalPlayer and LocalPlayer.Character
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        if hrp then
            local giCol = Color3.fromRGB(255, 234, 204)
            local giBright = (0.42 + d5Indoor * 0.30 + nightFactor * 0.16) * dlss5Boost
            local giRange = 92
            if not Fx.dlss5BounceLight or not Fx.dlss5BounceLight.Parent then
                if Fx.dlss5BounceLight then pcall(function() Fx.dlss5BounceLight:Destroy() end) end
                local pl = Instance.new("PointLight")
                pl.Name = "Kato_DLSS5_GI"
                pl.Color = giCol
                pl.Brightness = giBright
                pl.Range = giRange
                pl.Shadows = false
                pl.Parent = hrp
                Fx.dlss5BounceLight = pl
            else
                Fx.dlss5BounceLight.Color = giCol
                Fx.dlss5BounceLight.Brightness = giBright
                Fx.dlss5BounceLight.Range = giRange
                if Fx.dlss5BounceLight.Parent ~= hrp then Fx.dlss5BounceLight.Parent = hrp end
            end
        end
    elseif Fx.dlss5BounceLight then
        pcall(function() Fx.dlss5BounceLight:Destroy() end)
        Fx.dlss5BounceLight = nil
    end
    if dlss5Boost > 0 and State.aiRimLight then
        local ch = LocalPlayer and LocalPlayer.Character
        if ch then
            local hasGameHl = false
            for _, desc in ipairs(ch:GetChildren()) do
                if desc:IsA("Highlight") and desc.Name ~= "Kato_AI_Rim" and desc.Enabled then
                    hasGameHl = true
                    break
                end
            end
            if not hasGameHl then
                for _, le in ipairs(Lighting:GetChildren()) do
                    if le:IsA("ColorCorrectionEffect") and le.Enabled and le.Name ~= "KATO_Color" and le.Name ~= "KATO_CC" and le.Name ~= "KATO_DLSS5_CC" then
                        hasGameHl = true
                        break
                    end
                end
            end
            if hasGameHl then
                if Fx.aiRimHighlight then Fx.aiRimHighlight.Enabled = false end
            else
                if not Fx.aiRimHighlight or not Fx.aiRimHighlight.Parent then
                    if Fx.aiRimHighlight then pcall(function() Fx.aiRimHighlight:Destroy() end) end
                    local hl = Instance.new("Highlight")
                    hl.Name = "Kato_AI_Rim"
                    hl.FillTransparency = 1
                    hl.OutlineTransparency = 0.84
                    hl.DepthMode = Enum.HighlightDepthMode.Occluded
                    hl.Parent = ch
                    Fx.aiRimHighlight = hl
                elseif Fx.aiRimHighlight.Parent ~= ch then
                    Fx.aiRimHighlight.Parent = ch
                end
                local rimCol = (sunsetFactor > 0.1) and Color3.fromRGB(255, 204, 136)
                    or (nightFactor > 0.45 and Color3.fromRGB(142, 186, 255) or Color3.fromRGB(246, 250, 255))
                if rtBounce then rimCol = rimCol:Lerp(rtBounce, 0.35) end
                Fx.aiRimHighlight.OutlineColor = rimCol
                Fx.aiRimHighlight.Enabled = true
            end
        end
    elseif Fx.aiRimHighlight then
        pcall(function() Fx.aiRimHighlight:Destroy() end)
        Fx.aiRimHighlight = nil
    end
    if dlss5Boost > 0 and State.aiParticles and d5Indoor < 0.5 and aiSubmerged == 0 and d5FpsScale >= 0.85 then
        if not Fx.aiAirPart or not Fx.aiAirPart.Parent then
            if Fx.aiAirPart then pcall(function() Fx.aiAirPart:Destroy() end) end
            local ap = Instance.new("Part")
            ap.Name = "Kato_AI_Air"
            ap.Size = Vector3.new(28, 14, 28)
            ap.Transparency = 1
            ap.Anchored = true
            ap.CanCollide = false
            ap.CanQuery = false
            ap.CanTouch = false
            ap.CastShadow = false
            local pe = Instance.new("ParticleEmitter")
            pe.Name = "Kato_AI_Emitter"
            pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
            pe.Rate = 7
            pe.Lifetime = NumberRange.new(3.0, 5.0)
            pe.Speed = NumberRange.new(0.4, 1.1)
            pe.SpreadAngle = Vector2.new(180, 180)
            pe.LightEmission = 0.75
            pe.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.25, 0.45),
                NumberSequenceKeypoint.new(0.75, 0.45),
                NumberSequenceKeypoint.new(1, 1),
            })
            pe.Parent = ap
            ap.Parent = workspace
            Fx.aiAirPart = ap
            Fx.aiAirEmitter = pe
        end
        local pe = Fx.aiAirEmitter
        if pe and pe.Parent then
            if aiBright > 0.5 then
                pe.Color = ColorSequence.new(Color3.fromRGB(240, 248, 255))
                pe.Size = NumberSequence.new(0.14)
                pe.Acceleration = Vector3.new(0.6, -2.8, 0.4)
                pe.Rate = 12
            elseif nightFactor > 0.45 then
                pe.Color = ColorSequence.new(Color3.fromRGB(168, 236, 178), Color3.fromRGB(255, 232, 148))
                pe.Size = NumberSequence.new(0.12)
                pe.Acceleration = Vector3.new(0, 0.35, 0)
                pe.Rate = 6
            else
                pe.Color = ColorSequence.new(Color3.fromRGB(255, 242, 206))
                pe.Size = NumberSequence.new(0.09)
                pe.Acceleration = Vector3.new(0.3, 0.15, 0.2)
                pe.Rate = 7
            end
            pe.Enabled = true
        end
    elseif Fx.aiAirPart then
        pcall(function() Fx.aiAirPart:Destroy() end)
        Fx.aiAirPart = nil
        Fx.aiAirEmitter = nil
    end
    local nowMute = tick()
    if nowMute - (Fx.lastMute or 0) >= 5 then
        Fx.lastMute = nowMute
        muteBlur()
    end
end

local Tamed = setmetatable({}, { __mode = "k" })
Fx.dlss5Mods = setmetatable({}, { __mode = "k" })
Fx.dlss5Token = 0
Fx.dlss5Indoor = 0
Fx.dlss5SunDot = 0
Fx.dlss5FpsScale = 1
Fx.aiWater = 0
Fx.aiBrightSurface = 0
Fx.aiFoliage = 0
Fx.aiFocusDist = 120
Fx.rtSunBlocked = 0
Fx.rtBounceColor = nil
Fx.aiAltFactor = 0
Fx.aiSunElev = 0.5
Fx.aiSkillFlash = 0
Fx.aiTargetExposure = nil
Fx.aiSubmerged = 0
Fx.aiMapType = "Balanced"
Fx.aiSpeedFactor = 0
Fx.dlss5LightOrig = setmetatable({}, { __mode = "k" })

calibrateAiMapBaseline = function()
    local o = Orig[Lighting]
    if not o then return "Balanced" end
    local _, _, nightF = computeTimeProfile()
    local ob = tonumber(o.Brightness) or 1
    local amb = o.Ambient
    local outA = o.OutdoorAmbient
    local ambL = amb and ((amb.R + amb.G + amb.B) / 3) or 0.45
    local outL = outA and ((outA.R + outA.G + outA.B) / 3) or 0.50
    local lum = ((ambL + outL) * 0.5) * math.clamp(ob, 0.2, 2.5)
    if nightF > 0.5 then
        if lum < 0.16 then return "Dark" end
        return "Balanced"
    end
    if lum < 0.24 then return "Dark"
    elseif lum > 0.80 then return "Bright" end
    return "Balanced"
end

Fx.dlss5CachedLights = setmetatable({}, { __mode = "k" })
Fx.dlss5LightsScanned = false
local function ensureLightCache()
    if Fx.dlss5LightsScanned then return end
    Fx.dlss5LightsScanned = true
    if not Fx.dlss5LightAddedConn then
        Fx.dlss5LightAddedConn = track(workspace.DescendantAdded:Connect(function(inst)
            if not (alive and State.enabled and State.dlss5) then return end
            if (inst:IsA("PointLight") or inst:IsA("SpotLight")) and inst.Name ~= "Kato_DLSS5_GI" then
                Fx.dlss5CachedLights[inst] = true
            end
        end))
    end
    task.spawn(function()
        local n = 0
        for _, child in ipairs(workspace:GetChildren()) do
            if not alive then break end
            if child:IsA("PointLight") or child:IsA("SpotLight") then
                if child.Name ~= "Kato_DLSS5_GI" then Fx.dlss5CachedLights[child] = true end
            else
                for _, inst in ipairs(child:GetDescendants()) do
                    if (inst:IsA("PointLight") or inst:IsA("SpotLight")) and inst.Name ~= "Kato_DLSS5_GI" then
                        Fx.dlss5CachedLights[inst] = true
                    end
                    n = n + 1
                    if n >= 600 then n = 0; task.wait() end
                end
            end
        end
    end)
end

function Fx.restoreLocalLightShadows()
    for inst, origSh in pairs(Fx.dlss5LightOrig) do
        if inst and inst.Parent then pcall(rawSet, inst, "Shadows", origSh) end
        Fx.dlss5LightOrig[inst] = nil
    end
end

function Fx.updateLocalLightShadows()
    if not (alive and State.enabled and State.dlss5 and State.dlss5Lighting and State.dlss5AiAuto and (Fx.dlss5FpsScale or 1) >= 0.90 and (State.fps or 60) >= 40) then
        Fx.restoreLocalLightShadows()
        return
    end
    ensureLightCache()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local camPos = cam.CFrame.Position
    local ch = LocalPlayer and LocalPlayer.Character
    local count = 0
    for inst in pairs(Fx.dlss5CachedLights) do
        if count >= 6 then break end
        if not inst.Parent then
            Fx.dlss5CachedLights[inst] = nil
        elseif not (ch and inst:IsDescendantOf(ch)) and inst.Enabled and (tonumber(inst.Brightness) or 0) >= 0.8 and (tonumber(inst.Range) or 0) >= 12 then
            local par = inst.Parent
            if par and par:IsA("BasePart") and (par.Position - camPos).Magnitude <= 60 then
                if Fx.dlss5LightOrig[inst] == nil then
                    local okS, curS = pcall(rawGet, inst, "Shadows")
                    if okS then Fx.dlss5LightOrig[inst] = curS end
                end
                pcall(rawSet, inst, "Shadows", true)
                count = count + 1
            end
        end
    end
end
Fx.dlss5RayParams = nil
Fx.aiWaterRayParams = nil

local function sampleRtTerrainColor(mat)
    if mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass then return Color3.fromRGB(102, 152, 84)
    elseif mat == Enum.Material.Sand or mat == Enum.Material.Limestone then return Color3.fromRGB(234, 214, 170)
    elseif mat == Enum.Material.Snow or mat == Enum.Material.Ice or mat == Enum.Material.Glacier then return Color3.fromRGB(208, 228, 252)
    elseif mat == Enum.Material.Water then return Color3.fromRGB(72, 160, 212)
    elseif mat == Enum.Material.Mud or mat == Enum.Material.Ground or mat == Enum.Material.Rock or mat == Enum.Material.Basalt then return Color3.fromRGB(136, 116, 98)
    end
    return Color3.fromRGB(178, 184, 196)
end

local function classifyAiMaterial(mat)
    if mat == Enum.Material.Snow or mat == Enum.Material.Ice or mat == Enum.Material.Glacier or mat == Enum.Material.Sand or mat == Enum.Material.Salt or mat == Enum.Material.Limestone then
        return "bright"
    elseif mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass or mat == Enum.Material.Ground or mat == Enum.Material.Mud then
        return "foliage"
    end
    return nil
end

function Fx.dlss5Probe(fpsMin)
    local cam = workspace.CurrentCamera
    local indoor = 0
    local sunDot = 0
    local aiWater = 0
    local aiBright = 0
    local aiFoliage = 0
    local aiFocus = Fx.aiFocusDist or 120
    local rtBlocked = 0
    local rtBounce = nil
    local closeZoomVal = 0
    local altFactor = 0
    local sunElev = 0.5
    local skillFlash = 0
    local submerged = 0
    Fx.aiMapType = calibrateAiMapBaseline()
    if cam then
        local _, _, cDist = getFirstPersonFactor()
        closeZoomVal = math.clamp((12 - (cDist or 18)) / 10, 0, 1)
        local camCF = cam.CFrame
        local camPos = camCF.Position
        altFactor = math.clamp((camPos.Y - 30) / 220, 0, 1)
        local terr = workspace:FindFirstChildOfClass("Terrain")
        if terr then
            local okV, mats = pcall(function()
                local minV = Vector3.new(camPos.X - 2, camPos.Y - 2, camPos.Z - 2)
                local maxV = Vector3.new(camPos.X + 2, camPos.Y + 2, camPos.Z + 2)
                return terr:ReadVoxels(Region3.new(minV, maxV):ExpandToGrid(4), 4)
            end)
            if okV and type(mats) == "table" and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water then
                submerged = 1
                aiWater = 1
            end
        end
        local okS, sd = pcall(getSunDir)
        if okS and typeof(sd) == "Vector3" then
            sunDot = math.max(0, camCF.LookVector:Dot(sd))
            sunElev = math.clamp(sd.Y, 0, 1)
        end
        if not Fx.dlss5RayParams then
            local rp = RaycastParams.new()
            rp.FilterType = Enum.RaycastFilterType.Exclude
            rp.IgnoreWater = true
            Fx.dlss5RayParams = rp
        end
        if not Fx.aiWaterRayParams then
            local wrp = RaycastParams.new()
            wrp.FilterType = Enum.RaycastFilterType.Exclude
            wrp.IgnoreWater = false
            Fx.aiWaterRayParams = wrp
        end
        local ch = LocalPlayer and LocalPlayer.Character
        local filterList = ch and { ch } or {}
        Fx.dlss5RayParams.FilterDescendantsInstances = filterList
        Fx.aiWaterRayParams.FilterDescendantsInstances = filterList
        local function isArchPart(inst)
            if not inst or not inst:IsA("BasePart") then return false end
            if not inst.CanCollide and inst.Transparency > 0.2 then return false end
            local nm = string.lower(inst.Name)
            if nm:find("leaf") or nm:find("leaves") or nm:find("foliage") or nm:find("tree") or nm:find("bush") or nm:find("branch") or nm:find("grass") then return false end
            return true
        end
        local hrpPos = (ch and ch:FindFirstChild("HumanoidRootPart")) and ch.HumanoidRootPart.Position or camPos
        local okU1, hitU1 = pcall(function() return workspace:Raycast(camPos, Vector3.new(0, 110, 0), Fx.dlss5RayParams) end)
        local okU2, hitU2 = pcall(function() return workspace:Raycast(hrpPos + Vector3.new(0, 2, 0), Vector3.new(0, 110, 0), Fx.dlss5RayParams) end)
        local hasRoof = (okU1 and hitU1 and isArchPart(hitU1.Instance)) or (okU2 and hitU2 and isArchPart(hitU2.Instance))
        if hasRoof then
            local probeOrg = (okU2 and hitU2) and (hrpPos + Vector3.new(0, 3, 0)) or camPos
            local walls = 0
            for _, wDir in ipairs({ Vector3.new(75, 4, 0), Vector3.new(-75, 4, 0), Vector3.new(0, 4, 75), Vector3.new(0, 4, -75) }) do
                local okW, hitW = pcall(function() return workspace:Raycast(probeOrg, wDir, Fx.dlss5RayParams) end)
                if okW and hitW and isArchPart(hitW.Instance) then walls = walls + 1 end
            end
            if walls >= 2 then
                indoor = math.clamp(0.68 + walls * 0.08, 0.78, 1.0)
            elseif walls == 1 then
                indoor = 0.56
            else
                indoor = 0.45
            end
        end
        local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
        local basePos = (hrp and hrp.Position) or camPos
        local samplePts = {
            basePos,
            basePos + Vector3.new(10, 0, 0),
            basePos + Vector3.new(-10, 0, 0),
            basePos + Vector3.new(0, 0, 10),
            basePos + Vector3.new(0, 0, -10),
        }
        local wHits, bHits, fHits = 0, 0, 0
        for _, sPos in ipairs(samplePts) do
            local okD, hitD = pcall(function() return workspace:Raycast(sPos, Vector3.new(0, -55, 0), Fx.aiWaterRayParams) end)
            if okD and hitD then
                if hitD.Material == Enum.Material.Water then
                    wHits = wHits + 1
                else
                    local cls = classifyAiMaterial(hitD.Material)
                    if cls == "bright" then bHits = bHits + 1
                    elseif cls == "foliage" then fHits = fHits + 1 end
                end
            end
        end
        aiWater = math.max(aiWater, wHits / #samplePts)
        aiBright = bHits / #samplePts
        aiFoliage = fHits / #samplePts
        local okF, hitF = pcall(function() return workspace:Raycast(camPos, camCF.LookVector * 200, Fx.aiWaterRayParams) end)
        if okF and hitF then
            aiFocus = math.clamp(hitF.Distance, 10, 180)
        else
            aiFocus = 140
        end
        local lowFpsSkipBounce = (tonumber(State.fps) or 60) > 5 and (tonumber(State.fps) or 60) < 35
        if State.dlss5RayTrace and not lowFpsSkipBounce then
            if okS and typeof(sd) == "Vector3" and sd.Y > 0.04 then
                local okSun, hitSun = pcall(function() return workspace:Raycast(camPos, sd * 140, Fx.dlss5RayParams) end)
                if okSun and hitSun and hitSun.Instance then rtBlocked = 1 end
            end
            local dirs = {
                Vector3.new(0, -28, 0),
                Vector3.new(18, -6, 0),
                Vector3.new(-18, -6, 0),
                Vector3.new(0, -6, 18),
                Vector3.new(0, -6, -18),
            }
            local sumR, sumG, sumB, hits = 0, 0, 0, 0
            for _, dVec in ipairs(dirs) do
                local okB, hitB = pcall(function() return workspace:Raycast(camPos, dVec, Fx.aiWaterRayParams) end)
                if okB and hitB and hitB.Instance then
                    local c = hitB.Instance:IsA("Terrain") and sampleRtTerrainColor(hitB.Material) or hitB.Instance.Color
                    if c then
                        sumR = sumR + c.R
                        sumG = sumG + c.G
                        sumB = sumB + c.B
                        hits = hits + 1
                    end
                end
            end
            if hits > 0 then
                local rawCol = Color3.new(
                    math.clamp(sumR / hits, 0.35, 1),
                    math.clamp(sumG / hits, 0.35, 1),
                    math.clamp(sumB / hits, 0.35, 1)
                )
                rtBounce = Fx.rtBounceColor and Fx.rtBounceColor:Lerp(rawCol, 0.25) or rawCol
            end
        end
    end
    local ch2 = LocalPlayer and LocalPlayer.Character
    if ch2 then
        for _, desc in ipairs(ch2:GetChildren()) do
            if desc:IsA("BasePart") then
                local pl = desc:FindFirstChildOfClass("PointLight") or desc:FindFirstChildOfClass("SpotLight")
                if pl and pl.Name ~= "Kato_DLSS5_GI" and (tonumber(pl.Brightness) or 0) >= 1.8 then
                    skillFlash = 1
                    break
                end
            end
        end
    end
    local fps = tonumber(State.fps) or 0
    local scale = Fx.dlss5FpsScale or 1
    if fps > 5 then
        if fps < (fpsMin or 40) - 10 then
            scale = math.max(0.62, scale - 0.18)
        elseif fps < (fpsMin or 40) then
            scale = math.max(0.78, scale - 0.10)
        elseif fps >= (fpsMin or 40) + 8 then
            scale = math.min(1, scale + 0.08)
        end
    end
    local sIndoor = indoor
    local sWater = aiWater
    local sBright = aiBright
    local sFoliage = aiFoliage
    local sRtBlocked = rtBlocked
    local sAlt = altFactor
    local prev = Fx.dlss5Applied or {}
    local nowClock = os.clock()
    local coolOk = (nowClock - (Fx.lastAiApplyAt or 0)) >= 0.08
    local changed = (not Fx.dlss5ProbedOnce)
        or (skillFlash ~= (prev.skillFlash or 0))
        or (submerged ~= (prev.submerged or 0))
        or (Fx.aiMapType ~= prev.mapType)
        or (coolOk and (
            (math.abs(sIndoor - (prev.indoor or 0)) >= 0.04)
            or (math.abs(scale - (prev.scale or 1)) >= 0.06)
            or (math.abs(sWater - (prev.water or 0)) >= 0.06)
            or (math.abs(sBright - (prev.bright or 0)) >= 0.06)
            or (math.abs(sFoliage - (prev.foliage or 0)) >= 0.06)
            or (math.abs(sRtBlocked - (prev.rtBlocked or 0)) >= 0.08)
            or (math.abs(closeZoomVal - (prev.zoom or 0)) >= 0.10)
            or (math.abs(sAlt - (prev.alt or 0)) >= 0.08)
        ))
    Fx.dlss5ProbedOnce = true
    if changed then
        Fx.lastAiApplyAt = nowClock
        Fx.dlss5Applied = {
            indoor = sIndoor,
            scale = scale,
            water = sWater,
            bright = sBright,
            foliage = sFoliage,
            rtBlocked = sRtBlocked,
            zoom = closeZoomVal,
            alt = sAlt,
            skillFlash = skillFlash,
            submerged = submerged,
            mapType = Fx.aiMapType,
        }
    end
    Fx.lastCamZoom = closeZoomVal
    Fx.dlss5Indoor = sIndoor
    Fx.dlss5SunDot = sunDot
    Fx.dlss5FpsScale = scale
    Fx.aiWater = sWater
    Fx.aiBrightSurface = sBright
    Fx.aiFoliage = sFoliage
    Fx.aiFocusDist = aiFocus
    Fx.rtSunBlocked = sRtBlocked
    Fx.rtBounceColor = rtBounce
    Fx.aiAltFactor = sAlt
    Fx.aiSunElev = sunElev
    Fx.aiSkillFlash = skillFlash
    Fx.aiSubmerged = submerged
    return changed
end

function Fx.restoreDlss5Materials(sync)
    Fx.dlss5Token = Fx.dlss5Token + 1
    Fx.dlss5RestoreToken = (Fx.dlss5RestoreToken or 0) + 1
    local myRestoreTok = Fx.dlss5RestoreToken
    if Fx.origUse2022 ~= nil then
        pcall(rawSet, MaterialService, "Use2022Materials", Fx.origUse2022)
        Fx.origUse2022 = nil
    end
    if Fx.dlss5DescConn then
        pcall(function() Fx.dlss5DescConn:Disconnect() end)
        Fx.dlss5DescConn = nil
    end
    if not next(Fx.dlss5Mods) then return end
    if sync then
        for inst, props in pairs(Fx.dlss5Mods) do
            if inst and inst.Parent then
                for n, v in pairs(props) do pcall(rawSet, inst, n, v) end
            end
            Fx.dlss5Mods[inst] = nil
        end
        return
    end
    local cam = workspace.CurrentCamera
    local camPos = cam and cam.CFrame.Position or nil
    local pending = {}
    local t0 = os.clock()
    for inst, props in pairs(Fx.dlss5Mods) do
        if not inst or not inst.Parent then
            Fx.dlss5Mods[inst] = nil
        else
            local nearCam = false
            if camPos and inst:IsA("BasePart") then
                local sz = inst.Size
                local r = math.max(sz.X, sz.Y, sz.Z) * 0.6
                nearCam = (inst.Position - camPos).Magnitude <= (380 + r)
            end
            if (nearCam or not camPos) and (os.clock() - t0) < 0.005 then
                for k, v in pairs(props) do pcall(rawSet, inst, k, v) end
                Fx.dlss5Mods[inst] = nil
            else
                pending[#pending + 1] = inst
            end
        end
    end
    if #pending > 0 then
        task.spawn(function()
            local bt = os.clock()
            for _, inst in ipairs(pending) do
                if myRestoreTok ~= Fx.dlss5RestoreToken then break end
                local props = Fx.dlss5Mods[inst]
                if props then
                    if inst and inst.Parent then
                        for k, v in pairs(props) do pcall(rawSet, inst, k, v) end
                    end
                    Fx.dlss5Mods[inst] = nil
                end
                if (os.clock() - bt) >= 0.005 then
                    task.wait()
                    bt = os.clock()
                end
            end
        end)
    end
end

function Fx.isDlss5Candidate(inst, skipModels)
    if not inst:IsA("BasePart") or inst:IsA("Terrain") or inst.Material == Enum.Material.Water then return false end
    local _wn = string.lower(inst.Name)
    if _wn:find("water") or _wn:find("ocean") or _wn:find("sea") or _wn:find("liquid") or _wn:find("pool") or _wn:find("pond") or _wn:find("river") or _wn:find("lagoon") then return false end
    if inst.Transparency >= 0.65 then return false end
    local sz = inst.Size
    if sz.X < 1.2 and sz.Y < 1.2 and sz.Z < 1.2 then return false end
    local cam = workspace.CurrentCamera
    local p = inst.Parent
    while p and p ~= workspace do
        if p == cam then return false end
        local cached = skipModels and skipModels[p]
        if cached ~= nil then
            if cached then return false end
            break
        end
        if p:IsA("Tool") or p:IsA("Accessory") or (p:IsA("Model") and p:FindFirstChildOfClass("Humanoid")) then
            if skipModels then skipModels[p] = true end
            return false
        end
        p = p.Parent
    end
    return true
end

function Fx.enhanceDlss5Part(inst, strength, skipModels)
    if not Fx.isDlss5Candidate(inst, skipModels) then return end
    if not Fx.dlss5Mods[inst] then
        local okM, mat = pcall(rawGet, inst, "Material")
        local okR, ref = pcall(rawGet, inst, "Reflectance")
        local okCS, cs = pcall(rawGet, inst, "CastShadow")
        if not okM or not okR then return end
        Fx.dlss5Mods[inst] = { Material = mat, Reflectance = ref, CastShadow = okCS and cs or nil }
    end
    local orig = Fx.dlss5Mods[inst]
    local mat = orig.Material
    local baseRef = orig.Reflectance or 0
    local targetRef = baseRef
    local isCombat = (State.mode == "Combat")
    local fullRef = State.dlss5FullReflect
    local mScale = isCombat and (fullRef and 0.85 or 0.65) or (fullRef and 1.25 or 1.08)
    if mat == Enum.Material.Metal or mat == Enum.Material.DiamondPlate or mat == Enum.Material.CorrodedMetal then
        targetRef = math.max(baseRef, (0.26 + 0.24 * strength) * mScale)
    elseif mat == Enum.Material.Glass or mat == Enum.Material.Ice then
        targetRef = math.max(baseRef, (0.32 + 0.28 * strength) * mScale)
    elseif mat == Enum.Material.Marble or mat == Enum.Material.Granite then
        targetRef = math.max(baseRef, (0.20 + 0.20 * strength) * mScale)
    elseif mat == Enum.Material.SmoothPlastic or mat == Enum.Material.Plastic then
        if State.dlss5PbrReal then
            local nm = string.lower(inst.Name)
            local sz = inst.Size
            if not (nm:find("hitbox") or nm:find("water") or nm:find("glass") or nm:find("window") or nm:find("effect") or nm:find("aura")) then
                local col = inst.Color
                local r, g, b = col.R, col.G, col.B
                local maxC, minC = math.max(r, g, b), math.min(r, g, b)
                local sat = maxC - minC
                local targetMat = Enum.Material.Concrete
                local pbrRef = 0.03
                if nm:find("metal") or nm:find("iron") or nm:find("steel") or nm:find("gold") or nm:find("rail") or nm:find("pipe") or nm:find("gate") then
                    targetMat = Enum.Material.Metal
                    pbrRef = 0.22 * mScale
                elseif nm:find("wood") or nm:find("plank") or nm:find("log") or nm:find("dock") or nm:find("ship") or nm:find("table") or nm:find("chair") or nm:find("beam") then
                    targetMat = (math.max(sz.X, sz.Z) >= sz.Y * 2.2) and Enum.Material.WoodPlanks or Enum.Material.Wood
                    pbrRef = 0.02
                elseif nm:find("brick") then
                    targetMat = Enum.Material.Brick
                    pbrRef = 0.03
                elseif nm:find("floor") or nm:find("tile") or nm:find("marble") or nm:find("hall") then
                    targetMat = Enum.Material.Marble
                    pbrRef = 0.08 * mScale
                elseif nm:find("roof") or nm:find("rock") or nm:find("cliff") or nm:find("stone") then
                    targetMat = Enum.Material.Slate
                    pbrRef = 0.04
                elseif g > r * 1.10 and g > b * 1.10 and sz.Y <= math.max(sz.X, sz.Z) * 0.70 then
                    targetMat = Enum.Material.Grass
                    pbrRef = 0
                elseif r > g * 1.10 and r > b * 1.14 then
                    if maxC > 0.72 and sat < 0.35 then
                        targetMat = Enum.Material.Sand
                        pbrRef = 0
                    else
                        targetMat = (math.max(sz.X, sz.Z) >= sz.Y * 2.2) and Enum.Material.WoodPlanks or Enum.Material.Wood
                        pbrRef = 0.02
                    end
                elseif sat < 0.18 and maxC >= 0.26 and maxC < 0.45 then
                    targetMat = Enum.Material.Concrete
                    pbrRef = 0.03
                elseif maxC > 0.78 and sat < 0.16 and sz.X >= 6 and sz.Z >= 6 and sz.Y <= 4 then
                    targetMat = Enum.Material.Marble
                    pbrRef = 0.08 * mScale
                end
                -- Bảo vệ vật thể tối màu không bị đổi sang Metal/Slate gây đen kịt
                if maxC < 0.24 and (targetMat == Enum.Material.Metal or targetMat == Enum.Material.Slate or targetMat == Enum.Material.DiamondPlate or targetMat == Enum.Material.CorrodedMetal) then
                    targetMat = mat
                    pbrRef = math.min(baseRef, 0.04)
                end
                pcall(rawSet, inst, "Material", targetMat)
                targetRef = fullRef and math.max(pbrRef, (0.08 + 0.09 * strength) * mScale) or math.max(baseRef, pbrRef)
            else
                targetRef = baseRef
            end
        else
            pcall(rawSet, inst, "Material", mat)
            targetRef = fullRef and math.max(baseRef, (0.10 + 0.12 * strength) * mScale) or 0
        end
    elseif mat == Enum.Material.Slate or mat == Enum.Material.Asphalt or mat == Enum.Material.Basalt or mat == Enum.Material.Cobblestone or mat == Enum.Material.Pavement or mat == Enum.Material.Concrete or mat == Enum.Material.Rock or mat == Enum.Material.Brick then
        local pbrBoost = State.dlss5PbrReal and 0.03 or 0
        targetRef = fullRef and math.max(baseRef, (0.09 + 0.11 * strength) * mScale) or math.max(baseRef, (0.04 + 0.05 * strength + pbrBoost) * mScale)
    elseif fullRef then
        targetRef = math.max(baseRef, (0.08 + 0.10 * strength) * mScale)
    else
        targetRef = baseRef
    end
    local col = inst.Color
    if col then
        local cMax = math.max(col.R, col.G, col.B)
        if cMax < 0.22 then
            -- Vật thể rất tối: giữ phản chiếu thấp để không bị đen đặc khi bật Future/RTX
            targetRef = math.min(targetRef, math.min(baseRef, 0.05))
        elseif cMax < 0.40 then
            targetRef = math.min(targetRef, fullRef and 0.14 or 0.08)
        elseif col.R > 0.85 and col.G > 0.85 and col.B > 0.85 then
            targetRef = math.min(targetRef, fullRef and 0.26 or 0.18)
        end
    end
    local sz = inst.Size
    local nmCs = string.lower(inst.Name)
    local pNmCs = (inst.Parent and string.lower(inst.Parent.Name)) or ""
    local isLeaf = nmCs:find("leaf") or nmCs:find("leaves") or nmCs:find("foliage") or nmCs:find("canopy") or nmCs:find("tree") or nmCs:find("bush") or nmCs:find("palm") or nmCs:find("pine") or nmCs:find("oak")
        or pNmCs:find("tree") or pNmCs:find("leaf") or pNmCs:find("leaves") or pNmCs:find("foliage") or pNmCs:find("canopy") or pNmCs:find("bush") or pNmCs:find("palm") or pNmCs:find("pine") or pNmCs:find("oak")
    local isCharPart = (inst:FindFirstAncestorOfClass("Model") and inst:FindFirstAncestorOfClass("Model"):FindFirstChildOfClass("Humanoid"))
        or inst:FindFirstAncestorOfClass("Accessory")
        or inst:FindFirstAncestorOfClass("Tool")
    local isSkipFx = nmCs:find("grass") or nmCs:find("lamp") or nmCs:find("light") or nmCs:find("neon") or nmCs:find("aura") or nmCs:find("effect") or nmCs:find("vfx") or nmCs:find("wing") or nmCs:find("hitbox") or nmCs:find("slash") or nmCs:find("handle")
    if isLeaf and not isCharPart then
        pcall(rawSet, inst, "Reflectance", 0)
        if mat == Enum.Material.Plastic or mat == Enum.Material.SmoothPlastic or mat == Enum.Material.Fabric then
            pcall(rawSet, inst, "Material", Enum.Material.LeafyGrass)
        end
        if not Fx.leafColored then Fx.leafColored = setmetatable({}, { __mode = "k" }) end
        if not Fx.leafColored[inst] then
            Fx.leafColored[inst] = true
            local lh, ls, lv = Color3.toHSV(col)
            if lh >= 0.14 and lh <= 0.44 and ls > 0.18 then
                local nh = lh + (0.30 - lh) * 0.22
                local ns = math.clamp(ls * 0.78, 0.26, 0.56)
                local nv = math.clamp(lv * 0.98, 0.30, 0.80)
                pcall(rawSet, inst, "Color", Color3.fromHSV(nh, ns, nv))
            end
        end
    else
        local maxRef = fullRef and (isCombat and 0.34 or 0.44) or (isCombat and 0.20 or 0.30)
        pcall(rawSet, inst, "Reflectance", math.clamp(targetRef, 0, maxRef))
    end
    if (not isCharPart) and (not isSkipFx) then
        if isLeaf and inst.Transparency <= 0.60 and (sz.X >= 0.8 or sz.Y >= 0.8 or sz.Z >= 0.8) then
            pcall(rawSet, inst, "CastShadow", true)
        elseif inst.Transparency <= 0.45 and (sz.X >= 0.8 or sz.Y >= 0.8 or sz.Z >= 0.8) then
            pcall(rawSet, inst, "CastShadow", true)
        end
    end
end

local function maybeEnablePartShadow(inst)
    if not inst or not inst:IsA("BasePart") or inst.CastShadow then return end
    if inst.Transparency >= 0.90 then return end
    local mat = inst.Material
    if mat == Enum.Material.Neon or mat == Enum.Material.Water then return end
    local sz = inst.Size
    if sz.X < 0.25 and sz.Y < 0.25 and sz.Z < 0.25 then return end
    local nm = string.lower(inst.Name)
    if nm:find("hitbox") or nm:find("aura") or nm:find("vfx") or nm:find("slash") or nm:find("effect") or nm:find("wing") or nm:find("water") or nm:find("ocean") or nm:find("sea") or nm:find("liquid") or nm:find("pool") or nm:find("pond") or nm:find("river") or nm:find("lagoon") then return end
    if sz.Y <= 2.5 and math.max(sz.X, sz.Z) >= 120 then return end
    local acc = inst:FindFirstAncestorOfClass("Accessory") or inst:FindFirstAncestorOfClass("Tool")
    if acc then return end
    local ch = LocalPlayer and LocalPlayer.Character
    if ch and inst:IsDescendantOf(ch) and (sz.Magnitude > 9 or inst.Transparency > 0.12) then return end
    if not Fx.dlss5Mods[inst] then
        Fx.dlss5Mods[inst] = { CastShadow = false }
    elseif Fx.dlss5Mods[inst].CastShadow == nil then
        Fx.dlss5Mods[inst].CastShadow = false
    end
    pcall(rawSet, inst, "CastShadow", true)
end

function Fx.sampleScenePalette()
    local cam = workspace.CurrentCamera
    local camPos = cam and cam.CFrame.Position
    if not camPos then return 0.35, 0.50, 0.0 end
    local sumR, sumG, sumB, sumS, sumV, cnt = 0, 0, 0, 0, 0, 0
    local okList, list = pcall(function() return workspace:GetChildren() end)
    if okList and list then
        local function visit(obj, depth)
            if cnt >= 90 or depth > 3 then return end
            if obj:IsA("BasePart") then
                if obj.Transparency < 0.65 and obj.Material ~= Enum.Material.Neon and obj.Material ~= Enum.Material.Water then
                    local okP, pos = pcall(rawGet, obj, "Position")
                    if okP and pos and (pos - camPos).Magnitude <= 320 then
                        local c = obj.Color
                        local _, s, v = Color3.toHSV(c)
                        sumR, sumG, sumB = sumR + c.R, sumG + c.G, sumB + c.B
                        sumS, sumV = sumS + s, sumV + v
                        cnt = cnt + 1
                    end
                end
            elseif obj:IsA("Model") or obj:IsA("Folder") then
                if not obj:FindFirstChildOfClass("Humanoid") then
                    for _, ch in ipairs(obj:GetChildren()) do
                        visit(ch, depth + 1)
                        if cnt >= 90 then break end
                    end
                end
            end
        end
        for _, child in ipairs(list) do
            visit(child, 0)
            if cnt >= 90 then break end
        end
    end
    if cnt == 0 then return 0.35, 0.50, 0.0 end
    local avgS = sumS / cnt
    local avgV = sumV / cnt
    local coolBias = (sumB - sumR) / cnt
    -- Camera 5-ray view probe (cross-check what the player actually sees right now)
    local rS, rV, rCool, rCnt, skyHits = 0, 0, 0, 0, 0
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local ch = LocalPlayer and LocalPlayer.Character
    if ch then rp.FilterDescendantsInstances = { ch } end
    local cf = cam.CFrame
    local dirs = {
        cf.LookVector,
        (cf.LookVector + cf.RightVector * 0.28 + cf.UpVector * 0.16).Unit,
        (cf.LookVector - cf.RightVector * 0.28 + cf.UpVector * 0.16).Unit,
        (cf.LookVector + cf.RightVector * 0.25 - cf.UpVector * 0.18).Unit,
        (cf.LookVector - cf.RightVector * 0.25 - cf.UpVector * 0.18).Unit,
    }
    for _, d in ipairs(dirs) do
        local okR, res = pcall(function() return workspace:Raycast(cf.Position, d * 220, rp) end)
        if okR and res and res.Instance and res.Instance:IsA("BasePart") then
            local c = res.Instance.Color
            local _, hs, hv = Color3.toHSV(c)
            rS, rV, rCool = rS + hs, rV + hv, rCool + (c.B - c.R)
            rCnt = rCnt + 1
        else
            skyHits = skyHits + 1
        end
    end
    if rCnt > 0 then
        local cS = rS / rCnt
        local cV = rV / rCnt
        local cCool = rCool / rCnt
        avgS = avgS * 0.45 + cS * 0.55
        avgV = avgV * 0.45 + cV * 0.55
        coolBias = coolBias * 0.45 + cCool * 0.55
    end
    Fx.lastSkyHitRatio = skyHits / 5
    return avgS, avgV, coolBias
end

function Fx.enforceAllShadows(force)
    if not State.enabled or not alive then return end
    pcall(rawSet, Lighting, "GlobalShadows", true)
    local nowT = os.clock()
    if Fx.fixCharacterShadows and (force or (nowT - (Fx.lastCharShadowT or 0)) >= 10) then
        Fx.lastCharShadowT = nowT
        pcall(Fx.fixCharacterShadows)
    end
    if not Fx.shadowDescConn then
        Fx.shadowDescConn = track(workspace.DescendantAdded:Connect(function(inst)
            if State.enabled and alive and inst:IsA("BasePart") and not inst.CastShadow then
                maybeEnablePartShadow(inst)
            end
        end))
    end
    local cam = workspace.CurrentCamera
    local camPos = cam and cam.CFrame.Position
    if not camPos then return end
    if (not force) then
        if (nowT - (Fx.lastShadowSweepT or 0)) < 18 then return end
        if Fx.lastShadowCamPos and (camPos - Fx.lastShadowCamPos).Magnitude < 140 then return end
    end
    if Fx.shadowSweeping then return end
    Fx.shadowSweeping = true
    Fx.lastShadowSweepT = nowT
    Fx.lastShadowCamPos = camPos
    task.spawn(function()
        local checked = 0
        local okList, list = pcall(function() return workspace:GetDescendants() end)
        if okList and list then
            for _, inst in ipairs(list) do
                if not alive or not State.enabled then break end
                if inst:IsA("BasePart") and not inst.CastShadow and inst.Transparency < 0.90 then
                    local okSz, sz = pcall(rawGet, inst, "Size")
                    if okSz and sz and sz.Magnitude >= 0.35 then
                        local okPos, pos = pcall(rawGet, inst, "Position")
                        if okPos and pos and (pos - camPos).Magnitude <= 900 then
                            maybeEnablePartShadow(inst)
                        end
                    end
                end
                checked = checked + 1
                if checked % 120 == 0 then task.wait() end
            end
        end
        Fx.shadowSweeping = false
    end)
end

function Fx.fixCharacterShadows()
    local ch = LocalPlayer and LocalPlayer.Character
    if not ch then return end
    for _, inst in ipairs(ch:GetDescendants()) do
        if inst:IsA("BasePart") then
            local nm = string.lower(inst.Name)
            local isOversized = inst.Size.Magnitude > 9 or inst.Transparency > 0.12
            local isAcc = inst:FindFirstAncestorOfClass("Accessory") ~= nil or inst:FindFirstAncestorOfClass("Tool") ~= nil
            local isFx = nm:find("wing") or nm:find("aura") or nm:find("effect") or nm:find("vfx") or nm:find("hitbox") or nm:find("slash") or nm:find("handle") or nm:find("halo") or nm:find("tail") or nm:find("cape") or nm:find("sword") or nm:find("weapon")
            if isOversized or isAcc or isFx then
                pcall(rawSet, inst, "CastShadow", false)
            end
        end
    end
end

function Fx.applyDlss5Materials(delaySec)
    Fx.dlss5Token = Fx.dlss5Token + 1
    Fx.dlss5RestoreToken = (Fx.dlss5RestoreToken or 0) + 1
    if not (alive and State.enabled and State.dlss5 and (State.dlss5Material or State.dlss5PbrReal)) then
        Fx.restoreDlss5Materials()
        return
    end

    local myTok = Fx.dlss5Token
    local presetMult = (State.dlss5Preset == "Cinematic" and 1.25) or (State.dlss5Preset == "Balance" and 0.95) or (State.dlss5Preset == "Natural" and 0.55) or 1.0
    local strength = math.clamp((State.dlss5Strength or 0.75) * presetMult, 0.1, 1.15)
    pcall(Fx.fixCharacterShadows)
    if not Fx.dlss5DescConn then
        Fx.dlss5DescConn = track(workspace.DescendantAdded:Connect(function(inst)
            if alive and State.enabled and State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) and inst:IsA("BasePart") and inst.Transparency < 0.65 then
                local sz = inst.Size
                if sz.X >= 1.2 or sz.Y >= 1.2 or sz.Z >= 1.2 then
                    task.defer(function()
                        if alive and State.enabled and State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) and inst.Parent then
                            local pm = (State.dlss5Preset == "Cinematic" and 1.25) or (State.dlss5Preset == "Balance" and 0.95) or (State.dlss5Preset == "Natural" and 0.55) or 1.0
                            local st = math.clamp((State.dlss5Strength or 0.75) * pm, 0.1, 1.15)
                            Fx.enhanceDlss5Part(inst, st)
                        end
                    end)
                end
            end
        end))
    end
    task.spawn(function()
        if delaySec and delaySec > 0 then
            task.wait(delaySec)
            if not (alive and State.enabled and State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) and myTok == Fx.dlss5Token) then return end
        end
        local cam = workspace.CurrentCamera
        local camPos = cam and cam.CFrame.Position or nil
        local children = workspace:GetChildren()
        if camPos then
            table.sort(children, function(a, b)
                local pa = a:IsA("BasePart") and a.Position or (a:IsA("Model") and a:GetPivot().Position) or nil
                local pb = b:IsA("BasePart") and b.Position or (b:IsA("Model") and b:GetPivot().Position) or nil
                local da = pa and (pa - camPos).Magnitude or 1e9
                local db = pb and (pb - camPos).Magnitude or 1e9
                return da < db
            end)
        end
        local skipModels = {}
        local bt = os.clock()
        for _, child in ipairs(children) do
            if not (alive and State.enabled and State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) and myTok == Fx.dlss5Token) then break end
            if child:IsA("BasePart") then
                Fx.enhanceDlss5Part(child, strength, skipModels)
            else
                for _, inst in ipairs(child:GetDescendants()) do
                    if not (alive and State.enabled and State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) and myTok == Fx.dlss5Token) then break end
                    if inst:IsA("BasePart") then
                        Fx.enhanceDlss5Part(inst, strength, skipModels)
                    end
                    if (os.clock() - bt) >= 0.0045 then
                        task.wait()
                        bt = os.clock()
                    end
                end
            end
            if (os.clock() - bt) >= 0.0045 then
                task.wait()
                bt = os.clock()
            end
        end
    end)
end

local function restoreTamed()
    for inst, props in pairs(Tamed) do
        for n, v in pairs(props) do
            pcall(function() inst[n] = v end)
        end
        Tamed[inst] = nil
    end
end

local function restoreAll()
    restoreObj(Lighting)
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        restoreObj(terrain)
        local clouds = terrain:FindFirstChildOfClass("Clouds")
        if clouds then restoreObj(clouds) end
    end
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if sky then restoreObj(sky) end
    Fx.terrainBacked = false
    Fx.terrainModified = false
    for _, e in ipairs(Fx.muted) do restoreObj(e) end
    Fx.muted = {}
    destroyFx()
    if VisualUp then pcall(VisualUp.cleanup) end
    pcall(function()
        for _, ch in ipairs(Lighting:GetChildren()) do
            if ch.Name:find("^KatoShader_") or ch.Name:find("^KATO_") then
                pcall(function() ch:Destroy() end)
            end
        end
        if terrain then
            for _, ch in ipairs(terrain:GetChildren()) do
                if ch.Name:find("^KatoShader_") or ch.Name:find("^KATO_") then
                    pcall(function() ch:Destroy() end)
                end
            end
        end
    end)
    restoreTamed()
    Fx.restoreDlss5Materials(true)
    Fx.restoreLocalLightShadows()
    if Fx.aiRimHighlight then pcall(function() Fx.aiRimHighlight:Destroy() end); Fx.aiRimHighlight = nil end
    if Fx.aiAirPart then pcall(function() Fx.aiAirPart:Destroy() end); Fx.aiAirPart = nil; Fx.aiAirEmitter = nil end
    restoreTech()
    if Fx.userTouchedAtmo then Fx.savedUserTouchedAtmo = true end
    Fx.userTouchedAtmo = false
    Fx.dlss5ProbedOnce = false
    Fx.dlss5Applied = nil
    Fx.rtBounceColor = nil
    Fx.dlss5Indoor = 0
    Fx.aiWater = 0
    Fx.aiBrightSurface = 0
    Fx.aiFoliage = 0
    Fx.rtSunBlocked = 0
    Fx.aiSubmerged = 0
    Fx.lastSubmergedState = 0
    Fx.dlss5FpsScale = 1
    Fx.lastAppliedBright = nil
    Fx.lastAppliedAmb = nil
    Fx.lastAppliedClock = nil
    State.lockVals = nil
end

local toggleToken = 0
local function setEnabled(on)
    on = (on == true)
    if on == State.enabled then return end
    toggleToken = toggleToken + 1
    local myToggleTok = toggleToken
    Fx.dlss5RestoreToken = (Fx.dlss5RestoreToken or 0) + 1
    State.desiredEnabled = on
    if on then
        State.exitReason = nil
        State.enabled = true
        State.lockVals = nil
        Fx.lastAppliedBright = nil
        Fx.lastAppliedAmb = nil
        Fx.lastAppliedClock = nil
        Fx.dlss5SnapExposure = true
        Fx.dlss5ProbedOnce = false
        Fx.dlss5Applied = nil
        if Fx.savedUserTouchedAtmo and not State.safeSky then
            Fx.userTouchedAtmo = true
        end
        backup(Lighting, LIGHT_PROPS)
        Fx.muted = {}
        Fx.lastMute = 0
        if activeCfg().features.sunset and not SunsetScan.scanning and not SunsetScan.done then
            task.delay(1.5, function()
                if alive and State.enabled and toggleToken == myToggleTok and activeCfg().features.sunset and not SunsetScan.scanning and not SunsetScan.done then
                    startSunsetScan()
                end
            end)
        end
        -- Áp dụng ngay lập tức (đồng bộ) để tránh kẹt đồ họa gốc khi bấm OFF -> ON
        pcall(applyAll, true)
        if not State.safeSky and (State.future or State.ultraFuture or (State.dlss5 and State.dlss5Lighting)) then
            pcall(applyTech)
        end
        task.defer(function()
            if alive and State.enabled and toggleToken == myToggleTok then
                pcall(applyAll, true)
                if not State.safeSky and (State.future or State.ultraFuture or (State.dlss5 and State.dlss5Lighting)) then
                    pcall(applyTech)
                end
                if State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) then
                    pcall(Fx.applyDlss5Materials)
                end
                if State.mode == "Scenery" then
                    task.spawn(function()
                        local n = 0
                        for _, child in ipairs(workspace:GetChildren()) do
                            if not (alive and State.enabled and toggleToken == myToggleTok and State.mode == "Scenery") then break end
                            for _, inst in ipairs(child:GetDescendants()) do
                                if not (alive and State.enabled and toggleToken == myToggleTok and State.mode == "Scenery") then break end
                                if not Tamed[inst] and (inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight")) then
                                    local okB, br = pcall(rawGet, inst, "Brightness")
                                    if okB and type(br) == "number" and br > 2.2 then
                                        Tamed[inst] = { Brightness = br }
                                        pcall(rawSet, inst, "Brightness", math.min(3.2, 2.2 + (br - 2.2) * 0.30))
                                    end
                                end
                                n = n + 1
                                if n >= 400 then n = 0; task.wait() end
                            end
                        end
                    end)
                end
            end
        end)
    else
        State.enabled = false
        State.lockVals = nil
        Fx.lastAppliedBright = nil
        Fx.lastAppliedAmb = nil
        Fx.lastAppliedClock = nil
        pcall(restoreAll)
    end
end

local SKILL_CLASSES = {
    ParticleEmitter = true, Beam = true, Trail = true,
    PointLight = true, SpotLight = true, SurfaceLight = true,
}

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

local function applySkillEnhancements(inst, nightBoost)
    local c = State.Combat
    local f = c.features
    if Tamed[inst] then return end
    local props = {}
    nightBoost = nightBoost or 1
    if inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
        local le = inst.LightEmission
        props.LightEmission = le
        local isAdditiveBlackBg = le >= 0.35
        local targetLe = le
        if f.skillLightOn and not isAdditiveBlackBg then
            targetLe = math.clamp(targetLe * (0.76 + c.skillLight * 0.24) * nightBoost, 0, 0.94)
        elseif f.skillLightOn and isAdditiveBlackBg then
            targetLe = math.clamp(targetLe * (0.92 + c.skillLight * 0.08), 0.35, 1.0)
        end
        if f.tame and not isAdditiveBlackBg and targetLe > c.lightCap then targetLe = c.lightCap end
        pcall(rawSet, inst, "LightEmission", targetLe)
        if f.tame and isAdditiveBlackBg and le > c.lightCap then
            softenTransparency(inst, props, math.clamp((le - c.lightCap) / math.max(0.05, 1 - c.lightCap) * 0.22, 0, 0.28))
        end
        if f.skillDetailOn then
            local detMult = math.clamp(c.skillDetail, 0.25, 2.2)
            local sizeMult = math.min(1.08, 0.88 + detMult * 0.15)
            if inst:IsA("ParticleEmitter") then
                if math.abs(sizeMult - 1) > 0.02 then
                    local okS, seq = pcall(function() return inst.Size end)
                    if okS and typeof(seq) == "NumberSequence" then
                        props.Size = seq
                        local kps = {}
                        for idx, kp in ipairs(seq.Keypoints) do
                            local val = math.max(0, kp.Value * sizeMult)
                            local env = math.clamp(kp.Envelope * (0.76 + detMult * 0.11), 0, val)
                            kps[idx] = NumberSequenceKeypoint.new(kp.Time, val, env)
                        end
                        pcall(function() inst.Size = NumberSequence.new(kps) end)
                    end
                end
                local okR, rate = pcall(rawGet, inst, "Rate")
                if okR and typeof(rate) == "number" and rate > 0 then
                    props.Rate = rate
                    pcall(function() inst.Rate = math.clamp(rate * (0.82 + detMult * 0.16), 1, 140) end)
                end
            elseif inst:IsA("Beam") then
                local okW0, w0 = pcall(rawGet, inst, "Width0")
                local okW1, w1 = pcall(rawGet, inst, "Width1")
                if okW0 and typeof(w0) == "number" then
                    props.Width0 = w0
                    pcall(rawSet, inst, "Width0", math.max(0, w0 * sizeMult))
                end
                if okW1 and typeof(w1) == "number" then
                    props.Width1 = w1
                    pcall(rawSet, inst, "Width1", math.max(0, w1 * sizeMult))
                end
            elseif inst:IsA("Trail") then
                local okT, tr = pcall(rawGet, inst, "Lifetime")
                if okT and typeof(tr) == "number" then
                    props.Lifetime = tr
                    pcall(rawSet, inst, "Lifetime", math.clamp(tr * (0.84 + detMult * 0.14), 0.05, 4))
                end
            end
        end
    else
        local br = inst.Brightness
        props.Brightness = br
        local targetBr = br
        if f.skillLightOn then targetBr = math.clamp(targetBr * (0.76 + c.skillLight * 0.24) * nightBoost, 0, 15) end
        if f.tame and targetBr > c.lampCap then targetBr = c.lampCap end
        pcall(rawSet, inst, "Brightness", targetBr)
        if f.skillDetailOn then
            local okRg, rg = pcall(rawGet, inst, "Range")
            if okRg and typeof(rg) == "number" then
                props.Range = rg
                pcall(rawSet, inst, "Range", math.max(0, rg * math.clamp(0.86 + c.skillDetail * 0.15, 0.5, 2.1)))
            end
        end
    end
    Tamed[inst] = props
end

local onDescendant
do
    local cachedPos, cachedClock, burstClock, burstCount = nil, 0, 0, 0
    local cachedNightBoost, nightClock = 1, 0
    onDescendant = function(inst)
        if not (alive and State.enabled and State.mode == "Combat") then return end
        if Tamed[inst] or not SKILL_CLASSES[inst.ClassName] then return end
        local iName = string.lower(inst.Name)
        local pName = inst.Parent and string.lower(inst.Parent.Name) or ""
        if iName:find("haki") or iName:find("ken") or iName:find("instinct") or iName:find("observation") or pName:find("haki") or pName:find("ken") or pName:find("instinct") then return end
        local bNow = os.clock()
        if not inst.Parent then return end
        if bNow - burstClock > 0.04 then
            burstClock = bNow
            burstCount = 0
        end
        burstCount = burstCount + 1
        if burstCount > 6 then return end
        if bNow - cachedClock >= 0.20 then
            cachedClock = bNow
            local char = LocalPlayer.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            cachedPos = root and root.Position or nil
        end
        if bNow - nightClock >= 1.0 then
            nightClock = bNow
            local _, _, nf = computeTimeProfile()
            cachedNightBoost = 1 + nf * 0.16
        end
        if not cachedPos then return end
        local pos = effectPosition(inst)
        if not pos then return end
        if (pos - cachedPos).Magnitude > State.Combat.skillRadius then return end
        State.skills = State.skills + 1
        applySkillEnhancements(inst, cachedNightBoost)
    end
end
track(workspace.DescendantAdded:Connect(function(inst)
    if not (alive and State.enabled and State.mode == "Combat") then return end
    if not SKILL_CLASSES[inst.ClassName] then return end
    pcall(onDescendant, inst)
end))

do
    local lastClockApply, lastClockVal = 0, -1
    track(Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
        if alive and State.enabled and (not State.safeSky) and not (State.mode == "Combat" and State.Combat.lock) then
            local now = os.clock()
            local ct = Lighting.ClockTime
            if now - lastClockApply >= 2.0 and math.abs(ct - lastClockVal) >= 0.50 then
                lastClockApply = now
                lastClockVal = ct
                pcall(applyAll, false)
            end
        end
    end))
end
task.spawn(function()
    while alive do
        task.wait(5.0)
        if not alive then break end
        if State.enabled and State.mode == "Combat" then
            pcall(function()
                local o = Orig[Lighting]
                local p = PRESETS.Combat
                if State.Combat.lock and State.lockVals then
                    Lighting.Brightness = math.clamp(State.lockVals.b, 0, 6)
                    Lighting.ExposureCompensation = math.clamp(State.lockVals.e, -3, 3)
                    Lighting.ClockTime = State.lockVals.clock
                elseif o and not (State.dlss5 and State.dlss5Lighting) then
                    local t = tick()
                    local k = (math.sin(t * 0.35) + 1) / 2
                    local _, _, nightFactor = computeTimeProfile()
                    local cf = State.Combat.features
                    local rawSun = computeSunsetFactor()
                    local warmSunFactor = cf.warmSunFixed and 0.95 or 0
                    local sunsetFactor = (cf.sunset and (not cf.blueMoonFixed)) and rawSun or 0
                    local sunGlow = math.max(sunsetFactor, warmSunFactor)
                    local blueMoonFactor = cf.blueMoonFixed and 0.90 or 0
                    local effN = cf.warmSunFixed and (nightFactor * 0.15) or nightFactor
                    if o.ColorShift_Top then
                        local baseWarm = p.warm:Lerp(Color3.fromRGB(234, 245, 255), (sunsetFactor > 0.03) and (k * 0.08) or (k * 0.40))
                        baseWarm = baseWarm:Lerp(Color3.fromRGB(116, 156, 232), effN * 0.30)
                        if sunGlow > 0.03 then
                            baseWarm = baseWarm:Lerp(Color3.fromRGB(255, 142, 86), sunGlow * (cf.warmSunFixed and 0.86 or 0.68))
                        elseif blueMoonFactor > 0.03 then
                            baseWarm = baseWarm:Lerp(Color3.fromRGB(108, 172, 255), blueMoonFactor * 0.62)
                        end
                        Lighting.ColorShift_Top = o.ColorShift_Top:Lerp(baseWarm, math.clamp(p.warmMix + sunGlow * (cf.warmSunFixed and 0.66 or 0.45) + blueMoonFactor * 0.28, 0, 0.92))
                    end
                    if Fx.cc and (cf.color or sunGlow > 0.03 or blueMoonFactor > 0.03) then
                        local tc = p.tint:Lerp(Color3.fromRGB(242, 249, 255), (sunsetFactor > 0.03) and (((math.sin(t * 0.25) + 1) / 2) * 0.08) or (((math.sin(t * 0.25) + 1) / 2) * 0.40))
                        tc = tc:Lerp(Color3.fromRGB(184, 214, 252), effN * 0.22)
                        if sunGlow > 0.03 then
                            tc = tc:Lerp(Color3.fromRGB(255, 194, 148), math.clamp(sunGlow * (cf.warmSunFixed and 0.42 or 0.32), 0, 0.48))
                        elseif blueMoonFactor > 0.03 then
                            tc = tc:Lerp(Color3.fromRGB(142, 194, 255), blueMoonFactor * 0.32)
                        end
                        Fx.cc.TintColor = tc
                    end
                end
            end)
        end
    end
end)

local hbFrames = 0
local lastWatch = 0
local lastLoopBeat = os.clock()
local startMainLoop
track(RunService.Heartbeat:Connect(function()
    if not alive then return end
    hbFrames = hbFrames + 1
    if hbFrames % 12 == 0 and State.enabled and State.dlss5 and State.dlss5Lighting and State.dlss5AiAuto and State.dlss5Preset ~= "Natural" and Fx.dof and Fx.dof.Enabled and Fx.dlss5RayParams then
        local cam = workspace.CurrentCamera
        if cam then
            local camCF = cam.CFrame
            local cp, cl = camCF.Position, camCF.LookVector
            local moved = (not Fx.hbLastCamPos) or (cp - Fx.hbLastCamPos).Magnitude > 1.5 or (not Fx.hbLastCamLook) or cl:Dot(Fx.hbLastCamLook) < 0.9985
            local targetDist = Fx.aiFocusDist or 140
            if moved then
                Fx.hbLastCamPos = cp
                Fx.hbLastCamLook = cl
                local okF, hitF = pcall(function() return workspace:Raycast(cp, cl * 200, Fx.dlss5RayParams) end)
                targetDist = (okF and hitF) and math.clamp(hitF.Distance, 10, 180) or 140
                Fx.aiFocusDist = targetDist
            end
            local ch = LocalPlayer and LocalPlayer.Character
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            local spd = (hrp and hrp.AssemblyLinearVelocity) and hrp.AssemblyLinearVelocity.Magnitude or 0
            local spdF = math.clamp(spd / 65, 0, 1)
            Fx.aiSpeedFactor = spdF
            local cur = Fx.dof.FocusDistance or 120
            Fx.dof.FocusDistance = cur + (targetDist - cur) * (0.12 + spdF * 0.10)
            local targetRad = math.clamp(targetDist * 2.30 + spdF * 240, 130, 520)
            local curR = Fx.dof.InFocusRadius or 130
            Fx.dof.InFocusRadius = curR + (targetRad - curR) * 0.14
        end
    end
    if hbFrames % 6 == 0 and Fx.aiAirPart and Fx.aiAirPart.Parent then
        local cam = workspace.CurrentCamera
        if cam then Fx.aiAirPart.CFrame = CFrame.new(cam.CFrame.Position + cam.CFrame.LookVector * 12) end
    end
    if hbFrames % 6 == 0 and State.enabled and (not State.safeSky) and State.dlss5 and State.dlss5Lighting and State.dlss5AiAuto and Fx.aiTargetExposure ~= nil and not (State.mode == "Combat" and activeCfg().lock) then
        local curE = tonumber(Lighting.ExposureCompensation) or Fx.aiTargetExposure
        if math.abs(Fx.aiTargetExposure - curE) > 0.004 then pcall(rawSet, Lighting, "ExposureCompensation", curE + (Fx.aiTargetExposure - curE) * 0.08) end
    end
    if hbFrames % 12 == 0 and State.enabled and State.skillFlashGuard and Fx.lastAppliedBright then
        local _cb = tonumber(Lighting.Brightness) or Fx.lastAppliedBright
        if (_cb - Fx.lastAppliedBright) > 0.65 and os.clock() > (Fx.flashGuardUntil or 0) then
            Fx.flashGuardUntil = os.clock() + 0.55
            task.defer(function() if alive and State.enabled then pcall(applyAll, false) end end)
            task.delay(0.58, function() if alive and State.enabled then pcall(applyAll, false) end end)
        end
    end
    if hbFrames % 30 == 0 and State.enabled then
        local cam = workspace.CurrentCamera
        local terr = Fx.cachedTerrain or workspace:FindFirstChildOfClass("Terrain")
        if terr and not Fx.cachedTerrain then Fx.cachedTerrain = terr end
        if cam and terr then
            local cp = cam.CFrame.Position
            local okV, mats = pcall(function()
                return terr:ReadVoxels(Region3.new(Vector3.new(cp.X - 2, cp.Y - 2, cp.Z - 2), Vector3.new(cp.X + 2, cp.Y + 2, cp.Z + 2)):ExpandToGrid(4), 4)
            end)
            local sub = (okV and type(mats) == "table" and mats[1] and mats[1][1] and mats[1][1][1] == Enum.Material.Water) and 1 or 0
            if sub ~= (Fx.lastSubmergedState or 0) then
                local prevSub = Fx.lastSubmergedState or 0
                Fx.lastSubmergedState = sub
                Fx.aiSubmerged = sub
                if prevSub == 1 and sub == 0 then
                    local keepAtmo = Fx.userTouchedAtmo or (activeCfg().features and (activeCfg().features.warmSunFixed or activeCfg().features.blueMoonFixed))
                    if not keepAtmo then
                        pcall(function()
                            local lo = Orig[Lighting]
                            if lo then
                                if lo.FogColor ~= nil then Lighting.FogColor = lo.FogColor end
                                if lo.FogStart ~= nil then Lighting.FogStart = lo.FogStart end
                                if lo.FogEnd ~= nil then Lighting.FogEnd = lo.FogEnd end
                            end
                            if Fx.atm then
                                if Fx.atmOwn then
                                    pcall(function() Fx.atm:Destroy() end)
                                else
                                    restoreObj(Fx.atm)
                                end
                                Fx.atm = nil
                                Fx.atmOwn = false
                            end
                        end)
                    end
                end
                pcall(applyAll, false)
            end
        end
    end
    if hbFrames % 15 ~= 0 then return end
    local now = os.clock()
    if now - lastWatch >= 3 then
        lastWatch = now
        if gui and not gui.Parent then pcall(mountGui) end
        if gui and not gui.Enabled then pcall(rawSet, gui, "Enabled", true) end
        if mini and not mini.Visible then pcall(rawSet, mini, "Visible", true) end
        if now - lastLoopBeat > 6 and startMainLoop then pcall(startMainLoop) end
    end
end))
task.spawn(function()
    local last = tick()
    local ramTick = 0
    while alive do
        task.wait(0.8)
        if not alive then break end
        local now = tick()
        State.fps = hbFrames / math.max(0.001, now - last)
        hbFrames, last = 0, now
        State.ping = getPingMs()
        ramTick = ramTick + 1
        if ramTick >= 5 then
            ramTick = 0
            local ok, v = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
            State.ram = ok and tonumber(v) or 0
        end
    end
end)

local C = {
    bg = Color3.fromRGB(11, 12, 15),
    surface = Color3.fromRGB(16, 17, 22),
    card = Color3.fromRGB(20, 22, 28),
    cardTop = Color3.fromRGB(25, 28, 36),
    row = Color3.fromRGB(15, 16, 21),
    bar = Color3.fromRGB(13, 14, 18),
    btn = Color3.fromRGB(28, 31, 40),
    btnHover = Color3.fromRGB(38, 42, 54),
    btnMuted = Color3.fromRGB(22, 24, 31),
    input = Color3.fromRGB(12, 13, 17),
    on = Color3.fromRGB(16, 62, 50),
    onSolid = Color3.fromRGB(16, 185, 129),
    onStroke = Color3.fromRGB(52, 211, 153),
    onSoft = Color3.fromRGB(15, 48, 39),
    onText = Color3.fromRGB(214, 252, 236),
    off = Color3.fromRGB(58, 24, 34),
    offStroke = Color3.fromRGB(244, 102, 122),
    offSoft = Color3.fromRGB(46, 20, 29),
    offText = Color3.fromRGB(255, 214, 220),
    sel = Color3.fromRGB(24, 48, 86),
    selStroke = Color3.fromRGB(56, 189, 248),
    selText = Color3.fromRGB(224, 242, 254),
    gold = Color3.fromRGB(251, 191, 36),
    goldSoft = Color3.fromRGB(44, 35, 18),
    reset = Color3.fromRGB(64, 42, 18),
    resetStroke = Color3.fromRGB(251, 176, 36),
    save = Color3.fromRGB(18, 52, 72),
    saveStroke = Color3.fromRGB(56, 189, 248),
    stroke = Color3.fromRGB(42, 46, 58),
    strokeLight = Color3.fromRGB(72, 79, 98),
    text = Color3.fromRGB(244, 246, 250),
    sub = Color3.fromRGB(156, 163, 180),
    dim = Color3.fromRGB(104, 112, 130),
}
local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold
local MAIN_W, MAIN_H = 632, 592

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    o.Parent = parent
    return o
end

local function formatInGameAge()
    local elapsed = math.max(0, math.floor(os.clock() - startClock))
    local hours = math.floor(elapsed / 3600)
    local mins = math.floor((elapsed % 3600) / 60)
    local secs = elapsed % 60
    if hours > 0 then
        return ("%d giờ %02d phút"):format(hours, mins)
    elseif mins > 0 then
        return ("%d phút %02d giây"):format(mins, secs)
    else
        return ("%d giây"):format(secs)
    end
end

local gui = Instance.new("ScreenGui")
gui.Name = "KATO_" .. HttpService:GenerateGUID(false):sub(1, 6)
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
    if alive and not parent then task.defer(mountGui) end
end))

local function destroy()
    if VisualUp then pcall(VisualUp.cleanup) end
    if not alive and not ENV.Kato_Shader then return end
    alive = false
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    table.clear(connections)
    State.enabled = false
    restoreAll()
    setFpsTarget(nil)
    pcall(function() gui:Destroy() end)
    ENV.Kato_Shader = nil
end

local saveGraphicsSettings
local teleportQueued = false

local function getQueueOnTeleport()
    if type(queue_on_teleport) == "function" then return queue_on_teleport end
    if type(queueonteleport) == "function" then return queueonteleport end
    if syn and type(syn.queue_on_teleport) == "function" then return syn.queue_on_teleport end
    if fluxus and type(fluxus.queue_on_teleport) == "function" then return fluxus.queue_on_teleport end
    if krnl and type(krnl.queue_on_teleport) == "function" then return krnl.queue_on_teleport end
    return nil
end

local function queueAutoLoad(force)
    if not (State.autoLoad or State.autoLoadGame) then return end
    if not force and teleportQueued then return end
    local qot = getQueueOnTeleport()
    if not qot then return end
    local baseCode = nil
    if type(ENV.Kato_Shader_AutoLoadCode) == "string" and #ENV.Kato_Shader_AutoLoadCode > 0 then
        baseCode = ENV.Kato_Shader_AutoLoadCode
    elseif type(ENV.Kato_Shader_Source) == "string" and #ENV.Kato_Shader_Source > 0 then
        baseCode = ENV.Kato_Shader_Source
    elseif type(isfile) == "function" and type(readfile) == "function" then
        for _, path in ipairs({ CONFIG.SCRIPT_FILE, "KatoShaderPC (1) (9).lua", "KatoShaderPC.lua", "scripts/" .. CONFIG.SCRIPT_FILE, "scripts/KatoShaderPC (1) (9).lua", "Kato/" .. CONFIG.SCRIPT_FILE, "workspace/" .. CONFIG.SCRIPT_FILE }) do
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
        ENV.Kato_Shader_AutoLoadCode = baseCode
        local targetPlaceId = tonumber(game.PlaceId) or 0
        local payload
        local modeAll = State.autoLoadGame and "true" or "false"
        payload = ('local E=(getgenv and getgenv())or shared;E.Kato_Shader_AutoLoadCode=%q;local URL=%q;local PID=%d;local ALL=%s;task.spawn(function()if not game:IsLoaded()then game.Loaded:Wait()end;local P=game:GetService("Players");while not P.LocalPlayer do task.wait(0.2)end;task.wait(1.0);local J=tostring(game.PlaceId or 0)..":"..tostring(game.JobId or "");if E._KatoAutoLoadJob==J and E.Kato_Shader then return end;local H=game:GetService("HttpService");local allow=ALL or ((tonumber(game.PlaceId) or 0)==PID);if type(isfile)=="function" and type(readfile)=="function" then local ok,ex=pcall(isfile,%q);if ok and ex then local okR,raw=pcall(readfile,%q);if okR and type(raw)=="string" then local okJ,d=pcall(function()return H:JSONDecode(raw)end);if okJ and type(d)=="table" then if d.autoLoadGame==true then allow=true elseif d.autoLoad==true and (tonumber(game.PlaceId) or 0)==PID then allow=true elseif d.autoLoadGame==false and d.autoLoad==false then allow=false end end end end end;if not allow then return end;if E.Kato_Shader and E._KatoAutoLoadJob~=J then pcall(function()if E.Kato_Shader.Destroy then E.Kato_Shader.Destroy()end end);E.Kato_Shader=nil end;for _i=1,8 do if E._KatoAutoLoadJob==J and E.Kato_Shader then return end;local okF,f=pcall(loadstring,E.Kato_Shader_AutoLoadCode);if okF and type(f)=="function" and pcall(f) and E.Kato_Shader then E._KatoAutoLoadJob=J;return end;if type(URL)=="string" and #URL>0 then local okH,src=pcall(function()return game:HttpGet(URL)end);if okH and type(src)=="string" and #src>100 then local okL,f2=pcall(loadstring,src);if okL and type(f2)=="function" and pcall(f2) and E.Kato_Shader then E._KatoAutoLoadJob=J;return end end end;task.wait(1.8)end end)'):format(baseCode, CONFIG.RAW_URL or "", targetPlaceId, modeAll, CONFIG.SAVE_FILE, CONFIG.SAVE_FILE)
        local okQ = pcall(qot, payload)
        if okQ then teleportQueued = true end
    end
end
pcall(function()
    track(LocalPlayer.OnTeleport:Connect(function(state)
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
            if State.autoLoad or State.autoLoadGame then
                queueAutoLoad(true)
            end
        elseif state == Enum.TeleportState.Failed then
            teleportQueued = false
            if State.autoLoad or State.autoLoadGame then task.delay(0.5, function() if alive and (State.autoLoad or State.autoLoadGame) then pcall(queueAutoLoad, true) end end) end
        end
    end))
end)
pcall(function()
    local ts = game:GetService("TeleportService")
    if ts and ts.TeleportInitFailed then
        track(ts.TeleportInitFailed:Connect(function()
            teleportQueued = false
            if alive and (State.autoLoad or State.autoLoadGame) then task.delay(0.5, function() if alive and (State.autoLoad or State.autoLoadGame) then pcall(queueAutoLoad, true) end end) end
        end))
    end
end)
pcall(function()
    track(game.Close:Connect(function() destroy() end))
end)
pcall(function()
    if type(game.BindToClose) == "function" then
        game:BindToClose(function() destroy() end)
    end
end)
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
            if p == LocalPlayer then destroy() end
        end))
    end)
    pcall(function()
        track(LocalPlayer.AncestryChanged:Connect(function(_, parent)
            if not parent then destroy() end
        end))
    end)
    pcall(function()
        track(GuiService.ErrorMessageChanged:Connect(function(msg)
            if tostring(msg) ~= "" then destroy() end
        end))
    end)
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

local main = new("Frame", {
    Name = "Main",
    Size = UDim2.fromOffset(MAIN_W, MAIN_H),
    Position = UDim2.fromOffset(74, 42),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.05,
    BorderSizePixel = 0,
    Active = true,
    ClipsDescendants = true,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 14) }, main)
local _mainStroke = new("UIStroke", { Color = C.strokeLight, Thickness = 1, Transparency = 0.35 }, main)
new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(18, 20, 26)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(11, 12, 16)),
    }),
    Rotation = 90,
}, main)
local mainScale = new("UIScale", { Scale = 1 }, main)
Fx.UI = Fx.UI or {}
Fx.UI.ts = game:GetService("TweenService")
Fx.UI.twQuick = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
Fx.UI.twSwitch = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

-- Luminous Studio aurora accent bar
local topGlow = new("Frame", { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -48, 0, 2), BackgroundColor3 = Color3.fromRGB(255, 255, 255), BackgroundTransparency = 0.22, BorderSizePixel = 0, ZIndex = 4 }, main)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, topGlow)
new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(52, 211, 153)),
        ColorSequenceKeypoint.new(0.45, Color3.fromRGB(96, 165, 250)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(242, 206, 124)),
    }),
}, topGlow)

local titleBar = new("Frame", {
    Name = "TitleBar",
    Position = UDim2.fromOffset(10, 10),
    Size = UDim2.new(1, -20, 0, 44),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.06,
    BorderSizePixel = 0,
    ZIndex = 3,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, titleBar)
new("UIStroke", { Color = C.strokeLight, Thickness = 1, Transparency = 0.56 }, titleBar)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(24, 26, 33), Color3.fromRGB(17, 19, 25)), Rotation = 90 }, titleBar)

local _titleHalo = new("Frame", { Position = UDim2.fromOffset(12, 14), Size = UDim2.fromOffset(16, 16), BackgroundColor3 = Color3.fromRGB(52, 211, 153), BackgroundTransparency = 0.78, BorderSizePixel = 0 }, titleBar)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, _titleHalo)
local titleDot = new("Frame", { Position = UDim2.fromOffset(16, 18), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Color3.fromRGB(52, 211, 153), BorderSizePixel = 0 }, titleBar)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, titleDot)
new("TextLabel", {
    Position = UDim2.fromOffset(32, 0),
    Size = UDim2.fromOffset(118, 44),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 15,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "KATO VISUAL",
}, titleBar)
local studioBadge = new("TextLabel", {
    Position = UDim2.fromOffset(148, 12),
    Size = UDim2.fromOffset(48, 20),
    BackgroundColor3 = C.goldSoft,
    BorderSizePixel = 0,
    Font = FONT_BOLD,
    TextSize = 10,
    TextColor3 = C.gold,
    Text = "PRO",
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, studioBadge)
new("UIStroke", { Color = C.gold, Thickness = 1, Transparency = 0.55 }, studioBadge)

local aiChip = new("TextLabel", {
    Position = UDim2.fromOffset(202, 12),
    Size = UDim2.fromOffset(30, 20),
    Visible = false,
    BackgroundColor3 = C.sel,
    BorderSizePixel = 0,
    Font = FONT_BOLD,
    TextSize = 10,
    TextColor3 = C.selText,
    Text = "AI",
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, aiChip)
new("UIStroke", { Color = C.selStroke, Thickness = 1, Transparency = 0.50 }, aiChip)

local headerStatusPill = new("Frame", {
    Position = UDim2.new(1, -250, 0, 10),
    Size = UDim2.fromOffset(94, 24),
    BackgroundColor3 = C.onSoft,
    BorderSizePixel = 0,
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, headerStatusPill)
new("UIStroke", { Color = C.onStroke, Thickness = 1, Transparency = 0.52 }, headerStatusPill)
local headerStatusDot = new("Frame", { Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = C.onStroke, BorderSizePixel = 0 }, headerStatusPill)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, headerStatusDot)
local headerStatusLbl = new("TextLabel", { Position = UDim2.fromOffset(23, 0), Size = UDim2.new(1, -26, 1, 0), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.onText, TextXAlignment = Enum.TextXAlignment.Left, Text = "ĐANG BẬT" }, headerStatusPill)

local dragPill = new("TextLabel", {
    Position = UDim2.new(1, -148, 0, 10),
    Size = UDim2.fromOffset(82, 24),
    BackgroundColor3 = Color3.fromRGB(18, 22, 33),
    BorderSizePixel = 0,
    Font = FONT,
    TextSize = 11,
    TextColor3 = C.sub,
    Text = "Kéo để dời",
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, dragPill)
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.35 }, dragPill)

local actHide
local btnHeaderHide = new("TextButton", {
    Position = UDim2.new(1, -58, 0, 9),
    Size = UDim2.fromOffset(48, 26),
    BackgroundColor3 = C.btn,
    BorderSizePixel = 0,
    Font = FONT_BOLD,
    TextSize = 12,
    TextColor3 = C.text,
    Text = "Ẩn",
    AutoButtonColor = true,
    Active = true,
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(0, 9) }, btnHeaderHide)
new("UIStroke", { Color = C.strokeLight, Thickness = 1, Transparency = 0.55 }, btnHeaderHide)

-- Left Sidebar Navigation (exact 156px width)
local sidebar = new("Frame", {
    Name = "Sidebar",
    Position = UDim2.fromOffset(10, 62),
    Size = UDim2.fromOffset(156, MAIN_H - 72),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.08,
    BorderSizePixel = 0,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, sidebar)
new("UIStroke", { Color = C.strokeLight, Thickness = 1, Transparency = 0.52 }, sidebar)
new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(18, 20, 26), Color3.fromRGB(13, 14, 19)), Rotation = 90 }, sidebar)

new("TextLabel", {
    Position = UDim2.fromOffset(14, 14),
    Size = UDim2.fromOffset(128, 14),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 10,
    TextColor3 = C.dim,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "DANH MỤC CHẾ ĐỘ",
}, sidebar)

local tabBar = new("Frame", {
    Name = "TabBar",
    Position = UDim2.fromOffset(10, 34),
    Size = UDim2.fromOffset(136, 308),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
}, sidebar)

-- Clean modern Quick Summary card
local sideQuickCard = new("Frame", {
    Position = UDim2.new(0, 8, 1, -152),
    Size = UDim2.new(1, -16, 0, 74),
    BackgroundColor3 = C.card,
    BorderSizePixel = 0,
}, sidebar)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, sideQuickCard)
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.25 }, sideQuickCard)
new("TextLabel", { Position = UDim2.fromOffset(10, 6), Size = UDim2.new(1, -20, 0, 12), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 9, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "TÓM TẮT" }, sideQuickCard)
local sideDlssLbl = new("TextLabel", { Position = UDim2.fromOffset(10, 21), Size = UDim2.new(1, -20, 0, 15), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.selStroke, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "DLSS: BẬT" }, sideQuickCard)
local sideAiLbl = new("TextLabel", { Position = UDim2.fromOffset(10, 38), Size = UDim2.new(1, -20, 0, 15), BackgroundTransparency = 1, Font = FONT, TextSize = 10, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "AI: Sẵn sàng" }, sideQuickCard)
local sideFpsLbl = new("TextLabel", { Position = UDim2.fromOffset(10, 54), Size = UDim2.new(1, -20, 0, 15), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.onStroke, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "FPS: Mặc định" }, sideQuickCard)

-- Clean modern Game Status card (shows real game name + live shader state, never "Ugc")
local sideFooter = new("Frame", {
    Position = UDim2.new(0, 8, 1, -70),
    Size = UDim2.new(1, -16, 0, 62),
    BackgroundColor3 = C.card,
    BorderSizePixel = 0,
}, sidebar)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, sideFooter)
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.25 }, sideFooter)
new("TextLabel", {
    Position = UDim2.fromOffset(10, 7),
    Size = UDim2.new(1, -20, 0, 12),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 9,
    TextColor3 = C.gold,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "TRẠNG THÁI",
}, sideFooter)
local sideModeLbl = new("TextLabel", {
    Position = UDim2.fromOffset(10, 22),
    Size = UDim2.new(1, -20, 0, 16),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 11,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Text = "Combat • Bật",
}, sideFooter)
local sideGameLbl = new("TextLabel", {
    Position = UDim2.fromOffset(10, 40),
    Size = UDim2.new(1, -20, 0, 15),
    BackgroundTransparency = 1,
    Font = FONT,
    TextSize = 10,
    TextColor3 = C.sub,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Text = "Đang tải...",
}, sideFooter)

-- Center Content Scroll: width 422 - PaddingRight 8 = exact 414px card width (10px left + 394px content + 10px right!)
local scroll = new("ScrollingFrame", {
    Name = "ContentScroll",
    Position = UDim2.fromOffset(176, 62),
    Size = UDim2.fromOffset(446, MAIN_H - 72),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = Color3.fromRGB(96, 165, 250),
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
}, main)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, scroll)
new("UIPadding", { PaddingTop = UDim.new(0, 1), PaddingLeft = UDim.new(0, 0), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 16) }, scroll)

-- Right Telemetry Rail: width 216 - PaddingRight 6 = exact 210px card width (10px left + 190px content + 10px right!)
local rightPanel = new("ScrollingFrame", {
    Name = "RightPerfPanel",
    Position = UDim2.fromOffset(612, 62),
    Size = UDim2.fromOffset(216, MAIN_H - 74),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = C.gold,
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
    Visible = false,
}, main)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, rightPanel)
new("UIPadding", { PaddingTop = UDim.new(0, 1), PaddingLeft = UDim.new(0, 0), PaddingRight = UDim.new(0, 6), PaddingBottom = UDim.new(0, 16) }, rightPanel)

local function makeCard(parent, order, height)
    local f = new("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BackgroundTransparency = 0.05,
        BorderSizePixel = 0,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 12) }, f)
    new("UIStroke", { Color = C.strokeLight, Thickness = 1, Transparency = 0.62 }, f)
    new("UIGradient", { Color = ColorSequence.new(C.cardTop, C.card), Rotation = 90 }, f)
    return f
end

local function makeCardHeader(parent, title, accentColor)
    local bar = new("Frame", {
        Position = UDim2.fromOffset(12, 10),
        Size = UDim2.fromOffset(3, 14),
        BackgroundColor3 = accentColor or C.gold,
        BorderSizePixel = 0,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
    new("TextLabel", {
        Position = UDim2.fromOffset(22, 7),
        Size = UDim2.new(1, -34, 0, 20),
        BackgroundTransparency = 1,
        Font = FONT_BOLD,
        TextSize = 11,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = title,
    }, parent)
    local div = new("Frame", {
        Position = UDim2.fromOffset(12, 30),
        Size = UDim2.new(1, -24, 0, 1),
        BackgroundColor3 = accentColor or C.strokeLight,
        BackgroundTransparency = 0.62,
        BorderSizePixel = 0,
    }, parent)
    new("UIGradient", {
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.15),
            NumberSequenceKeypoint.new(0.45, 0.55),
            NumberSequenceKeypoint.new(1, 1),
        }),
    }, div)
end

local function makeRichLabel(parent, x, y, w, h, size)
    return new("TextLabel", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        BackgroundTransparency = 1,
        Font = FONT,
        TextSize = size or 13,
        LineHeight = 1.25,
        TextScaled = false,
        RichText = true,
        TextWrapped = true,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Text = "",
    }, parent)
end

local function syncBtnAccent(b, colVal)
    if not b then return end
    local st = b:FindFirstChildOfClass("UIStroke")
    if not st then return end
    if colVal == C.on or colVal == C.onSolid then
        st.Color = C.onStroke
        st.Transparency = 0.40
    elseif colVal == C.sel then
        st.Color = C.selStroke
        st.Transparency = 0.40
    elseif colVal == C.off then
        st.Color = C.offStroke
        st.Transparency = 0.48
    elseif colVal == C.reset then
        st.Color = C.resetStroke
        st.Transparency = 0.48
    elseif colVal == C.save then
        st.Color = C.saveStroke
        st.Transparency = 0.45
    else
        st.Color = C.strokeLight
        st.Transparency = 0.65
    end
end

local function makeActionButton(parent, text, x, y, w, h, bgCol, onClick, textSize)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = bgCol or C.btn,
        BorderSizePixel = 0,
        Font = FONT_BOLD,
        TextSize = textSize or 12,
        TextScaled = false,
        TextWrapped = true,
        TextColor3 = C.text,
        Text = text,
        Active = true,
        AutoButtonColor = true,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, b)
    new("UIGradient", { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(212, 222, 240)), Rotation = 90 }, b)
    local st = new("UIStroke", { Color = C.strokeLight, Thickness = 1, Transparency = 0.60 }, b)
    syncBtnAccent(b, bgCol or C.btn)
    track(b.MouseEnter:Connect(function()
        if not alive then return end
        if Fx.UI.ts then Fx.UI.ts:Create(st, Fx.UI.twQuick, { Transparency = 0.12 }):Play() else st.Transparency = 0.12 end
    end))
    track(b.MouseLeave:Connect(function()
        if not alive then return end
        syncBtnAccent(b, b.BackgroundColor3)
    end))
    track(b.MouseButton1Click:Connect(function() pcall(onClick) end))
    return b
end

track(btnHeaderHide.MouseButton1Click:Connect(function() pcall(actHide) end))

-- Sliding pill switch helper (used for true modern Studio UI toggles)
local function setSwitchVisual(btn, isOn, accentColor)
    if not btn then return end
    local trackObj = btn:FindFirstChild("SwitchTrack")
    local knobObj = trackObj and trackObj:FindFirstChild("SwitchKnob")
    local st = btn:FindFirstChildOfClass("UIStroke")
    local onCol = accentColor or C.onSolid
    local bgTarget = isOn and Color3.fromRGB(16, 26, 36):Lerp(onCol, 0.16) or C.row
    local trkTarget = isOn and onCol or Color3.fromRGB(38, 47, 66)
    local knbPos = isOn and UDim2.fromOffset(18, 2) or UDim2.fromOffset(2, 2)
    local knbCol = isOn and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(174, 186, 208)
    local stCol = isOn and (accentColor or C.onStroke) or Color3.fromRGB(48, 58, 82)
    local stTr = isOn and 0.34 or 0.44
    if Fx.UI.ts and Fx.UI.twSwitch and (State.fps or 60) >= 28 then
        if trackObj and knobObj then
            Fx.UI.ts:Create(trackObj, Fx.UI.twSwitch, { BackgroundColor3 = trkTarget }):Play()
            Fx.UI.ts:Create(knobObj, Fx.UI.twSwitch, { Position = knbPos, BackgroundColor3 = knbCol }):Play()
        end
        if st then Fx.UI.ts:Create(st, Fx.UI.twSwitch, { Color = stCol, Transparency = stTr }):Play() end
        Fx.UI.ts:Create(btn, Fx.UI.twSwitch, { BackgroundColor3 = bgTarget }):Play()
    else
        if trackObj and knobObj then
            trackObj.BackgroundColor3 = trkTarget
            knobObj.Position = knbPos
            knobObj.BackgroundColor3 = knbCol
        end
        if st then st.Color = stCol; st.Transparency = stTr end
        btn.BackgroundColor3 = bgTarget
    end
end

local function makeSwitchRow(parent, labelText, x, y, w, h, onClick, textSize)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = C.row,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
        Active = true,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, b)
    local st = new("UIStroke", { Color = Color3.fromRGB(40, 48, 66), Thickness = 1, Transparency = 0.35 }, b)
    local lbl = new("TextLabel", {
        Name = "SwitchLabel",
        Position = UDim2.fromOffset(11, 0),
        Size = UDim2.new(1, -56, 1, 0),
        BackgroundTransparency = 1,
        Font = FONT_BOLD,
        TextSize = textSize or 11,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = labelText,
    }, b)
    local swTrack = new("Frame", {
        Name = "SwitchTrack",
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(34, 18),
        BackgroundColor3 = Color3.fromRGB(36, 43, 58),
        BorderSizePixel = 0,
    }, b)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, swTrack)
    new("Frame", {
        Name = "SwitchKnob",
        Position = UDim2.fromOffset(2, 2),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Color3.fromRGB(168, 178, 198),
        BorderSizePixel = 0,
    }, swTrack)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, swTrack.SwitchKnob)
    track(b.MouseEnter:Connect(function() if alive then if Fx.UI.ts then Fx.UI.ts:Create(st, Fx.UI.twQuick, { Transparency = 0.12 }):Play() else st.Transparency = 0.12 end end end))
    track(b.MouseLeave:Connect(function() if alive then if Fx.UI.ts then Fx.UI.ts:Create(st, Fx.UI.twQuick, { Transparency = 0.44 }):Play() else st.Transparency = 0.44 end end end))
    track(b.MouseButton1Click:Connect(function() pcall(onClick) end))
    return b, lbl
end

local refreshUI
local refreshStats

local function serializeMode(cfg)
    local featCopy = {}
    for k, v in pairs(cfg.features) do
        featCopy[k] = v and true or false
    end
    local out = {
        bright = cfg.bright,
        brightAuto = cfg.brightAuto and true or false,
        contrast = cfg.contrast,
        vibrance = cfg.vibrance,
        shadowSoft = cfg.shadowSoft,
        atmDensity = cfg.atmDensity,
        features = featCopy,
    }
    if cfg.scenery ~= nil then
        out.scenery = cfg.scenery
        out.envReflect = cfg.envReflect
        out.dofFar = cfg.dofFar
        out.sunRays = cfg.sunRays
        out.waterReflect = cfg.waterReflect
        out.cloudCover = cfg.cloudCover
        out.fogHaze = cfg.fogHaze
        out.starBoost = cfg.starBoost
    else
        out.skillLight = cfg.skillLight
        out.skillDetail = cfg.skillDetail
        out.skillRadius = cfg.skillRadius
        out.lightCap = cfg.lightCap
        out.lampCap = cfg.lampCap
        out.bloomCap = cfg.bloomCap
        out.nightBoost = cfg.nightBoost
        out.sharpness = cfg.sharpness
        out.lock = cfg.lock and true or false
    end
    return out
end

local function applyLoadedMode(target, src)
    if type(src) ~= "table" then return end
    if type(src.brightAuto) == "boolean" then target.brightAuto = src.brightAuto end
    if tonumber(src.bright) and not target.brightAuto then target.bright = math.clamp(tonumber(src.bright), -2, 2) end
    if tonumber(src.contrast) then target.contrast = math.clamp(tonumber(src.contrast), -0.8, 0.8) end
    if tonumber(src.vibrance) then target.vibrance = math.clamp(tonumber(src.vibrance), -0.8, 0.8) end
    if tonumber(src.shadowSoft) then target.shadowSoft = math.clamp(tonumber(src.shadowSoft), 0, 1) end
    if tonumber(src.atmDensity) then target.atmDensity = math.clamp(tonumber(src.atmDensity), 0, 2) end
    if target.scenery ~= nil then
        if tonumber(src.scenery) then target.scenery = math.clamp(math.floor(tonumber(src.scenery)), 1, 3) end
        if tonumber(src.envReflect) then target.envReflect = math.clamp(tonumber(src.envReflect), 0, 1) end
        if tonumber(src.dofFar) then target.dofFar = math.clamp(tonumber(src.dofFar), 0, 0.5) end
        if tonumber(src.sunRays) then target.sunRays = math.clamp(tonumber(src.sunRays), 0, 2.5) end
        if tonumber(src.waterReflect) then target.waterReflect = math.clamp(tonumber(src.waterReflect), 0, 1) end
        if tonumber(src.cloudCover) then target.cloudCover = math.clamp(tonumber(src.cloudCover), 0, 1) end
        if tonumber(src.fogHaze) then target.fogHaze = math.clamp(tonumber(src.fogHaze), 0, 2.5) end
        if tonumber(src.starBoost) then target.starBoost = math.clamp(tonumber(src.starBoost), 0.2, 2.5) end
    else
        if tonumber(src.skillLight) then target.skillLight = math.clamp(tonumber(src.skillLight), 0, 3) end
        if tonumber(src.skillDetail) then target.skillDetail = math.clamp(tonumber(src.skillDetail), 0.25, 3) end
        if tonumber(src.skillRadius) then target.skillRadius = math.clamp(math.floor(tonumber(src.skillRadius)), 10, 250) end
        if tonumber(src.lightCap) then target.lightCap = math.clamp(tonumber(src.lightCap), 0.05, 1) end
        if tonumber(src.lampCap) then target.lampCap = math.clamp(tonumber(src.lampCap), 0.2, 10) end
        if tonumber(src.bloomCap) then target.bloomCap = math.clamp(tonumber(src.bloomCap), 0.05, 0.6) end
        if tonumber(src.nightBoost) then target.nightBoost = math.clamp(tonumber(src.nightBoost), -0.3, 0.5) end
        if tonumber(src.sharpness) then target.sharpness = math.clamp(tonumber(src.sharpness), 0.5, 1.8) end
        if type(src.lock) == "boolean" then target.lock = src.lock end
    end
    if type(src.features) == "table" then
        for k, _ in pairs(target.features) do
            if type(src.features[k]) == "boolean" then target.features[k] = src.features[k] end
        end
    end
end
saveGraphicsSettings = function()
    local payload = {
        enabled = State.enabled,
        mode = State.mode,
        future = State.future,
        ultraFuture = State.ultraFuture,
        dlss5 = State.dlss5,
        dlss5Preset = State.dlss5Preset,
        dlss5Strength = State.dlss5Strength,
        dlss5Material = State.dlss5Material,
        dlss5PbrReal = State.dlss5PbrReal,
        dlss5FullReflect = State.dlss5FullReflect,
        dlss5RayTrace = State.dlss5RayTrace,
        dlss5AiAuto = State.dlss5AiAuto,
        aiParticles = State.aiParticles,
        aiRimLight = State.aiRimLight,
        fxGoldenHour = State.fxGoldenHour,
        fxCyberNeon = State.fxCyberNeon,
        fxSoftCinema = State.fxSoftCinema,
        fxCrispHDR = State.fxCrispHDR,
        fxCinema4K = State.fxCinema4K,
        fxAnime = State.fxAnime,
        fxPastel = State.fxPastel,
        fxNoir = State.fxNoir,
        fxAutumn = State.fxAutumn,
        fxOceanBlue = State.fxOceanBlue,
        dlss5Lighting = State.dlss5Lighting,
        autoLoad = State.autoLoad,
        autoLoadGame = State.autoLoadGame,
        autoTone = State.autoTone,
        uiScaleMain = State.uiScaleMain,
        dynamicTod = State.dynamicTod,
        rimDof = State.rimDof,
        smartWater = State.smartWater,
        exposureGuard = State.exposureGuard,
        smartSunRays = State.smartSunRays,
        pbrPolish = State.pbrPolish,
        aerialMist = State.aerialMist,
        cinematicVignette = State.cinematicVignette,
        lockClockTime = State.lockClockTime,
        proClockTime = State.proClockTime,
        proGradeOn = State.proGradeOn,
        proFovOn = State.proFovOn,
        proFov = State.proFov,
        proBright = State.proBright,
        proExp = State.proExp,
        proContrast = State.proContrast,
        proSat = State.proSat,
        proBloom = State.proBloom,
        weatherType = State.weatherType,
        lookLut = State.lookLut,
        filmGrain = State.filmGrain,
        letterboxOn = State.letterboxOn,
        motionBlurOn = State.motionBlurOn,
        volClouds = State.volClouds,
        stormLightning = State.stormLightning,
        autumnLeaves = State.autumnLeaves,
        warmLantern = State.warmLantern,
        splitTone = State.splitTone,
        proClarity = State.proClarity,
        chromaticOn = State.chromaticOn,
        camRoll = State.camRoll,
        cleanPlayers = State.cleanPlayers,
        hideCoreGui = State.hideCoreGui,
        autoRealTimeCombo = State.autoRealTimeCombo,
        moodPack = State.moodPack,
        showSun = State.showSun ~= false,
        showMoon = State.showMoon ~= false,
        sharpBoost = State.sharpBoost == true,
        nightBright = State.nightBright == true,
        robloxGfxAuto = State.robloxGfxAuto,
        robloxGfxLevel = State.robloxGfxLevel,
        fpsCustomActive = State.fpsCustomActive,
        customFps = State.customFps,
        Combat = serializeMode(State.Combat),
        Scenery = serializeMode(State.Scenery),
    }
    local okJson, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if okJson and type(encoded) == "string" then
        ENV.Kato_Shader_SavedConfig = encoded
        if type(writefile) == "function" then pcall(writefile, CONFIG.SAVE_FILE, encoded) end
        State.saveStatusUntil = tick() + 1.6
        task.delay(1.65, function()
            if alive and refreshUI then pcall(refreshUI) end
        end)
    end
    if refreshUI then pcall(refreshUI) end
end

local function loadGraphicsSettings()
    local raw = nil
    if type(isfile) == "function" and type(readfile) == "function" then
        local okExists, exists = pcall(isfile, CONFIG.SAVE_FILE)
        if okExists and exists then
            local okRead, content = pcall(readfile, CONFIG.SAVE_FILE)
            if okRead and type(content) == "string" and #content > 0 then raw = content end
        end
    end
    if not raw and type(ENV.Kato_Shader_SavedConfig) == "string" then raw = ENV.Kato_Shader_SavedConfig end
    if not raw then return end
    local okDec, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okDec or type(data) ~= "table" then return end
    if type(data.enabled) == "boolean" then State.desiredEnabled = data.enabled end
    if data.mode == "Combat" or data.mode == "Scenery" then State.mode = data.mode end
    if type(data.future) == "boolean" then State.future = data.future end
    if type(data.ultraFuture) == "boolean" then State.ultraFuture = data.ultraFuture end
    if State.ultraFuture then State.future = false; State.safeSky = false
    elseif State.future then State.ultraFuture = false; State.safeSky = false end
    if type(data.dlss5) == "boolean" then State.dlss5 = data.dlss5 end
    if data.dlss5Preset == "Default" or data.dlss5Preset == "Balance" or data.dlss5Preset == "Natural" or data.dlss5Preset == "Cinematic" then State.dlss5Preset = data.dlss5Preset end
    if tonumber(data.dlss5Strength) then State.dlss5Strength = math.clamp(math.floor(tonumber(data.dlss5Strength) * 100 + 0.5) / 100, 0.1, 1) end
    if type(data.dlss5Material) == "boolean" then State.dlss5Material = data.dlss5Material end
    if type(data.dlss5PbrReal) == "boolean" then State.dlss5PbrReal = data.dlss5PbrReal end
    if type(data.dlss5FullReflect) == "boolean" then State.dlss5FullReflect = data.dlss5FullReflect end
    if type(data.dlss5RayTrace) == "boolean" then State.dlss5RayTrace = data.dlss5RayTrace end
    if type(data.dlss5AiAuto) == "boolean" then State.dlss5AiAuto = data.dlss5AiAuto end
    if type(data.aiParticles) == "boolean" then State.aiParticles = data.aiParticles end
    if type(data.aiRimLight) == "boolean" then State.aiRimLight = data.aiRimLight end
    if type(data.fxGoldenHour) == "boolean" then State.fxGoldenHour = data.fxGoldenHour end
    if type(data.fxCyberNeon) == "boolean" then State.fxCyberNeon = data.fxCyberNeon end
    if type(data.fxSoftCinema) == "boolean" then State.fxSoftCinema = data.fxSoftCinema end
    if type(data.fxCrispHDR) == "boolean" then State.fxCrispHDR = data.fxCrispHDR end
    if type(data.fxCinema4K) == "boolean" then State.fxCinema4K = data.fxCinema4K end
    if type(data.fxAnime) == "boolean" then State.fxAnime = data.fxAnime end
    if type(data.fxPastel) == "boolean" then State.fxPastel = data.fxPastel end
    if type(data.fxNoir) == "boolean" then State.fxNoir = data.fxNoir end
    if type(data.fxAutumn) == "boolean" then State.fxAutumn = data.fxAutumn end
    if type(data.fxOceanBlue) == "boolean" then State.fxOceanBlue = data.fxOceanBlue end
    if type(data.dlss5Lighting) == "boolean" then State.dlss5Lighting = data.dlss5Lighting end
    if type(data.autoLoad) == "boolean" then State.autoLoad = data.autoLoad end
    if type(data.autoLoadGame) == "boolean" then State.autoLoadGame = data.autoLoadGame end
    if type(data.autoTone) == "string" then State.autoTone = data.autoTone end
    if tonumber(data.uiScaleMain) then State.uiScaleMain = math.clamp(math.floor(tonumber(data.uiScaleMain) * 100 + 0.5) / 100, 0.5, 2.0) end
    if type(data.dynamicTod) == "boolean" then State.dynamicTod = data.dynamicTod end
    if type(data.rimDof) == "boolean" then State.rimDof = data.rimDof end
    if type(data.smartWater) == "boolean" then State.smartWater = data.smartWater end
    if type(data.exposureGuard) == "boolean" then State.exposureGuard = data.exposureGuard end
    if type(data.smartSunRays) == "boolean" then State.smartSunRays = data.smartSunRays end
    if type(data.pbrPolish) == "boolean" then State.pbrPolish = data.pbrPolish end
    if type(data.aerialMist) == "boolean" then State.aerialMist = data.aerialMist end
    if type(data.cinematicVignette) == "boolean" then State.cinematicVignette = data.cinematicVignette end
    if type(data.lockClockTime) == "boolean" then State.lockClockTime = data.lockClockTime end
    if type(data.proClockTime) == "number" then State.proClockTime = math.clamp(data.proClockTime, 0, 24) end
    if type(data.proGradeOn) == "boolean" then State.proGradeOn = data.proGradeOn end
    if type(data.proFovOn) == "boolean" then State.proFovOn = data.proFovOn end
    if type(data.proFov) == "number" then State.proFov = math.clamp(data.proFov, 50, 100) end
    if type(data.proBright) == "number" then State.proBright = math.clamp(data.proBright, 0.5, 4.0) end
    if type(data.proExp) == "number" then State.proExp = math.clamp(data.proExp, -1.0, 1.0) end
    if type(data.proContrast) == "number" then State.proContrast = math.clamp(data.proContrast, -0.5, 0.8) end
    if type(data.proSat) == "number" then State.proSat = math.clamp(data.proSat, -0.8, 0.8) end
    if type(data.proBloom) == "number" then State.proBloom = math.clamp(data.proBloom, 0, 1.2) end
    if type(data.weatherType) == "string" then State.weatherType = data.weatherType end
    if type(data.lookLut) == "string" then State.lookLut = data.lookLut end
    if type(data.filmGrain) == "boolean" then State.filmGrain = data.filmGrain end
    if type(data.letterboxOn) == "boolean" then State.letterboxOn = data.letterboxOn end
    if type(data.motionBlurOn) == "boolean" then State.motionBlurOn = data.motionBlurOn end
    if type(data.volClouds) == "boolean" then State.volClouds = data.volClouds end
    if type(data.stormLightning) == "boolean" then State.stormLightning = data.stormLightning end
    if type(data.autumnLeaves) == "boolean" then State.autumnLeaves = data.autumnLeaves end
    if type(data.warmLantern) == "boolean" then State.warmLantern = data.warmLantern end
    if type(data.splitTone) == "string" then State.splitTone = data.splitTone end
    if type(data.proClarity) == "number" then State.proClarity = math.clamp(data.proClarity, 0, 1.0) end
    if type(data.chromaticOn) == "boolean" then State.chromaticOn = data.chromaticOn end
    if type(data.camRoll) == "number" then State.camRoll = math.clamp(data.camRoll, -25, 25) end
    if type(data.cleanPlayers) == "boolean" then State.cleanPlayers = data.cleanPlayers end
    if type(data.hideCoreGui) == "boolean" then State.hideCoreGui = data.hideCoreGui end
    if type(data.autoRealTimeCombo) == "boolean" then State.autoRealTimeCombo = data.autoRealTimeCombo end
    if type(data.moodPack) == "string" then State.moodPack = data.moodPack end
    if type(data.showSun) == "boolean" then State.showSun = data.showSun end
    if type(data.showMoon) == "boolean" then State.showMoon = data.showMoon end
    if type(data.sharpBoost) == "boolean" then State.sharpBoost = data.sharpBoost end
    if type(data.nightBright) == "boolean" then State.nightBright = data.nightBright end
    if type(data.robloxGfxAuto) == "boolean" then applyRobloxGraphics(data.robloxGfxAuto, tonumber(data.robloxGfxLevel) or State.robloxGfxLevel) end
    if type(data.fpsCustomActive) == "boolean" and tonumber(data.customFps) then applyCustomFps(tonumber(data.customFps), data.fpsCustomActive) end
    applyLoadedMode(State.Combat, data.Combat)
    applyLoadedMode(State.Scenery, data.Scenery)
    if fit then pcall(fit) end
end

local function restoreForModeSwitch()
    restoreObj(Lighting)
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        restoreObj(terrain)
        local clouds = terrain:FindFirstChildOfClass("Clouds")
        if clouds then restoreObj(clouds) end
    end
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if sky then restoreObj(sky) end
    Fx.terrainModified = false
    for _, e in ipairs(Fx.muted) do restoreObj(e) end
    Fx.muted = {}
    Fx.lastMute = 0
    if Fx.atm then
        if Fx.atmOwn then
            pcall(rawSet, Fx.atm, "Density", 0)
        else
            restoreObj(Fx.atm)
        end
    end
    if Fx.bloom then pcall(rawSet, Fx.bloom, "Enabled", false) end
    if Fx.cc then pcall(rawSet, Fx.cc, "Enabled", false) end
    if Fx.rays then pcall(rawSet, Fx.rays, "Enabled", false) end
    if Fx.dof then
        pcall(rawSet, Fx.dof, "Enabled", false)
        pcall(rawSet, Fx.dof, "FarIntensity", 0)
    end
    restoreTamed()
    State.lockVals = nil
end

local function setMode(m)
    local prevMode = State.mode
    State.mode = m
    if refreshUI then pcall(refreshUI) end
    if prevMode ~= m then
        if State.enabled then
            task.defer(function()
                if alive and State.enabled then
                    pcall(restoreForModeSwitch)
                    if activeCfg().features.sunset and not SunsetScan.scanning and not SunsetScan.done then startSunsetScan() end
                    pcall(applyAll)
                end
            end)
        else
            State.lockVals = nil
            task.defer(restoreTamed)
        end
    elseif State.enabled then
        if activeCfg().features.sunset and not SunsetScan.scanning and not SunsetScan.done then startSunsetScan() end
        task.defer(function()
            if alive and State.enabled then pcall(applyAll) end
        end)
        if m == "Scenery" then
            task.spawn(function()
                local n = 0
                for _, child in ipairs(workspace:GetChildren()) do
                    if not (alive and State.enabled and State.mode == "Scenery") then break end
                    for _, inst in ipairs(child:GetDescendants()) do
                        if not (alive and State.enabled and State.mode == "Scenery") then break end
                        if not Tamed[inst] and (inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight")) then
                            local okB, br = pcall(rawGet, inst, "Brightness")
                            if okB and type(br) == "number" and br > 2.2 then
                                Tamed[inst] = { Brightness = br }
                                pcall(rawSet, inst, "Brightness", math.min(3.2, 2.2 + (br - 2.2) * 0.30))
                            end
                        end
                        n = n + 1
                        if n >= 400 then n = 0; task.wait() end
                    end
                end
            end)
        end
    end
end

local lastToggleAt = 0
local function actToggle()
    local now = os.clock()
    if now - lastToggleAt < 0.15 then return end
    lastToggleAt = now
    local nextOn = not State.enabled
    pcall(setEnabled, nextOn)
    if refreshUI then pcall(refreshUI) end
end
local function actMode() setMode(State.mode == "Combat" and "Scenery" or "Combat") end
local fpsHud

actHide = function()
    State.hidden = not State.hidden
    main.Visible = not State.hidden
    if fpsHud then fpsHud.Visible = State.hidden end
    if not State.hidden then
        ENV.Kato_Z = (ENV.Kato_Z or 1000) + 1
        gui.DisplayOrder = ENV.Kato_Z
        if refreshUI then pcall(refreshUI) end
    else
        if refreshStats then pcall(refreshStats) end
    end
end

local function actSafeSky()
    State.safeSky = not State.safeSky
    if State.safeSky then
        pcall(function()
            restoreObj(Lighting)
            restoreTech()
            local terr = workspace:FindFirstChildOfClass("Terrain")
            if terr then
                restoreObj(terr)
                local cl = terr:FindFirstChildOfClass("Clouds")
                if cl then restoreObj(cl) end
            end
            local sk = Lighting:FindFirstChildOfClass("Sky")
            if sk then restoreObj(sk) end
            for _, e in ipairs(Fx.muted) do restoreObj(e) end
            Fx.muted = {}
            if Fx.atm then
                if Fx.atmOwn then pcall(function() Fx.atm:Destroy() end) else restoreObj(Fx.atm) end
                Fx.atm = nil
                Fx.atmOwn = false
            end
        end)
        if State.enabled then pcall(applyAll, true) end
    else
        if State.enabled then
            pcall(applyAll, true)
            pcall(applyTech)
        end
    end
    if refreshUI then pcall(refreshUI) end
end

local function actAutoLoad()
    State.autoLoad = not State.autoLoad
    if saveGraphicsSettings then pcall(saveGraphicsSettings) end
    if State.autoLoad then pcall(queueAutoLoad, true) end
    refreshUI()
end

Fx.UI = Fx.UI or {}
Fx.UI.syncAutoLoadGame = function()
    local loaderPaths = { "autoexec/KatoShader_AutoLoad.lua", "../autoexec/KatoShader_AutoLoad.lua" }
    if not State.autoLoadGame then
        if type(delfile) == "function" then
            for _, lp in ipairs(loaderPaths) do
                pcall(delfile, lp)
            end
        elseif type(writefile) == "function" then
            for _, lp in ipairs(loaderPaths) do
                if type(isfile) == "function" then
                    local okEx, ex = pcall(isfile, lp)
                    if okEx and ex then pcall(writefile, lp, "-- KatoShader AutoLoad Game: OFF\n") end
                end
            end
        end
        Fx.UI.autoLoadGameStatus = nil
        return
    end
    local baseCode = nil
    if type(ENV.Kato_Shader_AutoLoadCode) == "string" and #ENV.Kato_Shader_AutoLoadCode > 0 then
        baseCode = ENV.Kato_Shader_AutoLoadCode
    elseif type(ENV.Kato_Shader_Source) == "string" and #ENV.Kato_Shader_Source > 0 then
        baseCode = ENV.Kato_Shader_Source
    elseif type(isfile) == "function" and type(readfile) == "function" then
        for _, p in ipairs({ CONFIG.SCRIPT_FILE, "KatoShaderPC (1) (9).lua", "KatoShaderPC.lua", "scripts/" .. CONFIG.SCRIPT_FILE, "scripts/KatoShaderPC (1) (9).lua", "Kato/" .. CONFIG.SCRIPT_FILE, "workspace/" .. CONFIG.SCRIPT_FILE, "../scripts/KatoShaderPC (1) (9).lua" }) do
            local okEx, ex = pcall(isfile, p)
            if okEx and ex then
                baseCode = ('local c=readfile(%q);if type(c)=="string" and #c>0 then local f=loadstring(c);if f then f() end end'):format(p)
                break
            end
        end
    end
    if not baseCode and type(CONFIG.RAW_URL) == "string" and #CONFIG.RAW_URL > 0 then
        baseCode = ('loadstring(game:HttpGet(%q))()'):format(CONFIG.RAW_URL)
    end
    if not baseCode then
        Fx.UI.autoLoadGameStatus = "Thiếu file"
        return
    end
    ENV.Kato_Shader_AutoLoadCode = baseCode
    local loaderCode = ([[
-- KatoShader AutoLoad Game (tu dong chay khi vao game moi)
task.spawn(function()
    if not game:IsLoaded() then game.Loaded:Wait() end
    local P = game:GetService("Players")
    while not P.LocalPlayer do task.wait(0.2) end
    task.wait(1.5)
    local E = (getgenv and getgenv()) or shared
    local J = tostring(game.PlaceId or 0) .. ":" .. tostring(game.JobId or "")
    if E.Kato_Shader and E._KatoAutoLoadJob == J then return end
    if type(isfile) == "function" and type(readfile) == "function" then
        local ok, ex = pcall(isfile, %q)
        if ok and ex then
            local okR, raw = pcall(readfile, %q)
            if okR and type(raw) == "string" then
                local H = game:GetService("HttpService")
                local okJ, d = pcall(function() return H:JSONDecode(raw) end)
                if okJ and type(d) == "table" and d.autoLoadGame == false then
                    return
                end
            end
        end
    end
    if E.Kato_Shader and E._KatoAutoLoadJob ~= J then
        pcall(function() if E.Kato_Shader.Destroy then E.Kato_Shader.Destroy() end end)
        E.Kato_Shader = nil
    end
    local code = %q
    local url = %q
    E.Kato_Shader_AutoLoadCode = code
    for i = 1, 8 do
        if E.Kato_Shader and E._KatoAutoLoadJob == J then return end
        local okF, f = pcall(loadstring, code)
        if okF and type(f) == "function" and pcall(f) and E.Kato_Shader then
            E._KatoAutoLoadJob = J
            return
        end
        if type(url) == "string" and #url > 0 then
            local okH, src = pcall(function() return game:HttpGet(url) end)
            if okH and type(src) == "string" and #src > 100 then
                local okL, f2 = pcall(loadstring, src)
                if okL and type(f2) == "function" and pcall(f2) and E.Kato_Shader then
                    E._KatoAutoLoadJob = J
                    return
                end
            end
        end
        task.wait(1.8)
    end
end)
]]):format(CONFIG.SAVE_FILE, CONFIG.SAVE_FILE, baseCode, CONFIG.RAW_URL or "")
    local wroteAny = false
    if type(writefile) == "function" then
        if type(isfolder) == "function" and type(makefolder) == "function" then
            local okF, exF = pcall(isfolder, "autoexec")
            if okF and not exF then pcall(makefolder, "autoexec") end
        end
        for _, lp in ipairs(loaderPaths) do
            local okW = pcall(writefile, lp, loaderCode)
            if okW then wroteAny = true end
        end
    end
    Fx.UI.autoLoadGameStatus = wroteAny and "OK" or "Bị chặn"
end

Fx.UI.actAutoLoadGame = function()
    State.autoLoadGame = not State.autoLoadGame
    if saveGraphicsSettings then pcall(saveGraphicsSettings) end
    if State.autoLoadGame or State.autoLoad then pcall(queueAutoLoad, true) end
    pcall(Fx.UI.syncAutoLoadGame)
    refreshUI()
end

local function actRescanSunset()
    local cfg = activeCfg()
    cfg.features.sunset = true
    startSunsetScan()
    applyAll()
    refreshUI()
end

local function actFuture()
    local nextVal = not State.future
    State.future = nextVal
    if nextVal then State.ultraFuture = false; State.safeSky = false end
    applyTech()
    if Fx.applyFutureMapLights then task.spawn(function() pcall(Fx.applyFutureMapLights) end) end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll) end
        end)
    end
end

Fx.UI = Fx.UI or {}
Fx.UI.actUltraFuture = function()
    local nextVal = not State.ultraFuture
    State.ultraFuture = nextVal
    if nextVal then State.future = false; State.safeSky = false end
    applyTech()
    if Fx.applyFutureMapLights then task.spawn(function() pcall(Fx.applyFutureMapLights) end) end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll) end
        end)
    end
end

function Fx.actDlss5()
    State.dlss5 = not State.dlss5
    Fx.dlss5SnapExposure = true
    refreshUI()
    if State.enabled then
        pcall(applyAll)
        if State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) then
            pcall(Fx.applyDlss5Materials)
        else
            Fx.dlss5ProbedOnce = false
            Fx.dlss5Applied = nil
            Fx.rtBounceColor = nil
            Fx.dlss5Indoor = 0
            Fx.aiWater = 0
            Fx.aiBrightSurface = 0
            Fx.aiFoliage = 0
            Fx.rtSunBlocked = 0
            Fx.aiSubmerged = 0
            Fx.lastSubmergedState = 0
            Fx.dlss5FpsScale = 1
            pcall(Fx.restoreLocalLightShadows)
            pcall(Fx.restoreDlss5Materials, true)
        end
    elseif not State.dlss5 then
        Fx.dlss5ProbedOnce = false
        Fx.dlss5Applied = nil
        Fx.rtBounceColor = nil
        Fx.dlss5Indoor = 0
        Fx.aiWater = 0
        Fx.aiBrightSurface = 0
        Fx.aiFoliage = 0
        Fx.rtSunBlocked = 0
        Fx.aiSubmerged = 0
        Fx.lastSubmergedState = 0
        Fx.dlss5FpsScale = 1
        pcall(Fx.restoreLocalLightShadows)
        pcall(Fx.restoreDlss5Materials, true)
    end
    task.defer(function() if alive then pcall(applyTech) end end)
end

function Fx.actDlss5Material()
    State.dlss5Material = not State.dlss5Material
    refreshUI()
    task.defer(function()
        if not alive then return end
        if State.enabled and State.dlss5 then
            if State.dlss5Material or State.dlss5PbrReal then pcall(Fx.applyDlss5Materials) else pcall(Fx.restoreDlss5Materials) end
        else
            pcall(Fx.restoreDlss5Materials)
        end
    end)
end

function Fx.actDlss5PbrReal()
    State.dlss5PbrReal = not State.dlss5PbrReal
    refreshUI()
    task.defer(function()
        if not alive then return end
        if State.enabled and State.dlss5 then
            if State.dlss5Material or State.dlss5PbrReal then
                pcall(Fx.applyDlss5Materials)
            else
                pcall(Fx.restoreDlss5Materials)
            end
        else
            pcall(Fx.restoreDlss5Materials)
        end
    end)
end

function Fx.actDlss5FullReflect()
    State.dlss5FullReflect = not State.dlss5FullReflect
    refreshUI()
    task.defer(function()
        if not alive then return end
        if State.enabled and State.dlss5 then
            if State.dlss5Material or State.dlss5PbrReal then pcall(Fx.applyDlss5Materials) end
            pcall(applyAll)
        end
    end)
end

function Fx.actDlss5RayTrace()
    State.dlss5RayTrace = not State.dlss5RayTrace
    refreshUI()
    task.defer(function()
        if alive and State.enabled and State.dlss5 then pcall(applyAll) end
    end)
end

function Fx.actDlss5AiAuto()
    State.dlss5AiAuto = not State.dlss5AiAuto
    Fx.dlss5SnapExposure = true
    if refreshUI then pcall(refreshUI) end
    task.defer(function()
        if not alive then return end
        if not State.dlss5AiAuto then
            Fx.dlss5ProbedOnce = false
            Fx.dlss5Applied = nil
            Fx.rtBounceColor = nil
            Fx.dlss5Indoor = 0
            Fx.aiWater = 0
            Fx.aiBrightSurface = 0
            Fx.aiFoliage = 0
            Fx.rtSunBlocked = 0
            Fx.aiSubmerged = 0
            pcall(Fx.restoreLocalLightShadows)
        else
            Fx.dlss5ProbedOnce = false
            pcall(Fx.dlss5Probe, (State.mode == "Combat") and 42 or 38)
        end
        if refreshUI then pcall(refreshUI) end
        if State.enabled and State.dlss5 then pcall(applyAll) end
    end)
end

function Fx.actAiParticles()
    State.aiParticles = not State.aiParticles
    refreshUI()
    task.defer(function()
        if alive and State.enabled and State.dlss5 then pcall(applyAll) end
    end)
end

function Fx.actAiRimLight()
    State.aiRimLight = not State.aiRimLight
    refreshUI()
    task.defer(function()
        if alive and State.enabled and State.dlss5 then pcall(applyAll) end
    end)
end

local function snapshotPresetState()
    if not Fx.modePresetBackup then
        Fx.modePresetBackup = {
            enabled = State.enabled,
            mode = State.mode,
            scenery = State.Scenery.scenery,
            future = State.future,
        ultraFuture = State.ultraFuture,
            dlss5 = State.dlss5,
            dlss5Preset = State.dlss5Preset,
            dlss5Strength = State.dlss5Strength,
            dlss5Material = State.dlss5Material,
            dlss5PbrReal = State.dlss5PbrReal,
            dlss5Lighting = State.dlss5Lighting,
            dlss5AiAuto = State.dlss5AiAuto,
            dlss5RayTrace = State.dlss5RayTrace,
            dlss5FullReflect = State.dlss5FullReflect,
            aiParticles = State.aiParticles,
            fpsCustomActive = State.fpsCustomActive,
            customFps = State.customFps,
        }
    end
end

local function restorePresetState()
    local b = Fx.modePresetBackup
    Fx.modePresetBackup = nil
    if b then
        State.mode = b.mode
        State.Scenery.scenery = b.scenery
        State.future = b.future == true
        State.ultraFuture = b.ultraFuture == true
        if State.ultraFuture then State.future = false end
        State.dlss5 = b.dlss5
        State.dlss5Preset = b.dlss5Preset
        State.dlss5Strength = b.dlss5Strength
        State.dlss5Material = b.dlss5Material
        State.dlss5PbrReal = b.dlss5PbrReal
        State.dlss5Lighting = b.dlss5Lighting
        State.dlss5AiAuto = b.dlss5AiAuto
        State.dlss5RayTrace = b.dlss5RayTrace
        State.dlss5FullReflect = b.dlss5FullReflect
        State.aiParticles = b.aiParticles
        pcall(applyCustomFps, b.customFps, b.fpsCustomActive)
        if b.enabled ~= State.enabled then setEnabled(b.enabled) end
    end
    Fx.dlss5SnapExposure = true
    Fx.dlss5ProbedOnce = false
    if refreshUI then pcall(refreshUI) end
    task.defer(function()
        if not alive then return end
        if State.enabled then
            pcall(restoreForModeSwitch)
            if State.dlss5 and State.dlss5AiAuto then pcall(Fx.dlss5Probe, (State.mode == "Combat") and 42 or 38) end
            pcall(applyTech)
            pcall(applyAll)
            if State.dlss5 and (State.dlss5Material or State.dlss5PbrReal) then
                pcall(Fx.applyDlss5Materials, 0.08)
            else
                pcall(Fx.restoreDlss5Materials)
            end
        else
            pcall(Fx.restoreDlss5Materials)
        end
        if refreshUI then pcall(refreshUI) end
    end)
end

function Fx.actEcoReal()
    if not State.ecoReal then
        snapshotPresetState()
        State.sightsee = false
        State.ecoCombat = false
        State.ecoReal = true
        if not State.enabled then setEnabled(true) end
        State.mode = "Scenery"
        State.Scenery.scenery = 2
        State.future = true
        State.ultraFuture = false
        State.safeSky = false
        State.dlss5 = true
        State.dlss5Preset = "Cinematic"
        State.dlss5Strength = 0.80
        State.dlss5Material = true
        State.dlss5PbrReal = true
        State.dlss5Lighting = true
        State.dlss5AiAuto = true
        State.dlss5RayTrace = true
        State.dlss5FullReflect = false
        State.aiParticles = false
        Fx.dlss5SnapExposure = true
        Fx.dlss5ProbedOnce = false
        pcall(applyCustomFps, 75, true)
        if refreshUI then pcall(refreshUI) end
        task.defer(function()
            if not alive or not State.ecoReal then return end
            pcall(restoreForModeSwitch)
            pcall(Fx.dlss5Probe, 38)
            pcall(applyTech)
            pcall(applyAll)
            pcall(Fx.applyDlss5Materials, 0.08)
            if refreshUI then pcall(refreshUI) end
        end)
    else
        State.ecoReal = false
        restorePresetState()
    end
end

function Fx.actSightsee()
    if not State.sightsee then
        snapshotPresetState()
        State.ecoReal = false
        State.ecoCombat = false
        State.sightsee = true
        if not State.enabled then setEnabled(true) end
        State.mode = "Scenery"
        State.Scenery.scenery = 3
        State.future = true
        State.ultraFuture = false
        State.safeSky = false
        State.dlss5 = true
        State.dlss5Preset = "Cinematic"
        State.dlss5Strength = 1.00
        State.dlss5Material = true
        State.dlss5PbrReal = true
        State.dlss5Lighting = true
        State.dlss5AiAuto = true
        State.dlss5RayTrace = true
        State.dlss5FullReflect = true
        State.aiParticles = true
        Fx.dlss5SnapExposure = true
        Fx.dlss5ProbedOnce = false
        State.fpsCustomActive = false
        if HAS_FPSCAP then
            Fx.fpsTouched = true
            Fx.lastFpsTarget = 999
            pcall(setfpscap, 999)
        end
        if refreshUI then pcall(refreshUI) end
        task.defer(function()
            if not alive or not State.sightsee then return end
            pcall(restoreForModeSwitch)
            pcall(Fx.dlss5Probe, 38)
            pcall(applyTech)
            pcall(applyAll)
            pcall(Fx.applyDlss5Materials, 0.08)
            if refreshUI then pcall(refreshUI) end
        end)
    else
        State.sightsee = false
        restorePresetState()
    end
end

function Fx.actEcoCombat()
    if not State.ecoCombat then
        snapshotPresetState()
        State.ecoReal = false
        State.sightsee = false
        State.ecoCombat = true
        if not State.enabled then setEnabled(true) end
        State.mode = "Combat"
        State.future = true
        State.ultraFuture = false
        State.safeSky = false
        State.dlss5 = true
        State.dlss5Preset = "Cinematic"
        State.dlss5Strength = 0.72
        State.dlss5Material = true
        State.dlss5PbrReal = true
        State.dlss5Lighting = true
        State.dlss5AiAuto = true
        State.dlss5RayTrace = false
        State.dlss5FullReflect = false
        State.aiParticles = false
        Fx.dlss5SnapExposure = true
        Fx.dlss5ProbedOnce = false
        pcall(applyCustomFps, 90, true)
        if refreshUI then pcall(refreshUI) end
        task.defer(function()
            if not alive or not State.ecoCombat then return end
            pcall(restoreForModeSwitch)
            pcall(Fx.dlss5Probe, 42)
            pcall(applyTech)
            pcall(applyAll)
            pcall(Fx.applyDlss5Materials, 0.08)
            if refreshUI then pcall(refreshUI) end
        end)
    else
        State.ecoCombat = false
        restorePresetState()
    end
end

function Fx.actDlss5Lighting()
    State.dlss5Lighting = not State.dlss5Lighting
    refreshUI()
    task.defer(function()
        if not alive then return end
        pcall(applyTech)
        if State.enabled then pcall(applyAll) end
    end)
end

function Fx.actDlss5Preset()
    local cur = State.dlss5Preset or "Default"
    State.dlss5Preset = (cur == "Default" and "Balance") or (cur == "Balance" and "Natural") or (cur == "Natural" and "Cinematic") or "Default"
    Fx.dlss5SnapExposure = true
    refreshUI()
    if State.enabled and State.dlss5 then
        pcall(applyAll)
        if State.dlss5Material or State.dlss5PbrReal then pcall(Fx.applyDlss5Materials, 0.02) end
    end
end

function Fx.setDlss5Strength(val)
    local num = tonumber(tostring(val):match("[%-%.%d]+"))
    if not num then return end
    State.dlss5Strength = math.clamp(math.floor(num * 100 + 0.5) / 100, 0.1, 1)
    Fx.dlss5SnapExposure = true
    refreshUI()
    task.defer(function()
        if alive and State.enabled and State.dlss5 then
            pcall(applyAll)
            if State.dlss5Material or State.dlss5PbrReal then pcall(Fx.applyDlss5Materials, 0.12) end
        end
    end)
end

local function actSceneryCycle()
    if State.mode ~= "Scenery" then return end
    State.Scenery.scenery = (State.Scenery.scenery % 3) + 1
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll) end
        end)
    end
end

local function actScenery(i)
    if State.mode ~= "Scenery" then return end
    State.Scenery.scenery = i
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll) end
        end)
    end
end

local function actLock()
    if State.mode ~= "Combat" then return end
    State.Combat.lock = not State.Combat.lock
    State.lockVals = nil
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll) end
        end)
    end
end

local function actFeature(modeName, key)
    if State.mode ~= modeName then return end
    local cfg = State[modeName]
    cfg.features[key] = not cfg.features[key]
    if modeName == "Combat" and (key == "tame" or key == "skillLightOn" or key == "skillDetailOn") and not cfg.features[key] then
        restoreTamed()
    end
    if key == "sunset" then
        if cfg.features.sunset then
            startSunsetScan()
        else
            SunsetScan.scanning = false
            SunsetScan.done = false
            SunsetScan.tier = 0
        end
    elseif key == "warmSunFixed" and cfg.features.warmSunFixed then
        cfg.features.blueMoonFixed = false
    elseif key == "blueMoonFixed" and cfg.features.blueMoonFixed then
        cfg.features.warmSunFixed = false
    end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll) end
        end)
    end
end

local function setFieldValue(modeName, field, rawVal, lo, hi, decimals)
    local cfg = State[modeName]
    local num = tonumber(rawVal)
    if not num then
        refreshUI()
        return
    end
    local factor = 10 ^ (decimals or 2)
    local clamped = math.clamp(math.floor(num * factor + 0.5) / factor, lo, hi)
    if field == "bright" then cfg.brightAuto = false end
    cfg[field] = clamped
    if field == "atmDensity" or field == "fogHaze" or field == "starBoost" or field == "cloudCover" then
        if not State.safeSky then
            Fx.userTouchedAtmo = true
            if field == "atmDensity" or field == "fogHaze" then
                ensureAtmosphere()
                if clamped > 0.005 and cfg.features then cfg.features.atmo = true end
            elseif field == "cloudCover" and cfg.features then
                cfg.features.atmo = true
            elseif field == "starBoost" and cfg.features then
                cfg.features.atmo = true
            end
        end
    elseif field == "sunRays" and cfg.features and clamped > 0.02 then
        cfg.features.rays = true
    elseif field == "waterReflect" and cfg.features and clamped > 0.02 then
        cfg.features.reflect = true
    elseif field == "bloomCap" and cfg.features and clamped > 0.05 then
        cfg.features.bloom = true
    end
    if field == "bright" and modeName == "Combat" then State.lockVals = nil end
    if modeName == "Combat" and (field == "skillLight" or field == "skillDetail" or field == "lightCap" or field == "lampCap" or field == "skillRadius") then
        restoreTamed()
        local char = LocalPlayer.Character
        if State.enabled and State.mode == "Combat" and char then
            for _, inst in ipairs(char:GetDescendants()) do
                if SKILL_CLASSES[inst.ClassName] then pcall(onDescendant, inst) end
            end
        end
    end
    pcall(applyAll)
    refreshUI()
end

local function adjustField(modeName, field, delta, lo, hi, decimals)
    local cfg = State[modeName]
    local baseVal = (field == "bright") and getEffectiveBright(cfg) or cfg[field]
    setFieldValue(modeName, field, baseVal + delta, lo, hi, decimals)
end

local fit

local function actReset()
    local cur = State.mode
    State[cur] = makeModeSettings(cur)
    State.uiScaleMain = 1.1
    if fit then pcall(fit) end
    State.lockVals = nil
    if cur == "Combat" then restoreTamed() end
    if State.enabled then applyAll() end
    refreshUI()
end

local function buildNumberRow(parent, modeName, def, y)
    local rowBg = new("Frame", { Position = UDim2.fromOffset(10, y), Size = UDim2.fromOffset(394, 32), BackgroundColor3 = C.row, BorderSizePixel = 0 }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, rowBg)
    new("UIStroke", { Color = Color3.fromRGB(36, 44, 62), Thickness = 1, Transparency = 0.35 }, rowBg)
    local lbl = new("TextLabel", { Position = UDim2.fromOffset(20, y + 2), Size = UDim2.fromOffset(170, 28), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 12, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = def.name }, parent)
    local btnMinus = makeActionButton(parent, "−", 214, y + 3, 38, 26, C.btn, function()
        adjustField(modeName, def.field, -def.step, def.lo, def.hi, def.dec)
    end, 16)
    local box = new("TextBox", { Position = UDim2.fromOffset(258, y + 3), Size = UDim2.fromOffset(92, 26), BackgroundColor3 = C.input, BorderSizePixel = 0, Font = FONT_BOLD, TextSize = 12, TextColor3 = Color3.fromRGB(147, 197, 253), ClearTextOnFocus = false, Text = "" }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, box)
    new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.35 }, box)
    track(box.FocusLost:Connect(function()
        if not alive then return end
        setFieldValue(modeName, def.field, box.Text, def.lo, def.hi, def.dec)
    end))
    local btnPlus = makeActionButton(parent, "+", 356, y + 3, 38, 26, C.btn, function()
        adjustField(modeName, def.field, def.step, def.lo, def.hi, def.dec)
    end, 16)
    def.rowBg = rowBg
    def.label = lbl
    def.btnMinus = btnMinus
    def.box = box
    def.btnPlus = btnPlus
end

local AutoScan = {
    scanning = false,
    applied = false,
    backup = nil,
    profileName = "Sẵn sàng",
    summary = "Chạm 'Quét & Tự chỉnh Game' để tự động tối ưu. Chọn tông màu bên dưới để đổi mood ngay.",
    toneIdx = 1,
    tones = { "Tự động", "Ấm áp", "Lạnh sâu", "Trong trẻo", "Rực rỡ" },
    toneLabels = { "Tự động", "Ấm áp", "Lạnh sâu", "Trong trẻo", "Rực rỡ" },
    toneColors = {
        Color3.fromRGB(52, 104, 214),
        Color3.fromRGB(190, 114, 34),
        Color3.fromRGB(36, 116, 186),
        Color3.fromRGB(38, 146, 158),
        Color3.fromRGB(136, 70, 192),
    },
    lastMetrics = nil,
}

local function deepCopyTable(tbl)
    if type(tbl) ~= "table" then return tbl end
    local out = {}
    for k, v in pairs(tbl) do
        out[k] = (type(v) == "table") and deepCopyTable(v) or v
    end
    return out
end

local function captureAutoScanBackup()
    if AutoScan.backup then return end
    AutoScan.backup = {
        mode = State.mode,
        Combat = deepCopyTable(State.Combat),
        Scenery = deepCopyTable(State.Scenery),
        dlss5 = State.dlss5,
        dlss5Preset = State.dlss5Preset,
        dlss5Strength = State.dlss5Strength,
        dlss5Material = State.dlss5Material,
        dlss5Lighting = State.dlss5Lighting,
        dlss5PbrReal = State.dlss5PbrReal,
        dlss5FullReflect = State.dlss5FullReflect,
        safeSky = State.safeSky,
        autoTone = State.autoTone,
        userTouchedAtmo = Fx.userTouchedAtmo,
        future = State.future,
        ultraFuture = State.ultraFuture,
    }
end

local AI_KEYWORDS = {
    sceneryMeta = {
        "showcase", "vibe", "hangout", "chill", "scenery", "aesthetic", "relax", "peaceful",
        "nature", "forest", "woods", "meadow", "mountain", "valley", "island", "beach", "ocean",
        "sea", "lake", "river", "waterfall", "sunset", "sunrise", "rain", "snow", "sakura",
        "garden", "park", "cafe", "coffee", "photography", "photo", "freecam", "walk", "walking",
        "explore", "exploration", "ambient", "atmosphere", "calm", "dream", "liminal", "cozy",
        "city", "town", "village", "temple", "shrine", "street", "nightwalk", "driving", "drive",
        "car", "drift", "cruise", "rp", "roleplay", "home", "house", "room", "apartments",
        "ngam canh", "phong canh", "thu gian", "hoang hon", "chup anh", "thanh pho", "bien", "rung",
    },
    fpsMeta = {
        "fps", "shooter", "shoot", "gun", "guns", "rifle", "pistol", "sniper", "shotgun", "smg",
        "arsenal", "phantom", "csgo", "valorant", "counter", "warfare", "tactical", "military",
        "swat", "army", "combat arms", "paintball", "laser tag", "ban sung",
    },
    skillMeta = {
        "fruit", "fruits", "blox", "anime", "chakra", "magic", "spell", "spells", "wizard", "mage",
        "rpg", "mmorpg", "skill", "skills", "ability", "abilities", "aura", "mana", "ki", "jujutsu",
        "demon slayer", "one piece", "naruto", "dragon ball", "arcane", "elemental", "chieu thuc",
    },
    actionMeta = {
        "combat", "fight", "fighting", "brawl", "battle", "battlegrounds", "pvp", "duel", "arena",
        "sword", "swords", "katana", "blade", "samurai", "ninja", "assassin", "boxing", "karate",
        "kung fu", "martial", "melee", "war", "clash", "showdown", "slay", "doi khang", "danh nhau",
    },
    survivalMeta = {
        "survival", "survive", "zombie", "zombies", "apocalypse", "mutant",
        "craft", "crafting", "scavenge", "camp", "campfire", "shelter", "outbreak",
        "infected", "sinh ton",
    },
    horrorMeta = {
        "horror", "scary", "jumpscare", "jump scare", "screamer", "ghost", "haunted",
        "demon", "cursed", "nightmare", "terror", "creepy", "spooky", "asylum", "mansion",
        "doors", "mimic", "apeirophobia", "backrooms", "phasmophobia", "fnaf", "slender",
        "granny", "scp", "entity", "stalker", "monster", "morgue", "paranormal", "evade",
        "kinh di", "ma quai", "am anh", "hu hon", "nhat gan", "benh vien", "nha hoang",
    },
    horrorNames = {
        "jumpscare", "screamer", "horror", "ghost", "spirit", "demon", "entity", "stalker",
        "monster", "creepy", "scary", "blood", "corpse", "coffin", "grave", "skull",
        "flashlight", "torch", "lantern", "candle", "sanity", "heartbeat", "chase", "lockpick",
        "keycard", "basement", "attic", "hallway", "corridor", "locker", "closet", "wardrobe",
        "asylum", "morgue", "altar", "ritual", "doll", "clown", "puppet", "mimic", "scp",
        "figure", "seek", "screech", "vignette", "static", "battery", "scream", "whisper",
    },
    gunNames = {
        "gun", "rifle", "pistol", "sniper", "shotgun", "smg", "glock", "revolver", "ak47", "m4a1",
        "m16", "awp", "deagle", "carbine", "blaster", "crossbow", "turret", "minigun", "bazooka",
        "rpglauncher", "rocketlauncher", "ammo", "magazine", "bullet", "cartridge", "muzzle", "scope",
        "crosshair", "weapon",
    },
    meleeNames = {
        "sword", "blade", "katana", "dagger", "knife", "axe", "spear", "scythe", "hammer", "mace",
        "halberd", "claymore", "rapier", "saber", "sabre", "baton", "crowbar", "gauntlet", "fist",
        "fists", "boxing", "machete", "kunai", "shuriken", "pike", "staff", "lance",
    },
    skillNames = {
        "skill", "ability", "aura", "magic", "spell", "fruit", "chakra", "ultimate", "ult", "mana",
        "ki", "jutsu", "domain", "bankai", "kamehameha", "fireball", "iceball", "meteor", "combo",
        "moveset", "specialmove", "wand", "grimoire", "talisman", "rune", "enchant",
    },
    actionNames = {
        "boss", "bandit", "enemy", "enemies", "fighter", "duel", "pvp", "hit", "hitbox", "hurtbox",
        "parry", "block", "dodge", "dash", "knockback", "ragdoll", "damage", "dmg", "combat",
        "arena", "dojo", "dummy", "sparring", "targetdummy", "killfeed",
    },
    survivalNames = {
        "zombie", "monster", "mutant", "infected", "creature", "killer", "campfire", "tent",
        "shelter", "craft", "crafting", "hunger", "thirst", "stamina", "bandage", "medkit",
        "firstaid", "flashlight", "ration", "supply", "loot", "scavenge", "bedroll",
    },
    ambientVfx = {
        "rain", "snow", "flake", "dust", "mote", "mist", "fog", "cloud", "smoke", "steam", "vapor",
        "waterfall", "splash", "spray", "foam", "bubble", "bubbles", "firefly", "fireflies", "petal",
        "petals", "sakura", "blossom", "leaf", "leaves", "falling", "wind", "breeze", "pollen",
        "sparkle", "sparkles", "glitter", "shimmer", "ash", "ember", "embers", "campfire", "bonfire",
        "fireplace", "candle", "lantern", "lamp", "light", "streetlight", "torch", "fountain",
        "ripple", "ripples", "ambient", "weather", "sunray", "sunbeam", "godray", "ray", "rays",
        "shaft", "beamlight", "aurora", "star", "stars", "shootingstar", "bird", "butterfly",
        "butterflies", "fish", "sand", "snowfall", "drizzle", "storm", "cloudpuff", "chimney",
        "incense", "steamvent", "drip", "droplet", "waterdrop", "flare_ambient", "lens", "glow",
    },
    combatVfx = {
        "slash", "slashing", "cleave", "swing", "impact", "hit", "hiteffect", "blood", "gore",
        "muzzle", "gunshot", "tracer", "shell", "bullet", "explosion", "explode", "blast", "boom",
        "shockwave", "nova", "energy", "ki", "chakra", "mana", "aura", "spell", "magic", "jutsu",
        "lightning", "thunder", "bolt", "punch", "kick", "combo", "ult", "ultimate", "skill",
        "ability", "projectile", "fireball", "icebolt", "tornado", "vortex", "summon", "beamattack",
        "laser", "plasma", "poison", "acid", "burn", "freeze", "stun", "crit", "critical",
    },
    combatUi = {
        "crosshair", "reticle", "ammo", "ammunition", "mag", "reload", "killfeed", "kill", "kills",
        "deaths", "scoreboard", "leaderboard_combat", "bossbar", "bosshealth", "cooldown", "hotbar_skill",
        "moveset", "abilitybar", "skillbar", "wave", "roundtimer", "hitmarker", "damageindicator",
        "healthbar", "shieldbar", "combocounter", "combo", "staminabar",
    },
    sceneryUi = {
        "photo", "photomode", "camera", "freecam", "filter", "shader", "graphics", "settings_gfx",
        "timeofday", "weather", "music", "radio", "playlist", "emote", "emotes", "pose", "poses",
        "sit", "dance", "carry", "compass", "minimap_explore", "hidegui", "hideui", "cinematic",
    },
    combatRemotes = {
        "shoot", "fire", "gun", "reload", "bullet", "attack", "swing", "slash", "damage", "hit",
        "combat", "skill", "ability", "cast", "spell", "parry", "block", "dodge", "ult", "ultimate",
        "equipweapon", "dropweapon", "kill", "respawn_combat", "hitbox", "projectile", "dash",
        "punch", "kick", "combo", "m1", "m2", "usemove", "usefruit",
    },
    foliageNames = {
        "leaf", "leaves", "tree", "trees", "bush", "bushes", "pine", "oak", "birch", "maple",
        "sakura", "palm", "fern", "grass", "plant", "plants", "foliage", "flower", "flowers",
        "hedge", "vine", "vines", "moss", "canopy", "shrub", "willow", "bamboo", "forest",
    },
    waterNames = {
        "water", "lake", "river", "ocean", "sea", "pool", "pond", "waterfall", "stream", "creek",
        "lagoon", "fountain", "wave", "shore", "bay", "harbor", "canal",
    },
}

local function aiTokenize(str)
    local out = {}
    if type(str) ~= "string" or str == "" then return out end
    local s = str:lower()
    -- Chuyển camelCase/snake_case/dấu câu thành khoảng trắng để tách từ chính xác
    s = s:gsub("[^%w]+", " ")
    for tok in s:gmatch("%w+") do
        out[tok] = true
    end
    return out
end

local function aiCountMetaHits(textLower, tokens, keywords)
    local hits = 0
    for _, kw in ipairs(keywords) do
        if kw:find(" ", 1, true) then
            if textLower:find(kw, 1, true) then hits = hits + 1.5 end
        else
            if tokens[kw] then hits = hits + 1 end
        end
    end
    return hits
end

local function aiHasToken(nameLower, keywords)
    if not nameLower or nameLower == "" then return false end
    local cleaned = nameLower:gsub("(%l)(%u)", "%1 %2"):lower():gsub("[^%w]+", " ")
    local toks = {}
    for tok in cleaned:gmatch("%w+") do
        toks[tok] = true
    end
    for _, kw in ipairs(keywords) do
        if toks[kw] then return true end
    end
    return false
end

local function aiHasTokenFromRaw(rawName, keywords)
    if type(rawName) ~= "string" or rawName == "" then return false end
    local cleaned = rawName:gsub("(%l)(%u)", "%1 %2"):gsub("(%d)([%a])", "%1 %2"):gsub("([%a])(%d)", "%1 %2"):lower():gsub("[^%w]+", " ")
    for tok in cleaned:gmatch("%w+") do
        for _, kw in ipairs(keywords) do
            if tok == kw then return true end
        end
    end
    return false
end

local function aiIsInContainer(inst, names)
    local cur = inst.Parent
    local depth = 0
    while cur and depth < 6 do
        local cname = cur.Name
        if cur:IsA("Tool") then return true, cur end
        if aiHasTokenFromRaw(cname, names) then return true, cur end
        cur = cur.Parent
        depth = depth + 1
    end
    return false, nil
end

local function aiClassifyGame(m)
    local isNight = (m.clock < 6.0 or m.clock >= 18.5)
    local total = math.max(m.scanned or 1, 1)
    local kScale = math.max(total / 1000, 1)

    -- Mật độ chuẩn hóa theo quy mô map (tránh map lớn 200k obj bị vài chục object nhiễu lấn át)
    local log1p = function(x) return math.log(1 + math.max(x or 0, 0)) end

    local realGuns = m.realGuns or 0
    local realMelee = m.realMelee or 0
    local realSkillTools = m.realSkillTools or 0
    local realSurvTools = m.realSurvTools or 0
    local combatRemotes = m.combatRemotes or 0
    local combatUi = m.combatUi or 0
    local sceneryUi = m.sceneryUi or 0
    local enemyNpcs = m.enemyNpcs or 0
    local combatVfx = m.combatVfx or 0
    local sceneryVfx = m.sceneryVfx or 0

    local guns = m.guns or 0
    local skills = m.skills or 0
    local action = m.action or 0
    local survival = m.survival or 0
    local foliage = m.foliage or 0
    local water = m.water or 0
    local neon = m.neon or 0
    local lights = m.lights or 0
    local metalGlass = m.metalGlass or 0

    local metaScenery = m.metaScenery or 0
    local metaFps = m.metaFps or 0
    local metaSkill = m.metaSkill or 0
    local metaAction = m.metaAction or 0
    local metaSurvival = m.metaSurvival or 0
    local metaHorror = m.metaHorror or 0
    local horrorProps = m.horrorProps or 0
    local horrorTools = m.horrorTools or 0
    local horrorSounds = m.horrorSounds or 0
    local horrorUi = m.horrorUi or 0
    local horrorRemotes = m.horrorRemotes or 0
    local isDarkLighting = m.isDarkLighting and true or false
    local gameNameLower = ((State.gameName or "") .. " " .. (State.gameDesc or "") .. " " .. (State.gameGenre or "")):lower()
    local gameTokens = aiTokenize(gameNameLower)

    local realWeaponTotal = realGuns + realMelee + realSkillTools
    local combatDensity = (realWeaponTotal * 4 + combatRemotes * 2 + combatUi * 3 + enemyNpcs * 2 + combatVfx * 0.5) / kScale
    local sceneryDensity = (foliage * 0.25 + water * 0.5 + sceneryVfx * 1.5 + lights * 0.35 + metalGlass * 0.12 + sceneryUi * 4) / kScale

    -- AI Multi-Class Weighted Logit Scoring (Softmax)
    local scores = {
        fps = -1.6
            + realGuns * 2.4
            + metaFps * 3.8
            + log1p(guns) * 0.55
            + log1p(combatRemotes) * 0.85
            + log1p(combatUi) * 0.90
            + (m.hasCrosshairUi and 2.8 or 0)
            - metaScenery * 1.8
            - log1p(sceneryUi) * 1.0
            - ((realGuns == 0 and metaFps == 0) and 2.2 or 0),

        skill_rpg = -1.7
            + realSkillTools * 2.2
            + metaSkill * 3.4
            + log1p(skills) * 0.45
            + log1p(combatVfx) * 0.75
            + log1p(combatRemotes) * 0.90
            + log1p(enemyNpcs) * 0.85
            + log1p(combatUi) * 0.70
            - metaScenery * 1.8
            - log1p(sceneryVfx) * 0.35
            - log1p(sceneryUi) * 0.90
            - ((realSkillTools == 0 and combatRemotes == 0 and metaSkill == 0) and 2.0 or 0),

        action = -1.6
            + realMelee * 2.2
            + metaAction * 3.4
            + log1p(action) * 0.50
            + log1p(enemyNpcs) * 1.05
            + log1p(combatRemotes) * 0.85
            + log1p(combatUi) * 0.75
            - metaScenery * 1.8
            - log1p(sceneryUi) * 0.90
            - ((realMelee == 0 and enemyNpcs == 0 and metaAction == 0) and 2.0 or 0),

        survival = -1.2
            + realSurvTools * 1.8
            + metaSurvival * 3.4
            + log1p(survival) * 0.70
            + log1p(enemyNpcs) * 0.65
            + (isNight and 0.6 or 0)
            - metaHorror * 1.2
            - metaScenery * 0.6,

        horror = -1.2
            + metaHorror * 4.9
            + horrorTools * 2.5
            + log1p(horrorSounds) * 2.2
            + log1p(horrorRemotes) * 2.0
            + log1p(horrorUi) * 1.9
            + log1p(horrorProps) * 0.90
            + (isNight and 1.2 or 0)
            + (isDarkLighting and 1.8 or 0)
            + (m.indoor and 0.9 or 0)
            - metaScenery * 1.3
            - realGuns * 1.2
            - ((metaHorror == 0 and horrorSounds == 0 and horrorRemotes == 0 and horrorTools == 0 and horrorUi == 0) and 2.8 or 0),

        neon_city = -0.8
            + log1p(neon) * 0.95
            + (isNight and (log1p(lights) * 0.85 + 1.1) or (log1p(lights) * 0.30))
            + log1p(metalGlass) * 0.35
            + (metaScenery > 0 and 0.8 or 0)
            - realWeaponTotal * 0.8
            - metaHorror * 2.6
            - (neon < 10 and 2.5 or 0),

        indoor = -1.0
            + (m.indoor and 3.4 or -3.0)
            + log1p(lights) * 0.45
            + (foliage < 15 and 0.5 or -0.8)
            - (water > 30 and 1.0 or 0)
            - metaHorror * 2.2
            - horrorTools * 1.2,

        anime_world = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"anime", "blox", "fruit", "piece", "naruto", "jujutsu", "slayer", "dragon", "shinobi", "saiyan", "titan", "ghoul"}) * 2.4
            + log1p(m.skills or 0) * 0.45
            - metaHorror * 3.0,
        desert_ruins = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"desert", "sand", "egypt", "wasteland", "outback", "safari", "mesa", "ruin", "pyramid", "canyon", "dune", "oasis", "arab"}) * 2.6
            - metaHorror * 2.0,
        snow_arctic = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"snow", "ice", "winter", "ski", "blizzard", "christmas", "xmas", "arctic", "frost", "glacier", "tundra", "frozen", "north"}) * 2.6
            - metaHorror * 2.0,
        obby_parkour = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"obby", "parkour", "tower", "stage", "checkpoint", "jump", "climb", "escape", "run", "candy", "cute", "kawaii", "pastel", "rainbow", "pet", "sakura", "cherry", "blossom"}) * 2.4
            - realWeaponTotal * 1.4
            - metaHorror * 2.2,
        racing_drift = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"race", "racing", "drift", "truck", "bus", "taxi", "uber", "kart", "speed", "drive", "driving", "car", "highway", "track", "rally", "motor", "bike", "nascar", "formula", "gp"}) * 2.6
            - metaHorror * 2.5,
        volcano_lava = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"volcano", "lava", "magma", "inferno", "ember", "crater", "fire", "hell", "underworld", "ash", "obsidian"}) * 2.6
            - log1p(water) * 0.4,
        swamp_rain = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"swamp", "marsh", "rain", "rainy", "storm", "bog", "bayou", "mud", "mist", "flood", "monsoon", "wet"}) * 2.6
            - metaFps * 1.5,
        farm_village = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"farm", "farming", "ranch", "garden", "harvest", "cozy", "meadow", "cottage", "orchard", "bakery", "honey", "bee"}) * 2.5
            - metaHorror * 2.6,
        space_station = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"space", "scifi", "sci", "robot", "mech", "portal", "cyber", "future", "galaxy", "planet", "mars", "alien", "station", "orbit", "cosmic", "astro", "nebula", "cosmos"}) * 2.6
            + log1p(neon) * 0.30,
        cherry_blossom = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"sakura", "cherry", "blossom", "petal", "spring", "hanami", "japan", "kyoto", "pink"}) * 2.7
            - metaHorror * 2.6,
        cyber_underground = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"subway", "metro", "train", "tunnel", "underground", "sewer", "bunker", "station", "rail"}) * 2.6
            - metaScenery * 1.0,
        mountain_cloud = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"mountain", "peak", "cliff", "summit", "alps", "ridge", "valley", "highland", "skyisland", "hill"}) * 2.6
            - metaHorror * 2.2,
        amusement_park = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"park", "carnival", "fair", "theme", "coaster", "roller", "arcade", "circus", "festival", "zoo"}) * 2.6
            - metaHorror * 2.8,
        ancient_temple = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"temple", "shrine", "bamboo", "monk", "zen", "dojo", "pagoda", "relic", "statue", "sanctuary"}) * 2.6
            - metaFps * 2.0,
        library_museum = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"library", "museum", "gallery", "archive", "book", "mansion", "hall", "exhibit", "art"}) * 2.6
            - metaHorror * 2.0,
        airport_harbor = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"airport", "plane", "flight", "school", "campus", "mall", "hospital", "office", "brookhaven", "rp", "roleplay", "town", "suburban", "pilot", "harbor", "port", "dock", "cargo", "ferry", "runway", "airline"}) * 2.6
            - metaHorror * 2.5,
        camping_sunset = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"camp", "camping", "campfire", "tent", "cabin", "pine", "woods", "hike", "picnic", "lodge"}) * 2.6
            - metaFps * 1.5,
        crystal_cave = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"crystal", "gem", "mine", "mining", "cave", "cavern", "ore", "diamond", "emerald", "amethyst", "treasure"}) * 2.6
            + log1p(neon) * 0.25,
        battlefield_war = -1.2
            + aiCountMetaHits(gameNameLower, gameTokens, {"war", "battlefield", "trench", "zombie", "arena", "pvp", "duel", "shooter", "sniper", "gunfight", "raid", "army", "tank", "military", "bunker", "frontline", "combat", "ww2", "soldier"}) * 2.6
            - metaScenery * 1.0,

        water_scenery = -0.5
            + log1p(water) * 1.15
            + log1p(sceneryVfx) * 0.55
            + log1p(sceneryUi) * 0.80
            + metaScenery * 1.4
            + (water >= 6 and water * 3 > foliage and 1.5 or -0.8)
            - combatDensity * 0.25
            - metaHorror * 3.8
            - log1p(horrorSounds) * 1.5
            - log1p(horrorRemotes) * 1.4
            - horrorTools * 2.0
            - log1p(horrorUi) * 1.3
            - ((isDarkLighting and (metaHorror > 0 or horrorSounds > 0 or horrorRemotes > 0 or horrorTools > 0 or horrorUi > 0)) and 1.8 or 0),

        forest_scenery = -0.5
            + log1p(foliage) * 1.05
            + log1p(sceneryVfx) * 0.60
            + log1p(sceneryUi) * 0.80
            + metaScenery * 1.4
            + (foliage >= 20 and 1.2 or -0.8)
            - combatDensity * 0.25
            - metaHorror * 3.8
            - log1p(horrorSounds) * 1.5
            - log1p(horrorRemotes) * 1.4
            - horrorTools * 2.0
            - log1p(horrorUi) * 1.3
            - ((isDarkLighting and (metaHorror > 0 or horrorSounds > 0 or horrorRemotes > 0 or horrorTools > 0 or horrorUi > 0)) and 1.8 or 0),

        city_scenery = -0.6
            + math.min(log1p(metalGlass) * 0.60, 2.8)
            + log1p(lights) * 0.35
            + log1p(sceneryUi) * 0.65
            + metaScenery * 1.1
            + (metalGlass >= 20 and 1.0 or -0.8)
            - combatDensity * 0.25
            - metaHorror * 3.8
            - log1p(horrorSounds) * 1.5
            - log1p(horrorRemotes) * 1.4
            - horrorTools * 2.0
            - log1p(horrorUi) * 1.3
            - ((isDarkLighting and (metaHorror > 0 or horrorSounds > 0 or horrorRemotes > 0 or horrorTools > 0 or horrorUi > 0)) and 1.8 or 0),

        balanced_scenery = 0.8
            + metaScenery * 1.8
            + log1p(sceneryUi) * 1.0
            + log1p(sceneryVfx) * 0.55
            + (sceneryDensity > combatDensity and 1.2 or 0)
            - combatDensity * 0.40
            - realWeaponTotal * 1.1
            - metaHorror * 3.8
            - log1p(horrorSounds) * 1.5
            - log1p(horrorRemotes) * 1.4
            - horrorTools * 2.0
            - log1p(horrorUi) * 1.3
            - ((isDarkLighting and (metaHorror > 0 or horrorSounds > 0 or horrorRemotes > 0 or horrorTools > 0 or horrorUi > 0)) and 1.8 or 0),
    }

    -- Chống nhận nhầm kinh dị thành ngắm cảnh (rừng tối, biệt thự, hành lang đêm...)
    local horrorSignalCount = (metaHorror > 0 and 1 or 0)
        + (horrorTools > 0 and 1 or 0)
        + (horrorSounds >= 1 and 1 or 0)
        + (horrorRemotes >= 1 and 1 or 0)
        + (horrorUi >= 1 and 1 or 0)
    if metaHorror >= 1 or (horrorSignalCount >= 2 and (isDarkLighting or isNight)) or (horrorTools >= 1 and isDarkLighting) then
        scores.horror = scores.horror + 2.2
        scores.forest_scenery = scores.forest_scenery - 3.2
        scores.water_scenery = scores.water_scenery - 3.2
        scores.city_scenery = scores.city_scenery - 3.2
        scores.balanced_scenery = scores.balanced_scenery - 3.2
    end

    -- Chống nhận nhầm game có skill/combat thành game đô thị hoặc ngắm cảnh (do map có nhiều kính/kim loại/đèn)
    local skillSig = (metaSkill or 0) + (metaAction or 0)
    local hasSkillCombat = ((m.skills or 0) >= 1) or (combatRemotes >= 2) or (realWeaponTotal >= 1) or ((m.action or 0) >= 2) or (skillSig >= 1)
    if hasSkillCombat and metaHorror == 0 then
        local skBoost = math.min(3.8, log1p(m.skills or 0) * 1.2 + log1p(combatRemotes) * 0.9 + log1p(realWeaponTotal) * 0.8 + skillSig * 1.5)
        scores.skill_rpg = scores.skill_rpg + skBoost
        scores.action = scores.action + skBoost * 0.65
        scores.city_scenery = scores.city_scenery - (2.6 + skBoost * 0.75)
        scores.neon_city = scores.neon_city - (1.8 + skBoost * 0.55)
        scores.water_scenery = scores.water_scenery - (2.0 + skBoost * 0.60)
        scores.forest_scenery = scores.forest_scenery - (2.0 + skBoost * 0.60)
        scores.balanced_scenery = scores.balanced_scenery - (2.2 + skBoost * 0.65)
    end

    -- Chống nhận nhầm: nếu là game ngắm cảnh rõ rệt và không có vũ khí/remote combat hay tín hiệu kinh dị thật
    if (metaScenery >= 1 or sceneryUi >= 1) and realWeaponTotal == 0 and combatRemotes < 3 and enemyNpcs < 3 and metaHorror == 0 and horrorTools == 0 and horrorSounds == 0 and horrorRemotes == 0 then
        scores.fps = scores.fps - 3.5
        scores.skill_rpg = scores.skill_rpg - 3.5
        scores.action = scores.action - 3.5
        scores.balanced_scenery = scores.balanced_scenery + 1.5
    end

    -- Nếu hoàn toàn không có vũ khí thật, không có UI/Remote combat và mật độ cảnh quan cao hơn hẳn
    if realWeaponTotal == 0 and combatUi == 0 and combatRemotes == 0 and metaFps == 0 and metaSkill == 0 and metaAction == 0 then
        if sceneryDensity > 0.2 then
            scores.fps = scores.fps - 2.5
            scores.skill_rpg = scores.skill_rpg - 2.5
            scores.action = scores.action - 2.5
        end
    end

    -- Softmax để tính xác suất tin cậy (%)
    local maxScore = -math.huge
    for _, v in pairs(scores) do
        if v > maxScore then maxScore = v end
    end
    local sumExp = 0
    local probs = {}
    for k, v in pairs(scores) do
        local e = math.exp(math.clamp((v - maxScore) / 1.35, -20, 0))
        probs[k] = e
        sumExp = sumExp + e
    end
    local bestKey = "balanced_scenery"
    local bestProb = 0
    for k, e in pairs(probs) do
        local p = e / math.max(sumExp, 1e-6)
        probs[k] = p
        if p > bestProb then
            bestProb = p
            bestKey = k
        end
    end

    return bestKey, math.floor(bestProb * 100 + 0.5), probs
end

local function applyAutoScanProfile(m, saveSnap)
    if not m then return end
    if saveSnap then captureAutoScanBackup() end
    local tone = AutoScan.tones[AutoScan.toneIdx] or "Tự động"
    State.autoTone = tone
    local tBright, tCon, tVib = 0, 0, 0
    if tone == "Ấm áp" then
        tBright, tCon, tVib = 0.015, 0.02, 0.05
    elseif tone == "Lạnh sâu" then
        tBright, tCon, tVib = -0.025, 0.06, -0.02
    elseif tone == "Trong trẻo" then
        tBright, tCon, tVib = 0.02, 0.04, 0.04
    elseif tone == "Rực rỡ" then
        tBright, tCon, tVib = 0.015, 0.05, 0.14
    end

    local isNight = (m.clock < 6.0 or m.clock >= 18.5)
    local realBest, realConf, probs = aiClassifyGame(m)
    local bestKey, confidence
    if m.forcedAiKey and m.forcedAiKey ~= "" then
        bestKey = m.forcedAiKey
        local rawP = (type(probs) == "table" and tonumber(probs[bestKey])) or 0
        confidence = math.clamp(math.floor(rawP * 100 + 0.5), 1, 99)
    else
        bestKey = realBest
        confidence = math.clamp(realConf or 50, 1, 99)
    end
    local _kAlias = {
        fps = "action_combat", action = "action_combat", battlefield_war = "action_combat",
        skill_rpg = "skill_anime", anime_world = "skill_anime",
        horror = "horror_dark", cyber_underground = "horror_dark",
        survival = "survival_wild", forest_scenery = "survival_wild", swamp_rain = "survival_wild",
        mountain_cloud = "survival_wild", camping_sunset = "survival_wild", ancient_temple = "survival_wild",
        water_scenery = "ocean_water", airport_harbor = "ocean_water",
        city_scenery = "city_urban", farm_village = "city_urban", amusement_park = "city_urban",
        neon_city = "neon_cyber", crystal_cave = "neon_cyber",
        indoor = "indoor_cozy", library_museum = "indoor_cozy",
        racing_drift = "racing_speed",
        desert_ruins = "desert_heat", volcano_lava = "desert_heat",
        snow_arctic = "snow_ice",
        obby_parkour = "pastel_bright", cherry_blossom = "pastel_bright",
        space_station = "space_sci_fi",
    }
    if _kAlias[bestKey] then bestKey = _kAlias[bestKey] end
    m.aiKey = bestKey
    m.aiConfidence = confidence

    local profile = "Tự Nhiên • Cân Bằng"
    local useSafeSky = false
    local c = State.Combat
    local s = State.Scenery
    local preset = "Balance"
    local d5Str = 0.64
    local bestMode = "Scenery"
    local guns = m.guns or 0
    local skills = m.skills or 0
    local action = m.action or 0
    local survival = m.survival or 0

    State.fxGoldenHour = false
    State.fxCyberNeon = false
    State.fxSoftCinema = false
    State.fxCrispHDR = false
    State.fxCinema4K = false
    State.fxAnime = false
    State.fxPastel = false
    State.fxNoir = false
    State.fxAutumn = false
    State.fxOceanBlue = false
    if c.features then c.features.shadows = true end
    if s.features then s.features.shadows = true end
    put(Lighting, "GlobalShadows", true)
    local sceneSat, sceneVal, sceneCool = 0.35, 0.50, 0.0
    if Fx.sampleScenePalette then
        local okPal, ps, pv, pc = pcall(Fx.sampleScenePalette)
        if okPal then sceneSat, sceneVal, sceneCool = ps, pv, pc end
    end
    local isMorningNow = (m.clock >= 4.2 and m.clock <= 9.2)
    local isSunsetNow = (m.clock >= 15.2 and m.clock <= 20.2)
    local adaptiveSatAdj = (sceneSat > 0.52 and -0.09) or (sceneSat > 0.38 and -0.04) or (sceneSat < 0.22 and 0.08) or 0.02
    local adaptiveBriAdj = (sceneVal < 0.30 and 0.01) or (sceneVal < 0.42 and 0.01) or (sceneVal > 0.72 and -0.04) or 0.0
    local adaptiveConAdj = (sceneVal < 0.30 and 0.02) or (sceneVal > 0.70 and 0.02) or 0.03
    if (Fx.lastSkyHitRatio or 0.5) < 0.25 and sceneVal < 0.38 then
        tBright = tBright + 0.005
        tCon = tCon + 0.015
    elseif (Fx.lastSkyHitRatio or 0.5) > 0.65 and sceneVal > 0.68 then
        tBright = tBright - 0.03
        tCon = tCon + 0.02
    end
    if sceneCool > 0.08 and tone == "Tự động" then
        tBright = tBright + 0.015
        tVib = tVib - 0.05
    end
    AutoScan.varIdx = ((AutoScan.varIdx or 0) + 1) % 4
    local _vIdx = AutoScan.varIdx
    local vBri = (_vIdx == 0 and 0.00) or (_vIdx == 1 and 0.025) or (_vIdx == 2 and -0.015) or 0.01
    local vCon = (_vIdx == 0 and 0.00) or (_vIdx == 1 and -0.02) or (_vIdx == 2 and 0.03) or 0.015
    local vVib = (_vIdx == 0 and 0.00) or (_vIdx == 1 and 0.03) or (_vIdx == 2 and -0.025) or 0.04
    tBright = tBright + adaptiveBriAdj + vBri
    tCon = tCon + adaptiveConAdj + vCon
    tVib = tVib + adaptiveSatAdj + vVib

    if isSunsetNow or isMorningNow then
        State.fxGoldenHour = true
    elseif bestKey == "neon_city" and (m.neon or 0) >= 8 then
        State.fxCyberNeon = true
    elseif bestKey == "horror" or (m.isDarkLighting and sceneVal < 0.30) then
        State.fxSoftCinema = true
    elseif bestKey == "snow_arctic" or (sceneVal > 0.68 and sceneCool > 0.04) then
        State.fxCrispHDR = true
    elseif bestKey == "anime_world" and sceneSat < 0.50 then
        State.fxAnime = true
    elseif bestKey == "obby_parkour" and sceneSat < 0.52 then
        State.fxPastel = true
    elseif bestKey == "desert_ruins" then
        State.fxGoldenHour = true
    end
    State.dlss5 = true
    State.dlss5AiAuto = true
    State.dlss5Lighting = true
    -- Đặt mặc định các thông số sống động để mỗi chế độ đều có hồn và rõ nét
    c.bloomCap = 0.18
    c.nightBoost = 0.12
    c.sharpness = 0.16
    s.sunRays = 0.14
    s.waterReflect = 0.64
    s.cloudCover = 0.50
    s.fogHaze = 0.18
    s.starBoost = 0.40
    State.dlss5FullReflect = false
    State.dlss5RayTrace = false
    State.aiParticles = false
    State.aiRimLight = false

    if bestKey == "action_combat" then
        bestKey = "fps"
    elseif bestKey == "skill_anime" then
        bestKey = "anime_world"
    elseif bestKey == "horror_dark" then
        bestKey = "horror"
    elseif bestKey == "survival_wild" then
        bestKey = "forest_scenery"
    elseif bestKey == "ocean_water" then
        bestKey = "water_scenery"
    elseif bestKey == "city_urban" then
        bestKey = "city_scenery"
    elseif bestKey == "neon_cyber" then
        bestKey = "neon_city"
    elseif bestKey == "indoor_cozy" then
        bestKey = "indoor"
    elseif bestKey == "racing_speed" then
        bestKey = "racing_drift"
    elseif bestKey == "desert_heat" then
        bestKey = "desert_ruins"
    elseif bestKey == "snow_ice" then
        bestKey = "snow_arctic"
    elseif bestKey == "pastel_bright" then
        bestKey = "obby_parkour"
    elseif bestKey == "space_sci_fi" then
        bestKey = "space_station"
    end
    if bestKey == "fps" then
        profile = "Chiến Thuật • Rõ Nét"
        bestMode = "Combat"
        preset = "Balance"
        d5Str = 0.62
        c.bright = math.clamp((isNight and 0.12 or 0.03) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.4
        c.lightCap = 0.62
        c.atmDensity = 0.06
        c.bloomCap = 0.24
        c.nightBoost = 0.14
        c.sharpness = 0.22
        s.bright = math.clamp((isNight and 0.09 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.12 + tVib, -0.4, 0.35)
        s.scenery = 2
        s.envReflect = 0.66
        s.shadowSoft = 0.40
        s.dofFar = 0.01
        s.atmDensity = 0.06
        s.sunRays = 0.10
        s.waterReflect = 0.60
        s.cloudCover = 0.42
        s.fogHaze = 0.10
        s.starBoost = 0.36
    elseif bestKey == "skill_rpg" then
        profile = "Huyền Ảo • Tự Nhiên"
        bestMode = "Combat"
        preset = "Cinematic"
        d5Str = 0.70
        c.bright = math.clamp((isNight and 0.12 or 0.03) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.6
        c.lightCap = 0.68
        c.skillLight = 1.24
        c.skillDetail = 1.30
        c.atmDensity = 0.11
        c.bloomCap = 0.18
        c.nightBoost = 0.14
        c.sharpness = 0.20
        s.bright = math.clamp((isNight and 0.09 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.78
        s.shadowSoft = 0.40
        s.dofFar = 0.05
        s.atmDensity = 0.14
        s.sunRays = 0.18
        s.waterReflect = 0.70
        s.cloudCover = 0.56
        s.fogHaze = 0.22
        s.starBoost = 0.45
        State.aiParticles = true
        State.dlss5FullReflect = false
    elseif bestKey == "action" then
        profile = "Đối Kháng • Sống Động"
        bestMode = "Combat"
        preset = "Cinematic"
        d5Str = 0.68
        c.bright = math.clamp((isNight and 0.12 or 0.03) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.6
        c.lightCap = 0.66
        c.skillLight = 1.20
        c.skillDetail = 1.26
        c.atmDensity = 0.10
        c.bloomCap = 0.18
        c.nightBoost = 0.14
        c.sharpness = 0.20
        s.bright = math.clamp((isNight and 0.09 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.74
        s.shadowSoft = 0.40
        s.dofFar = 0.04
        s.atmDensity = 0.12
        s.sunRays = 0.15
        s.waterReflect = 0.66
        s.cloudCover = 0.50
        s.fogHaze = 0.16
        s.starBoost = 0.42
        State.aiParticles = true
    elseif bestKey == "horror" then
        profile = "Bóng Đêm • Sâu Lắng"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.66
        c.bright = math.clamp(0.10 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(-0.04 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.8
        c.lightCap = 0.70
        c.atmDensity = 0.22
        c.bloomCap = 0.18
        c.nightBoost = 0.20
        c.sharpness = 0.16
        s.bright = math.clamp(0.08 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(-0.02 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.66
        s.shadowSoft = 0.40
        s.dofFar = 0.03
        s.atmDensity = 0.26
        s.sunRays = 0.06
        s.waterReflect = 0.58
        s.cloudCover = 0.78
        s.fogHaze = 0.48
        s.starBoost = 0.18
    elseif bestKey == "survival" then
        profile = "Hoang Dã • Thực Tế"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.68
        c.bright = math.clamp((isNight and 0.13 or 0.03) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.11 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.12 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.6
        c.lightCap = 0.66
        c.atmDensity = 0.14
        c.bloomCap = 0.18
        c.nightBoost = 0.16
        c.sharpness = 0.16
        s.bright = math.clamp((isNight and 0.10 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.70
        s.shadowSoft = 0.40
        s.dofFar = 0.05
        s.atmDensity = 0.18
        s.sunRays = 0.18
        s.waterReflect = 0.68
        s.cloudCover = 0.62
        s.fogHaze = 0.28
        s.starBoost = 0.42
    elseif bestKey == "neon_city" then
        profile = "Đô Thị Đêm • Dịu Mắt"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.74
        c.bright = math.clamp(0.10 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.8
        c.lightCap = 0.70
        c.skillLight = 1.22
        c.skillDetail = 1.28
        c.atmDensity = 0.12
        c.bloomCap = 0.18
        c.nightBoost = 0.16
        c.sharpness = 0.18
        s.bright = math.clamp(0.07 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.72
        s.shadowSoft = 0.40
        s.dofFar = 0.06
        s.atmDensity = 0.16
        s.sunRays = 0.12
        s.waterReflect = 0.74
        s.cloudCover = 0.46
        s.fogHaze = 0.22
        s.starBoost = 0.65
        State.dlss5FullReflect = false
        State.dlss5RayTrace = true
    elseif bestKey == "indoor" then
        profile = "Nội Thất • Ấm Cúng"
        bestMode = "Scenery"
        preset = "Balance"
        d5Str = 0.64
        c.bright = math.clamp(0.14 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.44
        c.lampCap = 2.8
        c.lightCap = 0.70
        c.atmDensity = 0.05
        c.bloomCap = 0.18
        c.nightBoost = 0.14
        c.sharpness = 0.16
        s.bright = math.clamp(0.12 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.11 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.11 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.76
        s.shadowSoft = 0.40
        s.dofFar = 0.04
        s.atmDensity = 0.06
        s.sunRays = 0.08
        s.waterReflect = 0.64
        s.cloudCover = 0.40
        s.fogHaze = 0.06
        s.starBoost = 0.25
        State.dlss5FullReflect = false
    elseif bestKey == "water_scenery" then
        profile = "Biển Xanh • Trong Trẻo"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.72
        c.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.5
        c.lightCap = 0.64
        c.skillLight = 1.16
        c.skillDetail = 1.22
        c.atmDensity = 0.16
        c.bloomCap = 0.18
        c.sharpness = 0.16
        s.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.72
        s.shadowSoft = 0.40
        s.dofFar = 0.08
        s.atmDensity = 0.17
        s.sunRays = 0.22
        s.waterReflect = 0.60
        s.cloudCover = 0.48
        s.fogHaze = 0.22
        s.starBoost = 0.58
        State.dlss5FullReflect = false
        State.dlss5RayTrace = true
    elseif bestKey == "forest_scenery" then
        profile = "Rừng Già • Xanh Mướt"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.68
        c.bright = math.clamp((isNight and 0.12 or 0.03) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.11 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.12 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.5
        c.lightCap = 0.64
        c.atmDensity = 0.18
        c.bloomCap = 0.18
        c.nightBoost = 0.14
        c.sharpness = 0.16
        s.bright = math.clamp((isNight and 0.09 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.72
        s.shadowSoft = 0.40
        s.dofFar = 0.07
        s.atmDensity = 0.20
        s.sunRays = 0.24
        s.waterReflect = 0.64
        s.cloudCover = 0.58
        s.fogHaze = 0.30
        s.starBoost = 0.52
    elseif bestKey == "anime_world" then
        profile = "Thế Giới Mở • Tươi Sáng"
        bestMode = "Combat"
        preset = "Balance"
        d5Str = 0.68
        c.bright = math.clamp((isNight and 0.12 or 0.04) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.11 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.bloomCap = 0.18
        c.sharpness = 0.18
        s.bright = math.clamp((isNight and 0.10 or 0.03) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.72
        s.shadowSoft = 0.40
        s.atmDensity = 0.12
        s.sunRays = 0.14
        s.waterReflect = 0.68
        s.cloudCover = 0.56
        s.fogHaze = 0.18
    elseif bestKey == "desert_ruins" then
        profile = "Hoang Mạc • Nắng Vàng"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.66
        c.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.12 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.bloomCap = 0.24
        c.sharpness = 0.16
        s.bright = math.clamp(0.02 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.68
        s.shadowSoft = 0.40
        s.atmDensity = 0.18
        s.sunRays = 0.16
        s.cloudCover = 0.38
        s.fogHaze = 0.26
    elseif bestKey == "snow_arctic" then
        profile = "Tuyết Trắng • Thanh Mát"
        bestMode = "Scenery"
        preset = "Natural"
        d5Str = 0.60
        c.bright = math.clamp(-0.02 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.bloomCap = 0.18
        c.sharpness = 0.16
        s.bright = math.clamp(-0.03 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.11 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.09 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.78
        s.shadowSoft = 0.40
        s.atmDensity = 0.16
        s.sunRays = 0.10
        s.cloudCover = 0.52
        s.fogHaze = 0.22
    elseif bestKey == "racing_drift" then
        profile = "Đua xe (đường rõ, màu thật)"
        bestMode = "Combat"
        preset = "Balance"
        d5Str = 0.64
        c.bright = math.clamp((isNight and 0.10 or 0.03) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.38
        c.bloomCap = 0.16
        c.sharpness = 0.22
        s.bright = math.clamp((isNight and 0.08 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.72
        s.shadowSoft = 0.38
        s.atmDensity = 0.08
        s.sunRays = 0.10
        s.fogHaze = 0.10
    elseif bestKey == "volcano_lava" then
        profile = "Hang dung nham (dịu chói đỏ)"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.66
        c.bright = math.clamp(0.05 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.02 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.44
        c.bloomCap = 0.15
        s.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.04 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.60
        s.shadowSoft = 0.44
        s.atmDensity = 0.20
        s.sunRays = 0.08
        s.fogHaze = 0.28
    elseif bestKey == "swamp_rain" then
        profile = "Đầm lầy & Trời mưa (ẩm dịu)"
        bestMode = "Scenery"
        preset = "Natural"
        d5Str = 0.64
        c.bright = math.clamp(0.08 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.07 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.03 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.50
        c.bloomCap = 0.14
        s.bright = math.clamp(0.06 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.08 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.04 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.70
        s.shadowSoft = 0.50
        s.atmDensity = 0.24
        s.sunRays = 0.05
        s.fogHaze = 0.34
    elseif bestKey == "farm_village" then
        profile = "Nông trại & Làng quê (nắng ấm)"
        bestMode = "Scenery"
        preset = "Natural"
        d5Str = 0.62
        c.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.06 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.46
        c.bloomCap = 0.14
        s.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.07 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.07 + tVib, -0.4, 0.35)
        s.scenery = 2
        s.envReflect = 0.62
        s.shadowSoft = 0.46
        s.atmDensity = 0.10
        s.sunRays = 0.14
        s.cloudCover = 0.42
        s.fogHaze = 0.12
    elseif bestKey == "space_station" then
        profile = "Trạm vũ trụ & Không gian (sắc nét)"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.70
        c.bright = math.clamp(0.07 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.07 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.38
        c.bloomCap = 0.18
        s.bright = math.clamp(0.05 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.11 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.74
        s.shadowSoft = 0.38
        s.atmDensity = 0.08
        s.sunRays = 0.06
        s.starBoost = 0.75
        State.dlss5RayTrace = true
    elseif bestKey == "cherry_blossom" then
        profile = "Hoa anh đào (dịu nhẹ, hồng ấm)"
        bestMode = "Scenery"
        preset = "Natural"
        d5Str = 0.62
        c.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.06 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.48
        c.bloomCap = 0.16
        s.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.07 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.07 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.64
        s.shadowSoft = 0.48
        s.atmDensity = 0.12
        s.sunRays = 0.14
        s.cloudCover = 0.44
        s.fogHaze = 0.16
    elseif bestKey == "cyber_underground" then
        profile = "Hầm ngầm & Tàu điện (sáng rõ góc tối)"
        bestMode = "Scenery"
        preset = "Balance"
        d5Str = 0.66
        c.bright = math.clamp(0.14 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.42
        c.bloomCap = 0.16
        s.bright = math.clamp(0.12 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.70
        s.shadowSoft = 0.42
        s.atmDensity = 0.08
        s.sunRays = 0.06
        s.fogHaze = 0.12
    elseif bestKey == "mountain_cloud" then
        profile = "Đỉnh núi & Mây mù (trong lành, xa rõ)"
        bestMode = "Scenery"
        preset = "Natural"
        d5Str = 0.64
        c.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.08 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.46
        c.bloomCap = 0.15
        s.bright = math.clamp(0.02 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.07 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.68
        s.shadowSoft = 0.46
        s.atmDensity = 0.16
        s.sunRays = 0.16
        s.cloudCover = 0.50
        s.fogHaze = 0.22
    elseif bestKey == "amusement_park" then
        profile = "Công viên giải trí (tươi vui, không gắt)"
        bestMode = "Scenery"
        preset = "Balance"
        d5Str = 0.64
        c.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.08 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.44
        c.bloomCap = 0.16
        s.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.68
        s.shadowSoft = 0.44
        s.atmDensity = 0.10
        s.sunRays = 0.12
        s.cloudCover = 0.44
        s.fogHaze = 0.12
    elseif bestKey == "ancient_temple" then
        profile = "Đền cổ & Rừng trúc (trầm ấm, yên tĩnh)"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.66
        c.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.05 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.48
        c.bloomCap = 0.15
        s.bright = math.clamp(0.02 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.62
        s.shadowSoft = 0.48
        s.atmDensity = 0.18
        s.sunRays = 0.16
        s.fogHaze = 0.24
    elseif bestKey == "library_museum" then
        profile = "Thư viện & Bảo tàng (ấm nhẹ, rõ chi tiết)"
        bestMode = "Scenery"
        preset = "Natural"
        d5Str = 0.62
        c.bright = math.clamp(0.10 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.07 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.05 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.46
        c.bloomCap = 0.13
        s.bright = math.clamp(0.08 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.08 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.64
        s.shadowSoft = 0.46
        s.atmDensity = 0.06
        s.sunRays = 0.06
        s.fogHaze = 0.08
    elseif bestKey == "airport_harbor" then
        profile = "Sân bay & Bến cảng (trời quang, sáng rõ)"
        bestMode = "Scenery"
        preset = "Balance"
        d5Str = 0.64
        c.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.08 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.07 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.bloomCap = 0.15
        s.bright = math.clamp(0.02 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.72
        s.shadowSoft = 0.40
        s.atmDensity = 0.10
        s.sunRays = 0.12
        s.waterReflect = 0.62
        s.cloudCover = 0.44
        s.fogHaze = 0.12
    elseif bestKey == "camping_sunset" then
        profile = "Cắm trại & Rừng thông (ấm áp, dịu mắt)"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.64
        c.bright = math.clamp(0.05 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.08 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.07 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.46
        c.bloomCap = 0.16
        s.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.62
        s.shadowSoft = 0.46
        s.atmDensity = 0.16
        s.sunRays = 0.18
        s.cloudCover = 0.46
        s.fogHaze = 0.22
    elseif bestKey == "crystal_cave" then
        profile = "Hang pha lê & Kho báu (lấp lánh nhẹ, không chói)"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.68
        c.bright = math.clamp(0.11 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.06 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.42
        c.bloomCap = 0.18
        s.bright = math.clamp(0.09 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.08 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.74
        s.shadowSoft = 0.42
        s.atmDensity = 0.14
        s.sunRays = 0.08
        s.fogHaze = 0.20
    elseif bestKey == "battlefield_war" then
        profile = "Chiến trường & Đổ nát (bụi nhẹ, nhìn xa rõ)"
        bestMode = "Combat"
        preset = "Balance"
        d5Str = 0.64
        c.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.02 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.bloomCap = 0.14
        c.sharpness = 0.20
        s.bright = math.clamp(0.03 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.04 + tVib, -0.4, 0.35)
        s.scenery = 2
        s.envReflect = 0.58
        s.shadowSoft = 0.40
        s.atmDensity = 0.14
        s.sunRays = 0.08
        s.fogHaze = 0.18
    elseif bestKey == "obby_parkour" then
        profile = "Vượt Chướng • Sắc Nét"
        bestMode = "Combat"
        preset = "Natural"
        d5Str = 0.56
        c.bright = math.clamp(0.05 + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.08 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.bloomCap = 0.16
        c.sharpness = 0.18
        s.bright = math.clamp(0.04 + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.09 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.11 + tVib, -0.4, 0.35)
        s.scenery = 2
        s.envReflect = 0.62
        s.shadowSoft = 0.40
        s.atmDensity = 0.06
        s.sunRays = 0.06
        s.cloudCover = 0.44
        s.fogHaze = 0.08
    elseif bestKey == "city_scenery" then
        profile = "Phố Thị • Hiện Đại"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.70
        c.bright = math.clamp((isNight and 0.10 or 0.03) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.12 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.lampCap = 2.6
        c.lightCap = 0.66
        c.atmDensity = 0.12
        c.bloomCap = 0.18
        c.sharpness = 0.18
        s.bright = math.clamp((isNight and 0.08 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.10 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.72
        s.shadowSoft = 0.40
        s.dofFar = 0.05
        s.atmDensity = 0.13
        s.sunRays = 0.16
        s.waterReflect = 0.72
        s.cloudCover = 0.44
        s.fogHaze = 0.16
        s.starBoost = 0.50
        State.dlss5FullReflect = false
        State.dlss5RayTrace = true
    else
        profile = isNight and "Đêm Dịu • Thực Tế" or "Tự Nhiên • Cân Bằng"
        bestMode = "Scenery"
        preset = "Cinematic"
        d5Str = 0.66
        c.bright = math.clamp((isNight and 0.10 or 0.02) + tBright, -0.5, 1.0)
        c.contrast = math.clamp(0.11 + tCon, -0.4, 0.35)
        c.vibrance = math.clamp(0.11 + tVib, -0.4, 0.35)
        c.shadowSoft = 0.40
        c.atmDensity = 0.14
        c.bloomCap = 0.18
        c.nightBoost = 0.14
        c.sharpness = 0.16
        s.bright = math.clamp((isNight and 0.08 or 0.02) + tBright, -0.5, 1.0)
        s.contrast = math.clamp(0.12 + tCon, -0.4, 0.35)
        s.vibrance = math.clamp(0.10 + tVib, -0.4, 0.35)
        s.scenery = 3
        s.envReflect = 0.76
        s.shadowSoft = 0.40
        s.dofFar = 0.06
        s.atmDensity = 0.15
        s.sunRays = 0.18
        s.waterReflect = 0.70
        s.cloudCover = 0.52
        s.fogHaze = 0.20
        s.starBoost = 0.48
        State.dlss5FullReflect = false
    end
    State.mode = bestMode

    c.brightAuto = false
    s.brightAuto = false
    c.features.bloom = true
    c.features.rays = true
    c.features.color = true
    c.features.shadows = true
    if Fx.enforceAllShadows then pcall(Fx.enforceAllShadows, true) end
    c.features.tame = true
    c.features.atmo = true
    s.features.bloom = true
    s.features.rays = true
    s.features.color = true
    s.features.shadows = true
    s.features.atmo = true
    State.dlss5 = true
    State.dlss5Material = true
    State.dlss5Lighting = true
    State.dlss5PbrReal = true
    State.dlss5Preset = preset
    State.dlss5Strength = d5Str
    State.waterEnhance = (bestKey ~= "indoor")
    State.cloudPack = "Tự động"
    if sceneSat > 0.52 then
        State.masterIntensity = 0.74
    elseif sceneSat < 0.24 then
        State.masterIntensity = 0.94
    elseif bestKey == "fps" or bestKey == "obby_parkour" then
        State.masterIntensity = 0.80
    else
        State.masterIntensity = 0.88
    end
    useSafeSky = false
    State.safeSky = false
    if State.ultraFuture then State.future = false
    elseif not State.future then State.future = true end
    pcall(rawSet, Lighting, "GlobalShadows", true)
    Fx.userTouchedAtmo = true
    Fx.savedUserTouchedAtmo = true
    pcall(ensureAtmosphere)
    if useSafeSky then
        pcall(function()
            restoreObj(Lighting)
            restoreTech()
            local terr = workspace:FindFirstChildOfClass("Terrain")
            if terr then
                restoreObj(terr)
                local cl = terr:FindFirstChildOfClass("Clouds")
                if cl then restoreObj(cl) end
            end
            local sk = Lighting:FindFirstChildOfClass("Sky")
            if sk then restoreObj(sk) end
            for _, e in ipairs(Fx.muted) do restoreObj(e) end
            Fx.muted = {}
        end)
    end
    AutoScan.applied = true
    AutoScan.activeKey = bestKey
    AutoScan.lastMetrics = m
    AutoScan.profileName = profile
    local realWpn = (m.realGuns or 0) + (m.realMelee or 0) + (m.realSkillTools or 0)
    local reasonTxt = (bestMode == "Combat")
        and ("Vũ khí thật:%d • Remote:%d • NPC:%d"):format(realWpn, m.combatRemotes or 0, m.enemyNpcs or 0)
        or ((m.foliage >= 40 and "Rừng/Cây dày • ") or (m.water >= 20 and "Nước/Biển rộng • ") or (m.neon >= 12 and "Đèn Neon cao • ") or "Môi trường dịu • ")
            .. ("Vũ khí thật:%d"):format(realWpn)
    AutoScan.summary = ("AI %d%% → %s (%s) • DLSS5:%s\n%s | %d obj | Cây:%d Nước:%d Đèn:%d"):format(
        confidence, profile, bestMode, preset, reasonTxt,
        m.scanned or 0, m.foliage, m.water, m.lights
    )
    if State.enabled then
        pcall(applyAll, true)
        if not useSafeSky then pcall(applyTech) end
    end
    if refreshUI then pcall(refreshUI) end
end

local function actRunAutoScan()
    if AutoScan.scanning then return end
    AutoScan.scanning = true
    AutoScan.summary = "AI đang thu thập dữ liệu toàn map..."
    if refreshUI then pcall(refreshUI) end
    task.spawn(function()
        local clock = Lighting.ClockTime or 12
        local postFx = 0
        for _, e in ipairs(Lighting:GetChildren()) do
            if e:IsA("PostEffect") and e.Name:sub(1, 5) ~= "KATO_" and e.Enabled then
                postFx = postFx + 1
            end
        end

        -- Lấy metadata game (tên + mô tả + thể loại) nếu chưa có
        if (not State.gameDesc) and game.PlaceId and game.PlaceId > 0 then
            local okInfo, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
            if okInfo and type(info) == "table" then
                if info.Name then State.gameName = info.Name end
                if info.Description then State.gameDesc = info.Description end
                if info.Genre then State.gameGenre = tostring(info.Genre) end
            end
        end

        local metaText = ((State.gameName or "") .. " " .. (State.gameDesc or "") .. " " .. (State.gameGenre or "")):lower()
        local metaTokens = aiTokenize(metaText)
        local metaScenery = aiCountMetaHits(metaText, metaTokens, AI_KEYWORDS.sceneryMeta)
        local metaFps = aiCountMetaHits(metaText, metaTokens, AI_KEYWORDS.fpsMeta)
        local metaSkill = aiCountMetaHits(metaText, metaTokens, AI_KEYWORDS.skillMeta)
        local metaAction = aiCountMetaHits(metaText, metaTokens, AI_KEYWORDS.actionMeta)
        local metaSurvival = aiCountMetaHits(metaText, metaTokens, AI_KEYWORDS.survivalMeta)
        local metaHorror = aiCountMetaHits(metaText, metaTokens, AI_KEYWORDS.horrorMeta)

        local neon, lights, foliage, water, metalGlass = 0, 0, 0, 0, 0
        local skills, guns, action, survival = 0, 0, 0, 0
        local realGuns, realMelee, realSkillTools, realSurvTools = 0, 0, 0, 0
        local horrorProps, horrorTools, horrorSounds, horrorUi, horrorRemotes = 0, 0, 0, 0, 0
        local combatVfx, sceneryVfx = 0, 0
        local combatUi, sceneryUi, hasCrosshairUi = 0, 0, false
        local combatRemotes, enemyNpcs = 0, 0
        local scanned = 0
        local lastYield = os.clock()

        local function maybeYield(totalTarget)
            if os.clock() - lastYield >= 0.012 then
                AutoScan.summary = ("AI đang quét toàn map (không giới hạn)... %d / %d obj"):format(scanned, totalTarget)
                if refreshUI then pcall(refreshUI) end
                task.wait()
                lastYield = os.clock()
            end
        end

        local function classifyTool(toolObj, isRealContainer)
            local rawName = toolObj.Name
            if aiHasTokenFromRaw(rawName, AI_KEYWORDS.gunNames) then
                if isRealContainer then realGuns = realGuns + 1 else guns = guns + 1 end
            elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.meleeNames) then
                if isRealContainer then realMelee = realMelee + 1 else action = action + 1 end
            elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.skillNames) then
                if isRealContainer then realSkillTools = realSkillTools + 1 else skills = skills + 1 end
            elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.horrorNames) then
                if isRealContainer then horrorTools = horrorTools + 1 else horrorProps = horrorProps + 1 end
            elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.survivalNames) then
                if isRealContainer then realSurvTools = realSurvTools + 1 else survival = survival + 1 end
            end
        end

        -- 1. Quét toàn bộ workspace (KHÔNG giới hạn số lượng object)
        local playerChars = {}
        local PlayersSvc = game:GetService("Players")
        for _, plr in ipairs(PlayersSvc:GetPlayers()) do
            if plr.Character then playerChars[plr.Character] = true end
        end

        local allDesc = workspace:GetDescendants()
        local totalDesc = #allDesc
        for i = 1, totalDesc do
            if not alive then break end
            local inst = allDesc[i]
            scanned = scanned + 1
            if inst:IsA("BasePart") then
                local mat = inst.Material
                local rawName = inst.Name
                if mat == Enum.Material.Neon then
                    neon = neon + 1
                elseif mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass then
                    foliage = foliage + 1
                elseif mat == Enum.Material.Water then
                    water = water + 1
                elseif mat == Enum.Material.Metal or mat == Enum.Material.Glass or mat == Enum.Material.Ice or mat == Enum.Material.Marble then
                    metalGlass = metalGlass + 1
                elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.waterNames) then
                    if inst.Transparency > 0.05 then water = water + 1 end
                elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.foliageNames) then
                    foliage = foliage + 1
                else
                    local col = inst.Color
                    if col.G > col.R + 0.08 and col.G > col.B + 0.06 and col.G > 0.28 and (mat == Enum.Material.SmoothPlastic or mat == Enum.Material.Plastic or mat == Enum.Material.Fabric or inst:IsA("MeshPart")) then
                        foliage = foliage + 1
                    end
                end
            elseif inst:IsA("Model") then
                local rawName = inst.Name
                if aiHasTokenFromRaw(rawName, AI_KEYWORDS.foliageNames) then
                    foliage = foliage + 1
                end
            elseif inst:IsA("Humanoid") then
                local mdl = inst.Parent
                if mdl and not playerChars[mdl] then
                    if aiHasTokenFromRaw(mdl.Name, AI_KEYWORDS.actionNames) or aiHasTokenFromRaw(mdl.Name, AI_KEYWORDS.survivalNames) then
                        enemyNpcs = enemyNpcs + 1
                    end
                end
            elseif inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight") then
                if inst.Name ~= "Kato_DLSS5_GI" and inst.Enabled then
                    lights = lights + 1
                end
            elseif inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") or inst:IsA("Explosion") then
                -- Phân biệt VFX môi trường (ngắm cảnh) và VFX chiến đấu (skill/combat)
                local pName = (inst.Parent and inst.Parent.Name) or ""
                local gpName = (inst.Parent and inst.Parent.Parent and inst.Parent.Parent.Name) or ""
                local combined = inst.Name .. " " .. pName .. " " .. gpName
                local isAmb = aiHasTokenFromRaw(combined, AI_KEYWORDS.ambientVfx)
                local isCbt = aiHasTokenFromRaw(combined, AI_KEYWORDS.combatVfx)
                local inTool = aiIsInContainer(inst, AI_KEYWORDS.skillNames) or aiIsInContainer(inst, AI_KEYWORDS.gunNames) or aiIsInContainer(inst, AI_KEYWORDS.meleeNames)
                if inst:IsA("Explosion") then
                    combatVfx = combatVfx + 1
                    skills = skills + 1
                elseif inTool or (isCbt and not isAmb) then
                    combatVfx = combatVfx + 1
                    skills = skills + 1
                elseif isAmb then
                    sceneryVfx = sceneryVfx + 1
                else
                    -- VFX trung tính không gán nhầm là skill combat
                    sceneryVfx = sceneryVfx + 0.25
                end
            elseif inst:IsA("Tool") then
                local isInPlayer = (LocalPlayer and LocalPlayer.Character and inst:IsDescendantOf(LocalPlayer.Character))
                classifyTool(inst, isInPlayer)
            end

            -- Chỉ đếm tên object khi không phải cảnh quan/đèn/cây/trang trí môi trường (giảm mạnh báo giả như Skill:528)
            local rawName = inst.Name
            local isSceneryObj = aiHasTokenFromRaw(rawName, AI_KEYWORDS.foliageNames)
                or aiHasTokenFromRaw(rawName, AI_KEYWORDS.waterNames)
                or aiHasTokenFromRaw(rawName, AI_KEYWORDS.ambientVfx)
            if not isSceneryObj then
                local inRealWeaponFolder = inst:IsA("Tool") or aiIsInContainer(inst, AI_KEYWORDS.gunNames) or aiIsInContainer(inst, AI_KEYWORDS.skillNames)
                if inst:IsA("Sound") and aiHasTokenFromRaw(rawName, AI_KEYWORDS.horrorNames) then
                    horrorSounds = horrorSounds + 1
                elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.horrorNames) then
                    horrorProps = horrorProps + 0.5
                end
                if aiHasTokenFromRaw(rawName, AI_KEYWORDS.gunNames) then
                    guns = guns + (inRealWeaponFolder and 1 or 0.25)
                elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.skillNames) then
                    skills = skills + (inRealWeaponFolder and 1 or 0.15)
                elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.actionNames) then
                    action = action + 0.5
                elseif aiHasTokenFromRaw(rawName, AI_KEYWORDS.survivalNames) then
                    survival = survival + 0.5
                end
            end

            if scanned % 256 == 0 then
                maybeYield(totalDesc)
            end
        end

        -- 2. Quét container người chơi (vũ khí thật trong StarterPack, Backpack, Character)
        pcall(function()
            local seenTools = {}
            local containers = {}
            local sp = game:GetService("StarterPack")
            if sp then table.insert(containers, sp) end
            if LocalPlayer then
                local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
                if bp then table.insert(containers, bp) end
                if LocalPlayer.Character then table.insert(containers, LocalPlayer.Character) end
            end
            for _, cont in ipairs(containers) do
                for _, item in ipairs(cont:GetDescendants()) do
                    if item:IsA("Tool") and not seenTools[item] then
                        seenTools[item] = true
                        classifyTool(item, true)
                    end
                end
            end
        end)

        -- 3. Quét ReplicatedStorage (RemoteEvent/Function & kho vũ khí thật)
        pcall(function()
            local rs = game:GetService("ReplicatedStorage")
            if rs then
                local rsDesc = rs:GetDescendants()
                local rsTotal = #rsDesc
                for i = 1, rsTotal do
                    if not alive then break end
                    local item = rsDesc[i]
                    scanned = scanned + 1
                    if item:IsA("Tool") then
                        classifyTool(item, true)
                    elseif item:IsA("RemoteEvent") or item:IsA("RemoteFunction") then
                        if aiHasTokenFromRaw(item.Name, AI_KEYWORDS.horrorNames) then
                            horrorRemotes = horrorRemotes + 1
                        end
                        if aiHasTokenFromRaw(item.Name, AI_KEYWORDS.combatRemotes) then
                            combatRemotes = combatRemotes + 1
                        end
                    end
                    if i % 512 == 0 then
                        maybeYield(totalDesc + rsTotal)
                    end
                end
            end
        end)

        -- 4. Quét giao diện (StarterGui / PlayerGui) tìm manh mối Combat UI vs Scenery/Photo UI
        pcall(function()
            local uiRoots = {}
            local sg = game:GetService("StarterGui")
            if sg then table.insert(uiRoots, sg) end
            if LocalPlayer then
                local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
                if pg then table.insert(uiRoots, pg) end
            end
            local seenUi = {}
            for _, root in ipairs(uiRoots) do
                for _, item in ipairs(root:GetDescendants()) do
                    if item:IsA("GuiObject") and item.Name:sub(1, 5) ~= "KATO_" then
                        local key = item.Name:lower()
                        if not seenUi[key] then
                            seenUi[key] = true
                            if aiHasTokenFromRaw(item.Name, AI_KEYWORDS.horrorNames) then
                                horrorUi = horrorUi + 1
                            end
                            if aiHasTokenFromRaw(item.Name, AI_KEYWORDS.combatUi) then
                                combatUi = combatUi + 1
                                if key:find("crosshair") or key:find("reticle") then
                                    hasCrosshairUi = true
                                end
                            elseif aiHasTokenFromRaw(item.Name, AI_KEYWORDS.sceneryUi) then
                                sceneryUi = sceneryUi + 1
                            end
                        end
                    end
                end
            end
        end)

        -- 5. Quét địa hình Terrain quanh camera
        local cam = workspace.CurrentCamera
        pcall(function()
            local terr = workspace:FindFirstChildOfClass("Terrain")
            if terr and cam then
                local cp = cam.CFrame.Position
                local offsets = {
                    Vector3.new(0, 0, 0),
                    Vector3.new(64, 0, 0),
                    Vector3.new(-64, 0, 0),
                    Vector3.new(0, 0, 64),
                    Vector3.new(0, 0, -64),
                    Vector3.new(56, 0, 56),
                    Vector3.new(-56, 0, -56),
                }
                for _, off in ipairs(offsets) do
                    local center = cp + off
                    local r = Region3.new(center - Vector3.new(24, 24, 24), center + Vector3.new(24, 16, 24)):ExpandToGrid(4)
                    local mats = terr:ReadVoxels(r, 4)
                    local sz = mats.Size
                    for x = 1, sz.X do
                        for y = 1, sz.Y do
                            for z = 1, sz.Z do
                                local vm = mats[x][y][z]
                                if vm == Enum.Material.Water then
                                    water = water + 1
                                elseif vm == Enum.Material.Grass or vm == Enum.Material.LeafyGrass then
                                    foliage = foliage + 1
                                end
                            end
                        end
                    end
                end
            end
        end)

        local indoor = false
        if cam then
            local okR, hit = pcall(function()
                local params = RaycastParams.new()
                params.FilterType = Enum.RaycastFilterType.Exclude
                local ch = LocalPlayer and LocalPlayer.Character
                if ch then params.FilterDescendantsInstances = { ch } end
                return workspace:Raycast(cam.CFrame.Position, Vector3.new(0, 38, 0), params)
            end)
            if okR and hit and hit.Instance then indoor = true end
        end

        pcall(function()
            local ss = game:GetService("SoundService")
            for _, sObj in ipairs(ss:GetDescendants()) do
                if sObj:IsA("Sound") and aiHasTokenFromRaw(sObj.Name, AI_KEYWORDS.horrorNames) then
                    horrorSounds = horrorSounds + 1
                end
            end
        end)

        local m = {
            clock = clock,
            postFx = postFx,
            neon = neon,
            lights = lights,
            foliage = foliage,
            water = water,
            metalGlass = metalGlass,
            skills = skills,
            guns = guns,
            action = action,
            survival = survival,
            realGuns = realGuns,
            realMelee = realMelee,
            realSkillTools = realSkillTools,
            realSurvTools = realSurvTools,
            combatVfx = combatVfx,
            sceneryVfx = math.floor(sceneryVfx + 0.5),
            combatUi = combatUi,
            sceneryUi = sceneryUi,
            hasCrosshairUi = hasCrosshairUi,
            combatRemotes = combatRemotes,
            enemyNpcs = enemyNpcs,
            metaScenery = metaScenery,
            metaFps = metaFps,
            metaSkill = metaSkill,
            metaAction = metaAction,
            metaSurvival = metaSurvival,
            metaHorror = metaHorror,
            horrorProps = math.floor(horrorProps + 0.5),
            horrorTools = horrorTools,
            horrorSounds = horrorSounds,
            horrorUi = horrorUi,
            horrorRemotes = horrorRemotes,
            isDarkLighting = (Lighting.Brightness <= 1.25) or ((Lighting.Ambient.R + Lighting.Ambient.G + Lighting.Ambient.B) < 0.72),
            indoor = indoor,
            scanned = scanned,
        }
        AutoScan.lastMetrics = m
        AutoScan.scanning = false
        if alive then
            pcall(applyAutoScanProfile, m, true)
        end
    end)
end

local function actSelectAutoScanTone(idx)
    if not idx or idx < 1 or idx > #AutoScan.tones then return end
    AutoScan.toneIdx = idx
    State.autoTone = AutoScan.tones[idx]
    if AutoScan.applied and AutoScan.lastMetrics then
        pcall(applyAutoScanProfile, AutoScan.lastMetrics, false)
    else
        if State.enabled then pcall(applyAll, true) end
        if refreshUI then pcall(refreshUI) end
    end
end

local function actCycleAutoScanTone()
    actSelectAutoScanTone((AutoScan.toneIdx % #AutoScan.tones) + 1)
end

local function actRevertAutoScan()
    if not AutoScan.backup then return end
    local b = AutoScan.backup
    if b.mode == "Combat" or b.mode == "Scenery" then State.mode = b.mode end
    State.Combat = deepCopyTable(b.Combat)
    State.Scenery = deepCopyTable(b.Scenery)
    State.dlss5 = b.dlss5
    State.dlss5Preset = b.dlss5Preset
    State.dlss5Strength = b.dlss5Strength
    State.dlss5Material = b.dlss5Material
    State.dlss5Lighting = b.dlss5Lighting
    State.dlss5PbrReal = b.dlss5PbrReal
    State.dlss5FullReflect = b.dlss5FullReflect
    State.safeSky = b.safeSky
    State.autoTone = b.autoTone or "Tự động"
    Fx.userTouchedAtmo = b.userTouchedAtmo or false
    AutoScan.toneIdx = 1
    for i, t in ipairs(AutoScan.tones) do
        if t == State.autoTone then AutoScan.toneIdx = i break end
    end
    State.future = b.future == true
    State.ultraFuture = b.ultraFuture == true
    if State.ultraFuture then State.future = false end
    AutoScan.backup = nil
    AutoScan.applied = false
    AutoScan.activeKey = nil
    if AutoScan.lastMetrics then
        AutoScan.lastMetrics.aiKey = nil
        AutoScan.lastMetrics.forcedAiKey = nil
    end
    AutoScan.profileName = "Sẵn sàng"
    AutoScan.summary = "Đã tắt chế độ AI và trả về cài đặt trước đó."
    if State.enabled then
        pcall(applyAll, true)
        pcall(applyTech)
    end
    if refreshUI then pcall(refreshUI) end
end

Fx.UI.cardInfo = makeCard(scroll, 0, 134)
makeCardHeader(Fx.UI.cardInfo, "GAME & TÀI KHOẢN", C.gold)
Fx.UI.lblInfo = makeRichLabel(Fx.UI.cardInfo, 14, 38, 386, 88, 13)


local VisualUp = {
    dofObj = nil,
    origWater = nil,
    origPbr = nil,
    origCC = nil,
    origBloom = nil,
    origAtm = nil,
    origEnv = nil,
    ccObj = nil,
    bloomObj = nil,
    atmObj = nil,
    vignetteGui = nil,
    lastTod = 0,
    lastSun = 0,
    lastMist = 0,
    lastWater = 0,
    lastGuard = 0,
    moods = {
        Cinematic = {
            bright = 2.05, exp = -0.14, amb = Color3.fromRGB(68, 78, 102), outAmb = Color3.fromRGB(108, 124, 152),
            top = Color3.fromRGB(255, 218, 172), bot = Color3.fromRGB(40, 56, 88),
            ccTint = Color3.fromRGB(255, 238, 218), ccContrast = 0.28, ccSat = 0.16, ccBright = -0.03,
            bloomInt = 0.28, bloomSize = 20, bloomThr = 1.45,
            atmDens = 0.22, atmHaze = 0.85, atmCol = Color3.fromRGB(182, 200, 228), atmDec = Color3.fromRGB(110, 92, 112),
            pbrDiff = 0.85, pbrSpec = 0.90, shadowSoft = 0.22,
        },
        AnimeCrisp = {
            bright = 2.25, exp = 0.02, amb = Color3.fromRGB(122, 142, 178), outAmb = Color3.fromRGB(160, 188, 232),
            top = Color3.fromRGB(210, 238, 255), bot = Color3.fromRGB(96, 132, 188),
            ccTint = Color3.fromRGB(244, 252, 255), ccContrast = 0.22, ccSat = 0.38, ccBright = 0.05,
            bloomInt = 0.24, bloomSize = 18, bloomThr = 1.48,
            atmDens = 0.14, atmHaze = 0.40, atmCol = Color3.fromRGB(172, 220, 255), atmDec = Color3.fromRGB(122, 174, 240),
            pbrDiff = 0.72, pbrSpec = 0.75, shadowSoft = 0.38,
        },
        DarkFantasy = {
            bright = 1.55, exp = -0.22, amb = Color3.fromRGB(52, 44, 82), outAmb = Color3.fromRGB(82, 68, 128),
            top = Color3.fromRGB(172, 136, 255), bot = Color3.fromRGB(24, 20, 52),
            ccTint = Color3.fromRGB(218, 202, 255), ccContrast = 0.34, ccSat = 0.22, ccBright = -0.05,
            bloomInt = 0.32, bloomSize = 22, bloomThr = 1.38,
            atmDens = 0.28, atmHaze = 1.15, atmCol = Color3.fromRGB(102, 82, 168), atmDec = Color3.fromRGB(50, 36, 92),
            pbrDiff = 0.88, pbrSpec = 0.95, shadowSoft = 0.16,
        },
        WarmSunset = {
            bright = 2.05, exp = -0.02, amb = Color3.fromRGB(148, 92, 68), outAmb = Color3.fromRGB(212, 128, 78),
            top = Color3.fromRGB(255, 170, 102), bot = Color3.fromRGB(128, 62, 82),
            ccTint = Color3.fromRGB(255, 218, 176), ccContrast = 0.25, ccSat = 0.30, ccBright = 0.02,
            bloomInt = 0.30, bloomSize = 22, bloomThr = 1.42,
            atmDens = 0.24, atmHaze = 0.95, atmCol = Color3.fromRGB(255, 182, 126), atmDec = Color3.fromRGB(184, 84, 80),
            pbrDiff = 0.86, pbrSpec = 0.88, shadowSoft = 0.28,
        },
        CrystalClear = {
            bright = 2.15, exp = 0.0, amb = Color3.fromRGB(132, 140, 152), outAmb = Color3.fromRGB(174, 186, 204),
            top = Color3.fromRGB(252, 254, 255), bot = Color3.fromRGB(120, 136, 158),
            ccTint = Color3.fromRGB(255, 255, 255), ccContrast = 0.22, ccSat = 0.16, ccBright = 0.04,
            bloomInt = 0.18, bloomSize = 14, bloomThr = 1.55,
            atmDens = 0.06, atmHaze = 0.15, atmCol = Color3.fromRGB(224, 240, 255), atmDec = Color3.fromRGB(184, 214, 246),
            pbrDiff = 0.90, pbrSpec = 0.96, shadowSoft = 0.18,
        },
    },
    moodOrder = {
        { id = "Cinematic",    label = "Cinematic" },
        { id = "AnimeCrisp",   label = "Anime Crisp" },
        { id = "DarkFantasy",  label = "Dark Fantasy" },
        { id = "WarmSunset",   label = "Warm Sunset" },
        { id = "CrystalClear", label = "Crystal Clear" },
    },
    moodBtns = {},
}

-- 24h smooth keyframes for Dynamic TOD (no hard color jumps)
VisualUp.todKeys = {
    { t = 0.0,  tint = Color3.fromRGB(196, 214, 255), sat = 0.12, con = 0.20, top = Color3.fromRGB(108, 138, 218), bot = Color3.fromRGB(28, 38, 72),  outA = Color3.fromRGB(72, 90, 138) },
    { t = 5.0,  tint = Color3.fromRGB(224, 210, 242), sat = 0.16, con = 0.18, top = Color3.fromRGB(178, 152, 212), bot = Color3.fromRGB(58, 48, 86),  outA = Color3.fromRGB(112, 96, 132) },
    { t = 6.5,  tint = Color3.fromRGB(255, 224, 194), sat = 0.24, con = 0.18, top = Color3.fromRGB(255, 190, 138), bot = Color3.fromRGB(98, 72, 92),  outA = Color3.fromRGB(176, 132, 120) },
    { t = 9.0,  tint = Color3.fromRGB(248, 252, 255), sat = 0.22, con = 0.18, top = Color3.fromRGB(236, 246, 255), bot = Color3.fromRGB(110, 132, 168), outA = Color3.fromRGB(152, 174, 204) },
    { t = 13.0, tint = Color3.fromRGB(252, 253, 255), sat = 0.24, con = 0.20, top = Color3.fromRGB(248, 250, 255), bot = Color3.fromRGB(118, 138, 170), outA = Color3.fromRGB(160, 180, 208) },
    { t = 16.5, tint = Color3.fromRGB(255, 226, 188), sat = 0.28, con = 0.22, top = Color3.fromRGB(255, 178, 118), bot = Color3.fromRGB(108, 68, 86),  outA = Color3.fromRGB(192, 132, 108) },
    { t = 18.5, tint = Color3.fromRGB(255, 202, 166), sat = 0.26, con = 0.24, top = Color3.fromRGB(255, 140, 96),  bot = Color3.fromRGB(78, 46, 78),   outA = Color3.fromRGB(166, 102, 104) },
    { t = 20.5, tint = Color3.fromRGB(204, 214, 250), sat = 0.14, con = 0.20, top = Color3.fromRGB(122, 142, 214), bot = Color3.fromRGB(34, 42, 76),  outA = Color3.fromRGB(82, 98, 144) },
    { t = 24.0, tint = Color3.fromRGB(196, 214, 255), sat = 0.12, con = 0.20, top = Color3.fromRGB(108, 138, 218), bot = Color3.fromRGB(28, 38, 72),  outA = Color3.fromRGB(72, 90, 138) },
}

function VisualUp.sampleTod(ct)
    ct = (ct or 12) % 24
    local keys = VisualUp.todKeys
    local a, b = keys[1], keys[#keys]
    for i = 1, #keys - 1 do
        if ct >= keys[i].t and ct <= keys[i + 1].t then
            a, b = keys[i], keys[i + 1]
            break
        end
    end
    local span = math.max(b.t - a.t, 0.001)
    local alpha = math.clamp((ct - a.t) / span, 0, 1)
    return {
        tint = a.tint:Lerp(b.tint, alpha),
        sat  = a.sat + (b.sat - a.sat) * alpha,
        con  = a.con + (b.con - a.con) * alpha,
        top  = a.top:Lerp(b.top, alpha),
        bot  = a.bot:Lerp(b.bot, alpha),
        outA = a.outA:Lerp(b.outA, alpha),
    }
end

function VisualUp.ensureObj(name, className)
    local cur = Lighting:FindFirstChild(name)
    if cur and cur:IsA(className) then return cur end
    local obj = Instance.new(className)
    obj.Name = name
    obj.Parent = Lighting
    return obj
end

function VisualUp.destroyObj(name)
    for _, ch in ipairs(Lighting:GetChildren()) do
        if ch.Name == name then pcall(function() ch:Destroy() end) end
    end
end

function VisualUp.saveOrigEnv()
    if VisualUp.origEnv then return end
    VisualUp.origEnv = {
        Brightness = Lighting.Brightness,
        ExposureCompensation = Lighting.ExposureCompensation,
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        ColorShift_Top = Lighting.ColorShift_Top,
        ColorShift_Bottom = Lighting.ColorShift_Bottom,
    }
end

function VisualUp.restoreOrigEnv()
    if not VisualUp.origEnv then return end
    for k, v in pairs(VisualUp.origEnv) do
        pcall(function() Lighting[k] = v end)
    end
    VisualUp.origEnv = nil
end

function VisualUp.applyMoodPack(id)
    if id == "" or id == nil then
        State.moodPack = ""
        VisualUp.dirty = true
        VisualUp.composeLighting(true)
        if not (State.dynamicTod or (State.splitTone and State.splitTone ~= "") or (VisualUp.skyChip and VisualUp.skyChip ~= "") or State.proGradeOn) then
            VisualUp.restoreOrigEnv()
        end
        if State.pbrPolish then VisualUp.applyPbrPolish(true) end
        return
    end
    if not VisualUp.moods[id] then return end
    VisualUp.saveOrigEnv()
    State.moodPack = id
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
    if State.pbrPolish then VisualUp.applyPbrPolish(true) end
end

function VisualUp.applyRimDof(on)
    if not on then
        VisualUp.destroyObj("KatoShader_RimDof")
        VisualUp.dirty = true
        VisualUp.composeLighting(true)
        return
    end
    pcall(function()
        local dof = VisualUp.ensureObj("KatoShader_RimDof", "DepthOfFieldEffect")
        dof.Enabled = true
        dof.NearIntensity = 0.06
        dof.FocusDistance = 58
        dof.InFocusRadius = 78
        dof.FarIntensity = 0.38
    end)
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applyDynamicTod()
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applySmartSunRays(on)
    if not on then
        VisualUp.destroyObj("KatoShader_SunRays")
        return
    end
    local ct = (Lighting.ClockTime or 12) % 24
    local intensity, spread = 0, 0.55
    if ct >= 5.0 and ct < 8.5 then
        local peak = 1 - math.abs(ct - 6.75) / 1.75
        intensity = 0.12 + 0.22 * math.clamp(peak, 0, 1)
        spread = 0.72 + 0.22 * math.clamp(peak, 0, 1)
    elseif ct >= 8.5 and ct < 15.8 then
        intensity = 0.14
        spread = 0.62
    elseif ct >= 15.8 and ct < 19.8 then
        local peak = 1 - math.abs(ct - 17.8) / 2.0
        intensity = 0.14 + 0.24 * math.clamp(peak, 0, 1)
        spread = 0.76 + 0.22 * math.clamp(peak, 0, 1)
    else
        intensity = 0.0
        spread = 0.45
    end
    pcall(function()
        local sr = VisualUp.ensureObj("KatoShader_SunRays", "SunRaysEffect")
        sr.Enabled = (intensity > 0.01)
        sr.Intensity = intensity
        sr.Spread = spread
    end)
end

function VisualUp.applyPbrPolish(on)
    if not on then
        if VisualUp.origPbr then
            for k, v in pairs(VisualUp.origPbr) do
                pcall(function() Lighting[k] = v end)
            end
            VisualUp.origPbr = nil
        end
        return
    end
    if not VisualUp.origPbr then
        VisualUp.origPbr = {
            EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
            EnvironmentSpecularScale = Lighting.EnvironmentSpecularScale,
            ShadowSoftness = Lighting.ShadowSoftness,
            GlobalShadows = Lighting.GlobalShadows,
        }
    end
    local m = State.moodPack and VisualUp.moods[State.moodPack] or nil
    pcall(function()
        Lighting.GlobalShadows = true
        Lighting.EnvironmentDiffuseScale = (m and m.pbrDiff) or 0.85
        Lighting.EnvironmentSpecularScale = (m and m.pbrSpec) or 0.92
        Lighting.ShadowSoftness = (m and m.shadowSoft) or 0.22
    end)
end

function VisualUp.applyAerialMist(on)
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applyCinematicVignette(on)
    if not on then
        if VisualUp.vignetteGui then
            pcall(function() VisualUp.vignetteGui:Destroy() end)
            VisualUp.vignetteGui = nil
        end
        return
    end
    if VisualUp.vignetteGui and VisualUp.vignetteGui.Parent then return end
    pcall(function()
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local old = pg:FindFirstChild("KatoShader_Vignette")
        if old then old:Destroy() end
        local gui = Instance.new("ScreenGui")
        gui.Name = "KatoShader_Vignette"
        gui.IgnoreGuiInset = true
        gui.ResetOnSpawn = false
        gui.DisplayOrder = -1
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        local function edge(pos, size, rot, edgeAlpha)
            local f = Instance.new("Frame")
            f.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
            f.BorderSizePixel = 0
            f.Position = pos
            f.Size = size
            f.Active = false
            f.Selectable = false
            local g = Instance.new("UIGradient")
            g.Rotation = rot
            g.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, edgeAlpha),
                NumberSequenceKeypoint.new(0.45, math.min(edgeAlpha + 0.28, 1)),
                NumberSequenceKeypoint.new(1, 1),
            })
            g.Parent = f
            f.Parent = gui
        end
        edge(UDim2.new(0, 0, 0, 0),    UDim2.new(1, 0, 0.20, 0), 90,  0.48)
        edge(UDim2.new(0, 0, 0.80, 0), UDim2.new(1, 0, 0.20, 0), 270, 0.44)
        edge(UDim2.new(0, 0, 0, 0),    UDim2.new(0.18, 0, 1, 0), 0,   0.46)
        edge(UDim2.new(0.82, 0, 0, 0), UDim2.new(0.18, 0, 1, 0), 180, 0.46)
        gui.Parent = pg
        VisualUp.vignetteGui = gui
    end)
end

function VisualUp.applySmartWater(on)
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end
    if not on then
        if VisualUp.origWater then
            for p, v in pairs(VisualUp.origWater) do
                pcall(function() terrain[p] = v end)
            end
            VisualUp.origWater = nil
        end
        return
    end
    if not VisualUp.origWater then
        VisualUp.origWater = {
            WaterColor = terrain.WaterColor,
            WaterReflectance = terrain.WaterReflectance,
            WaterTransparency = terrain.WaterTransparency,
            WaterWaveSize = terrain.WaterWaveSize,
            WaterWaveSpeed = terrain.WaterWaveSpeed,
        }
    end
    local oa = Lighting.OutdoorAmbient or Color3.fromRGB(80, 140, 190)
    local cam = workspace.CurrentCamera
    local under = cam and (cam.CFrame.Position.Y < -2)
    pcall(function()
        terrain.WaterColor = Color3.new(
            math.clamp(oa.R * 0.24 + 0.22, 0.24, 0.48),
            math.clamp(oa.G * 0.28 + 0.58, 0.58, 0.84),
            math.clamp(oa.B * 0.26 + 0.68, 0.70, 0.94)
        )
        terrain.WaterReflectance = under and 0.10 or 0.34
        terrain.WaterTransparency = under and 0.78 or 0.72
        terrain.WaterWaveSize = under and 0.03 or 0.10
        terrain.WaterWaveSpeed = under and 5 or 9
    end)
end

function VisualUp.applyExposureGuard()
    if not State.exposureGuard then return end
    pcall(function()
        if Lighting.ExposureCompensation > 0.12 then
            Lighting.ExposureCompensation = 0.12
        end
        if Lighting.Brightness > 2.45 then
            Lighting.Brightness = 2.45
        end
        for _, ch in ipairs(Lighting:GetChildren()) do
            if ch:IsA("BloomEffect") and ch.Enabled and ch.Intensity > 0.42 then
                ch.Intensity = 0.42
            elseif ch:IsA("SunRaysEffect") and ch.Enabled and ch.Intensity > 0.24 then
                ch.Intensity = 0.24
            elseif ch:IsA("Atmosphere") and ch.Glare > 0.30 then
                ch.Glare = 0.30
            end
        end
    end)
end


function VisualUp.makeSlider(parent, labelText, y, minVal, maxVal, stepVal, fmt, getVal, onSet)
    local row = new("Frame", {
        Position = UDim2.fromOffset(10, y),
        Size = UDim2.fromOffset(394, 32),
        BackgroundColor3 = C.row,
        BorderSizePixel = 0,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, row)
    new("TextLabel", {
        Position = UDim2.fromOffset(8, 2),
        Size = UDim2.fromOffset(145, 13),
        BackgroundTransparency = 1,
        Font = FONT_BOLD,
        TextSize = 10,
        TextColor3 = C.sub,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = labelText,
    }, row)
    local valLbl = new("TextLabel", {
        Position = UDim2.fromOffset(156, 2),
        Size = UDim2.fromOffset(58, 13),
        BackgroundTransparency = 1,
        Font = FONT_BOLD,
        TextSize = 10,
        TextColor3 = C.gold,
        TextXAlignment = Enum.TextXAlignment.Right,
        Text = string.format(fmt, getVal()),
    }, row)
    local bar = new("TextButton", {
        Position = UDim2.fromOffset(8, 19),
        Size = UDim2.fromOffset(312, 8),
        BackgroundColor3 = Color3.fromRGB(28, 34, 48),
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    }, row)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, bar)
    local fill = new("Frame", {
        Position = UDim2.fromOffset(0, 0),
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = C.selStroke,
        BorderSizePixel = 0,
    }, bar)
    new("UICorner", { CornerRadius = UDim.new(0, 4) }, fill)

    local function sync()
        local v = math.clamp(getVal(), minVal, maxVal)
        local ratio = (v - minVal) / math.max(maxVal - minVal, 0.0001)
        fill.Size = UDim2.new(ratio, 0, 1, 0)
        valLbl.Text = string.format(fmt, v)
    end
    local function setFromX(absX)
        local rel = math.clamp((absX - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1)
        local raw = minVal + rel * (maxVal - minVal)
        local snapped = math.floor(raw / stepVal + 0.5) * stepVal
        snapped = math.clamp(snapped, minVal, maxVal)
        onSet(snapped)
        sync()
    end

    if not VisualUp.sliderInputHooked then
        VisualUp.sliderInputHooked = true
        track(UserInputService.InputChanged:Connect(function(inp)
            local cb = VisualUp.activeDragFn
            if cb and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
                cb(inp.Position.X)
            end
        end))
        track(UserInputService.InputEnded:Connect(function(inp)
            if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
                VisualUp.activeDragFn = nil
            end
        end))
    end
    bar.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            VisualUp.activeDragFn = setFromX
            setFromX(inp.Position.X)
        end
    end)
    makeActionButton(row, "-", 328, 4, 28, 24, C.btn, function()
        onSet(math.clamp(getVal() - stepVal, minVal, maxVal))
        sync()
    end, 13)
    makeActionButton(row, "+", 360, 4, 28, 24, C.btn, function()
        onSet(math.clamp(getVal() + stepVal, minVal, maxVal))
        sync()
    end, 13)
    sync()
    return { sync = sync }
end

function VisualUp.applyProGrade()
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applyProClock()
    if State.lockClockTime then
        VisualUp.saveOrigEnv()
        pcall(function() Lighting.ClockTime = State.proClockTime end)
    end
end

function VisualUp.applyProFov()
    local cam = workspace.CurrentCamera
    if not cam then return end
    if not State.proFovOn then
        if VisualUp.origFov then
            pcall(function() cam.FieldOfView = VisualUp.origFov end)
            VisualUp.origFov = nil
        end
        return
    end
    if not VisualUp.origFov then VisualUp.origFov = cam.FieldOfView end
    pcall(function() cam.FieldOfView = State.proFov end)
end

function VisualUp.applyWeather(kind)
    if VisualUp.weatherPart then
        pcall(function() VisualUp.weatherPart:Destroy() end)
        VisualUp.weatherPart = nil
    end
    State.weatherType = kind or ""
    if State.weatherType == "" then return end
    pcall(function()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local part = Instance.new("Part")
        part.Name = "KatoShader_WeatherBox"
        part.Size = Vector3.new(90, 2, 90)
        part.Transparency = 1
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 26, 0))
        local em = Instance.new("ParticleEmitter")
        em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        em.LightEmission = (kind == "Firefly") and 1 or 0.2
        if kind == "Rain" then
            em.Color = ColorSequence.new(Color3.fromRGB(185, 215, 255))
            em.Size = NumberSequence.new(0.14)
            em.Transparency = NumberSequence.new(0.35)
            em.Rate = 65
            em.Lifetime = NumberRange.new(0.7, 1.0)
            em.Speed = NumberRange.new(58, 72)
            em.EmissionDirection = Enum.NormalId.Bottom
        elseif kind == "Snow" then
            em.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
            em.Size = NumberSequence.new(0.30)
            em.Transparency = NumberSequence.new(0.15)
            em.Rate = 35
            em.Lifetime = NumberRange.new(3.0, 4.5)
            em.Speed = NumberRange.new(8, 13)
            em.SpreadAngle = Vector2.new(18, 18)
            em.EmissionDirection = Enum.NormalId.Bottom
        elseif kind == "Sakura" then
            em.Color = ColorSequence.new(Color3.fromRGB(255, 182, 214), Color3.fromRGB(255, 230, 240))
            em.Size = NumberSequence.new(0.36)
            em.Transparency = NumberSequence.new(0.12)
            em.Rate = 22
            em.Lifetime = NumberRange.new(3.5, 5.2)
            em.Speed = NumberRange.new(7, 11)
            em.SpreadAngle = Vector2.new(35, 35)
            em.RotSpeed = NumberRange.new(-90, 90)
            em.EmissionDirection = Enum.NormalId.Bottom
        elseif kind == "Firefly" then
            part.Size = Vector3.new(70, 14, 70)
            em.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120))
            em.Size = NumberSequence.new(0.24)
            em.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.3, 0.1),
                NumberSequenceKeypoint.new(0.7, 0.2),
                NumberSequenceKeypoint.new(1, 1),
            })
            em.Rate = 16
            em.Lifetime = NumberRange.new(2.5, 4.5)
            em.Speed = NumberRange.new(1.5, 3.5)
            em.SpreadAngle = Vector2.new(180, 180)
        end
        em.Parent = part
        part.Parent = workspace
        VisualUp.weatherPart = part
    end)
end

function VisualUp.isIndoors(camPos)
    local now = os.clock()
    if VisualUp.lastIndoorsCheck and (now - VisualUp.lastIndoorsCheck < 0.75) then
        return VisualUp.cachedIndoors or false
    end
    VisualUp.lastIndoorsCheck = now
    local hitRoof = false
    pcall(function()
        if not VisualUp.roofRayParams then
            local p = RaycastParams.new()
            p.FilterType = Enum.RaycastFilterType.Exclude
            VisualUp.roofRayParams = p
        end
        local ignore = {}
        local ch = LocalPlayer and LocalPlayer.Character
        if ch then ignore[#ignore + 1] = ch end
        if VisualUp.weatherPart then ignore[#ignore + 1] = VisualUp.weatherPart end
        if VisualUp.leavesPart then ignore[#ignore + 1] = VisualUp.leavesPart end
        if VisualUp.lanternPart then ignore[#ignore + 1] = VisualUp.lanternPart end
        VisualUp.roofRayParams.FilterDescendantsInstances = ignore
        hitRoof = (workspace:Raycast(camPos, Vector3.new(0, 35, 0), VisualUp.roofRayParams) ~= nil)
    end)
    VisualUp.cachedIndoors = hitRoof
    return hitRoof
end

function VisualUp.updateWeatherPos()
    if not VisualUp.weatherPart or not VisualUp.weatherPart.Parent then
        if State.weatherType ~= "" then VisualUp.applyWeather(State.weatherType) end
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local camPos = cam.CFrame.Position
    local isFirefly = (State.weatherType == "Firefly")
    local offY = isFirefly and 2 or 32
    VisualUp.weatherPart.CFrame = CFrame.new(camPos.X, camPos.Y + offY, camPos.Z)
    local indoors = (not isFirefly) and VisualUp.isIndoors(camPos)
    local ch = LocalPlayer and LocalPlayer.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    local closeZoom = root and ((camPos - root.Position).Magnitude < 12) or false
    local stateKey = (indoors and "1" or "0") .. (closeZoom and "1" or "0") .. State.weatherType
    if stateKey == VisualUp.lastWeatherKey then return end
    VisualUp.lastWeatherKey = stateKey
    local em = VisualUp.weatherPart:FindFirstChildOfClass("ParticleEmitter")
    if em then
        local baseRate = (State.weatherType == "Rain" and 65)
            or (State.weatherType == "Snow" and 35)
            or (State.weatherType == "Sakura" and 22)
            or 16
        em.Enabled = not indoors
        em.Rate = indoors and 0 or (closeZoom and math.floor(baseRate * 0.65) or baseRate)
    end
end

function VisualUp.applyLookLut(id)
    State.lookLut = id or ""
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applyFilmGrain(on)
    if not on then
        if VisualUp.grainGui then pcall(function() VisualUp.grainGui:Destroy() end); VisualUp.grainGui = nil end
        return
    end
    if VisualUp.grainGui and VisualUp.grainGui.Parent then return end
    pcall(function()
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local old = pg:FindFirstChild("KatoShader_FilmGrain")
        if old then old:Destroy() end
        local g = Instance.new("ScreenGui")
        g.Name = "KatoShader_FilmGrain"
        g.IgnoreGuiInset = true
        g.ResetOnSpawn = false
        g.DisplayOrder = -1
        local img = Instance.new("ImageLabel")
        img.BackgroundTransparency = 1
        img.Size = UDim2.new(1, 0, 1, 0)
        img.Image = "rbxassetid://9968344105"
        img.ImageTransparency = 0.91
        img.ScaleType = Enum.ScaleType.Tile
        img.TileSize = UDim2.fromOffset(256, 256)
        img.Active = false
        img.Parent = g
        g.Parent = pg
        VisualUp.grainGui = g
    end)
end

function VisualUp.applyLetterbox(on)
    if not on then
        if VisualUp.letterboxGui then pcall(function() VisualUp.letterboxGui:Destroy() end); VisualUp.letterboxGui = nil end
        return
    end
    if VisualUp.letterboxGui and VisualUp.letterboxGui.Parent then return end
    pcall(function()
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local old = pg:FindFirstChild("KatoShader_Letterbox")
        if old then old:Destroy() end
        local g = Instance.new("ScreenGui")
        g.Name = "KatoShader_Letterbox"
        g.IgnoreGuiInset = true
        g.ResetOnSpawn = false
        g.DisplayOrder = -2
        local function bar(pos, sz)
            local f = Instance.new("Frame")
            f.BackgroundColor3 = Color3.new(0, 0, 0)
            f.BorderSizePixel = 0
            f.Position = pos
            f.Size = sz
            f.Active = false
            f.Parent = g
        end
        bar(UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0.105, 0))
        bar(UDim2.new(0, 0, 0.895, 0), UDim2.new(1, 0, 0.105, 0))
        g.Parent = pg
        VisualUp.letterboxGui = g
    end)
end

function VisualUp.updateMotionBlur()
    if not State.motionBlurOn then
        VisualUp.destroyObj("KatoShader_MotionBlur")
        VisualUp.lastLook = nil
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local look = cam.CFrame.LookVector
    local target = 0
    if VisualUp.lastLook then
        local dot = math.clamp(VisualUp.lastLook:Dot(look), -1, 1)
        local ang = math.acos(dot)
        target = math.clamp(ang * 95, 0, 10)
    end
    VisualUp.lastLook = look
    VisualUp.curBlur = (VisualUp.curBlur or 0) * 0.65 + target * 0.35
    if VisualUp.curBlur < 0.3 then VisualUp.curBlur = 0 end
    pcall(function()
        local bl = VisualUp.ensureObj("KatoShader_MotionBlur", "BlurEffect")
        bl.Enabled = (VisualUp.curBlur > 0.25)
        bl.Size = VisualUp.curBlur
    end)
end

function VisualUp.exitPhotoMode()
    if VisualUp.photoExitGui then
        pcall(function() VisualUp.photoExitGui:Destroy() end)
        VisualUp.photoExitGui = nil
    end
    if VisualUp.savedPlayerGuis then
        for sgObj, wasOn in pairs(VisualUp.savedPlayerGuis) do
            pcall(function()
                if sgObj and sgObj.Parent then sgObj.Enabled = wasOn end
            end)
        end
        VisualUp.savedPlayerGuis = nil
    end
    pcall(function()
        game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
    end)
    if VisualUp.savedCoreGui then
        VisualUp.savedCoreGui = nil
    end
    State.hidden = false
    main.Visible = true
    if fpsHud then fpsHud.Visible = false end
    if refreshUI then pcall(refreshUI) end
end

function VisualUp.enterPhotoMode()
    State.hidden = true
    main.Visible = false
    if fpsHud then fpsHud.Visible = false end
    VisualUp.savedPlayerGuis = {}
    pcall(function()
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if pg then
            local keep = {
                KatoShader_PhotoExit = true,
                KatoShader_Letterbox = true,
                KatoShader_Vignette = true,
                KatoShader_FilmGrain = true,
                KatoShader_Chroma = true,
            }
            for _, ch in ipairs(pg:GetChildren()) do
                if ch:IsA("ScreenGui") and not keep[ch.Name] then
                    VisualUp.savedPlayerGuis[ch] = ch.Enabled
                    ch.Enabled = false
                end
            end
        end
    end)
    pcall(function()
        game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
    end)
    pcall(function()
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local old = pg:FindFirstChild("KatoShader_PhotoExit")
        if old then old:Destroy() end
        local g = Instance.new("ScreenGui")
        g.Name = "KatoShader_PhotoExit"
        g.IgnoreGuiInset = true
        g.ResetOnSpawn = false
        g.DisplayOrder = 9999
        local btn = Instance.new("TextButton")
        btn.Position = UDim2.new(1, -134, 1, -46)
        btn.Size = UDim2.fromOffset(120, 32)
        btn.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
        btn.BackgroundTransparency = 0.22
        btn.BorderSizePixel = 0
        btn.Font = FONT_BOLD
        btn.TextSize = 12
        btn.TextColor3 = Color3.fromRGB(240, 246, 255)
        btn.Text = "Thoát chụp"
        Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 16)
        local st = Instance.new("UIStroke", btn)
        st.Color = Color3.fromRGB(251, 191, 36)
        st.Thickness = 1
        st.Transparency = 0.35
        btn.MouseButton1Click:Connect(VisualUp.exitPhotoMode)
        btn.Parent = g
        g.Parent = pg
        VisualUp.photoExitGui = g
    end)
end


function VisualUp.applyVolClouds(on)
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end
    if not on then
        for _, ch in ipairs(terrain:GetChildren()) do
            if ch.Name == "KatoShader_Clouds" then pcall(function() ch:Destroy() end) end
        end
        return
    end
    pcall(function()
        local cl = terrain:FindFirstChild("KatoShader_Clouds")
        if not cl then
            cl = Instance.new("Clouds")
            cl.Name = "KatoShader_Clouds"
            cl.Parent = terrain
        end
        cl.Enabled = true
        cl.Cover = 0.62
        cl.Density = 0.72
        cl.Color = Color3.fromRGB(242, 246, 255)
    end)
end

function VisualUp.updateVolClouds()
    if not State.volClouds then return end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    local cl = terrain and terrain:FindFirstChild("KatoShader_Clouds")
    if not cl then return end
    local ct = (Lighting.ClockTime or 12) % 24
    local s = VisualUp.sampleTod(ct)
    pcall(function()
        cl.Color = s.tint:Lerp(Color3.fromRGB(255, 255, 255), 0.45)
        cl.Cover = (State.weatherType == "Rain") and 0.85 or 0.60
    end)
end

function VisualUp.updateStormLightning()
    if not State.stormLightning or not alive then return end
    local now = os.clock()
    if now < (VisualUp.nextBolt or 0) then return end
    VisualUp.nextBolt = now + math.random(5, 10)
    task.spawn(function()
        if not alive or not State.stormLightning then return end
        VisualUp.stormBoostB = 1.6; VisualUp.stormBoostE = 0.35; VisualUp.composeLighting(true)
        task.wait(0.06)
        VisualUp.stormBoostB = 0; VisualUp.stormBoostE = 0; VisualUp.composeLighting(true)
        if not alive or not State.stormLightning then return end
        task.wait(0.08)
        if not alive or not State.stormLightning then return end
        VisualUp.stormBoostB = 1.0; VisualUp.stormBoostE = 0.22; VisualUp.composeLighting(true)
        task.wait(0.07)
        VisualUp.stormBoostB = 0; VisualUp.stormBoostE = 0; VisualUp.composeLighting(true)
    end)
end

function VisualUp.applyAutumnLeaves(on)
    if VisualUp.leavesPart then
        pcall(function() VisualUp.leavesPart:Destroy() end)
        VisualUp.leavesPart = nil
    end
    if not on then return end
    pcall(function()
        local cam = workspace.CurrentCamera
        if not cam then return end
        local part = Instance.new("Part")
        part.Name = "KatoShader_AutumnLeaves"
        part.Size = Vector3.new(80, 2, 80)
        part.Transparency = 1
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 24, 0))
        local em = Instance.new("ParticleEmitter")
        em.Texture = "rbxasset://textures/particles/sparkles_main.dds"
        em.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(245, 165, 66)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(218, 92, 52)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 208, 96)),
        })
        em.Size = NumberSequence.new(0.42)
        em.Transparency = NumberSequence.new(0.10)
        em.Rate = 20
        em.Lifetime = NumberRange.new(3.8, 5.5)
        em.Speed = NumberRange.new(6, 10)
        em.SpreadAngle = Vector2.new(38, 38)
        em.RotSpeed = NumberRange.new(-120, 120)
        em.EmissionDirection = Enum.NormalId.Bottom
        em.Parent = part
        part.Parent = workspace
        VisualUp.leavesPart = part
    end)
end

function VisualUp.updateAutumnPos()
    if not VisualUp.leavesPart or not VisualUp.leavesPart.Parent then
        if State.autumnLeaves then VisualUp.applyAutumnLeaves(true) end
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local camPos = cam.CFrame.Position
    VisualUp.leavesPart.CFrame = CFrame.new(camPos.X, camPos.Y + 32, camPos.Z)
    local indoors = VisualUp.isIndoors(camPos)
    local ch = LocalPlayer and LocalPlayer.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    local closeZoom = root and ((camPos - root.Position).Magnitude < 12) or false
    local stateKey = (indoors and "1" or "0") .. (closeZoom and "1" or "0")
    if stateKey == VisualUp.lastLeavesKey then return end
    VisualUp.lastLeavesKey = stateKey
    local em = VisualUp.leavesPart:FindFirstChildOfClass("ParticleEmitter")
    if em then
        em.Enabled = not indoors
        em.Rate = indoors and 0 or (closeZoom and 12 or 20)
    end
end

function VisualUp.applyWarmLantern(on)
    if VisualUp.lanternPart then
        pcall(function() VisualUp.lanternPart:Destroy() end)
        VisualUp.lanternPart = nil
    end
    if not on then return end
    pcall(function()
        local ch = LocalPlayer and LocalPlayer.Character
        local root = ch and ch:FindFirstChild("HumanoidRootPart")
        local pos = root and root.Position or (workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or Vector3.new())
        local part = Instance.new("Part")
        part.Name = "KatoShader_Lantern"
        part.Size = Vector3.new(0.5, 0.5, 0.5)
        part.Transparency = 1
        part.Anchored = true
        part.CanCollide = false
        part.CanQuery = false
        part.CanTouch = false
        part.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
        local pl = Instance.new("PointLight")
        pl.Color = Color3.fromRGB(255, 200, 128)
        pl.Brightness = 2.6
        pl.Range = 36
        pl.Shadows = false
        pl.Parent = part
        part.Parent = workspace
        VisualUp.lanternPart = part
    end)
end

function VisualUp.updateLanternPos()
    if not VisualUp.lanternPart or not VisualUp.lanternPart.Parent then
        if State.warmLantern then VisualUp.applyWarmLantern(true) end
        return
    end
    local ch = LocalPlayer and LocalPlayer.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    if root then
        pcall(function()
            VisualUp.lanternPart.CFrame = CFrame.new(root.Position + Vector3.new(0, 3.5, 0))
        end)
    end
end

function VisualUp.applySplitTone(id)
    State.splitTone = id or ""
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applyClarity()
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applyChromatic(on)
    if not on then
        if VisualUp.chromaGui then pcall(function() VisualUp.chromaGui:Destroy() end); VisualUp.chromaGui = nil end
        return
    end
    if VisualUp.chromaGui and VisualUp.chromaGui.Parent then return end
    pcall(function()
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local old = pg:FindFirstChild("KatoShader_Chroma")
        if old then old:Destroy() end
        local g = Instance.new("ScreenGui")
        g.Name = "KatoShader_Chroma"
        g.IgnoreGuiInset = true
        g.ResetOnSpawn = false
        g.DisplayOrder = -1
        local function side(pos, sz, col, rot)
            local f = Instance.new("Frame")
            f.BackgroundColor3 = col
            f.BorderSizePixel = 0
            f.Position = pos
            f.Size = sz
            f.Active = false
            local gr = Instance.new("UIGradient")
            gr.Rotation = rot
            gr.Transparency = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.84),
                NumberSequenceKeypoint.new(0.55, 0.96),
                NumberSequenceKeypoint.new(1, 1),
            })
            gr.Parent = f
            f.Parent = g
        end
        side(UDim2.new(0, 0, 0, 0),    UDim2.new(0.10, 0, 1, 0), Color3.fromRGB(255, 40, 80),  0)
        side(UDim2.new(0.90, 0, 0, 0), UDim2.new(0.10, 0, 1, 0), Color3.fromRGB(40, 210, 255), 180)
        g.Parent = pg
        VisualUp.chromaGui = g
    end)
end

function VisualUp.applySkyColorChip(chipId)
    VisualUp.skyChip = (chipId ~= "Reset") and chipId or ""
    VisualUp.dirty = true
    VisualUp.composeLighting(true)
end

function VisualUp.applyCleanPlayers(on)
    pcall(function()
        for _, plr in ipairs(Players:GetPlayers()) do
            local ch = plr.Character
            local hum = ch and ch:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.DisplayDistanceType = on and Enum.HumanoidDisplayDistanceType.None or Enum.HumanoidDisplayDistanceType.Viewer
            end
        end
    end)
end

function VisualUp.applyHideCoreGui(on)
    pcall(function()
        local sg = game:GetService("StarterGui")
        -- Never toggle Backpack here so games with custom hotbars (like Blox Fruits) never break layout
        sg:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, not on)
        sg:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, not on)
    end)
end

function VisualUp.applyCamRoll()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local r = State.camRoll or 0
    if math.abs(r) < 0.2 then return end
    pcall(function()
        cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, math.rad(r))
    end)
end

function VisualUp.stopFreecam()
    State.freecamOn = false
    if VisualUp.fcGui then pcall(function() VisualUp.fcGui:Destroy() end); VisualUp.fcGui = nil end
    if VisualUp.fcConn then pcall(function() VisualUp.fcConn:Disconnect() end); VisualUp.fcConn = nil end
    local cam = workspace.CurrentCamera
    if cam and VisualUp.origCamType then
        pcall(function() cam.CameraType = VisualUp.origCamType end)
        VisualUp.origCamType = nil
    end
    if refreshUI then pcall(refreshUI) end
end

function VisualUp.toggleFreecam()
    if State.freecamOn then VisualUp.stopFreecam(); return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    State.freecamOn = true
    VisualUp.origCamType = cam.CameraType
    cam.CameraType = Enum.CameraType.Scriptable
    VisualUp.fcPos = cam.CFrame.Position
    local _, yaw, _ = cam.CFrame:ToEulerAnglesYXZ()
    VisualUp.fcYaw = yaw
    VisualUp.fcPitch = 0
    local fcSpeed = 48
    VisualUp.fcConn = RunService.RenderStepped:Connect(function(dt)
        if not State.freecamOn then return end
        if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
            local delta = UserInputService:GetMouseDelta()
            VisualUp.fcYaw = VisualUp.fcYaw - delta.X * 0.004
            VisualUp.fcPitch = math.clamp(VisualUp.fcPitch - delta.Y * 0.004, -1.45, 1.45)
        end
        local rot = CFrame.fromEulerAnglesYXZ(VisualUp.fcPitch, VisualUp.fcYaw, math.rad(State.camRoll or 0))
        local move = Vector3.new()
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + rot.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - rot.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + rot.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - rot.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.E) then move = move + Vector3.new(0, 1, 0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.Q) then move = move - Vector3.new(0, 1, 0) end
        if move.Magnitude > 0 then VisualUp.fcPos = VisualUp.fcPos + move.Unit * fcSpeed * dt end
        cam.CFrame = CFrame.new(VisualUp.fcPos) * rot
    end)
    pcall(function()
        local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
        if not pg then return end
        local g = Instance.new("ScreenGui")
        g.Name = "KatoShader_FcExit"
        g.IgnoreGuiInset = true
        g.ResetOnSpawn = false
        g.DisplayOrder = 9998
        local b = Instance.new("TextButton")
        b.Position = UDim2.new(0.5, -90, 1, -46)
        b.Size = UDim2.fromOffset(180, 30)
        b.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
        b.BackgroundTransparency = 0.22
        b.BorderSizePixel = 0
        b.Font = FONT_BOLD
        b.TextSize = 11
        b.TextColor3 = Color3.fromRGB(251, 191, 36)
        b.Text = "Thoát Freecam (WASD+QE)"
        Instance.new("UICorner", b).CornerRadius = UDim.new(0, 15)
        b.MouseButton1Click:Connect(VisualUp.stopFreecam)
        b.Parent = g
        g.Parent = pg
        VisualUp.fcGui = g
    end)
    if refreshUI then pcall(refreshUI) end
end


VisualUp.activeComboName = ""
VisualUp.compareBackup = nil

function VisualUp.countActivePro()
    local c = 0
    local flags = {
        "dynamicTod", "rimDof", "smartWater", "exposureGuard",
        "smartSunRays", "pbrPolish", "aerialMist", "cinematicVignette",
        "proGradeOn", "lockClockTime", "proFovOn",
        "filmGrain", "letterboxOn", "motionBlurOn",
        "volClouds", "stormLightning", "autumnLeaves", "warmLantern",
        "chromaticOn", "freecamOn", "cleanPlayers", "hideCoreGui",
    }
    for _, k in ipairs(flags) do
        if State[k] then c = c + 1 end
    end
    if State.moodPack and State.moodPack ~= "" then c = c + 1 end
    if State.weatherType and State.weatherType ~= "" then c = c + 1 end
    if State.lookLut and State.lookLut ~= "" then c = c + 1 end
    if State.splitTone and State.splitTone ~= "" then c = c + 1 end
    if (State.proClarity or 0) > 0.01 then c = c + 1 end
    if math.abs(State.camRoll or 0) > 0.2 then c = c + 1 end
    return c
end

function VisualUp.updateProStatusBar()
    if not Fx.UI.lblProStatus then return end
    local cnt = VisualUp.countActivePro()
    if VisualUp.compareBackup then
        Fx.UI.lblProStatus.Text = "Đang xem: GỐC (bấm lại để bật Pro)"
        Fx.UI.lblProStatus.TextColor3 = Color3.fromRGB(251, 191, 36)
        return
    end
    local tag = (VisualUp.activeComboName ~= "") and (" • " .. VisualUp.activeComboName) or ""
    Fx.UI.lblProStatus.Text = string.format("Đang bật: %d hiệu ứng%s", cnt, tag)
    Fx.UI.lblProStatus.TextColor3 = (cnt > 0) and Color3.fromRGB(110, 240, 164) or C.sub
end

function VisualUp.resetAllPro()
    VisualUp.compareBackup = nil
    VisualUp.activeComboName = ""
    State.dynamicTod = false
    State.rimDof = false
    State.smartWater = false
    State.exposureGuard = false
    State.smartSunRays = false
    State.pbrPolish = false
    State.aerialMist = false
    State.cinematicVignette = false
    State.proGradeOn = false
    State.lockClockTime = false
    State.proFovOn = false
    State.proFov = 70
    State.proBright = 2.0
    State.proExp = 0.0
    State.proContrast = 0.0
    State.proSat = 0.0
    State.proBloom = 0.35
    State.filmGrain = false
    State.letterboxOn = false
    State.motionBlurOn = false
    State.volClouds = false
    State.stormLightning = false
    State.autumnLeaves = false
    State.warmLantern = false
    State.splitTone = ""
    VisualUp.skyChip = ""
    VisualUp.stormBoostB = 0
    VisualUp.stormBoostE = 0
    State.proClarity = 0.0
    State.chromaticOn = false
    State.camRoll = 0
    State.cleanPlayers = false
    State.hideCoreGui = false
    State.autoRealTimeCombo = false
    State.weatherType = ""
    State.lookLut = ""
    State.moodPack = ""
    pcall(VisualUp.cleanup)
    pcall(VisualUp.applyProFov)
    pcall(VisualUp.applyMoodPack, "")
    if VisualUp.proSliders then
        for _, sl in pairs(VisualUp.proSliders) do pcall(sl.sync) end
    end
    if VisualUp.rsSliders then
        for _, sl in pairs(VisualUp.rsSliders) do pcall(sl.sync) end
    end
    VisualUp.updateProStatusBar()
    if refreshUI then pcall(refreshUI) end
end

function VisualUp.applyProCombo(id)
    VisualUp.resetAllPro()
    VisualUp.activeComboName = ""
    if id == "PVP" then
        VisualUp.activeComboName = "PVP Rõ Nét"
        State.exposureGuard = true
        State.pbrPolish = true
        State.proClarity = 0.45
        State.proFovOn = true
        State.proFov = 78
        pcall(VisualUp.applyMoodPack, "CrystalClear")
        pcall(VisualUp.applyExposureGuard)
        pcall(VisualUp.applyPbrPolish, true)
        pcall(VisualUp.applyClarity)
        pcall(VisualUp.applyProFov)
    elseif id == "Sunset" then
        VisualUp.activeComboName = "Hoàng Hôn Điện Ảnh"
        State.lockClockTime = true
        State.proClockTime = 17.6
        State.smartSunRays = true
        State.aerialMist = true
        State.smartWater = true
        State.volClouds = true
        State.cinematicVignette = true
        State.exposureGuard = true
        pcall(VisualUp.applyMoodPack, "WarmSunset")
        pcall(VisualUp.applyProClock)
        pcall(VisualUp.applySmartSunRays, true)
        pcall(VisualUp.applyAerialMist, true)
        pcall(VisualUp.applySmartWater, true)
        pcall(VisualUp.applyVolClouds, true)
        pcall(VisualUp.applyCinematicVignette, true)
    elseif id == "Anime" then
        VisualUp.activeComboName = "Anime Tươi"
        State.lockClockTime = true
        State.proClockTime = 13.5
        State.smartSunRays = true
        State.rimDof = true
        State.smartWater = true
        State.proClarity = 0.25
        State.exposureGuard = true
        pcall(VisualUp.applyMoodPack, "AnimeCrisp")
        pcall(VisualUp.applyProClock)
        pcall(VisualUp.applySmartSunRays, true)
        pcall(VisualUp.applyRimDof, true)
        pcall(VisualUp.applySmartWater, true)
        pcall(VisualUp.applyClarity)
    elseif id == "Neon" then
        VisualUp.activeComboName = "Đêm Neon"
        State.lockClockTime = true
        State.proClockTime = 22.2
        State.aerialMist = true
        State.warmLantern = true
        State.weatherType = "Firefly"
        State.chromaticOn = true
        State.cinematicVignette = true
        pcall(VisualUp.applyMoodPack, "DarkFantasy")
        pcall(VisualUp.applyProClock)
        pcall(VisualUp.applyAerialMist, true)
        pcall(VisualUp.applyWarmLantern, true)
        pcall(VisualUp.applyWeather, "Firefly")
        pcall(VisualUp.applyChromatic, true)
        pcall(VisualUp.applyCinematicVignette, true)
    elseif id == "TikTok" then
        VisualUp.activeComboName = "Quay TikTok 21:9"
        State.lockClockTime = true
        State.proClockTime = 17.2
        State.letterboxOn = true
        State.filmGrain = true
        State.motionBlurOn = true
        State.smartSunRays = true
        State.cinematicVignette = true
        State.lookLut = "TealOrange"
        pcall(VisualUp.applyMoodPack, "Cinematic")
        pcall(VisualUp.applyProClock)
        pcall(VisualUp.applyLetterbox, true)
        pcall(VisualUp.applyFilmGrain, true)
        pcall(VisualUp.applySmartSunRays, true)
        pcall(VisualUp.applyCinematicVignette, true)
        pcall(VisualUp.applyLookLut, "TealOrange")
    elseif id == "AFK" then
        VisualUp.activeComboName = "AFK Nhẹ Máy"
        State.exposureGuard = true
        pcall(VisualUp.applyExposureGuard)
    end
    if VisualUp.proSliders then
        for _, sl in pairs(VisualUp.proSliders) do pcall(sl.sync) end
    end
    if VisualUp.rsSliders then
        for _, sl in pairs(VisualUp.rsSliders) do pcall(sl.sync) end
    end
    VisualUp.updateProStatusBar()
    if refreshUI then pcall(refreshUI) end
end

function VisualUp.getProSnapshot()
    return {
        dynamicTod = State.dynamicTod, rimDof = State.rimDof, smartWater = State.smartWater,
        exposureGuard = State.exposureGuard, smartSunRays = State.smartSunRays, pbrPolish = State.pbrPolish,
        aerialMist = State.aerialMist, cinematicVignette = State.cinematicVignette,
        proGradeOn = State.proGradeOn, lockClockTime = State.lockClockTime, proClockTime = State.proClockTime,
        proFovOn = State.proFovOn, proFov = State.proFov, proBright = State.proBright, proExp = State.proExp,
        proContrast = State.proContrast, proSat = State.proSat, proBloom = State.proBloom,
        weatherType = State.weatherType, lookLut = State.lookLut, filmGrain = State.filmGrain,
        letterboxOn = State.letterboxOn, motionBlurOn = State.motionBlurOn, volClouds = State.volClouds,
        stormLightning = State.stormLightning, autumnLeaves = State.autumnLeaves, warmLantern = State.warmLantern,
        splitTone = State.splitTone, proClarity = State.proClarity, chromaticOn = State.chromaticOn,
        camRoll = State.camRoll, cleanPlayers = State.cleanPlayers, hideCoreGui = State.hideCoreGui,
        moodPack = State.moodPack,
    }
end

function VisualUp.applyProSnapshot(d)
    if type(d) ~= "table" then return end
    VisualUp.resetAllPro()
    for k, v in pairs(d) do
        if State[k] ~= nil then State[k] = v end
    end
    if State.moodPack and State.moodPack ~= "" then pcall(VisualUp.applyMoodPack, State.moodPack) end
    if State.dynamicTod then pcall(VisualUp.applyDynamicTod) end
    if State.rimDof then pcall(VisualUp.applyRimDof, true) end
    if State.smartWater then pcall(VisualUp.applySmartWater, true) end
    if State.exposureGuard then pcall(VisualUp.applyExposureGuard) end
    if State.smartSunRays then pcall(VisualUp.applySmartSunRays, true) end
    if State.pbrPolish then pcall(VisualUp.applyPbrPolish, true) end
    if State.aerialMist then pcall(VisualUp.applyAerialMist, true) end
    if State.cinematicVignette then pcall(VisualUp.applyCinematicVignette, true) end
    if State.proGradeOn then pcall(VisualUp.applyProGrade) end
    if State.lockClockTime then pcall(VisualUp.applyProClock) end
    if State.proFovOn then pcall(VisualUp.applyProFov) end
    if State.weatherType and State.weatherType ~= "" then pcall(VisualUp.applyWeather, State.weatherType) end
    if State.lookLut and State.lookLut ~= "" then pcall(VisualUp.applyLookLut, State.lookLut) end
    if State.filmGrain then pcall(VisualUp.applyFilmGrain, true) end
    if State.letterboxOn then pcall(VisualUp.applyLetterbox, true) end
    if State.volClouds then pcall(VisualUp.applyVolClouds, true) end
    if State.autumnLeaves then pcall(VisualUp.applyAutumnLeaves, true) end
    if State.warmLantern then pcall(VisualUp.applyWarmLantern, true) end
    if State.splitTone and State.splitTone ~= "" then pcall(VisualUp.applySplitTone, State.splitTone) end
    if (State.proClarity or 0) > 0.01 then pcall(VisualUp.applyClarity) end
    if State.chromaticOn then pcall(VisualUp.applyChromatic, true) end
    if State.cleanPlayers then pcall(VisualUp.applyCleanPlayers, true) end
    if State.hideCoreGui then pcall(VisualUp.applyHideCoreGui, true) end
    if VisualUp.proSliders then for _, sl in pairs(VisualUp.proSliders) do pcall(sl.sync) end end
    if VisualUp.rsSliders then for _, sl in pairs(VisualUp.rsSliders) do pcall(sl.sync) end end
    VisualUp.updateProStatusBar()
    if refreshUI then pcall(refreshUI) end
end

function VisualUp.toggleBeforeAfter()
    if VisualUp.compareBackup then
        local snap = VisualUp.compareBackup
        VisualUp.compareBackup = nil
        VisualUp.applyProSnapshot(snap)
        if Fx.UI.btnProCompare then Fx.UI.btnProCompare.Text = "So sánh: Gốc" end
    else
        local snap = VisualUp.getProSnapshot()
        VisualUp.resetAllPro()
        VisualUp.compareBackup = snap
        if Fx.UI.btnProCompare then Fx.UI.btnProCompare.Text = "Bật lại Pro" end
    end
    VisualUp.updateProStatusBar()
end

function VisualUp.savePerGamePro()
    local pid = tostring(game.PlaceId or 0)
    local fname = "KatoShader_Game_" .. pid .. ".json"
    local ok = false
    pcall(function()
        if writefile then
            local enc = HttpService:JSONEncode(VisualUp.getProSnapshot())
            writefile(fname, enc)
            ok = true
        end
    end)
    if Fx.UI.lblProStatus then
        Fx.UI.lblProStatus.Text = ok and ("Đã lưu riêng cho map " .. pid) or "Executor không hỗ trợ ghi file"
        Fx.UI.lblProStatus.TextColor3 = ok and Color3.fromRGB(110, 240, 164) or Color3.fromRGB(251, 191, 36)
    end
end

function VisualUp.loadPerGamePro()
    local pid = tostring(game.PlaceId or 0)
    local fname = "KatoShader_Game_" .. pid .. ".json"
    local loaded = false
    pcall(function()
        if isfile and readfile and isfile(fname) then
            local raw = readfile(fname)
            local dec = HttpService:JSONDecode(raw)
            if type(dec) == "table" then
                VisualUp.applyProSnapshot(dec)
                VisualUp.activeComboName = "Map " .. pid
                loaded = true
            end
        end
    end)
    if Fx.UI.lblProStatus then
        Fx.UI.lblProStatus.Text = loaded and ("Đã nạp cấu hình map " .. pid) or ("Chưa có cấu hình map " .. pid)
        Fx.UI.lblProStatus.TextColor3 = loaded and Color3.fromRGB(110, 240, 164) or Color3.fromRGB(251, 191, 36)
    end
end


VisualUp.searchIndex = {
    { k = "pvp", sub = "Combo", label = "PVP Rõ Nét" },
    { k = "hoang hon", sub = "Combo", label = "Hoàng Hôn Điện Ảnh" },
    { k = "hoàng hôn", sub = "Combo", label = "Hoàng Hôn Điện Ảnh" },
    { k = "sunset", sub = "Combo", label = "Hoàng Hôn Điện Ảnh" },
    { k = "anime", sub = "Combo", label = "Anime Tươi" },
    { k = "neon", sub = "Combo", label = "Đêm Neon" },
    { k = "tiktok", sub = "Combo", label = "Quay TikTok 21:9" },
    { k = "afk", sub = "Combo", label = "AFK Nhẹ Máy" },
    { k = "combo", sub = "Combo", label = "Combo 1 chạm" },
    { k = "so sanh", sub = "Combo", label = "So sánh: Gốc" },
    { k = "so sánh", sub = "Combo", label = "So sánh: Gốc" },
    { k = "luu", sub = "Combo", label = "Lưu riêng game" },
    { k = "lưu", sub = "Combo", label = "Lưu riêng game" },
    { k = "random", sub = "Combo", label = "Ngẫu nhiên đẹp" },
    { k = "ngau nhien", sub = "Combo", label = "Ngẫu nhiên đẹp" },
    { k = "ngẫu nhiên", sub = "Combo", label = "Ngẫu nhiên đẹp" },
    { k = "lerp", sub = "Up", label = "Giờ động mượt" },
    { k = "dof", sub = "Up", label = "Khí quyển & DoF rõ" },
    { k = "nuoc", sub = "Up", label = "Nước thông minh+" },
    { k = "nước", sub = "Up", label = "Nước thông minh+" },
    { k = "water", sub = "Up", label = "Nước thông minh+" },
    { k = "choi", sub = "Up", label = "Chống chói skill" },
    { k = "chói", sub = "Up", label = "Chống chói skill" },
    { k = "sun", sub = "Up", label = "Tia nắng thể tích" },
    { k = "nang", sub = "Up", label = "Tia nắng thể tích" },
    { k = "nắng", sub = "Up", label = "Tia nắng thể tích" },
    { k = "pbr", sub = "Up", label = "Độ sâu bóng & PBR" },
    { k = "bong", sub = "Up", label = "Độ sâu bóng & PBR" },
    { k = "bóng", sub = "Up", label = "Độ sâu bóng & PBR" },
    { k = "suong", sub = "Up", label = "Sương chân trời" },
    { k = "sương", sub = "Up", label = "Sương chân trời" },
    { k = "vignette", sub = "Up", label = "Viền tối điện ảnh" },
    { k = "vien", sub = "Up", label = "Viền tối điện ảnh" },
    { k = "viền", sub = "Up", label = "Viền tối điện ảnh" },
    { k = "mood", sub = "Up", label = "Mood Packs" },
    { k = "fov", sub = "Grade", label = "Góc nhìn FOV" },
    { k = "gio", sub = "Grade", label = "Giờ trong ngày" },
    { k = "giờ", sub = "Grade", label = "Giờ trong ngày" },
    { k = "clock", sub = "Grade", label = "Giờ trong ngày" },
    { k = "sang", sub = "Grade", label = "Độ sáng" },
    { k = "sáng", sub = "Grade", label = "Độ sáng" },
    { k = "phoi", sub = "Grade", label = "Phơi sáng" },
    { k = "phơi", sub = "Grade", label = "Phơi sáng" },
    { k = "exposure", sub = "Grade", label = "Phơi sáng" },
    { k = "tuong phan", sub = "Grade", label = "Tương phản" },
    { k = "tương phản", sub = "Grade", label = "Tương phản" },
    { k = "contrast", sub = "Grade", label = "Tương phản" },
    { k = "bao hoa", sub = "Grade", label = "Bão hòa màu" },
    { k = "bão hòa", sub = "Grade", label = "Bão hòa màu" },
    { k = "bloom", sub = "Grade", label = "Bloom" },
    { k = "mau", sub = "Grade", label = "Bảng màu" },
    { k = "màu", sub = "Grade", label = "Bảng màu" },
    { k = "mua", sub = "Sky", label = "Mưa nhẹ" },
    { k = "mưa", sub = "Sky", label = "Mưa nhẹ" },
    { k = "rain", sub = "Sky", label = "Mưa nhẹ" },
    { k = "tuyet", sub = "Sky", label = "Tuyết rơi" },
    { k = "tuyết", sub = "Sky", label = "Tuyết rơi" },
    { k = "snow", sub = "Sky", label = "Tuyết rơi" },
    { k = "anh dao", sub = "Sky", label = "Hoa anh đào" },
    { k = "anh đào", sub = "Sky", label = "Hoa anh đào" },
    { k = "sakura", sub = "Sky", label = "Hoa anh đào" },
    { k = "dom dom", sub = "Sky", label = "Đom đóm" },
    { k = "đom đóm", sub = "Sky", label = "Đom đóm" },
    { k = "lut", sub = "Sky", label = "Look LUT" },
    { k = "teal", sub = "Sky", label = "Teal & Orange" },
    { k = "sepia", sub = "Sky", label = "Sepia" },
    { k = "cold", sub = "Sky", label = "Cold Steel" },
    { k = "letterbox", sub = "Sky", label = "Letterbox 21:9" },
    { k = "21:9", sub = "Sky", label = "Letterbox 21:9" },
    { k = "grain", sub = "Sky", label = "Film Grain" },
    { k = "blur", sub = "Sky", label = "Motion Blur" },
    { k = "chup", sub = "Sky", label = "Chụp ảnh (Ẩn UI)" },
    { k = "chụp", sub = "Sky", label = "Chụp ảnh (Ẩn UI)" },
    { k = "may", sub = "ReShade", label = "Mây khối" },
    { k = "mây", sub = "ReShade", label = "Mây khối" },
    { k = "cloud", sub = "ReShade", label = "Mây khối" },
    { k = "bao", sub = "ReShade", label = "Bão sấm chớp" },
    { k = "bão", sub = "ReShade", label = "Bão sấm chớp" },
    { k = "sam", sub = "ReShade", label = "Bão sấm chớp" },
    { k = "sấm", sub = "ReShade", label = "Bão sấm chớp" },
    { k = "la roi", sub = "ReShade", label = "Lá rơi mùa thu" },
    { k = "lá rơi", sub = "ReShade", label = "Lá rơi mùa thu" },
    { k = "den", sub = "ReShade", label = "Đèn ấm quanh NV" },
    { k = "đèn", sub = "ReShade", label = "Đèn ấm quanh NV" },
    { k = "split", sub = "ReShade", label = "Tách màu Split Toning" },
    { k = "tim", sub = "ReShade", label = "Ánh trời Tím" },
    { k = "tím", sub = "ReShade", label = "Ánh trời Tím" },
    { k = "chromatic", sub = "ReShade", label = "Tách sắc Chromatic" },
    { k = "freecam", sub = "ReShade", label = "Freecam tự do" },
    { k = "clarity", sub = "ReShade", label = "Độ nét Clarity" },
    { k = "net", sub = "ReShade", label = "Độ nét Clarity" },
    { k = "nét", sub = "ReShade", label = "Độ nét Clarity" },
    { k = "roll", sub = "ReShade", label = "Camera Roll" },
    { k = "coregui", sub = "ReShade", label = "Ẩn CoreGui" },
    { k = "ten", sub = "ReShade", label = "Ẩn tên/máu NV" },
    { k = "tên", sub = "ReShade", label = "Ẩn tên/máu NV" },
}

function VisualUp.runSearch(raw)
    local q = string.lower((raw or ""):gsub("^%s+", ""):gsub("%s+$", ""))
    if q == "" then
        VisualUp.updateProStatusBar()
        return
    end
    for _, item in ipairs(VisualUp.searchIndex) do
        if string.find(item.k, q, 1, true) or string.find(string.lower(item.label), q, 1, true) then
            if Fx.UI.applyProSubTab then Fx.UI.applyProSubTab(item.sub) end
            if Fx.UI.lblProStatus then
                Fx.UI.lblProStatus.Text = "Tìm thấy: " .. item.label .. " (" .. item.sub .. ")"
                Fx.UI.lblProStatus.TextColor3 = Color3.fromRGB(56, 189, 248)
            end
            return
        end
    end
    if Fx.UI.lblProStatus then
        Fx.UI.lblProStatus.Text = "Không thấy mục khớp \"" .. q .. "\""
        Fx.UI.lblProStatus.TextColor3 = Color3.fromRGB(251, 191, 36)
    end
end

function VisualUp.applyRandomLook()
    local moods = { "Cinematic", "AnimeCrisp", "DarkFantasy", "WarmSunset", "CrystalClear" }
    local times = { 6.3, 10.5, 13.5, 17.4, 18.2, 22.0 }
    local weathers = { "", "", "Sakura", "Firefly", "Snow", "Rain" }
    local luts = { "", "", "TealOrange", "ColdSteel", "Sepia" }
    local pickMood = moods[math.random(1, #moods)]
    local pickTime = times[math.random(1, #times)]
    local pickWt = weathers[math.random(1, #weathers)]
    local pickLut = luts[math.random(1, #luts)]
    VisualUp.resetAllPro()
    VisualUp.activeComboName = "Ngẫu nhiên (" .. pickMood .. ")"
    State.exposureGuard = true
    State.lockClockTime = true
    State.proClockTime = pickTime
    State.smartSunRays = (pickTime >= 5.5 and pickTime <= 19.0)
    State.aerialMist = true
    State.smartWater = (math.random(1, 2) == 1)
    State.volClouds = (math.random(1, 2) == 1)
    State.cinematicVignette = (math.random(1, 2) == 1)
    State.proClarity = (math.random(1, 3) == 1) and 0.25 or 0
    State.weatherType = pickWt
    State.lookLut = pickLut
    pcall(VisualUp.applyMoodPack, pickMood)
    pcall(VisualUp.applyProClock)
    if State.smartSunRays then pcall(VisualUp.applySmartSunRays, true) end
    pcall(VisualUp.applyAerialMist, true)
    if State.smartWater then pcall(VisualUp.applySmartWater, true) end
    if State.volClouds then pcall(VisualUp.applyVolClouds, true) end
    if State.cinematicVignette then pcall(VisualUp.applyCinematicVignette, true) end
    if State.proClarity > 0.01 then pcall(VisualUp.applyClarity) end
    if pickWt ~= "" then pcall(VisualUp.applyWeather, pickWt) end
    if pickLut ~= "" then pcall(VisualUp.applyLookLut, pickLut) end
    if pickTime >= 20 or pickTime < 5 then
        State.warmLantern = true
        pcall(VisualUp.applyWarmLantern, true)
    end
    pcall(VisualUp.applyExposureGuard)
    if VisualUp.proSliders then for _, sl in pairs(VisualUp.proSliders) do pcall(sl.sync) end end
    if VisualUp.rsSliders then for _, sl in pairs(VisualUp.rsSliders) do pcall(sl.sync) end end
    VisualUp.updateProStatusBar()
    if refreshUI then pcall(refreshUI) end
end

VisualUp.lastRealBucket = ""
VisualUp.lastRealCheck = 0
function VisualUp.checkRealTimeCombo(force)
    if not State.autoRealTimeCombo then
        VisualUp.lastRealBucket = ""
        return
    end
    local now = os.clock()
    if (not force) and (now - (VisualUp.lastRealCheck or 0) < 30) then return end
    VisualUp.lastRealCheck = now
    local hr = 12
    pcall(function() hr = os.date("*t").hour or 12 end)
    local bucket, comboId
    if hr >= 5 and hr < 12 then
        bucket, comboId = "morning", "Anime"
    elseif hr >= 12 and hr < 16 then
        bucket, comboId = "noon", "PVP"
    elseif hr >= 16 and hr < 19 then
        bucket, comboId = "sunset", "Sunset"
    else
        bucket, comboId = "night", "Neon"
    end
    if force or bucket ~= VisualUp.lastRealBucket then
        VisualUp.lastRealBucket = bucket
        VisualUp.applyProCombo(comboId)
        State.autoRealTimeCombo = true
    end
end


-- Single-Pass Unified Post-Processing Compositor (replaces up to 11 stacked passes with 1 CC + 1 Bloom + 1 Atmosphere!)
VisualUp.dirty = true
VisualUp.lastCompose = 0

function VisualUp.destroyLegacyDupes()
    local dupes = {
        "KatoShader_MoodCC", "KatoShader_TodCC", "KatoShader_ProGradeCC",
        "KatoShader_LookLutCC", "KatoShader_ClarityCC",
        "KatoShader_MoodBloom", "KatoShader_ProBloom",
        "KatoShader_MoodAtm", "KatoShader_RimAtm", "KatoShader_AerialAtm", "KatoShader_ChipAtm",
    }
    for _, nm in ipairs(dupes) do
        local obj = Lighting:FindFirstChild(nm)
        if obj then pcall(function() obj:Destroy() end) end
    end
end


function VisualUp.composeLighting(force)
    if not State.enabled then return end
    local now = os.clock()
    if (not force) and (not VisualUp.dirty) and (now - (VisualUp.lastCompose or 0) < 0.85) then
        return
    end
    VisualUp.dirty = false
    VisualUp.lastCompose = now
    VisualUp.destroyLegacyDupes()

    local anyEnv = false
    local needCC = false
    local needBloom = false
    local needAtm = false

    local bright = 2.0
    local exp = 0.0
    local amb = Color3.fromRGB(85, 92, 108)
    local outAmb = Color3.fromRGB(128, 140, 162)
    local cTop = Color3.fromRGB(255, 240, 224)
    local cBot = Color3.fromRGB(58, 70, 96)

    if VisualUp.origEnv then
        bright = VisualUp.origEnv.Brightness
        exp = VisualUp.origEnv.ExposureCompensation
        amb = VisualUp.origEnv.Ambient
        outAmb = VisualUp.origEnv.OutdoorAmbient
        cTop = VisualUp.origEnv.ColorShift_Top
        cBot = VisualUp.origEnv.ColorShift_Bottom
    end

    local r, g, b = 1, 1, 1
    local con, sat, br = 0, 0, 0
    local blInt, blSize, blThr = 0, 20, 1.05
    local aDens, aOff, aHaze, aGlare = 0.22, 0.12, 1.1, 0.22
    local aCol, aDec = Color3.fromRGB(190, 210, 238), Color3.fromRGB(115, 130, 165)

    -- 1. Mood Pack base
    local m = (State.moodPack and State.moodPack ~= "") and VisualUp.moods[State.moodPack] or nil
    if m then
        anyEnv = true
        bright, exp = m.bright, m.exp
        amb, outAmb = m.amb, m.outAmb
        cTop, cBot = m.top, m.bot
        needCC = true
        r, g, b = m.ccTint.R, m.ccTint.G, m.ccTint.B
        con = con + m.ccContrast
        sat = sat + m.ccSat
        br = br + m.ccBright
        needBloom = true
        blInt, blSize, blThr = m.bloomInt, m.bloomSize, m.bloomThr
        needAtm = true
        aDens, aHaze, aCol, aDec = m.atmDens, m.atmHaze, m.atmCol, m.atmDec
    end

    -- 2. Dynamic Time of Day (smooth lerp blend — never fights MoodPack!)
    if State.dynamicTod then
        local s = VisualUp.sampleTod(Lighting.ClockTime or 12)
        anyEnv = true
        if m then
            outAmb = outAmb:Lerp(s.outA, 0.45)
            cTop = cTop:Lerp(s.top, 0.45)
            cBot = cBot:Lerp(s.bot, 0.45)
            r = r * 0.55 + s.tint.R * 0.45
            g = g * 0.55 + s.tint.G * 0.45
            b = b * 0.55 + s.tint.B * 0.45
            con = con + s.con * 0.35
            sat = sat + s.sat * 0.35
        else
            outAmb, cTop, cBot = s.outA, s.top, s.bot
            r, g, b = s.tint.R, s.tint.G, s.tint.B
            con = con + s.con
            sat = sat + s.sat
        end
        needCC = true
    end

    -- 3. Split Toning (harmonic blend — never flickers against DynamicTod!)
    if State.splitTone and State.splitTone ~= "" then
        local tones = {
            WarmCool   = { top = Color3.fromRGB(255, 214, 162), bot = Color3.fromRGB(48, 86, 138),  amb = Color3.fromRGB(64, 82, 112), outA = Color3.fromRGB(168, 148, 134) },
            GoldViolet = { top = Color3.fromRGB(255, 208, 116), bot = Color3.fromRGB(92, 52, 132),  amb = Color3.fromRGB(78, 56, 102), outA = Color3.fromRGB(186, 142, 148) },
            MintSlate  = { top = Color3.fromRGB(158, 245, 218), bot = Color3.fromRGB(42, 56, 76),   amb = Color3.fromRGB(58, 74, 88),  outA = Color3.fromRGB(118, 152, 158) },
        }
        local t = tones[State.splitTone]
        if t then
            anyEnv = true
            cTop = cTop:Lerp(t.top, 0.55)
            cBot = cBot:Lerp(t.bot, 0.55)
            amb = amb:Lerp(t.amb, 0.55)
            outAmb = outAmb:Lerp(t.outA, 0.55)
        end
    end

    -- 4. Sky Color Chip
    if VisualUp.skyChip and VisualUp.skyChip ~= "" then
        local cmap = {
            Gold   = { top = Color3.fromRGB(255, 198, 122), atm = Color3.fromRGB(255, 206, 152) },
            Ice    = { top = Color3.fromRGB(168, 224, 255), atm = Color3.fromRGB(184, 228, 255) },
            Neon   = { top = Color3.fromRGB(198, 132, 255), atm = Color3.fromRGB(162, 118, 245) },
            Pastel = { top = Color3.fromRGB(255, 192, 218), atm = Color3.fromRGB(255, 214, 232) },
        }
        local cc = cmap[VisualUp.skyChip]
        if cc then
            anyEnv = true
            needAtm = true
            cTop = cTop:Lerp(cc.top, 0.65)
            aCol = aCol:Lerp(cc.atm, 0.70)
        end
    end

    -- 5. Pro Grade manual sliders
    if State.proGradeOn then
        anyEnv = true
        needCC = true
        bright = State.proBright or bright
        exp = State.proExp or exp
        con = con + (State.proContrast or 0) * 0.85
        sat = sat + (State.proSat or 0) * 0.85
        if (State.proBloom or 0) > 0.01 then
            needBloom = true
            blInt = State.proBloom
            blSize = 22
            blThr = 1.02
        end
    end

    -- 6. Look LUT
    if State.lookLut and State.lookLut ~= "" then
        local lutMap = {
            TealOrange = { t = Color3.fromRGB(255, 232, 206), c = 0.14, s = 0.12, br = -0.01 },
            Sepia      = { t = Color3.fromRGB(246, 218, 178), c = 0.08, s = -0.38, br = -0.01 },
            ColdSteel  = { t = Color3.fromRGB(208, 226, 250), c = 0.16, s = -0.26, br = -0.02 },
        }
        local lt = lutMap[State.lookLut]
        if lt then
            needCC = true
            r = r * 0.5 + lt.t.R * 0.5
            g = g * 0.5 + lt.t.G * 0.5
            b = b * 0.5 + lt.t.B * 0.5
            con = con + lt.c
            sat = sat + lt.s
            br = br + lt.br
        end
    end

    -- 7. Clarity micro-contrast
    local cl = math.clamp(State.proClarity or 0, 0, 1)
    if cl > 0.01 then
        needCC = true
        con = con + cl * 0.24
        sat = sat + cl * 0.08
        br = br - cl * 0.02
    end

    -- 8. Atmosphere (AerialMist + RimDof combined in 1 instance)
    if State.aerialMist or State.rimDof then
        needAtm = true
        if State.aerialMist then
            local ct = (Lighting.ClockTime or 12) % 24
            local isGold = (ct >= 5.0 and ct < 8.5) or (ct >= 16.0 and ct < 19.5)
            local isNight = (ct < 5.0 or ct >= 20.0)
            aDens = math.clamp(aDens + 0.04, 0.14, 0.42)
            aOff = isGold and 0.20 or 0.12
            aHaze = isGold and 1.9 or (isNight and 1.5 or 1.05)
            aGlare = isGold and 0.28 or 0.20
        end
        if State.rimDof then
            aGlare = math.min(aGlare + 0.05, 0.28)
        end
    end

    -- Apply safe Lightning flash boost (additive, never corrupts base brightness!)
    local flashB = VisualUp.stormBoostB or 0
    local flashE = VisualUp.stormBoostE or 0

    -- Apply single clamped Lighting pass
    if anyEnv or flashB > 0 then
        VisualUp.saveOrigEnv()
        local _vt = CONFIG.VISUAL_TUNING
        local _isPvp = (State.mode == "Combat")
        local capB = _isPvp and (_vt and _vt.COMBAT_BRIGHT_CAP or 1.75) or (State.exposureGuard and (_vt and _vt.BRIGHTNESS_CAP_GUARD or 1.95) or 2.55)
        local capE = _isPvp and (_vt and _vt.COMBAT_EXP_CAP or -0.06) or (State.exposureGuard and (_vt and _vt.EXPOSURE_CAP_GUARD or 0.02) or 0.20)
        pcall(function()
            Lighting.Brightness = math.clamp(bright, 0.5, capB) + flashB
            Lighting.ExposureCompensation = math.clamp(exp, -0.8, capE) + flashE
            Lighting.Ambient = amb
            Lighting.OutdoorAmbient = outAmb
            Lighting.ColorShift_Top = cTop
            Lighting.ColorShift_Bottom = cBot
        end)
    end

    -- Apply ONE safe Master ColorCorrectionEffect (do not override legacy filters like fxGoldenHour if no Mood/Grade/LUT)
    if needCC and (not State.fxGoldenHour or m or State.proGradeOn or (State.lookLut and State.lookLut ~= "")) then
        pcall(function()
            local cc = VisualUp.ensureObj("KatoShader_MasterCC", "ColorCorrectionEffect")
            cc.Enabled = true
            cc.TintColor = Color3.new(math.clamp(r, 0.68, 1), math.clamp(g, 0.68, 1), math.clamp(b, 0.68, 1))
            cc.Contrast = math.clamp(con, -0.40, 0.40)
            cc.Saturation = math.clamp(sat, -0.85, 0.48)
            cc.Brightness = math.clamp(br, -0.16, 0.10)
        end)
    else
        VisualUp.destroyObj("KatoShader_MasterCC")
    end

    -- Apply ONE safe Master BloomEffect
    if needBloom then
        pcall(function()
            local bl = VisualUp.ensureObj("KatoShader_MasterBloom", "BloomEffect")
            bl.Enabled = (blInt > 0.01)
            local _vt = CONFIG.VISUAL_TUNING
            bl.Intensity = math.clamp(blInt, 0, State.exposureGuard and (_vt and _vt.BLOOM_INT_CAP or 0.34) or 0.42)
            bl.Size = math.clamp(blSize, 10, 24)
            bl.Threshold = math.clamp(blThr, _vt and _vt.BLOOM_THR_FLOOR or 1.35, 2.4)
        end)
    else
        VisualUp.destroyObj("KatoShader_MasterBloom")
    end

    -- Apply ONE safe Master Atmosphere
    if needAtm then
        pcall(function()
            local atm = VisualUp.ensureObj("KatoShader_MasterAtm", "Atmosphere")
            atm.Density = math.clamp(aDens, 0.06, 0.42)
            atm.Offset = math.clamp(aOff, 0, 0.32)
            local _vt = CONFIG.VISUAL_TUNING
            atm.Haze = math.clamp(aHaze, 0.08, _vt and _vt.MASTER_ATM_HAZE_CAP or 1.45)
            atm.Glare = math.clamp(aGlare, 0, 0.28)
            atm.Color = aCol
            atm.Decay = aDec
        end)
    else
        VisualUp.destroyObj("KatoShader_MasterAtm")
    end
end

function VisualUp.step()
    if not State.enabled then return end
    local now = os.clock()
    if State.autoRealTimeCombo then VisualUp.checkRealTimeCombo(false) end
    if State.lockClockTime then VisualUp.applyProClock() end
    if State.proFovOn then
        local cam = workspace.CurrentCamera
        if cam and math.abs(cam.FieldOfView - State.proFov) > 0.5 then
            VisualUp.applyProFov()
        end
    end
    if State.volClouds and (now - (VisualUp.lastCloud or 0) >= 2.5) then
        VisualUp.lastCloud = now
        VisualUp.updateVolClouds()
    end
    if State.stormLightning then VisualUp.updateStormLightning() end
    if State.autumnLeaves and (now - (VisualUp.lastLeavesPos or 0) >= 0.08) then
        VisualUp.lastLeavesPos = now
        VisualUp.updateAutumnPos()
    end
    if State.warmLantern and (now - (VisualUp.lastLanternPos or 0) >= 0.08) then
        VisualUp.lastLanternPos = now
        VisualUp.updateLanternPos()
    end
    if State.weatherType ~= "" and (now - (VisualUp.lastWeatherPos or 0) >= 0.08) then
        VisualUp.lastWeatherPos = now
        VisualUp.updateWeatherPos()
    end
    if State.motionBlurOn then VisualUp.updateMotionBlur() end
    if (not State.freecamOn) and math.abs(State.camRoll or 0) > 0.2 then VisualUp.applyCamRoll() end
    if State.proGradeOn and (now - (VisualUp.lastGradeKeep or 0) >= 2.0) then
        VisualUp.lastGradeKeep = now
        VisualUp.dirty = true
    end
    if State.pbrPolish and (now - (VisualUp.lastPbrKeep or 0) >= 3.0) then
        VisualUp.lastPbrKeep = now
        VisualUp.applyPbrPolish(true)
    end
    if State.lookLut ~= "" and (now - (VisualUp.lastLutKeep or 0) >= 2.5) then
        VisualUp.lastLutKeep = now
        VisualUp.dirty = true
    end
    if State.splitTone ~= "" and (now - (VisualUp.lastSplitKeep or 0) >= 2.5) then
        VisualUp.lastSplitKeep = now
        VisualUp.applySplitTone(State.splitTone)
    end
    if State.cleanPlayers and (now - (VisualUp.lastCleanPlr or 0) >= 4.0) then
        VisualUp.lastCleanPlr = now
        VisualUp.applyCleanPlayers(true)
    end
    VisualUp.composeLighting(false)
    if not State.enabled then return end
    if State.dynamicTod and (now - VisualUp.lastTod >= 0.8) then
        VisualUp.lastTod = now
        VisualUp.applyDynamicTod()
    end
    if State.smartSunRays and (now - VisualUp.lastSun >= 1.0) then
        VisualUp.lastSun = now
        VisualUp.applySmartSunRays(true)
    end
    if State.aerialMist and (now - VisualUp.lastMist >= 1.5) then
        VisualUp.lastMist = now
        VisualUp.applyAerialMist(true)
    end
    if State.smartWater and (now - VisualUp.lastWater >= 1.8) then
        VisualUp.lastWater = now
        VisualUp.applySmartWater(true)
    end
    if State.exposureGuard and (now - VisualUp.lastGuard >= 0.8) then
        VisualUp.lastGuard = now
        VisualUp.applyExposureGuard()
    end
end

function VisualUp.cleanup()
    VisualUp.destroyObj("KatoShader_RimDof")
    VisualUp.destroyObj("KatoShader_RimAtm")
    VisualUp.destroyObj("KatoShader_TodCC")
    VisualUp.destroyObj("KatoShader_SunRays")
    VisualUp.destroyObj("KatoShader_AerialAtm")
    VisualUp.destroyObj("KatoShader_MoodCC")
    VisualUp.destroyObj("KatoShader_MoodBloom")
    VisualUp.destroyObj("KatoShader_MoodAtm")
    VisualUp.applyCinematicVignette(false)
    VisualUp.applyFilmGrain(false)
    VisualUp.applyLetterbox(false)
    VisualUp.applyWeather("")
    VisualUp.applyLookLut("")
    VisualUp.destroyObj("KatoShader_MotionBlur")
    VisualUp.destroyObj("KatoShader_ProGradeCC")
    VisualUp.destroyObj("KatoShader_ProBloom")
    if VisualUp.savedPlayerGuis or VisualUp.photoExitGui then pcall(VisualUp.exitPhotoMode) end
    VisualUp.activeDragFn = nil
    VisualUp.stormBoostB = 0
    VisualUp.stormBoostE = 0
    VisualUp.destroyObj("KatoShader_ClarityCC")
    VisualUp.destroyObj("KatoShader_ChipAtm")
    VisualUp.destroyObj("KatoShader_MasterCC")
    VisualUp.destroyObj("KatoShader_MasterBloom")
    VisualUp.destroyObj("KatoShader_MasterAtm")
    VisualUp.destroyLegacyDupes()
    VisualUp.applyVolClouds(false)
    VisualUp.applyAutumnLeaves(false)
    VisualUp.applyWarmLantern(false)
    VisualUp.applyChromatic(false)
    VisualUp.applyCleanPlayers(false)
    VisualUp.applyHideCoreGui(false)
    VisualUp.stopFreecam()
    VisualUp.applyPbrPolish(false)
    VisualUp.applySmartWater(false)
    VisualUp.restoreOrigEnv()
end

Fx.UI.cardCtrl = makeCard(scroll, 1, 286)
makeCardHeader(Fx.UI.cardCtrl, "ĐIỀU KHIỂN NHANH", C.onStroke)
Fx.UI.btnPower = makeActionButton(Fx.UI.cardCtrl, "", 10, 40, 192, 38, C.onSolid, actToggle, 13)
Fx.UI.btnMode  = makeActionButton(Fx.UI.cardCtrl, "", 212, 40, 192, 38, C.sel, actMode, 13)

-- Segmented track for Scenery 1/2/3
Fx.UI.sceneTrack = new("Frame", { Position = UDim2.fromOffset(10, 86), Size = UDim2.fromOffset(394, 34), BackgroundColor3 = C.row, BorderSizePixel = 0 }, Fx.UI.cardCtrl)
new("UICorner", { CornerRadius = UDim.new(0, 9) }, Fx.UI.sceneTrack)
new("UIStroke", { Color = Color3.fromRGB(36, 44, 62), Thickness = 1 }, Fx.UI.sceneTrack)
Fx.UI.sceneButtons = {}
for i = 1, 3 do
    Fx.UI.sceneButtons[i] = makeActionButton(Fx.UI.sceneTrack, "Cấp " .. i, 4 + (i - 1) * 130, 4, 126, 26, C.btn, function() actScenery(i) end, 12)
end
Fx.UI.btnLock = makeSwitchRow(Fx.UI.cardCtrl, "Khóa sáng (Combat)", 10, 86, 394, 34, actLock, 12)

Fx.UI.btnRescanSunset = makeActionButton(Fx.UI.cardCtrl, "Quét hoàng hôn", 10, 128, 192, 34, C.sel, actRescanSunset, 12)
Fx.UI.btnSaveGfx = makeActionButton(Fx.UI.cardCtrl, "Lưu đồ họa", 212, 128, 192, 34, C.save, saveGraphicsSettings, 12)

Fx.UI.btnReset = makeActionButton(Fx.UI.cardCtrl, "", 10, 170, 248, 32, C.reset, actReset, 12)
Fx.UI.btnHideCtrl = makeActionButton(Fx.UI.cardCtrl, "Ẩn bảng (" .. CONFIG.KEYS.Hide.Name .. ")", 266, 170, 138, 32, C.btn, actHide, 12)

-- Modern sliding switches for Auto Load & Safe Sky (completely decoupled from Save Graphics!)
Fx.UI.btnAutoLoad = makeSwitchRow(Fx.UI.cardCtrl, "Auto Load Server", 10, 210, 192, 32, actAutoLoad, 11)
Fx.UI.btnAutoLoadGame = makeSwitchRow(Fx.UI.cardCtrl, "Auto Load Game", 212, 210, 192, 32, Fx.UI.actAutoLoadGame, 11)
Fx.UI.btnSafeSky = makeSwitchRow(Fx.UI.cardCtrl, "Chế độ An Toàn • Chống nháy trời (Riêng biệt)", 10, 246, 394, 32, actSafeSky, 11)

Fx.UI.cardVisualUp = makeCard(scroll, 4, 304)
makeCardHeader(Fx.UI.cardVisualUp, "NÂNG CẤP ĐỒ HỌA PRO • 8 CHẾ ĐỘ & 5 MOOD", C.gold)
Fx.UI.btnDynTod = makeSwitchRow(Fx.UI.cardVisualUp, "Giờ động mượt (Lerp)", 10, 38, 192, 34, function()
    State.dynamicTod = not State.dynamicTod
    VisualUp.applyDynamicTod()
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnRimDof = makeSwitchRow(Fx.UI.cardVisualUp, "Khí quyển & DoF rõ", 212, 38, 192, 34, function()
    State.rimDof = not State.rimDof
    VisualUp.applyRimDof(State.rimDof)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnSmartWater = makeSwitchRow(Fx.UI.cardVisualUp, "Nước thông minh+", 10, 78, 192, 34, function()
    State.smartWater = not State.smartWater
    VisualUp.applySmartWater(State.smartWater)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnExpGuard = makeSwitchRow(Fx.UI.cardVisualUp, "Chống chói skill", 212, 78, 192, 34, function()
    State.exposureGuard = not State.exposureGuard
    if State.exposureGuard then VisualUp.applyExposureGuard() end
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnSunRays = makeSwitchRow(Fx.UI.cardVisualUp, "Tia nắng thể tích", 10, 118, 192, 34, function()
    State.smartSunRays = not State.smartSunRays
    VisualUp.applySmartSunRays(State.smartSunRays)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnPbrPolish = makeSwitchRow(Fx.UI.cardVisualUp, "Độ sâu bóng & PBR", 212, 118, 192, 34, function()
    State.pbrPolish = not State.pbrPolish
    VisualUp.applyPbrPolish(State.pbrPolish)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnAerialMist = makeSwitchRow(Fx.UI.cardVisualUp, "Sương chân trời", 10, 158, 192, 34, function()
    State.aerialMist = not State.aerialMist
    VisualUp.applyAerialMist(State.aerialMist)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnVignette = makeSwitchRow(Fx.UI.cardVisualUp, "Viền tối điện ảnh", 212, 158, 192, 34, function()
    State.cinematicVignette = not State.cinematicVignette
    VisualUp.applyCinematicVignette(State.cinematicVignette)
    if refreshUI then pcall(refreshUI) end
end, 11)
new("TextLabel", {
    Position = UDim2.fromOffset(12, 198),
    Size = UDim2.fromOffset(390, 18),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 11,
    TextColor3 = C.dim,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "MOOD PACKS NHANH (BẤM LẠI ĐỂ TẮT)",
}, Fx.UI.cardVisualUp)
for idx, mp in ipairs(VisualUp.moodOrder) do
    local id = mp.id
    local x, y, w
    if idx <= 3 then
        x = 10 + (idx - 1) * 134
        y = 220
        w = 126
    else
        x = 10 + (idx - 4) * 202
        y = 260
        w = 192
    end
    VisualUp.moodBtns[id] = makeActionButton(Fx.UI.cardVisualUp, mp.label, x, y, w, 34, C.btn, function()
        local nextId = (State.moodPack == id) and "" or id
        VisualUp.applyMoodPack(nextId)
        if refreshUI then pcall(refreshUI) end
    end, 12)
end

-- Pro Color Grading, Time & Camera Card (shown in Pro Studio & All tabs)
Fx.UI.cardProGrade = makeCard(scroll, 9, 346)
makeCardHeader(Fx.UI.cardProGrade, "BẢNG MÀU, GIỜ & CAMERA (PRO)", Color3.fromRGB(56, 189, 248))
Fx.UI.btnProGradeOn = makeSwitchRow(Fx.UI.cardProGrade, "Bật chỉnh màu tay", 10, 36, 192, 28, function()
    State.proGradeOn = not State.proGradeOn
    VisualUp.applyProGrade()
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnLockClock = makeSwitchRow(Fx.UI.cardProGrade, "Khóa giờ trong ngày", 212, 36, 192, 28, function()
    State.lockClockTime = not State.lockClockTime
    VisualUp.applyProClock()
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnProFovOn = makeSwitchRow(Fx.UI.cardProGrade, "Bật chỉnh góc nhìn FOV", 10, 68, 192, 28, function()
    State.proFovOn = not State.proFovOn
    VisualUp.applyProFov()
    if refreshUI then pcall(refreshUI) end
end, 11)
makeActionButton(Fx.UI.cardProGrade, "Đặt lại thông số", 212, 68, 192, 28, C.btnMuted, function()
    State.proClockTime = 14.0
    State.proFov = 70
    State.proBright = 2.0
    State.proExp = 0.0
    State.proContrast = 0.0
    State.proSat = 0.0
    State.proBloom = 0.35
    if VisualUp.proSliders then
        for _, sl in pairs(VisualUp.proSliders) do pcall(sl.sync) end
    end
    VisualUp.applyProGrade()
    VisualUp.applyProClock()
    VisualUp.applyProFov()
    if refreshUI then pcall(refreshUI) end
end, 11)
VisualUp.proSliders = {
    clock = VisualUp.makeSlider(Fx.UI.cardProGrade, "Giờ trong ngày (ClockTime)", 102, 0, 24, 0.25, "%.2fh", function() return State.proClockTime end, function(v)
        State.proClockTime = v
        pcall(function() Lighting.ClockTime = v end)
    end),
    fov = VisualUp.makeSlider(Fx.UI.cardProGrade, "Góc nhìn (FOV)", 136, 50, 100, 1, "%.0f°", function() return State.proFov end, function(v)
        State.proFov = v
        if State.proFovOn then VisualUp.applyProFov() end
    end),
    bright = VisualUp.makeSlider(Fx.UI.cardProGrade, "Độ sáng (Brightness)", 170, 0.5, 4.0, 0.1, "%.1f", function() return State.proBright end, function(v)
        State.proBright = v
        if State.proGradeOn then VisualUp.applyProGrade() end
    end),
    exp = VisualUp.makeSlider(Fx.UI.cardProGrade, "Phơi sáng (Exposure)", 204, -1.0, 1.0, 0.05, "%.2f", function() return State.proExp end, function(v)
        State.proExp = v
        if State.proGradeOn then VisualUp.applyProGrade() end
    end),
    con = VisualUp.makeSlider(Fx.UI.cardProGrade, "Tương phản (Contrast)", 238, -0.5, 0.8, 0.05, "%.2f", function() return State.proContrast end, function(v)
        State.proContrast = v
        if State.proGradeOn then VisualUp.applyProGrade() end
    end),
    sat = VisualUp.makeSlider(Fx.UI.cardProGrade, "Bão hòa màu (Saturation)", 272, -0.8, 0.8, 0.05, "%.2f", function() return State.proSat end, function(v)
        State.proSat = v
        if State.proGradeOn then VisualUp.applyProGrade() end
    end),
    bloom = VisualUp.makeSlider(Fx.UI.cardProGrade, "Độ tỏa sáng (Bloom)", 306, 0, 1.2, 0.05, "%.2f", function() return State.proBloom end, function(v)
        State.proBloom = v
        if State.proGradeOn then VisualUp.applyProGrade() end
    end),
}

-- Sky, Weather, LUT & Cinema Card (shown in Pro Studio & All tabs)
Fx.UI.cardSkyWeather = makeCard(scroll, 10, 296)
makeCardHeader(Fx.UI.cardSkyWeather, "BẦU TRỜI, THỜI TIẾT & ĐIỆN ẢNH", Color3.fromRGB(251, 191, 36))
new("TextLabel", { Position = UDim2.fromOffset(12, 36), Size = UDim2.fromOffset(390, 16), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "CHUYỂN NHANH BẦU TRỜI" }, Fx.UI.cardSkyWeather)
VisualUp.skyBtns = {}
for idx, sk in ipairs({
    { id = "Dawn",   label = "Bình minh", ct = 6.2 },
    { id = "Noon",   label = "Trưa",      ct = 13.0 },
    { id = "Sunset", label = "Hoàng hôn", ct = 17.6 },
    { id = "Night",  label = "Đêm sao",   ct = 22.5 },
}) do
    VisualUp.skyBtns[sk.id] = makeActionButton(Fx.UI.cardSkyWeather, sk.label, 10 + (idx - 1) * 100, 56, 94, 30, C.btn, function()
        State.proClockTime = sk.ct
        pcall(function() Lighting.ClockTime = sk.ct end)
        if VisualUp.proSliders and VisualUp.proSliders.clock then pcall(VisualUp.proSliders.clock.sync) end
        if State.dynamicTod then pcall(VisualUp.applyDynamicTod) end
        if State.smartSunRays then pcall(VisualUp.applySmartSunRays, true) end
        if State.aerialMist then pcall(VisualUp.applyAerialMist, true) end
    end, 11)
end
new("TextLabel", { Position = UDim2.fromOffset(12, 92), Size = UDim2.fromOffset(390, 16), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "THỜI TIẾT HẠT NHẸ (BẤM LẠI ĐỂ TẮT)" }, Fx.UI.cardSkyWeather)
VisualUp.weatherBtns = {}
for idx, wt in ipairs({
    { id = "Rain",    label = "Mưa nhẹ" },
    { id = "Snow",    label = "Tuyết rơi" },
    { id = "Sakura",  label = "Anh đào" },
    { id = "Firefly", label = "Đom đóm" },
}) do
    local wid = wt.id
    VisualUp.weatherBtns[wid] = makeActionButton(Fx.UI.cardSkyWeather, wt.label, 10 + (idx - 1) * 100, 112, 94, 30, C.btn, function()
        VisualUp.applyWeather((State.weatherType == wid) and "" or wid)
        if refreshUI then pcall(refreshUI) end
    end, 11)
end
new("TextLabel", { Position = UDim2.fromOffset(12, 148), Size = UDim2.fromOffset(390, 16), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "BỘ LỌC MÀU ĐIỆN ẢNH (LOOK LUT)" }, Fx.UI.cardSkyWeather)
VisualUp.lutBtns = {}
for idx, lt in ipairs({
    { id = "TealOrange", label = "Teal & Org" },
    { id = "Sepia",      label = "Sepia" },
    { id = "ColdSteel",  label = "Cold Steel" },
    { id = "",           label = "Tắt LUT" },
}) do
    local lid = lt.id
    VisualUp.lutBtns[lid] = makeActionButton(Fx.UI.cardSkyWeather, lt.label, 10 + (idx - 1) * 100, 168, 94, 30, C.btn, function()
        VisualUp.applyLookLut(lid)
    VisualUp.dirty = true; pcall(VisualUp.composeLighting, true)
        if refreshUI then pcall(refreshUI) end
    end, 10)
end
new("TextLabel", { Position = UDim2.fromOffset(12, 204), Size = UDim2.fromOffset(390, 16), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "KHUNG PHIM & CHỤP ẢNH" }, Fx.UI.cardSkyWeather)
Fx.UI.btnLetterbox = makeSwitchRow(Fx.UI.cardSkyWeather, "Letterbox 21:9", 10, 224, 192, 30, function()
    State.letterboxOn = not State.letterboxOn
    VisualUp.applyLetterbox(State.letterboxOn)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnFilmGrain = makeSwitchRow(Fx.UI.cardSkyWeather, "Film Grain nhẹ", 212, 224, 192, 30, function()
    State.filmGrain = not State.filmGrain
    VisualUp.applyFilmGrain(State.filmGrain)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnMotionBlur = makeSwitchRow(Fx.UI.cardSkyWeather, "Motion Blur mượt", 10, 258, 192, 30, function()
    State.motionBlurOn = not State.motionBlurOn
    VisualUp.updateMotionBlur()
    if refreshUI then pcall(refreshUI) end
end, 11)
makeActionButton(Fx.UI.cardSkyWeather, "Chụp ảnh (Ẩn UI)", 212, 258, 192, 30, C.sel, function()
    VisualUp.enterPhotoMode()
end, 11)


-- Sub-tab pill bar inside Pro Studio (Order 2 — 5 clean pills + live status & panic reset)
Fx.UI.cardProSubBar = makeCard(scroll, 2, 108)
Fx.UI.proSubTab = "Combo"
Fx.UI.proSubBtns = {}
function Fx.UI.applyProSubTab(sub)
    Fx.UI.proSubTab = sub
    local isPro = (Fx.UI.activeMainTab == "Pro")
    local isAll = (Fx.UI.activeMainTab == "All")
    Fx.UI.cardProSubBar.Visible = isPro
    if Fx.UI.cardProCombo then Fx.UI.cardProCombo.Visible = (isAll or (isPro and sub == "Combo")) end
    if Fx.UI.cardVisualUp then Fx.UI.cardVisualUp.Visible = (isAll or (isPro and sub == "Up")) end
    if Fx.UI.cardProGrade then Fx.UI.cardProGrade.Visible = (isAll or (isPro and sub == "Grade")) end
    if Fx.UI.cardSkyWeather then Fx.UI.cardSkyWeather.Visible = (isAll or (isPro and sub == "Sky")) end
    if Fx.UI.cardReShade then Fx.UI.cardReShade.Visible = (isAll or (isPro and sub == "ReShade")) end
    for id, b in pairs(Fx.UI.proSubBtns) do
        local on = (id == sub)
        b.BackgroundColor3 = on and C.sel or C.btn
        b.TextColor3 = on and C.text or C.sub
    end
    if VisualUp.updateProStatusBar then pcall(VisualUp.updateProStatusBar) end
end
for idx, sd in ipairs({
    { id = "Combo",   label = "Combo" },
    { id = "Up",      label = "Pro 8" },
    { id = "Grade",   label = "Màu/Cam" },
    { id = "Sky",     label = "Trời/Mưa" },
    { id = "ReShade", label = "ReShade+" },
}) do
    local sid = sd.id
    Fx.UI.proSubBtns[sid] = makeActionButton(Fx.UI.cardProSubBar, sd.label, 10 + (idx - 1) * 80, 6, 74, 28, C.btn, function()
        Fx.UI.applyProSubTab(sid)
    end, 10)
end
Fx.UI.lblProStatus = new("TextLabel", {
    Position = UDim2.fromOffset(12, 42),
    Size = UDim2.fromOffset(274, 24),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 11,
    TextColor3 = C.sub,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Đang bật: 0 hiệu ứng",
}, Fx.UI.cardProSubBar)
makeActionButton(Fx.UI.cardProSubBar, "Tắt hết Pro", 292, 40, 112, 26, C.reset, function()
    VisualUp.resetAllPro()
end, 10)
Fx.UI.proSearchBox = new("TextBox", {
    Position = UDim2.fromOffset(10, 72),
    Size = UDim2.fromOffset(312, 28),
    BackgroundColor3 = C.row,
    BorderSizePixel = 0,
    ClearTextOnFocus = false,
    Font = FONT_REG,
    TextSize = 11,
    TextColor3 = C.text,
    PlaceholderText = "Tìm nhanh (mưa, fov, tím, mây...)",
    PlaceholderColor3 = C.dim,
    Text = "",
}, Fx.UI.cardProSubBar)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, Fx.UI.proSearchBox)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, Fx.UI.proSearchBox)
Fx.UI.proSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    if VisualUp.runSearch then VisualUp.runSearch(Fx.UI.proSearchBox.Text) end
end)
makeActionButton(Fx.UI.cardProSubBar, "Xóa", 328, 72, 76, 28, C.btnMuted, function()
    Fx.UI.proSearchBox.Text = ""
    VisualUp.updateProStatusBar()
end, 10)

-- One-Click Combo + Before/After + Per-Game Preset Card (Order 2.5 -> 3, cardVisualUp moves to 4)
Fx.UI.cardProCombo = makeCard(scroll, 3, 294)
makeCardHeader(Fx.UI.cardProCombo, "COMBO 1 CHẠM • LƯU THEO GAME", C.gold)
new("TextLabel", {
    Position = UDim2.fromOffset(12, 32),
    Size = UDim2.fromOffset(390, 32),
    BackgroundTransparency = 1,
    Font = FONT_REG,
    TextSize = 10,
    TextWrapped = true,
    TextYAlignment = Enum.TextYAlignment.Top,
    TextColor3 = C.dim,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "Chọn 1 Combo để lên màu ngay • Chỉnh thêm ở Màu/Cam • Bấm So sánh: Gốc để kiểm tra hoặc Tắt hết Pro để về gốc.",
}, Fx.UI.cardProCombo)
for idx, cb in ipairs({
    { id = "PVP",    label = "PVP Rõ Nét",        col = Color3.fromRGB(48, 112, 168) },
    { id = "Sunset", label = "Hoàng Hôn Điện Ảnh", col = Color3.fromRGB(168, 92, 48) },
    { id = "Anime",  label = "Anime Tươi",        col = Color3.fromRGB(64, 128, 178) },
    { id = "Neon",   label = "Đêm Neon",          col = Color3.fromRGB(108, 62, 172) },
    { id = "TikTok", label = "Quay TikTok 21:9",  col = Color3.fromRGB(148, 58, 108) },
    { id = "AFK",    label = "AFK Nhẹ Máy",       col = Color3.fromRGB(52, 128, 96) },
}) do
    local colIdx = (idx - 1) % 2
    local rowIdx = math.floor((idx - 1) / 2)
    local cid = cb.id
    makeActionButton(Fx.UI.cardProCombo, cb.label, 10 + colIdx * 202, 66 + rowIdx * 38, 192, 32, cb.col, function()
        VisualUp.applyProCombo(cid)
    end, 11)
end
Fx.UI.btnProCompare = makeActionButton(Fx.UI.cardProCombo, "So sánh: Gốc", 10, 184, 394, 28, C.btnMuted, function()
    VisualUp.toggleBeforeAfter()
end, 11)
makeActionButton(Fx.UI.cardProCombo, "Lưu riêng game này", 10, 216, 192, 26, C.save, function()
    VisualUp.savePerGamePro()
end, 11)
makeActionButton(Fx.UI.cardProCombo, "Nạp riêng game này", 212, 216, 192, 26, C.sel, function()
    VisualUp.loadPerGamePro()
end, 11)
makeActionButton(Fx.UI.cardProCombo, "Ngẫu nhiên đẹp", 10, 248, 192, 30, Color3.fromRGB(132, 68, 168), function()
    VisualUp.applyRandomLook()
end, 11)
Fx.UI.btnAutoRealTime = makeSwitchRow(Fx.UI.cardProCombo, "Tự đổi theo giờ thực", 212, 248, 192, 30, function()
    State.autoRealTimeCombo = not State.autoRealTimeCombo
    if State.autoRealTimeCombo then VisualUp.checkRealTimeCombo(true) end
    if refreshUI then pcall(refreshUI) end
end, 10)

-- ReShade, Living Environment & Filmmaking Studio Card
Fx.UI.cardReShade = makeCard(scroll, 11, 354)
makeCardHeader(Fx.UI.cardReShade, "RESHADE, MÔI TRƯỜNG & QUAY PHIM", Color3.fromRGB(244, 114, 182))
new("TextLabel", { Position = UDim2.fromOffset(12, 34), Size = UDim2.fromOffset(390, 15), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "MÔI TRƯỜNG SỐNG ĐỘNG" }, Fx.UI.cardReShade)
Fx.UI.btnVolClouds = makeSwitchRow(Fx.UI.cardReShade, "Mây khối chuyển động", 10, 52, 192, 28, function()
    State.volClouds = not State.volClouds
    VisualUp.applyVolClouds(State.volClouds)
    if refreshUI then pcall(refreshUI) end
end, 10)
Fx.UI.btnStormLightning = makeSwitchRow(Fx.UI.cardReShade, "Bão sấm chớp", 212, 52, 192, 28, function()
    State.stormLightning = not State.stormLightning
    if refreshUI then pcall(refreshUI) end
end, 10)
Fx.UI.btnAutumnLeaves = makeSwitchRow(Fx.UI.cardReShade, "Lá rơi mùa thu", 10, 84, 192, 28, function()
    State.autumnLeaves = not State.autumnLeaves
    VisualUp.applyAutumnLeaves(State.autumnLeaves)
    if refreshUI then pcall(refreshUI) end
end, 10)
Fx.UI.btnWarmLantern = makeSwitchRow(Fx.UI.cardReShade, "Đèn ấm quanh NV", 212, 84, 192, 28, function()
    State.warmLantern = not State.warmLantern
    VisualUp.applyWarmLantern(State.warmLantern)
    if refreshUI then pcall(refreshUI) end
end, 10)

new("TextLabel", { Position = UDim2.fromOffset(12, 116), Size = UDim2.fromOffset(390, 15), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "HẬU KỲ RESHADE • TÁCH MÀU & ÁNH TRỜI" }, Fx.UI.cardReShade)
VisualUp.splitBtns = {}
for idx, st in ipairs({
    { id = "WarmCool",   label = "Ấm/Lạnh" },
    { id = "GoldViolet", label = "Vàng/Tím" },
    { id = "MintSlate",  label = "Mint/Xám" },
    { id = "",           label = "Gốc" },
}) do
    local tid = st.id
    VisualUp.splitBtns[tid] = makeActionButton(Fx.UI.cardReShade, st.label, 10 + (idx - 1) * 100, 134, 94, 26, C.btn, function()
        VisualUp.applySplitTone(tid)
        if refreshUI then pcall(refreshUI) end
    end, 10)
end
for idx, ch in ipairs({
    { id = "Gold",   label = "Vàng",  col = Color3.fromRGB(168, 122, 54) },
    { id = "Ice",    label = "Băng",  col = Color3.fromRGB(58, 128, 182) },
    { id = "Neon",   label = "Tím",   col = Color3.fromRGB(122, 74, 188) },
    { id = "Pastel", label = "Hồng",  col = Color3.fromRGB(182, 108, 146) },
    { id = "Reset",  label = "Trả gốc", col = C.btnMuted },
}) do
    local cid = ch.id
    makeActionButton(Fx.UI.cardReShade, ch.label, 10 + (idx - 1) * 80, 164, 74, 24, ch.col, function()
        VisualUp.applySkyColorChip(cid)
    end, 10)
end
Fx.UI.btnChromatic = makeSwitchRow(Fx.UI.cardReShade, "Tách sắc Chromatic", 10, 192, 192, 26, function()
    State.chromaticOn = not State.chromaticOn
    VisualUp.applyChromatic(State.chromaticOn)
    if refreshUI then pcall(refreshUI) end
end, 10)
Fx.UI.btnFreecam = makeSwitchRow(Fx.UI.cardReShade, "Freecam tự do", 212, 192, 192, 26, function()
    VisualUp.toggleFreecam()
end, 10)
VisualUp.rsSliders = {
    clarity = VisualUp.makeSlider(Fx.UI.cardReShade, "Độ nét Clarity (ReShade)", 224, 0, 1.0, 0.05, "%.2f", function() return State.proClarity end, function(v)
        State.proClarity = v
        VisualUp.applyClarity()
    end),
    roll = VisualUp.makeSlider(Fx.UI.cardReShade, "Nghiêng góc máy (Camera Roll)", 258, -25, 25, 1, "%.0f°", function() return State.camRoll end, function(v)
        State.camRoll = v
        VisualUp.applyCamRoll()
    end),
}
new("TextLabel", { Position = UDim2.fromOffset(12, 294), Size = UDim2.fromOffset(390, 15), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "QUAY PHIM SẠCH (TẮT GIAO DIỆN GAME)" }, Fx.UI.cardReShade)
Fx.UI.btnCleanPlayers = makeSwitchRow(Fx.UI.cardReShade, "Ẩn tên/máu NV", 10, 312, 192, 30, function()
    State.cleanPlayers = not State.cleanPlayers
    VisualUp.applyCleanPlayers(State.cleanPlayers)
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.btnHideCoreGui = makeSwitchRow(Fx.UI.cardReShade, "Ẩn Chat & BXH", 212, 312, 192, 30, function()
    State.hideCoreGui = not State.hideCoreGui
    VisualUp.applyHideCoreGui(State.hideCoreGui)
    if refreshUI then pcall(refreshUI) end
end, 10)




Fx.UI.combatStepDefs = {
    { field = "bright", name = "Độ sáng Combat", step = 0.05, lo = -2, hi = 2, dec = 2, fmt = "%+.2f" },
    { field = "contrast", name = "Tương phản", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "vibrance", name = "Rực rỡ", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "sharpness", name = "Độ sắc chiêu ★", step = 0.05, lo = 0.5, hi = 1.8, dec = 2, fmt = "%.2f" },
    { field = "nightBoost", name = "Bù sáng đêm ★", step = 0.05, lo = -0.3, hi = 0.5, dec = 2, fmt = "%+.2f" },
    { field = "bloomCap", name = "Trần Bloom ★", step = 0.02, lo = 0.05, hi = 0.6, dec = 2, fmt = "%.2f" },
    { field = "skillLight", name = "Độ sáng chiêu", step = 0.1, lo = 0, hi = 3, dec = 2, fmt = "%.2f" },
    { field = "skillDetail", name = "Chi tiết chiêu", step = 0.1, lo = 0.25, hi = 3, dec = 2, fmt = "%.2f" },
    { field = "skillRadius", name = "Bán kính chiêu", step = 5, lo = 10, hi = 250, dec = 0, fmt = "%.0f" },
    { field = "lightCap", name = "Giới hạn chói", step = 0.05, lo = 0.05, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "lampCap", name = "Giới hạn đèn", step = 0.1, lo = 0.2, hi = 10, dec = 2, fmt = "%.2f" },
    { field = "shadowSoft", name = "Độ mềm bóng", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "atmDensity", name = "Sương mù", step = 0.05, lo = 0, hi = 2, dec = 2, fmt = "%.2f" },
}

Fx.UI.sceneryStepDefs = {
    { field = "bright", name = "Độ sáng 4K", step = 0.05, lo = -2, hi = 2, dec = 2, fmt = "%+.2f" },
    { field = "contrast", name = "Tương phản 4K", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "vibrance", name = "Rực rỡ 4K", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "sunRays", name = "Tia nắng ★", step = 0.1, lo = 0, hi = 2.5, dec = 2, fmt = "%.2f" },
    { field = "waterReflect", name = "Phản chiếu nước ★", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "cloudCover", name = "Mật độ mây ★", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "fogHaze", name = "Độ mờ khí quyển ★", step = 0.1, lo = 0, hi = 2.5, dec = 2, fmt = "%.2f" },
    { field = "starBoost", name = "Mật độ sao đêm ★", step = 0.2, lo = 0.2, hi = 2.5, dec = 2, fmt = "%.2f" },
    { field = "atmDensity", name = "Sương mù 4K", step = 0.05, lo = 0, hi = 2, dec = 2, fmt = "%.2f" },
    { field = "shadowSoft", name = "Độ mềm bóng", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "envReflect", name = "Phản chiếu 4K", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "dofFar", name = "Khử răng cưa", step = 0.02, lo = 0, hi = 0.5, dec = 2, fmt = "%.2f" },
}

do
    local cardDlss5 = makeCard(scroll, 5, 444)
    Fx.cardDlss5Ref = cardDlss5
    makeCardHeader(cardDlss5, "CÂN MÀU & ÁNH SÁNG TỰ ĐỘNG", Color3.fromRGB(96, 165, 250))

    Fx.btnDlss5 = makeSwitchRow(cardDlss5, "Bật làm đẹp tự động", 10, 40, 192, 34, Fx.actDlss5, 12)
    Fx.btnDlss5Preset = makeActionButton(cardDlss5, "", 212, 40, 192, 34, C.sel, Fx.actDlss5Preset, 12)

    Fx.btnDlss5Mat = makeSwitchRow(cardDlss5, "Làm mịn chất liệu", 10, 80, 192, 32, Fx.actDlss5Material, 11)
    Fx.btnDlss5Light = makeSwitchRow(cardDlss5, "Ánh sáng tự nhiên", 212, 80, 192, 32, Fx.actDlss5Lighting, 11)

    -- Clean pill row for DLSS5 Strength
    local strRow = new("Frame", { Position = UDim2.fromOffset(10, 118), Size = UDim2.fromOffset(394, 34), BackgroundColor3 = C.row, BorderSizePixel = 0 }, cardDlss5)
    new("UICorner", { CornerRadius = UDim.new(0, 9) }, strRow)
    new("UIStroke", { Color = Color3.fromRGB(36, 44, 62), Thickness = 1 }, strRow)
    new("TextLabel", { Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(170, 34), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 12, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Cường độ DLSS 5" }, strRow)
    makeActionButton(strRow, "−", 204, 4, 38, 26, C.btn, function()
        Fx.setDlss5Strength((State.dlss5Strength or 0.75) - 0.05)
    end, 16)
    local box = new("TextBox", { Position = UDim2.fromOffset(248, 4), Size = UDim2.fromOffset(92, 26), BackgroundColor3 = C.input, BorderSizePixel = 0, Font = FONT_BOLD, TextSize = 12, TextColor3 = Color3.fromRGB(147, 197, 253), ClearTextOnFocus = false, Text = "0.75" }, strRow)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, box)
    new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.35 }, box)
    track(box.FocusLost:Connect(function()
        if not alive then return end
        Fx.setDlss5Strength(box.Text)
    end))
    Fx.dlss5Box = box
    makeActionButton(strRow, "+", 346, 4, 38, 26, C.btn, function()
        Fx.setDlss5Strength((State.dlss5Strength or 0.75) + 0.05)
    end, 16)

    Fx.btnDlss5FullRef = makeSwitchRow(cardDlss5, "Phản chiếu nước/kính", 10, 158, 192, 32, Fx.actDlss5FullReflect, 11)
    Fx.btnDlss5RT = makeSwitchRow(cardDlss5, "Phản xạ môi trường", 212, 158, 192, 32, Fx.actDlss5RayTrace, 11)

    Fx.btnAiParticles = makeSwitchRow(cardDlss5, "Hạt bụi nắng nhẹ", 10, 196, 192, 32, Fx.actAiParticles, 11)
    Fx.btnAiRim = makeSwitchRow(cardDlss5, "Viền sáng nhân vật", 212, 196, 192, 32, Fx.actAiRimLight, 11)

    Fx.btnDlss5PbrReal = makeSwitchRow(cardDlss5, "Khử bóng nhựa vật thể", 10, 234, 394, 32, Fx.actDlss5PbrReal, 11)
    Fx.btnDlss5AiAuto = makeSwitchRow(cardDlss5, "Tự chỉnh theo cảnh quanh", 10, 272, 394, 32, Fx.actDlss5AiAuto, 11)

    Fx.btnEcoReal = makeSwitchRow(cardDlss5, "Đẹp nhẹ (75 FPS)", 10, 310, 192, 32, Fx.actEcoReal, 11)
    Fx.btnEcoCombat = makeSwitchRow(cardDlss5, "Chiến đấu mượt (90)", 212, 310, 192, 32, Fx.actEcoCombat, 11)
    Fx.btnSightsee = makeSwitchRow(cardDlss5, "Ngắm cảnh mượt", 10, 348, 394, 32, Fx.actSightsee, 11)

    Fx.btnDlss5Compare = makeActionButton(cardDlss5, "Giữ để xem Gốc (So sánh Trước / Sau)", 10, 386, 394, 28, C.sel, function() end, 11)
    do
        local wasEnabledBeforeCmp = false
        track(Fx.btnDlss5Compare.MouseButton1Down:Connect(function()
            if not alive then return end
            wasEnabledBeforeCmp = State.enabled
            if wasEnabledBeforeCmp then
                Fx.comparingOrig = true
                setEnabled(false)
            end
        end))
        local function endCompare()
            if not alive or not Fx.comparingOrig then return end
            Fx.comparingOrig = false
            if wasEnabledBeforeCmp then setEnabled(true) end
        end
        track(Fx.btnDlss5Compare.MouseButton1Up:Connect(endCompare))
        track(Fx.btnDlss5Compare.MouseLeave:Connect(endCompare))
    end
    Fx.lblAiStatus = new("TextLabel", { Position = UDim2.fromOffset(12, 418), Size = UDim2.fromOffset(390, 20), BackgroundTransparency = 1, Font = FONT, TextSize = 11, TextColor3 = Color3.fromRGB(167, 243, 208), TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "AI: Sẵn sàng" }, cardDlss5)
end

Fx.UI = Fx.UI or {}
Fx.UI.cardAdjust = makeCard(scroll, 6, 520)
makeCardHeader(Fx.UI.cardAdjust, "TINH CHỈNH THÔNG SỐ  (★ = MỤC MỚI RIÊNG)", Color3.fromRGB(125, 211, 252))

-- Mode status bar right inside Tinh chỉnh: displays active mode + inline Scenery 1/2/3 or quick Combat switch!
Fx.UI.adjustModeBar = new("Frame", { Position = UDim2.fromOffset(10, 38), Size = UDim2.fromOffset(394, 34), BackgroundColor3 = C.row, BorderSizePixel = 0 }, Fx.UI.cardAdjust)
new("UICorner", { CornerRadius = UDim.new(0, 9) }, Fx.UI.adjustModeBar)
new("UIStroke", { Color = C.selStroke, Thickness = 1, Transparency = 0.55 }, Fx.UI.adjustModeBar)
Fx.UI.lblAdjustMode = new("TextLabel", { Position = UDim2.fromOffset(12, 0), Size = UDim2.fromOffset(170, 34), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 12, TextColor3 = C.selText, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Text = "Đang ở: Combat" }, Fx.UI.adjustModeBar)
Fx.UI.adjSceneBtns = {}
for i = 1, 3 do
    Fx.UI.adjSceneBtns[i] = makeActionButton(Fx.UI.adjustModeBar, "Cấp " .. i, 182 + (i - 1) * 44, 5, 40, 24, C.btnMuted, function() actScenery(i) end, 11)
end
Fx.UI.btnAdjSwitch = makeActionButton(Fx.UI.adjustModeBar, "Đổi chế độ", 316, 5, 72, 24, C.sel, actMode, 10)

for idx, def in ipairs(Fx.UI.combatStepDefs) do
    buildNumberRow(Fx.UI.cardAdjust, "Combat", def, 80 + (idx - 1) * 38)
end
for idx, def in ipairs(Fx.UI.sceneryStepDefs) do
    buildNumberRow(Fx.UI.cardAdjust, "Scenery", def, 80 + (idx - 1) * 38)
end

Fx.UI.cardFx = makeCard(scroll, 4, 700)

Fx.UI.cardAutoScan = makeCard(scroll, 3, 188)
do
    local s = Fx.UI.cardAutoScan:FindFirstChildOfClass("UIStroke")
    if s then s.Color = C.selStroke; s.Transparency = 0.55 end
end
makeCardHeader(Fx.UI.cardAutoScan, "AI QUÉT GAME • KHÔNG GIỚI HẠN", C.selStroke)
Fx.UI.lblAutoScanBadge = new("TextLabel", { Position = UDim2.fromOffset(264, 7), Size = UDim2.fromOffset(140, 19), BackgroundColor3 = C.sel, BorderSizePixel = 0, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.selText, TextTruncate = Enum.TextTruncate.AtEnd, Text = "Sẵn sàng" }, Fx.UI.cardAutoScan)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, Fx.UI.lblAutoScanBadge)
Fx.UI.autoScanSummaryBox = new("Frame", { Position = UDim2.fromOffset(10, 38), Size = UDim2.fromOffset(394, 52), BackgroundColor3 = C.input, BorderSizePixel = 0 }, Fx.UI.cardAutoScan)
new("UICorner", { CornerRadius = UDim.new(0, 9) }, Fx.UI.autoScanSummaryBox)
new("UIStroke", { Color = Color3.fromRGB(38, 48, 70), Thickness = 1 }, Fx.UI.autoScanSummaryBox)
Fx.UI.lblAutoScan = new("TextLabel", { Position = UDim2.fromOffset(10, 4), Size = UDim2.fromOffset(374, 44), BackgroundTransparency = 1, Font = FONT, TextSize = 11, LineHeight = 1.2, TextColor3 = C.sub, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, Text = AutoScan.summary }, Fx.UI.autoScanSummaryBox)
Fx.UI.toneTrack = new("Frame", { Position = UDim2.fromOffset(10, 98), Size = UDim2.fromOffset(394, 34), BackgroundColor3 = C.row, BorderSizePixel = 0 }, Fx.UI.cardAutoScan)
new("UICorner", { CornerRadius = UDim.new(0, 9) }, Fx.UI.toneTrack)
new("UIStroke", { Color = Color3.fromRGB(36, 44, 62), Thickness = 1 }, Fx.UI.toneTrack)
Fx.UI.autoScanToneBtns = {}
for i, lbl in ipairs(AutoScan.toneLabels) do
    local bx = 4 + (i - 1) * 78
    Fx.UI.autoScanToneBtns[i] = makeActionButton(Fx.UI.toneTrack, lbl, bx, 4, 74, 26, C.btn, function() actSelectAutoScanTone(i) end, 11)
end
Fx.UI = Fx.UI or {}
Fx.UI.autoScanDropOpen = false
Fx.UI.autoScanProfiles = {
    { key = "balanced_scenery", label = "Tự nhiên cân bằng (dùng chung mọi map)" },
    { key = "action_combat", label = "Hành động & Bắn súng (rõ mục tiêu, mượt)" },
    { key = "skill_anime", label = "Anime & Chiêu thức (sống động, không chói)" },
    { key = "horror_dark", label = "Kinh dị & Hầm tối (sáng rõ góc khuất)" },
    { key = "survival_wild", label = "Sinh tồn & Hoang dã (rừng, núi, mưa)" },
    { key = "ocean_water", label = "Biển xanh & Bến cảng (nước trong, trời quang)" },
    { key = "city_urban", label = "Đô thị & Đời sống (phố, trường, nông trại)" },
    { key = "neon_cyber", label = "Phố đêm & Neon (dịu chói đèn)" },
    { key = "indoor_cozy", label = "Trong nhà & Phòng ấm (rõ chi tiết)" },
    { key = "racing_speed", label = "Đua xe & Đường trường (mặt đường rõ)" },
    { key = "desert_heat", label = "Sa mạc & Dung nham (hạ chói nóng)" },
    { key = "snow_ice", label = "Tuyết trắng & Băng giá (dịu chói tuyết)" },
    { key = "pastel_bright", label = "Sáng tươi & Dễ thương (obby, anh đào)" },
    { key = "space_sci_fi", label = "Vũ trụ & Không gian (sao rõ, sắc nét)" },
}
Fx.UI.autoScanDropBtns = {}
Fx.UI.btnAutoScanRun = makeActionButton(Fx.UI.cardAutoScan, "Quét & Tự chỉnh Game", 10, 140, 214, 36, C.onSolid, actRunAutoScan, 13)
Fx.UI.btnAutoScanRevert = makeActionButton(Fx.UI.cardAutoScan, "Hoàn tác", 232, 140, 124, 36, C.off, actRevertAutoScan, 12)
Fx.UI.autoScanDropLastTap = 0
Fx.UI.btnAutoScanDrop = makeActionButton(Fx.UI.cardAutoScan, "▼", 364, 140, 40, 36, C.btnMuted, function()
    local now = os.clock()
    if now - (Fx.UI.autoScanDropLastTap or 0) < 0.14 then return end
    Fx.UI.autoScanDropLastTap = now
    Fx.UI.autoScanDropOpen = not Fx.UI.autoScanDropOpen
    pcall(refreshUI)
end, 12)
Fx.UI.autoScanDropFrame = new("Frame", { Position = UDim2.fromOffset(10, 184), Size = UDim2.fromOffset(394, #Fx.UI.autoScanProfiles * 26 + 8), BackgroundColor3 = C.input, BorderSizePixel = 0, Visible = false, ZIndex = 4 }, Fx.UI.cardAutoScan)
new("UICorner", { CornerRadius = UDim.new(0, 9) }, Fx.UI.autoScanDropFrame)
new("UIStroke", { Color = C.selStroke, Thickness = 1, Transparency = 0.45 }, Fx.UI.autoScanDropFrame)
for i, pDef in ipairs(Fx.UI.autoScanProfiles) do
    local b = makeActionButton(Fx.UI.autoScanDropFrame, pDef.label, 6, 4 + (i - 1) * 26, 382, 23, C.btn, function()
        local curKey = (AutoScan.applied and (AutoScan.activeKey or (AutoScan.lastMetrics and AutoScan.lastMetrics.aiKey))) or nil
        if curKey == pDef.key then
            -- Bấm lại cùng 1 chế độ: tắt (OFF) và hoàn tác về cài đặt ban đầu
            if AutoScan.backup then
                pcall(actRevertAutoScan)
            else
                AutoScan.applied = false
                AutoScan.activeKey = nil
                if AutoScan.lastMetrics then
                    AutoScan.lastMetrics.aiKey = nil
                    AutoScan.lastMetrics.forcedAiKey = nil
                end
                AutoScan.profileName = "Sẵn sàng"
                AutoScan.summary = "Đã tắt chế độ AI: " .. pDef.label
                if State.enabled then pcall(applyAll, true) end
                pcall(refreshUI)
            end
            return
        end
        local m = AutoScan.lastMetrics
        if not m then
            local okC, ct = pcall(function() return Lighting.ClockTime end)
            m = {
                clock = okC and ct or 12,
                postFx = 0, neon = 0, lights = 0, foliage = 0, water = 0, metalGlass = 0,
                guns = 0, skills = 0, action = 0, survival = 0, indoor = false,
                scanned = 0,
            }
            AutoScan.lastMetrics = m
        end
        m.forcedAiKey = pDef.key
        local needSnap = (AutoScan.backup == nil)
        pcall(applyAutoScanProfile, m, needSnap)
        pcall(refreshUI)
    end, 11)
    b.ZIndex = 5
    b.TextXAlignment = Enum.TextXAlignment.Left
    Fx.UI.autoScanDropBtns[i] = b
end

Fx.UI.tabApplyFn = nil
;(function()
    local activeTab = "Home"
    local tabDefs = {
        { id = "Home", label = "Tổng quan", accent = Color3.fromRGB(251, 191, 36) },
        { id = "Ctrl", label = "Shader & AI", accent = Color3.fromRGB(52, 211, 153) },
        { id = "Pro", label = "Pro Studio", accent = Color3.fromRGB(56, 189, 248) },
        { id = "DLSS5", label = "DLSS 5 AI", accent = Color3.fromRGB(96, 165, 250) },
        { id = "Adjust", label = "Màu & Sáng", accent = Color3.fromRGB(125, 211, 252) },
        { id = "Fx", label = "Bộ lọc FX", accent = Color3.fromRGB(167, 139, 250) },
        { id = "All", label = "Xem tất cả", accent = Color3.fromRGB(148, 163, 184) },
        { id = "Notes", label = "Ghi chú", accent = Color3.fromRGB(244, 114, 182) },
    }
    local tabBtns = {}
    local tabDots = {}
    local function applyTab(tabId)
        activeTab = tabId
        Fx.UI.activeMainTab = tabId
        if Fx.UI.cardStats then Fx.UI.cardStats.Visible = (tabId == "Home" or tabId == "All") end
        if Fx.UI.cardMouseUnlock then Fx.UI.cardMouseUnlock.Visible = (tabId == "Home" or tabId == "All") end
        if Fx.UI.cardRobloxGfx then Fx.UI.cardRobloxGfx.Visible = (tabId == "Home" or tabId == "All") end
        if Fx.UI.cardUiSize then Fx.UI.cardUiSize.Visible = (tabId == "Home" or tabId == "All") end
        if Fx.UI.cardHotkeys then Fx.UI.cardHotkeys.Visible = (tabId == "Home" or tabId == "All") end
        if Fx.UI.cardQuickTools then Fx.UI.cardQuickTools.Visible = (tabId == "Home" or tabId == "All") end
        Fx.UI.cardInfo.Visible = (tabId == "Home" or tabId == "All")
        Fx.UI.cardAutoScan.Visible = (tabId == "Ctrl" or tabId == "All")
        Fx.UI.cardCtrl.Visible = (tabId == "Ctrl" or tabId == "All")
        if Fx.UI.applyProSubTab then Fx.UI.applyProSubTab(Fx.UI.proSubTab or "Combo") end
        if Fx.cardDlss5Ref then Fx.cardDlss5Ref.Visible = (tabId == "DLSS5" or tabId == "All") end
        Fx.UI.cardAdjust.Visible = (tabId == "Adjust" or tabId == "All")
        Fx.UI.cardFx.Visible = (tabId == "Fx" or tabId == "All")
        if Fx.cardNotesRef then Fx.cardNotesRef.Visible = (tabId == "Notes" or tabId == "All") end
        scroll.CanvasPosition = Vector2.new(0, 0)
        for id, b in pairs(tabBtns) do
            local on = (id == activeTab)
            b.BackgroundColor3 = on and C.sel or C.surface
            b.TextColor3 = on and C.text or C.sub
            local st = b:FindFirstChildOfClass("UIStroke")
            if st then
                st.Color = on and C.selStroke or C.stroke
                st.Transparency = on and 0.35 or 0.85
            end
            if tabDots[id] then
                tabDots[id].Visible = on
            end
        end
    end
    Fx.UI.tabApplyFn = applyTab
    for idx, td in ipairs(tabDefs) do
        local y = (idx - 1) * 38
        local b = makeActionButton(tabBar, td.label, 0, y, 136, 33, C.surface, function()
            applyTab(td.id)
        end, 12)
        b.TextXAlignment = Enum.TextXAlignment.Left
        new("UIPadding", { PaddingLeft = UDim.new(0, 16) }, b)
        local indicator = new("Frame", {
            Position = UDim2.fromOffset(4, y + 8),
            Size = UDim2.fromOffset(3, 17),
            BackgroundColor3 = td.accent,
            BorderSizePixel = 0,
            ZIndex = 10,
            Visible = false,
        }, tabBar)
        new("UICorner", { CornerRadius = UDim.new(0, 2) }, indicator)
        tabBtns[td.id] = b
        tabDots[td.id] = indicator
    end
    applyTab("Home")
end)()
makeCardHeader(Fx.UI.cardFx, "HỆ THỐNG HIỆU ỨNG & ÁNH SÁNG", Color3.fromRGB(167, 139, 250))

Fx.UI.combatToggles = {
    { key = "bloom", name = "Bloom", x = 10, y = 40, w = 192 },
    { key = "rays", name = "Tia nắng", x = 212, y = 40, w = 192 },
    { key = "color", name = "Màu sắc", x = 10, y = 78, w = 192 },
    { key = "atmo", name = "Sương mù", x = 212, y = 78, w = 192 },
    { key = "shadows", name = "Bóng đổ", x = 10, y = 116, w = 192 },
    { key = "tame", name = "Giảm chói", x = 212, y = 116, w = 192 },
    { key = "skillLightOn", name = "Sáng chiêu", x = 10, y = 154, w = 192 },
    { key = "skillDetailOn", name = "Chi tiết chiêu", x = 212, y = 154, w = 192 },
    { key = "sunset", name = "Hoàng hôn", x = 10, y = 192, w = 192 },
    { key = "nightVision", name = "Nhìn đêm", x = 212, y = 192, w = 192 },
}
for _, d in ipairs(Fx.UI.combatToggles) do
    d.button = makeSwitchRow(Fx.UI.cardFx, d.name, d.x, d.y, d.w, 32, function() actFeature("Combat", d.key) end, 11)
end

Fx.UI.sceneryToggles = {
    { key = "bloom", name = "Bloom 4K", x = 10, y = 40, w = 192 },
    { key = "rays", name = "Nắng vàng", x = 212, y = 40, w = 192 },
    { key = "color", name = "Màu sắc", x = 10, y = 78, w = 192 },
    { key = "atmo", name = "Sương mù", x = 212, y = 78, w = 192 },
    { key = "shadows", name = "Đổ bóng", x = 10, y = 116, w = 192 },
    { key = "reflect", name = "Phản chiếu", x = 212, y = 116, w = 192 },
    { key = "aa", name = "Khử răng cưa", x = 10, y = 154, w = 192 },
    { key = "sunset", name = "Hoàng hôn", x = 212, y = 154, w = 192 },
    { key = "nightVision", name = "Nhìn đêm", x = 10, y = 192, w = 394 },
}
for _, d in ipairs(Fx.UI.sceneryToggles) do
    d.button = makeSwitchRow(Fx.UI.cardFx, d.name, d.x, d.y, d.w, 32, function() actFeature("Scenery", d.key) end, 11)
end

Fx.UI.btnFuture = makeSwitchRow(Fx.UI.cardFx, "Ánh sáng Future (" .. CONFIG.KEYS.Future.Name .. ")", 10, 232, 192, 34, actFuture, 11)
Fx.UI.btnUltraFuture = makeSwitchRow(Fx.UI.cardFx, "Ánh sáng tối đa", 212, 232, 192, 34, Fx.UI.actUltraFuture, 11)
Fx.UI.btnWarmSunFixed = makeSwitchRow(Fx.UI.cardFx, "Ánh nắng ấm", 10, 272, 192, 32, function() actFeature(State.mode, "warmSunFixed") end, 11)
Fx.UI.btnBlueMoonFixed = makeSwitchRow(Fx.UI.cardFx, "Trăng xanh tỏa", 212, 272, 192, 32, function() actFeature(State.mode, "blueMoonFixed") end, 11)
Fx.UI.btnWarmSunFixed.Visible = true
Fx.UI.btnBlueMoonFixed.Visible = true

Fx.UI.actSharedFx = function(field)
    local nextVal = not State[field]
    State.fxGoldenHour = false
    State.fxCyberNeon = false
    State.fxSoftCinema = false
    State.fxCrispHDR = false
    State.fxCinema4K = false
    State.fxAnime = false
    State.fxPastel = false
    State.fxNoir = false
    State.fxAutumn = false
    State.fxOceanBlue = false
    State[field] = nextVal
    if field == "fxGoldenHour" and nextVal and not State.safeSky then
        Fx.userTouchedAtmo = true
    end
    if State.autoPlaceSave and Fx.UI.savePlaceProfile then pcall(Fx.UI.savePlaceProfile) end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll, true) end
        end)
    end
end
Fx.UI.btnFxGolden = makeSwitchRow(Fx.UI.cardFx, "Giờ vàng điện ảnh", 10, 312, 192, 32, function() Fx.UI.actSharedFx("fxGoldenHour") end, 11)
Fx.UI.btnFxNeon = makeSwitchRow(Fx.UI.cardFx, "Neon tương phản", 212, 312, 192, 32, function() Fx.UI.actSharedFx("fxCyberNeon") end, 11)
Fx.UI.btnFxSoft = makeSwitchRow(Fx.UI.cardFx, "Điện ảnh dịu mắt", 10, 350, 192, 32, function() Fx.UI.actSharedFx("fxSoftCinema") end, 11)
Fx.UI.btnFxHdr = makeSwitchRow(Fx.UI.cardFx, "Tương phản HDR+", 212, 350, 192, 32, function() Fx.UI.actSharedFx("fxCrispHDR") end, 11)
Fx.UI.btnFxCinema4K = makeSwitchRow(Fx.UI.cardFx, "Điện ảnh 4K Thực", 10, 388, 192, 32, function() Fx.UI.actSharedFx("fxCinema4K") end, 11)
Fx.UI.btnFxAnime = makeSwitchRow(Fx.UI.cardFx, "Anime Tươi", 10, 426, 126, 32, function() Fx.UI.actSharedFx("fxAnime") end, 10)
Fx.UI.btnFxPastel = makeSwitchRow(Fx.UI.cardFx, "Pastel Nhẹ", 142, 426, 126, 32, function() Fx.UI.actSharedFx("fxPastel") end, 10)
Fx.UI.btnFxNoir = makeSwitchRow(Fx.UI.cardFx, "Noir Cổ Điển", 274, 426, 130, 32, function() Fx.UI.actSharedFx("fxNoir") end, 10)
Fx.UI.clearSharedFx = function()
    State.fxGoldenHour = false
    State.fxCyberNeon = false
    State.fxSoftCinema = false
    State.fxCrispHDR = false
    State.fxCinema4K = false
    State.fxAnime = false
    State.fxPastel = false
    State.fxNoir = false
    State.fxAutumn = false
    State.fxOceanBlue = false
    if State.autoPlaceSave and Fx.UI.savePlaceProfile then pcall(Fx.UI.savePlaceProfile) end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then
        task.defer(function()
            if alive and State.enabled then pcall(applyAll, true) end
        end)
    end
end
Fx.UI.btnFxClear = makeActionButton(Fx.UI.cardFx, "Tắt bộ lọc map", 212, 388, 192, 32, C.btnMuted, Fx.UI.clearSharedFx, 11)

Fx.UI.placeFile = "KatoShader_PlaceProfiles.json"
Fx.UI.savePlaceProfile = function()
    local pid = tostring(game.PlaceId or 0)
    if pid == "0" then return end
    local all = {}
    if type(isfile) == "function" and type(readfile) == "function" then
        local okE, ex = pcall(isfile, Fx.UI.placeFile)
        if okE and ex then
            local okR, raw = pcall(readfile, Fx.UI.placeFile)
            if okR and type(raw) == "string" then
                local okD, dec = pcall(function() return HttpService:JSONDecode(raw) end)
                if okD and type(dec) == "table" then all = dec end
            end
        end
    end
    all[pid] = {
        masterIntensity = State.masterIntensity or 1.0,
        fxGoldenHour = State.fxGoldenHour == true,
        fxCyberNeon = State.fxCyberNeon == true,
        fxSoftCinema = State.fxSoftCinema == true,
        fxCrispHDR = State.fxCrispHDR == true,
        fxCinema4K = State.fxCinema4K == true,
        fxAnime = State.fxAnime == true,
        fxPastel = State.fxPastel == true,
        fxNoir = State.fxNoir == true,
        fxAutumn = State.fxAutumn == true,
        fxOceanBlue = State.fxOceanBlue == true,
        sharpBoost = State.sharpBoost == true,
        nightBright = State.nightBright == true,
        skillFlashGuard = State.skillFlashGuard == true,
        cloudPack = State.cloudPack or "Tự động",
        waterEnhance = State.waterEnhance == true,
        showSun = State.showSun ~= false,
        showMoon = State.showMoon ~= false,
    }
    if type(writefile) == "function" then
        local okJ, enc = pcall(function() return HttpService:JSONEncode(all) end)
        if okJ and type(enc) == "string" then pcall(writefile, Fx.UI.placeFile, enc) end
    end
end
Fx.UI.loadPlaceProfile = function()
    if not State.autoPlaceSave then return end
    local pid = tostring(game.PlaceId or 0)
    if pid == "0" or type(isfile) ~= "function" or type(readfile) ~= "function" then return end
    local okE, ex = pcall(isfile, Fx.UI.placeFile)
    if not (okE and ex) then return end
    local okR, raw = pcall(readfile, Fx.UI.placeFile)
    if not (okR and type(raw) == "string") then return end
    local okD, dec = pcall(function() return HttpService:JSONDecode(raw) end)
    local p = (okD and type(dec) == "table") and dec[pid] or nil
    if type(p) ~= "table" then return end
    if tonumber(p.masterIntensity) then State.masterIntensity = math.clamp(tonumber(p.masterIntensity), 0, 1) end
    State.fxGoldenHour = p.fxGoldenHour == true
    State.fxCyberNeon = p.fxCyberNeon == true
    State.fxSoftCinema = p.fxSoftCinema == true
    State.fxCrispHDR = p.fxCrispHDR == true
    State.fxCinema4K = p.fxCinema4K == true
    State.fxAnime = p.fxAnime == true
    State.fxPastel = p.fxPastel == true
    State.fxNoir = p.fxNoir == true
    if type(p.skillFlashGuard) == "boolean" then State.skillFlashGuard = p.skillFlashGuard end
    if type(p.cloudPack) == "string" then State.cloudPack = p.cloudPack end
    if type(p.waterEnhance) == "boolean" then State.waterEnhance = p.waterEnhance end
    if type(p.showSun) == "boolean" then State.showSun = p.showSun end
    if type(p.showMoon) == "boolean" then State.showMoon = p.showMoon end
end

new("TextLabel", { Position = UDim2.fromOffset(12, 466), Size = UDim2.fromOffset(168, 28), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Cường độ tổng" }, Fx.UI.cardFx)
Fx.UI.lblMasterPct = new("TextLabel", { Position = UDim2.fromOffset(274, 466), Size = UDim2.fromOffset(66, 28), BackgroundColor3 = C.input, BorderSizePixel = 0, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.gold, Text = "100%" }, Fx.UI.cardFx)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, Fx.UI.lblMasterPct)
Fx.UI.stepMaster = function(delta)
    State.masterIntensity = math.clamp(math.floor(((State.masterIntensity or 1.0) + delta) * 20 + 0.5) / 20, 0, 1)
    if State.autoPlaceSave then pcall(Fx.UI.savePlaceProfile) end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
end
Fx.UI.btnMasterMinus = makeActionButton(Fx.UI.cardFx, "− 10%", 204, 466, 62, 28, C.btn, function() Fx.UI.stepMaster(-0.10) end, 11)
Fx.UI.btnMasterPlus = makeActionButton(Fx.UI.cardFx, "+ 10%", 346, 466, 58, 28, C.btn, function() Fx.UI.stepMaster(0.10) end, 11)

Fx.UI.btnFlashGuard = makeSwitchRow(Fx.UI.cardFx, "Giảm chói chiêu thức", 10, 504, 192, 32, function()
    State.skillFlashGuard = not State.skillFlashGuard
    if State.autoPlaceSave then pcall(Fx.UI.savePlaceProfile) end
    if refreshUI then pcall(refreshUI) end
end, 11)
Fx.UI.cloudPacks = { "Tự động", "Mây Xanh", "Hoàng Hôn", "Đêm Sao", "Tắt" }
Fx.UI.btnCloudPack = makeActionButton(Fx.UI.cardFx, "Mây trời: Tự động", 10, 542, 192, 32, C.btn, function()
    local cur = State.cloudPack or "Tự động"
    local nextIdx = 1
    for i, nm in ipairs(Fx.UI.cloudPacks) do
        if nm == cur then nextIdx = (i % #Fx.UI.cloudPacks) + 1; break end
    end
    State.cloudPack = Fx.UI.cloudPacks[nextIdx]
    if State.autoPlaceSave and Fx.UI.savePlaceProfile then pcall(Fx.UI.savePlaceProfile) end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
end, 11)
Fx.UI.btnWater3D = makeSwitchRow(Fx.UI.cardFx, "Nước biển trong xanh", 212, 542, 192, 32, function()
    State.waterEnhance = not State.waterEnhance
    if State.autoPlaceSave and Fx.UI.savePlaceProfile then pcall(Fx.UI.savePlaceProfile) end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
end, 11)
Fx.UI.btnShowSun = makeSwitchRow(Fx.UI.cardFx, "Hiện mặt trời", 10, 580, 192, 32, function()
    State.showSun = (State.showSun == false)
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
end, 11)
Fx.UI.btnShowMoon = makeSwitchRow(Fx.UI.cardFx, "Hiện mặt trăng", 212, 580, 192, 32, function()
    State.showMoon = (State.showMoon == false)
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
end, 11)
Fx.UI.btnFxAutumn = makeSwitchRow(Fx.UI.cardFx, "Thu vàng ấm", 10, 618, 192, 32, function() Fx.UI.actSharedFx("fxAutumn") end, 11)
Fx.UI.btnFxOcean = makeSwitchRow(Fx.UI.cardFx, "Xanh mát biển", 212, 618, 192, 32, function() Fx.UI.actSharedFx("fxOceanBlue") end, 11)
Fx.UI.btnSharpBoost = makeSwitchRow(Fx.UI.cardFx, "Làm nét cảnh xa", 10, 656, 192, 32, function()
    State.sharpBoost = not State.sharpBoost
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
end, 11)
Fx.UI.btnNightBright = makeSwitchRow(Fx.UI.cardFx, "Tăng sáng ban đêm", 212, 656, 192, 32, function()
    State.nightBright = not State.nightBright
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
end, 11)
Fx.UI.btnMiniHud = makeSwitchRow(Fx.UI.cardFx, "Thanh FPS nhỏ khi ẩn", 212, 504, 192, 32, function()
    State.showMiniHud = not State.showMiniHud
    if Fx.UI.miniHud then Fx.UI.miniHud.Visible = State.showMiniHud and (not main.Visible) end
    if refreshUI then pcall(refreshUI) end
end, 11)

Fx.UI.miniHud = new("Frame", {
    Name = "KatoMiniHud",
    AnchorPoint = Vector2.new(0.5, 0),
    Position = UDim2.new(0.5, 0, 0, 6),
    Size = UDim2.fromOffset(212, 24),
    BackgroundColor3 = Color3.fromRGB(12, 16, 26),
    BackgroundTransparency = 0.28,
    BorderSizePixel = 0,
    Visible = false,
}, gui)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, Fx.UI.miniHud)
new("UIStroke", { Color = C.strokeLight, Thickness = 1, Transparency = 0.50 }, Fx.UI.miniHud)
Fx.UI.miniHudLbl = new("TextLabel", {
    Size = UDim2.new(1, -14, 1, 0),
    Position = UDim2.fromOffset(7, 0),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 10,
    TextColor3 = C.text,
    Text = "KATO • -- FPS",
}, Fx.UI.miniHud)
if LocalPlayer then
    track(LocalPlayer.CharacterAdded:Connect(function()
        task.delay(0.8, function() if alive and Fx.fixCharacterShadows then pcall(Fx.fixCharacterShadows) end end)
        task.delay(2.2, function() if alive and Fx.fixCharacterShadows then pcall(Fx.fixCharacterShadows) end end)
    end))
    if LocalPlayer.Character then task.defer(function() if alive and Fx.fixCharacterShadows then pcall(Fx.fixCharacterShadows) end end) end
end
track(main:GetPropertyChangedSignal("Visible"):Connect(function()
    if Fx.UI.miniHud then Fx.UI.miniHud.Visible = (State.showMiniHud == true) and (not main.Visible) end
end))

Fx.UI.cardStats = makeCard(scroll, 1, 210)
makeCardHeader(Fx.UI.cardStats, "HIỆU NĂNG HỆ THỐNG", C.onStroke)

Fx.UI.makeKpiTile = function(parent, x, label, accent)
    local f = new("Frame", { Position = UDim2.fromOffset(x, 38), Size = UDim2.fromOffset(126, 48), BackgroundColor3 = C.row, BorderSizePixel = 0 }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, f)
    new("UIStroke", { Color = Color3.fromRGB(38, 46, 66), Thickness = 1 }, f)
    new("TextLabel", { Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 13), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.dim, Text = label }, f)
    local val = new("TextLabel", { Position = UDim2.fromOffset(4, 19), Size = UDim2.new(1, -8, 0, 24), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 16, TextColor3 = accent, Text = "—" }, f)
    return val
end
Fx.UI.kpiFpsVal = Fx.UI.makeKpiTile(Fx.UI.cardStats, 10, "FPS", Color3.fromRGB(74, 222, 128))
Fx.UI.kpiPingVal = Fx.UI.makeKpiTile(Fx.UI.cardStats, 144, "PING", Color3.fromRGB(96, 165, 250))
Fx.UI.kpiRamVal = Fx.UI.makeKpiTile(Fx.UI.cardStats, 278, "RAM", C.gold)

Fx.UI.lblPerfSum = makeRichLabel(Fx.UI.cardStats, 12, 92, 390, 56, 12)

Fx.UI.fpsDropdownOpen = false
Fx.UI.fpsCustomBox = new("TextBox", { Position = UDim2.fromOffset(10, 152), Size = UDim2.fromOffset(350, 28), BackgroundColor3 = C.input, BorderSizePixel = 0, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.text, ClearTextOnFocus = false, Text = "Tùy chỉnh" }, Fx.UI.cardStats)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, Fx.UI.fpsCustomBox)
new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.35 }, Fx.UI.fpsCustomBox)

Fx.UI.btnFpsArrow = makeActionButton(Fx.UI.cardStats, "▼", 368, 152, 36, 28, C.btn, function()
    Fx.UI.fpsDropdownOpen = not Fx.UI.fpsDropdownOpen
    refreshUI()
end, 11)

Fx.UI.fpsPresetButtons = {}
for idx, val in ipairs(CONFIG.FPS_PRESETS) do
    local b = makeActionButton(Fx.UI.cardStats, val .. " FPS", 10, 186 + (idx - 1) * 28, 394, 24, C.btn, function()
        applyCustomFps(val, true)
        Fx.UI.fpsDropdownOpen = false
        refreshUI()
    end, 11)
    b.Visible = false
    Fx.UI.fpsPresetButtons[idx] = b
end

Fx.UI.cardRobloxGfx = makeCard(scroll, 3, 104)
new("Frame", { Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(3, 13), BackgroundColor3 = Color3.fromRGB(96, 165, 250), BorderSizePixel = 0 }, Fx.UI.cardRobloxGfx)
new("TextLabel", { Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(370, 18), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 11, TextColor3 = Color3.fromRGB(147, 197, 253), TextXAlignment = Enum.TextXAlignment.Left, Text = "ĐỒ HỌA ROBLOX" }, Fx.UI.cardRobloxGfx)

Fx.UI.btnGfxMode = makeActionButton(Fx.UI.cardRobloxGfx, "", 10, 34, 394, 28, C.sel, function()
    applyRobloxGraphics(not State.robloxGfxAuto, State.robloxGfxLevel)
    if refreshUI then pcall(refreshUI) end
end, 12)
new("TextLabel", { Position = UDim2.fromOffset(10, 66), Size = UDim2.fromOffset(160, 28), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Mức đồ họa:" }, Fx.UI.cardRobloxGfx)
makeActionButton(Fx.UI.cardRobloxGfx, "-", 210, 66, 44, 28, C.btn, function()
    local nextLv = State.robloxGfxAuto and State.robloxGfxLevel or math.max(1, State.robloxGfxLevel - 1)
    applyRobloxGraphics(false, nextLv)
    if refreshUI then pcall(refreshUI) end
end, 15)
Fx.UI.gfxLevelLbl = new("TextLabel", { Position = UDim2.fromOffset(260, 66), Size = UDim2.fromOffset(94, 28), BackgroundColor3 = C.input, BorderSizePixel = 0, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.text, Text = "5 / 10" }, Fx.UI.cardRobloxGfx)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, Fx.UI.gfxLevelLbl)
makeActionButton(Fx.UI.cardRobloxGfx, "+", 360, 66, 44, 28, C.btn, function()
    local nextLv = State.robloxGfxAuto and State.robloxGfxLevel or math.min(10, State.robloxGfxLevel + 1)
    applyRobloxGraphics(false, nextLv)
    if refreshUI then pcall(refreshUI) end
end, 15)

Fx.UI.cardUiSize = makeCard(scroll, 4, 72)
new("Frame", { Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(3, 13), BackgroundColor3 = C.gold, BorderSizePixel = 0 }, Fx.UI.cardUiSize)
new("TextLabel", { Position = UDim2.fromOffset(18, 8), Size = UDim2.fromOffset(370, 18), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, Text = "KÍCH THƯỚC GIAO DIỆN" }, Fx.UI.cardUiSize)

Fx.UI.mainSizeLbl = nil

Fx.UI.adjustShaderScale = function(delta)
    State.uiScaleMain = math.clamp(math.floor((State.uiScaleMain + delta) * 100 + 0.5) / 100, 0.5, 2.0)
    if fit then pcall(fit) end
    if refreshUI then pcall(refreshUI) end
end
new("TextLabel", { Position = UDim2.fromOffset(10, 34), Size = UDim2.fromOffset(160, 26), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Tỷ lệ giao diện:" }, Fx.UI.cardUiSize)
makeActionButton(Fx.UI.cardUiSize, "-", 210, 34, 44, 26, C.btn, function() Fx.UI.adjustShaderScale(-0.05) end, 15)
Fx.UI.mainSizeLbl = new("TextLabel", { Position = UDim2.fromOffset(260, 34), Size = UDim2.fromOffset(94, 26), BackgroundColor3 = C.input, BorderSizePixel = 0, Font = FONT_BOLD, TextSize = 11, TextColor3 = C.text, Text = "100%" }, Fx.UI.cardUiSize)
new("UICorner", { CornerRadius = UDim.new(0, 7) }, Fx.UI.mainSizeLbl)
makeActionButton(Fx.UI.cardUiSize, "+", 360, 34, 44, 26, C.btn, function() Fx.UI.adjustShaderScale(0.05) end, 15)

Fx.UI.DEFAULT_KEYS = {
    Toggle  = Enum.KeyCode.LeftControl,
    Mode    = Enum.KeyCode.P,
    Hide    = Enum.KeyCode.PageDown,
    Scenery = Enum.KeyCode.K,
    Lock    = Enum.KeyCode.L,
    Future      = Enum.KeyCode.M,
    Reset       = Enum.KeyCode.U,
    UnlockMouse = Enum.KeyCode.F4,
}
Fx.UI.shortKeyName = function(kc)
    if not kc then return "?" end
    local n = kc.Name
    if n == "LeftControl" then return "LCtrl" end
    if n == "RightControl" then return "RCtrl" end
    if n == "LeftShift" then return "LShift" end
    if n == "RightShift" then return "RShift" end
    if n == "LeftAlt" then return "LAlt" end
    if n == "RightAlt" then return "RAlt" end
    if n == "PageDown" then return "PgDn" end
    if n == "PageUp" then return "PgUp" end
    return n
end

Fx.UI.rebindingKey = nil
Fx.UI.hkBtns = {}
Fx.UI.cardMouseUnlock = makeCard(scroll, 2, 78)
Fx.UI.cardMouseUnlock.Visible = (Fx.UI.activeMainTab == "Home" or Fx.UI.activeMainTab == "All" or Fx.UI.activeMainTab == nil)
makeCardHeader(Fx.UI.cardMouseUnlock, "ĐIỀU KHIỂN CHUỘT", C.selStroke)
Fx.UI.actToggleMouseUnlock = function()
    State.unlockMouse = not (State.unlockMouse == true)
    if Fx.UI.syncShiftLockPassthrough then pcall(Fx.UI.syncShiftLockPassthrough) end
    if refreshUI then pcall(refreshUI) end
end
Fx.UI.btnMouseUnlock = makeSwitchRow(Fx.UI.cardMouseUnlock, "Mở khóa chuột (" .. Fx.UI.shortKeyName(CONFIG.KEYS.UnlockMouse) .. ")", 10, 36, 394, 32, Fx.UI.actToggleMouseUnlock, 12)
Fx.UI.btnMouseUnlock.Visible = true

Fx.UI.cardHotkeys = makeCard(scroll, 5, 232)
makeCardHeader(Fx.UI.cardHotkeys, "ĐỔI PHÍM TẮT", Color3.fromRGB(167, 139, 250))
Fx.UI.hkDefs = {
    { key = "Toggle", label = "Bật / Tắt" },
    { key = "Mode", label = "Đổi chế độ" },
    { key = "Scenery", label = "Cấp Scenery" },
    { key = "Lock", label = "Khóa sáng" },
    { key = "Future", label = "Future Light" },
    { key = "Hide", label = "Ẩn / Hiện UI" },
    { key = "Reset", label = "Reset cài đặt" },
    { key = "UnlockMouse", label = "Mở khóa chuột" },
}
for idx, hk in ipairs(Fx.UI.hkDefs) do
    local hy = 34 + (idx - 1) * 20
    new("TextLabel", { Position = UDim2.fromOffset(10, hy), Size = UDim2.fromOffset(220, 18), BackgroundTransparency = 1, Font = FONT, TextSize = 11, TextColor3 = C.sub, TextXAlignment = Enum.TextXAlignment.Left, Text = hk.label }, Fx.UI.cardHotkeys)
    local b = new("TextButton", { Position = UDim2.fromOffset(244, hy), Size = UDim2.fromOffset(160, 18), BackgroundColor3 = C.row, BorderSizePixel = 0, AutoButtonColor = true, Font = FONT_BOLD, TextSize = 10, TextColor3 = C.gold, Text = Fx.UI.shortKeyName(CONFIG.KEYS[hk.key]) }, Fx.UI.cardHotkeys)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    new("UIStroke", { Color = C.stroke, Thickness = 1, Transparency = 0.5 }, b)
    track(b.MouseButton1Click:Connect(function()
        if Fx.UI.rebindingKey == hk.key then
            Fx.UI.rebindingKey = nil
        else
            Fx.UI.rebindingKey = hk.key
        end
        if refreshUI then pcall(refreshUI) end
    end))
    Fx.UI.hkBtns[hk.key] = b
end
-- Lưu / tải phím tắt hoàn toàn tách riêng với cài đặt đồ họa chính
Fx.UI.saveKeybinds = function()
    local payload = {
        Toggle = CONFIG.KEYS.Toggle.Name,
        Mode = CONFIG.KEYS.Mode.Name,
        Hide = CONFIG.KEYS.Hide.Name,
        Scenery = CONFIG.KEYS.Scenery.Name,
        Lock = CONFIG.KEYS.Lock.Name,
        Future = CONFIG.KEYS.Future.Name,
        Reset = CONFIG.KEYS.Reset.Name,
        UnlockMouse = CONFIG.KEYS.UnlockMouse.Name,
    }
    local okJson, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if okJson and type(encoded) == "string" then
        ENV.Kato_Shader_SavedKeybinds = encoded
        if type(writefile) == "function" then
            pcall(writefile, CONFIG.KEYS_SAVE_FILE, encoded)
        end
    end
end

Fx.UI.loadKeybinds = function()
    local raw = nil
    if type(isfile) == "function" and type(readfile) == "function" then
        local okEx, ex = pcall(isfile, CONFIG.KEYS_SAVE_FILE)
        if okEx and ex then
            local okR, content = pcall(readfile, CONFIG.KEYS_SAVE_FILE)
            if okR and type(content) == "string" and #content > 0 then
                raw = content
            end
        end
    end
    if not raw and type(ENV.Kato_Shader_SavedKeybinds) == "string" then
        raw = ENV.Kato_Shader_SavedKeybinds
    end
    if not raw then return end
    local okDec, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okDec or type(data) ~= "table" then return end
    for kName, enumName in pairs(data) do
        if CONFIG.KEYS[kName] ~= nil and type(enumName) == "string" then
            local okE, kc = pcall(function() return Enum.KeyCode[enumName] end)
            if okE and typeof(kc) == "EnumItem" and kc ~= Enum.KeyCode.Unknown then
                CONFIG.KEYS[kName] = kc
            end
        end
    end
end

makeActionButton(Fx.UI.cardHotkeys, "Đặt lại mặc định", 10, 198, 394, 24, C.btnMuted, function()
    Fx.UI.rebindingKey = nil
    for k, v in pairs(Fx.UI.DEFAULT_KEYS) do CONFIG.KEYS[k] = v end
    pcall(Fx.UI.saveKeybinds)
    if refreshUI then pcall(refreshUI) end
end, 10)

-- Chuyển card Ghi chú sang khu vực nội dung chính (tab Ghi chú) để cột phải cực gọn

Fx.UI.cardQuickTools = makeCard(scroll, 6, 168)
makeCardHeader(Fx.UI.cardQuickTools, "TIỆN ÍCH NHANH", Color3.fromRGB(56, 189, 248))
Fx.UI.compareOrigOn = false
Fx.UI.slotSaveMode = false
Fx.UI.presetFile = "KatoShader_Presets.json"
Fx.UI.loadSlots = function()
    if type(isfile) == "function" and type(readfile) == "function" then
        local okE, ex = pcall(isfile, Fx.UI.presetFile)
        if okE and ex then
            local okR, raw = pcall(readfile, Fx.UI.presetFile)
            if okR and type(raw) == "string" and #raw > 0 then
                local okD, d = pcall(function() return HttpService:JSONDecode(raw) end)
                if okD and type(d) == "table" then return d end
            end
        end
    end
    return (type(ENV.Kato_Shader_Slots) == "table") and ENV.Kato_Shader_Slots or {}
end
Fx.UI.saveSlots = function(slots)
    ENV.Kato_Shader_Slots = slots
    if type(writefile) == "function" then
        local okJ, enc = pcall(function() return HttpService:JSONEncode(slots) end)
        if okJ and type(enc) == "string" then pcall(writefile, Fx.UI.presetFile, enc) end
    end
end
Fx.UI.snapLook = function()
    return {
        mode = State.mode,
        future = State.future == true,
        ultraFuture = State.ultraFuture == true,
        fxGoldenHour = State.fxGoldenHour == true,
        fxCyberNeon = State.fxCyberNeon == true,
        fxSoftCinema = State.fxSoftCinema == true,
        fxCrispHDR = State.fxCrispHDR == true,
        fxCinema4K = State.fxCinema4K == true,
        autoTone = State.autoTone or "Tự động",
        dlss5 = State.dlss5 == true,
        dlss5Preset = State.dlss5Preset or "Default",
    }
end
Fx.UI.applySlot = function(slotIdx)
    local slots = Fx.UI.loadSlots()
    local k = "S" .. tostring(slotIdx)
    if Fx.UI.slotSaveMode then
        slots[k] = Fx.UI.snapLook()
        Fx.UI.saveSlots(slots)
        Fx.UI.slotSaveMode = false
        if Fx.UI.btnSlotSave then Fx.UI.btnSlotSave.Text = "Lưu" end
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Đã lưu Slot " .. slotIdx end
        return
    end
    local s = slots[k]
    if type(s) ~= "table" then
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Slot " .. slotIdx .. " trống (bấm Lưu trước)" end
        return
    end
    if s.mode == "Combat" or s.mode == "Scenery" then State.mode = s.mode end
    State.future = s.future == true
    State.ultraFuture = s.ultraFuture == true
    if State.ultraFuture then State.future = false; State.safeSky = false
    elseif State.future then State.ultraFuture = false; State.safeSky = false end
    State.fxGoldenHour = s.fxGoldenHour == true
    State.fxCyberNeon = s.fxCyberNeon == true
    State.fxSoftCinema = s.fxSoftCinema == true
    State.fxCrispHDR = s.fxCrispHDR == true
    State.fxCinema4K = s.fxCinema4K == true
    if type(s.autoTone) == "string" then State.autoTone = s.autoTone end
    State.dlss5 = s.dlss5 == true
    if type(s.dlss5Preset) == "string" then State.dlss5Preset = s.dlss5Preset end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
    if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Đã tải Slot " .. slotIdx end
end
Fx.UI.actCompareOrig = function()
    if not Fx.UI.compareOrigOn then
        if not State.enabled then
            if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Shader đang tắt" end
            return
        end
        Fx.UI.compareOrigOn = true
        State.enabled = false
        pcall(restoreAll)
        if Fx.UI.btnCompareOrig then Fx.UI.btnCompareOrig.Text = "Bật lại Shader" end
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Đang xem đồ họa gốc" end
    else
        Fx.UI.compareOrigOn = false
        State.enabled = true
        if Fx.UI.btnCompareOrig then Fx.UI.btnCompareOrig.Text = "Xem gốc" end
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Đã bật lại Shader" end
        task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end)
    end
    if refreshUI then pcall(refreshUI) end
end
Fx.UI.actCleanShot = function()
    local prevMain = main and main.Visible or false
    local prevMini = Fx.UI.mini and Fx.UI.mini.Visible or false
    if main then main.Visible = false end
    if Fx.UI.mini then Fx.UI.mini.Visible = false end
    task.delay(5, function()
        if not alive then return end
        if main then main.Visible = prevMain end
        if Fx.UI.mini then Fx.UI.mini.Visible = prevMini end
    end)
end
Fx.UI.actCopyCfg = function()
    local okJ, enc = pcall(function() return HttpService:JSONEncode(Fx.UI.snapLook()) end)
    if okJ and type(enc) == "string" and type(setclipboard) == "function" then
        pcall(setclipboard, enc)
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Đã copy JSON vào Clipboard" end
    else
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Executor không hỗ trợ copy" end
    end
end
Fx.UI.btnCompareOrig = makeActionButton(Fx.UI.cardQuickTools, "Xem gốc", 10, 34, 92, 26, C.btn, Fx.UI.actCompareOrig, 10)
makeActionButton(Fx.UI.cardQuickTools, "Chụp ảnh 5s", 108, 34, 92, 26, C.btn, Fx.UI.actCleanShot, 10)
makeActionButton(Fx.UI.cardQuickTools, "S1", 10, 66, 96, 24, C.row, function() Fx.UI.applySlot(1) end, 10)
makeActionButton(Fx.UI.cardQuickTools, "S2", 112, 66, 96, 24, C.row, function() Fx.UI.applySlot(2) end, 10)
makeActionButton(Fx.UI.cardQuickTools, "S3", 214, 66, 96, 24, C.row, function() Fx.UI.applySlot(3) end, 10)
Fx.UI.btnSlotSave = makeActionButton(Fx.UI.cardQuickTools, "Lưu", 316, 66, 88, 24, C.sel, function()
    Fx.UI.slotSaveMode = not Fx.UI.slotSaveMode
    Fx.UI.btnSlotSave.Text = Fx.UI.slotSaveMode and "Chọn..." or "Lưu"
    if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = Fx.UI.slotSaveMode and "Bấm S1/S2/S3 để lưu" or "Đã hủy chế độ lưu" end
end, 10)
Fx.UI.actPasteCfg = function()
    local raw = nil
    if Fx.UI.pasteCfgBox and type(Fx.UI.pasteCfgBox.Text) == "string" and #Fx.UI.pasteCfgBox.Text > 2 then
        raw = Fx.UI.pasteCfgBox.Text
    elseif type(getclipboard) == "function" then
        local okC, cb = pcall(getclipboard)
        if okC and type(cb) == "string" and #cb > 2 then raw = cb end
    end
    if not raw then
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Chưa có JSON để dán" end
        return
    end
    local okD, s = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okD or type(s) ~= "table" then
        if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "JSON không hợp lệ" end
        return
    end
    if s.mode == "Combat" or s.mode == "Scenery" then State.mode = s.mode end
    if type(s.future) == "boolean" then State.future = s.future end
    if type(s.ultraFuture) == "boolean" then State.ultraFuture = s.ultraFuture end
    if State.ultraFuture then State.future = false; State.safeSky = false
    elseif State.future then State.ultraFuture = false; State.safeSky = false end
    State.fxGoldenHour = s.fxGoldenHour == true
    State.fxCyberNeon = s.fxCyberNeon == true
    State.fxSoftCinema = s.fxSoftCinema == true
    State.fxCrispHDR = s.fxCrispHDR == true
    State.fxCinema4K = s.fxCinema4K == true
    if type(s.autoTone) == "string" then State.autoTone = s.autoTone end
    if type(s.dlss5) == "boolean" then State.dlss5 = s.dlss5 end
    if type(s.dlss5Preset) == "string" then State.dlss5Preset = s.dlss5Preset end
    if Fx.UI.pasteCfgBox then Fx.UI.pasteCfgBox.Text = "" end
    if refreshUI then pcall(refreshUI) end
    if State.enabled then task.defer(function() if alive and State.enabled then pcall(applyAll, true) end end) end
    if Fx.UI.quickStatusLbl then Fx.UI.quickStatusLbl.Text = "Đã nhập JSON thành công" end
end
makeActionButton(Fx.UI.cardQuickTools, "Copy JSON", 10, 96, 192, 22, C.btnMuted, Fx.UI.actCopyCfg, 11)
makeActionButton(Fx.UI.cardQuickTools, "Dán JSON", 212, 96, 192, 22, C.btnMuted, Fx.UI.actPasteCfg, 11)
Fx.UI.pasteCfgBox = new("TextBox", { Position = UDim2.fromOffset(10, 122), Size = UDim2.fromOffset(394, 20), BackgroundColor3 = C.input, BorderSizePixel = 0, Font = FONT, TextSize = 9, TextColor3 = C.text, PlaceholderText = "Dán JSON (hoặc để trống đọc clipboard)", ClearTextOnFocus = false, Text = "" }, Fx.UI.cardQuickTools)
new("UICorner", { CornerRadius = UDim.new(0, 5) }, Fx.UI.pasteCfgBox)
Fx.UI.quickStatusLbl = new("TextLabel", { Position = UDim2.fromOffset(10, 145), Size = UDim2.fromOffset(394, 18), BackgroundTransparency = 1, Font = FONT, TextSize = 10, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = "Sẵn sàng" }, Fx.UI.cardQuickTools)

Fx.UI.cardNotes = makeCard(scroll, 8, 0)
Fx.cardNotesRef = Fx.UI.cardNotes
Fx.UI.cardNotes.Visible = false
Fx.UI.cardNotes.AutomaticSize = Enum.AutomaticSize.Y
Fx.UI.cardNotes.ClipsDescendants = false
new("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), }, Fx.UI.cardNotes)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6), }, Fx.UI.cardNotes)
new("TextLabel", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = FONT_BOLD, TextSize = 13, TextColor3 = Color3.fromRGB(125, 211, 252), TextXAlignment = Enum.TextXAlignment.Left, Text = "GHI CHÚ", }, Fx.UI.cardNotes)
new("Frame", { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Color3.fromRGB(52, 58, 78), BorderSizePixel = 0, }, Fx.UI.cardNotes)
new("TextLabel", {
    LayoutOrder = 3,
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    Font = FONT,
    TextSize = 12,
    LineHeight = 1.15,
    TextScaled = false,
    RichText = true,
    TextWrapped = true,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top,
    Text = table.concat({
        '<b><font color="#fbbf24">- Script có thể áp dụng cho mọi game trên Roblox (không áp dụng cho game có BOT hoặc AI có chức năng ANTI BYPASS CHEATING)</font></b>',
        '- <b><font color="#34d399">Chỉnh sửa (Bản PC Mới Nhất):</font></b> Tối ưu lại AI quét game không giới hạn (tách chuẩn game kinh dị khỏi game ngắm cảnh), thêm menu ▼ chọn lại đủ 11 chế độ bật/tắt [ON]/[OFF] không tự thu và quét xong tự ON đúng chế độ; tối ưu lại toàn bộ 11 chế độ cho màu sắc, ánh sáng và chiều sâu sống động hơn; thêm tự mở khóa chuột (Modal + RenderStepped) khi mở bảng trong game khóa góc nhìn thứ nhất hoặc kẹt ShiftLock; thêm đổi phím tắt tự do ở cột phải kèm lưu riêng KatoShader_Keybinds.json; thêm nút Auto Load Game kế bên Auto Load Server; giữ nguyên Chế độ An Toàn tách rời Lưu/Tải; tối ưu biến local và thanh ghi dưới ngưỡng 200 của Luau.',
        '- Combat: Chế độ phù hợp cho game có nhiều hiệu ứng chiêu thức, game đối kháng có kỹ năng, v.v',
        '- Scenery: Chế độ dành riêng cho game theo hướng cảnh quan, phong cảnh, game kinh dị, v.v',
        '- Chức năng Future Lighting: Chức năng có tác dụng tăng toàn diện đồ họa của chế độ đang sài ( Combat + 35% / Scenery 4K - cấp 1 + 42%, cấp 2 + 50%, cấp 3 + 70% ). Thêm nút Ultra Future Lighting tăng tối đa đồ họa toàn game lên mức 200%.',
        '- Tính năng quét "HOÀNG HÔN" chỉ hoạt động khi bấm "ON": có công dụng tạo ánh nắng vàng dịu ấm trông giống thật và có 2 cấp độ hoàng hôn.',
        '- Về 2 cấp độ lần lượt là:',
        '- Cấp 1: Mốc cố định',
        '- Khi quét ra cấp 1 ánh hoàng hôn sẽ theo giờ cố định đã được game đặt cố định tại 1 thời gian cụ thể.',
        '- Cấp 2: Thời gian thực',
        '- Khi quét ra cấp này ánh hoàng hôn sẽ chạy theo thời gian thực được đặt ở trong game và sẽ dựa vào game đó đặt giờ như nào để có thể hoạt động.',
        '- Lưu ý khi sài "ÁNH NẮNG ẤM/TRĂNG XANH TỎA": không bật cùng lúc cả 2 chế độ tránh bị ghi đè bầu trời lên nhau làm lỗi map, xấu map.',
        '- Bản nâng cấp mới: Hoàng hôn tách riêng hoàn toàn khỏi Ánh nắng ấm; thêm preset Điện ảnh 4K Thực & nút Tắt lọc màu nhanh; AI Quét báo xác suất % thực tế (1–99%, không còn 100% ảo) và tự đồng bộ preset/DLSS 5 AI không đè đồ họa; thêm thẻ TIỆN ÍCH NHANH (Xem gốc, Chụp ảnh 5s, 3 slot S1/S2/S3, Copy/Dán JSON).',
        '- Thêm nút Mở khóa chuột (bảng phải): cơ chế hoạt động là tác động trực tiếp vào chuột để có thể chỉnh chế độ trong UI, khuyến khích sài chế độ này khi chơi game bị khóa cứng chuột (shiftlock) hoặc góc nhìn thứ nhất (góc nhìn của nhân vật).',
    }, "\n"),
}, Fx.UI.cardNotes)
track(Fx.UI.fpsCustomBox.Focused:Connect(function()
    if State.customFps then
        Fx.UI.fpsCustomBox.Text = tostring(State.customFps)
    elseif Fx.UI.fpsCustomBox.Text == "Tùy chỉnh" then
        Fx.UI.fpsCustomBox.Text = ""
    end
end))
track(Fx.UI.fpsCustomBox.FocusLost:Connect(function()
    if not alive then return end
    local raw = Fx.UI.fpsCustomBox.Text:match("%d+")
    local num = tonumber(raw)
    if num then
        applyCustomFps(num, true)
    elseif Fx.UI.fpsCustomBox.Text == "" or Fx.UI.fpsCustomBox.Text:lower() == "tùy chỉnh" then
        applyCustomFps(nil, false)
    end
    refreshUI()
end))

do
    local dragging, dragStart, startPos = false, nil, nil
    track(titleBar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, i.Position, main.Position
        end
    end))
    track(UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - dragStart
            place(main, startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

Fx.UI.KATO_AVATAR_B64 = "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"

Fx.UI.decodeBase64 = function(data)
    if type(crypt) == "table" and type(crypt.base64decode) == "function" then
        local ok, res = pcall(crypt.base64decode, data)
        if ok and type(res) == "string" and #res > 0 then return res end
    end
    if type(base64_decode) == "function" then
        local ok, res = pcall(base64_decode, data)
        if ok and type(res) == "string" and #res > 0 then return res end
    end
    if type(base64) == "table" and type(base64.decode) == "function" then
        local ok, res = pcall(base64.decode, data)
        if ok and type(res) == "string" and #res > 0 then return res end
    end
    if syn and syn.crypt and syn.crypt.base64 and type(syn.crypt.base64.decode) == "function" then
        local ok, res = pcall(syn.crypt.base64.decode, data)
        if ok and type(res) == "string" and #res > 0 then return res end
    end
    local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local map = {}
    for i = 1, 64 do
        map[string.byte(b, i)] = i - 1
    end
    local out = {}
    local buf = 0
    local bits = 0
    local n = #data
    local yieldStep = 0
    for i = 1, n do
        local c = string.byte(data, i)
        if c == 61 then break end
        local v = map[c]
        if v then
            buf = buf * 64 + v
            bits = bits + 6
            if bits >= 8 then
                bits = bits - 8
                local shift = 2 ^ bits
                local byteVal = math.floor(buf / shift)
                buf = buf - byteVal * shift
                out[#out + 1] = string.char(byteVal)
            end
        end
        yieldStep = yieldStep + 1
        if yieldStep >= 4096 then
            yieldStep = 0
            task.wait()
        end
    end
    return table.concat(out)
end

Fx.UI.loadKatoAvatarAsset = function()
    local assetFn = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset)
    if assetFn and type(writefile) == "function" then
        local fileName = "KatoAvatar.png"
        local needWrite = true
        if type(isfile) == "function" then
            local okEx, ex = pcall(isfile, fileName)
            if okEx and ex then needWrite = false end
        end
        if needWrite then pcall(writefile, fileName, Fx.UI.decodeBase64(Fx.UI.KATO_AVATAR_B64)) end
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

Fx.UI.mini = new("TextButton", { Name = "Mini", Position = UDim2.fromOffset(8, 46), Size = UDim2.fromOffset(58, 58), BackgroundColor3 = Color3.fromRGB(16, 18, 28), BorderSizePixel = 0, Text = "", AutoButtonColor = true, Active = true, ZIndex = 30, }, gui)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, Fx.UI.mini)
new("UIStroke", { Color = Color3.fromRGB(218, 178, 92), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, Fx.UI.mini)

Fx.UI.miniImg = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Image = "", ZIndex = 31, }, Fx.UI.mini)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, Fx.UI.miniImg)

Fx.UI.miniTag = new("TextLabel", { Position = UDim2.new(0, 2, 1, -20), Size = UDim2.new(1, -4, 0, 18), BackgroundColor3 = Color3.fromRGB(12, 14, 22), BackgroundTransparency = 0.22, Font = FONT_BOLD, TextSize = 13, TextColor3 = Color3.fromRGB(255, 226, 148), Text = "Kato", ZIndex = 32, }, Fx.UI.mini)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, Fx.UI.miniTag)
new("UIStroke", { Color = Color3.fromRGB(0, 0, 0), Thickness = 1.6 }, Fx.UI.miniTag)
task.delay(1.2, function()
    if not alive then return end
    local url = Fx.UI.loadKatoAvatarAsset()
    if alive and url ~= "" then Fx.UI.miniImg.Image = url end
end)

do
    local active, dragStart, startPos, moved = nil, nil, nil, false
    track(Fx.UI.mini.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            active, dragStart, startPos, moved = i, i.Position, Fx.UI.mini.Position, false
        end
    end))
    track(UserInputService.InputChanged:Connect(function(i)
        if not active then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        if i.UserInputType == Enum.UserInputType.Touch and i ~= active then return end
        local dx, dy = i.Position.X - dragStart.X, i.Position.Y - dragStart.Y
        if not moved and math.abs(dx) + math.abs(dy) < 10 then return end
        moved = true
        place(Fx.UI.mini, startPos.X.Offset + dx, startPos.Y.Offset + dy)
    end))
    track(UserInputService.InputEnded:Connect(function(i)
        if not active then return end
        if not (i == active or (active.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == Enum.UserInputType.MouseButton1) or (active.UserInputType == Enum.UserInputType.Touch and i.UserInputType == Enum.UserInputType.Touch)) then
            return
        end
        local wasMoved = moved
        active = nil
        moved = false
        if not wasMoved then pcall(actHide) end
    end))
end
fpsHud = new("TextLabel", {
    Name = "FpsHud",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -14, 0, 46),
    Size = UDim2.fromOffset(0, 0),
    AutomaticSize = Enum.AutomaticSize.XY,
    BackgroundColor3 = Color3.fromRGB(14, 16, 24),
    BackgroundTransparency = 0.48,
    BorderSizePixel = 0,
    Font = FONT_BOLD,
    TextSize = 13,
    RichText = true,
    TextColor3 = C.text,
    TextTransparency = 0.14,
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "FPS: 0  |  Ping: 0 ms\nChế Độ: Combat\nRAM: 0 MB",
    Visible = false,
    Active = false,
    Selectable = false,
    ZIndex = 25,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, fpsHud)
new("UIStroke", { Color = Color3.fromRGB(92, 102, 136), Thickness = 1, Transparency = 0.55 }, fpsHud)
new("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5), PaddingLeft = UDim.new(0, 9), PaddingRight = UDim.new(0, 9), }, fpsHud)
fit = function()
    local screen = gui.AbsoluteSize
    if screen.X <= 0 or screen.Y <= 0 then return end
    local baseMain = math.clamp(math.min((screen.X - 24) / MAIN_W, (screen.Y - 24) / MAIN_H), 0.42, 1)
    mainScale.Scale = math.clamp(baseMain * (State.uiScaleMain or 1.1), 0.3, 2.0)
    place(main, main.Position.X.Offset, main.Position.Y.Offset)
    place(Fx.UI.mini, Fx.UI.mini.Position.X.Offset, Fx.UI.mini.Position.Y.Offset)
end
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
fit()

-- Tự động mở khóa chuột khi mở bảng UI (hỗ trợ game khóa góc nhìn thứ nhất / kẹt ShiftLock)
Fx.UI.modalUnlockBtn = new("TextButton", {
    Name = "KatoModalUnlock",
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.fromOffset(0, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Text = "",
    Active = false,
    Selectable = false,
    Modal = true,
    Visible = main and main.Visible or false,
    ZIndex = 0,
}, main)
Fx.UI.savedMouseBehavior = nil
Fx.UI.savedMouseIcon = nil
Fx.UI.wasMouseUnlockActive = false
if State.unlockMouse == nil then State.unlockMouse = false end

Fx.UI.syncShiftLockPassthrough = function()
    local panelOpen = (main ~= nil and main.Visible == true)
    local shouldUnlock = panelOpen and (State.unlockMouse == true)
    if Fx.UI.modalUnlockBtn then
        Fx.UI.modalUnlockBtn.Visible = shouldUnlock
    end
    if panelOpen then
        if shouldUnlock then
            Fx.UI.wasMouseUnlockActive = true
            if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
                pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
            end
            if not UserInputService.MouseIconEnabled then
                pcall(function() UserInputService.MouseIconEnabled = true end)
            end
        elseif Fx.UI.wasMouseUnlockActive then
            Fx.UI.wasMouseUnlockActive = false
            pcall(function()
                if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
                    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                end
                if not UserInputService.MouseIconEnabled then
                    UserInputService.MouseIconEnabled = true
                end
            end)
        end
        if main then main.Active = true end
        if titleBar then titleBar.Active = true end
        if Fx.UI.mini then Fx.UI.mini.Active = true end
        if scroll then
            scroll.Active = true
            scroll.ScrollingEnabled = true
        end
        if rightPanel then
            rightPanel.Active = true
            rightPanel.ScrollingEnabled = true
        end
        if gui then
            if not Fx.UI.cachedActiveCtrls then
                Fx.UI.cachedActiveCtrls = {}
                for _, inst in ipairs(gui:GetDescendants()) do
                    if inst ~= Fx.UI.modalUnlockBtn and (inst:IsA("TextButton") or inst:IsA("TextBox")) then
                        Fx.UI.cachedActiveCtrls[#Fx.UI.cachedActiveCtrls + 1] = inst
                    end
                end
            end
            for _, inst in ipairs(Fx.UI.cachedActiveCtrls) do
                if inst and inst.Parent then inst.Active = true end
            end
        end
        return
    end
    Fx.UI.savedMouseBehavior = nil
    Fx.UI.savedMouseIcon = nil
    if Fx.UI.wasMouseUnlockActive then
        Fx.UI.wasMouseUnlockActive = false
        pcall(function()
            if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
                UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            end
            if not UserInputService.MouseIconEnabled then
                UserInputService.MouseIconEnabled = true
            end
        end)
    end
    local locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
    local allow = not locked
    if Fx.UI.mini then Fx.UI.mini.Active = allow end
    if scroll then
        scroll.Active = allow
        scroll.ScrollingEnabled = allow
    end
    if rightPanel then
        rightPanel.Active = allow
        rightPanel.ScrollingEnabled = allow
    end
end
track(main:GetPropertyChangedSignal("Visible"):Connect(Fx.UI.syncShiftLockPassthrough))
track(UserInputService:GetPropertyChangedSignal("MouseBehavior"):Connect(Fx.UI.syncShiftLockPassthrough))
track(RunService.RenderStepped:Connect(function()
    if not alive or not main or not main.Visible or not (State.unlockMouse == true) then return end
    if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
        pcall(function() UserInputService.MouseBehavior = Enum.MouseBehavior.Default end)
    end
    if not UserInputService.MouseIconEnabled then
        pcall(function() UserInputService.MouseIconEnabled = true end)
    end
end))
Fx.UI.syncShiftLockPassthrough()
track(UserInputService.InputBegan:Connect(function(input)
    if not alive then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if UserInputService:GetFocusedTextBox() then return end
    local k = input.KeyCode
    if Fx.UI.rebindingKey then
        if k ~= Enum.KeyCode.Escape and k ~= Enum.KeyCode.Unknown then
            CONFIG.KEYS[Fx.UI.rebindingKey] = k
            if Fx.UI.saveKeybinds then pcall(Fx.UI.saveKeybinds) end
        end
        Fx.UI.rebindingKey = nil
        if refreshUI then pcall(refreshUI) end
        return
    end
    if k == CONFIG.KEYS.Toggle then
        actToggle()
    elseif k == CONFIG.KEYS.Mode then
        actMode()
    elseif k == CONFIG.KEYS.Hide then
        actHide()
    elseif k == CONFIG.KEYS.Scenery and State.mode == "Scenery" then
        actSceneryCycle()
    elseif k == CONFIG.KEYS.Lock and State.mode == "Combat" then
        actLock()
    elseif k == CONFIG.KEYS.Future then
        actFuture()
    elseif k == CONFIG.KEYS.Reset then
        actReset()
    elseif k == CONFIG.KEYS.UnlockMouse then
        if Fx.UI.actToggleMouseUnlock then Fx.UI.actToggleMouseUnlock() end
    end
end))

Fx.UI.GREEN, Fx.UI.RED, Fx.UI.YELLOW, Fx.UI.BLUE, Fx.UI.CYAN, Fx.UI.ORANGE = "#4ade80", "#f87171", "#fbbf24", "#93c5fd", "#38bdf8", "#fb923c"
local function col(hex, text) return ('<font color="%s">%s</font>'):format(hex, text) end

Fx.UI.countAdded = function()
    local n = 0
    if Fx.bloom then n = n + 1 end
    if Fx.cc then n = n + 1 end
    if Fx.rays then n = n + 1 end
    if Fx.dof and Fx.dof.Enabled then n = n + 1 end
    if Fx.atm and Fx.atmOwn then n = n + 1 end
    return n
end

Fx.UI.syncStepList = function(list, active, modeName)
    for idx, def in ipairs(list) do
        local y = 80 + (idx - 1) * 38
        if def.rowBg then def.rowBg.Visible = active end
        def.label.Visible = active
        def.btnMinus.Visible = active
        def.box.Visible = active
        def.btnPlus.Visible = active
        if active then
            if def.rowBg then def.rowBg.Position = UDim2.fromOffset(10, y) end
            def.label.Position = UDim2.fromOffset(20, y + 2)
            def.btnMinus.Position = UDim2.fromOffset(214, y + 3)
            def.box.Position = UDim2.fromOffset(258, y + 3)
            def.btnPlus.Position = UDim2.fromOffset(356, y + 3)
            if not def.box:IsFocused() then
                local val = (def.field == "bright") and getEffectiveBright(State[modeName]) or State[modeName][def.field]
                local txt = def.fmt:format(val)
                if def.box.Text ~= txt then def.box.Text = txt end
            end
        end
    end
end
refreshStats = function()
    if not alive then return end
    local combat = State.mode == "Combat"
    local fpsColor = State.fps >= 30 and Fx.UI.GREEN or (State.fps >= 15 and Fx.UI.YELLOW or Fx.UI.RED)
    local pingColor = State.ping <= 90 and Fx.UI.GREEN or (State.ping <= 180 and Fx.UI.YELLOW or Fx.UI.RED)
    if fpsHud then
        fpsHud.Visible = State.hidden
        if State.hidden then
            local modeDisp = combat and "Combat" or ("Scenery 4K (Cấp " .. tostring(State.Scenery.scenery) .. ")")
            local nextHud = ("FPS: %s  |  Ping: %s\nChế Độ: %s\nRAM: %s"):format(
                col(fpsColor, ("%.0f"):format(State.fps)),
                col(pingColor, ("%d ms"):format(State.ping)),
                col(Fx.UI.BLUE, modeDisp),
                col(Fx.UI.CYAN, ("%d MB"):format(State.ram))
            )
            if nextHud ~= Fx.lastHudText then
                Fx.lastHudText = nextHud
                fpsHud.Text = nextHud
            end
        end
    end
    if State.hidden then return end
    local modeText
    if combat then
        modeText = col(Fx.UI.GREEN, "Combat") .. "  |  Khóa sáng: " .. (State.Combat.lock and col(Fx.UI.GREEN, "ON") or col(Fx.UI.RED, "OFF"))
    else
        modeText = col(Fx.UI.GREEN, ("Scenery %d (%s)"):format(State.Scenery.scenery, SCENERY_NAMES[State.Scenery.scenery]))
    end
    if main and not main.Visible then return end
    if Fx.lblAiStatus then
        if not State.enabled then
            Fx.lblAiStatus.Text = "DLSS 5 AI: Đang tắt script"
        elseif not State.dlss5 then
            Fx.lblAiStatus.Text = "DLSS 5 AI: OFF (Bật DLSS 5 để AI can thiệp có hồn hơn)"
        elseif not State.dlss5AiAuto then
            local pName = State.dlss5Preset or "Default"
            local mTxt = (Fx.aiMapType == "Dark" and "Map Tối") or (Fx.aiMapType == "Bright" and "Map Sáng") or "Map Chuẩn"
            Fx.lblAiStatus.Text = ("DLSS 5 AI: Đang chỉnh có hồn (%s · %s) | Auto: OFF"):format(pName, mTxt)
        else
            local envTxt = (Fx.aiSubmerged or 0) > 0.5 and "Dưới nước"
                or ((Fx.dlss5Indoor or 0) >= 0.5 and "Trong nhà"
                or ((Fx.aiWater or 0) > 0.5 and "Mặt nước"
                or ((Fx.aiBrightSurface or 0) > 0.5 and "Tuyết/Cát"
                or ((Fx.aiFoliage or 0) > 0.5 and "Cây cỏ" or "Ngoài trời"))))
            local mapTxt = (Fx.aiMapType == "Dark" and "Map Tối") or (Fx.aiMapType == "Bright" and "Map Sáng") or "Map Chuẩn"
            local fpsPct = math.floor(((Fx.dlss5FpsScale or 1) * 100) + 0.5)
            Fx.lblAiStatus.Text = ("AI Thích ứng: %s | %s | RT-GI %s | FPS %d%%"):format(mapTxt, envTxt, State.dlss5RayTrace and "ON" or "OFF", fpsPct)
        end
    end
    local statusText = State.enabled and col(Fx.UI.GREEN, "ĐANG BẬT") or col(Fx.UI.RED, "ĐANG TẮT")
    local accountDays = tonumber(LocalPlayer.AccountAge) or 0
    local inGameAge = formatInGameAge()
    local nextInfo = table.concat({
        "Game: " .. col(Fx.UI.BLUE, State.gameName),
        "Tài khoản: " .. col(Fx.UI.BLUE, "@" .. LocalPlayer.Name),
        "Tuổi TK: " .. col(Fx.UI.YELLOW, accountDays .. " ngày") .. "  |  Trong game: " .. col(Fx.UI.ORANGE, inGameAge),
        "Script: " .. statusText .. "  |  Chế độ: " .. modeText,
    }, "\n")
    if nextInfo ~= Fx.lastInfoText then
        Fx.lastInfoText = nextInfo
        Fx.UI.lblInfo.Text = nextInfo
    end
    local extraStat = combat and ("Chiêu đã xử lý: " .. col(Fx.UI.BLUE, State.skills)) or ("Chất lượng: " .. col(Fx.UI.GREEN, "4K Ultra"))
    local selectedFpsLine = State.fpsCustomActive and State.customFps
        and ("FPS đã chọn: " .. col(Fx.UI.GREEN, tostring(State.customFps) .. "(ON)"))
        or ("FPS đã chọn: " .. col(Fx.UI.YELLOW, "OFF (theo game)"))
    if Fx.UI.kpiFpsVal then
        Fx.UI.kpiFpsVal.Text = ("%.0f"):format(State.fps)
        Fx.UI.kpiFpsVal.TextColor3 = State.fps >= 30 and Color3.fromRGB(74, 222, 128) or (State.fps >= 15 and Color3.fromRGB(251, 191, 36) or Color3.fromRGB(248, 113, 113))
    end
    if Fx.UI.miniHudLbl and Fx.UI.miniHud and Fx.UI.miniHud.Visible then
        local _lk = (State.fxNoir and "Noir") or (State.fxPastel and "Pastel") or (State.fxAnime and "Anime") or (State.fxCinema4K and "4K") or (State.fxCrispHDR and "HDR+") or (State.fxCyberNeon and "Neon") or (State.fxGoldenHour and "Vàng") or (State.fxSoftCinema and "Dịu") or "Gốc"
        local _fpsNow = (State.fps and State.fps > 1) and State.fps or 60
        Fx.UI.miniHudLbl.Text = ("%.0f FPS • %s • %s • %d%%"):format(_fpsNow, State.mode or "Combat", _lk, math.floor((State.masterIntensity or 1.0) * 100 + 0.5))
    end
    if Fx.UI.kpiPingVal then
        Fx.UI.kpiPingVal.Text = ("%d"):format(State.ping)
        Fx.UI.kpiPingVal.TextColor3 = State.ping <= 90 and Color3.fromRGB(74, 222, 128) or (State.ping <= 180 and Color3.fromRGB(251, 191, 36) or Color3.fromRGB(248, 113, 113))
    end
    if Fx.UI.kpiRamVal then
        Fx.UI.kpiRamVal.Text = ("%d"):format(State.ram)
    end
    local nextPerfText = table.concat({
        selectedFpsLine,
        ("Đã sửa: %s  |  Tăng: %s  |  Giảm: %s"):format(
            col(Fx.UI.BLUE, Count.changed), col(Fx.UI.GREEN, Count.up), col(Fx.UI.RED, Count.down)),
        ("Đã thêm: %s  |  %s"):format(col(Fx.UI.BLUE, Fx.UI.countAdded()), extraStat),
        "Hoàng hôn: " .. (
            not activeCfg().features.sunset and col(Fx.UI.RED, "OFF")
            or SunsetScan.scanning and col(Fx.UI.YELLOW, ("Đang quét (%d/%ds)..."):format(math.min(SunsetScan.duration, math.floor(SunsetScan.elapsed)), SunsetScan.duration))
            or (SunsetScan.tier == 1 and col(Fx.UI.YELLOW, "Cấp 1 • Mốc Cố Định"))
            or (SunsetScan.tier == 2 and col(Fx.UI.GREEN, "Cấp 2 • Thời Gian Thực"))
            or col(Fx.UI.BLUE, "Đang chờ quét...")
        ),
    }, "\n")
    if nextPerfText ~= Fx.lastPerfText then
        Fx.lastPerfText = nextPerfText
        Fx.UI.lblPerfSum.Text = nextPerfText
    end
    local nextRescanText = SunsetScan.scanning and "Đang quét..." or "Quét hoàng hôn"
    if nextRescanText ~= Fx.lastRescanText then
        Fx.lastRescanText = nextRescanText
        Fx.UI.btnRescanSunset.Text = nextRescanText
        Fx.UI.btnRescanSunset.BackgroundColor3 = SunsetScan.scanning and C.reset or C.sel
    end
end
refreshUI = function()
    if not alive then return end
    if VisualUp then pcall(VisualUp.step) end
            pcall(refreshStats)
    if State.hidden then return end
    local combat = State.mode == "Combat"
    local savedFlash = tick() < State.saveStatusUntil
    local toggleKeyLabel = (CONFIG.KEYS.Toggle == Enum.KeyCode.LeftControl) and "LeftCtrl" or CONFIG.KEYS.Toggle.Name
    Fx.UI.btnPower.Text = "Shader: " .. (State.enabled and "ĐANG BẬT" or "ĐANG TẮT") .. " (" .. toggleKeyLabel .. ")"
    Fx.UI.btnPower.BackgroundColor3 = State.enabled and C.onSolid or C.off
    Fx.UI.btnMode.Text = (combat and "Combat" or "Scenery 4K") .. " (" .. CONFIG.KEYS.Mode.Name .. ")"
    Fx.UI.btnMode.BackgroundColor3 = C.sel
    Fx.UI.btnLock.Visible = combat
    setSwitchVisual(Fx.UI.btnLock, State.Combat.lock, C.onSolid)
    Fx.UI.sceneTrack.Visible = not combat
    for i, b in ipairs(Fx.UI.sceneButtons) do
        b.Visible = not combat
        b.Text = "Cấp " .. i .. (i == 1 and (" (" .. CONFIG.KEYS.Scenery.Name .. ")") or "")
        b.BackgroundColor3 = (not combat and State.Scenery.scenery == i) and C.sel or C.btnMuted
        b.TextColor3 = (not combat and State.Scenery.scenery == i) and C.selText or C.sub
    end
    Fx.UI.btnReset.Text = "RESET đã sửa (" .. Fx.UI.shortKeyName(CONFIG.KEYS.Reset) .. ")"
    if Fx.UI.btnHideCtrl then Fx.UI.btnHideCtrl.Text = "Ẩn bảng (" .. Fx.UI.shortKeyName(CONFIG.KEYS.Hide) .. ")" end
    if Fx.UI.btnFuture then
        local fl = Fx.UI.btnFuture:FindFirstChildOfClass("TextLabel")
        if fl then fl.Text = "Ánh sáng Future (" .. Fx.UI.shortKeyName(CONFIG.KEYS.Future) .. ")" end
    end
    for kName, kb in pairs(Fx.UI.hkBtns) do
        local isWait = (Fx.UI.rebindingKey == kName)
        kb.Text = isWait and "Nhấn phím..." or Fx.UI.shortKeyName(CONFIG.KEYS[kName])
        kb.BackgroundColor3 = isWait and Color3.fromRGB(118, 72, 20) or C.row
        kb.TextColor3 = isWait and Color3.fromRGB(255, 224, 150) or C.gold
    end
    Fx.UI.btnSaveGfx.Text = savedFlash and "Đã lưu đồ họa ✓" or "Lưu đồ họa"
    Fx.UI.btnSaveGfx.BackgroundColor3 = savedFlash and C.onSolid or C.save
    setSwitchVisual(Fx.UI.btnAutoLoad, State.autoLoad, C.onSolid)
    if Fx.UI and Fx.UI.btnAutoLoadGame then
        setSwitchVisual(Fx.UI.btnAutoLoadGame, State.autoLoadGame, C.selStroke)
        local gl = Fx.UI.btnAutoLoadGame:FindFirstChildOfClass("TextLabel")
        if gl then
            if State.autoLoadGame and Fx.UI.autoLoadGameStatus == "OK" then
                gl.Text = "Auto Load Game ✓"
            elseif State.autoLoadGame and Fx.UI.autoLoadGameStatus == "Thiếu file" then
                gl.Text = "Thiếu file script"
            elseif State.autoLoadGame and Fx.UI.autoLoadGameStatus == "Bị chặn" then
                gl.Text = "Autoexec bị chặn"
            else
                gl.Text = "Auto Load Game"
            end
        end
    end
    setSwitchVisual(Fx.UI.btnSafeSky, State.safeSky, C.resetStroke)
    if Fx.UI.lblAutoScan then Fx.UI.lblAutoScan.Text = AutoScan.summary end
    if Fx.UI.lblAutoScanBadge then
        Fx.UI.lblAutoScanBadge.Text = AutoScan.scanning and "Đang quét..." or (AutoScan.applied and ("● " .. AutoScan.profileName) or AutoScan.profileName)
        Fx.UI.lblAutoScanBadge.BackgroundColor3 = AutoScan.scanning and Color3.fromRGB(118, 72, 20) or (AutoScan.applied and Color3.fromRGB(20, 68, 54) or Color3.fromRGB(26, 36, 56))
        Fx.UI.lblAutoScanBadge.TextColor3 = AutoScan.scanning and Color3.fromRGB(255, 224, 178) or (AutoScan.applied and Color3.fromRGB(134, 239, 172) or Color3.fromRGB(147, 197, 253))
    end
    if Fx.UI.autoScanToneBtns then
        for i, b in ipairs(Fx.UI.autoScanToneBtns) do
            local on = (AutoScan.toneIdx == i)
            b.BackgroundColor3 = on and (AutoScan.toneColors[i] or C.sel) or C.btnMuted
            b.TextColor3 = on and Color3.fromRGB(255, 255, 255) or C.sub
        end
    end
    if Fx.UI.btnAutoScanRun then
        Fx.UI.btnAutoScanRun.Text = AutoScan.scanning and "Đang quét..." or "Quét & Tự chỉnh Game"
        Fx.UI.btnAutoScanRun.BackgroundColor3 = AutoScan.scanning and C.reset or C.on
    end
    if Fx.UI.btnAutoScanRevert then
        local hasBak = AutoScan.backup ~= nil
        Fx.UI.btnAutoScanRevert.BackgroundColor3 = hasBak and C.off or Color3.fromRGB(36, 40, 52)
        Fx.UI.btnAutoScanRevert.TextTransparency = hasBak and 0 or 0.5
        Fx.UI.btnAutoScanRevert.Active = hasBak
    end
    if Fx.UI and Fx.UI.btnAutoScanDrop and Fx.UI.autoScanDropFrame then
        local dropOpen = Fx.UI.autoScanDropOpen and true or false
        Fx.UI.autoScanDropFrame.Visible = dropOpen
        Fx.UI.btnAutoScanDrop.Text = dropOpen and "▲" or "▼"
        Fx.UI.btnAutoScanDrop.BackgroundColor3 = dropOpen and C.sel or C.btnMuted
        Fx.UI.btnAutoScanDrop.TextColor3 = dropOpen and C.selText or C.text
        local curKey = (AutoScan.applied and (AutoScan.activeKey or (AutoScan.lastMetrics and AutoScan.lastMetrics.aiKey))) or nil
        for i, pDef in ipairs(Fx.UI.autoScanProfiles) do
            local b = Fx.UI.autoScanDropBtns[i]
            if b then
                local isSel = (curKey == pDef.key)
                b.BackgroundColor3 = isSel and C.sel or C.btn
                b.TextColor3 = isSel and C.selText or C.sub
                b.Text = isSel and ("  ✓ " .. pDef.label .. "   [ON]") or ("    " .. pDef.label .. "   [OFF]")
            end
        end
        local targetScanH = dropOpen and (192 + #Fx.UI.autoScanProfiles * 26 + 8) or 188
        local targetScanSize = UDim2.new(1, 0, 0, targetScanH)
        if Fx.UI.cardAutoScan.Size ~= targetScanSize then Fx.UI.cardAutoScan.Size = targetScanSize end
    end
    if Fx.UI.lblAdjustMode then
        Fx.UI.lblAdjustMode.Text = combat and "Đang ở: COMBAT" or ("SCENERY 4K • Cấp " .. tostring(State.Scenery.scenery))
        Fx.UI.lblAdjustMode.TextColor3 = combat and Color3.fromRGB(254, 205, 211) or Color3.fromRGB(167, 243, 208)
    end
    for i, b in ipairs(Fx.UI.adjSceneBtns) do
        b.Visible = not combat
        b.BackgroundColor3 = (not combat and State.Scenery.scenery == i) and C.sel or C.btnMuted
        b.TextColor3 = (not combat and State.Scenery.scenery == i) and C.selText or C.sub
        syncBtnAccent(b, b.BackgroundColor3)
    end
    if Fx.UI.btnAdjSwitch then
        Fx.UI.btnAdjSwitch.Text = combat and "→ Scenery" or "→ Combat"
    end
    Fx.UI.syncStepList(Fx.UI.combatStepDefs, combat, "Combat")
    Fx.UI.syncStepList(Fx.UI.sceneryStepDefs, not combat, "Scenery")
    local activeRows = combat and #Fx.UI.combatStepDefs or #Fx.UI.sceneryStepDefs
    local targetAdjustSize = UDim2.new(1, 0, 0, 88 + activeRows * 38)
    if Fx.UI.cardAdjust.Size ~= targetAdjustSize then Fx.UI.cardAdjust.Size = targetAdjustSize end
    for _, d in ipairs(Fx.UI.combatToggles) do
        d.button.Visible = combat
        if combat then
            setSwitchVisual(d.button, State.Combat.features[d.key], C.onSolid)
        end
    end
    for _, d in ipairs(Fx.UI.sceneryToggles) do
        d.button.Visible = not combat
        if not combat then
            setSwitchVisual(d.button, State.Scenery.features[d.key], C.onSolid)
        end
    end
    local curF = activeCfg().features
    Fx.UI.btnWarmSunFixed.Visible = true
    Fx.UI.btnBlueMoonFixed.Visible = true
    setSwitchVisual(Fx.UI.btnWarmSunFixed, curF.warmSunFixed, C.resetStroke)
    setSwitchVisual(Fx.UI.btnBlueMoonFixed, curF.blueMoonFixed, C.selStroke)
    if Fx.UI.btnMouseUnlock then
        Fx.UI.cardMouseUnlock.Visible = (Fx.UI.activeMainTab == "Home" or Fx.UI.activeMainTab == "All" or Fx.UI.activeMainTab == nil)
        Fx.UI.btnMouseUnlock.Visible = true
        local ml = Fx.UI.btnMouseUnlock:FindFirstChild("SwitchLabel")
        if ml then ml.Text = "Mở khóa chuột (" .. Fx.UI.shortKeyName(CONFIG.KEYS.UnlockMouse) .. ")" end
        setSwitchVisual(Fx.UI.btnMouseUnlock, State.unlockMouse == true, C.selStroke)
    end
    setSwitchVisual(Fx.UI.btnFuture, State.future, C.onSolid)
    if Fx.UI.btnUltraFuture then setSwitchVisual(Fx.UI.btnUltraFuture, State.ultraFuture, Color3.fromRGB(244, 114, 182)) end
    setSwitchVisual(Fx.UI.btnFxGolden, State.fxGoldenHour, C.resetStroke)
    setSwitchVisual(Fx.UI.btnFxNeon, State.fxCyberNeon, Color3.fromRGB(168, 85, 247))
    setSwitchVisual(Fx.UI.btnFxSoft, State.fxSoftCinema, Color3.fromRGB(251, 191, 36))
    setSwitchVisual(Fx.UI.btnFxHdr, State.fxCrispHDR, Color3.fromRGB(56, 189, 248))
    if Fx.UI.btnFxCinema4K then setSwitchVisual(Fx.UI.btnFxCinema4K, State.fxCinema4K, Color3.fromRGB(52, 211, 153)) end
    if Fx.UI.btnFxAnime then setSwitchVisual(Fx.UI.btnFxAnime, State.fxAnime, Color3.fromRGB(96, 165, 250)) end
    if Fx.UI.btnFxPastel then setSwitchVisual(Fx.UI.btnFxPastel, State.fxPastel, Color3.fromRGB(244, 114, 182)) end
    if Fx.UI.btnFxNoir then setSwitchVisual(Fx.UI.btnFxNoir, State.fxNoir, Color3.fromRGB(168, 178, 196)) end
    if Fx.UI.lblMasterPct then Fx.UI.lblMasterPct.Text = ("%d%%"):format(math.floor((State.masterIntensity or 1.0) * 100 + 0.5)) end
    if Fx.UI.btnFlashGuard then setSwitchVisual(Fx.UI.btnFlashGuard, State.skillFlashGuard, C.onSolid) end
    if Fx.UI.btnMiniHud then setSwitchVisual(Fx.UI.btnMiniHud, State.showMiniHud, C.selStroke) end
    if Fx.UI.btnCloudPack then Fx.UI.btnCloudPack.Text = "Mây trời: " .. (State.cloudPack or "Tự động") end
    if Fx.UI.btnWater3D then setSwitchVisual(Fx.UI.btnWater3D, State.waterEnhance, Color3.fromRGB(56, 189, 248)) end
    if Fx.UI.btnShowSun then setSwitchVisual(Fx.UI.btnShowSun, State.showSun ~= false, C.gold) end
    if Fx.UI.btnShowMoon then setSwitchVisual(Fx.UI.btnShowMoon, State.showMoon ~= false, Color3.fromRGB(147, 197, 253)) end
    if Fx.UI.btnFxAutumn then setSwitchVisual(Fx.UI.btnFxAutumn, State.fxAutumn == true, Color3.fromRGB(245, 158, 11)) end
    if Fx.UI.btnFxOcean then setSwitchVisual(Fx.UI.btnFxOcean, State.fxOceanBlue == true, Color3.fromRGB(34, 211, 238)) end
    if Fx.UI.btnSharpBoost then setSwitchVisual(Fx.UI.btnSharpBoost, State.sharpBoost == true, C.onSolid) end
    if Fx.UI.btnNightBright then setSwitchVisual(Fx.UI.btnNightBright, State.nightBright == true, C.gold) end
    if Fx.UI.miniHudLbl then
        local _lk = (State.fxNoir and "Noir") or (State.fxPastel and "Pastel") or (State.fxAnime and "Anime") or (State.fxCinema4K and "4K") or (State.fxCrispHDR and "HDR+") or (State.fxCyberNeon and "Neon") or (State.fxGoldenHour and "Vàng") or (State.fxSoftCinema and "Dịu") or "Gốc"
        Fx.UI.miniHudLbl.Text = ("%d FPS • %s • %s • %d%%"):format(math.floor((State.fps or 0) + 0.5), State.mode or "Combat", _lk, math.floor((State.masterIntensity or 1.0) * 100 + 0.5))
    end
    if Fx.UI.btnCompareOrig then
        if State.enabled and Fx.UI.compareOrigOn then Fx.UI.compareOrigOn = false end
        Fx.UI.btnCompareOrig.Text = (not State.enabled and Fx.UI.compareOrigOn) and "Bật lại Shader" or "Xem gốc"
    end
    setSwitchVisual(Fx.btnDlss5, State.dlss5, C.selStroke)
    Fx.btnDlss5Preset.Text = "Preset: " .. (State.dlss5Preset or "Default")
    Fx.btnDlss5Preset.BackgroundColor3 = State.dlss5 and C.sel or C.btnMuted
    setSwitchVisual(Fx.btnDlss5Mat, State.dlss5Material, C.onSolid)
    setSwitchVisual(Fx.btnDlss5PbrReal, State.dlss5PbrReal, C.onSolid)
    setSwitchVisual(Fx.btnDlss5FullRef, State.dlss5FullReflect, C.selStroke)
    setSwitchVisual(Fx.btnDlss5RT, State.dlss5RayTrace, C.selStroke)
    setSwitchVisual(Fx.btnAiParticles, State.aiParticles, C.onSolid)
    setSwitchVisual(Fx.btnAiRim, State.aiRimLight, C.onSolid)
    setSwitchVisual(Fx.btnDlss5AiAuto, State.dlss5AiAuto, C.selStroke)
    setSwitchVisual(Fx.btnEcoReal, State.ecoReal, C.onSolid)
    setSwitchVisual(Fx.btnSightsee, State.sightsee, C.selStroke)
    setSwitchVisual(Fx.btnEcoCombat, State.ecoCombat, C.onSolid)
    setSwitchVisual(Fx.btnDlss5Light, State.dlss5Lighting, C.onSolid)
    if not Fx.dlss5Box:IsFocused() then Fx.dlss5Box.Text = ("%.2f"):format(State.dlss5Strength or 0.75) end
    if not Fx.UI.fpsCustomBox:IsFocused() then
        if State.fpsCustomActive and State.customFps then
            Fx.UI.fpsCustomBox.Text = tostring(State.customFps) .. " FPS"
        else
            Fx.UI.fpsCustomBox.Text = "Tùy chỉnh"
        end
    end
    for idx, b in ipairs(Fx.UI.fpsPresetButtons) do
        b.Visible = Fx.UI.fpsDropdownOpen
        local val = CONFIG.FPS_PRESETS[idx]
        b.BackgroundColor3 = (State.fpsCustomActive and State.customFps == val) and C.sel or C.btn
    end
    local targetStatsSize = UDim2.new(1, 0, 0, Fx.UI.fpsDropdownOpen and (196 + #CONFIG.FPS_PRESETS * 28) or 194)
    if Fx.UI.cardStats.Size ~= targetStatsSize then Fx.UI.cardStats.Size = targetStatsSize end
    if headerStatusPill and headerStatusDot and headerStatusLbl then
        headerStatusPill.BackgroundColor3 = State.enabled and C.onSoft or C.offSoft
        headerStatusDot.BackgroundColor3 = State.enabled and Color3.fromRGB(52, 211, 153) or Color3.fromRGB(248, 113, 113)
        headerStatusLbl.Text = State.enabled and "ĐANG BẬT" or "ĐANG TẮT"
        headerStatusLbl.TextColor3 = State.enabled and Color3.fromRGB(167, 243, 208) or Color3.fromRGB(254, 202, 202)
        local hst = headerStatusPill:FindFirstChildOfClass("UIStroke")
        if hst then hst.Color = State.enabled and Color3.fromRGB(52, 211, 153) or Color3.fromRGB(248, 113, 113) end
    end
    if sideModeLbl then
        local _mTxt = combat and "Combat" or ("Scenery C" .. tostring(State.Scenery.scenery))
        local _sTxt = State.enabled and "Bật" or "Tắt"
        sideModeLbl.Text = _mTxt .. " • " .. _sTxt
        sideModeLbl.TextColor3 = State.enabled and C.text or C.offText
    end
    if sideGameLbl then
        local _gName = tostring(State.gameName or "")
        if _gName == "" or string.lower(_gName) == "ugc" or string.lower(_gName) == "game" then
            _gName = (Info and Info.gameName and tostring(Info.gameName) ~= "" and string.lower(tostring(Info.gameName)) ~= "ugc") and tostring(Info.gameName) or "Roblox"
        end
        sideGameLbl.Text = _gName
    end
    if sideDlssLbl then
        sideDlssLbl.Text = State.dlss5 and ("DLSS: " .. (State.dlss5Preset or "Balance")) or "DLSS: Tắt"
        sideDlssLbl.TextColor3 = State.dlss5 and C.selStroke or C.dim
    end
    if sideAiLbl then
        sideAiLbl.Text = AutoScan.applied and ("AI: " .. (AutoScan.profileName or "Đã tối ưu")) or "AI: Chưa quét"
    end
    if sideFpsLbl then
        sideFpsLbl.Text = (State.fpsCustomActive and State.customFps) and ("FPS: " .. tostring(State.customFps) .. " mục tiêu") or "FPS: Mặc định"
    end
    Fx.UI.btnGfxMode.Text = "Graphics Mode: " .. (State.robloxGfxAuto and "Automatic" or "Manual")
    Fx.UI.btnGfxMode.BackgroundColor3 = State.robloxGfxAuto and C.sel or C.on
    Fx.UI.gfxLevelLbl.Text = State.robloxGfxAuto and "Auto" or (tostring(State.robloxGfxLevel) .. " / 10")
    if Fx.UI.mainSizeLbl then Fx.UI.mainSizeLbl.Text = ("%d%%"):format(math.floor((State.uiScaleMain or 1.1) * 100 + 0.5)) end
    if Fx.UI.btnDynTod then setSwitchVisual(Fx.UI.btnDynTod, State.dynamicTod, C.onSolid) end
    if Fx.UI.btnRimDof then setSwitchVisual(Fx.UI.btnRimDof, State.rimDof, C.onSolid) end
    if Fx.UI.btnSmartWater then setSwitchVisual(Fx.UI.btnSmartWater, State.smartWater, C.onSolid) end
    if Fx.UI.btnExpGuard then setSwitchVisual(Fx.UI.btnExpGuard, State.exposureGuard, C.onSolid) end
    if Fx.UI.btnSunRays then setSwitchVisual(Fx.UI.btnSunRays, State.smartSunRays, C.onSolid) end
    if Fx.UI.btnPbrPolish then setSwitchVisual(Fx.UI.btnPbrPolish, State.pbrPolish, C.onSolid) end
    if Fx.UI.btnAerialMist then setSwitchVisual(Fx.UI.btnAerialMist, State.aerialMist, C.onSolid) end
    if Fx.UI.btnVignette then setSwitchVisual(Fx.UI.btnVignette, State.cinematicVignette, C.onSolid) end
    if Fx.UI.btnProGradeOn then setSwitchVisual(Fx.UI.btnProGradeOn, State.proGradeOn, C.onSolid) end
    if Fx.UI.btnLockClock then setSwitchVisual(Fx.UI.btnLockClock, State.lockClockTime, C.onSolid) end
    if Fx.UI.btnProFovOn then setSwitchVisual(Fx.UI.btnProFovOn, State.proFovOn, C.onSolid) end
    if Fx.UI.btnLetterbox then setSwitchVisual(Fx.UI.btnLetterbox, State.letterboxOn, C.onSolid) end
    if Fx.UI.btnFilmGrain then setSwitchVisual(Fx.UI.btnFilmGrain, State.filmGrain, C.onSolid) end
    if Fx.UI.btnMotionBlur then setSwitchVisual(Fx.UI.btnMotionBlur, State.motionBlurOn, C.onSolid) end
    if Fx.UI.btnVolClouds then setSwitchVisual(Fx.UI.btnVolClouds, State.volClouds, C.onSolid) end
    if Fx.UI.btnStormLightning then setSwitchVisual(Fx.UI.btnStormLightning, State.stormLightning, C.onSolid) end
    if Fx.UI.btnAutumnLeaves then setSwitchVisual(Fx.UI.btnAutumnLeaves, State.autumnLeaves, C.onSolid) end
    if Fx.UI.btnWarmLantern then setSwitchVisual(Fx.UI.btnWarmLantern, State.warmLantern, C.onSolid) end
    if Fx.UI.btnChromatic then setSwitchVisual(Fx.UI.btnChromatic, State.chromaticOn, C.onSolid) end
    if Fx.UI.btnFreecam then setSwitchVisual(Fx.UI.btnFreecam, State.freecamOn, C.onSolid) end
    if Fx.UI.btnCleanPlayers then setSwitchVisual(Fx.UI.btnCleanPlayers, State.cleanPlayers, C.onSolid) end
    if Fx.UI.btnHideCoreGui then setSwitchVisual(Fx.UI.btnHideCoreGui, State.hideCoreGui, C.onSolid) end
    if Fx.UI.btnAutoRealTime then setSwitchVisual(Fx.UI.btnAutoRealTime, State.autoRealTimeCombo, C.onSolid) end
    if VisualUp.updateProStatusBar then pcall(VisualUp.updateProStatusBar) end
    if VisualUp.splitBtns then
        for id, b in pairs(VisualUp.splitBtns) do
            b.BackgroundColor3 = (State.splitTone == id and id ~= "") and C.sel or C.btn
        end
    end
    if VisualUp.weatherBtns then
        for id, b in pairs(VisualUp.weatherBtns) do
            b.BackgroundColor3 = (State.weatherType == id) and C.sel or C.btn
        end
    end
    if VisualUp.lutBtns then
        for id, b in pairs(VisualUp.lutBtns) do
            b.BackgroundColor3 = (State.lookLut == id and id ~= "") and C.sel or C.btn
        end
    end
    if VisualUp and VisualUp.moodBtns then
        for id, b in pairs(VisualUp.moodBtns) do
            b.BackgroundColor3 = (State.moodPack == id) and C.sel or C.btn
        end
    end
    -- Sync action button border accents (switches are styled by setSwitchVisual)
    local accentButtons = {
        Fx.UI.btnPower, Fx.UI.btnMode, Fx.UI.btnReset, Fx.UI.btnSaveGfx, Fx.UI.btnAutoScanRun, Fx.UI.btnAutoScanRevert,
        Fx.btnDlss5Preset, Fx.UI.btnGfxMode,
    }
    for _, b in ipairs(accentButtons) do
        if b then syncBtnAccent(b, b.BackgroundColor3) end
    end
    for _, b in ipairs(Fx.UI.sceneButtons) do syncBtnAccent(b, b.BackgroundColor3) end
end

Fx.UI.loopToken = 0
startMainLoop = function()
    Fx.UI.loopToken = Fx.UI.loopToken + 1
    local myToken = Fx.UI.loopToken
    task.spawn(function()
        local tickCount = 0
        while alive and myToken == Fx.UI.loopToken do
            lastLoopBeat = os.clock()
            task.wait(0.8)
            if not alive then break end
            tickCount = tickCount + 1
            if State.enabled and (not State.safeSky) and not (State.mode == "Combat" and State.Combat.lock) then
                local curB = tonumber(Lighting.Brightness)
                local curC = Lighting.ClockTime
                local curA = Lighting.Ambient
                local ambDrift = Fx.lastAppliedAmb and curA and (math.abs(curA.R - Fx.lastAppliedAmb.R) + math.abs(curA.G - Fx.lastAppliedAmb.G) + math.abs(curA.B - Fx.lastAppliedAmb.B)) > 0.26
                if (os.clock() - (Fx.lastAutoApply or 0) >= 1.2) and (
                    (Fx.lastAppliedBright and curB and math.abs(curB - Fx.lastAppliedBright) > 0.55)
                    or ambDrift
                    or (Fx.lastAppliedClock and math.abs(curC - Fx.lastAppliedClock) >= 0.50)
                ) then
                    Fx.lastAutoApply = os.clock()
                    pcall(applyAll, false)
                end
            end
            if State.enabled and (not State.safeSky) and (State.future or State.ultraFuture or (State.dlss5 and State.dlss5Lighting)) and tickCount % 45 == 0 then
                pcall(applyTech)
                if (State.future or State.ultraFuture) and Fx.applyFutureMapLights then task.spawn(function() pcall(Fx.applyFutureMapLights) end) end
            end
            if State.enabled and State.dlss5 and State.dlss5Lighting then
                if State.dlss5AiAuto then
                    if tickCount % 5 == 0 then
                        local okP, changed = pcall(Fx.dlss5Probe, (State.mode == "Combat") and 42 or 38)
                        if okP and changed then
                            Fx.lastAutoApply = os.clock()
                            pcall(applyAll, false)
                            if VisualUp then VisualUp.dirty = true; pcall(VisualUp.composeLighting, true) end
                        end
                    end
                    if tickCount % 16 == 0 then pcall(Fx.updateLocalLightShadows); if Fx.enforceAllShadows then pcall(Fx.enforceAllShadows, false) end end
                end
            end
            if VisualUp and State.enabled then pcall(VisualUp.step) end
            pcall(refreshStats)
            lastLoopBeat = os.clock()
        end
    end)
end
startMainLoop()
task.spawn(function()
    while alive do
        if State.enabled and VisualUp and (State.weatherType ~= "" or State.autumnLeaves or State.warmLantern) then
            if State.weatherType ~= "" then pcall(VisualUp.updateWeatherPos) end
            if State.autumnLeaves then pcall(VisualUp.updateAutumnPos) end
            if State.warmLantern then pcall(VisualUp.updateLanternPos) end
            task.wait(0.08)
        else
            task.wait(0.5)
        end
    end
end)
ENV.Kato_Shader = { Destroy = destroy, State = State }
ENV._KatoAutoLoadJob = tostring(game.PlaceId or 0) .. ":" .. tostring(game.JobId or "")
syncRobloxGraphicsFromGame()
loadGraphicsSettings()
if fit then pcall(fit) end
task.delay(0.35, function() if alive and fit then pcall(fit) end end)
if Fx.UI and Fx.UI.loadPlaceProfile then pcall(Fx.UI.loadPlaceProfile) end
if Fx.UI and Fx.UI.loadKeybinds then pcall(Fx.UI.loadKeybinds) end
if (State.autoLoad or State.autoLoadGame) then pcall(queueAutoLoad, true) end
if State.autoLoadGame and Fx.UI and Fx.UI.syncAutoLoadGame then pcall(Fx.UI.syncAutoLoadGame) end
setEnabled(State.desiredEnabled)
if VisualUp then
    if State.dynamicTod then pcall(VisualUp.applyDynamicTod) end
    if State.rimDof then pcall(VisualUp.applyRimDof, true) end
    if State.smartWater then pcall(VisualUp.applySmartWater, true) end
    if State.exposureGuard then pcall(VisualUp.applyExposureGuard) end
    if State.smartSunRays then pcall(VisualUp.applySmartSunRays, true) end
    if State.pbrPolish then pcall(VisualUp.applyPbrPolish, true) end
    if State.aerialMist then pcall(VisualUp.applyAerialMist, true) end
    if State.cinematicVignette then pcall(VisualUp.applyCinematicVignette, true) end
    if State.proGradeOn then pcall(VisualUp.applyProGrade) end
    if State.lockClockTime then pcall(VisualUp.applyProClock) end
    if State.proFovOn then pcall(VisualUp.applyProFov) end
    if State.weatherType ~= "" then pcall(VisualUp.applyWeather, State.weatherType) end
    if State.lookLut ~= "" then pcall(VisualUp.applyLookLut, State.lookLut) end
    if State.filmGrain then pcall(VisualUp.applyFilmGrain, true) end
    if State.letterboxOn then pcall(VisualUp.applyLetterbox, true) end
    if State.volClouds then pcall(VisualUp.applyVolClouds, true) end
    if State.autumnLeaves then pcall(VisualUp.applyAutumnLeaves, true) end
    if State.warmLantern then pcall(VisualUp.applyWarmLantern, true) end
    if State.splitTone ~= "" then pcall(VisualUp.applySplitTone, State.splitTone) end
    if (State.proClarity or 0) > 0.01 then pcall(VisualUp.applyClarity) end
    if State.chromaticOn then pcall(VisualUp.applyChromatic, true) end
    if State.cleanPlayers then pcall(VisualUp.applyCleanPlayers, true) end
    if State.hideCoreGui then pcall(VisualUp.applyHideCoreGui, true) end
    if State.autoRealTimeCombo then pcall(VisualUp.checkRealTimeCombo, true) end
    if State.moodPack and #State.moodPack > 0 then pcall(VisualUp.applyMoodPack, State.moodPack) end
end
if State.enabled and Fx.enforceAllShadows then pcall(Fx.enforceAllShadows, true) end
pcall(refreshUI)
