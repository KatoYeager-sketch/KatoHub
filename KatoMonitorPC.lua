-- Lưu ý: Script này do Kato (ý tưởng, thiết kế & kiểm thử) cùng Gemini, Claude và ChatGPT (viết code & sửa lỗi) hợp tác thực hiện.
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
        Reset       = Enum.KeyCode.U,
        UnlockMouse = Enum.KeyCode.F4,
        Rejoin      = Enum.KeyCode.Home,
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
        BUDGET = 48,
        SWEEP_BUDGET = 64,
        FRAME_TIME_BUDGET = 0.0014,
        LOW_FPS_BUDGET = 0.00035,
        FAINT = 0.3,
        FAINT_RADIUS = 150,
        INCLUDE_PLAYERS = true,
        INCLUDE_SELF = false,
        ENFORCE_SECONDS = 30,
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
local _acctId = tostring((LocalPlayer and LocalPlayer.UserId) or 0)
CONFIG.SAVE_FILE = "KatoMonitorAFK_Config_" .. _acctId .. ".json"
local _cfgEnvKey = "BF_Monitor_SavedConfig_" .. _acctId

local alive = true
local connections = {}
local function track(c) connections[#connections + 1] = c; return c end

local HAS_FPSCAP = (typeof(setfpscap) == "function")

if ENV.BF_OrigFps == nil then
    local ok, v = pcall(function() return getfpscap() end)
    local nv = ok and tonumber(v) or nil
    ENV.BF_OrigFps = (nv and nv >= 0) and nv or 0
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
    fullBright = false,
    noFog = false,
    noSound = false,
    stopFarAnim = false,
    render3dTheme = "BLACK",
    unlockMouse = false,
    level = CONFIG.DEFAULT_LEVEL,
    fpsMode = CONFIG.DEFAULT_FPS_MODE,
    customFps = CONFIG.DEFAULT_CUSTOM,
    levels = copyLevels(),
    counts = { L1 = 0, L2 = 0, L3 = 0 },
    freed = { L1 = 0, L2 = 0, L3 = 0 },
    lastClean = {},
    uiHidden = false,
    hideMap = false,
    ramNotify = true,
    mode = "Lite",
    liteLevel = 1,
    modeSettings = {
        Combat = { lowGfx = false, graySky = false },
        Scenery = { lowGfx = false, graySky = false },
        Universal = { lowGfx = false, graySky = false },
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
    uiScaleMain = 1.2,
}

local Clean = { active = false, level = nil, base = 0, gain = 0, before = 0, start = 0, nextAllowed = 0, autoHudBase = nil, autoHudFreed = 0 }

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
    elseif f > 0 and f < 30 then s = 0.5
    elseif f > 0 and f < 45 then s = 0.85 end
    if os.clock() < (LowGfx.settleUntil or 0) then s = s * 0.6 end
    return s
end
LowGfx.GraySkyOrig = {}
LowGfx.GrayAtmOrig = {}
LowGfx.GrayCloudsOrig = {}
LowGfx.GrayCreatedSky = nil
LowGfx.GrayCreatedAtm = nil
LowGfx.GrayLightOrig = nil
LowGfx.grayUpdating = false
LowGfx.graySkyAssetUrl = nil
CONFIG.GRAY_SKY_PNG_B64 = "iVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAIAAACQkWg2AAAAGUlEQVR4nGOMiU9hIAUwkaR6VMOohiGlAQCg5wE/MpQzQAAAAABJRU5ErkJggg=="

local function getGraySkyAsset()
    if LowGfx.graySkyAssetUrl ~= nil then return LowGfx.graySkyAssetUrl end
    local assetFn = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset)
    if assetFn and type(writefile) == "function" then
        local fileName = "KatoGraySky16.png"
        local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        local data = string.gsub(CONFIG.GRAY_SKY_PNG_B64, "[^" .. b .. "=]", "")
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
            LowGfx.graySkyAssetUrl = url
            return LowGfx.graySkyAssetUrl
        end
    end
    LowGfx.graySkyAssetUrl = ""
    return ""
end

CONFIG.EFFECT = {
    ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true,
    Sparkles = true, PointLight = true, SpotLight = true, SurfaceLight = true, Highlight = true, Explosion = true,
}
CONFIG.STRIP = {
    Decal = { "Transparency", 1 },
    Texture = { "Transparency", 1 },
    SurfaceAppearance = { "Parent", nil },
    Shirt = { "ShirtTemplate", "" },
    Pants = { "PantsTemplate", "" },
    ShirtGraphic = { "Graphic", "" },
    MaterialVariant = { "Parent", nil },
}

CONFIG.BOSS_NAMES = {
    "leviathan", "seabeast", "sea beast", "terror shark", "terrorshark",
    "piranha", "ship", "ghost ship", "kracken", "kraken", "boss",
    "boar", "crab", "raid", "titan", "giant", "dragon", "guardian",
    "champion", "elite", "awakened", "lair", "dungeon", "worldboss",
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
        for _, kw in ipairs(CONFIG.BOSS_NAMES) do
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
    if tonumber(n) == nil then return end
    local num = math.floor(tonumber(n))
    local val = (num <= 0) and 0 or math.clamp(num, CONFIG.CUSTOM_MIN, CONFIG.CUSTOM_MAX)
    if typeof(setfpscap) == "function" then pcall(setfpscap, val); return end
    if typeof(set_fps_cap) == "function" then pcall(set_fps_cap, val); return end
    if typeof(setfps) == "function" then pcall(setfps, val); return end
end

local function targetFps()
    if State.fpsMode == "DEFAULT" then return ENV.BF_OrigFps end
    if State.fpsMode == "CUSTOM" then return State.customFps end
    return CONFIG.FPS_MODES[State.fpsMode]
end

LowGfx.fpsRampToken = 0
LowGfx.lastAppliedFps = nil
local function applyFps(force, silent)
    if not silent then
        local nowC = os.clock()
        LowGfx.settleUntil = math.max(LowGfx.settleUntil or 0, nowC + 0.08)
        LowGfx.fpsRampToken = (LowGfx.fpsRampToken or 0) + 1
    end
    if State.fpsMode == "DEFAULT" then
        -- Mac dinh: tra quyen dieu khien FPS lai cho Roblox
        if not LowGfx.fpsModified and not force then return end
        LowGfx.fpsModified = false
        local defFps = (not ENV.BF_OrigFps or ENV.BF_OrigFps <= 0) and 0 or ENV.BF_OrigFps
        if force or LowGfx.lastAppliedFps ~= defFps then
            LowGfx.lastAppliedFps = defFps
            setFpsCap(defFps)
        end
        return
    end
    local tgt = targetFps()
    if not tgt or tgt <= 0 then return end
    -- Che do FPS chon trong bang (LOW / SUPER / CUSTOM): ep truc tiep thay cho Roblox
    LowGfx.fpsModified = true
    if force or LowGfx.lastAppliedFps ~= tgt then
        LowGfx.lastAppliedFps = tgt
        setFpsCap(tgt)
    end
end

local function setFpsMode(mode)
    State.fpsMode = mode
    applyFps(true, false)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

local function setRender3D(v)
    State.render3d = v and true or false
    pcall(function() RunService:Set3dRenderingEnabled(State.render3d) end)
    if LowGfx.syncOverlay3D then pcall(LowGfx.syncOverlay3D) end
end

LowGfx.CustomSkyObj = nil
LowGfx.CustomSkyHiddenSkies = {}
LowGfx.CustomSkyHiddenClouds = {}
LowGfx.CustomSkyAtmOrig = {}
LowGfx.CustomSkyAppliedTex = setmetatable({}, { __mode = "k" })
LowGfx.CustomSkyLockConns = {}
LowGfx.CustomSkyLockedObjs = setmetatable({}, { __mode = "k" })
LowGfx.CustomSkyNightOrig = nil
LowGfx.CustomSkyLastCt = nil
LowGfx.CustomSkyChildConn = nil
LowGfx.CustomSkyClockConn = nil
LowGfx.CustomSkyTerrainConn = nil
LowGfx.CustomSkyCachedTerrain = nil
LowGfx.CustomSkyBusy = false
LowGfx.CustomSkyColorTop = Color3.fromRGB(146, 150, 156)
LowGfx.CustomSkyColorBot = Color3.fromRGB(122, 126, 132)
LowGfx.CustomSkyNightT = 0
LowGfx.CustomSkyKeyframes = {
    { h = 0,  top = Color3.fromRGB(16, 18, 24),    bot = Color3.fromRGB(12, 14, 20),    n = 1.00 },
    { h = 5,  top = Color3.fromRGB(28, 31, 38),    bot = Color3.fromRGB(20, 22, 28),    n = 0.88 },
    { h = 7,  top = Color3.fromRGB(108, 112, 118), bot = Color3.fromRGB(88, 92, 98),    n = 0.18 },
    { h = 12, top = Color3.fromRGB(146, 150, 156), bot = Color3.fromRGB(122, 126, 132), n = 0.00 },
    { h = 17, top = Color3.fromRGB(102, 106, 112), bot = Color3.fromRGB(82, 86, 92),    n = 0.22 },
    { h = 19, top = Color3.fromRGB(28, 30, 38),    bot = Color3.fromRGB(18, 20, 26),    n = 0.86 },
    { h = 24, top = Color3.fromRGB(16, 18, 24),    bot = Color3.fromRGB(12, 14, 20),    n = 1.00 },
}

local function sampleCustomSkyAtTime(ct)
    local h = (ct or 12) % 24
    local kf = LowGfx.CustomSkyKeyframes
    for i = 1, #kf - 1 do
        local a, b = kf[i], kf[i + 1]
        if h >= a.h and h <= b.h then
            local t = (h - a.h) / (b.h - a.h)
            return a.top:Lerp(b.top, t), a.bot:Lerp(b.bot, t), a.n + (b.n - a.n) * t
        end
    end
    return kf[1].top, kf[1].bot, kf[1].n
end

local function skyColDiff(a, b)
    return math.abs(a.R - b.R) > 0.008 or math.abs(a.G - b.G) > 0.008 or math.abs(a.B - b.B) > 0.008
end

local function restoreCustomNightBoost()
    if LowGfx.CustomSkyNightOrig then
        local orig = LowGfx.CustomSkyNightOrig
        pcall(function()
            Lighting.Ambient = orig.Ambient
            Lighting.OutdoorAmbient = orig.OutdoorAmbient
            Lighting.ExposureCompensation = orig.ExposureCompensation
            Lighting.ColorShift_Top = orig.ColorShift_Top
            Lighting.ColorShift_Bottom = orig.ColorShift_Bottom
        end)
        LowGfx.CustomSkyNightOrig = nil
    end
end

local function lockSkyInstance(ch, tex, faces)
    if not ch or not ch.Parent or LowGfx.CustomSkyLockedObjs[ch] then return end
    LowGfx.CustomSkyLockedObjs[ch] = true
    local function reapply()
        if not alive or not State.graySky or LowGfx.CustomSkyBusy or not ch.Parent then return end
        LowGfx.CustomSkyBusy = true
        pcall(function()
            if ch:IsA("Sky") then
                if ch.CelestialBodiesShown then ch.CelestialBodiesShown = false end
                if ch.StarCount ~= 0 then ch.StarCount = 0 end
                if ch.SunTextureId ~= "" then ch.SunTextureId = "" end
                if ch.MoonTextureId ~= "" then ch.MoonTextureId = "" end
                local targetTex = (tex ~= "") and tex or ""
                for _, f in ipairs(faces) do
                    if ch[f] ~= targetTex then ch[f] = targetTex end
                end
            elseif ch:IsA("Atmosphere") then
                if tex ~= "" then
                    if ch.Density ~= 0 then ch.Density = 0 end
                    if ch.Haze ~= 0 then ch.Haze = 0 end
                    if ch.Glare ~= 0 then ch.Glare = 0 end
                    if ch.Offset ~= 0 then ch.Offset = 0 end
                else
                    if ch.Density ~= 0.65 then ch.Density = 0.65 end
                    if ch.Haze ~= 3.0 then ch.Haze = 3.0 end
                    if ch.Glare ~= 0 then ch.Glare = 0 end
                    if ch.Offset ~= 0 then ch.Offset = 0 end
                    ch.Color = LowGfx.CustomSkyColorTop
                    ch.Decay = LowGfx.CustomSkyColorBot
                end
            elseif ch:IsA("Clouds") then
                if ch.Enabled then ch.Enabled = false end
            end
        end)
        LowGfx.CustomSkyBusy = false
    end
    if ch:IsA("Sky") then
        for _, prop in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "CelestialBodiesShown", "StarCount", "SunTextureId", "MoonTextureId" }) do
            local ok, sig = pcall(ch.GetPropertyChangedSignal, ch, prop)
            if ok and sig then
                LowGfx.CustomSkyLockConns[#LowGfx.CustomSkyLockConns + 1] = sig:Connect(reapply)
            end
        end
    elseif ch:IsA("Atmosphere") then
        for _, prop in ipairs({ "Density", "Haze", "Glare", "Offset" }) do
            local ok, sig = pcall(ch.GetPropertyChangedSignal, ch, prop)
            if ok and sig then
                LowGfx.CustomSkyLockConns[#LowGfx.CustomSkyLockConns + 1] = sig:Connect(reapply)
            end
        end
    elseif ch:IsA("Clouds") then
        local ok, sig = pcall(ch.GetPropertyChangedSignal, ch, "Enabled")
        if ok and sig then
            LowGfx.CustomSkyLockConns[#LowGfx.CustomSkyLockConns + 1] = sig:Connect(reapply)
        end
    end
end

local function applySingleSkyObj(ch, tex, faces)
    if not ch or not ch.Parent then return end
    LowGfx.CustomSkyBusy = true
    if ch:IsA("Sky") and ch ~= LowGfx.CustomSkyObj then
        if not LowGfx.CustomSkyHiddenSkies[ch] then
            local orig = {}
            for _, prop in ipairs({ "CelestialBodiesShown", "StarCount", "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp", "SunTextureId", "MoonTextureId" }) do
                local ok, val = pcall(function() return ch[prop] end)
                if ok then orig[prop] = val end
            end
            LowGfx.CustomSkyHiddenSkies[ch] = orig
        end
        pcall(function()
            ch.CelestialBodiesShown = false
            ch.StarCount = 0
            ch.SunTextureId = ""
            ch.MoonTextureId = ""
            if tex ~= "" then
                for _, f in ipairs(faces) do ch[f] = tex end
                LowGfx.CustomSkyAppliedTex[ch] = ch.SkyboxBk
            else
                for _, f in ipairs(faces) do ch[f] = "" end
            end
        end)
        lockSkyInstance(ch, tex, faces)
    elseif ch:IsA("Atmosphere") then
        if not LowGfx.CustomSkyAtmOrig[ch] then
            local orig = {}
            for _, prop in ipairs({ "Density", "Haze", "Glare", "Offset", "Color", "Decay" }) do
                local ok, val = pcall(function() return ch[prop] end)
                if ok then orig[prop] = val end
            end
            LowGfx.CustomSkyAtmOrig[ch] = orig
        end
        pcall(function()
            if tex ~= "" then
                ch.Density = 0
                ch.Haze = 0
                ch.Glare = 0
                ch.Offset = 0
            else
                ch.Density = 0.65
                ch.Haze = 3.0
                ch.Glare = 0
                ch.Offset = 0
                ch.Color = LowGfx.CustomSkyColorTop
                ch.Decay = LowGfx.CustomSkyColorBot
            end
        end)
        lockSkyInstance(ch, tex, faces)
    elseif ch:IsA("Clouds") then
        if LowGfx.CustomSkyHiddenClouds[ch] == nil then
            local ok, en = pcall(function() return ch.Enabled end)
            if ok then LowGfx.CustomSkyHiddenClouds[ch] = en end
        end
        pcall(function() ch.Enabled = false end)
        lockSkyInstance(ch, tex, faces)
    end
    LowGfx.CustomSkyBusy = false
end

local function stripOnlySkyObjects()
    local tex = getGraySkyAsset()
    local faces = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
    local hasOtherSky = false
    for _, ch in ipairs(Lighting:GetChildren()) do
        if ch:IsA("Sky") and ch ~= LowGfx.CustomSkyObj then
            hasOtherSky = true
            applySingleSkyObj(ch, tex, faces)
        elseif ch:IsA("Atmosphere") then
            applySingleSkyObj(ch, tex, faces)
        end
    end
    if not hasOtherSky and (not LowGfx.CustomSkyObj or not LowGfx.CustomSkyObj.Parent) then
        local s = Instance.new("Sky")
        s.Name = "KatoOnlySky"
        s.CelestialBodiesShown = false
        s.StarCount = 0
        s.SunTextureId = ""
        s.MoonTextureId = ""
        if tex ~= "" then
            for _, f in ipairs(faces) do pcall(function() s[f] = tex end) end
        end
        s.Parent = Lighting
        LowGfx.CustomSkyObj = s
        lockSkyInstance(s, tex, faces)
    end
    local terrain = LowGfx.CustomSkyCachedTerrain
    if not terrain or not terrain.Parent then
        terrain = workspace:FindFirstChildOfClass("Terrain")
        LowGfx.CustomSkyCachedTerrain = terrain
    end
    if terrain then
        for _, c in ipairs(terrain:GetChildren()) do
            if c:IsA("Clouds") then applySingleSkyObj(c, tex, faces) end
        end
    end
end

local function updateCustomSkyDayNight(force)
    if LowGfx.CustomSkyBusy then return end
    local ok, ct = pcall(function() return Lighting.ClockTime end)
    if ok and type(ct) == "number" then
        ct = ct % 24
        if not force and LowGfx.CustomSkyLastCt and math.abs(ct - LowGfx.CustomSkyLastCt) < 0.01 then
            return
        end
        LowGfx.CustomSkyLastCt = ct
        LowGfx.CustomSkyColorTop, LowGfx.CustomSkyColorBot, LowGfx.CustomSkyNightT = sampleCustomSkyAtTime(ct)
    end
    if not LowGfx.CustomSkyNightOrig then
        pcall(function()
            LowGfx.CustomSkyNightOrig = {
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                ExposureCompensation = Lighting.ExposureCompensation,
                ColorShift_Top = Lighting.ColorShift_Top,
                ColorShift_Bottom = Lighting.ColorShift_Bottom,
            }
        end)
    end
    local orig = LowGfx.CustomSkyNightOrig
    local cTop, cBot, nightT = LowGfx.CustomSkyColorTop, LowGfx.CustomSkyColorBot, LowGfx.CustomSkyNightT or 0
    LowGfx.CustomSkyBusy = true
    pcall(function()
        if skyColDiff(Lighting.ColorShift_Top, cTop) then Lighting.ColorShift_Top = cTop end
        if skyColDiff(Lighting.ColorShift_Bottom, cBot) then Lighting.ColorShift_Bottom = cBot end
        if orig and nightT > 0.05 then
            local tAmb = Color3.new(
                math.max(orig.Ambient.R, (125 / 255) * nightT),
                math.max(orig.Ambient.G, (128 / 255) * nightT),
                math.max(orig.Ambient.B, (136 / 255) * nightT)
            )
            local tOut = Color3.new(
                math.max(orig.OutdoorAmbient.R, (150 / 255) * nightT),
                math.max(orig.OutdoorAmbient.G, (154 / 255) * nightT),
                math.max(orig.OutdoorAmbient.B, (162 / 255) * nightT)
            )
            local tExp = math.clamp(math.max(orig.ExposureCompensation, 0.2 * nightT), orig.ExposureCompensation, 0.45)
            if skyColDiff(Lighting.Ambient, tAmb) then Lighting.Ambient = tAmb end
            if skyColDiff(Lighting.OutdoorAmbient, tOut) then Lighting.OutdoorAmbient = tOut end
            if math.abs(Lighting.ExposureCompensation - tExp) > 0.01 then Lighting.ExposureCompensation = tExp end
        elseif orig and force then
            Lighting.Ambient = orig.Ambient
            Lighting.OutdoorAmbient = orig.OutdoorAmbient
            Lighting.ExposureCompensation = orig.ExposureCompensation
        end
    end)
    LowGfx.CustomSkyBusy = false
end

local function clearGrayConns()
    pcall(function() RunService:UnbindFromRenderStep("KatoGraySkyLock") end)
    pcall(function() RunService:UnbindFromRenderStep("KatoCustomGraySkyStep") end)
    if LowGfx.CustomSkyChildConn then
        pcall(function() LowGfx.CustomSkyChildConn:Disconnect() end)
        LowGfx.CustomSkyChildConn = nil
    end
    if LowGfx.CustomSkyClockConn then
        pcall(function() LowGfx.CustomSkyClockConn:Disconnect() end)
        LowGfx.CustomSkyClockConn = nil
    end
    if LowGfx.CustomSkyTerrainConn then
        pcall(function() LowGfx.CustomSkyTerrainConn:Disconnect() end)
        LowGfx.CustomSkyTerrainConn = nil
    end
    for _, c in ipairs(LowGfx.CustomSkyLockConns or {}) do
        pcall(function() c:Disconnect() end)
    end
    LowGfx.CustomSkyLockConns = {}
    LowGfx.CustomSkyLockedObjs = setmetatable({}, { __mode = "k" })
    for _, c in ipairs(LowGfx.GrayConns or {}) do
        pcall(function() c:Disconnect() end)
    end
    LowGfx.GrayConns = {}
end

local function destroyCustomGraySky()
    clearGrayConns()
    restoreCustomNightBoost()
    if LowGfx.CustomSkyObj then
        pcall(function() LowGfx.CustomSkyObj:Destroy() end)
        LowGfx.CustomSkyObj = nil
    end
    for _, child in ipairs(Lighting:GetChildren()) do
        if child.Name == "KatoOnlySky" then
            pcall(function() child:Destroy() end)
        end
    end
    for sky, orig in pairs(LowGfx.CustomSkyHiddenSkies) do
        if sky and sky.Parent then
            for k, v in pairs(orig) do
                pcall(function() sky[k] = v end)
            end
        end
    end
    LowGfx.CustomSkyHiddenSkies = {}
    LowGfx.CustomSkyAppliedTex = setmetatable({}, { __mode = "k" })
    for atm, orig in pairs(LowGfx.CustomSkyAtmOrig) do
        if atm and atm.Parent then
            for k, v in pairs(orig) do
                pcall(function() atm[k] = v end)
            end
        end
    end
    LowGfx.CustomSkyAtmOrig = {}
    for cl, en in pairs(LowGfx.CustomSkyHiddenClouds) do
        if cl and cl.Parent then
            pcall(function() cl.Enabled = en end)
        end
    end
    LowGfx.CustomSkyHiddenClouds = {}
    LowGfx.CustomSkyLastCt = nil
end

local function buildCustomGraySky()
    destroyCustomGraySky()
    local tex = getGraySkyAsset()
    local faces = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
    pcall(stripOnlySkyObjects)
    pcall(updateCustomSkyDayNight, true)
    LowGfx.CustomSkyChildConn = Lighting.ChildAdded:Connect(function(ch)
        if not alive or not State.graySky then return end
        if ch:IsA("Sky") or ch:IsA("Atmosphere") then
            pcall(applySingleSkyObj, ch, tex, faces)
        end
    end)
    local terrain = LowGfx.CustomSkyCachedTerrain or workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        LowGfx.CustomSkyTerrainConn = terrain.ChildAdded:Connect(function(ch)
            if not alive or not State.graySky then return end
            if ch:IsA("Clouds") then
                pcall(applySingleSkyObj, ch, tex, faces)
            end
        end)
    end
    LowGfx.CustomSkyClockConn = Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
        if not alive or not State.graySky then return end
        pcall(updateCustomSkyDayNight, false)
    end)
    return true
end
local enforceGraySkyObjects

local function restoreAllGraySky()
    destroyCustomGraySky()
end

enforceGraySkyObjects = function()
    if not State.graySky then return end
    pcall(stripOnlySkyObjects)
    pcall(updateCustomSkyDayNight, true)
end

local function setGraySky(on)
    State.graySky = on and true or false
    if State.modeSettings and State.modeSettings[State.mode] then
        State.modeSettings[State.mode].graySky = State.graySky
    end
    if State.graySky then
        pcall(buildCustomGraySky)
    else
        destroyCustomGraySky()
        if LowGfx.LiteActive and LowGfx.reapplyLiteEnv then
            task.defer(LowGfx.reapplyLiteEnv)
        end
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

local function currentPing()
    local ok, p = pcall(function() return LocalPlayer:GetNetworkPing() * 1000 end)
    if ok and tonumber(p) and p >= 0 then return math.floor(p + 0.5) end
    local ok2, item = pcall(function() return Stats.Network.ServerStatsItem["Data Ping"]:GetValue() end)
    if ok2 and tonumber(item) and item >= 0 then return math.floor(item + 0.5) end
    return 0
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
    if rec and same(rec.set, value) and not LowGfx.forceProp then return end
    local ok, current, hidden = readProp(obj, name)
    if not ok then return end
    if not props then
        props = {}
        Mods[obj] = props
    end
    if not rec then
        rec = { orig = current, hidden = hidden }
        props[name] = rec
    end
    if same(current, value) then
        rec.set = current
        return
    end
    if name == "Parent" and value == nil then
        DetachedMods[obj] = props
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
    local hmSaved = State.hideMap and LowGfx and LowGfx.HideMapSaved and LowGfx.HideMapSaved[obj]
    local pRec = props.Parent
    if pRec and not (hmSaved and hmSaved.Parent ~= nil) then
        if pRec.orig then
            local okDir = pcall(function() obj.Parent = pRec.orig end)
            if not okDir then
                writeProp(obj, "Parent", pRec.orig, pRec.hidden)
            end
        end
        DetachedMods[obj] = nil
    end
    for name, rec in pairs(props) do
        if name ~= "Parent" and not (hmSaved and hmSaved[name] ~= nil) then
            if name == "TextureID" or name == "TextureId" or name == "Material" or name == "MaterialVariant"
                or name == "ShirtTemplate" or name == "PantsTemplate" or name == "Graphic"
                or name == "Transparency" or name == "Reflectance" or name == "CastShadow"
                or name == "Enabled" or name == "Visible" or name == "Rate" or name == "Brightness"
                or name == "Opacity" or name == "Size" or name == "Range" or name == "Shadows"
                or name == "FillTransparency" or name == "OutlineTransparency"
                or name == "TopSurface" or name == "BottomSurface"
                or name == "FrontSurface" or name == "BackSurface"
                or name == "LeftSurface" or name == "RightSurface" then
                local okDirect = pcall(function() obj[name] = rec.orig end)
                if not okDirect then writeProp(obj, name, rec.orig, rec.hidden) end
            else
                writeProp(obj, name, rec.orig, rec.hidden)
            end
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
    LowGfx.restoreQueue, LowGfx.restoreHead, LowGfx.restoreTail = rq, 1, t
    LowGfx.restoring = t > 0
    if not LowGfx.restoring then DetachedMods = {} end
    Mods = setmetatable({}, { __mode = "k" }); Missing = setmetatable({}, { __mode = "k" }); Done = setmetatable({}, { __mode = "k" }); Counted = setmetatable({}, { __mode = "k" })
end

local function processRestoreQueue()
    if not LowGfx.restoring then return end
    local rq = LowGfx.restoreQueue
    local budgetTime = (State.fps > 0 and State.fps < 25) and 0.002 or 0.0035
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
        if n >= 250 or (n % 8 == 0 and (os.clock() - t0) >= budgetTime) then break end
    end
    if LowGfx.restoreHead > LowGfx.restoreTail then
        LowGfx.restoreQueue, LowGfx.restoreHead, LowGfx.restoreTail, LowGfx.restoring = {}, 1, 0, false
        DetachedMods = {}
    end
end

local function pruneMods()
    Missing = {}
    if #LowGfx.plasticConns > 80 then
        local aliveConns = {}
        for _, c in ipairs(LowGfx.plasticConns) do
            if c and c.Connected then aliveConns[#aliveConns + 1] = c end
        end
        LowGfx.plasticConns = aliveConns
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

CONFIG.SAVED_QUALITY_MAP = {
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

CONFIG.RENDER_QUALITY_MAP = {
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
    local savedEnum = CONFIG.SAVED_QUALITY_MAP[lvl]
    local renderEnum = CONFIG.RENDER_QUALITY_MAP[lvl]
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
    if OrigSavedQuality ~= nil then
        pcall(function()
            local ugs = UserSettings():GetService("UserGameSettings")
            if ugs and ugs.SavedQualityLevel ~= OrigSavedQuality then
                ugs.SavedQualityLevel = OrigSavedQuality
            end
        end)
    end
    local rs = renderingSettings()
    if rs then
        pcall(function()
            local target = savedAuto and Enum.QualityLevel.Automatic or OrigRenderQuality
            if target ~= nil and rs.QualityLevel ~= target then
                rs.QualityLevel = target
            end
        end)
    end
    task.delay(0.05, function()
        if not alive or LowGfx.active or myTok ~= LowGfx.gfxApplyToken then return end
        local rs2 = renderingSettings()
        if rs2 then
            pcall(function()
                local target = savedAuto and Enum.QualityLevel.Automatic or OrigRenderQuality
                if target ~= nil and rs2.QualityLevel ~= target then
                    rs2.QualityLevel = target
                end
            end)
        end
        LowGfx.gfxTouched = false
    end)
end

LowGfx.OrigEnv = nil
function LowGfx.captureOrigEnv()
    if LowGfx.OrigEnv then return end
    local snap = { Lighting = {}, Terrain = {}, Rendering = {}, Children = {} }
    for _, prop in ipairs({ "GlobalShadows", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "Brightness", "ExposureCompensation", "FogEnd", "FogStart" }) do
        if State.graySky and LowGfx.CustomSkyNightOrig and LowGfx.CustomSkyNightOrig[prop] ~= nil then
            snap.Lighting[prop] = LowGfx.CustomSkyNightOrig[prop]
        elseif State.noFog and Boost.origFog and Boost.origFog[prop] ~= nil then
            snap.Lighting[prop] = Boost.origFog[prop]
        else
            local ok, v = pcall(function() return Lighting[prop] end)
            if ok then snap.Lighting[prop] = v end
        end
    end
    local okTech, techVal, techHidden = readProp(Lighting, "Technology")
    if okTech and techVal ~= nil then
        snap.LightingTech = { val = techVal, hidden = techHidden }
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for _, prop in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency", "Decoration" }) do
            local ok, v = pcall(function() return terrain[prop] end)
            if ok then snap.Terrain[prop] = v end
        end
    end
    local function capChild(c)
        if isShaderObject(c) then return end
        if c:IsA("PostEffect") then
            snap.Children[c] = { Enabled = c.Enabled }
        elseif c:IsA("Atmosphere") then
            local go = (LowGfx.CustomSkyAtmOrig and LowGfx.CustomSkyAtmOrig[c]) or (Boost.origFogObjs and Boost.origFogObjs[c])
            if go then
                snap.Children[c] = { Density = go.Density, Haze = go.Haze, Glare = go.Glare, Offset = go.Offset, Color = go.Color, Decay = go.Decay }
            else
                snap.Children[c] = { Density = c.Density, Haze = c.Haze, Glare = c.Glare, Offset = c.Offset, Color = c.Color, Decay = c.Decay }
            end
        elseif c:IsA("Clouds") then
            local gc = LowGfx.CustomSkyHiddenClouds and LowGfx.CustomSkyHiddenClouds[c]
            local gf = Boost.origFogObjs and Boost.origFogObjs[c]
            if gc ~= nil then
                snap.Children[c] = { Enabled = gc, Cover = (gf and gf.Cover) or c.Cover, Density = (gf and gf.Density) or c.Density }
            elseif gf then
                snap.Children[c] = { Enabled = gf.Enabled, Cover = gf.Cover, Density = gf.Density }
            else
                snap.Children[c] = { Enabled = c.Enabled, Cover = c.Cover, Density = c.Density }
            end
        end
    end
    for _, c in ipairs(Lighting:GetChildren()) do pcall(capChild, c) end
    local cam = workspace.CurrentCamera
    if cam then for _, c in ipairs(cam:GetChildren()) do pcall(capChild, c) end end
    if terrain then for _, c in ipairs(terrain:GetChildren()) do pcall(capChild, c) end end
    LowGfx.OrigEnv = snap
end

function LowGfx.restoreOrigEnv()
    local snap = LowGfx.OrigEnv
    if not snap then return end
    for prop, v in pairs(snap.Lighting) do
        if not (State.graySky and (prop == "Brightness" or prop == "ExposureCompensation"))
            and not (State.noFog and (prop == "FogEnd" or prop == "FogStart")) then
            pcall(function() Lighting[prop] = v end)
        end
    end
    if snap.LightingTech then
        writeProp(Lighting, "Technology", snap.LightingTech.val, snap.LightingTech.hidden)
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        for prop, v in pairs(snap.Terrain) do
            pcall(function() terrain[prop] = v end)
        end
    end
    for obj, props in pairs(snap.Children) do
        if obj and obj.Parent then
            for prop, v in pairs(props) do
                if not ((State.graySky or State.noFog) and (obj:IsA("Atmosphere") or obj:IsA("Clouds"))) then
                    pcall(function() obj[prop] = v end)
                end
            end
        end
    end
    if not State.graySky then LowGfx.OrigEnv = nil end
end

function LowGfx.restoreEnvModsNow()
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    local cam = workspace.CurrentCamera
    for obj, props in pairs(Mods) do
        if obj == Lighting or obj == terrain or obj == LowGfx.rsRef or (obj and (obj.Parent == Lighting or obj.Parent == cam or obj.Parent == terrain)) then
            pcall(restoreOneMod, obj, props)
            Mods[obj] = nil
        end
    end
    for obj, props in pairs(LowGfx.Restoring) do
        if obj == Lighting or obj == terrain or obj == LowGfx.rsRef or (obj and (obj.Parent == Lighting or obj.Parent == cam or obj.Parent == terrain)) then
            pcall(restoreOneMod, obj, props)
            LowGfx.Restoring[obj] = nil
        end
    end
end

LowGfx.postLocks = LowGfx.postLocks or setmetatable({}, { __mode = "k" })

local function isHakiEffect(e)
    if not e then return false end
    local n = string.lower(e.Name or "")
    if n:find("ken", 1, true) ~= nil
        or n:find("haki", 1, true) ~= nil
        or n:find("instinct", 1, true) ~= nil
        or n:find("observation", 1, true) ~= nil
        or n:find("quansat", 1, true) ~= nil
        or n:find("sight", 1, true) ~= nil
        or n:find("vision", 1, true) ~= nil
        or n:find("dodge", 1, true) ~= nil then
        return true
    end
    if e.ClassName == "ColorCorrectionEffect" and (e.Parent == Lighting or e.Parent == workspace.CurrentCamera) then
        local blocked = { "skill", "fruit", "portal", "room", "control", "shadow", "venom", "gas", "poison", "acid", "gravity", "dragon", "kitsune", "dough", "spirit", "blizzard", "ice", "flash", "blind", "domain", "dark", "quake", "magma", "light" }
        for i = 1, #blocked do
            if n:find(blocked[i], 1, true) then return false end
        end
        local okTc, tc = pcall(function() return e.TintColor end)
        if okTc and tc and ((tc.G >= tc.R + 0.04 and tc.G >= tc.B + 0.03) or (tc.G > 0.72 and tc.R < 0.85)) then
            return true
        end
    end
    return false
end

local FRUIT_TINT_KEYWORDS = {
    "skill", "fruit", "portal", "room", "control", "shadow", "venom", "gas",
    "gravity", "dragon", "kitsune", "dough", "spirit", "blizzard", "ice",
    "flash", "blind", "domain", "vfx", "fx", "tint", "screen", "hit",
    "aura", "transform", "awakening", "zone", "rift", "quake", "dark",
}

local function isFruitScreenTint(e)
    if isHakiEffect(e) then return false end
    if e.Parent == workspace.CurrentCamera then return true end
    local n = string.lower(e.Name or "")
    for i = 1, #FRUIT_TINT_KEYWORDS do
        if n:find(FRUIT_TINT_KEYWORDS[i], 1, true) then return true end
    end
    local okTc, tc = pcall(function() return e.TintColor end)
    if okTc and tc then
        local mx = math.max(tc.R, tc.G, tc.B)
        local mn = math.min(tc.R, tc.G, tc.B)
        if (mx - mn) > 0.25 then return true end
    end
    local okCt, ct = pcall(function() return e.Contrast end)
    if okCt and type(ct) == "number" and math.abs(ct) > 0.35 then
        return true
    end
    return false
end

local function muteLightingChild(e)
    if isShaderObject(e) then return end
    if e:IsA("PostEffect") then
        if isShaderObject(e) or isHakiEffect(e) or e:IsA("DepthOfFieldEffect") or e:IsA("BlurEffect") then return end
        setProp(e, "Enabled", false)
        if not LowGfx.postLocks[e] then
            LowGfx.postLocks[e] = true
            boostTrack("postfx", e:GetPropertyChangedSignal("Enabled"):Connect(function()
                if alive and LowGfx.active and e.Enabled and not e:IsA("ColorCorrectionEffect") then
                    setProp(e, "Enabled", false)
                end
            end))
        end
    elseif e:IsA("Atmosphere") then
        if not State.noFog then return end
        setProp(e, "Density", 0)
        setProp(e, "Haze", 0)
        setProp(e, "Glare", 0)
        setProp(e, "Offset", 0)
    elseif e:IsA("Clouds") then
        if not State.noFog then return end
        setProp(e, "Enabled", false)
        setProp(e, "Cover", 0)
        setProp(e, "Density", 0)
    end
end

local Overlay3D = {
    gui = nil,
    bg = nil,
    card = nil,
    divider = nil,
    title = nil,
    hint = nil,
    leftLabels = {},
    rightLabels = {},
    gameName = "Đang tải...",
    startTime = os.clock(),
    lastUpdate = 0,
    normalObj = nil,
    normalMeta = nil,
    specialObj = nil,
    specialMeta = nil,
    scanned = false,
}

local function fmtCompactNum(n)
    n = tonumber(n) or 0
    local neg = n < 0
    n = math.abs(n)
    local s
    if n >= 1e15 then s = string.format("%.2fQa", n / 1e15)
    elseif n >= 1e12 then s = string.format("%.2fT", n / 1e12)
    elseif n >= 1e9 then s = string.format("%.2fB", n / 1e9)
    elseif n >= 1e6 then s = string.format("%.2fM", n / 1e6)
    elseif n >= 1e3 then s = string.format("%.2fK", n / 1e3)
    else s = tostring(math.floor(n + 0.5)) end
    s = s:gsub("%.00([KMBT])", "%1"):gsub("(%.[0-9])0([KMBT])", "%1%2")
    s = s:gsub("%.00Qa", "Qa"):gsub("(%.[0-9])0Qa", "%1Qa")
    return neg and ("-" .. s) or s
end

local function fmtSessionTime(sec)
    sec = math.max(0, math.floor(sec))
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local sc = sec % 60
    return string.format("%02d:%02d:%02d", h, m, sc)
end

local NORMAL_CUR_MATCH = {
    { keys = { "beli", "berri" }, sym = "$", colDark = Color3.fromRGB(46, 224, 118), colLight = Color3.fromRGB(20, 148, 70), name = "Beli" },
    { keys = { "yen" }, sym = "¥", colDark = Color3.fromRGB(248, 198, 60), colLight = Color3.fromRGB(178, 128, 10), name = "Yen" },
    { keys = { "gold", "coin" }, sym = "●", colDark = Color3.fromRGB(255, 208, 56), colLight = Color3.fromRGB(182, 134, 8), name = "Gold" },
    { keys = { "cash", "money", "dollar", "credit" }, sym = "$", colDark = Color3.fromRGB(46, 224, 118), colLight = Color3.fromRGB(20, 148, 70), name = "Cash" },
}

local SPECIAL_CUR_MATCH = {
    { keys = { "fragment", "frag" }, sym = "ƒ", colDark = Color3.fromRGB(186, 110, 255), colLight = Color3.fromRGB(122, 42, 205), name = "Fragments" },
    { keys = { "gem", "diamond", "ruby", "crystal" }, sym = "◆", colDark = Color3.fromRGB(70, 220, 255), colLight = Color3.fromRGB(14, 138, 185), name = "Gems" },
    { keys = { "bounty", "honor" }, sym = "⚔", colDark = Color3.fromRGB(255, 170, 62), colLight = Color3.fromRGB(190, 108, 14), name = "Bounty" },
    { keys = { "ectoplasm" }, sym = "◈", colDark = Color3.fromRGB(72, 232, 196), colLight = Color3.fromRGB(14, 152, 122), name = "Ectoplasm" },
    { keys = { "bone" }, sym = "☠", colDark = Color3.fromRGB(220, 224, 234), colLight = Color3.fromRGB(78, 84, 98), name = "Bones" },
    { keys = { "token", "shard", "soul", "candy", "point" }, sym = "★", colDark = Color3.fromRGB(195, 125, 255), colLight = Color3.fromRGB(128, 52, 205), name = "Special" },
}

local function matchCurrencyList(objName, rules)
    local low = string.lower(objName or "")
    for i = 1, #rules do
        local r = rules[i]
        for j = 1, #r.keys do
            if low:find(r.keys[j], 1, true) then
                return r
            end
        end
    end
    return nil
end

local function scanCurrencies()
    local lp = Players and Players.LocalPlayer
    if not lp then return end
    Overlay3D.normalObj, Overlay3D.normalMeta = nil, nil
    Overlay3D.specialObj, Overlay3D.specialMeta = nil, nil
    local roots = {}
    local d = lp:FindFirstChild("Data")
    if d then roots[#roots + 1] = d end
    local ls = lp:FindFirstChild("leaderstats")
    if ls then roots[#roots + 1] = ls end
    for _, root in ipairs(roots) do
        for _, ch in ipairs(root:GetChildren()) do
            if ch:IsA("IntValue") or ch:IsA("NumberValue") then
                if not Overlay3D.normalObj then
                    local m = matchCurrencyList(ch.Name, NORMAL_CUR_MATCH)
                    if m then
                        Overlay3D.normalObj = ch
                        Overlay3D.normalMeta = m
                    end
                end
                if not Overlay3D.specialObj then
                    local m = matchCurrencyList(ch.Name, SPECIAL_CUR_MATCH)
                    if m then
                        Overlay3D.specialObj = ch
                        Overlay3D.specialMeta = m
                    end
                end
            end
        end
    end
    Overlay3D.scanned = true
end

local function fetchGameNameAsync()
    task.spawn(function()
        local ok, info = pcall(function()
            return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
        end)
        if ok and type(info) == "table" and type(info.Name) == "string" and #info.Name > 0 then
            Overlay3D.gameName = info.Name
        else
            Overlay3D.gameName = game.Name or ("Place " .. tostring(game.PlaceId))
        end
    end)
end

local function ovNew(class, props, parent)
    local inst = Instance.new(class)
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
    end
    if parent then inst.Parent = parent end
    return inst
end

local function createOverlay3D()
    if Overlay3D.gui then return end
    local og = Instance.new("ScreenGui")
    og.Name = "KatoMonitor3DOverlay"
    og.IgnoreGuiInset = true
    og.ResetOnSpawn = false
        og.DisplayOrder = 990
    og.Enabled = false
    og.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    pcall(function()
        local cg = game:GetService("CoreGui")
        og.Parent = (gethui and gethui()) or cg
    end)
    if not og.Parent and Players and Players.LocalPlayer then
        og.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
    end

    local bg = ovNew("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BorderSizePixel = 0,
    }, og)

    local card = ovNew("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        Size = UDim2.fromOffset(660, 296),
        BackgroundColor3 = Color3.fromRGB(16, 18, 26),
        BorderSizePixel = 0,
    }, bg)
    ovNew("UICorner", { CornerRadius = UDim.new(0, 14) }, card)
    local stroke = ovNew("UIStroke", { Color = Color3.fromRGB(58, 66, 88), Thickness = 1.5 }, card)
    local scale = ovNew("UIScale", { Scale = 1 }, card)

    local title = ovNew("TextLabel", {
        Position = UDim2.fromOffset(24, 18),
        Size = UDim2.new(1, -48, 0, 28),
        BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold,
        TextSize = 18,
        TextColor3 = Color3.fromRGB(235, 240, 255),
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "KATO MONITOR  •  RENDER 3D OFF",
    }, card)

    local divider = ovNew("Frame", {
        Position = UDim2.new(0.54, 0, 0, 62),
        Size = UDim2.new(0, 1, 0, 180),
        BackgroundColor3 = Color3.fromRGB(60, 68, 92),
        BorderSizePixel = 0,
    }, card)

    local function mkRow(parent, x, y, w, text)
        return ovNew("TextLabel", {
            Position = UDim2.fromOffset(x, y),
            Size = UDim2.fromOffset(w, 34),
            BackgroundTransparency = 1,
            Font = Enum.Font.GothamMedium,
            TextSize = 16,
            RichText = true,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextColor3 = Color3.fromRGB(225, 232, 245),
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = text,
        }, parent)
    end

    Overlay3D.leftLabels.game    = mkRow(card, 24,  66,  338, "Game: ...")
    Overlay3D.leftLabels.account = mkRow(card, 24,  104, 338, "Tài khoản: ...")
    Overlay3D.leftLabels.time    = mkRow(card, 24,  142, 338, "Giờ chơi: 00:00:00")
    Overlay3D.leftLabels.normal  = mkRow(card, 24,  180, 338, "$: 0")
    Overlay3D.leftLabels.special = mkRow(card, 24,  218, 338, "ƒ: 0")

    Overlay3D.rightLabels.fps  = mkRow(card, 384, 66,  252, "FPS: 0")
    Overlay3D.rightLabels.ping = mkRow(card, 384, 104, 252, "Ping: 0 ms")
    Overlay3D.rightLabels.ram  = mkRow(card, 384, 142, 252, "RAM: 0 MB")
    Overlay3D.rightLabels.mode = mkRow(card, 384, 180, 252, "Chế độ: Lite")

    local hint = ovNew("TextLabel", {
        Position = UDim2.new(0, 24, 1, -30),
        Size = UDim2.new(1, -48, 0, 22),
        BackgroundTransparency = 1,
        Font = Enum.Font.Gotham,
        TextSize = 13,
        TextColor3 = Color3.fromRGB(145, 155, 180),
        TextXAlignment = Enum.TextXAlignment.Center,
        Text = "Bật lại Render 3D để tiếp tục hiển thị game",
    }, card)

    Overlay3D.gui = og
    Overlay3D.bg = bg
    Overlay3D.card = card
    Overlay3D.stroke = stroke
    Overlay3D.scale = scale
    Overlay3D.title = title
    Overlay3D.divider = divider
    Overlay3D.hint = hint
    fetchGameNameAsync()
    scanCurrencies()
end

local function updateOverlay3DTheme()
    if not Overlay3D.gui then return end
    local isWhite = (State.render3dTheme == "WHITE")
    if isWhite then
        Overlay3D.bg.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        Overlay3D.card.BackgroundColor3 = Color3.fromRGB(244, 246, 250)
        Overlay3D.stroke.Color = Color3.fromRGB(205, 212, 225)
        Overlay3D.divider.BackgroundColor3 = Color3.fromRGB(205, 212, 225)
        Overlay3D.title.TextColor3 = Color3.fromRGB(22, 28, 42)
        Overlay3D.hint.TextColor3 = Color3.fromRGB(95, 105, 128)
    else
        Overlay3D.bg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
        Overlay3D.card.BackgroundColor3 = Color3.fromRGB(16, 18, 26)
        Overlay3D.stroke.Color = Color3.fromRGB(58, 66, 88)
        Overlay3D.divider.BackgroundColor3 = Color3.fromRGB(58, 66, 88)
        Overlay3D.title.TextColor3 = Color3.fromRGB(235, 240, 255)
        Overlay3D.hint.TextColor3 = Color3.fromRGB(145, 155, 180)
    end
    local vs = Overlay3D.gui.AbsoluteSize
    if vs.X > 0 and vs.Y > 0 then
        local s = math.min(1, (vs.X - 24) / 700, (vs.Y - 24) / 310)
        Overlay3D.scale.Scale = math.max(0.45, s)
    end
end

local function updateOverlay3DData()
    if not Overlay3D.gui or not Overlay3D.gui.Enabled then return end
    if not Overlay3D.scanned or (not Overlay3D.normalObj and not Overlay3D.specialObj) then
        scanCurrencies()
    end
    local isWhite = (State.render3dTheme == "WHITE")
    local baseCol = isWhite and Color3.fromRGB(28, 34, 48) or Color3.fromRGB(228, 234, 248)
    local subHex = isWhite and "#4A5568" or "#9AA6C0"

    local lp = Players and Players.LocalPlayer
    local accName = lp and (lp.Name or "Unknown") or "Unknown"
    local dispName = lp and lp.DisplayName
    local accText = (dispName and dispName ~= accName) and (accName .. " (" .. dispName .. ")") or accName

    Overlay3D.leftLabels.game.TextColor3 = baseCol
    Overlay3D.leftLabels.account.TextColor3 = baseCol
    Overlay3D.leftLabels.time.TextColor3 = baseCol
    Overlay3D.leftLabels.game.Text = string.format('<font color="%s">Game:</font> %s', subHex, Overlay3D.gameName)
    Overlay3D.leftLabels.account.Text = string.format('<font color="%s">Tài khoản:</font> %s', subHex, accText)
    Overlay3D.leftLabels.time.Text = string.format('<font color="%s">Giờ chơi:</font> %s', subHex, fmtSessionTime(os.clock() - Overlay3D.startTime))

    if Overlay3D.normalObj and Overlay3D.normalObj.Parent and Overlay3D.normalMeta then
        local col = isWhite and Overlay3D.normalMeta.colLight or Overlay3D.normalMeta.colDark
        local val = fmtCompactNum(Overlay3D.normalObj.Value)
        Overlay3D.leftLabels.normal.TextColor3 = col
        Overlay3D.leftLabels.normal.Text = string.format("<b>%s:</b> %s", Overlay3D.normalMeta.sym, val)
    else
        Overlay3D.leftLabels.normal.TextColor3 = isWhite and Color3.fromRGB(20, 148, 70) or Color3.fromRGB(46, 224, 118)
        Overlay3D.leftLabels.normal.Text = "<b>$:</b> N/A"
    end

    if Overlay3D.specialObj and Overlay3D.specialObj.Parent and Overlay3D.specialMeta then
        local col = isWhite and Overlay3D.specialMeta.colLight or Overlay3D.specialMeta.colDark
        local val = fmtCompactNum(Overlay3D.specialObj.Value)
        Overlay3D.leftLabels.special.TextColor3 = col
        Overlay3D.leftLabels.special.Text = string.format("<b>%s:</b> %s", Overlay3D.specialMeta.sym, val)
    else
        Overlay3D.leftLabels.special.TextColor3 = isWhite and Color3.fromRGB(122, 42, 205) or Color3.fromRGB(186, 110, 255)
        Overlay3D.leftLabels.special.Text = "<b>ƒ:</b> N/A"
    end

    local pingVal = 0
    pcall(function()
        pingVal = math.floor((Stats.Network.ServerStatsItem["Data Ping"]:GetValue() or 0) + 0.5)
    end)
    local ramVal = 0
    pcall(function()
        ramVal = math.floor((readStatsRam and readStatsRam() or Stats:GetTotalMemoryUsageMb()) + 0.5)
    end)
    local fpsVal = math.floor((State.fps or 0) + 0.5)

    for _, lbl in pairs(Overlay3D.rightLabels) do lbl.TextColor3 = baseCol end
    Overlay3D.rightLabels.fps.Text  = string.format('<font color="%s">FPS:</font> <b>%d</b>', subHex, fpsVal)
    Overlay3D.rightLabels.ping.Text = string.format('<font color="%s">Ping:</font> <b>%d ms</b>', subHex, pingVal)
    Overlay3D.rightLabels.ram.Text  = string.format('<font color="%s">RAM:</font> <b>%d MB</b>', subHex, ramVal)
    Overlay3D.rightLabels.mode.Text = string.format('<font color="%s">Chế độ:</font> <b>%s</b>', subHex, (State.mode == "Universal" and "Lite X2" or tostring(State.mode)))
end

local function startOverlay3DLoop()
    if Overlay3D.loopRunning then return end
    Overlay3D.loopRunning = true
    task.spawn(function()
        while alive and Overlay3D.gui and Overlay3D.gui.Enabled do
            pcall(updateOverlay3DData)
            task.wait(0.5)
        end
        Overlay3D.loopRunning = false
    end)
end

local function syncOverlay3D()
    if not Overlay3D.gui then
        if not State.render3d then createOverlay3D() else return end
    end
    Overlay3D.gui.Enabled = not State.render3d
    if Overlay3D.gui.Enabled then
        updateOverlay3DTheme()
        updateOverlay3DData()
        startOverlay3DLoop()
    end
end

LowGfx.syncOverlay3D = syncOverlay3D

local MouseUnlock = {
    origCamMode = nil,
    origMinZoom = nil,
    bound = false,
    modalBtn = nil,
    stepName = "KatoMonitorMouseUnlock",
}

local function syncMouseUnlock()
    local shouldUnlock = alive and State.unlockMouse and (not State.uiHidden)
    local lp = Players and Players.LocalPlayer
    if shouldUnlock then
        if lp and MouseUnlock.origCamMode == nil then
            pcall(function() MouseUnlock.origCamMode = lp.CameraMode end)
            pcall(function() MouseUnlock.origMinZoom = lp.CameraMinZoomDistance end)
        end
        if MouseUnlock.modalBtn then
            MouseUnlock.modalBtn.Visible = true
        end
        if not MouseUnlock.bound then
            MouseUnlock.bound = true
            pcall(function()
                RunService:BindToRenderStep(MouseUnlock.stepName, Enum.RenderPriority.Last.Value + 50, function()
                    if not alive or not State.unlockMouse or State.uiHidden then return end
                    pcall(function()
                        if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
                            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
                        end
                        if not UserInputService.MouseIconEnabled then
                            UserInputService.MouseIconEnabled = true
                        end
                    end)
                    local pl = Players and Players.LocalPlayer
                    if pl then
                        pcall(function()
                            if pl.CameraMode == Enum.CameraMode.LockFirstPerson then
                                pl.CameraMode = Enum.CameraMode.Classic
                            end
                            if pl.CameraMinZoomDistance < 5 and MouseUnlock.origCamMode == Enum.CameraMode.LockFirstPerson then
                                pl.CameraMinZoomDistance = 5
                            end
                        end)
                    end
                end)
            end)
        end
    else
        if MouseUnlock.bound then
            MouseUnlock.bound = false
            pcall(function() RunService:UnbindFromRenderStep(MouseUnlock.stepName) end)
        end
        if MouseUnlock.modalBtn then
            MouseUnlock.modalBtn.Visible = false
        end
        if lp and MouseUnlock.origCamMode ~= nil then
            pcall(function() lp.CameraMode = MouseUnlock.origCamMode end)
            MouseUnlock.origCamMode = nil
        end
        if lp and MouseUnlock.origMinZoom ~= nil then
            pcall(function() lp.CameraMinZoomDistance = MouseUnlock.origMinZoom end)
            MouseUnlock.origMinZoom = nil
        end
    end
end

local function setMouseUnlock(on)
    State.unlockMouse = on and true or false
    syncMouseUnlock()
end
LowGfx.syncMouseUnlock = syncMouseUnlock


local Boost = {
    origBright = nil,
    origFog = nil,
    origFogObjs = setmetatable({}, { __mode = "k" }),
    origWater = nil,
    origWaterParts = setmetatable({}, { __mode = "k" }),
    origParticles = setmetatable({}, { __mode = "k" }),
    origPostFx = setmetatable({}, { __mode = "k" }),
    origGrass = nil,
    origShadowSoft = nil,
    conns = { bright = {}, fog = {}, water = {}, particles = {}, postfx = {}, grass = {} },
    locks = setmetatable({}, { __mode = "k" }),
}

local FAST_PARTICLE_CLS = {
    ParticleEmitter = true,
    Trail = true,
    Beam = true,
    Fire = true,
    Smoke = true,
    Sparkles = true,
}

local FAST_POSTFX_CLS = {
    BloomEffect = true,
    SunRaysEffect = true,
    ColorCorrectionEffect = true,
    Highlight = true,
}

local function boostClearConns(group)
    local list = Boost.conns[group]
    if not list then return end
    for i = 1, #list do
        pcall(function() list[i]:Disconnect() end)
    end
    Boost.conns[group] = {}
end

local function boostTrack(group, conn)
    if conn then
        local list = Boost.conns[group]
        if list then list[#list + 1] = conn end
    end
end

local function isCharacterDesc(obj)
    local lp = Players and Players.LocalPlayer
    local lchar = lp and lp.Character
    local cur = obj.Parent
    while cur and cur ~= workspace do
        if cur == lchar then return true end
        if cur.ClassName == "Model" and cur:FindFirstChildOfClass("Humanoid") then return true end
        cur = cur.Parent
    end
    return false
end

local function isWaterPart(obj)
    local cls = obj.ClassName
    if cls ~= "Part" and cls ~= "MeshPart" and cls ~= "WedgePart" and cls ~= "CornerWedgePart" and cls ~= "UnionOperation" then
        return false
    end
    if obj.Material == Enum.Material.Water then return true end
    local n = string.lower(obj.Name or "")
    if n == "sea" or n:find("water", 1, true) or n:find("ocean", 1, true) or n:find("river", 1, true) or n:find("lake", 1, true) or n:find("nuoc", 1, true) then
        if obj.Size.Magnitude >= 8 and not isCharacterDesc(obj) then
            return true
        end
    end
    return false
end

local function applyFullBrightProps()
    pcall(function() Lighting.Brightness = 2 end)
    pcall(function() Lighting.ClockTime = 14 end)
    pcall(function() Lighting.GlobalShadows = false end)
    pcall(function() Lighting.Ambient = Color3.fromRGB(255, 255, 255) end)
    pcall(function() Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255) end)
    pcall(function() Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0) end)
    pcall(function() Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0) end)
    pcall(function() Lighting.ExposureCompensation = 0 end)
    pcall(function() Lighting.EnvironmentDiffuseScale = 0 end)
    pcall(function() Lighting.EnvironmentSpecularScale = 0 end)
end

local function setFullBright(on)
    State.fullBright = on and true or false
    boostClearConns("bright")
    if State.fullBright then
        if not Boost.origBright then
            local o = {}
            for _, p in ipairs({ "Brightness", "ClockTime", "GlobalShadows", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ColorShift_Bottom", "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" }) do
                local ok, v = pcall(function() return Lighting[p] end)
                if ok then o[p] = v end
            end
            Boost.origBright = o
        end
        applyFullBrightProps()
        local guard = false
        for _, p in ipairs({ "Brightness", "ClockTime", "GlobalShadows", "Ambient", "OutdoorAmbient", "ExposureCompensation" }) do
            local prop = p
            local ok, sig = pcall(function() return Lighting:GetPropertyChangedSignal(prop) end)
            if ok and sig then
                boostTrack("bright", sig:Connect(function()
                    if not alive or not State.fullBright or guard then return end
                    guard = true
                    applyFullBrightProps()
                    guard = false
                end))
            end
        end
    else
        if Boost.origBright then
            for p, v in pairs(Boost.origBright) do
                if not (LowGfx.active and (p == "GlobalShadows" or p == "EnvironmentDiffuseScale" or p == "EnvironmentSpecularScale")) then
                    pcall(function() Lighting[p] = v end)
                end
            end
            Boost.origBright = nil
        end
    end
end

local function muteFogObj(obj)
    if isShaderObject(obj) then return end
    local cls = obj.ClassName
    if cls == "Atmosphere" then
        if not Boost.origFogObjs[obj] then
            local g = LowGfx.CustomSkyAtmOrig and LowGfx.CustomSkyAtmOrig[obj]
            Boost.origFogObjs[obj] = g and { Density = g.Density, Haze = g.Haze, Glare = g.Glare, Offset = g.Offset } or { Density = obj.Density, Haze = obj.Haze, Glare = obj.Glare, Offset = obj.Offset }
        end
        pcall(function()
            obj.Density = 0
            obj.Haze = 0
            obj.Glare = 0
            obj.Offset = 0
        end)
        if not Boost.locks[obj] then
            Boost.locks[obj] = true
            local guard = false
            boostTrack("fog", obj:GetPropertyChangedSignal("Density"):Connect(function()
                if not alive or not State.noFog or guard then return end
                guard = true
                pcall(function() obj.Density = 0 obj.Haze = 0 obj.Glare = 0 obj.Offset = 0 end)
                guard = false
            end))
        end
    elseif cls == "Clouds" then
        if not Boost.origFogObjs[obj] then
            local gc = LowGfx.CustomSkyHiddenClouds and LowGfx.CustomSkyHiddenClouds[obj]
            Boost.origFogObjs[obj] = { Enabled = (gc ~= nil) and gc or obj.Enabled, Cover = obj.Cover, Density = obj.Density }
        end
        pcall(function()
            obj.Enabled = false
            obj.Cover = 0
            obj.Density = 0
        end)
        if not Boost.locks[obj] then
            Boost.locks[obj] = true
            local guard = false
            boostTrack("fog", obj:GetPropertyChangedSignal("Enabled"):Connect(function()
                if not alive or not State.noFog or guard or not obj.Enabled then return end
                guard = true
                pcall(function() obj.Enabled = false obj.Cover = 0 obj.Density = 0 end)
                guard = false
            end))
        end
    end
end

function LowGfx.walkDescendants(root, budget, shouldStop, fn)
    if not root then return end
    local stack, sN = { root }, 1
    local t0 = os.clock()
    local n = 0
    while sN > 0 do
        if shouldStop and shouldStop() then return end
        local cur = stack[sN]
        stack[sN] = nil
        sN = sN - 1
        if cur ~= root then
            fn(cur)
        end
        local okC, children = pcall(function() return cur:GetChildren() end)
        if okC and children then
            for ci = 1, #children do
                sN = sN + 1
                stack[sN] = children[ci]
            end
        end
        n = n + 1
        if budget and n % 48 == 0 and (os.clock() - t0) >= budget then
            task.wait()
            t0 = os.clock()
        end
    end
end

local function setNoFog(on)
    State.noFog = on and true or false
    boostClearConns("fog")
    if State.noFog then
        if not Boost.origFog then
            local o = {}
            for _, p in ipairs({ "FogEnd", "FogStart" }) do
                local ok, v = pcall(function() return Lighting[p] end)
                if ok then o[p] = v end
            end
            Boost.origFog = o
        end
        pcall(function()
            Lighting.FogEnd = 1000000
            Lighting.FogStart = 1000000
        end)
        local guard = false
        for _, p in ipairs({ "FogEnd", "FogStart" }) do
            local prop = p
            local ok, sig = pcall(function() return Lighting:GetPropertyChangedSignal(prop) end)
            if ok and sig then
                boostTrack("fog", sig:Connect(function()
                    if not alive or not State.noFog or guard then return end
                    guard = true
                    pcall(function() Lighting[prop] = 1000000 end)
                    guard = false
                end))
            end
        end
        task.spawn(function() LowGfx.walkDescendants(Lighting, 0.0020, function() return not alive or not State.noFog end, function(o) pcall(muteFogObj, o) end) end)
        local terrain = workspace:FindFirstChildOfClass("Terrain")
        if terrain then
            task.spawn(function() LowGfx.walkDescendants(terrain, 0.0020, function() return not alive or not State.noFog end, function(o) pcall(muteFogObj, o) end) end)
            boostTrack("fog", terrain.DescendantAdded:Connect(function(c)
                if alive and State.noFog then pcall(muteFogObj, c) end
            end))
        end
        local cam = workspace.CurrentCamera
        if cam then
            task.spawn(function() LowGfx.walkDescendants(cam, 0.0020, function() return not alive or not State.noFog end, function(o) pcall(muteFogObj, o) end) end)
            boostTrack("fog", cam.DescendantAdded:Connect(function(c)
                if alive and State.noFog then pcall(muteFogObj, c) end
            end))
        end
        boostTrack("fog", Lighting.DescendantAdded:Connect(function(c)
            if alive and State.noFog then pcall(muteFogObj, c) end
        end))
    else
        if Boost.origFog then
            for p, v in pairs(Boost.origFog) do
                pcall(function() Lighting[p] = v end)
            end
            Boost.origFog = nil
        end
        for obj, props in pairs(Boost.origFogObjs) do
            if obj and obj.Parent then
                for p, v in pairs(props) do
                    pcall(function() obj[p] = v end)
                end
            end
        end
        if not State.graySky and LowGfx.OrigEnv and LowGfx.OrigEnv.Children then
            for obj, props in pairs(LowGfx.OrigEnv.Children) do
                if obj and obj.Parent and (obj:IsA("Atmosphere") or obj:IsA("Clouds")) then
                    for p, v in pairs(props) do
                        pcall(function() obj[p] = v end)
                    end
                end
            end
        end
        for obj in pairs(Boost.origFogObjs) do
            Boost.locks[obj] = nil
        end
        Boost.origFogObjs = setmetatable({}, { __mode = "k" })
    end
end

local function mutePostFxLow(obj, _deferred)
    if isShaderObject(obj) or isHakiEffect(obj) then return end
    if obj.ClassName == "Highlight" and isCharacterDesc(obj) then return end
    if obj.ClassName == "ColorCorrectionEffect" and not _deferred then
        task.delay(0.18, function()
            if alive and LowGfx.active and obj and obj.Parent then
                mutePostFxLow(obj, true)
            end
        end)
        return
    end
    if Boost.origPostFx[obj] == nil then
        local ok, v = pcall(function() return obj.Enabled end)
        if ok then Boost.origPostFx[obj] = v end
    end
    pcall(function() obj.Enabled = false end)
    if not Boost.locks[obj] then
        Boost.locks[obj] = true
        local guard = false
        boostTrack("postfx", obj:GetPropertyChangedSignal("Enabled"):Connect(function()
            if not alive or not LowGfx.active or guard or not obj.Enabled or isHakiEffect(obj) then return end
            guard = true
            pcall(function() obj.Enabled = false end)
            guard = false
        end))
    end
end

local function applyLowBoostObj(obj)
    local cls = obj.ClassName
    if FAST_PARTICLE_CLS[cls] then
        if isShaderObject(obj) then return end
        if Boost.origParticles[obj] == nil then
            Boost.origParticles[obj] = { Enabled = obj.Enabled }
        end
        if obj.Enabled then obj.Enabled = false end
        return
    elseif cls == "Explosion" then
        if Boost.origParticles[obj] == nil then
            Boost.origParticles[obj] = { Visible = obj.Visible }
        end
        if obj.Visible then obj.Visible = false end
        return
    elseif cls == "Highlight" then
        if not isHakiEffect(obj) and not isCharacterDesc(obj) then mutePostFxLow(obj) end
        return
    elseif isWaterPart(obj) then
        if not Boost.origWaterParts[obj] then
            Boost.origWaterParts[obj] = { Transparency = obj.Transparency, Reflectance = obj.Reflectance, CastShadow = obj.CastShadow }
        end
        obj.Transparency = 1
        obj.Reflectance = 0
        obj.CastShadow = false
    end
end

local function applyLowBoostEnv()
    if Boost.origShadowSoft == nil then
        local ok, v = pcall(function() return Lighting.ShadowSoftness end)
        if ok then Boost.origShadowSoft = v end
    end
    pcall(function() Lighting.ShadowSoftness = 0 end)
    pcall(function() Lighting.GlobalShadows = false end)
    pcall(function() Lighting.EnvironmentDiffuseScale = 0 end)
    pcall(function() Lighting.EnvironmentSpecularScale = 0 end)

    boostClearConns("postfx")
    LowGfx.postLocks = setmetatable({}, { __mode = "k" })
    task.spawn(function()
        LowGfx.walkDescendants(Lighting, 0.0020, function() return not alive or not LowGfx.active end, function(o)
            if FAST_POSTFX_CLS[o.ClassName] then mutePostFxLow(o) end
        end)
    end)
    boostTrack("postfx", Lighting.DescendantAdded:Connect(function(c)
        if alive and LowGfx.active and FAST_POSTFX_CLS[c.ClassName] then mutePostFxLow(c) end
    end))
    local cam = workspace.CurrentCamera
    if cam then
        task.spawn(function()
            LowGfx.walkDescendants(cam, 0.0020, function() return not alive or not LowGfx.active end, function(o)
                if FAST_POSTFX_CLS[o.ClassName] then mutePostFxLow(o) end
            end)
        end)
        boostTrack("postfx", cam.DescendantAdded:Connect(function(c)
            if alive and LowGfx.active and FAST_POSTFX_CLS[c.ClassName] then mutePostFxLow(c) end
        end))
    end

    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        boostClearConns("water")
        boostClearConns("grass")
        if not Boost.origWater then
            local o = {}
            for _, p in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency" }) do
                local ok, v = pcall(function() return terrain[p] end)
                if ok then o[p] = v end
            end
            Boost.origWater = o
        end
        pcall(function()
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 1
        end)
        if Boost.origGrass == nil then
            local ok, v = pcall(function() return terrain.Decoration end)
            if ok then Boost.origGrass = v end
        end
        pcall(function() terrain.Decoration = false end)
        local guard = false
        for _, p in ipairs({ "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency" }) do
            local prop = p
            local target = (prop == "WaterTransparency") and 1 or 0
            local ok, sig = pcall(function() return terrain:GetPropertyChangedSignal(prop) end)
            if ok and sig then
                boostTrack("water", sig:Connect(function()
                    if not alive or not LowGfx.active or guard then return end
                    guard = true
                    pcall(function() terrain[prop] = target end)
                    guard = false
                end))
            end
        end
        local okG, sigG = pcall(function() return terrain:GetPropertyChangedSignal("Decoration") end)
        if okG and sigG then
            boostTrack("grass", sigG:Connect(function()
                if not alive or not LowGfx.active or guard then return end
                guard = true
                pcall(function() terrain.Decoration = false end)
                guard = false
            end))
        end
    end
end

local function restoreLowBoost()
    boostClearConns("water")
    boostClearConns("particles")
    boostClearConns("postfx")
    boostClearConns("grass")
    if Boost.origShadowSoft ~= nil then
        pcall(function() Lighting.ShadowSoftness = Boost.origShadowSoft end)
        Boost.origShadowSoft = nil
    end
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        if Boost.origWater then
            for p, v in pairs(Boost.origWater) do
                pcall(function() terrain[p] = v end)
            end
            Boost.origWater = nil
        end
        if Boost.origGrass ~= nil then
            pcall(function() terrain.Decoration = Boost.origGrass end)
            Boost.origGrass = nil
        end
    end
    for obj, props in pairs(Boost.origWaterParts) do
        if obj and obj.Parent then
            for p, v in pairs(props) do
                pcall(function() obj[p] = v end)
            end
        end
    end
    Boost.origWaterParts = setmetatable({}, { __mode = "k" })
    for obj, props in pairs(Boost.origParticles) do
        if obj and obj.Parent then
            for p, v in pairs(props) do
                pcall(function() obj[p] = v end)
            end
        end
    end
    Boost.origParticles = setmetatable({}, { __mode = "k" })
    for obj, v in pairs(Boost.origPostFx) do
        if obj and obj.Parent then
            pcall(function() obj.Enabled = v end)
        end
    end
    Boost.origPostFx = setmetatable({}, { __mode = "k" })
end

local function setAllBoost(on)
    if LowGfx.userTouched ~= nil then LowGfx.userTouched = true end
    setFullBright(on)
    setNoFog(on)
    if LowGfx.setLowGfx then
        if on then
            task.defer(function()
                if alive and State.enabled then
                    LowGfx.setLowGfx(true)
                end
            end)
        else
            LowGfx.setLowGfx(false)
        end
    elseif LowGfx.refreshUI then
        pcall(LowGfx.refreshUI)
    end
end

applyLowEnv = function()
    LowGfx.captureOrigEnv()
    setProp(Lighting, "GlobalShadows", false)
    setProp(Lighting, "EnvironmentDiffuseScale", 0)
    setProp(Lighting, "EnvironmentSpecularScale", 0)
    pcall(applyLowBoostEnv)
    if State.fullBright then
        applyFullBrightProps()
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
        pcall(function() terrain.WaterTransparency = 1 end)
        pcall(function() if terrain.Decoration then setProp(terrain, "Decoration", false) end end)
        for _, c in ipairs(terrain:GetChildren()) do
            if c:IsA("Clouds") and not State.graySky then
                setProp(c, "Enabled", false)
                setProp(c, "Cover", 0)
                setProp(c, "Density", 0)
            end
        end
    end
    for _, c in ipairs(Lighting:GetChildren()) do
        if not isShaderObject(c) and (c:IsA("BloomEffect") or c:IsA("SunRaysEffect")) and c.Enabled then
            setProp(c, "Enabled", false)
        end
    end

end

LowGfx.CharCacheV = setmetatable({}, { __mode = "k" })
LowGfx.CharCacheT = setmetatable({}, { __mode = "k" })
local function charModel(inst)
    local lc = LocalPlayer.Character
    if lc and inst:IsDescendantOf(lc) then return lc end
    local p = inst.Parent
    local now = os.clock()
    while p and p ~= workspace do
        local isChar
        local t = LowGfx.CharCacheT[p]
        if t and now - t < 2 then
            isChar = LowGfx.CharCacheV[p]
        else
            isChar = p:IsA("Model") and p:FindFirstChildOfClass("Humanoid") ~= nil
            if isChar then
                LowGfx.CharCacheV[p] = true
                LowGfx.CharCacheT[p] = now
            end
        end
        if isChar then return p end
        p = p.Parent
    end
    return nil
end

local cachedChar = nil
CONFIG.WATER_FX_KEYWORDS = { "splash", "foam", "seafoam", "whitecap", "ripple", "wake", "bubble", "spray", "seaspray", "mist", "waterfall", "surf", "droplet", "current", "swell", "crest", "steam", "fog", "splashfx" }
CONFIG.WATER_SURFACE_KEYWORDS = { "water", "sea", "ocean", "river", "lake", "pond", "pool", "wave", "tide", "bay", "harbor", "shore", "coast", "reef", "lagoon", "tsunami", "whirlpool", "deepsea" }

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

local SELF_BODY_PARTS = {
    Head = true, Torso = true, ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
    UpperTorso = true, LowerTorso = true, LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
    RightUpperArm = true, RightLowerArm = true, RightHand = true,
    LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
    RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
    HumanoidRootPart = true,
}
local function isSelfBodyPart(inst)
    return SELF_BODY_PARTS[inst.Name] == true and inst.Parent == (cachedChar or LocalPlayer.Character)
end
local function skipObject(inst)
    if not CONFIG.LOW.INCLUDE_SELF then
        local c = cachedChar or LocalPlayer.Character
        if c and inst:IsDescendantOf(c) then
            if isSelfBodyPart(inst) or inst:IsA("Shirt") or inst:IsA("Pants") or inst:IsA("ShirtGraphic") or inst:FindFirstAncestorOfClass("Accessory") then
                return true
            end
            return false
        end
    end
    if not CONFIG.LOW.INCLUDE_PLAYERS then
        local m = charModel(inst)
        if m and Players:GetPlayerFromCharacter(m) then return true end
    end
    return false
end

LowGfx.fadeCache = setmetatable({}, { __mode = "k" })
local function fadeSeq(seq, k)
    local kps = seq.Keypoints
    if #kps == 2 and kps[1].Value == kps[2].Value then
        local nv = 1 - (1 - kps[1].Value) * k
        local key = math.floor(nv * 100 + 0.5)
        local c = LowGfx.fadeCache[key]
        if not c then
            c = NumberSequence.new(nv)
            LowGfx.fadeCache[key] = c
        end
        return c
    end
    local pts = {}
    for _, kp in ipairs(kps) do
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
        pcall(inst.Clear, inst)
    elseif cls == "Beam" or cls == "Trail" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
        setProp(inst, "Transparency", LowGfx.FX_INVISIBLE)
    elseif cls == "Smoke" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
        setProp(inst, "Opacity", 0)
    elseif cls == "Fire" or cls == "Sparkles" then
        if inst.Enabled then setProp(inst, "Enabled", false) end
    elseif cls == "Highlight" then
        if isHakiEffect(inst) then return end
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

LowGfx.FadedOnce = setmetatable({}, { __mode = "k" })

function LowGfx.softenEffect(inst)
    local cls = inst.ClassName
    if cls == "ParticleEmitter" then
        if (State.mode ~= "Lite" or (State.liteLevel or 1) >= 3) and inst.LightEmission > 0.15 then setProp(inst, "LightEmission", 0.15) end
        if not LowGfx.FadedOnce[inst] then
            LowGfx.FadedOnce[inst] = true
            setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.72))
        end
        setProp(inst, "Rate", math.max(1, math.min(math.floor(inst.Rate * 0.20), 4)))
        if inst.Brightness > 0.15 then setProp(inst, "Brightness", 0.15) end
    elseif cls == "Beam" or cls == "Trail" then
        if (State.mode ~= "Lite" or (State.liteLevel or 1) >= 3) and inst.LightEmission > 0.15 then setProp(inst, "LightEmission", 0.15) end
        if not LowGfx.FadedOnce[inst] then
            LowGfx.FadedOnce[inst] = true
            setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.72))
        end
        if inst.Brightness > 0.15 then setProp(inst, "Brightness", 0.15) end
    elseif cls == "Smoke" then
        setProp(inst, "Opacity", inst.Opacity * 0.20)
    elseif cls == "Fire" then
        setProp(inst, "Heat", 0)
        setProp(inst, "Size", math.max(0.4, inst.Size * 0.25))
    elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" or cls == "Sparkles" then
        setProp(inst, "Enabled", false)
    elseif cls == "Highlight" then
        if not isHakiEffect(inst) then setProp(inst, "Enabled", false) end
    elseif cls == "Explosion" then
        setProp(inst, "Visible", false)
    else
        hideEffect(inst)
    end
end

function LowGfx.stripWaterSurface(inst, useStuds)
    local targetMat = useStuds and Enum.Material.Plastic or Enum.Material.SmoothPlastic
    if inst.Material ~= targetMat then setProp(inst, "Material", targetMat) end
    if inst.MaterialVariant ~= "" then setProp(inst, "MaterialVariant", "") end
    if useStuds then
        if inst.TopSurface ~= Enum.SurfaceType.Studs then setProp(inst, "TopSurface", Enum.SurfaceType.Studs) end
        if inst.BottomSurface ~= Enum.SurfaceType.Studs then setProp(inst, "BottomSurface", Enum.SurfaceType.Studs) end
        if inst.FrontSurface ~= Enum.SurfaceType.Studs then setProp(inst, "FrontSurface", Enum.SurfaceType.Studs) end
        if inst.BackSurface ~= Enum.SurfaceType.Studs then setProp(inst, "BackSurface", Enum.SurfaceType.Studs) end
        if inst.LeftSurface ~= Enum.SurfaceType.Studs then setProp(inst, "LeftSurface", Enum.SurfaceType.Studs) end
        if inst.RightSurface ~= Enum.SurfaceType.Studs then setProp(inst, "RightSurface", Enum.SurfaceType.Studs) end
    end
    if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
    if inst.CastShadow then setProp(inst, "CastShadow", false) end
    if inst:IsA("MeshPart") and inst.TextureID ~= "" then setProp(inst, "TextureID", "") end
    for _, ch in ipairs(inst:GetChildren()) do
        if ch:IsA("Texture") or ch:IsA("Decal") then
            if ch.Transparency < 1 then setProp(ch, "Transparency", 1) end
            Done[ch] = true
        elseif ch:IsA("SurfaceAppearance") then
            setProp(ch, "Parent", nil)
            Done[ch] = true
        elseif ch:IsA("SpecialMesh") and ch.TextureId ~= "" then
            setProp(ch, "TextureId", "")
            Done[ch] = true
        elseif ch:IsA("ParticleEmitter") or ch:IsA("Beam") or ch:IsA("Trail") or ch:IsA("Smoke") or ch:IsA("Fire") then
            if ch.Enabled then setProp(ch, "Enabled", false) end
            Done[ch] = true
        end
    end
end

function LowGfx.hideWaterFxPart(inst)
    if inst.Transparency < 1 then setProp(inst, "Transparency", 1) end
    if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
    if inst.CastShadow then setProp(inst, "CastShadow", false) end
end

function LowGfx.applyCombatModePart(inst, isCharPart, isPlayerChar, isBoss, isTrans, isWaterFx, isWaterSurf)
    if isWaterFx then
        LowGfx.hideWaterFxPart(inst)
        return
    end
    if isWaterSurf then
        LowGfx.stripWaterSurface(inst, State.plasticSkills and true or false)
        return
    end
    if State.plasticSkills then
        LowGfx.treatAllGamePart(inst)
        return
    end
    if isBoss then
        if inst.Material ~= Enum.Material.Plastic then setProp(inst, "Material", Enum.Material.Plastic) end
        if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
        if inst.CastShadow then setProp(inst, "CastShadow", false) end
        return
    end
    LowGfx.plasticize(inst, Enum.Material.SmoothPlastic, false)
    if (not isCharPart or isTrans) and inst.MaterialVariant ~= "" then
        setProp(inst, "MaterialVariant", "")
    end
    if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
    if inst.CastShadow then setProp(inst, "CastShadow", false) end
    if inst:IsA("MeshPart") and inst.TextureID ~= "" and (not isPlayerChar or not isSelfBodyPart(inst)) then
        local _, _, vv = inst.Color:ToHSV()
        if vv > (isTrans and 0.08 or 0.15) or inst.CanCollide then
            setProp(inst, "TextureID", "")
        end
    end
    if isTrans then LowGfx.lockPlastic(inst, true) end
end

function LowGfx.applySceneryModePart(inst, isCharPart, isPlayerChar, isBoss, isTrans, isWaterFx, isWaterSurf)
    if not isTrans and not nameHasKeyword(inst.Name, LowGfx.TRANSFORM_KEYWORDS) and not isSelfBodyPart(inst) and not inst:FindFirstAncestorOfClass("Accessory") and not isBoss and not isWaterSurf then
        local nowWo = os.clock()
        if nowWo - (LowGfx.woClock or 0) >= 2 then
            LowGfx.woClock = nowWo
            LowGfx.cachedWO = workspace:FindFirstChild("_WorldOrigin")
            LowGfx.cachedLocs = LowGfx.cachedWO and LowGfx.cachedWO:FindFirstChild("Locations") or nil
        end
        local wo, locs = LowGfx.cachedWO, LowGfx.cachedLocs
        local isSkillFx = inst:FindFirstAncestor("Effects") ~= nil
            or inst:FindFirstAncestor("VFX") ~= nil
            or inst:FindFirstAncestor("FX") ~= nil
            or inst:FindFirstAncestor("Debris") ~= nil
            or (not inst.CanCollide and (
                inst.Parent == workspace
                or (cachedChar and inst:IsDescendantOf(cachedChar) and not inst:FindFirstAncestorOfClass("Tool"))
                or (wo and inst:IsDescendantOf(wo) and not (locs and inst:IsDescendantOf(locs)))
            ))
        if isSkillFx then
            Done[inst] = true
            Counted[inst] = true
            State.stripped = State.stripped + 1
            setProp(inst, "Transparency", 1, true)
            if inst.CastShadow then setProp(inst, "CastShadow", false, true) end
            return
        end
    end
    if isWaterFx then
        LowGfx.hideWaterFxPart(inst)
        return
    end
    if isWaterSurf then
        LowGfx.stripWaterSurface(inst, false)
        return
    end
    LowGfx.plasticize(inst, Enum.Material.SmoothPlastic, isBoss)
    if (not isCharPart or isTrans) and inst.MaterialVariant ~= "" then
        setProp(inst, "MaterialVariant", "")
    end
    if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
    if inst.CastShadow then setProp(inst, "CastShadow", false) end
    if inst:IsA("MeshPart") and inst.TextureID ~= "" and (not isPlayerChar or not isSelfBodyPart(inst)) then
        if not isCharPart then
            setProp(inst, "TextureID", "")
        else
            local _, _, vv = inst.Color:ToHSV()
            if vv > (isTrans and 0.08 or 0.15) or inst.CanCollide then
                setProp(inst, "TextureID", "")
            end
        end
    end
    if isTrans then LowGfx.lockPlastic(inst, true) end
end

function LowGfx.applyUniversalModePart(inst, isWaterFx, isWaterSurf)
    if not inst then return end
    if isWaterFx then
        LowGfx.hideWaterFxPart(inst)
    elseif isWaterSurf then
        LowGfx.stripWaterSurface(inst, true)
    else
        LowGfx.treatAllGamePart(inst)
    end
end

function LowGfx.treatEffect(inst)
    local cls = inst.ClassName
    if State.mode == "Scenery" then
        if cls == "Highlight" and isHakiEffect(inst) then
            if inst.FillTransparency < 0.9 then setProp(inst, "FillTransparency", 0.9) end
            if inst.OutlineTransparency < 0.35 then setProp(inst, "OutlineTransparency", 0.35) end
            return
        end
        LowGfx.sc = true
        if cls == "ParticleEmitter" then
            pcall(LowGfx.rawSet, inst, "Rate", 0)
            pcall(LowGfx.rawSet, inst, "Size", NumberSequence.new(0))
            pcall(LowGfx.rawSet, inst, "Transparency", NumberSequence.new(1))
            pcall(LowGfx.rawSet, inst, "Lifetime", NumberRange.new(0))
            pcall(LowGfx.rawSet, inst, "Speed", NumberRange.new(0))
            pcall(LowGfx.rawSet, inst, "Enabled", false)
            pcall(inst.Clear, inst)
        elseif cls == "Beam" or cls == "Trail" then
            pcall(LowGfx.rawSet, inst, "Transparency", NumberSequence.new(1))
            if cls == "Beam" then
                pcall(LowGfx.rawSet, inst, "Width0", 0)
                pcall(LowGfx.rawSet, inst, "Width1", 0)
            else
                pcall(LowGfx.rawSet, inst, "Lifetime", 0)
            end
            pcall(LowGfx.rawSet, inst, "Enabled", false)
        elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" or cls == "Sparkles" or cls == "Fire" or cls == "Smoke" then
            pcall(LowGfx.rawSet, inst, "Enabled", false)
            if cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
                pcall(LowGfx.rawSet, inst, "Shadows", false)
                pcall(LowGfx.rawSet, inst, "Brightness", 0)
            end
        elseif cls == "Explosion" then
            pcall(LowGfx.rawSet, inst, "Visible", false)
            pcall(LowGfx.rawSet, inst, "BlastPressure", 0)
            pcall(LowGfx.rawSet, inst, "BlastRadius", 0)
        else
            pcall(hideEffect, inst)
        end
        LowGfx.sc = false
        return
    end
    if State.mode == "Universal" then
        LowGfx.applyAllGameEffect(inst)
        return
    end
    -- Combat (cleanly decoupled from Scenery & ALL Game)
    if State.plasticSkills then
        LowGfx.applyAllGameEffect(inst)
    else
        LowGfx.softenEffect(inst)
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
    for _, c in ipairs(LowGfx.plasticConns) do
        pcall(function() c:Disconnect() end)
    end
    LowGfx.plasticConns = {}
    LowGfx.PlasticLocks = setmetatable({}, { __mode = "k" })
end
function LowGfx.lockPlastic(inst, forceLock)
    if State.mode == "Universal" and not forceLock then return end
    if not forceLock and not State.plasticSkills and not LowGfx.GLOW_MATERIALS[inst.Material] then return end
    if LowGfx.PlasticLocks[inst] then return end
    local cm = charModel(inst)
    if cm and not State.plasticSkills and not forceLock then return end
    if not forceLock and not State.plasticSkills then return end
    if #LowGfx.plasticConns >= 120 then
        local aliveC = {}
        for _, conn in ipairs(LowGfx.plasticConns) do
            if conn and conn.Connected then aliveC[#aliveC + 1] = conn end
        end
        LowGfx.plasticConns = aliveC
        if #LowGfx.plasticConns >= 120 then return end
    end
    LowGfx.PlasticLocks[inst] = true
    local okSig, sig = pcall(inst.GetPropertyChangedSignal, inst, "Material")
    if okSig and sig then
        local c
        c = sig:Connect(function()
            if not alive or (not State.plasticSkills and not LowGfx.active and not LowGfx.LiteActive) then
                if c then pcall(function() c:Disconnect() end) end
                return
            end
            if not inst.Parent then
                if c then pcall(function() c:Disconnect() end) end
                return
            end
            if (forceLock or State.plasticSkills or not charModel(inst)) and inst.Material ~= Enum.Material.SmoothPlastic then
                pcall(LowGfx.rawSet, inst, "Material", Enum.Material.SmoothPlastic)
                if inst.Reflectance ~= 0 then pcall(LowGfx.rawSet, inst, "Reflectance", 0) end
                if inst.CastShadow then pcall(LowGfx.rawSet, inst, "CastShadow", false) end
            end
        end)
        LowGfx.plasticConns[#LowGfx.plasticConns + 1] = c
    end
end

LowGfx.GLOW_MATERIALS = { [Enum.Material.Neon] = true, [Enum.Material.ForceField] = true, [Enum.Material.Glass] = true }

LowGfx.NeonKept = setmetatable({}, { __mode = "k" })

function LowGfx.plasticize(inst, mat, sc)
    local curMat = inst.Material
    local isGlow = (curMat == Enum.Material.Neon or curMat == Enum.Material.ForceField or curMat == Enum.Material.Glass)
    if isGlow then
        if curMat ~= mat then setProp(inst, "Material", mat, sc) end
        if inst.MaterialVariant ~= "" then setProp(inst, "MaterialVariant", "", sc) end
        if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0, sc) end
        if inst.CastShadow then setProp(inst, "CastShadow", false, sc) end
        LowGfx.lockPlastic(inst, true)
        return
    end
    if not inst.CanCollide and not State.plasticSkills and not LowGfx.isTransformPart(inst) and not nameHasKeyword(inst.Name, LowGfx.TRANSFORM_KEYWORDS) then
        if inst.Transparency >= 0.92 then
            return
        end
    elseif State.plasticSkills and inst.Transparency >= 0.9 and not LowGfx.isTransformPart(inst) then
        return
    end
    if curMat ~= mat then setProp(inst, "Material", mat, sc) end
    if State.plasticSkills then
        if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0, sc) end
        if inst.CastShadow then setProp(inst, "CastShadow", false, sc) end
        LowGfx.lockPlastic(inst, true)
    elseif not inst.CanCollide then
        LowGfx.lockPlastic(inst)
    end
end

function LowGfx.isFxPart(p)
    return p ~= nil and p:IsA("BasePart") and not p.CanCollide and p.Transparency >= 0.9 and not charModel(p)
end

LowGfx.SKILL_FX_KEYWORDS = {
    "slash", "hitbox", "aura", "wave", "ring", "beam", "orb", "bolt", "explosion",
    "smoke", "fire", "spark", "trail", "vfx", "fx", "poison", "toxic", "venom",
    "acid", "puddle", "shrine", "portal", "rift", "magnet", "electric", "lightning",
    "thunder", "frost", "flame", "lava", "magma", "breath", "blast", "projectile",
    "laser", "meteor", "shard", "shards", "burst", "impact", "glow", "debris", "dust",
}

LowGfx.TRANSFORM_KEYWORDS = {
    "dragon", "northern", "eastern", "western", "kitsune", "leopard", "buddha", "yeti",
    "gas", "venom", "phoenix", "magnet", "mech", "mecha", "robot", "trex", "t-rex",
    "mammoth", "dough", "falcon", "eagle", "tiger", "creation", "transform", "morph",
    "beast", "form", "golem", "titan", "demon", "angel", "avatar", "spirit", "wolf",
    "bear", "shark", "crab", "boar", "hydra", "tail", "wing", "horn", "claw",
    "jaw", "snout", "mane", "body", "torso", "head", "arm", "leg", "hand",
    "foot", "neck", "spine", "upper", "lower", "scale", "fur", "shell", "fin",
}

function LowGfx.isTransformPart(inst, cmOpt)
    if not inst or not inst:IsA("BasePart") then return false end
    local cm = cmOpt or charModel(inst)
    if not cm then
        local c = cachedChar or LocalPlayer.Character
        if c and inst:IsDescendantOf(c) then cm = c end
    end
    if not cm then
        if nameHasKeyword(inst.Name, LowGfx.SKILL_FX_KEYWORDS) then return false end
        local p = inst.Parent
        local hitKw = nameHasKeyword(inst.Name, LowGfx.TRANSFORM_KEYWORDS)
            or (p and p ~= workspace and p:IsA("Model") and nameHasKeyword(p.Name, LowGfx.TRANSFORM_KEYWORDS))
        if not hitKw then return false end
        if inst:FindFirstAncestor("Effects") or inst:FindFirstAncestor("VFX") or inst:FindFirstAncestor("FX") or inst:FindFirstAncestor("Debris") then
            return false
        end
        return true
    end
    if isSelfBodyPart(inst) then return false end
    if inst:FindFirstAncestorOfClass("Tool") then return false end
    if inst:FindFirstAncestor("Effects") or inst:FindFirstAncestor("VFX") or inst:FindFirstAncestor("FX") or inst:FindFirstAncestor("Debris") then
        return false
    end
    if inst.Parent ~= cm and inst.Parent and inst.Parent:IsA("Model") then
        return true
    end
    if inst:FindFirstChildOfClass("Motor6D") or inst:FindFirstChildOfClass("Weld") or inst:FindFirstChildOfClass("WeldConstraint") then
        return true
    end
    if nameHasKeyword(inst.Name, LowGfx.TRANSFORM_KEYWORDS) then
        return true
    end
    if inst.Parent and inst.Parent ~= cm and nameHasKeyword(inst.Parent.Name, LowGfx.TRANSFORM_KEYWORDS) then
        return true
    end
    if inst.Parent == cm and not nameHasKeyword(inst.Name, LowGfx.SKILL_FX_KEYWORDS) then
        return true
    end
    return false
end

CONFIG.SAFE_SKIP_CLASSES = {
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
    if not LowGfx.active or Done[inst] or Counted[inst] or CONFIG.SAFE_SKIP_CLASSES[inst.ClassName] or isShaderObject(inst) then return end
    local cls = inst.ClassName

    if CONFIG.EFFECT[cls] then
        if Done[inst] then return end
        Done[inst] = true
        LowGfx.treatEffect(inst)
        State.stripped = State.stripped + 1
        return
    end
    if cls == "Accessory" then
        if State.mode == "Universal" then
            Done[inst] = true
            return
        end
        local lc = LocalPlayer.Character
        if (lc and inst:IsDescendantOf(lc)) or (cachedChar and inst:IsDescendantOf(cachedChar)) then
            Done[inst] = true
            return
        end
        if nameHasKeyword(inst.Name, LowGfx.TRANSFORM_KEYWORDS) or (inst.Parent and nameHasKeyword(inst.Parent.Name, LowGfx.TRANSFORM_KEYWORDS)) then
            Done[inst] = true
            return
        end
        local m = charModel(inst)
        if m and m ~= lc and m ~= cachedChar and Players:GetPlayerFromCharacter(m) ~= LocalPlayer then
            Done[inst] = true
            State.stripped = State.stripped + 1
            setProp(inst, "Parent", nil)
        end
        return
    end
    if cls == "Shirt" or cls == "Pants" or cls == "ShirtGraphic" then
        if State.mode == "Universal" or State.mode == "Scenery" then
            Done[inst] = true
            return
        end
        local m = charModel(inst)
        if m and not Players:GetPlayerFromCharacter(m) then
            Done[inst] = true
            return
        end
    end
    local rule = CONFIG.STRIP[cls]
    if rule then
        if (cls == "Decal" or cls == "Texture") and State.mode ~= "Scenery" and inst.Parent and inst.Parent:IsA("BasePart") and not inst.Parent.CanCollide and (inst.Parent.Transparency >= 0.45 or LowGfx.isFxPart(inst.Parent)) and not LowGfx.isTransformPart(inst.Parent) then
            Done[inst] = true
            return
        end
        if State.mode == "Combat" and State.plasticSkills and inst.Parent and inst.Parent:IsA("BasePart") and not inst.Parent.CanCollide and not LowGfx.isTransformPart(inst.Parent) then
            Done[inst] = true
            return
        end
        if skipObject(inst) then return end
        if (cls == "Decal" or cls == "Texture") and inst.Parent and inst.Parent:IsA("BasePart") and nameHasKeyword(inst.Parent.Name, CONFIG.WATER_SURFACE_KEYWORDS) then
            Done[inst] = true
            setProp(inst, "Transparency", 1)
            return
        end
        if State.mode == "Universal" and (cls == "Decal" or cls == "Texture") and LowGfx.isAllGameInteractive(inst) then
            Done[inst] = true
            return
        end
        if not Done[inst] then
            Done[inst] = true
            State.stripped = State.stripped + 1
        end
        setProp(inst, rule[1], rule[2])
        return
    end
    if inst:IsA("BasePart") and not inst:IsA("Terrain") then
        if skipObject(inst) then return end
        local cm = charModel(inst)
        local isCharPart = cm ~= nil
        local isPlayerChar = cm ~= nil and Players:GetPlayerFromCharacter(cm) ~= nil
        local isBoss = (not isPlayerChar) and isSpecialBossObject(inst) or false
        local isTrans = LowGfx.isTransformPart(inst, cm)
        local isWaterFx = (not isCharPart) and (not isTrans) and (not inst.CanCollide) and nameHasKeyword(inst.Name, CONFIG.WATER_FX_KEYWORDS)
        local isWaterSurf = (not isCharPart) and nameHasKeyword(inst.Name, CONFIG.WATER_SURFACE_KEYWORDS) or false
        if State.mode == "Scenery" then
            LowGfx.applySceneryModePart(inst, isCharPart, isPlayerChar, isBoss, isTrans, isWaterFx, isWaterSurf)
        elseif State.mode == "Universal" then
            LowGfx.applyUniversalModePart(inst, isWaterFx, isWaterSurf)
        else
            LowGfx.applyCombatModePart(inst, isCharPart, isPlayerChar, isBoss, isTrans, isWaterFx, isWaterSurf)
        end
        if not Counted[inst] then
            Counted[inst] = true
            State.parts = State.parts + 1
        end
    elseif inst:IsA("DataModelMesh") then
        local cm2 = charModel(inst)
        if not skipObject(inst) and (not cm2 or not Players:GetPlayerFromCharacter(cm2) or not isSelfBodyPart(inst)) then
            pcall(function()
                if inst:IsA("FileMesh") and inst.TextureId ~= "" then
                    setProp(inst, "TextureId", "")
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
    LowGfx.curSweep = nil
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
        if n % 8 == 0 and os.clock() >= deadline then break end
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

function LowGfx.isAllGameInteractive(inst)
    if not inst then return false end
    local p = inst:IsA("BasePart") and inst or inst.Parent
    if not p or not p:IsA("BasePart") then return false end
    return p:FindFirstChildOfClass("ProximityPrompt") ~= nil
        or p:FindFirstChildOfClass("ClickDetector") ~= nil
        or p:FindFirstChildOfClass("Dialog") ~= nil
        or p:FindFirstChildOfClass("BillboardGui") ~= nil
        or p:FindFirstChildOfClass("SurfaceGui") ~= nil
        or p:IsA("Seat")
        or p:IsA("VehicleSeat")
end

LowGfx.ALL_GAME_HAZARD_KW = {
    "disaster", "tornado", "twister", "meteor", "asteroid", "volcano", "lava", "magma",
    "tsunami", "flood", "wave", "lightning", "thunder", "storm", "blizzard", "sandstorm",
    "earthquake", "quake", "fire", "inferno", "acid", "toxic", "poison", "virus", "gas",
    "smoke", "explosion", "blast", "bomb", "nuke", "laser", "beam", "warning", "warn",
    "danger", "alert", "hazard", "telegraph", "indicator", "zone", "marker", "hitbox",
    "attack", "skill", "boss", "strike", "shock", "debris", "ice", "frost", "snow", "hail",
    "wind", "gust", "geyser", "eruption", "spark", "flare", "burn", "shark", "boar", "crab",
}

function LowGfx.isAllGameHazard(inst)
    if not inst then return false end
    if inst:FindFirstAncestorOfClass("Tool") then return true end
    local cur = inst
    for _ = 1, 4 do
        if not cur or cur == workspace or cur == game then break end
        if nameHasKeyword(cur.Name, LowGfx.ALL_GAME_HAZARD_KW) then return true end
        cur = cur.Parent
    end
    local cm = charModel(inst)
    if cm and Players:GetPlayerFromCharacter(cm) then return true end
    return false
end

function LowGfx.applyAllGameEffect(inst)
    if not inst then return end
    local cls = inst.ClassName
    local isHaz = LowGfx.isAllGameHazard(inst)
    local isCombat = (State.mode == "Combat")
    if isHaz then
        -- Giữ nguyên trạng thái bật/tắt tự nhiên để KHÔNG bị nháy, giảm mạnh độ sáng/chói chiêu ở Combat
        local bCap = isCombat and 0.20 or 0.65
        local leCap = isCombat and 0.18 or 0.45
        if cls == "ParticleEmitter" then
            if inst.Rate > 16 then setProp(inst, "Rate", 16) end
            if inst.Brightness > bCap then setProp(inst, "Brightness", bCap) end
            if (State.mode ~= "Lite" or (State.liteLevel or 1) >= 3) and inst.LightEmission > leCap then setProp(inst, "LightEmission", leCap) end
        elseif cls == "Beam" or cls == "Trail" then
            if inst.Brightness > bCap then setProp(inst, "Brightness", bCap) end
            if (State.mode ~= "Lite" or (State.liteLevel or 1) >= 3) and inst.LightEmission > leCap then setProp(inst, "LightEmission", leCap) end
        elseif cls == "Smoke" then
            if inst.Opacity > 0.7 then setProp(inst, "Opacity", 0.7) end
        elseif cls == "Fire" then
            if inst.Size > 12 then setProp(inst, "Size", 12) end
        elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
            if inst.Shadows then setProp(inst, "Shadows", false) end
            local rCap = isCombat and 18 or 36
            local lbCap = isCombat and 0.25 or 0.85
            if inst.Range > rCap then setProp(inst, "Range", rCap) end
            if inst.Brightness > lbCap then setProp(inst, "Brightness", lbCap) end
        elseif cls == "Highlight" then
            if inst.OutlineTransparency > 0.25 then setProp(inst, "OutlineTransparency", 0.25) end
        end
        return
    end
    -- Hiệu ứng trang trí thường: giảm mạnh để nhẹ máy & dịu mắt
    if cls == "ParticleEmitter" then
        setProp(inst, "Rate", math.clamp(inst.Rate * 0.25, 0, 4))
        setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.55))
        if inst.Brightness > 0.15 then setProp(inst, "Brightness", 0.15) end
        if (State.mode ~= "Lite" or (State.liteLevel or 1) >= 3) and inst.LightEmission > 0.15 then setProp(inst, "LightEmission", 0.15) end
    elseif cls == "Beam" or cls == "Trail" then
        setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.60))
        if inst.Brightness > 0.15 then setProp(inst, "Brightness", 0.15) end
        if (State.mode ~= "Lite" or (State.liteLevel or 1) >= 3) and inst.LightEmission > 0.15 then setProp(inst, "LightEmission", 0.15) end
    elseif cls == "Smoke" then
        setProp(inst, "Opacity", math.min(inst.Opacity, inst.Opacity * 0.25))
    elseif cls == "Fire" then
        setProp(inst, "Size", math.min(inst.Size, 1.2))
    elseif cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
        if inst.Shadows then setProp(inst, "Shadows", false) end
        if inst.Range > 42 then
            if inst.Enabled then setProp(inst, "Enabled", false) end
        else
            if inst.Range > 18 then setProp(inst, "Range", 18) end
            if inst.Brightness > 0.35 then setProp(inst, "Brightness", 0.35) end
        end
    elseif cls == "Highlight" then
        if inst.FillTransparency < 0.88 then setProp(inst, "FillTransparency", 0.88) end
        if inst.OutlineTransparency > 0.25 then setProp(inst, "OutlineTransparency", 0.25) end
    else
        hideEffect(inst)
    end
end

LowGfx.StudsSaved = setmetatable({}, { __mode = "k" })
LowGfx.StudsList = {}
LowGfx.StudsIndex = setmetatable({}, { __mode = "k" })
LowGfx.studsCursor = 0
LowGfx.studsToken = 0
LowGfx.studsRestoring = false
function LowGfx.untrackStuds(obj)
    local idx = LowGfx.StudsIndex[obj]
    if not idx then return end
    local list = LowGfx.StudsList
    local n = #list
    local last = list[n]
    list[n] = nil
    if idx < n and last then
        list[idx] = last
        LowGfx.StudsIndex[last] = idx
    end
    LowGfx.StudsIndex[obj] = nil
    LowGfx.StudsSaved[obj] = nil
end

do
local STUD = Enum.SurfaceType.Studs
local BODY_PARTS = {
    Head = true, Torso = true, HumanoidRootPart = true, UpperTorso = true, LowerTorso = true,
    ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true,
    LeftUpperArm = true, LeftLowerArm = true, LeftHand = true,
    RightUpperArm = true, RightLowerArm = true, RightHand = true,
    LeftUpperLeg = true, LeftLowerLeg = true, LeftFoot = true,
    RightUpperLeg = true, RightLowerLeg = true, RightFoot = true,
}

local function restoreStuds(obj, rec)
    for prop, val in pairs(rec) do
        obj[prop] = val
    end
end

local function sweepStuds()
    local list, saved = LowGfx.StudsList, LowGfx.StudsSaved
    for _ = 1, 2 do
        local n = #list
        if n == 0 then return end
        local i = LowGfx.studsCursor % n + 1
        local obj = list[i]
        if obj.Parent == nil then
            pcall(restoreStuds, obj, saved[obj])
            LowGfx.untrackStuds(obj)
            LowGfx.studsCursor = i - 1
        else
            LowGfx.studsCursor = i
        end
    end
end

local function forceStuds(inst)
    local top, bottom = inst.TopSurface, inst.BottomSurface
    local front, back = inst.FrontSurface, inst.BackSurface
    local left, right = inst.LeftSurface, inst.RightSurface
    if top == STUD and bottom == STUD and front == STUD
        and back == STUD and left == STUD and right == STUD then
        return
    end
    if not LowGfx.StudsSaved[inst] then
        sweepStuds()
        LowGfx.StudsSaved[inst] = {
            TopSurface = top, BottomSurface = bottom,
            FrontSurface = front, BackSurface = back,
            LeftSurface = left, RightSurface = right,
        }
        local nIdx = #LowGfx.StudsList + 1
        LowGfx.StudsList[nIdx] = inst
        LowGfx.StudsIndex[inst] = nIdx
    end
    if top ~= STUD then inst.TopSurface = STUD end
    if bottom ~= STUD then inst.BottomSurface = STUD end
    if front ~= STUD then inst.FrontSurface = STUD end
    if back ~= STUD then inst.BackSurface = STUD end
    if left ~= STUD then inst.LeftSurface = STUD end
    if right ~= STUD then inst.RightSurface = STUD end
end

function LowGfx.clearAllStuds()
    LowGfx.studsToken = LowGfx.studsToken + 1
    local myTok = LowGfx.studsToken
    local list, saved = LowGfx.StudsList, LowGfx.StudsSaved
    LowGfx.studsRestoring = #list > 0
    if #list == 0 then return end
    task.spawn(function()
        local n = 0
        while #list > 0 do
            if myTok ~= LowGfx.studsToken then return end
            local obj = table.remove(list)
            LowGfx.StudsIndex[obj] = nil
            local rec = saved[obj]
            saved[obj] = nil
            if rec then pcall(restoreStuds, obj, rec) end
            n = n + 1
            if alive and n % 400 == 0 then task.wait() end
        end
        LowGfx.studsRestoring = false
    end)
end

function LowGfx.treatAllGamePart(inst)
    if not inst or not inst.Parent or not inst:IsA("BasePart") or inst:IsA("Terrain") then return end
    if State and State.mode ~= "Universal" and not (State.mode == "Lite" and (State.liteLevel or 1) == 2) then return end

    local material = inst.Material
    local isGlow = material == Enum.Material.Neon or material == Enum.Material.ForceField

    local cm = charModel(inst)
    if cm and Players:GetPlayerFromCharacter(cm) then
        if inst:FindFirstAncestorOfClass("Accessory") then return end
        if not LowGfx.isTransformPart(inst, cm) then
            if not isGlow then return end
            if isSelfBodyPart(inst) or (inst.Parent == cm and BODY_PARTS[inst.Name]) then return end
        end
        if material ~= Enum.Material.Plastic then setProp(inst, "Material", Enum.Material.Plastic) end
        if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
        if inst.CastShadow then setProp(inst, "CastShadow", false) end
        if LowGfx.lockPlastic then LowGfx.lockPlastic(inst, true) end
        return
    end

    if LowGfx.studsRestoring then
        LowGfx.studsToken = LowGfx.studsToken + 1
        LowGfx.studsRestoring = false
    end

    if inst.CastShadow then setProp(inst, "CastShadow", false) end
    if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
    if inst.MaterialVariant ~= "" then setProp(inst, "MaterialVariant", "") end

    if inst:FindFirstChildWhichIsA("Instance") then
        for _, ch in ipairs(inst:GetChildren()) do
            if ch:IsA("Decal") or ch:IsA("Texture") then
                if ch.Transparency < 1 then setProp(ch, "Transparency", 1) end
            elseif ch:IsA("SurfaceAppearance") then
                setProp(ch, "Parent", nil)
            elseif ch:IsA("SpecialMesh") then
                if ch.TextureId ~= "" then setProp(ch, "TextureId", "") end
            end
        end
    end

    if inst:IsA("MeshPart") and inst.TextureID ~= "" then
        setProp(inst, "TextureID", "")
    end

    if material ~= Enum.Material.Plastic then setProp(inst, "Material", Enum.Material.Plastic) end
    if isGlow and LowGfx.lockPlastic then LowGfx.lockPlastic(inst, true) end
    pcall(forceStuds, inst)
end
end

LowGfx.HideMapSaved = setmetatable({}, { __mode = "k" })
LowGfx.HideMapParents = {}
LowGfx.hideMapConn = nil

function LowGfx.isPlayerOnlyDesc(inst)
    if not inst then return false end
    local cur = inst
    while cur and cur ~= workspace and cur ~= game do
        if cur:IsA("Model") and Players:GetPlayerFromCharacter(cur) then
            return true
        end
        cur = cur.Parent
    end
    return false
end

function LowGfx.isNpcOrPlayerDesc(inst)
    if not inst then return false end
    local cur = inst
    while cur and cur ~= workspace and cur ~= game do
        if cur:IsA("Model") then
            if Players:GetPlayerFromCharacter(cur) then return true end
            local hum = cur:FindFirstChildOfClass("Humanoid")
            if hum and (cur:FindFirstChild("HumanoidRootPart") or cur:FindFirstChild("Head") or cur:FindFirstChild("UpperTorso") or cur:FindFirstChild("Torso")) then
                return true
            end
        end
        cur = cur.Parent
    end
    return false
end

local function hideMapSave(obj, prop, val)
    local rec = LowGfx.HideMapSaved[obj]
    if not rec then
        rec = {}
        LowGfx.HideMapSaved[obj] = rec
    end
    if rec[prop] == nil then
        local ok, cur = pcall(function() return obj[prop] end)
        if ok then rec[prop] = cur end
    end
    pcall(LowGfx.rawSet, obj, prop, val)
end

local _hmTargetCls = {
    Part = true, MeshPart = true, UnionOperation = true, WedgePart = true,
    CornerWedgePart = true, TrussPart = true, Seat = true, VehicleSeat = true,
    SpawnLocation = true, Terrain = true, Decal = true, Texture = true,
    SurfaceAppearance = true, FileMesh = true, SpecialMesh = true,
    ParticleEmitter = true, Beam = true, Trail = true, Smoke = true,
    Fire = true, Highlight = true, Sparkles = true, SurfaceGui = true,
    SelectionBox = true,
}
local function hideMapApplyOne(inst)
    if not inst or not State.hideMap or not State.enabled or not alive then return end
    local cls = inst.ClassName
    if not _hmTargetCls[cls] then return end
    if LowGfx.HideMapSaved[inst] then return end
    local curCam = workspace.CurrentCamera
    if curCam and inst:IsDescendantOf(curCam) then return end
    if isShaderObject(inst) or CONFIG.SAFE_SKIP_CLASSES[cls] then return end
    if inst:IsA("Terrain") then
        if inst.WaterTransparency < 1 then hideMapSave(inst, "WaterTransparency", 1) end
        if inst.WaterReflectance ~= 0 then hideMapSave(inst, "WaterReflectance", 0) end
        if inst.WaterWaveSize ~= 0 then hideMapSave(inst, "WaterWaveSize", 0) end
        if inst.WaterWaveSpeed ~= 0 then hideMapSave(inst, "WaterWaveSpeed", 0) end
        pcall(function()
            if inst.Decoration then hideMapSave(inst, "Decoration", false) end
        end)
        return
    end
    if inst:IsA("Model") then
        -- Không ép Model.LevelOfDetail = Disabled để tránh giữ bóng/lưới LOD xa bị dính lại
        return
    end
    if LowGfx.isPlayerOnlyDesc(inst) then return end
    if inst:IsA("BasePart") then
        if inst.LocalTransparencyModifier < 1 then hideMapSave(inst, "LocalTransparencyModifier", 1) end
        if inst.CastShadow then hideMapSave(inst, "CastShadow", false) end
        if cls == "MeshPart" and inst.TextureID ~= "" then
            hideMapSave(inst, "TextureID", "")
        end
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        if inst.Transparency < 1 then hideMapSave(inst, "Transparency", 1) end
    elseif inst:IsA("SurfaceAppearance") then
        if inst.Parent then
            LowGfx.HideMapParents[inst] = inst.Parent
            pcall(LowGfx.rawSet, inst, "Parent", nil)
        end
    elseif inst:IsA("FileMesh") then
        if inst.TextureId ~= "" then hideMapSave(inst, "TextureId", "") end
    elseif inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") or inst:IsA("Smoke") or inst:IsA("Fire") or inst:IsA("Highlight") or inst:IsA("Sparkles") or inst:IsA("SurfaceGui") then
        if inst.Enabled then hideMapSave(inst, "Enabled", false) end
    elseif inst:IsA("SelectionBox") then
        if inst.Visible then hideMapSave(inst, "Visible", false) end
    end
end

LowGfx.hideMapToken = 0
function LowGfx.setHideMap(on, instant)
    LowGfx.hideMapToken = (LowGfx.hideMapToken or 0) + 1
    local myTok = LowGfx.hideMapToken
    State.hideMap = on and true or false
    if LowGfx.hideMapConn then
        pcall(function() LowGfx.hideMapConn:Disconnect() end)
        LowGfx.hideMapConn = nil
    end
    if State.hideMap then
        if not State.enabled then return end
        local function sweepHideMap()
            local stack, sN = { workspace }, 1
            local sliceDeadline = os.clock() + 0.002
            local visited = 0
            while sN > 0 do
                if not alive or not State.hideMap or not State.enabled or myTok ~= LowGfx.hideMapToken then return false end
                local cur = stack[sN]
                stack[sN] = nil
                sN = sN - 1
                if cur and cur.Parent then
                    if cur ~= workspace then hideMapApplyOne(cur) end
                    local okC, children = pcall(function() return cur:GetChildren() end)
                    if okC and children then
                        for ci = 1, #children do
                            sN = sN + 1
                            stack[sN] = children[ci]
                        end
                    end
                end
                visited = visited + 1
                if visited % 24 == 0 and os.clock() >= sliceDeadline then
                    task.wait()
                    sliceDeadline = os.clock() + 0.002
                end
            end
            return true
        end
        task.spawn(sweepHideMap)
        LowGfx.hideMapConn = nil
    else
        local saved = LowGfx.HideMapSaved
        local savedParents = LowGfx.HideMapParents or {}
        LowGfx.HideMapSaved = setmetatable({}, { __mode = "k" })
        LowGfx.HideMapParents = {}
        local function doHideMapRestore()
            local n = 0
            for obj, par in pairs(savedParents) do
                if not instant and (not alive or State.hideMap or myTok ~= LowGfx.hideMapToken) then break end
                if obj and par then pcall(function() obj.Parent = par end) end
                n = n + 1
                if not instant and n % 300 == 0 then task.wait() end
            end
            local sliceDeadline = os.clock() + 0.002
            for obj, props in pairs(saved) do
                if not instant and (not alive or State.hideMap or myTok ~= LowGfx.hideMapToken) then break end
                if obj and type(props) == "table" then
                    if props.Parent ~= nil then
                        pcall(function() obj.Parent = props.Parent end)
                    end
                    for prop, val in pairs(props) do
                        if prop ~= "Parent" then
                            pcall(LowGfx.rawSet, obj, prop, val)
                        end
                    end
                end
                n = n + 1
                if not instant and n % 24 == 0 and os.clock() >= sliceDeadline then
                    task.wait()
                    sliceDeadline = os.clock() + 0.002
                end
            end
        end
        if instant then doHideMapRestore() else task.spawn(doHideMapRestore) end
    end
end

function LowGfx.actHideMap()
    if not State.enabled then return end
    LowGfx.setHideMap(not State.hideMap)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

do
local _L = {}
LowGfx._Lite = _L
_L.BUDGET = 0.0024
_L.MAX_PER_FRAME = 72
_L.ZERO_RANGE = NumberRange.new(0)
_L.SMOOTH = Enum.Material.SmoothPlastic
_L.GRAY = Color3.fromRGB(152, 152, 152)
_L.GRAY_VEC = Vector3.new(0.6, 0.6, 0.6)
_L.GRAY_SEQ = ColorSequence.new(_L.GRAY)
_L.HIDDEN_SEQ = NumberSequence.new(1)
_L.DECOR_KW = { "tree", "leaf", "leaves", "foliage", "canopy", "bush", "grass", "plant", "flower", "deco", "prop", "fence", "statue", "lamp", "lantern", "crate", "barrel", "cloud", "sign", "poster", "banner", "roof", "bench", "table", "chair", "rock", "boulder", "pebble", "debris", "rubble", "vase", "pot", "bottle", "box", "flag", "rope", "chain", "house", "building", "home", "cabin", "hut", "shop", "market", "store", "wall", "window", "door", "castle", "tower", "gate", "arch", "gear", "cog", "wheel", "crane", "mast", "sail", "boat", "ship", "cart", "wagon", "barrel", "rail", "balcony", "awning", "tent", "chimney", "pipe", "vine", "branch", "trunk", "log", "hedge", "shrub", "weed", "coral", "shell" }
_L.EMPTY = ""
_L.EFFECTS = { BloomEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true }
_L.X2_EFFECTS = { Smoke = true, Fire = true, Sparkles = true, PointLight = true, SpotLight = true, SurfaceLight = true, BloomEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true, ColorCorrectionEffect = true, BlurEffect = true }
_L.X4_EFFECTS = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true, Highlight = true, Explosion = true, PointLight = true, SpotLight = true, SurfaceLight = true, BloomEffect = true, SunRaysEffect = true, DepthOfFieldEffect = true, ColorCorrectionEffect = true, BlurEffect = true }
_L.LEAF_KW = { "leaf", "leaves", "foliage", "canopy", "bush", "grass", "flower" }
_L.WATER_KW = { "water", "ocean", "sea", "lake", "river", "foam", "wave", "ripple" }
_L.FX_KW = { "effect", "fx", "skill", "ability", "attack", "slash", "beam", "wave", "aura", "vfx", "proj", "hit", "burst", "shock", "blast", "orb", "bolt", "lightning", "flame", "dragon", "energy", "ring", "circle", "strike", "explosion", "spark", "glow", "muzzle", "bullet", "ray", "_worldorigin", "worldorigin", "wind", "tornado", "crater", "impact", "flash", "dome", "sphere", "soul", "guitar", "cdk", "rumble", "quake", "tremor", "venom", "dough", "magma", "ice", "light", "dark", "shadow", "buddha", "kitsune", "leopard", "phoenix", "gravity", "sound", "mammoth", "trex", "yeti", "gas", "portal", "electric", "thunder", "slice", "swing", "meteor", "spike", "claw", "fist", "kick", "tracer" }
_L.PILLAR_KW = { "pillar", "column", "pole", "post", "tower", "spawn", "portal", "bridge", "dock", "stair", "ramp", "floor", "ground", "baseplate", "island", "platform", "walkway" }
LowGfx.LiteActive = false
LowGfx.LiteBusy = false
LowGfx.liteToken = 0
LowGfx.LiteQueue = {}
LowGfx.LiteHead = 1
LowGfx.LiteTail = 0
function _L.newWeak() return setmetatable({}, { __mode = "k" }) end
LowGfx.LiteSaved = _L.newWeak()
LowGfx.LiteDetached = {}
LowGfx.LiteWorldLinks = {}
LowGfx.LiteHbLink = nil
_L.fxCache = _L.newWeak()
_L.charCache = _L.newWeak()
_L.charPlrCache = _L.newWeak()
_L.fxLocks = _L.newWeak()

function _L.clearCaches()
    _L.fxCache = _L.newWeak()
    _L.charCache = _L.newWeak()
    _L.charPlrCache = _L.newWeak()
end

function _L.clearLocks()
    for _, conns in pairs(_L.fxLocks) do
        if type(conns) == "table" then
            for i = 1, #conns do
                local c = conns[i]
                if c and c.Connected then pcall(c.Disconnect, c) end
            end
        end
    end
    _L.fxLocks = _L.newWeak()
end

function _L.hasKw(name, list)
    if not name or name == "" then return false end
    local lo = string.lower(name)
    for i = 1, #list do
        if string.find(lo, list[i], 1, true) then
            return true
        end
    end
    return false
end

function _L.isFx(inst)
    local cached = _L.fxCache[inst]
    if cached ~= nil then return cached end
    local cur = inst
    local result = false
    local depth = 0
    while cur and cur ~= workspace and cur ~= game and depth < 12 do
        local c = _L.fxCache[cur]
        if c ~= nil then
            result = c
            break
        end
        if _L.hasKw(cur.Name, _L.FX_KW) then
            result = true
            break
        end
        cur = cur.Parent
        depth = depth + 1
    end
    _L.fxCache[inst] = result
    return result
end

function _L.charInfo(inst)
    local cached = _L.charCache[inst]
    if cached ~= nil then
        return cached, _L.charPlrCache[inst] == true
    end
    local cur = inst
    local isC, isP = false, false
    local depth = 0
    while cur and cur ~= workspace and cur ~= game and depth < 10 do
        local c = _L.charCache[cur]
        if c ~= nil then
            isC = c
            isP = _L.charPlrCache[cur] == true
            break
        end
        if cur:IsA("Model") then
            if Players:GetPlayerFromCharacter(cur) then
                isC, isP = true, true
                break
            end
            if cur:FindFirstChildOfClass("Humanoid") then
                isC, isP = true, false
                break
            end
        end
        cur = cur.Parent
        depth = depth + 1
    end
    _L.charCache[inst] = isC
    _L.charPlrCache[inst] = isP
    return isC, isP
end

function _L.isGround(part)
    local s = part.Size
    local area = s.X * s.Z
    if area >= 2000 then return true end
    if not part.CanCollide then return false end
    return area >= 400 and s.Y <= 48
end

function _L.isPillar(part)
    if not part.CanCollide then return false end
    local s = part.Size
    local maxXZ = math.max(s.X, s.Z)
    if s.Y >= 14 and maxXZ <= 24 and s.Y >= maxXZ * 1.75 then
        return true
    end
    return _L.hasKw(part.Name, _L.PILLAR_KW)
end

function _L.isWater(part)
    if part.Material == Enum.Material.Water then return true end
    if _L.hasKw(part.Name, _L.WATER_KW) then return true end
    local p = part.Parent
    return p ~= nil and _L.hasKw(p.Name, _L.WATER_KW)
end

function _L.isLeaf(part)
    if part.CanCollide then return false end
    if _L.hasKw(part.Name, _L.LEAF_KW) then return true end
    local p = part.Parent
    return p ~= nil and _L.hasKw(p.Name, _L.LEAF_KW)
end

function _L.isMapDecor(part)
    -- Chi an vat trang tri map nho co dinh; KHONG xoa dao/map o xa hay chieu
    if not part.Anchored then return false end
    if part.Size.Magnitude >= 45 then return false end
    if _L.hasKw(part.Name, _L.DECOR_KW) then return true end
    local p = part.Parent
    if p and _L.hasKw(p.Name, _L.DECOR_KW) then return true end
    return false
end

function _L.setProp(obj, prop, val)
    local old = obj[prop]
    if old == val then return end
    local s = LowGfx.LiteSaved[obj]
    if not s then
        s = {}
        LowGfx.LiteSaved[obj] = s
    end
    if s[prop] == nil then s[prop] = old end
    obj[prop] = val
end

function _L.safeSet(obj, prop, val)
    pcall(_L.setProp, obj, prop, val)
end

function _L.lockFx(obj)
    if _L.fxLocks[obj] then return end
    local busy = false
    local function enforceColor()
        if busy or not LowGfx.LiteActive or (State.liteLevel or 1) ~= 3 or not obj.Parent then return end
        if obj.Color ~= _L.GRAY then
            busy = true
            obj.Color = _L.GRAY
            busy = false
        end
    end
    local function enforceMat()
        if busy or not LowGfx.LiteActive or (State.liteLevel or 1) ~= 3 or not obj.Parent then return end
        if obj.Material ~= _L.SMOOTH then
            busy = true
            obj.Material = _L.SMOOTH
            busy = false
        end
    end
    local function enforceRef()
        if busy or not LowGfx.LiteActive or (State.liteLevel or 1) ~= 3 or not obj.Parent then return end
        if obj.Reflectance ~= 0 then
            busy = true
            obj.Reflectance = 0
            busy = false
        end
    end
    local c1 = obj:GetPropertyChangedSignal("Color"):Connect(enforceColor)
    local c2 = obj:GetPropertyChangedSignal("Material"):Connect(enforceMat)
    local c3 = obj:GetPropertyChangedSignal("Reflectance"):Connect(enforceRef)
    _L.fxLocks[obj] = { c1, c2, c3 }
end

function _L.optimize(obj)
    if not obj or not obj.Parent then return end
    local cls = obj.ClassName
    if CONFIG.SAFE_SKIP_CLASSES[cls] or isShaderObject(obj) then return end
    local lvl = State.liteLevel or 1
    if cls == "Terrain" then
        _L.setProp(obj, "WaterWaveSize", 0)
        _L.setProp(obj, "WaterWaveSpeed", 0)
        _L.setProp(obj, "WaterReflectance", 0)
        return
    end
    if cls == "ParticleEmitter" then
        if lvl == 1 then
            -- Lite lv 1: giu nguyen chieu, chi giam map
            return
        elseif lvl == 2 then
            -- Lite X2: giam nhe mat do hat, KHONG cham LightEmission/Brightness/Texture de khong nhay o den
            if obj.Rate > 4 then _L.safeSet(obj, "Rate", 4) end
            return
        end
        _L.setProp(obj, "Enabled", false)
        _L.safeSet(obj, "Rate", 0)
        _L.safeSet(obj, "Lifetime", _L.ZERO_RANGE)
        _L.safeSet(obj, "LightEmission", 0)
        _L.safeSet(obj, "LightInfluence", 0)
        _L.safeSet(obj, "Brightness", 0)
        _L.safeSet(obj, "Color", _L.GRAY_SEQ)
        return
    end
    if cls == "Trail" or cls == "Beam" then
        if lvl >= 3 then
            _L.setProp(obj, "Enabled", false)
            _L.safeSet(obj, "LightEmission", 0)
            _L.safeSet(obj, "LightInfluence", 0)
            _L.safeSet(obj, "Brightness", 0)
            _L.safeSet(obj, "Texture", _L.EMPTY)
            _L.safeSet(obj, "Color", _L.GRAY_SEQ)
        end
        -- Lite lv 1 & X2: giu nguyen Trail & Beam (tranh mat chieu & o vuong den)
        return
    end
    if cls == "Highlight" then
        if lvl == 1 then return end
        if lvl >= 3 then
            _L.setProp(obj, "Enabled", false)
        else
            _L.safeSet(obj, "FillTransparency", math.max(obj.FillTransparency, 0.88))
            _L.safeSet(obj, "OutlineTransparency", 1)
        end
        return
    end
    if cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
        if lvl == 1 then
            if _L.isFx(obj) then return end
            if obj.Brightness > 0.5 then _L.safeSet(obj, "Brightness", 0.5) end
            return
        end
        _L.setProp(obj, "Enabled", false)
        _L.setProp(obj, "Brightness", 0)
        return
    end
    if cls == "Clouds" then
        if not State.graySky then _L.setProp(obj, "Enabled", false) end
        return
    end
    if cls == "Atmosphere" then
        if not State.graySky then
            _L.setProp(obj, "Density", 0)
            _L.setProp(obj, "Haze", 0)
            _L.setProp(obj, "Glare", 0)
        end
        return
    end
    local fxMap = (lvl >= 3 and _L.X4_EFFECTS) or (lvl == 2 and _L.X2_EFFECTS) or _L.EFFECTS
    if fxMap[cls] or obj:IsA("PostEffect") then
        if cls == "ColorCorrectionEffect" and isHakiEffect(obj) then return end
        _L.setProp(obj, "Enabled", false)
        return
    end
    if cls == "SurfaceAppearance" then
        local p = obj.Parent
        if p and p:IsA("BasePart") then
            local _, isPlr = _L.charInfo(p)
            if lvl >= 4 then
                if not isPlr then
                    if LowGfx.LiteDetached[obj] == nil then LowGfx.LiteDetached[obj] = p end
                    obj.Parent = nil
                end
                return
            end
            local isFx = _L.isFx(p)
            if lvl == 1 and isFx then return end
            if (isFx or not isPlr) and not _L.isWater(p) then
                if LowGfx.LiteDetached[obj] == nil then LowGfx.LiteDetached[obj] = p end
                obj.Parent = nil
            end
        end
        return
    end
    if cls == "SpecialMesh" then
        local _, isPlr = _L.charInfo(obj)
        if lvl >= 4 then
            if not isPlr then _L.setProp(obj, "TextureId", _L.EMPTY) end
            return
        end
        local isFx = _L.isFx(obj)
        if lvl == 1 and isFx then return end
        if isFx or not isPlr then
            _L.setProp(obj, "TextureId", _L.EMPTY)
            if lvl == 3 then
                _L.safeSet(obj, "VertexColor", _L.GRAY_VEC)
            end
        end
        return
    end
    if cls == "Decal" or cls == "Texture" then
        if lvl >= 4 then
            local _, isPlr = _L.charInfo(obj)
            if isPlr then return end
            _L.setProp(obj, "Transparency", 1)
            return
        end
        local isFx = _L.isFx(obj)
        if lvl == 1 and isFx then return end
        if not isFx and isCharacterDesc(obj) then return end
        local p = obj.Parent
        if p and p:IsA("BasePart") and _L.isWater(p) then return end
        _L.setProp(obj, "Transparency", 1)
        return
    end
    if cls == "Part" or cls == "MeshPart" or cls == "UnionOperation" or obj:IsA("BasePart") then
        local isChar, isPlr = _L.charInfo(obj)
        if lvl >= 4 then
            if isPlr then return end
            _L.setProp(obj, "CastShadow", false)
            _L.setProp(obj, "Reflectance", 0)
            _L.setProp(obj, "LocalTransparencyModifier", 1)
            return
        end
        local origMat = obj.Material
        local isWater = _L.isWater(obj)
        local isGlowMat = (origMat == Enum.Material.Neon or origMat == Enum.Material.ForceField)
        local isDynSkill = (not isChar and not isWater) and ((not obj.Anchored) or (isGlowMat and not obj.CanCollide))
        local isFx = isDynSkill or _L.isFx(obj)
        if isPlr and not isFx then return end
        if lvl == 1 and isFx then
            -- Lite lv 1: GIU NGUYEN 100% chieu thuc, chi giam map
            return
        end
        _L.setProp(obj, "CastShadow", false)
        _L.setProp(obj, "Reflectance", 0)
        if not isWater and lvl ~= 2 then
            _L.setProp(obj, "Material", _L.SMOOTH)
            _L.safeSet(obj, "MaterialVariant", _L.EMPTY)
            if cls == "UnionOperation" or obj:IsA("UnionOperation") then
                _L.safeSet(obj, "UsePartColor", true)
            end
            if cls == "MeshPart" then
                _L.setProp(obj, "TextureID", _L.EMPTY)
            end
        end
        if lvl == 3 then
            -- Lite X4: giu nguyen (da on)
            if isFx then
                _L.setProp(obj, "Color", _L.GRAY)
                _L.setProp(obj, "Material", _L.SMOOTH)
                _L.setProp(obj, "Reflectance", 0)
                _L.setProp(obj, "CastShadow", false)
                if obj.Transparency < 0.98 then
                    _L.setProp(obj, "LocalTransparencyModifier", 0)
                end
                _L.lockFx(obj)
            elseif not isChar and not isWater then
                if _L.isGround(obj) or _L.isPillar(obj) then
                    _L.setProp(obj, "Color", _L.GRAY)
                else
                    _L.setProp(obj, "LocalTransparencyModifier", 1)
                end
            end
        elseif lvl == 2 then
            -- Lite X2: be nguyen code ALL Game (treatAllGamePart) sang + giam map Fix Lag X3 (an la/decor nho, giu san/cot/dao o xa)
            if LowGfx.treatAllGamePart then
                pcall(LowGfx.treatAllGamePart, obj)
            end
            if isFx then
                if obj.Transparency < 0.98 then
                    _L.setProp(obj, "LocalTransparencyModifier", 0)
                end
            elseif not isChar and not isWater then
                if _L.isLeaf(obj) or (not _L.isGround(obj) and not _L.isPillar(obj) and _L.isMapDecor(obj)) then
                    _L.setProp(obj, "LocalTransparencyModifier", 1)
                end
            end
        else
            -- Lite lv 1: giam moi map (giong Scenery), giu nguyen chieu
            if not isChar and not isWater and _L.isLeaf(obj) then
                _L.setProp(obj, "LocalTransparencyModifier", 1)
            end
        end
    end
end

LowGfx.liteOptimizeOne = _L.optimize
LowGfx.restoreLiteSaved = function(instant)
    _L.clearLocks()
    _L.clearCaches()
    local detached = LowGfx.LiteDetached
    if detached then
        for obj, origParent in pairs(detached) do
            if obj and origParent and origParent.Parent ~= nil and obj.Parent == nil then
                pcall(LowGfx.rawSet, obj, "Parent", origParent)
            end
        end
        LowGfx.LiteDetached = {}
    end
    local saved = LowGfx.LiteSaved
    if not saved then
        LowGfx.LiteSaved = _L.newWeak()
        return
    end
    local t0 = os.clock()
    local n = 0
    for obj, props in pairs(saved) do
        if obj and obj.Parent then
            for prop, val in pairs(props) do
                if prop ~= "Parent" then
                    pcall(LowGfx.rawSet, obj, prop, val)
                end
            end
        end
        n = n + 1
        if not instant and n % 64 == 0 and os.clock() - t0 >= _L.BUDGET then
            task.wait()
            t0 = os.clock()
        end
    end
    LowGfx.LiteSaved = _L.newWeak()
end

function _L.clearLinks()
    for i = #LowGfx.LiteWorldLinks, 1, -1 do
        local c = LowGfx.LiteWorldLinks[i]
        if c and c.Connected then pcall(c.Disconnect, c) end
        LowGfx.LiteWorldLinks[i] = nil
    end
    if LowGfx.LiteHbLink and LowGfx.LiteHbLink.Connected then
        pcall(LowGfx.LiteHbLink.Disconnect, LowGfx.LiteHbLink)
    end
    LowGfx.LiteHbLink = nil
end

function _L.enqueue(obj)
    if not obj or not LowGfx.LiteActive or not obj.Parent then return end
    local lvl = State.liteLevel or 1
    if lvl >= 2 then
        local cls = obj.ClassName
        if _L.X4_EFFECTS[cls] then
            pcall(_L.optimize, obj)
            return
        end
        if cls == "Part" or cls == "MeshPart" or cls == "UnionOperation" or cls == "WedgePart" then
            if not _L.isFastSkillPart then
                _L.isFastSkillPart = function(o)
                    local mat = o.Material
                    return (not o.Anchored) or (not o.CanCollide) or mat == Enum.Material.Neon or mat == Enum.Material.ForceField
                end
            end
            local okP, imm = pcall(_L.isFastSkillPart, obj)
            if okP and imm then
                pcall(_L.optimize, obj)
                return
            end
        end
    end
    if (LowGfx.LiteTail - LowGfx.LiteHead) >= 12000 then return end
    LowGfx.LiteTail = LowGfx.LiteTail + 1
    LowGfx.LiteQueue[LowGfx.LiteTail] = obj
end

LowGfx.setLiteQueue = function(on, instant, onDone)
    if on then
        if LowGfx.LiteActive then
            if onDone then pcall(onDone) end
            return
        end
        LowGfx.LiteActive = true
        _L.loadDeadline = os.clock() + 4.5
        LowGfx.liteToken = (LowGfx.liteToken or 0) + 1
        local myLiteTok = LowGfx.liteToken
        _L.clearLinks()
        _L.clearLocks()
        _L.clearCaches()
        LowGfx.LiteQueue = {}
        LowGfx.LiteHead, LowGfx.LiteTail = 1, 0
        if type(LowGfx.LiteSaved) ~= "table" or getmetatable(LowGfx.LiteSaved) == nil then
            LowGfx.LiteSaved = _L.newWeak()
        end
        if type(LowGfx.LiteDetached) ~= "table" then
            LowGfx.LiteDetached = {}
        end
        local roots = { workspace, Lighting }
        for _, root in ipairs(roots) do
            table.insert(LowGfx.LiteWorldLinks, root.DescendantAdded:Connect(_L.enqueue))
        end
        for _, root in ipairs(roots) do
            task.spawn(function()
                local stack = { root }
                local top = 1
                local t0 = os.clock()
                local visited = 0
                while top > 0 do
                    if not alive or not LowGfx.LiteActive or myLiteTok ~= LowGfx.liteToken then return end
                    local cur = stack[top]
                    stack[top] = nil
                    top = top - 1
                    visited = visited + 1
                    if cur ~= root and cur.Parent then
                        pcall(_L.optimize, cur)
                    end
                    local ok, ch = pcall(cur.GetChildren, cur)
                    if ok and ch then
                        for i = 1, #ch do
                            top = top + 1
                            stack[top] = ch[i]
                        end
                    end
                    local _fast = os.clock() < (_L.loadDeadline or 0)
                    if visited % 24 == 0 and os.clock() - t0 >= (_fast and 0.0028 or 0.0018) then
                        task.wait()
                        t0 = os.clock()
                    end
                end
            end)
        end
        LowGfx.LiteHbLink = RunService.Heartbeat:Connect(function()
            if not LowGfx.LiteActive or LowGfx.LiteHead > LowGfx.LiteTail then return end
            local start = os.clock()
            local q = LowGfx.LiteQueue
            local h, t = LowGfx.LiteHead, LowGfx.LiteTail
            local processed = 0
            repeat
                local obj = q[h]
                q[h] = nil
                h = h + 1
                processed = processed + 1
                if obj and obj.Parent then pcall(_L.optimize, obj) end
            until h > t or processed >= ((os.clock() < (_L.loadDeadline or 0)) and 180 or _L.MAX_PER_FRAME) or os.clock() - start >= ((os.clock() < (_L.loadDeadline or 0)) and 0.0045 or _L.BUDGET)
            if h > t then
                LowGfx.LiteQueue = {}
                LowGfx.LiteHead, LowGfx.LiteTail = 1, 0
            else
                LowGfx.LiteHead = h
            end
        end)
    else
        if not LowGfx.LiteActive then
            if onDone then pcall(onDone) end
            return
        end
        LowGfx.LiteActive = false
        LowGfx.LiteBusy = true
        LowGfx.liteToken = (LowGfx.liteToken or 0) + 1
        local myLiteTok = LowGfx.liteToken
        _L.clearLinks()
        _L.clearLocks()
        _L.clearCaches()
        LowGfx.LiteQueue = {}
        LowGfx.LiteHead, LowGfx.LiteTail = 1, 0
        local function doRestore()
            local start = os.clock()
            if LowGfx.LiteDetached then
                for obj, origParent in pairs(LowGfx.LiteDetached) do
                    if not instant and myLiteTok ~= LowGfx.liteToken then
                        LowGfx.LiteBusy = false
                        return
                    end
                    if obj and origParent and origParent.Parent ~= nil and obj.Parent == nil then
                        pcall(LowGfx.rawSet, obj, "Parent", origParent)
                    end
                end
                if myLiteTok == LowGfx.liteToken then
                    LowGfx.LiteDetached = {}
                end
            end
            for obj, props in pairs(LowGfx.LiteSaved) do
                if not instant and myLiteTok ~= LowGfx.liteToken then
                    LowGfx.LiteBusy = false
                    return
                end
                if obj and obj.Parent then
                    for prop, val in pairs(props) do
                        if prop ~= "Parent" then
                            pcall(LowGfx.rawSet, obj, prop, val)
                        end
                    end
                end
                if not instant and os.clock() - start >= _L.BUDGET then
                    task.wait()
                    start = os.clock()
                end
            end
            if myLiteTok == LowGfx.liteToken then
                LowGfx.LiteSaved = _L.newWeak()
                LowGfx.LiteBusy = false
            end
            if onDone then pcall(onDone) end
        end
        if instant then doRestore() else task.spawn(doRestore) end
    end
end
end

LowGfx.modeSwitchToken = 0
LowGfx.pendingModeRestore = false
function LowGfx.switchMode(newMode)
    if newMode == "Combat" then newMode = "Lite" end
    if newMode ~= "Lite" and newMode ~= "Scenery" and newMode ~= "Universal" then return end
    if not State.enabled then
        State.enabled = true
    end
    LowGfx.modeSwitchToken = (LowGfx.modeSwitchToken or 0) + 1
    local myTok = LowGfx.modeSwitchToken
    local wasLowOn = (State.lowGfx or LowGfx.active or LowGfx.LiteActive or LowGfx.pendingModeRestore) and true or false
    State.mode = newMode
    if not wasLowOn then
        LowGfx.pendingModeRestore = false
        if saveSettings then pcall(saveSettings) end
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
        return
    end
    LowGfx.pendingModeRestore = true
    State.lowGfx = false
    Clean.active = false
    State.plasticSkills = false
    for _, m in ipairs({ "Combat", "Scenery", "Universal" }) do
        State.modeSettings[m] = { lowGfx = false, graySky = State.graySky and true or false }
    end
    if LowGfx.clearPlasticLocks then pcall(LowGfx.clearPlasticLocks) end
    if LowGfx.setLiteQueue then pcall(LowGfx.setLiteQueue, false, true) end
    if LowGfx.stopLow then pcall(LowGfx.stopLow, true) end
    if restoreAllMods then pcall(restoreAllMods, true) end
    if LowGfx.restoreLiteSaved then pcall(LowGfx.restoreLiteSaved, true) end
    if LowGfx.clearAllStuds then pcall(LowGfx.clearAllStuds) end
    if LowGfx.restoreEnvModsNow then pcall(LowGfx.restoreEnvModsNow) end
    if LowGfx.restoreOrigEnv then pcall(LowGfx.restoreOrigEnv) end
    LowGfx.active = false
    LowGfx.restoring = false
    LowGfx.cacheReady = false
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    task.spawn(function()
        task.wait(0.5)
        if not alive or not State.enabled or myTok ~= LowGfx.modeSwitchToken or State.mode ~= newMode then return end
        LowGfx.pendingModeRestore = false
        State.lowGfx = true
        for _, m in ipairs({ "Combat", "Scenery", "Universal" }) do
            State.modeSettings[m] = { lowGfx = true, graySky = State.graySky and true or false }
        end
        if newMode == "Lite" then
            LowGfx.LiteActive = false
            if LowGfx.setLiteQueue then pcall(LowGfx.setLiteQueue, true) end
        else
            LowGfx.active = false
            LowGfx.cacheReady = false
            Done = setmetatable({}, { __mode = "k" })
            Counted = setmetatable({}, { __mode = "k" })
            LowGfx.settleUntil = 0
            if LowGfx.startLow then pcall(LowGfx.startLow) end
        end
        if saveSettings then pcall(saveSettings) end
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    end)
end

local function stepSweep(deadline, sweepBudget)
    if not LowGfx.sweeping then return end
    local st = LowGfx.scanStack
    local lim = math.max((sweepBudget or CONFIG.LOW.SWEEP_BUDGET) * 3, 36)
    local n = 0
    while n < lim do
        local cur = LowGfx.curSweep
        if not cur then
            if LowGfx.scanHead > LowGfx.scanTail then break end
            local parentInst = st[LowGfx.scanHead]
            st[LowGfx.scanHead] = nil
            LowGfx.scanHead = LowGfx.scanHead + 1
            if parentInst and parentInst.Parent and not isShaderObject(parentInst) then
                local children = parentInst:GetChildren()
                if #children > 0 then
                    cur = { list = children, idx = 1, len = #children }
                    LowGfx.curSweep = cur
                end
            end
        end
        if cur then
            local list, idx, len = cur.list, cur.idx, cur.len
            while idx <= len and n < lim do
                if n % 8 == 0 and os.clock() >= deadline then
                    cur.idx = idx
                    return
                end
                local ch = list[idx]
                list[idx] = nil
                idx = idx + 1
                n = n + 1
                if ch and ch.Parent then
                    if not Done[ch] and not Counted[ch] then
                        push(ch)
                    end
                    local cls = ch.ClassName
                    if cls ~= "Terrain" and not CONFIG.SAFE_SKIP_CLASSES[cls] and not CONFIG.EFFECT[cls] and not CONFIG.STRIP[cls] and ch:FindFirstChildWhichIsA("Instance") ~= nil then
                        pushScan(ch)
                    end
                end
            end
            if idx > len then
                LowGfx.curSweep = nil
            else
                cur.idx = idx
            end
        end
    end
    if not LowGfx.curSweep and LowGfx.scanHead > LowGfx.scanTail then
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
    local nowClk = os.clock()
    local camMoving = nowClk < (LowGfx.camMovingUntil or 0)
    cachedChar = LocalPlayer.Character
    if nowClk - (LowGfx.cachedRootClock or 0) >= 0.5 then
        LowGfx.cachedRootClock = nowClk
        local root = cachedChar and cachedChar:FindFirstChild("HumanoidRootPart")
        LowGfx.cachedRootPos = root and root.Position or nil
    end
    local curFps = State.fps or 0
    local budgetTime = CONFIG.LOW.FRAME_TIME_BUDGET
    local itemBudget = CONFIG.LOW.BUDGET
    local sweepBudget = CONFIG.LOW.SWEEP_BUDGET
    local tgtFpsVal = targetFps()
    local targetDt = (type(tgtFpsVal) == "number" and tgtFpsVal > 0) and (1 / tgtFpsVal) or (1 / 60)
    local isCamTrickle = camMoving and nowClk >= (LowGfx.loadDeadline or 0)
    budgetTime = math.clamp(targetDt * 0.055, 0.0008, 0.0018)
    if (curFps > 0 and curFps < 45) or (LowGfx.dtEma and LowGfx.dtEma > targetDt * 1.35) then
        itemBudget = 32
        sweepBudget = 16
    elseif curFps >= 90 then
        itemBudget = 100
        sweepBudget = 52
    else
        itemBudget = 68
        sweepBudget = 34
    end
    if nowClk < (LowGfx.loadDeadline or 0) then
        budgetTime = 0.0075
        itemBudget = 260
        sweepBudget = 150
    else
        if isCamTrickle then
            budgetTime = 0.0010
            itemBudget = 24
            sweepBudget = 12
        end
        if nowClk < (LowGfx.settleUntil or 0) then
            budgetTime = budgetTime * 0.5
            itemBudget = math.max(10, math.floor(itemBudget * 0.5))
            sweepBudget = math.max(6, math.floor(sweepBudget * 0.5))
        end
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

LowGfx.addedBurstFrame = 0
LowGfx.addedBurstCount = 0

LowGfx.deferList = {}
LowGfx.deferScheduled = false
function LowGfx.deferPlasticCheck(inst)
    if State.mode == "Combat" and not State.plasticSkills then return end
    local dl = LowGfx.deferList
    if #dl >= 160 then return end
    dl[#dl + 1] = inst
    if LowGfx.deferScheduled then return end
    LowGfx.deferScheduled = true
    task.defer(function()
        LowGfx.deferScheduled = false
        local items = LowGfx.deferList
        LowGfx.deferList = {}
        if not alive or not LowGfx.active then return end
        local prevF = LowGfx.forceProp
        LowGfx.forceProp = true
        for i = 1, #items do
            local obj = items[i]
            if obj and obj.Parent then
                local c = obj.ClassName
                if State.mode == "Scenery" then
                    if CONFIG.EFFECT[c] then
                        LowGfx.sc = true
                        pcall(hideEffect, obj)
                        LowGfx.sc = false
                    elseif obj:IsA("BasePart") and obj.Transparency < 1 and not LowGfx.isTransformPart(obj) then
                        setProp(obj, "Transparency", 1, true)
                    end
                elseif State.plasticSkills then
                    if c == "ParticleEmitter" then
                        if obj.Rate > 8 then setProp(obj, "Rate", 8) end
                        if obj.Brightness > 0.5 then setProp(obj, "Brightness", 0.5) end
                    elseif c == "Beam" or c == "Trail" then
                        if obj.Brightness > 0.5 then setProp(obj, "Brightness", 0.5) end
                        elseif obj:IsA("BasePart") and obj.Material ~= Enum.Material.SmoothPlastic then
                        setProp(obj, "Material", Enum.Material.SmoothPlastic)
                        if obj.Reflectance ~= 0 then setProp(obj, "Reflectance", 0) end
                    end
                end
            end
        end
        LowGfx.forceProp = prevF
    end)
end

local function onAdded(inst)
    if not LowGfx.active then return end
    local cls = inst.ClassName
    if CONFIG.SAFE_SKIP_CLASSES[cls] then return end
    if LowGfx.cacheReady and LowGfx.cachedSet and not CONFIG.EFFECT[cls] and not LowGfx.cachedSet[inst] then
        local cn = (LowGfx.cachedTargetN or 0)
        if cn < 6500 then
            cn = cn + 1
            LowGfx.cachedSet[inst] = true
            LowGfx.cachedTargets[cn] = inst
            LowGfx.cachedTargetN = cn
        end
    end
    local nowBoost = os.clock()
    if nowBoost - (LowGfx.boostBurstFrame or 0) > 0.05 then
        LowGfx.boostBurstFrame = nowBoost
        LowGfx.boostBurstCount = 0
    end
    LowGfx.boostBurstCount = (LowGfx.boostBurstCount or 0) + 1
    if LowGfx.boostBurstCount <= 40 then
        pcall(applyLowBoostObj, inst)
    end
    local wasPooled = Done[inst] or Counted[inst]
    if wasPooled then
        Done[inst] = nil
        Counted[inst] = nil
    end
    local prevForce = LowGfx.forceProp
    if wasPooled then LowGfx.forceProp = true end
    if CONFIG.EFFECT[cls] then
        local nowC = os.clock()
        if nowC - (LowGfx.addedBurstFrame or 0) > 0.05 then
            LowGfx.addedBurstFrame = nowC
            LowGfx.addedBurstCount = 0
        end
        LowGfx.addedBurstCount = (LowGfx.addedBurstCount or 0) + 1
    end
    if cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" or cls == "Sparkles" then
        Done[inst] = true
        if inst.Enabled then pcall(LowGfx.rawSet, inst, "Enabled", false) end
        if cls == "PointLight" or cls == "SpotLight" or cls == "SurfaceLight" then
            pcall(LowGfx.rawSet, inst, "Shadows", false)
            pcall(LowGfx.rawSet, inst, "Brightness", 0)
        end
        State.stripped = State.stripped + 1
        LowGfx.forceProp = prevForce
        return
    elseif cls == "Highlight" then
        if charModel(inst) then
            Done[inst] = true
            LowGfx.forceProp = prevForce
            return
        end
        Done[inst] = true
        if inst.Enabled then setProp(inst, "Enabled", false) end
        State.stripped = State.stripped + 1
        LowGfx.forceProp = prevForce
        return
    elseif cls == "Explosion" then
        Done[inst] = true
        if inst.Visible then setProp(inst, "Visible", false) end
        State.stripped = State.stripped + 1
        LowGfx.forceProp = prevForce
        return
    elseif CONFIG.EFFECT[cls] then
        Done[inst] = true
        State.stripped = State.stripped + 1
        if State.mode == "Scenery" then
            LowGfx.sc = true
            if cls == "ParticleEmitter" then
                pcall(LowGfx.rawSet, inst, "Rate", 0)
                pcall(LowGfx.rawSet, inst, "Size", NumberSequence.new(0))
                pcall(LowGfx.rawSet, inst, "Transparency", NumberSequence.new(1))
                pcall(LowGfx.rawSet, inst, "Lifetime", NumberRange.new(0))
                pcall(LowGfx.rawSet, inst, "Speed", NumberRange.new(0))
                pcall(LowGfx.rawSet, inst, "Enabled", false)
                pcall(inst.Clear, inst)
            elseif cls == "Beam" or cls == "Trail" then
                pcall(LowGfx.rawSet, inst, "Transparency", NumberSequence.new(1))
                if cls == "Beam" then
                    pcall(LowGfx.rawSet, inst, "Width0", 0)
                    pcall(LowGfx.rawSet, inst, "Width1", 0)
                else
                    pcall(LowGfx.rawSet, inst, "Lifetime", 0)
                end
                pcall(LowGfx.rawSet, inst, "Enabled", false)
            else
                pcall(hideEffect, inst)
            end
            LowGfx.sc = false
            if LowGfx.deferPlasticCheck then LowGfx.deferPlasticCheck(inst) end
        elseif cls == "ParticleEmitter" then
            local burst = LowGfx.addedBurstCount > 4
            local cap = State.plasticSkills and (burst and 3 or 4) or (burst and 4 or 6)
            local r = math.min(math.max(inst.Rate * 0.15, math.min(inst.Rate, 1)), cap)
            pcall(LowGfx.rawSet, inst, "Rate", r)
            local lt = inst.Lifetime
            if lt and lt.Max > 0.18 then
                local mult = State.plasticSkills and 0.35 or 0.40
                local maxLt = State.plasticSkills and 0.40 or 0.50
                pcall(LowGfx.rawSet, inst, "Lifetime", NumberRange.new(math.min(lt.Min * mult, 0.22), math.min(lt.Max * mult, maxLt)))
            end
            if inst.LightEmission >= 0.5 then pcall(LowGfx.rawSet, inst, "LightEmission", 1) end
            if inst.Brightness > 0.22 then pcall(LowGfx.rawSet, inst, "Brightness", 0.22) end
            if State.plasticSkills and LowGfx.deferPlasticCheck then LowGfx.deferPlasticCheck(inst) end
        elseif cls == "Beam" or cls == "Trail" then
            local burst = LowGfx.addedBurstCount > 6
            if State.plasticSkills then
                if burst then
                    if inst.Brightness > 0.5 then pcall(LowGfx.rawSet, inst, "Brightness", 0.5) end
                else
                    if inst.Brightness > 0.5 then setProp(inst, "Brightness", 0.5) end
                    setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.5))
                    if LowGfx.deferPlasticCheck then LowGfx.deferPlasticCheck(inst) end
                end
            else
                if burst then
                    if inst.Brightness > 0.5 then pcall(LowGfx.rawSet, inst, "Brightness", 0.5) end
                else
                    if inst.Brightness > 0.5 then setProp(inst, "Brightness", 0.5) end
                    setProp(inst, "Transparency", fadeSeq(inst.Transparency, 0.60))
                end
            end
        elseif cls == "Smoke" then
            setProp(inst, "Opacity", inst.Opacity * (State.plasticSkills and 0.5 or 0.15))
        elseif cls == "Fire" then
            setProp(inst, "Size", math.max(State.plasticSkills and 1.5 or 1.0, inst.Size * (State.plasticSkills and 0.6 or 0.30)))
        end
        LowGfx.forceProp = prevForce
        return
    elseif State.plasticSkills and (cls == "SurfaceAppearance" or cls == "SpecialMesh" or cls == "Decal" or cls == "Texture") then
        local par = inst.Parent
        if par and par:IsA("BasePart") and not isSelfBodyPart(par) and not charModel(par) then
            Done[inst] = true
            if cls == "SurfaceAppearance" then
                pcall(LowGfx.rawSet, inst, "Parent", nil)
            elseif cls == "SpecialMesh" then
                if inst.TextureId ~= "" then pcall(LowGfx.rawSet, inst, "TextureId", "") end
            elseif cls == "Decal" or cls == "Texture" then
                if not par.CanCollide then pcall(LowGfx.rawSet, inst, "Transparency", 1) end
            end
            LowGfx.forceProp = prevForce
            return
        end
    elseif inst:IsA("BasePart") and not inst:IsA("Terrain") then
        local c = cachedChar or LocalPlayer.Character
        if c and inst:IsDescendantOf(c) and LowGfx.isTransformPart(inst, c) then
            Done[inst] = true
            Counted[inst] = true
            State.parts = State.parts + 1
            LowGfx.plasticize(inst, Enum.Material.SmoothPlastic)
            if inst.MaterialVariant ~= "" then setProp(inst, "MaterialVariant", "") end
            if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
            if inst.CastShadow then setProp(inst, "CastShadow", false) end
            if inst:IsA("MeshPart") then
                if inst.TextureID ~= "" then
                    local _, _, vv = inst.Color:ToHSV()
                    if vv > 0.08 then setProp(inst, "TextureID", "") end
                end
            end
            LowGfx.lockPlastic(inst, true)
            LowGfx.forceProp = prevForce
            return
        end
        if State.mode == "Scenery" and not inst.CanCollide and inst.Transparency < 1 and not isSelfBodyPart(inst) then
            local mat = inst.Material
            if mat == Enum.Material.Neon or mat == Enum.Material.ForceField or mat == Enum.Material.Glass then
                Done[inst] = true
                pcall(LowGfx.rawSet, inst, "Transparency", 1)
                pcall(LowGfx.rawSet, inst, "CastShadow", false)
                pcall(LowGfx.rawSet, inst, "Reflectance", 0)
                LowGfx.forceProp = prevForce
                return
            end
        end
        if State.plasticSkills and inst.Transparency < 0.95 and not isSelfBodyPart(inst) then
            local mat = inst.Material
            if mat ~= Enum.Material.SmoothPlastic or not inst.CanCollide then
                Done[inst] = true
                Counted[inst] = true
                State.parts = State.parts + 1
                pcall(LowGfx.rawSet, inst, "Material", Enum.Material.SmoothPlastic)
                if inst.MaterialVariant ~= "" then pcall(LowGfx.rawSet, inst, "MaterialVariant", "") end
                if inst.Reflectance ~= 0 then pcall(LowGfx.rawSet, inst, "Reflectance", 0) end
                if inst.CastShadow then pcall(LowGfx.rawSet, inst, "CastShadow", false) end
                if inst:IsA("MeshPart") and not inst.CanCollide and not charModel(inst) and inst.TextureID ~= "" then
                    pcall(LowGfx.rawSet, inst, "TextureID", "")
                end
                if mat == Enum.Material.Neon or mat == Enum.Material.ForceField or mat == Enum.Material.Glass then
                    LowGfx.lockPlastic(inst, true)
                end
                LowGfx.forceProp = prevForce
                return
            end
        end
        if (LowGfx.fastTail or 0) - (LowGfx.fastHead or 1) < 2500 then
            LowGfx.fastTail = (LowGfx.fastTail or 0) + 1
            LowGfx.fastQueue[LowGfx.fastTail] = inst
        end
        LowGfx.forceProp = prevForce
        return
    elseif CONFIG.STRIP[cls] or cls == "Accessory" or cls == "MeshPart" or cls == "SpecialMesh" or cls == "FileMesh" then
        if (LowGfx.fastTail or 0) - (LowGfx.fastHead or 1) < 4000 then
            LowGfx.fastTail = (LowGfx.fastTail or 0) + 1
            LowGfx.fastQueue[LowGfx.fastTail] = inst
        end
    elseif LowGfx.tail - LowGfx.head < ((State.fps > 0 and State.fps < 35) and 5000 or 10000) then
        push(inst)
    end
    LowGfx.forceProp = prevForce
end

local DeepScan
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
        pcall(collectgarbage, "step", 2)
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

local function startLow()
    if LowGfx.active then return end
    LowGfx.restoring = false
    LowGfx.restoreQueue, LowGfx.restoreHead, LowGfx.restoreTail = {}, 1, 0
    LowGfx.Restoring = setmetatable({}, { __mode = "k" })
    Done = setmetatable({}, { __mode = "k" })
    Counted = setmetatable({}, { __mode = "k" })
    LowGfx.retreat = nil
    LowGfx.runToken = (LowGfx.runToken or 0) + 1
    local tok = LowGfx.runToken
    LowGfx.active = true
    LowGfx.settleUntil = 0
    LowGfx.loadDeadline = os.clock() + 4.5
    clearQueue()
    pcall(applyLowEnv)
    if not alive or not LowGfx.active or tok ~= LowGfx.runToken then return end
    local function runInstantPass()
        if not alive or not LowGfx.active or tok ~= LowGfx.runToken then return end
        for _, ch in ipairs(Lighting:GetChildren()) do
            pcall(muteLightingChild, ch)
        end
        local cam = workspace.CurrentCamera
        if cam then
            LowGfx.walkDescendants(cam, 0.0020, function() return not alive or not LowGfx.active or tok ~= LowGfx.runToken end, function(inst)
                if not CONFIG.SAFE_SKIP_CLASSES[inst.ClassName] then
                    pcall(reduce, inst)
                end
            end)
        end
        if not LowGfx.cacheReady then
            LowGfx.cachedTargets = setmetatable({}, { __mode = "v" })
            LowGfx.cachedTargetN = 0
            LowGfx.cachedSet = setmetatable({}, { __mode = "k" })
            local cArr = LowGfx.cachedTargets
            local cSet = LowGfx.cachedSet
            local cN = 0
            local stack, sN = { workspace }, 1
            local t0 = os.clock()
            local visited = 0
            while sN > 0 do
                if not alive or not LowGfx.active or tok ~= LowGfx.runToken then return end
                local inst = stack[sN]
                stack[sN] = nil
                sN = sN - 1
                if inst and inst.Parent then
                    if inst ~= workspace and not CONFIG.SAFE_SKIP_CLASSES[inst.ClassName] then
                        if cN < 6500 and not cSet[inst] then
                            cSet[inst] = true
                            cN = cN + 1
                            cArr[cN] = inst
                        end
                        pcall(applyLowBoostObj, inst)
                        pcall(reduce, inst)
                    end
                    local okC, children = pcall(function() return inst:GetChildren() end)
                    if okC and children then
                        for ci = 1, #children do
                            sN = sN + 1
                            stack[sN] = children[ci]
                        end
                    end
                end
                visited = visited + 1
                if visited % 128 == 0 and (os.clock() - t0) >= 0.0055 then
                    State.pending = sN
                    task.wait()
                    t0 = os.clock()
                end
            end
            LowGfx.cachedTargetN = cN
            LowGfx.cacheReady = true
        else
            local cArr = LowGfx.cachedTargets
            local total = LowGfx.cachedTargetN or 0
            local t0 = os.clock()
            for i = 1, total do
                if not alive or not LowGfx.active or tok ~= LowGfx.runToken then return end
                local inst = cArr[i]
                if inst and inst.Parent and not CONFIG.SAFE_SKIP_CLASSES[inst.ClassName] then
                    pcall(applyLowBoostObj, inst)
                    pcall(reduce, inst)
                end
                if i % 128 == 0 and (os.clock() - t0) >= 0.0055 then
                    task.wait()
                    t0 = os.clock()
                end
            end
        end
        if DeepScan then
            DeepScan.scanning = false
            DeepScan.done = true
        end
        clearQueue()
        State.pending = 0
        pcall(applyLowEnv)
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    end
    task.spawn(runInstantPass)
end
LowGfx.startLow = startLow


local function stopLow(immediate, onDone)
    LowGfx.runToken = (LowGfx.runToken or 0) + 1
    local tok = LowGfx.runToken
    LowGfx.active = false
    LowGfx.retreat = nil
    LowGfx.ScArr, LowGfx.ScN = setmetatable({}, { __mode = "v" }), 0
    LowGfx.ScSeen = setmetatable({}, { __mode = "k" })
    clearQueue()
    LowGfx.deferList = {}
    LowGfx.deferScheduled = false
    LowGfx.NeonKept = setmetatable({}, { __mode = "k" })
    Done = setmetatable({}, { __mode = "k" })
    Counted = setmetatable({}, { __mode = "k" })
    LowGfx.deepApplyToken = (LowGfx.deepApplyToken or 0) + 1
    if DeepScan then
        DeepScan.scanning = false
        DeepScan.token = (DeepScan.token or 0) + 1
    end
    LowGfx.gfxApplyToken = (LowGfx.gfxApplyToken or 0) + 1
    if LowGfx.clearPlasticLocks then pcall(LowGfx.clearPlasticLocks) end
    pcall(restoreLowBoost)
    pcall(LowGfx.restoreEnvModsNow)
    pcall(LowGfx.restoreOrigEnv)
    if immediate then
        restoreAllMods(true)
        if LowGfx.clearAllStuds then pcall(LowGfx.clearAllStuds) end
        if LowGfx.restoreLiteSaved then pcall(LowGfx.restoreLiteSaved, true) end
        pcall(LowGfx.restoreEnvModsNow)
        pcall(LowGfx.restoreOrigEnv)
        if onDone then pcall(onDone) end
    else
        local pendingList, pN = {}, 0
        for obj, props in pairs(Mods) do
            if obj and props then
                pN = pN + 1
                pendingList[pN] = { obj, props }
            end
        end
        for obj, props in pairs(LowGfx.Restoring) do
            if obj and props and not Mods[obj] then
                pN = pN + 1
                pendingList[pN] = { obj, props }
            end
        end
        for obj, props in pairs(DetachedMods) do
            if obj and type(props) == "table" and not Mods[obj] and not LowGfx.Restoring[obj] then
                pN = pN + 1
                pendingList[pN] = { obj, props }
            end
        end
        LowGfx.restoreQueue, LowGfx.restoreHead, LowGfx.restoreTail, LowGfx.restoring = {}, 1, 0, false
        Missing = setmetatable({}, { __mode = "k" })
        Done = setmetatable({}, { __mode = "k" })
        Counted = setmetatable({}, { __mode = "k" })
        LowGfx.ScArr, LowGfx.ScN, LowGfx.ScSeen = setmetatable({}, { __mode = "v" }), 0, setmetatable({}, { __mode = "k" })
        if pN > 0 then
            task.spawn(function()
                local t0 = os.clock()
                for i = 1, pN do
                    if not alive or tok ~= LowGfx.runToken then return end
                    local rec = pendingList[i]
                    if rec and rec[1] and rec[2] then
                        pcall(restoreOneMod, rec[1], rec[2])
                        Mods[rec[1]] = nil
                        LowGfx.Restoring[rec[1]] = nil
                        DetachedMods[rec[1]] = nil
                    end
                    if i % 24 == 0 and (os.clock() - t0) >= 0.0025 then
                        task.wait()
                        t0 = os.clock()
                    end
                end
                if alive and tok == LowGfx.runToken then
                    if LowGfx.clearAllStuds then pcall(LowGfx.clearAllStuds) end
                    if LowGfx.restoreLiteSaved then pcall(LowGfx.restoreLiteSaved, false) end
                    pcall(LowGfx.restoreEnvModsNow)
                    pcall(LowGfx.restoreOrigEnv)
                    pcall(restoreRobloxGfxLevel)
                    if onDone then pcall(onDone) end
                end
            end)
        elseif onDone then
            task.defer(function()
                if alive and tok == LowGfx.runToken then pcall(onDone) end
            end)
        end
    end
    pcall(restoreRobloxGfxLevel)
    if State.graySky and enforceGraySkyObjects then pcall(enforceGraySkyObjects) end
    State.gfxLevel = "AUTO"
    State.stripped, State.faint, State.parts = 0, 0, 0
end

local function setLowGfx(on)
    State.lowGfx = on and true or false
    if State.modeSettings then
        for _, m in ipairs({ "Combat", "Scenery", "Universal" }) do
            if State.modeSettings[m] then State.modeSettings[m].lowGfx = State.lowGfx end
        end
    end
    if State.mode == "Lite" then
        Clean.active = false
        if State.lowGfx and State.enabled then
            if LowGfx.setLiteQueue then pcall(LowGfx.setLiteQueue, true) end
        else
            if LowGfx.setLiteQueue then pcall(LowGfx.setLiteQueue, false, true) end
        end
    elseif State.lowGfx and State.enabled then
        Done = setmetatable({}, { __mode = "k" })
        Counted = setmetatable({}, { __mode = "k" })
        startLow()
    else
        Clean.active = false
        stopLow(true)
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

LowGfx.setLowGfx = setLowGfx

local function applyEnabled(on)
    local nextOn = on and true or false
    if not nextOn then
        if State.enabled then
            LowGfx.PausedBySystem = {
                lowGfx = State.lowGfx,
                fullBright = State.fullBright,
                noFog = State.noFog,
                noSound = State.noSound,
                stopFarAnim = State.stopFarAnim,
                graySky = State.graySky,
                hideMap = State.hideMap,
                plasticSkills = State.plasticSkills,
                render3D = State.render3d,
            }
        end
        State.enabled = false
        applyFps()
        setRender3D(true)
        State.overSince = nil
        Clean.active = false
        if DeepScan then
            DeepScan.scanning = false
            DeepScan.token = (DeepScan.token or 0) + 1
        end
        if LowGfx.clearPlasticLocks then pcall(LowGfx.clearPlasticLocks) end
        if State.fullBright then pcall(setFullBright, false) end
        if State.noSound then pcall(setNoSound, false) end
        if State.stopFarAnim then pcall(setStopFarAnim, false) end
        if LowGfx.LiteActive then pcall(LowGfx.setLiteQueue, false, true) end
        if State.noFog then pcall(setNoFog, false) end
        if State.graySky then pcall(setGraySky, false) end
        if State.hideMap then pcall(LowGfx.setHideMap, false, true) end
        if State.plasticSkills then State.plasticSkills = false end
        stopLow(true)
        pcall(restoreRobloxGfxLevel)
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
        return
    end
    State.enabled = true
    local snap = LowGfx.PausedBySystem
    LowGfx.PausedBySystem = nil
    applyFps()
    if snap then
        if snap.graySky then pcall(setGraySky, true) end
        if snap.fullBright then pcall(setFullBright, true) end
        if snap.noSound then pcall(setNoSound, true) end
        if snap.stopFarAnim then pcall(setStopFarAnim, true) end
        if snap.noFog then pcall(setNoFog, true) end
        if snap.plasticSkills then State.plasticSkills = true end
        if snap.hideMap then pcall(LowGfx.setHideMap, true) end
        if snap.lowGfx or State.lowGfx then
            State.lowGfx = true
            startLow()
        end
        if snap.render3D == false then setRender3D(false) end
    else
        if State.lowGfx then startLow() end
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

local gui

local function destroy()
    if not alive then return end
    LowGfx.rejoinActive = false
    if LowGfx.plasticToken then LowGfx.plasticToken = LowGfx.plasticToken + 1 end
    if State.hideMap then pcall(LowGfx.setHideMap, false, true) end
    pcall(setNoSound, false)
    pcall(setStopFarAnim, false)
    pcall(setNoFog, false)
    pcall(setFullBright, false)
    if LowGfx.LiteActive then pcall(LowGfx.setLiteQueue, false, true) end
    alive = false
    if LowGfx.soundServiceConn then
        pcall(function() LowGfx.soundServiceConn:Disconnect() end)
        LowGfx.soundServiceConn = nil
    end
    if setMouseUnlock then pcall(setMouseUnlock, false) end
    if Overlay3D and Overlay3D.gui then pcall(function() Overlay3D.gui:Destroy() end) Overlay3D.gui = nil end
    LowGfx.cacheReady = false
    LowGfx.cachedTargets = nil
    LowGfx.cachedTargetN = 0
    LowGfx.cachedSet = nil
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

local function suppressSceneryDelayedFx(inst)
    if not alive or not LowGfx.active or State.mode ~= "Scenery" or not inst or not inst.Parent then return end
    if inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") or inst:IsA("Smoke") or inst:IsA("Fire") or inst:IsA("Sparkles") or inst:IsA("Explosion") then
        pcall(function() inst.Enabled = false end)
        if inst:IsA("ParticleEmitter") then
            pcall(function() inst.Rate = 0 end)
            pcall(function() inst.Transparency = NumberSequence.new(1) end)
            pcall(inst.Clear, inst)
        elseif inst:IsA("Beam") or inst:IsA("Trail") then
            pcall(function() inst.Transparency = NumberSequence.new(1) end)
        end
    elseif inst:IsA("Light") then
        pcall(function() inst.Enabled = false end)
        pcall(function() inst.Brightness = 0 end)
    elseif inst:IsA("Highlight") then
        pcall(function() inst.Enabled = false end)
        pcall(function() inst.FillTransparency = 1 end)
        pcall(function() inst.OutlineTransparency = 1 end)
    elseif inst:IsA("BasePart") and not inst.CanCollide and not isSelfBodyPart(inst) then
        local mat = inst.Material
        if mat == Enum.Material.Neon or mat == Enum.Material.ForceField or mat == Enum.Material.Glass then
            pcall(function() inst.Transparency = 1 end)
            pcall(function() inst.Material = Enum.Material.Plastic end)
        end
    end
end
LowGfx.stopLow = stopLow

LowGfx.SoundSaved = setmetatable({}, { __mode = "k" })
LowGfx.soundServiceConn = nil
LowGfx.soundToken = 0
local SoundService = game:GetService("SoundService")

local function muteOneSound(inst)
    if not inst or not State.noSound or not State.enabled or not alive then return end
    if inst:IsA("Sound") then
        local saved = LowGfx.SoundSaved[inst]
        if saved == nil then
            LowGfx.SoundSaved[inst] = { vol = inst.Volume }
        end
        if inst.Volume > 0 then
            pcall(function() inst.Volume = 0 end)
        end
    elseif inst:IsA("SoundEffect") then
        local saved = LowGfx.SoundSaved[inst]
        if saved == nil then
            LowGfx.SoundSaved[inst] = { en = inst.Enabled }
        end
        if inst.Enabled then
            pcall(function() inst.Enabled = false end)
        end
    end
end

local function restoreAllSounds()
    for inst, saved in pairs(LowGfx.SoundSaved) do
        if inst and inst.Parent then
            if saved.vol ~= nil then
                pcall(function() inst.Volume = saved.vol end)
            elseif saved.en ~= nil then
                pcall(function() inst.Enabled = saved.en end)
            end
        end
        LowGfx.SoundSaved[inst] = nil
    end
end

local function setNoSound(on)
    local nextOn = on and true or false
    State.noSound = nextOn
    LowGfx.soundToken = (LowGfx.soundToken or 0) + 1
    local tok = LowGfx.soundToken
    if LowGfx.soundServiceConn then
        pcall(function() LowGfx.soundServiceConn:Disconnect() end)
        LowGfx.soundServiceConn = nil
    end
    if nextOn and State.enabled then
        LowGfx.soundServiceConn = SoundService.DescendantAdded:Connect(function(inst)
            if alive and State.enabled and State.noSound then
                muteOneSound(inst)
            end
        end)
        task.spawn(function()
            local roots = { SoundService, workspace }
            local budget = 0.0020
            for _, root in ipairs(roots) do
                if not alive or not State.enabled or not State.noSound or LowGfx.soundToken ~= tok then return end
                LowGfx.walkDescendants(root, budget, function() return not alive or not State.enabled or not State.noSound or LowGfx.soundToken ~= tok end, function(inst)
                    local cls = inst.ClassName
                    if cls == "Sound" or cls == "ReverbSoundEffect" or cls == "EqualizerSoundEffect" or cls == "CompressorSoundEffect" or cls == "DistortionSoundEffect" or cls == "EchoSoundEffect" or cls == "FlangeSoundEffect" or cls == "PitchShiftSoundEffect" or cls == "TremoloSoundEffect" or cls == "ChorusSoundEffect" then
                        muteOneSound(inst)
                    end
                end)
            end
        end)
    else
        restoreAllSounds()
    end
end

LowGfx.FarAnimSaved = setmetatable({}, { __mode = "k" })
LowGfx.farAnimToken = 0
local FAR_ANIM_DIST = 100
local FAR_ANIM_DIST_SQ = FAR_ANIM_DIST * FAR_ANIM_DIST
local FAR_ANIM_WAIT = 0.6

local function restoreAllFarAnims()
    for track, spd in pairs(LowGfx.FarAnimSaved) do
        pcall(function() track:AdjustSpeed(spd) end)
        LowGfx.FarAnimSaved[track] = nil
    end
end

local function processModelFarAnim(model, myPos, myChar)
    if not model or model == myChar or not model:IsA("Model") then return end
    local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
    if not root or not root:IsA("BasePart") then return end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    local animator = hum:FindFirstChildOfClass("Animator") or hum
    local delta = root.Position - myPos
    local distSq = delta.X * delta.X + delta.Y * delta.Y + delta.Z * delta.Z
    local isFar = distSq > FAR_ANIM_DIST_SQ
    local ok, tracks = pcall(function() return animator:GetPlayingAnimationTracks() end)
    if not ok or not tracks then return end
    for i = 1, #tracks do
        local tr = tracks[i]
        if isFar then
            if LowGfx.FarAnimSaved[tr] == nil then
                local curSpd = tr.Speed
                if curSpd ~= 0 then
                    LowGfx.FarAnimSaved[tr] = curSpd
                    pcall(function() tr:AdjustSpeed(0) end)
                end
            end
        else
            local savedSpd = LowGfx.FarAnimSaved[tr]
            if savedSpd ~= nil then
                LowGfx.FarAnimSaved[tr] = nil
                pcall(function() tr:AdjustSpeed(savedSpd) end)
            end
        end
    end
end

local function setStopFarAnim(on)
    local nextOn = on and true or false
    State.stopFarAnim = nextOn
    LowGfx.farAnimToken = (LowGfx.farAnimToken or 0) + 1
    local tok = LowGfx.farAnimToken
    if nextOn and State.enabled then
        task.spawn(function()
            local npcFolders = { "Enemies", "NPCs", "Characters" }
            while alive and State.enabled and State.stopFarAnim and LowGfx.farAnimToken == tok do
                local lp = Players.LocalPlayer
                local myChar = lp and lp.Character
                local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar.PrimaryPart)
                if myRoot then
                    local myPos = myRoot.Position
                    for _, plr in ipairs(Players:GetPlayers()) do
                        if plr ~= lp and plr.Character then
                            processModelFarAnim(plr.Character, myPos, myChar)
                        end
                    end
                    for _, fname in ipairs(npcFolders) do
                        local folder = workspace:FindFirstChild(fname)
                        if folder then
                            for _, child in ipairs(folder:GetChildren()) do
                                processModelFarAnim(child, myPos, myChar)
                            end
                        end
                    end
                end
                task.wait(FAR_ANIM_WAIT)
            end
        end)
    else
        restoreAllFarAnims()
    end
end

track(workspace.DescendantRemoving:Connect(function(inst)
    if LowGfx.untrackStuds and LowGfx.StudsIndex and LowGfx.StudsIndex[inst] then
        LowGfx.untrackStuds(inst)
    end
end))

track(workspace.DescendantAdded:Connect(function(inst)
    if State.enabled and State.noSound then
        muteOneSound(inst)
    end
    if State.enabled and State.hideMap then
        hideMapApplyOne(inst)
    end
    if LowGfx.active and not CONFIG.SAFE_SKIP_CLASSES[inst.ClassName] then
        onAdded(inst)
        if State.mode == "Scenery" then
            local cls = inst.ClassName
            if cls == "ParticleEmitter" or cls == "Beam" or cls == "Trail" or cls == "Highlight" or cls == "Smoke" or cls == "Fire" or cls == "Sparkles" then
                suppressSceneryDelayedFx(inst)
                task.delay(0.35, function()
                    if alive and LowGfx.active and State.mode == "Scenery" and inst.Parent then
                        suppressSceneryDelayedFx(inst)
                    end
                end)
            elseif cls == "Model" or inst:IsA("BasePart") then
                suppressSceneryDelayedFx(inst)
            end
        end
    end
end))

local function sweepCharPlastic(ch)
    if not alive or not LowGfx.active or not ch or not ch.Parent then return end
    cachedChar = ch
    task.spawn(function()
        local stack, sN = { ch }, 1
        local n = 0
        while sN > 0 do
            if not alive or not LowGfx.active or not ch.Parent then return end
            local cur = stack[sN]
            stack[sN] = nil
            sN = sN - 1
            if cur ~= ch and cur.Parent and not CONFIG.SAFE_SKIP_CLASSES[cur.ClassName] and not isSelfBodyPart(cur) and not cur:FindFirstAncestorOfClass("Accessory") then
                Done[cur] = nil
                Counted[cur] = nil
                if (LowGfx.fastTail or 0) - (LowGfx.fastHead or 1) < 4000 then
                    LowGfx.fastTail = (LowGfx.fastTail or 0) + 1
                    LowGfx.fastQueue[LowGfx.fastTail] = cur
                end
            end
            local okC, children = pcall(function() return cur:GetChildren() end)
            if okC and children then
                for i = 1, #children do
                    sN = sN + 1
                    stack[sN] = children[i]
                end
            end
            n = n + 1
            if n % 40 == 0 then task.wait() end
        end
    end)
end

track(LocalPlayer.CharacterAdded:Connect(function(newChar)
    cachedChar = newChar
    if LowGfx.active then
        task.delay(0.2, function() sweepCharPlastic(newChar) end)
    end
end))

track(Lighting.ChildAdded:Connect(function(e)
    if LowGfx.active then
        task.defer(function()
            if LowGfx.active then pcall(muteLightingChild, e) end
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

do
    local frames, last, lastWatch = 0, os.clock(), 0
    track(RunService.Heartbeat:Connect(function(dt)
        if not alive then return end
        frames = frames + 1
        local nowClk = os.clock()
        if dt and dt > 0 then
            local ema = LowGfx.dtEma
            LowGfx.dtEma = ema and (ema * 0.92 + dt * 0.08) or dt
        end
        local hasWork = LowGfx.active and (LowGfx.sweeping or LowGfx.head <= LowGfx.tail or (LowGfx.fastHead or 1) <= (LowGfx.fastTail or 0) or LowGfx.retreat)
        if hasWork and frames % 3 == 0 then
            local cam = workspace.CurrentCamera
            if cam then
                local lv = cam.CFrame.LookVector
                local prev = LowGfx.lastCamLook
                if prev and lv:Dot(prev) < 0.9993 then
                    LowGfx.camMovingUntil = nowClk + 0.18
                end
                LowGfx.lastCamLook = lv
            end
        end
        if nowClk - last >= CONFIG.FPS_SAMPLE then
            local rawFps = frames / (nowClk - last)
            State.fps = (State.fps <= 0) and rawFps or (State.fps * 0.7 + rawFps * 0.3)
            frames, last = 0, nowClk
            if LowGfx.fpsHud and State.uiHidden then
                local fc = State.fps >= 45 and "#4ade80" or (State.fps >= 25 and "#fbbf24" or "#f87171")
                local curR = LowGfx.lastRam or 0
                local k = State.level
                local th = State.levels[k]
                local rc = curR >= th and "#f87171" or "#4ade80"
                local pg = currentPing()
                local pc = pg < 100 and "#4ade80" or (pg < 200 and "#fbbf24" or "#f87171")
                local hudTxt = ('FPS: <font color="%s">%.0f</font> | RAM(%s): <font color="%s">%d MB</font> | PING: <font color="%s">%d ms</font>'):format(fc, State.fps, k, rc, curR, pc, pg)
                if hudTxt ~= LowGfx.lastHudTxt then
                    LowGfx.lastHudTxt = hudTxt
                    pcall(function() LowGfx.fpsHud.Text = hudTxt end)
                end
            end
            if nowClk - lastWatch >= 3 then
                lastWatch = nowClk
                if gui and not gui.Parent then pcall(mountGui) end
                if gui and not gui.Enabled then pcall(function() gui.Enabled = true end) end
                if mini and not mini.Visible then pcall(function() mini.Visible = true end) end
                if LowGfx.lastLoopBeat and nowClk - LowGfx.lastLoopBeat > 6 then
                    pcall(LowGfx.startMainLoop)
                end
            end
        end
        if hasWork and (nowClk < (LowGfx.loadDeadline or 0) or frames % 2 == 0) then pcall(processQueue) elseif LowGfx.restoring and frames % 2 == 0 then pcall(processRestoreQueue) end
    end))
end

local saveSettings
LowGfx.teleportQueued = false

local function getQueueOnTeleport()
    if type(queue_on_teleport) == "function" then return queue_on_teleport end
    if type(queueonteleport) == "function" then return queueonteleport end
    if syn and type(syn.queue_on_teleport) == "function" then return syn.queue_on_teleport end
    if fluxus and type(fluxus.queue_on_teleport) == "function" then return fluxus.queue_on_teleport end
    if krnl and type(krnl.queue_on_teleport) == "function" then return krnl.queue_on_teleport end
    return nil
end

local function queueAutoLoad(force)
    if not State.autoLoad then return end
    if not force and LowGfx.teleportQueued then return end
    local qot = getQueueOnTeleport()
    if not qot then return end
    if type(CONFIG.RAW_URL) ~= "string" or not CONFIG.RAW_URL:match("^https?://") then return end
    local sep = CONFIG.RAW_URL:find("?", 1, true) and "&" or "?"
    local payload = ('if not game:IsLoaded() then game.Loaded:Wait() end; task.wait(1.2); local okH,s=pcall(function() return game:HttpGet(%q .. %q .. tostring(os.time()), true) end); if not okH or type(s)~="string" then warn("[KatoAutoLoad] HttpGet failed:",s); return end; local fn,errC=loadstring(s); if not fn then warn("[KatoAutoLoad] loadstring failed:",errC); return end; local okE,errE=pcall(fn); if not okE then warn("[KatoAutoLoad] run failed:",errE) end'):format(CONFIG.RAW_URL, sep .. "_t=")
    local okQ, errQ = pcall(qot, payload)
    if okQ then
        LowGfx.teleportQueued = true
    else
        warn("[KatoAutoLoad] qot failed:", errQ)
    end
end

pcall(function()
    track(LocalPlayer.OnTeleport:Connect(function(state)
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
            if State.autoLoad and not LowGfx.teleportQueued then
                pcall(queueAutoLoad, false)
            end
        elseif state == Enum.TeleportState.Failed then
            LowGfx.teleportQueued = false
            if State.autoLoad then
                task.delay(0.5, function()
                    if alive and State.autoLoad then pcall(queueAutoLoad, true) end
                end)
            end
        end
    end))
end)

pcall(function()
    track(game.Close:Connect(onExit))
end)
pcall(function()
    if type(game.BindToClose) == "function" then
        game:BindToClose(onExit)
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
    bg = Color3.fromRGB(14, 17, 26), bar = Color3.fromRGB(22, 27, 40),
    card = Color3.fromRGB(24, 30, 44), btn = Color3.fromRGB(38, 46, 66),
    on = Color3.fromRGB(40, 178, 108), off = Color3.fromRGB(196, 62, 74),
    sel = Color3.fromRGB(64, 122, 240), reset = Color3.fromRGB(212, 132, 34),
    save = Color3.fromRGB(44, 138, 186),
    text = Color3.fromRGB(236, 241, 252), dim = Color3.fromRGB(148, 160, 188),
}
LowGfx.FONT = Enum.Font.GothamMedium
LowGfx._PANEL_W = 640
LowGfx._PANEL_H = 410
CONFIG.START_POS = UDim2.fromOffset(60, 40)
CONFIG.MINI_POS = UDim2.fromOffset(8, 64)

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
    Name = "Main", Size = UDim2.fromOffset(LowGfx._PANEL_W, LowGfx._PANEL_H), Position = CONFIG.START_POS,
    BackgroundColor3 = Color3.fromRGB(11, 13, 20), BorderSizePixel = 0, Active = true,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 14) }, main)
new("UIStroke", { Color = Color3.fromRGB(78, 108, 178), Thickness = 1.6, Transparency = 0.05 }, main)
new("Frame", {
    Name = "TopAccent",
    Position = UDim2.new(0, 14, 0, 0),
    Size = UDim2.new(1, -28, 0, 2),
    BackgroundColor3 = Color3.fromRGB(76, 148, 255),
    BorderSizePixel = 0,
    ZIndex = 10,
}, main)
local mainScale = new("UIScale", { Scale = 1 }, main)

local titleBar = new("TextButton", {
    Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Color3.fromRGB(16, 20, 32), BorderSizePixel = 0,
    Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = Color3.fromRGB(238, 244, 255), AutoButtonColor = false,
    Text = "      KATO MONITOR  •  AFK EDITION", TextXAlignment = Enum.TextXAlignment.Left,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 14) }, titleBar)
new("Frame", {
    Position = UDim2.new(0, 0, 1, -1), Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = Color3.fromRGB(46, 58, 86), BorderSizePixel = 0,
}, titleBar)
LowGfx._titleDot = new("Frame", {
    AnchorPoint = Vector2.new(0, 0.5),
    Position = UDim2.new(0, 12, 0.5, 0),
    Size = UDim2.fromOffset(8, 8),
    BackgroundColor3 = Color3.fromRGB(76, 148, 255),
    BorderSizePixel = 0,
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, LowGfx._titleDot)
LowGfx._topHideBtn = new("TextButton", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -8, 0.5, 0),
    Size = UDim2.fromOffset(26, 22),
    BackgroundColor3 = Color3.fromRGB(32, 38, 56),
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    TextSize = 15,
    TextColor3 = Color3.fromRGB(205, 218, 245),
    Text = "–",
    AutoButtonColor = true,
}, titleBar)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, LowGfx._topHideBtn)
onClick(LowGfx._topHideBtn, titleBar, function() LowGfx.setHidden(true) end)

LowGfx._pinnedNotice = new("TextLabel", {
    Name = "PinnedNotice",
    Position = UDim2.fromOffset(8, 40),
    Size = UDim2.new(1, -16, 0, 40),
    BackgroundColor3 = Color3.fromRGB(20, 25, 39),
    BorderSizePixel = 0,
    Font = Enum.Font.GothamMedium,
    TextSize = 11,
    RichText = true,
    TextWrapped = true,
    TextColor3 = Color3.fromRGB(245, 208, 118),
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Center,
    Text = '<font color="#93c5fd"><b>Lưu ý: Script này do Kato (ý tưởng, thiết kế &amp; kiểm thử) cùng Gemini, Claude và ChatGPT (viết code &amp; sửa lỗi) hợp tác thực hiện.</b></font>\nCó hỗ trợ Fixlag mọi game trên Roblox (không áp dụng cho game có BOT hoặc AI có chức năng ANTI BYPASS CHEATING)',
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, LowGfx._pinnedNotice)
new("UIStroke", { Color = Color3.fromRGB(78, 68, 42), Thickness = 1, Transparency = 0.45 }, LowGfx._pinnedNotice)

local function column(x, w, isCard)
    local sf = new("ScrollingFrame", {
        Position = UDim2.fromOffset(x, 84), Size = UDim2.fromOffset(w, LowGfx._PANEL_H - 92),
        BackgroundColor3 = Color3.fromRGB(16, 20, 32),
        BackgroundTransparency = isCard and 0 or 1,
        BorderSizePixel = 0, Active = true,
        ScrollBarThickness = 3, ScrollBarImageColor3 = Color3.fromRGB(92, 118, 178),
        CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
        ScrollingDirection = Enum.ScrollingDirection.Y,
    }, main)
    if isCard then
        new("UICorner", { CornerRadius = UDim.new(0, 10) }, sf)
        new("UIStroke", { Color = Color3.fromRGB(46, 56, 82), Thickness = 1, Transparency = 0.25 }, sf)
        new("UIPadding", {
            PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
            PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
        }, sf)
    end
    return sf
end
local left = column(10, 304, false)
local right = column(322, LowGfx._PANEL_W - 334, true)

local function label(y, h, text, color)
    return new("TextLabel", {
        Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(284, h),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
        RichText = true, TextColor3 = color or Color3.fromRGB(132, 152, 202), TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, Text = text,
    }, left)
end

local info = new("TextLabel", {
    LayoutOrder = 1,
    Size = UDim2.new(1, -4, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = 14, RichText = true, TextWrapped = true,
    TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Top, Text = "",
}, right)

local function makeButton(text, x, y, w, h, fn)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = C.btn, BorderSizePixel = 0, Font = Enum.Font.GothamSemibold, TextSize = 13.5,
        TextWrapped = true, TextColor3 = C.text, Text = text, AutoButtonColor = true,
    }, left)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
    new("UIStroke", { Color = Color3.fromRGB(82, 102, 144), Thickness = 1, Transparency = 0.22 }, b)
    onClick(b, left, fn)
    return b
end

LowGfx._TweenSvc = game:GetService("TweenService")
LowGfx._SwMeta = setmetatable({}, { __mode = "k" })

local function makeSwitch(text, x, y, w, h, fn)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = Color3.fromRGB(19, 24, 37), BorderSizePixel = 0,
        Text = "", AutoButtonColor = false,
    }, left)
    new("UICorner", { CornerRadius = UDim.new(0, 11) }, b)
    local st = new("UIStroke", { Color = Color3.fromRGB(68, 82, 114), Thickness = 1, Transparency = 0.18 }, b)
    local tw = (w >= 200) and 40 or 32
    local th = (w >= 200) and 20 or 18
    local ks = th - 4
    local lbl = new("TextLabel", {
        Position = UDim2.fromOffset(8, 0),
        Size = UDim2.new(1, -(tw + 16), 1, 0),
        BackgroundTransparency = 1,
        Font = LowGfx.FONT,
        TextSize = (w >= 200) and 14 or 12.5,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = text,
    }, b)
    local trackF = new("Frame", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -6, 0.5, 0),
        Size = UDim2.fromOffset(tw, th),
        BackgroundColor3 = Color3.fromRGB(64, 72, 92),
        BorderSizePixel = 0,
    }, b)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, trackF)
    local knob = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 2, 0.5, 0),
        Size = UDim2.fromOffset(ks, ks),
        BackgroundColor3 = Color3.fromRGB(245, 248, 255),
        BorderSizePixel = 0,
    }, trackF)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, knob)
    LowGfx._SwMeta[b] = { lbl = lbl, track = trackF, knob = knob, stroke = st, tw = tw, ks = ks, state = nil }
    onClick(b, left, fn)
    return b
end

local function setSwitch(b, isOn, labelText)
    local m = b and LowGfx._SwMeta[b]
    if not m then return end
    if labelText and m.lbl.Text ~= labelText then m.lbl.Text = labelText end
    local on = isOn and true or false
    if m.state == on then return end
    m.state = on
    local targetCol = on and C.on or Color3.fromRGB(68, 74, 94)
    local strokeCol = on and Color3.fromRGB(58, 178, 118) or Color3.fromRGB(52, 60, 82)
    local targetPos = on and UDim2.new(0, m.tw - m.ks - 2, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
    m.track.BackgroundColor3 = targetCol
    m.knob.Position = targetPos
    m.stroke.Color = strokeCol
end


local mini
LowGfx.refreshUI = nil

LowGfx.fpsHud = nil
LowGfx.ramAlertHud = new("Frame", {
    Name = "RamAlertToast",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -16, 0, 16),
    Size = UDim2.fromOffset(300, 56),
    BackgroundColor3 = Color3.fromRGB(26, 14, 18),
    BackgroundTransparency = 0.08,
    BorderSizePixel = 0,
    Visible = false,
    Active = false,
    Selectable = false,
    ZIndex = 100,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, LowGfx.ramAlertHud)
new("UIStroke", { Color = Color3.fromRGB(255, 86, 86), Thickness = 1.8, Transparency = 0.1 }, LowGfx.ramAlertHud)
LowGfx.ramAlertLbl = new("TextLabel", {
    Position = UDim2.fromOffset(12, 6),
    Size = UDim2.new(1, -24, 1, -12),
    BackgroundTransparency = 1,
    Font = Enum.Font.GothamBold,
    TextSize = 13,
    TextWrapped = true,
    TextColor3 = Color3.fromRGB(255, 224, 224),
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Center,
    Active = false,
    Selectable = false,
    ZIndex = 101,
    Text = "",
}, LowGfx.ramAlertHud)
LowGfx.lastRamToast = 0
LowGfx.ramToastHideAt = 0

function LowGfx.setHidden(v)
    State.uiHidden = v and true or false
    if State.uiHidden then if LowGfx.gfxDropdown then LowGfx.gfxDropdown.Visible = false end if LowGfx.renderThemeDrop then LowGfx.renderThemeDrop.Visible = false end if LowGfx.liteDropdown then LowGfx.liteDropdown.Visible = false end end
    main.Visible = not State.uiHidden
    if LowGfx.fpsHud then LowGfx.fpsHud.Visible = State.uiHidden end
    if LowGfx.syncMouseUnlock then pcall(LowGfx.syncMouseUnlock) end
    if not State.uiHidden then
        ENV.Kato_Z = (ENV.Kato_Z or 1000) + 1
        gui.DisplayOrder = ENV.Kato_Z
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

function LowGfx.actToggle() applyEnabled(not State.enabled) end
function LowGfx.actRender()
    if not State.enabled then return end
    setRender3D(not State.render3d)
end
function LowGfx.actLow()
    if not State.enabled then return end
    LowGfx.userTouched = true
    setLowGfx(not State.lowGfx)
end
function LowGfx.actAutoLoad()
    State.autoLoad = not State.autoLoad
    LowGfx.teleportQueued = false
    if saveSettings then pcall(saveSettings) end
    if State.autoLoad then
        pcall(queueAutoLoad, true)
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end
function LowGfx.actGraySky()
    if not State.enabled then return end
    setGraySky(not State.graySky)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

LowGfx.DEEP_SPEED = 4.0

DeepScan = {
    scanning = false,
    done = false,
    elapsed = 0,
    duration = 10,
    total = 0,
    models = 0,
    fx = 0,
    tex = 0,
    token = 0,
    targets = {},
    savedCache = nil,
    n = 0,
}

LowGfx._DS_CACHE_FILE = "KatoMonitorDeepScan_Cache.json"

function LowGfx.saveDeepScanCache()
    DeepScan.savedCache = {
        total = DeepScan.total,
        models = DeepScan.models,
        fx = DeepScan.fx,
        tex = DeepScan.tex,
        targets = DeepScan.targets,
        n = DeepScan.n,
    }
    if type(writefile) == "function" then
        pcall(function()
            writefile(LowGfx._DS_CACHE_FILE, HttpService:JSONEncode({
                done = true,
                total = DeepScan.total,
                models = DeepScan.models,
                fx = DeepScan.fx,
                tex = DeepScan.tex,
            }))
        end)
    end
end

function LowGfx.loadDeepScanCache()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return false end
    local okEx, exists = pcall(isfile, LowGfx._DS_CACHE_FILE)
    if not okEx or not exists then return false end
    local okR, raw = pcall(readfile, LowGfx._DS_CACHE_FILE)
    if not okR or type(raw) ~= "string" or raw == "" then return false end
    local okJ, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okJ or type(data) ~= "table" or not data.done then return false end
    DeepScan.done = true
    DeepScan.scanning = false
    DeepScan.total = tonumber(data.total) or 0
    DeepScan.models = tonumber(data.models) or 0
    DeepScan.fx = tonumber(data.fx) or 0
    DeepScan.tex = tonumber(data.tex) or 0
    DeepScan.savedCache = {
        total = DeepScan.total,
        models = DeepScan.models,
        fx = DeepScan.fx,
        tex = DeepScan.tex,
        targets = {},
        n = 0,
    }
    return true
end

LowGfx.deepApplyToken = 0

function LowGfx.applyDeepScanResults()
    if not (LowGfx.active and State.enabled) then return end
    local targets = (DeepScan.savedCache and DeepScan.savedCache.targets) or DeepScan.targets
    local n = (DeepScan.savedCache and DeepScan.savedCache.n) or DeepScan.n or #targets
    if n == 0 then return end
    LowGfx.deepApplyToken = LowGfx.deepApplyToken + 1
    local myApplyToken = LowGfx.deepApplyToken
    task.spawn(function()
        local i = 1
        local tStart = os.clock()
        pcall(applyLowEnv)
        while alive and LowGfx.active and State.enabled and myApplyToken == LowGfx.deepApplyToken and i <= n do
            local _fastDa = (os.clock() - tStart) < 4.5
            local deadline = os.clock() + (_fastDa and 0.0055 or 0.0022)
            local stepN = 0
            local maxStep = _fastDa and 240 or 110
            while i <= n and stepN < maxStep do
                if stepN % 16 == 0 and os.clock() >= deadline then break end
                stepN = stepN + 1
                local inst = targets[i]
                i = i + 1
                if inst and inst.Parent and not CONFIG.SAFE_SKIP_CLASSES[inst.ClassName] and not isShaderObject(inst) then
                    if inst.Parent == Lighting then
                        pcall(muteLightingChild, inst)
                    elseif not Done[inst] and not Counted[inst] then
                        reduce(inst)
                    end
                end
            end
            if i <= n then task.wait() end
        end
        if alive and LowGfx.active and State.enabled and myApplyToken == LowGfx.deepApplyToken then
            pcall(applyLowEnv)
        end
    end)
end

function LowGfx.startDeepScan()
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
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end

    task.spawn(function()
        local bfs = {}
        local head, tail = 1, 0
        local function pushChildren(root)
            if not root then return end
            local ok, ch = pcall(function() return root:GetChildren() end)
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
            local budgetDeadline = os.clock() + dsScale * ((State.fps > 0 and State.fps < 30) and 0.0008 or 0.0015)
            local processed = 0
            local maxBatch = math.max(24, math.floor(120 * dsScale))
            if os.clock() < (LowGfx.pauseUntil or 0) then maxBatch = 0
            elseif LowGfx.sweeping or (State.pending or 0) > 0 then maxBatch = math.max(12, math.floor(maxBatch * 0.4)) end
            while head <= tail and processed < maxBatch do
                if os.clock() >= budgetDeadline then break end
                local inst = bfs[head]
                bfs[head] = nil
                head = head + 1
                processed = processed + 1
                if inst and inst.Parent and not CONFIG.SAFE_SKIP_CLASSES[inst.ClassName] and not isShaderObject(inst) then
                    DeepScan.total = DeepScan.total + 1
                    DeepScan.n = DeepScan.n + 1
                    DeepScan.targets[DeepScan.n] = inst
                    local cls = inst.ClassName
                    if cls == "Model" or inst:IsA("BasePart") then
                        DeepScan.models = DeepScan.models + 1
                    elseif CONFIG.EFFECT[cls] or inst:IsA("PostEffect") or cls == "Atmosphere" or cls == "Clouds" then
                        DeepScan.fx = DeepScan.fx + 1
                    elseif CONFIG.STRIP[cls] or inst:IsA("DataModelMesh") then
                        DeepScan.tex = DeepScan.tex + 1
                    end
                    if cls ~= "Terrain" and not CONFIG.EFFECT[cls] and not CONFIG.STRIP[cls] then
                        local okC, children = pcall(function() return inst:GetChildren() end)
                        if okC and type(children) == "table" then
                            for j = 1, #children do
                                tail = tail + 1
                                bfs[tail] = children[j]
                            end
                        end
                    end
                    if LowGfx.active and State.enabled and inst.Parent == Lighting then
                        pcall(muteLightingChild, inst)
                    end
                end
            end

            if head > tail then
                DeepScan.scanning = false
                DeepScan.done = true
                LowGfx.saveDeepScanCache()
                if State.enabled and LowGfx.active then
                    pcall(applyLowEnv)
                end
                if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
                break
            end

            if dt - lastUiT >= 1.5 then
                lastUiT = dt
                if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
            end
            task.wait(0.15)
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

function LowGfx.startModeScan()
    if not State.enabled then return end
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
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end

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
                    ModeScan.recommended = "Lite"
                    ModeScan.reason = hasDayNight and "Nhiều chiêu thức + có ngày/đêm" or "Nhiều chiêu thức/hiệu ứng"
                elseif hasDayNight then
                    ModeScan.recommended = "Scenery"
                    ModeScan.reason = "Ít chiêu thức, có chu kỳ ngày/đêm"
                else
                    ModeScan.recommended = "Universal"
                    ModeScan.reason = "Game thường/nhiều tương tác, ưu tiên chế độ ALL Game"
                end
                if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
                break
            end

            if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
            task.wait(1)
        end
    end)
end

function LowGfx.actMode()
    local nextMode = (State.mode == "Lite") and "Scenery" or ((State.mode == "Scenery") and "Universal" or "Lite")
    LowGfx.switchMode(nextMode)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

LowGfx.gfxDropdown = nil
LowGfx.gfxOptionBtns = {}

CONFIG.GFX_LEVEL_OPTIONS = {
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

function LowGfx.setGfxLevel(lvl)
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
    if LowGfx.gfxDropdown then LowGfx.gfxDropdown.Visible = false end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

function LowGfx.toggleGfxDropdown()
    if not LowGfx.gfxDropdown then return end
    local nextState = not LowGfx.gfxDropdown.Visible
    if nextState then
        if LowGfx.liteDropdown then LowGfx.liteDropdown.Visible = false end
        local yPos = math.clamp(176 - left.CanvasPosition.Y, 68, LowGfx._PANEL_H - 220)
        LowGfx.gfxDropdown.Position = UDim2.fromOffset(154, yPos)
    end
    LowGfx.gfxDropdown.Visible = nextState
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

saveSettings = function()
    local payload = {
        level = State.level,
        fpsMode = State.fpsMode,
        customFps = State.customFps,
        levels = { L1 = State.levels.L1, L2 = State.levels.L2, L3 = State.levels.L3 },
        uiScaleMain = State.uiScaleMain,
        uiScaleVer = 2,
        ramNotify = State.ramNotify,
        mode = State.mode,
        enabled = State.enabled,
        lowGfx = State.lowGfx,
        render3d = State.render3d,
        graySky = State.graySky,
        plasticSkills = State.plasticSkills,
        fullBright = State.fullBright,
        noFog = State.noFog,
        noSound = State.noSound,
        stopFarAnim = State.stopFarAnim,
        render3dTheme = State.render3dTheme,
        unlockMouse = State.unlockMouse,
        gfxLevel = State.gfxLevel,
        autoLoad = State.autoLoad,
    }
    local okJson, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if okJson and type(encoded) == "string" then
        ENV[_cfgEnvKey] = encoded
        if type(writefile) == "function" then
            pcall(writefile, CONFIG.SAVE_FILE, encoded)
        end
        State.saveStatusUntil = tick() + 1.8
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

function LowGfx.loadSavedSettings()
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
    if not raw and type(ENV[_cfgEnvKey]) == "string" then
        raw = ENV[_cfgEnvKey]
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
    if data.mode == "Combat" or data.mode == "Lite" then
        State.mode = "Lite"
    elseif data.mode == "Scenery" or data.mode == "Universal" then
        State.mode = data.mode
    end
    if data.uiScaleVer == 2 and tonumber(data.uiScaleMain) then
        State.uiScaleMain = math.clamp(math.floor(tonumber(data.uiScaleMain) * 100 + 0.5) / 100, 0.5, 2.0)
    else
        State.uiScaleMain = 1.2
    end
    if type(data.enabled) == "boolean" then State.enabled = data.enabled end
    if type(data.lowGfx) == "boolean" then State.lowGfx = data.lowGfx end
    if type(data.render3d) == "boolean" then State.render3d = data.render3d end
    if type(data.graySky) == "boolean" then State.graySky = data.graySky end
    if type(data.plasticSkills) == "boolean" then State.plasticSkills = data.plasticSkills end
    if type(data.fullBright) == "boolean" then State.fullBright = data.fullBright end
    if type(data.noFog) == "boolean" then State.noFog = data.noFog end
    if type(data.noSound) == "boolean" then State.noSound = data.noSound end
    if type(data.stopFarAnim) == "boolean" then State.stopFarAnim = data.stopFarAnim end
    if data.render3dTheme == "BLACK" or data.render3dTheme == "WHITE" then State.render3dTheme = data.render3dTheme end
    if type(data.unlockMouse) == "boolean" then State.unlockMouse = data.unlockMouse end
    if type(data.autoLoad) == "boolean" then State.autoLoad = data.autoLoad end
    if type(data.ramNotify) == "boolean" then State.ramNotify = data.ramNotify end
    if data.gfxLevel == "AUTO" or (type(data.gfxLevel) == "number" and data.gfxLevel >= 1 and data.gfxLevel <= 10) then
        State.gfxLevel = data.gfxLevel
    end
    if State.modeSettings and State.modeSettings[State.mode] then
        State.modeSettings[State.mode].lowGfx = State.lowGfx
        State.modeSettings[State.mode].graySky = State.graySky
    end
end

LowGfx.levelBoxes = {}
LowGfx.fpsBox = nil

function LowGfx.actReset()
    applyEnabled(false)
    setGraySky(false)
    State.level = CONFIG.DEFAULT_LEVEL
    State.fpsMode = CONFIG.DEFAULT_FPS_MODE
    State.customFps = CONFIG.DEFAULT_CUSTOM
    LowGfx.fpsBox.Text = tostring(State.customFps)
    State.levels = copyLevels()
    State.counts = { L1 = 0, L2 = 0, L3 = 0 }
    State.freed = { L1 = 0, L2 = 0, L3 = 0 }
    State.lastClean = {}
    State.stripped, State.faint, State.parts = 0, 0, 0
    State.lowGfx = false
    State.plasticSkills = false
    LowGfx.boostToggleRequested = false
    LowGfx.boostToggleToken = (LowGfx.boostToggleToken or 0) + 1
    setAllBoost(false)
    pcall(setNoSound, false)
    pcall(setStopFarAnim, false)
    if LowGfx.applyBoostFFlags then pcall(LowGfx.applyBoostFFlags, false) end
    State.render3dTheme = "BLACK"
    setMouseUnlock(false)
    pcall(updateOverlay3DTheme)
    State.uiScaleMain = 1.2
    State.mode = "Lite"
    State.modeSettings = {
        Combat = { lowGfx = false, graySky = false },
        Scenery = { lowGfx = false, graySky = false },
        Universal = { lowGfx = false, graySky = false },
    }
    restoreRobloxGfxLevel()
    State.gfxLevel = "AUTO"
    if LowGfx.gfxDropdown then LowGfx.gfxDropdown.Visible = false end
    Clean.nextAllowed = 0
    for key, box in pairs(LowGfx.levelBoxes) do box.Text = tostring(State.levels[key]) end
    place(main, CONFIG.START_POS.X.Offset, CONFIG.START_POS.Y.Offset)
    place(mini, CONFIG.MINI_POS.X.Offset, CONFIG.MINI_POS.Y.Offset)
    LowGfx.setHidden(false)
    setRender3D(true)
    applyEnabled(true)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

LowGfx.boostFFlagsActive = false
LowGfx.appliedFFlags = {}
LowGfx.fflagOkCount = 0
LowGfx.fflagTotalCount = 5
LowGfx.fflagPostFxOk = false
LowGfx.fflagStatusText = ""

function LowGfx._readBoostFFlag(name)
    if typeof(getfflag) ~= "function" then return nil end
    local ok, val = pcall(getfflag, name)
    if not ok or val == nil then return nil end
    local s = tostring(val)
    if s == "" or s == "nil" then return nil end
    return s
end

function LowGfx._resolveBoostFFlag(full)
    local val = LowGfx._readBoostFFlag(full)
    if val ~= nil then return full, val end
    local short = full:match("^D?FFlag(.+)") or full:match("^D?FInt(.+)")
    if short then
        val = LowGfx._readBoostFFlag(short)
        if val ~= nil then return short, val end
    end
    return full, nil
end

function LowGfx.applyBoostFFlags(on)
    local nextOn = on and true or false
    if LowGfx.boostFFlagsActive == nextOn then
        return LowGfx.fflagOkCount or 0
    end
    LowGfx.boostFFlagsActive = nextOn
    LowGfx.fflagOkCount = 0
    LowGfx.fflagPostFxOk = false
    if typeof(setfflag) ~= "function" or typeof(getfflag) ~= "function" then
        LowGfx.boostFFlagsActive = false
        LowGfx.fflagStatusText = nextOn and "Không đọc được FFlag gốc → bỏ qua FFlag" or ""
        return 0
    end
    if nextOn then
        local targets = {
            -- disabled to preserve Observation Haki ColorCorrectionEffect
            { "FIntRenderShadowIntensity", "0", "1" },
            { "FIntFRMMinGrassDistance", "0", "100" },
            { "FIntFRMMaxGrassDistance", "0", "290" },
            { "FIntRenderGrassDetailStrands", "0", "1" },
            { "FIntGrassMovementReducedMotionFactor", "0", "1" },
            { "DFIntCSGLevelOfDetailSwitchingDistance", "0", "250" },
            { "DFIntCSGLevelOfDetailSwitchingDistanceL12", "0", "500" },
            { "DFIntCSGLevelOfDetailSwitchingDistanceL23", "0", "1000" },
            { "DFIntCSGLevelOfDetailSwitchingDistanceL34", "0", "2000" },
            { "FIntRenderLocalLightUpdatesMax", "8", "16" },
            { "FIntRenderLocalLightUpdatesMin", "6", "6" },
            { "FIntRenderLocalLightFadeInMs", "0", "100" },
            { "DFIntAnimationLodFacsDistanceMin", "0", "50" },
            { "DFIntAnimationLodFacsDistanceMax", "0", "150" },
            { "DFIntAnimationLodFacsVisibilityDenominator", "0", "1" },
            { "FIntDebugTextureManagerSkipMips", "2", "0" },
            { "DFIntTextureQualityOverride", "0", "3" },
            { "DFFlagTextureQualityOverrideEnabled", "True", "False" },
        }
        local hasGet = (typeof(getfflag) == "function")
        local okCount = 0
        LowGfx.appliedFFlags = {}
        for i = 1, #targets do
            local t = targets[i]
            local flagName, origVal = LowGfx._resolveBoostFFlag(t[1])
            if origVal ~= nil then
                local ok = pcall(setfflag, flagName, t[2])
                if ok then
                    local nowVal = LowGfx._readBoostFFlag(flagName)
                    local verified = (nowVal ~= nil and string.lower(nowVal) == string.lower(t[2]))
                    if verified then
                        okCount = okCount + 1
                        LowGfx.appliedFFlags[#LowGfx.appliedFFlags + 1] = { flagName, origVal }
                        if t[1] == "FFlagDisablePostFx" then
                            LowGfx.fflagPostFxOk = true
                        end
                    else
                        pcall(setfflag, flagName, origVal)
                    end
                end
            end
        end
        LowGfx.fflagOkCount = okCount
        if okCount > 0 then
            LowGfx.fflagStatusText = ("FFlag OK (%d/%d) + Lua nhẹ"):format(okCount, #targets)
        else
            LowGfx.fflagStatusText = "FFlag bị bỏ qua → dùng Fix Lag Lua"
        end
        return okCount
    else
        local applied = LowGfx.appliedFFlags
        if applied then
            for i = #applied, 1, -1 do
                local t = applied[i]
                pcall(setfflag, t[1], t[2])
            end
        end
        LowGfx.appliedFFlags = {}
        LowGfx.fflagStatusText = ""
        return 0
    end
end

LowGfx.boostToggleToken = 0
LowGfx.boostToggleRequested = false
LowGfx.btnBoostToggleAll = makeButton("Bật hết: Fix Lag + FFlag (TẮT)", 0, 0, 288, 38, function()
    local nextOn = not LowGfx.boostToggleRequested
    LowGfx.boostToggleRequested = nextOn
    LowGfx.boostToggleToken = (LowGfx.boostToggleToken or 0) + 1
    local tok = LowGfx.boostToggleToken
    if nextOn then
        if not State.enabled and applyEnabled then pcall(applyEnabled, true) end
        pcall(LowGfx.applyBoostFFlags, true)
        if setGraySky then pcall(setGraySky, true) end
        if setFullBright then pcall(setFullBright, true) end
        if setNoFog then pcall(setNoFog, true) end
        task.delay(0.5, function()
            if alive and State.enabled and LowGfx.boostToggleToken == tok and LowGfx.setLowGfx then
                pcall(LowGfx.setLowGfx, true)
                if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
            end
        end)
        task.delay(1.2, function()
            if alive and State.enabled and LowGfx.boostToggleToken == tok then
                State.plasticSkills = true
                if LowGfx.startDeepApply then pcall(LowGfx.startDeepApply) end
                if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
            end
        end)
    else
        pcall(LowGfx.applyBoostFFlags, false)
        if setGraySky then pcall(setGraySky, false) end
        State.plasticSkills = false
        if setAllBoost then setAllBoost(false) end
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnBoostToggleAll.BackgroundColor3 = C.off
LowGfx.boostDescLbl = new("TextLabel", {
    Position = UDim2.fromOffset(2, 40), Size = UDim2.fromOffset(284, 24),
    BackgroundTransparency = 1, Font = LowGfx.FONT, TextSize = 11,
    TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left,
    TextWrapped = true,
    Text = "Gồm: Hệ thống, FFlag ĐH (fallback Lua), Trời xám, Full Bright, Xóa sương, Giảm ĐH & MAP/SKILL (trừ 3D).",
}, left)

LowGfx.btnToggle = makeSwitch("Hệ thống", 0, 68, 142, 38, LowGfx.actToggle)
LowGfx.btnGfxLevel = makeButton("", 146, 68, 142, 38, LowGfx.toggleGfxDropdown)
LowGfx.btnRender = makeSwitch("Render 3D", 0, 110, 112, 38, LowGfx.actRender)
LowGfx.btnRenderDropArrow = makeButton("▼", 114, 110, 28, 38, function()
    if LowGfx.renderThemeDrop then
        LowGfx.renderThemeDrop.Visible = not LowGfx.renderThemeDrop.Visible
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnLow = makeSwitch("Giảm ĐH", 146, 110, 142, 38, LowGfx.actLow)
LowGfx.btnGraySky = makeSwitch("Bầu trời", 0, 152, 142, 38, LowGfx.actGraySky)
LowGfx.btnSave = makeButton("Lưu cài đặt", 146, 152, 142, 38, saveSettings)
LowGfx.btnSave.BackgroundColor3 = C.save
LowGfx.btnAutoLoad = makeSwitch("Tự động bật (Auto Load)", 0, 194, 288, 38, LowGfx.actAutoLoad)
LowGfx.btnModeLite = makeButton("Lite ▼", 0, 236, 142, 36, function()
    if not LowGfx.liteDropdown then return end
    local nextState = not LowGfx.liteDropdown.Visible
    if nextState then
        if LowGfx.gfxDropdown then LowGfx.gfxDropdown.Visible = false end
        if LowGfx.renderThemeDrop then LowGfx.renderThemeDrop.Visible = false end
        local yPos = math.clamp(left.Position.Y.Offset + LowGfx.btnModeLite.Position.Y.Offset + LowGfx.btnModeLite.Size.Y.Offset + 4 - left.CanvasPosition.Y, 68, LowGfx._PANEL_H - 144)
        LowGfx.liteDropdown.Position = UDim2.fromOffset(10, yPos)
    end
    LowGfx.liteDropdown.Visible = nextState
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnModeScenery = makeButton("Scenery", 146, 236, 142, 36, function()
    if LowGfx.liteDropdown then LowGfx.liteDropdown.Visible = false end
    LowGfx.switchMode("Scenery")
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnMode = LowGfx.btnModeLite
LowGfx.btnScanMode = makeButton("Quét chế độ (15s)", 0, 318, 288, 36, LowGfx.startModeScan)
LowGfx.plasticToken = LowGfx.plasticToken or 0
LowGfx.btnPlasticize = makeSwitch("Thay đổi MAP + SKILL", 0, 278, 288, 36, function()
    if not State.enabled then return end
    State.plasticSkills = not State.plasticSkills
    LowGfx.plasticToken = (LowGfx.plasticToken or 0) + 1
    local myPlasticToken = LowGfx.plasticToken
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    if State.plasticSkills and State.enabled then
        task.spawn(function()
            LowGfx.walkDescendants(workspace, 0.0020, function() return not alive or not State.enabled or not State.plasticSkills or myPlasticToken ~= LowGfx.plasticToken end, function(inst)
                if inst:IsA("BasePart") and inst.Transparency < 0.95 and not isSelfBodyPart(inst) then
                    local mat = inst.Material
                    if State.mode == "Universal" or State.mode == "Combat" then
                        LowGfx.treatAllGamePart(inst)
                    else
                        if mat ~= Enum.Material.SmoothPlastic or inst.MaterialVariant ~= "" or inst.Reflectance ~= 0 or inst.CastShadow then
                            setProp(inst, "Material", Enum.Material.SmoothPlastic)
                            if inst.MaterialVariant ~= "" then setProp(inst, "MaterialVariant", "") end
                            if inst.Reflectance ~= 0 then setProp(inst, "Reflectance", 0) end
                            if inst.CastShadow then setProp(inst, "CastShadow", false) end
                            if mat == Enum.Material.Neon or mat == Enum.Material.ForceField or mat == Enum.Material.Glass then
                                LowGfx.lockPlastic(inst, true)
                            end
                        end
                        if inst:IsA("MeshPart") and not inst.CanCollide and not charModel(inst) and inst.TextureID ~= "" then
                            setProp(inst, "TextureID", "")
                        end
                    end
                elseif State.mode ~= "Universal" and inst:IsA("SurfaceAppearance") and inst.Parent and inst.Parent:IsA("BasePart") and not isSelfBodyPart(inst.Parent) and not charModel(inst.Parent) then
                    setProp(inst, "Parent", nil)
                elseif State.mode ~= "Universal" and inst:IsA("SpecialMesh") and inst.Parent and inst.Parent:IsA("BasePart") and not charModel(inst.Parent) and inst.TextureId ~= "" then
                    setProp(inst, "TextureId", "")
                elseif State.mode ~= "Universal" and (inst:IsA("Decal") or inst:IsA("Texture")) and inst.Parent and inst.Parent:IsA("BasePart") and not inst.Parent.CanCollide and not charModel(inst.Parent) then
                    setProp(inst, "Transparency", 1)
                elseif State.mode ~= "Universal" and inst:IsA("ParticleEmitter") then
                    setProp(inst, "Rate", math.min(math.max(inst.Rate * 0.15, math.min(inst.Rate, 1)), 4))
                    if inst.Brightness > 0.22 then setProp(inst, "Brightness", 0.22) end
                end
            end)
        end)
        if LowGfx.active and State.enabled then
            Done = setmetatable({}, { __mode = "k" })
            Counted = setmetatable({}, { __mode = "k" })
            sweep()
        end
    else
        if LowGfx.clearPlasticLocks then pcall(LowGfx.clearPlasticLocks) end
        if LowGfx.clearAllStuds then pcall(LowGfx.clearAllStuds) end
        if LowGfx.active and State.enabled then
            Done = setmetatable({}, { __mode = "k" })
            Counted = setmetatable({}, { __mode = "k" })
            sweep()
        else
            pcall(restoreAllMods, true)
        end
    end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
label(360, 20, "TỐI ƯU NÂNG CAO (TẦM NHÌN & FPS)", C.dim)
LowGfx.btnFullBright = makeSwitch("Full Bright", 0, 384, 142, 36, function()
    if not State.enabled then return end
    setFullBright(not State.fullBright)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnNoFog = makeSwitch("Xóa sương", 146, 384, 142, 36, function()
    if not State.enabled then return end
    setNoFog(not State.noFog)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnHideMap = makeSwitch("Xóa Map (Kể cả NPC)", 0, 424, 288, 34, LowGfx.actHideMap)
LowGfx.btnHideMap.Visible = false
LowGfx.btnNoSound = makeSwitch("Tắt âm FX", 0, 424, 142, 34, function()
    if not State.enabled then return end
    setNoSound(not State.noSound)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnStopFarAnim = makeSwitch("Dừng Anim xa", 146, 424, 142, 34, function()
    if not State.enabled then return end
    setStopFarAnim(not State.stopFarAnim)
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)

LowGfx.btnHide = makeButton("Ẩn UI", 0, 466, 288, 38, function() LowGfx.setHidden(not State.uiHidden) end)

label(548, 20, "CHẾ ĐỘ FPS", C.dim)

LowGfx.fpsButtons = {}
for i, item in ipairs({
    { "DEFAULT", "Mặc định" },
    { "LOW", "Low " .. CONFIG.FPS_MODES.LOW },
    { "SUPER", "Super Low " .. CONFIG.FPS_MODES.SUPER },
    { "CUSTOM", "Tùy chỉnh" },
}) do
    local mode = item[1]
    LowGfx.fpsButtons[mode] = makeButton(item[2], ((i - 1) % 2) * 146, 570 + math.floor((i - 1) / 2) * 42, 142, 38,
        function() setFpsMode(mode) end)
end

label(658, 34, "FPS tùy chỉnh (gõ số):", C.dim)
LowGfx.fpsBox = new("TextBox", {
    Position = UDim2.fromOffset(198, 658), Size = UDim2.fromOffset(90, 34),
    BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = LowGfx.FONT, TextSize = 16,
    TextColor3 = C.text, ClearTextOnFocus = false, Text = tostring(State.customFps),
}, left)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, LowGfx.fpsBox)
new("UIStroke", { Color = Color3.fromRGB(62, 78, 114), Thickness = 1, Transparency = 0.3 }, LowGfx.fpsBox)
track(LowGfx.fpsBox.FocusLost:Connect(function(enterPressed)
    local n = tonumber(LowGfx.fpsBox.Text)
    if n then
        n = math.clamp(math.floor(n), CONFIG.CUSTOM_MIN, CONFIG.CUSTOM_MAX)
        local edited = n ~= State.customFps
        State.customFps = n
        if enterPressed or edited then setFpsMode("CUSTOM") end
    end
    LowGfx.fpsBox.Text = tostring(State.customFps)
end))

label(698, 20, "RAM WARNING  (ngưỡng cảnh báo)", C.dim)

LowGfx.levelButtons = {}
for i, key in ipairs({ "L1", "L2", "L3" }) do
    local x = (i - 1) * 97
    LowGfx.levelButtons[key] = makeButton(key, x, 720, 94, 38, function()
        if State.level == key then return end
        State.level = key
        State.overSince = nil
        Clean.nextAllowed = 0
    end)
    local box = new("TextBox", {
        Position = UDim2.fromOffset(x, 762), Size = UDim2.fromOffset(94, 34),
        BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = LowGfx.FONT, TextSize = 16,
        TextColor3 = C.text, ClearTextOnFocus = false, Text = tostring(State.levels[key]),
    }, left)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
    new("UIStroke", { Color = Color3.fromRGB(62, 78, 114), Thickness = 1, Transparency = 0.3 }, box)
    track(box.FocusLost:Connect(function()
        local n = tonumber(box.Text)
        if n then
            State.levels[key] = math.clamp(math.floor(n), 200, 64000)
            State.overSince = nil
        end
        box.Text = tostring(State.levels[key])
    end))
    LowGfx.levelBoxes[key] = box
end

label(800, 20, "chọn ngưỡng cảnh báo", C.dim)
LowGfx.btnRamNotify = makeSwitch("Thông báo RAM", 0, 824, 288, 34, function()
    State.ramNotify = not State.ramNotify
    if not State.ramNotify and LowGfx.ramAlertHud then LowGfx.ramAlertHud.Visible = false end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end)
LowGfx.btnResetMain = makeButton("RESET cài đặt đã thay đổi (" .. CONFIG.KEYS.Reset.Name .. ")", 0, 508, 288, 36, LowGfx.actReset)
LowGfx.btnResetMain.BackgroundColor3 = C.reset

local fit
LowGfx.mainSizeLbl = nil

function LowGfx.adjustUiScale(which, delta)
    State.uiScaleMain = math.clamp(math.floor((State.uiScaleMain + delta) * 100 + 0.5) / 100, 0.5, 2.0)
    if fit then pcall(fit) end
    if saveSettings then pcall(saveSettings) end
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

label(870, 20, "KÍCH THƯỚC UI (50% - 200%)", C.dim)

new("TextLabel", {
    Position = UDim2.fromOffset(2, 894), Size = UDim2.fromOffset(116, 32),
    BackgroundTransparency = 1, Font = LowGfx.FONT, TextSize = 14,
    TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, Text = "Size Bảng chính:",
}, left)
makeButton("-", 122, 894, 44, 32, function() LowGfx.adjustUiScale("main", -0.05) end)
LowGfx.mainSizeLbl = new("TextLabel", {
    Position = UDim2.fromOffset(170, 894), Size = UDim2.fromOffset(68, 32),
    BackgroundColor3 = C.bar, BorderSizePixel = 0, Font = LowGfx.FONT, TextSize = 14,
    TextColor3 = C.text, Text = "120%",
}, left)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, LowGfx.mainSizeLbl)
makeButton("+", 242, 894, 46, 32, function() LowGfx.adjustUiScale("main", 0.05) end)


LowGfx._KB_SAVE_FILE = "KatoMonitorPC_Keybinds.json"
LowGfx._KB_DEFAULTS = {
    Toggle   = "Insert",
    HideUI   = "PageUp",
    Render3D = "Delete",
    LowGfx   = "M",
    Reset       = "U",
    UnlockMouse = "F4",
    Rejoin      = "Home",
}
local Keybind = {
    listening = nil,
    buttons = {},
    order = {
        { id = "Toggle",   label = "Hệ thống:" },
        { id = "HideUI",   label = "Ẩn/Hiện UI:" },
        { id = "Render3D", label = "Render 3D:" },
        { id = "LowGfx",   label = "Giảm ĐH:" },
        { id = "Reset",       label = "Reset:" },
        { id = "UnlockMouse", label = "Mở khóa Chuột:" },
        { id = "Rejoin",      label = "Đổi server:" },
    },
}

local function saveKeybinds()
    local payload = {}
    for _, item in ipairs(Keybind.order) do
        local kc = CONFIG.KEYS[item.id]
        payload[item.id] = (typeof(kc) == "EnumItem" and kc.Name) or LowGfx._KB_DEFAULTS[item.id]
    end
    local okJson, encoded = pcall(function() return HttpService:JSONEncode(payload) end)
    if okJson and type(encoded) == "string" then
        ENV.BF_Monitor_SavedKeybinds = encoded
        if type(writefile) == "function" then
            pcall(writefile, LowGfx._KB_SAVE_FILE, encoded)
        end
    end
end

local function loadKeybinds()
    local raw = nil
    if type(isfile) == "function" and type(readfile) == "function" then
        local okExists, exists = pcall(isfile, LowGfx._KB_SAVE_FILE)
        if okExists and exists then
            local okRead, content = pcall(readfile, LowGfx._KB_SAVE_FILE)
            if okRead and type(content) == "string" and #content > 0 then
                raw = content
            end
        end
    end
    if not raw and type(ENV.BF_Monitor_SavedKeybinds) == "string" then
        raw = ENV.BF_Monitor_SavedKeybinds
    end
    if not raw then return end
    local okDec, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if not okDec or type(data) ~= "table" then return end
    for _, item in ipairs(Keybind.order) do
        local name = data[item.id]
        if type(name) == "string" and #name > 0 and name ~= "Unknown" then
            local okKc, kc = pcall(function() return Enum.KeyCode[name] end)
            if okKc and typeof(kc) == "EnumItem" then
                CONFIG.KEYS[item.id] = kc
            end
        end
    end
end

local function resetKeybindsToDefault()
    Keybind.listening = nil
    for _, item in ipairs(Keybind.order) do
        local okKc, kc = pcall(function() return Enum.KeyCode[LowGfx._KB_DEFAULTS[item.id]] end)
        if okKc and typeof(kc) == "EnumItem" then
            CONFIG.KEYS[item.id] = kc
        end
    end
    saveKeybinds()
    if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
end

loadKeybinds()

LowGfx.renderThemeDrop = new("Frame", {
    Name = "RenderThemeDrop",
    Position = UDim2.fromOffset(0, 150),
    Size = UDim2.fromOffset(142, 68),
    BackgroundColor3 = Color3.fromRGB(22, 26, 38),
    BorderSizePixel = 0,
    Active = true,
    Visible = false,
    ZIndex = 65,
}, left)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, LowGfx.renderThemeDrop)
new("UIStroke", { Color = Color3.fromRGB(108, 126, 178), Thickness = 1.2 }, LowGfx.renderThemeDrop)
local function mkThemeOpt(labelTxt, val, yOff)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(4, yOff),
        Size = UDim2.new(1, -8, 0, 28),
        BackgroundColor3 = C.btn,
        BorderSizePixel = 0,
        Font = LowGfx.FONT,
        TextSize = 14,
        TextColor3 = C.text,
        Text = labelTxt,
        ZIndex = 66,
    }, LowGfx.renderThemeDrop)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    track(b.MouseButton1Click:Connect(function()
        State.render3dTheme = val
        LowGfx.renderThemeDrop.Visible = false
        pcall(updateOverlay3DTheme)
        pcall(updateOverlay3DData)
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    end))
    return b
end
LowGfx.optThemeBlack = mkThemeOpt("Đen (Tối)", "BLACK", 4)
LowGfx.optThemeWhite = mkThemeOpt("Trắng (Sáng)", "WHITE", 36)

if not MouseUnlock.modalBtn then
    MouseUnlock.modalBtn = new("TextButton", {
        Name = "KatoModalUnlock",
        Size = UDim2.fromOffset(0, 0),
        BackgroundTransparency = 1,
        Text = "",
        Modal = true,
        Visible = false,
        ZIndex = 0,
    }, main)
end

label(936, 20, "PHÍM TẮT (CLICK Ô ĐỂ ĐỔI)", C.dim)
for idx, item in ipairs(Keybind.order) do
    local kid = item.id
    local y = 960 + (idx - 1) * 34
    new("TextLabel", {
        Position = UDim2.fromOffset(2, y), Size = UDim2.fromOffset(124, 30),
        BackgroundTransparency = 1, Font = LowGfx.FONT, TextSize = 14,
        TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center, Text = item.label,
    }, left)
    local btn = makeButton(CONFIG.KEYS[kid].Name, 130, y, 158, 30, function()
        if Keybind.listening == kid then
            Keybind.listening = nil
        else
            Keybind.listening = kid
        end
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    end)
    Keybind.buttons[kid] = btn
end
LowGfx.btnResetKeys = makeButton("Khôi phục phím mặc định", 0, 1202, 288, 32, resetKeybindsToDefault)
LowGfx.btnResetKeys.BackgroundColor3 = C.bar

new("TextLabel", {
    Name = "FooterThanks",
    Position = UDim2.fromOffset(0, 1246),
    Size = UDim2.fromOffset(288, 52),
    BackgroundColor3 = Color3.fromRGB(22, 26, 38),
    BorderSizePixel = 0,
    Font = LowGfx.FONT,
    TextSize = 12,
    TextColor3 = Color3.fromRGB(225, 232, 248),
    TextWrapped = true,
    RichText = true,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Center,
    Text = "Mong rằng Script của mình có thể giúp bạn chơi game mượt hơn ✨🎮\n<b><font color=\"#fbbf24\">CẢM ƠN ĐÃ SÀI SCRIPT FIXLAG CỦA MÌNH 💖🙏</font></b>",
}, left)



LowGfx.liteOptionBtns = {}
LowGfx.liteDropdown = new("Frame", {
    Name = "LiteDropdown",
    Position = UDim2.fromOffset(10, 344),
    Size = UDim2.fromOffset(116, 136),
    BackgroundColor3 = Color3.fromRGB(22, 26, 38),
    BorderSizePixel = 0,
    Active = true,
    Visible = false,
    ZIndex = 60,
    ClipsDescendants = true,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, LowGfx.liteDropdown)
new("UIStroke", { Color = Color3.fromRGB(108, 126, 178), Thickness = 1.4 }, LowGfx.liteDropdown)
new("TextButton", {
    Name = "LiteTouchShield",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "",
    Active = true,
    Modal = true,
    AutoButtonColor = false,
    ZIndex = 60,
}, LowGfx.liteDropdown)
do
    local opts = {
        { lvl = 1, label = "Lite", col = Color3.fromRGB(20, 184, 166) },
        { lvl = 2, label = "Lite X2", col = Color3.fromRGB(59, 130, 246) },
        { lvl = 3, label = "Lite X4", col = Color3.fromRGB(249, 115, 22) },
        { lvl = 4, label = "Lite X6", col = Color3.fromRGB(168, 85, 247) },
    }
    for idx, item in ipairs(opts) do
        local optBtn = new("TextButton", {
            Name = "LiteOpt_" .. tostring(item.lvl),
            Position = UDim2.fromOffset(6, 6 + (idx - 1) * 32),
            Size = UDim2.new(1, -12, 0, 28),
            BackgroundColor3 = C.btn,
            BorderSizePixel = 0,
            Font = LowGfx.FONT,
            TextSize = 13,
            TextColor3 = C.text,
            AutoButtonColor = false,
            Active = true,
            Modal = true,
            ZIndex = 62,
            Text = item.label,
        }, LowGfx.liteDropdown)
        new("UICorner", { CornerRadius = UDim.new(0, 6) }, optBtn)
        onClick(optBtn, nil, function()
            State.liteLevel = item.lvl
            LowGfx.liteDropdown.Visible = false
            if item.lvl == 2 then
                -- Lite X2 chay thang engine ALL Game (Universal)
                LowGfx.switchMode("Universal")
            elseif State.mode == "Lite" and State.enabled and (State.lowGfx or LowGfx.pendingModeRestore) then
                LowGfx.switchMode("Lite")
            else
                LowGfx.switchMode("Lite")
            end
            if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
        end)
        LowGfx.liteOptionBtns[item.lvl] = { btn = optBtn, col = item.col }
    end
end

track(left:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
    if LowGfx.liteDropdown and LowGfx.liteDropdown.Visible and LowGfx.btnModeLite then
        local yPos = math.clamp(left.Position.Y.Offset + LowGfx.btnModeLite.Position.Y.Offset + LowGfx.btnModeLite.Size.Y.Offset + 4 - left.CanvasPosition.Y, 68, LowGfx._PANEL_H - 144)
        LowGfx.liteDropdown.Position = UDim2.fromOffset(10, yPos)
    end
    if LowGfx.gfxDropdown and LowGfx.gfxDropdown.Visible then
        LowGfx.gfxDropdown.Visible = false
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    end
end))
LowGfx.gfxDropdown = new("Frame", {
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
new("UICorner", { CornerRadius = UDim.new(0, 8) }, LowGfx.gfxDropdown)
new("UIStroke", { Color = Color3.fromRGB(108, 126, 178), Thickness = 1.4 }, LowGfx.gfxDropdown)

new("TextButton", {
    Name = "TouchShield",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "",
    Active = true,
    AutoButtonColor = false,
    ZIndex = 60,
}, LowGfx.gfxDropdown)

do
LowGfx.gfxScroll = new("ScrollingFrame", {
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
}, LowGfx.gfxDropdown)
new("UIListLayout", {
    Padding = UDim.new(0, 4),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, LowGfx.gfxScroll)

for idx, item in ipairs(CONFIG.GFX_LEVEL_OPTIONS) do
    local val = item.value
    local optBtn = new("TextButton", {
        Name = "GfxOpt_" .. tostring(val),
        Size = UDim2.new(1, -6, 0, 28),
        BackgroundColor3 = C.btn,
        BorderSizePixel = 0,
        Font = LowGfx.FONT,
        TextSize = 13,
        TextColor3 = C.text,
        AutoButtonColor = false,
        Active = true,
            ZIndex = 62,
        LayoutOrder = idx,
        Text = item.label,
    }, LowGfx.gfxScroll)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, optBtn)
    onClick(optBtn, nil, function()
        LowGfx.setGfxLevel(val)
    end)
    LowGfx.gfxOptionBtns[val] = optBtn
end
end

function LowGfx.isPosInGfxDropdown(pos)
    if not LowGfx.gfxDropdown or not LowGfx.gfxDropdown.Visible then return false end
    local ap = LowGfx.gfxDropdown.AbsolutePosition
    local as = LowGfx.gfxDropdown.AbsoluteSize
    return pos.X >= ap.X and pos.X <= (ap.X + as.X) and pos.Y >= ap.Y and pos.Y <= (ap.Y + as.Y)
end

LowGfx.activeGfxLockInputs = {}
LowGfx.fpsHud = new("TextLabel", {
    Name = "FpsHud",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -14, 0, 82),
    Size = UDim2.fromOffset(0, 28),
    AutomaticSize = Enum.AutomaticSize.X,
    BackgroundColor3 = Color3.fromRGB(14, 16, 24),
    BackgroundTransparency = 0.35,
    BorderSizePixel = 0,
    Font = Enum.Font.SourceSansBold,
    TextSize = 14,
    RichText = true,
    TextColor3 = C.text,
    TextTransparency = 0.08,
    Text = "FPS: 0 | RAM(L3): 0 MB | PING: 0 ms",
    Visible = false,
    Active = false,
    Selectable = false,
    ZIndex = 25,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, LowGfx.fpsHud)
new("UIStroke", { Color = Color3.fromRGB(92, 102, 136), Thickness = 1.2, Transparency = 0.45 }, LowGfx.fpsHud)
new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, LowGfx.fpsHud)

track(UserInputService.InputBegan:Connect(function(input)
    if (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) and LowGfx.isPosInGfxDropdown(input.Position) then
        LowGfx.activeGfxLockInputs[input] = true
        left.ScrollingEnabled = false
        right.ScrollingEnabled = false
    end
end))
track(UserInputService.InputEnded:Connect(function(input)
    if LowGfx.activeGfxLockInputs[input] then
        LowGfx.activeGfxLockInputs[input] = nil
        if next(LowGfx.activeGfxLockInputs) == nil then
            left.ScrollingEnabled = true
            right.ScrollingEnabled = true
        end
    end
end))


LowGfx.KATO_AVATAR_B64 = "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"

function LowGfx.decodeBase64(data)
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
        if i % 400 == 0 and task and task.wait then task.wait() end
    end
    return table.concat(out)
end

function LowGfx.loadKatoAvatarAsset()
    local assetFn = (type(getcustomasset) == "function" and getcustomasset) or (type(getsynasset) == "function" and getsynasset)
    if assetFn and type(writefile) == "function" then
        local fileName = "KatoAvatar.png"
        local needWrite = true
        if type(isfile) == "function" then
            local okEx, ex = pcall(isfile, fileName)
            if okEx and ex then needWrite = false end
        end
        if needWrite then
            pcall(writefile, fileName, LowGfx.decodeBase64(LowGfx.KATO_AVATAR_B64))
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
    Name = "Mini", Position = CONFIG.MINI_POS, Size = UDim2.fromOffset(58, 58),
    BackgroundColor3 = Color3.fromRGB(16, 18, 28), BorderSizePixel = 0,
    Text = "", AutoButtonColor = true, Active = true, ZIndex = 30,
}, gui)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, mini)
new("UIStroke", { Color = Color3.fromRGB(218, 178, 92), Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, mini)

LowGfx.miniImg = new("ImageLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ScaleType = Enum.ScaleType.Crop,
    Image = "",
    ZIndex = 31,
}, mini)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, LowGfx.miniImg)

LowGfx.miniTag = new("TextLabel", {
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
new("UICorner", { CornerRadius = UDim.new(0, 8) }, LowGfx.miniTag)
new("UIStroke", { Color = Color3.fromRGB(0, 0, 0), Thickness = 1.6 }, LowGfx.miniTag)

task.delay(1.0, function()
    if not alive then return end
    local url = LowGfx.loadKatoAvatarAsset()
    if alive and url ~= "" then
        LowGfx.miniImg.Image = url
    end
end)

makeDraggable(titleBar, main)
makeDraggable(mini, mini, function()
    LowGfx.setHidden(not State.uiHidden)
end)

track(UserInputService.InputBegan:Connect(function(input)
    if not alive then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if Keybind.listening then
        local targetId = Keybind.listening
        local newKey = input.KeyCode
        Keybind.listening = nil
        if newKey == Enum.KeyCode.Escape or newKey == Enum.KeyCode.Unknown then
            if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
            return
        end
        CONFIG.KEYS[targetId] = newKey
        saveKeybinds()
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
        return
    end
    if UserInputService:GetFocusedTextBox() then return end
    local k = input.KeyCode
    if k == CONFIG.KEYS.Toggle then LowGfx.actToggle()
    elseif k == CONFIG.KEYS.HideUI then LowGfx.setHidden(not State.uiHidden)
    elseif k == CONFIG.KEYS.Render3D then LowGfx.actRender()
    elseif k == CONFIG.KEYS.LowGfx then LowGfx.actLow()
    elseif k == CONFIG.KEYS.Reset then LowGfx.actReset()
    elseif k == CONFIG.KEYS.UnlockMouse then
        setMouseUnlock(not State.unlockMouse)
        if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
    elseif k == CONFIG.KEYS.Rejoin then
        if LowGfx.toggleRestoreRejoin then pcall(LowGfx.toggleRestoreRejoin) end
    end
end))

fit = function()
    local screen = gui.AbsoluteSize
    if screen.X <= 0 or screen.Y <= 0 then return end
    local baseMain = math.clamp(math.min((screen.X - 72) / LowGfx._PANEL_W, (screen.Y - 16) / LowGfx._PANEL_H), 0.4, 1)
    mainScale.Scale = math.clamp(baseMain * (State.uiScaleMain or 1), 0.3, 1.5)
    place(main, main.Position.X.Offset, main.Position.Y.Offset)
    place(mini, mini.Position.X.Offset, mini.Position.Y.Offset)
end
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
fit()

function LowGfx.syncShiftLockPassthrough()
    local locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
    local allow = not locked
    if main then main.Active = allow end
    if left then
        left.Active = allow
        left.ScrollingEnabled = allow
    end
    if right then
        right.Active = allow
        right.ScrollingEnabled = allow
    end
end
track(UserInputService:GetPropertyChangedSignal("MouseBehavior"):Connect(LowGfx.syncShiftLockPassthrough))
LowGfx.syncShiftLockPassthrough()

local function col(hex, text) if typeof(hex) == "Color3" then hex = "#" .. hex:ToHex() end return ('<font color="%s">%s</font>'):format(tostring(hex), tostring(text)) end
LowGfx.GREEN, LowGfx.RED, LowGfx.YELLOW, LowGfx.GRAY, LowGfx.BLUE = "#4ade80", "#f87171", "#fbbf24", "#9ca3af", "#93c5fd"

LowGfx.lastInfoRendered = ""
LowGfx.refreshUI = function(ram, threshold, extRam)
    local r = ram or currentRam()
    local key = State.level
    local th = threshold or State.levels[key]

    local capText
    if not HAS_FPSCAP then capText = col(LowGfx.YELLOW, "N/A")
    elseif State.fpsMode == "DEFAULT" then capText = col(LowGfx.GREEN, "theo Roblox")
    else capText = col(LowGfx.GREEN, tostring(targetFps()) .. " FPS (ép)") end

    local ramLine = ("RAM: %s / %d MB (%s)"):format(
        col(r >= th and LowGfx.RED or LowGfx.GREEN, ("%d"):format(r)), th, key)
    if extRam then ramLine = ramLine .. (" | Tiến trình: %d MB"):format(extRam) end

    local holdLine
    if Clean.active then
        holdLine = col(LowGfx.YELLOW, ("ĐANG DỌN (%s)"):format(Clean.level))
    elseif State.overSince and not LowGfx.active then
        holdLine = col(LowGfx.RED, ("VƯỢT %s (bật Giảm ĐH)"):format(key))
    elseif State.overSince then
        holdLine = col(LowGfx.RED, ("VƯỢT %s (%.0fs)"):format(key, tick() - State.overSince))
    else
        holdLine = col(LowGfx.GREEN, "Ổn định")
    end

    local lowOn = State.lowGfx and State.enabled
    local statsText = table.concat({
        col(LowGfx.GREEN, "HIỆU NĂNG") .. " | " .. (State.enabled and col(LowGfx.GREEN, "BẬT") or col(LowGfx.RED, "TẮT")) .. " | 3D: " .. (State.render3d and col(LowGfx.GREEN, "ON") or col(LowGfx.RED, "OFF")),
        ("FPS: %s | PING: %s | Khóa: %s"):format(col(LowGfx.BLUE, ("%.0f"):format(State.fps)), col(LowGfx.BLUE, currentPing() .. " ms"), capText),
        ramLine,
        "Cảnh báo: " .. holdLine,
        ("Đã dọn (%s): %s MB | %s lần | %s"):format(
            key, col(LowGfx.GREEN, ("%.1f"):format(State.freed[key])), col(LowGfx.BLUE, State.counts[key]), State.lastClean[key] or "--:--:--"),
        "Chế độ: " .. col(LowGfx.BLUE, (State.mode == "Universal" and "Lite X2" or State.mode)) .. " | Giảm ĐH: " .. (lowOn and col(LowGfx.GREEN, "ON") or col(LowGfx.RED, "OFF")) .. " | Bầu trời xám: " .. (State.graySky and col(LowGfx.GREEN, "ON") or col(LowGfx.GRAY, "OFF")),
        ("Chờ: %s | Ẩn: %s | Nhạt: %s | Part: %s"):format(
            col(State.pending > 0 and LowGfx.YELLOW or LowGfx.GREEN, State.pending),
            col(LowGfx.BLUE, State.stripped), col(LowGfx.BLUE, State.faint), col(LowGfx.BLUE, State.parts)),
    }, "\n")

    local savedFlash = tick() < State.saveStatusUntil

    if LowGfx.fpsHud then
        LowGfx.fpsHud.Visible = State.uiHidden
        if State.uiHidden then
            local fc = State.fps >= 45 and LowGfx.GREEN or (State.fps >= 25 and LowGfx.YELLOW or LowGfx.RED)
            local rc = r >= th and LowGfx.RED or LowGfx.GREEN
            local pg = currentPing()
            local pc = pg < 100 and LowGfx.GREEN or (pg < 200 and LowGfx.YELLOW or LowGfx.RED)
            LowGfx.fpsHud.Text = ("FPS: %s | RAM(%s): %s | PING: %s"):format(
                col(fc, ("%.0f"):format(State.fps)), key, col(rc, ("%d MB"):format(r)), col(pc, ("%d ms"):format(pg)))
        end
    end


    if State.uiHidden then return end
    local hotkeyNotes = table.concat({
        "",
        col(LowGfx.YELLOW, "PHÍM TẮT"),
        ("Hệ thống: %s | Ẩn/Hiện UI: %s"):format(col(LowGfx.BLUE, CONFIG.KEYS.Toggle.Name), col(LowGfx.BLUE, CONFIG.KEYS.HideUI.Name)),
        ("Render 3D: %s | Giảm ĐH: %s | Reset: %s"):format(
            col(LowGfx.BLUE, CONFIG.KEYS.Render3D.Name), col(LowGfx.BLUE, CONFIG.KEYS.LowGfx.Name), col(LowGfx.BLUE, CONFIG.KEYS.Reset.Name)),
        ("Đổi server: %s"):format(col(LowGfx.BLUE, CONFIG.KEYS.Rejoin and CONFIG.KEYS.Rejoin.Name or "Home")),
    }, "\n")
    local scanLine
    if ModeScan.scanning then
        scanLine = "Khuyến khích: " .. col(LowGfx.YELLOW, ("Đang quét game (%d/%ds)..."):format(math.min(ModeScan.duration, math.floor(ModeScan.elapsed + 0.5)), ModeScan.duration))
    elseif ModeScan.done and ModeScan.recommended then
        scanLine = "Khuyến khích: " .. col(LowGfx.GREEN, ModeScan.recommended) .. " (" .. ModeScan.reason .. ")"
    else
        scanLine = "Khuyến khích: " .. col(LowGfx.GRAY, "Chưa quét")
    end

    if not LowGfx.btnMouseUnlock and info and info.Parent then
        local b = makeSwitch("Mở khóa Chuột (theo UI)", 0, 0, 288, 34, function()
            setMouseUnlock(not State.unlockMouse)
            if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
        end)
        b.Parent = info.Parent
        b.LayoutOrder = 2
        b.Size = UDim2.new(1, -4, 0, 34)
        LowGfx.btnMouseUnlock = b
    end
    if not LowGfx.noticeCard and info and info.Parent then
        if not info.Parent:FindFirstChildOfClass("UIListLayout") then
            local lay = Instance.new("UIListLayout")
            lay.SortOrder = Enum.SortOrder.LayoutOrder
            lay.Padding = UDim.new(0, 6)
            lay.Parent = info.Parent
            info.LayoutOrder = 1
        end
        local card = Instance.new("Frame")
        card.Name = "SpecialNoticeCard"
        card.BackgroundColor3 = Color3.fromRGB(24, 24, 34)
        card.BorderSizePixel = 0
        card.Size = UDim2.new(1, -8, 0, 0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.LayoutOrder = 3
        local cCorner = Instance.new("UICorner")
        cCorner.CornerRadius = UDim.new(0, 8)
        cCorner.Parent = card
        local cStroke = Instance.new("UIStroke")
        cStroke.Color = Color3.fromRGB(245, 180, 60)
        cStroke.Thickness = 1
        cStroke.Transparency = 0.35
        cStroke.Parent = card
        local cPad = Instance.new("UIPadding")
        cPad.PaddingTop = UDim.new(0, 8)
        cPad.PaddingBottom = UDim.new(0, 8)
        cPad.PaddingLeft = UDim.new(0, 8)
        cPad.PaddingRight = UDim.new(0, 8)
        cPad.Parent = card
        local cLay = Instance.new("UIListLayout")
        cLay.SortOrder = Enum.SortOrder.LayoutOrder
        cLay.Padding = UDim.new(0, 6)
        cLay.Parent = card

        -- Header row: warning triangle with "!" + "Lưu Ý:"
        local hdr = Instance.new("Frame")
        hdr.Name = "WarnHeader"
        hdr.BackgroundTransparency = 1
        hdr.Size = UDim2.new(1, 0, 0, 20)
        hdr.LayoutOrder = 1
        hdr.Parent = card

        local triWrap = Instance.new("Frame")
        triWrap.Name = "WarnIcon"
        triWrap.BackgroundTransparency = 1
        triWrap.Size = UDim2.fromOffset(20, 18)
        triWrap.Position = UDim2.fromOffset(0, 1)
        triWrap.Parent = hdr

        local tri = Instance.new("TextLabel")
        tri.BackgroundTransparency = 1
        tri.Size = UDim2.fromScale(1, 1)
        tri.Font = Enum.Font.GothamBlack
        tri.TextSize = 19
        tri.TextColor3 = Color3.fromRGB(255, 196, 54)
        tri.Text = "▲"
        tri.TextXAlignment = Enum.TextXAlignment.Center
        tri.TextYAlignment = Enum.TextYAlignment.Center
        tri.Parent = triWrap

        local excl = Instance.new("TextLabel")
        excl.BackgroundTransparency = 1
        excl.Size = UDim2.fromScale(1, 1)
        excl.Position = UDim2.fromOffset(0, 2)
        excl.Font = Enum.Font.GothamBlack
        excl.TextSize = 10
        excl.TextColor3 = Color3.fromRGB(22, 18, 10)
        excl.Text = "!"
        excl.TextXAlignment = Enum.TextXAlignment.Center
        excl.TextYAlignment = Enum.TextYAlignment.Center
        excl.Parent = triWrap

        local hdrTxt = Instance.new("TextLabel")
        hdrTxt.BackgroundTransparency = 1
        hdrTxt.Position = UDim2.fromOffset(24, 0)
        hdrTxt.Size = UDim2.new(1, -24, 1, 0)
        hdrTxt.Font = Enum.Font.GothamBold
        hdrTxt.TextSize = 12
        hdrTxt.TextColor3 = Color3.fromRGB(255, 206, 84)
        hdrTxt.TextXAlignment = Enum.TextXAlignment.Left
        hdrTxt.TextYAlignment = Enum.TextYAlignment.Center
        hdrTxt.Text = "Lưu Ý:"
        hdrTxt.Parent = hdr

        -- Notice description
        local desc = Instance.new("TextLabel")
        desc.BackgroundTransparency = 1
        desc.Size = UDim2.new(1, 0, 0, 0)
        desc.AutomaticSize = Enum.AutomaticSize.Y
        desc.Font = info.Font
        desc.TextSize = math.max(10, info.TextSize)
        desc.TextColor3 = Color3.fromRGB(235, 232, 224)
        desc.TextXAlignment = Enum.TextXAlignment.Left
        desc.TextYAlignment = Enum.TextYAlignment.Top
        desc.TextWrapped = true
        desc.RichText = true
        desc.LayoutOrder = 2
        desc.Text = "Nếu vô tình làm lỗi đồ họa của map, bấm nút bên dưới để " .. col("#ff6b6b", "TỰ TẮT HỆ THỐNG") .. ", gỡ ép đồ họa về " .. col(LowGfx.GREEN, "gốc Roblox") .. " và " .. col(LowGfx.YELLOW, "TỰ ĐỘNG REJOIN / ĐỔI SERVER") .. " để tải lại map sạch:"
        desc.Parent = card

        -- Single 1-click Restore & Server Hop button (with __ServerBrowser + public API fallback)
        local restoreBtn = Instance.new("TextButton")
        restoreBtn.Name = "RestoreAndRejoinBtn"
        restoreBtn.BackgroundColor3 = Color3.fromRGB(46, 78, 128)
        restoreBtn.BorderSizePixel = 0
        restoreBtn.Size = UDim2.new(1, 0, 0, 34)
        restoreBtn.TextWrapped = true
        restoreBtn.Font = Enum.Font.GothamBold
        restoreBtn.TextSize = 11
        restoreBtn.TextColor3 = Color3.fromRGB(240, 248, 255)
        LowGfx.restoreMode = LowGfx.restoreMode or 1
        local modeRow = Instance.new("Frame")
        modeRow.Name = "RestoreModeRow"
        modeRow.BackgroundTransparency = 1
        modeRow.Size = UDim2.new(1, 0, 0, 28)
        modeRow.LayoutOrder = 3
        local mrLayout = Instance.new("UIListLayout")
        mrLayout.FillDirection = Enum.FillDirection.Horizontal
        mrLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
        mrLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        mrLayout.Padding = UDim.new(0, 4)
        mrLayout.SortOrder = Enum.SortOrder.LayoutOrder
        mrLayout.Parent = modeRow
        modeRow.Parent = card

        local rModeBtns = {}
        local rModeDefs = {
            { id = 1, short = "1. Chung",      btn = "Khôi phục & Đổi server" },
            { id = 2, short = "2. Khôi phục",   btn = "Khôi phục Map" },
            { id = 3, short = "3. Đổi Server",  btn = "Đổi Server" },
        }
        local function rModeLabel()
            local m = LowGfx.restoreMode or 1
            for _, d in ipairs(rModeDefs) do
                if d.id == m then return d.btn .. (" (" .. (CONFIG.KEYS.Rejoin and CONFIG.KEYS.Rejoin.Name or "Home") .. ")") end
            end
            return "Khôi phục & Đổi server" .. (" (" .. (CONFIG.KEYS.Rejoin and CONFIG.KEYS.Rejoin.Name or "Home") .. ")")
        end
        local function rUpdateModeBtns()
            local cur = LowGfx.restoreMode or 1
            for id, b in pairs(rModeBtns) do
                local active = (id == cur)
                b.BackgroundColor3 = active and Color3.fromRGB(46, 118, 212) or Color3.fromRGB(28, 34, 48)
                b.TextColor3 = active and Color3.fromRGB(248, 252, 255) or Color3.fromRGB(168, 182, 210)
            end
            if not rRunning then
                restoreBtn.Text = rModeLabel()
            end
        end
        for _, d in ipairs(rModeDefs) do
            local mb = Instance.new("TextButton")
            mb.Name = "RestoreMode_" .. tostring(d.id)
            mb.Size = UDim2.new(1/3, -3, 1, 0)
            mb.TextWrapped = false
            mb.TextTruncate = Enum.TextTruncate.AtEnd
            mb.BorderSizePixel = 0
            mb.Font = Enum.Font.GothamBold
            mb.TextSize = 10
            mb.Text = d.short
            mb.AutoButtonColor = true
            mb.Active = true
            mb.LayoutOrder = d.id
            local mc = Instance.new("UICorner")
            mc.CornerRadius = UDim.new(0, 6)
            mc.Parent = mb
            mb.Parent = modeRow
            rModeBtns[d.id] = mb
            mb.Activated:Connect(function()
                if rRunning then return end
                LowGfx.restoreMode = d.id
                rUpdateModeBtns()
            end)
        end

        restoreBtn.Text = rModeLabel()
        restoreBtn.AutoButtonColor = true
        restoreBtn.Active = true
        restoreBtn.LayoutOrder = 4
        local rbCorner = Instance.new("UICorner")
        rbCorner.CornerRadius = UDim.new(0, 6)
        rbCorner.Parent = restoreBtn
        local rbStroke = Instance.new("UIStroke")
        rbStroke.Color = Color3.fromRGB(118, 178, 255)
        rbStroke.Thickness = 1
        rbStroke.Transparency = 0.15
        rbStroke.Parent = restoreBtn
        restoreBtn.Parent = card
        rUpdateModeBtns()

        local restoreStatus = Instance.new("TextLabel")
        restoreStatus.Name = "RestoreRejoinStatus"
        restoreStatus.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
        restoreStatus.BorderSizePixel = 0
        restoreStatus.Size = UDim2.new(1, 0, 0, 0)
        restoreStatus.AutomaticSize = Enum.AutomaticSize.Y
        restoreStatus.Font = info.Font
        restoreStatus.TextSize = 10
        restoreStatus.TextColor3 = Color3.fromRGB(210, 224, 245)
        restoreStatus.TextXAlignment = Enum.TextXAlignment.Left
        restoreStatus.TextYAlignment = Enum.TextYAlignment.Center
        restoreStatus.TextWrapped = true
        restoreStatus.RichText = true
        restoreStatus.Text = "Sẵn sàng. Bấm nút hoặc phím " .. (CONFIG.KEYS.Rejoin and CONFIG.KEYS.Rejoin.Name or "Home")
        restoreStatus.LayoutOrder = 5
        local rsCorner = Instance.new("UICorner")
        rsCorner.CornerRadius = UDim.new(0, 6)
        rsCorner.Parent = restoreStatus
        local rsPad = Instance.new("UIPadding")
        rsPad.PaddingTop = UDim.new(0, 5)
        rsPad.PaddingBottom = UDim.new(0, 5)
        rsPad.PaddingLeft = UDim.new(0, 7)
        rsPad.PaddingRight = UDim.new(0, 7)
        rsPad.Parent = restoreStatus
        restoreStatus.Parent = card

        local rInterval, rFailRetryDelay = 6, 2
        local rCallTimeout, rScanBudget, rChooseTimeout = 2.2, 4.5, 18
        local rMaxPing = 140
        local rDataFile = "rejoin_data.json"
        local rRestrictedBan, rLongBan, rShortBan = 86400, 1800, 120
        local rEstimates = {
            { "vietnam", 25 }, { "ho chi minh", 25 }, { "hanoi", 25 }, { "vn", 25 },
            { "singapore", 40 }, { "sing", 40 }, { "sg", 40 },
            { "hong kong", 50 }, { "hk", 50 },
            { "malaysia", 55 }, { "kuala lumpur", 55 }, { "my", 55 },
            { "thailand", 55 }, { "bangkok", 55 }, { "th", 55 },
            { "taiwan", 65 }, { "taipei", 65 }, { "tw", 65 },
            { "philippines", 70 }, { "manila", 70 }, { "ph", 70 },
            { "indonesia", 75 }, { "jakarta", 75 }, { "id", 75 },
            { "japan", 90 }, { "tokyo", 90 }, { "osaka", 90 }, { "jp", 90 },
            { "korea", 95 }, { "seoul", 95 }, { "kr", 95 },
            { "india", 110 }, { "mumbai", 110 }, { "asia", 80 },
            { "australia", 135 }, { "sydney", 135 }, { "au", 135 },
            { "germany", 220 }, { "frankfurt", 220 }, { "netherlands", 225 },
            { "france", 230 }, { "paris", 230 }, { "uk", 235 }, { "london", 235 },
            { "united states", 240 }, { "us", 240 }, { "california", 210 }, { "texas", 250 },
            { "brazil", 320 }, { "br", 320 },
        }

        local rRunning, rRun, rTurn, rFails, rTokenFails = false, 0, 0, 0, 0
        local rStarted, rFlooded, rBusy, rRecorded, rFastFail = false, false, false, false, false
        local rTarget, rRootPlace, rCurrentRegion = nil, nil, nil
        local rScannedAt = -math.huge
        local rMessage, rLastError = "Sẵn sàng. Đang quét server...", ""
        local rServers = {}
        local rFailedSession = {}
        local rToastToken = 0
        local rTs = game:GetService("TeleportService")
        local rRs = game:GetService("ReplicatedStorage")
        local rGs = game:GetService("GuiService")
        local rHttp = game:GetService("HttpService")
        local rStats = game:GetService("Stats")
        local rPlayers = game:GetService("Players")
        local rLp = rPlayers.LocalPlayer

        local rData = { bad = {}, pings = {}, cache = {}, cachePlace = 0 }
        pcall(function()
            if readfile then
                local saved = rHttp:JSONDecode(readfile(rDataFile))
                rData.bad = saved.bad or {}
                rData.pings = saved.pings or {}
                rData.last = saved.last
                if type(saved.cache) == "table" then
                    rData.cache = saved.cache
                end
                rData.cachePlace = tonumber(saved.cachePlace) or 0
            end
        end)
        for sid, expires in pairs(rData.bad) do
            if type(expires) ~= "number" or expires <= os.time() then
                rData.bad[sid] = nil
            end
        end
        if rData.last and rData.last.id == game.JobId then
            rCurrentRegion = rData.last.region
        end
        if rData.cachePlace == game.PlaceId and type(rData.cache) == "table" then
            local nowOs = os.time()
            local nowTick = tick()
            for sid, info in pairs(rData.cache) do
                if type(sid) == "string" and sid ~= game.JobId and type(info) == "table" then
                    local ts = tonumber(info.ts) or 0
                    local cnt = tonumber(info.count) or 0
                    local badExp = rData.bad[sid]
                    if (nowOs - ts) < 600 and cnt >= 1 and (not badExp or badExp <= nowOs) then
                        rServers[sid] = {
                            count = cnt,
                            region = info.region,
                            apiPing = tonumber(info.apiPing) or nil,
                            seen = nowTick - math.max(0, nowOs - ts),
                            source = info.source or "cache",
                        }
                    end
                end
            end
        else
            rData.cache = {}
            rData.cachePlace = game.PlaceId
        end

        local function rSave()
            pcall(function()
                if writefile then
                    writefile(rDataFile, rHttp:JSONEncode(rData))
                end
            end)
        end

        pcall(function()
            local cg = (gethui and gethui()) or game:GetService("CoreGui")
            local oldT = cg and cg:FindFirstChild("KatoRejoinToastGui")
            if oldT then oldT:Destroy() end
        end)
        local rToastGui = Instance.new("ScreenGui")
        rToastGui.Name = "KatoRejoinToastGui"
        rToastGui.ResetOnSpawn = false
        rToastGui.IgnoreGuiInset = true
        rToastGui.DisplayOrder = 1000
        pcall(function()
            local parented = pcall(function()
                rToastGui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
            end)
            if not parented and rLp then
                rToastGui.Parent = rLp:FindFirstChildOfClass("PlayerGui") or rLp:WaitForChild("PlayerGui", 3)
            end
        end)

        local rToastFrame = Instance.new("Frame")
        rToastFrame.Name = "Toast"
        rToastFrame.AnchorPoint = Vector2.new(1, 0)
        rToastFrame.Position = UDim2.new(1, -14, 0, 14)
        rToastFrame.Size = UDim2.fromOffset(344, 0)
        rToastFrame.AutomaticSize = Enum.AutomaticSize.Y
        rToastFrame.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
        rToastFrame.BackgroundTransparency = 1
        rToastFrame.BorderSizePixel = 0
        rToastFrame.Active = false
        rToastFrame.Selectable = false
        rToastFrame.Visible = false
        rToastFrame.Parent = rToastGui

        local rtCorner = Instance.new("UICorner")
        rtCorner.CornerRadius = UDim.new(0, 9)
        rtCorner.Parent = rToastFrame
        local rtStroke = Instance.new("UIStroke")
        rtStroke.Color = Color3.fromRGB(92, 162, 248)
        rtStroke.Thickness = 1
        rtStroke.Transparency = 1
        rtStroke.Parent = rToastFrame
        local rtBar = Instance.new("Frame")
        rtBar.Size = UDim2.new(0, 4, 1, -12)
        rtBar.Position = UDim2.fromOffset(6, 6)
        rtBar.BackgroundColor3 = Color3.fromRGB(92, 162, 248)
        rtBar.BackgroundTransparency = 1
        rtBar.BorderSizePixel = 0
        rtBar.Active = false
        rtBar.Selectable = false
        rtBar.Parent = rToastFrame
        local rtbCorner = Instance.new("UICorner")
        rtbCorner.CornerRadius = UDim.new(0, 4)
        rtbCorner.Parent = rtBar

        local rtTitle = Instance.new("TextLabel")
        rtTitle.BackgroundTransparency = 1
        rtTitle.Position = UDim2.fromOffset(18, 8)
        rtTitle.Size = UDim2.new(1, -84, 0, 0)
        rtTitle.AutomaticSize = Enum.AutomaticSize.Y
        rtTitle.Font = Enum.Font.GothamBold
        rtTitle.TextSize = 12
        rtTitle.TextColor3 = Color3.fromRGB(240, 246, 255)
        rtTitle.TextTransparency = 1
        rtTitle.TextXAlignment = Enum.TextXAlignment.Left
        rtTitle.TextWrapped = true
        rtTitle.RichText = true
        rtTitle.Active = false
        rtTitle.Selectable = false
        rtTitle.Parent = rToastFrame

        local rtBody = Instance.new("TextLabel")
        rtBody.BackgroundTransparency = 1
        rtBody.Position = UDim2.fromOffset(18, 30)
        rtBody.Size = UDim2.new(1, -28, 0, 0)
        rtBody.AutomaticSize = Enum.AutomaticSize.Y
        rtBody.Font = Enum.Font.Gotham
        rtBody.TextSize = 11
        rtBody.LineHeight = 1.18
        rtBody.TextColor3 = Color3.fromRGB(206, 218, 236)
        rtBody.TextTransparency = 1
        rtBody.TextXAlignment = Enum.TextXAlignment.Left
        rtBody.TextYAlignment = Enum.TextYAlignment.Top
        rtBody.TextWrapped = true
        rtBody.RichText = true
        rtBody.Active = false
        rtBody.Selectable = false
        rtBody.Parent = rToastFrame
        local rtPad = Instance.new("UIPadding")
        rtPad.PaddingBottom = UDim.new(0, 10)
        rtPad.Parent = rToastFrame

        local rtStopBtn = Instance.new("TextButton")
        rtStopBtn.Name = "StopRejoinBtn"
        rtStopBtn.AnchorPoint = Vector2.new(1, 0)
        rtStopBtn.Position = UDim2.new(1, -6, 0, 5)
        rtStopBtn.Size = UDim2.fromOffset(52, 20)
        rtStopBtn.BackgroundColor3 = Color3.fromRGB(190, 56, 56)
        rtStopBtn.BorderSizePixel = 0
        rtStopBtn.Font = Enum.Font.GothamBold
        rtStopBtn.TextSize = 10
        rtStopBtn.TextColor3 = Color3.new(1, 1, 1)
        rtStopBtn.Text = "DỪNG"
        rtStopBtn.Visible = false
        rtStopBtn.ZIndex = 10
        rtStopBtn.Parent = rToastFrame
        local rtsbCorner = Instance.new("UICorner")
        rtsbCorner.CornerRadius = UDim.new(0, 5)
        rtsbCorner.Parent = rtStopBtn

        local function rShowToast(title, body, accent, duration)
            pcall(function()
                if not alive or not rToastFrame or not rToastFrame.Parent then return end
                rToastToken = rToastToken + 1
                local myTok = rToastToken
                local col = accent or Color3.fromRGB(92, 162, 248)
                rtTitle.Text = tostring(title or "Rejoin")
                rtBody.Text = tostring(body or "")
                rtBar.BackgroundColor3 = col
                rtStroke.Color = col
                rtStopBtn.Visible = rRunning
                rToastFrame.Visible = true
                local ti = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
                LowGfx._TweenSvc:Create(rToastFrame, ti, { BackgroundTransparency = 0.12 }):Play()
                LowGfx._TweenSvc:Create(rtStroke, ti, { Transparency = 0.2 }):Play()
                LowGfx._TweenSvc:Create(rtBar, ti, { BackgroundTransparency = 0 }):Play()
                LowGfx._TweenSvc:Create(rtTitle, ti, { TextTransparency = 0 }):Play()
                LowGfx._TweenSvc:Create(rtBody, ti, { TextTransparency = 0 }):Play()
                task.delay(duration or 3.5, function()
                    if not alive or rToastToken ~= myTok or not rToastFrame or not rToastFrame.Parent then return end
                    local to = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
                    local tw = LowGfx._TweenSvc:Create(rToastFrame, to, { BackgroundTransparency = 1 })
                    LowGfx._TweenSvc:Create(rtStroke, to, { Transparency = 1 }):Play()
                    LowGfx._TweenSvc:Create(rtBar, to, { BackgroundTransparency = 1 }):Play()
                    LowGfx._TweenSvc:Create(rtTitle, to, { TextTransparency = 1 }):Play()
                    LowGfx._TweenSvc:Create(rtBody, to, { TextTransparency = 1 }):Play()
                    tw:Play()
                    tw.Completed:Connect(function()
                        if rToastToken == myTok and rToastFrame then
                            rToastFrame.Visible = false
                        end
                    end)
                end)
            end)
        end

        local function rMinPlayers()
            local maxP = tonumber(rPlayers.MaxPlayers) or 12
            return math.max(3, math.floor(maxP * 0.35))
        end

        local function rGetPing()
            local okN, net = pcall(function()
                return rLp and rLp:GetNetworkPing() or 0
            end)
            if okN and type(net) == "number" and net > 0 then
                return math.floor(net * 1000 + 0.5)
            end
            local ok, value = pcall(function()
                return math.floor(rStats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
            end)
            return ok and value or nil
        end

        local function rRender()
            pcall(function()
                if not restoreStatus or not restoreStatus.Parent then return end
                local ping = rGetPing()
                local count = #rPlayers:GetPlayers()
                local maxP = rPlayers.MaxPlayers
                restoreStatus.Text = rMessage .. "\nPing: " .. (ping and (ping .. " ms") or "?")
                    .. " | Người: " .. count .. "/" .. maxP
                    .. (rCurrentRegion and (" | " .. rCurrentRegion) or "")
            end)
        end

        local rCustomTitle = nil
        local function rStatus(txt, toastAccent, notify, customTitle)
            if customTitle ~= nil then rCustomTitle = customTitle end
            local useTitle = customTitle or rCustomTitle or (rRunning and "Đang đổi server" or "Rejoin Server")
            rMessage = txt
            rRender()
            if notify == "live" then
                pcall(function()
                    if not alive or not rToastFrame or not rToastFrame.Parent then return end
                    rtTitle.Text = tostring(useTitle)
                    rtBody.Text = tostring(txt or "")
                    if toastAccent then
                        rtBar.BackgroundColor3 = toastAccent
                        rtStroke.Color = toastAccent
                    end
                    rtStopBtn.Visible = rRunning
                    if not rToastFrame.Visible then
                        rShowToast(useTitle, txt, toastAccent, 4.5)
                    end
                end)
            elseif notify ~= false then
                rShowToast(useTitle, txt, toastAccent, rRunning and 4.5 or 3.2)
            end
        end

        local function rGetBrowser()
            return rRs:FindFirstChild("__ServerBrowser")
        end

        local function rRegionPing(name)
            if not name then return 999 end
            if rData.pings[name] then
                return rData.pings[name]
            end
            local lower = string.lower(name)
            for _, item in ipairs(rEstimates) do
                local pat = item[1]
                if #pat <= 2 then
                    if lower == pat or lower:match("^" .. pat .. "[^a-z]") or lower:match("[^a-z]" .. pat .. "$") or lower:match("[^a-z]" .. pat .. "[^a-z]") then
                        return item[2]
                    end
                elseif string.find(lower, pat, 1, true) then
                    return item[2]
                end
            end
            return 260
        end

        local function rIsBad(id)
            if not id then return true end
            if rFailedSession[id] then return true end
            return rData.bad[id] ~= nil and rData.bad[id] > os.time()
        end

        local function rBan(id, seconds)
            if not id then return end
            rFailedSession[id] = true
            rServers[id] = nil
            if type(rData.cache) == "table" then
                rData.cache[id] = nil
            end
            rData.bad[id] = math.max(rData.bad[id] or 0, os.time() + seconds)
            rSave()
        end

        local function rCandidates(requirePopulated)
            local found = {}
            local maxP = tonumber(rPlayers.MaxPlayers) or 12
            local minP = requirePopulated and 2 or 1
            local maxAllowed = math.max(1, maxP - 1)
            for id, server in pairs(rServers) do
                local cnt = tonumber(server.count) or 0
                if id ~= game.JobId and not rIsBad(id) and cnt >= minP and cnt <= maxAllowed and (tick() - server.seen) < 300 then
                    table.insert(found, id)
                end
            end
            return found
        end

        local function rTargetPing()
            local low = rMaxPing
            for _, value in pairs(rData.pings) do
                if value > 0 and value < low then
                    low = value
                end
            end
            return math.min(rMaxPing, math.max(45, low + 25))
        end

        local function rCountPreferred()
            local total, limit = 0, rTargetPing()
            for _, id in ipairs(rCandidates(true)) do
                local name = rServers[id].region
                if name and rRegionPing(name) <= limit then
                    total = total + 1
                end
            end
            return total
        end

        local function rFetch(browser, page)
            local done, ok, list = false, false, nil
            task.spawn(function()
                ok, list = pcall(function()
                    return browser:InvokeServer(page)
                end)
                done = true
            end)
            local deadline = tick() + rCallTimeout
            while not done and tick() < deadline do
                task.wait(0.05)
            end
            return done and ok, list
        end

        local function rIngestPage(list)
            if type(list) ~= "table" then return false end
            local hadAny = false
            for id, sinfo in pairs(list) do
                local count = type(sinfo) == "table" and tonumber(sinfo.Count)
                if type(id) == "string" and count then
                    hadAny = true
                    local reg = sinfo.Region or sinfo.region or sinfo.Location or sinfo.location or sinfo.Country or sinfo.country
                    if type(reg) == "string" then
                        reg = reg:match("^%s*(.-)%s*$")
                    else
                        reg = nil
                    end
                    local prev = rServers[id]
                    rServers[id] = { count = count, region = (reg and reg ~= "") and reg or (prev and prev.region) or nil, apiPing = (prev and prev.apiPing) or nil, seen = tick() }
                end
            end
            return hadAny
        end

        local function rScan(quick)
            local browser = rGetBrowser()
            if not browser then return end
            local maxPage = quick and 25 or 40
            local batch = 3
            local empty, deadline = 0, tick() + rScanBudget
            for startPage = 1, maxPage, batch do
                if not alive then return end
                local results = {}
                local doneCount = 0
                local total = math.min(batch, maxPage - startPage + 1)
                for offset = 0, total - 1 do
                    local p = startPage + offset
                    task.spawn(function()
                        local ok, list = rFetch(browser, p)
                        results[offset + 1] = { ok = ok, list = list }
                        doneCount = doneCount + 1
                    end)
                end
                local bDead = tick() + rCallTimeout + 0.3
                while alive and doneCount < total and tick() < bDead do
                    task.wait(0.05)
                end
                local batchHadAny = false
                for i = 1, total do
                    local r = results[i]
                    if r and r.ok and rIngestPage(r.list) then
                        batchHadAny = true
                    end
                end
                empty = batchHadAny and 0 or (empty + 1)
                if empty >= 2 then break end
                if quick and (rCountPreferred() >= 2 or tick() >= deadline) then
                    rScannedAt = tick()
                    return
                end
                task.wait(0.15)
            end
            rScannedAt = tick()
        end

        local rBestByPingAndPlayers
        local function rSaveCache()
            pcall(function()
                local ids = rCandidates(false)
                if #ids == 0 then return end
                local best = {}
                for _, sid in ipairs(ids) do
                    table.insert(best, sid)
                end
                table.sort(best, function(a, b)
                    local sa, sb = rServers[a], rServers[b]
                    local pa = (sa and sa.region and rRegionPing(sa.region)) or ((sa and tonumber(sa.apiPing)) and (200 + tonumber(sa.apiPing)) or 999)
                    local pb = (sb and sb.region and rRegionPing(sb.region)) or ((sb and tonumber(sb.apiPing)) and (200 + tonumber(sb.apiPing)) or 999)
                    if pa ~= pb then return pa < pb end
                    return ((sa and tonumber(sa.count)) or 0) > ((sb and tonumber(sb.count)) or 0)
                end)
                local cache = {}
                local nowOs = os.time()
                local kept = 0
                if rData.cachePlace == game.PlaceId and type(rData.cache) == "table" then
                    for sid, info in pairs(rData.cache) do
                        if type(sid) == "string" and sid ~= game.JobId and not rIsBad(sid) and type(info) == "table" and (nowOs - (tonumber(info.ts) or 0)) < 600 then
                            cache[sid] = info
                            kept = kept + 1
                        end
                    end
                end
                for i = 1, math.min(80, #best) do
                    local sid = best[i]
                    local s = rServers[sid]
                    if s and sid ~= game.JobId and not rIsBad(sid) then
                        cache[sid] = {
                            count = tonumber(s.count) or 1,
                            region = s.region,
                            apiPing = tonumber(s.apiPing) or nil,
                            source = s.source or "scan",
                            ts = nowOs,
                        }
                    end
                end
                local trimmed, total = {}, 0
                for sid, info in pairs(cache) do
                    if total >= 80 then break end
                    trimmed[sid] = info
                    total = total + 1
                end
                rData.cache = trimmed
                rData.cachePlace = game.PlaceId
                rSave()
            end)
        end

        local rHttpBlockedUntil = 0
        local function rGetHeader(headers, name)
            if type(headers) ~= "table" then return nil end
            local target = string.lower(name)
            for k, v in pairs(headers) do
                if string.lower(tostring(k)) == target then
                    return v
                end
            end
            return nil
        end

        local function rHttpGet(url)
            local nowClock = os.clock()
            if nowClock < rHttpBlockedUntil then
                return nil
            end
            local reqFn = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
            if reqFn then
                local okR, res = pcall(reqFn, {
                    Url = url,
                    Method = "GET",
                    Headers = { ["Accept"] = "application/json" },
                })
                if okR and type(res) == "table" then
                    local code = tonumber(res.StatusCode or res.Status)
                    if code == 429 then
                        local waitSec = tonumber(rGetHeader(res.Headers, "Retry-After")) or 60
                        waitSec = math.clamp(waitSec, 15, 900)
                        rHttpBlockedUntil = os.clock() + waitSec
                        if not rRunning then
                            rStatus(("HTTP 429: tạm chờ %ds"):format(waitSec), Color3.fromRGB(245, 186, 62))
                        end
                        return nil
                    end
                    local body = res.Body or res.body
                    if code == 200 and type(body) == "string" and #body > 10 then
                        return body
                    end
                    return nil
                end
            end
            local ok, body = pcall(function() return game:HttpGet(url) end)
            if ok and type(body) == "string" and #body > 10 then
                return body
            end
            return nil
        end

        local function rListWeb()
            local preferred, backup = {}, {}
            local now = tick()
            pcall(function()
                local cursor = ""
                for _page = 1, 3 do
                    local url = "https://games.roblox.com/v1/games/" .. tostring(game.PlaceId) .. "/servers/Public?sortOrder=Asc&limit=100"
                    if cursor ~= "" then
                        url = url .. "&cursor=" .. rHttp:UrlEncode(cursor)
                    end
                    local raw = rHttpGet(url)
                    if not raw then
                        break
                    end
                    local okD, decoded = pcall(function() return rHttp:JSONDecode(raw) end)
                    if not okD or type(decoded) ~= "table" then break end
                    for _, srv in ipairs(decoded.data or {}) do
                        local sid = srv.id
                        local playing = tonumber(srv.playing) or 0
                        local maxP = tonumber(srv.maxPlayers) or 0
                        local ping = tonumber(srv.ping) or 999
                        if type(sid) == "string" and sid ~= game.JobId and not rIsBad(sid) and maxP > 0 and playing >= 1 and playing < maxP then
                            local prev = rServers[sid]
                            rServers[sid] = { count = playing, region = prev and prev.region or nil, apiPing = (ping > 0 and ping < 999) and ping or (prev and prev.apiPing) or nil, seen = now, source = prev and prev.source or "web" }
                            local entry = { id = sid, playing = playing, ping = ping }
                            if ping <= rMaxPing then
                                table.insert(preferred, entry)
                            else
                                table.insert(backup, entry)
                            end
                        end
                    end
                    if not rRunning then
                        local foundNow = rCandidates(false)
                        if #foundNow > 0 then
                            local bestIds = rBestByPingAndPlayers(foundNow)
                            local bestTxt = ""
                            if #bestIds > 0 then
                                local bid = bestIds[1]
                                local bs = rServers[bid]
                                local bName = (bs and bs.region) or ("ID " .. tostring(bid):sub(1, 8))
                                local bCnt = (bs and tonumber(bs.count)) or 0
                                local maxP = tonumber(rPlayers.MaxPlayers) or 12
                                local bPingStr = (bs and bs.region) and ("~%d ms"):format(rRegionPing(bs.region)) or ((bs and tonumber(bs.apiPing)) and ("API %d ms"):format(tonumber(bs.apiPing)) or "Chưa rõ ping")
                                bestTxt = ("\nTốt nhất: %s • %s (%d/%d)"):format(bName, bPingStr, bCnt, maxP)
                            end
                            rCustomTitle = nil
                            rStatus(("Sẵn sàng • %d server hợp lệ%s"):format(#foundNow, bestTxt), Color3.fromRGB(76, 198, 118), false)
                        end
                    end
                    local nxt = decoded.nextPageCursor
                    if type(nxt) == "string" and nxt ~= "" then
                        cursor = nxt
                        task.wait(0.8)
                    else
                        break
                    end
                end
            end)
            if #preferred > 0 or #backup > 0 then
                rSaveCache()
            end
            local function sortBest(a, b)
                if a.ping ~= b.ping then return a.ping < b.ping end
                return a.playing < b.playing
            end
            local chosen = #preferred > 0 and preferred or backup
            table.sort(chosen, sortBest)
            local ids = {}
            for i = 1, math.min(12, #chosen) do
                table.insert(ids, chosen[i].id)
            end
            return ids
        end

        rBestByPingAndPlayers = function(list)
            local sea, under200, fallback = {}, {}, {}
            for _, id in ipairs(list) do
                local s = rServers[id]
                local ping = (s and s.region and rRegionPing(s.region)) or ((s and tonumber(s.apiPing)) and (200 + tonumber(s.apiPing)) or 999)
                local entry = { id = id, ping = ping, count = (s and s.count) or 0 }
                if ping <= 120 then
                    table.insert(sea, entry)
                elseif ping <= 200 then
                    table.insert(under200, entry)
                else
                    table.insert(fallback, entry)
                end
            end
            local function cmp(a, b)
                if a.ping ~= b.ping then return a.ping < b.ping end
                return a.count > b.count
            end
            local pool = (#sea > 0 and sea) or (#under200 > 0 and under200) or fallback
            table.sort(pool, cmp)
            local top = {}
            for i = 1, math.min(8, #pool) do
                table.insert(top, pool[i].id)
            end
            return top
        end

        local function rChoose()
            if rCountPreferred() == 0 and (#rCandidates(true) == 0 or tick() - rScannedAt >= 30) then
                rScan(true)
            end
            local list = rCandidates(false)
            local hasKnownLow = false
            for _, id in ipairs(list) do
                local s = rServers[id]
                local p = (s and tonumber(s.ping)) or rRegionPing(s and s.region)
                if p and p > 0 and p <= 160 then
                    hasKnownLow = true
                    break
                end
            end
            if not hasKnownLow then
                rListWeb()
                list = rCandidates(false)
            end

            local browserList = {}
            local hasB = rGetBrowser() ~= nil
            for _, id in ipairs(list) do
                local s = rServers[id]
                if not hasB or not s or s.source ~= "web" then
                    table.insert(browserList, id)
                end
            end
            local pool = rBestByPingAndPlayers(hasB and #browserList > 0 and browserList or list)
            if #pool == 0 and not hasB then
                pool = rListWeb()
            end
            if #pool == 0 then return nil end
            return pool[1]
        end

        local function rGetRootPlace()
            local cur = tonumber(rRootPlace)
            if not cur or cur <= 0 then
                rRootPlace = nil
                pcall(function()
                    local body = game:HttpGet("https://games.roblox.com/v1/games?universeIds=" .. tostring(game.GameId))
                    local decoded = rHttp:JSONDecode(body)
                    local rp = decoded and decoded.data and decoded.data[1] and tonumber(decoded.data[1].rootPlaceId)
                    if rp and rp > 0 then
                        rRootPlace = rp
                    end
                end)
            end
            local out = tonumber(rRootPlace)
            if out and out > 0 then return out end
            return game.PlaceId
        end

        local function rDescribeResult(result, reason)
            local label
            if result == Enum.TeleportResult.GameFull then
                label = "Server đã đầy người"
            elseif result == Enum.TeleportResult.Flooded then
                label = "Bị giới hạn tốc độ dịch chuyển (Flooded)"
            elseif result == Enum.TeleportResult.Unauthorized then
                label = "Không có quyền vào server (bị chặn/riêng tư)"
            elseif result == Enum.TeleportResult.GameEnded then
                label = "Server đã đóng hoặc kết thúc"
            elseif result == Enum.TeleportResult.GameNotFound then
                label = "Không tìm thấy server/game"
            elseif result == Enum.TeleportResult.IsTeleporting then
                label = "Đang có một phiên dịch chuyển khác chạy"
            elseif result == Enum.TeleportResult.Failure then
                label = "Lỗi kết nối/dịch chuyển từ Roblox"
            else
                label = tostring(result)
            end
            local msg = reason and tostring(reason):match("^%s*(.-)%s*$") or ""
            if msg:lower():find("teleport token", 1, true) then
                return "Game yêu cầu token dịch chuyển từ server (chỉ dùng __ServerBrowser)"
            end
            if msg ~= "" then
                return label .. " (" .. msg .. ")"
            end
            return label
        end

        local rMethodIdx = 1
        local rAttemptInMethod = 0
        local rPrechosenId = nil

        local function rGetMethods()
            if rGetBrowser() then
                return { "__ServerBrowser", "TeleportToPlaceInstance", "Teleport" }
            end
            return { "TeleportToPlaceInstance", "Teleport" }
        end

        local function rCurrentMethodName()
            local methods = rGetMethods()
            if rMethodIdx > #methods then rMethodIdx = 1 end
            return methods[rMethodIdx]
        end

        local function rAdvanceAttempt()
            local methods = rGetMethods()
            rAttemptInMethod = rAttemptInMethod + 1
            if rAttemptInMethod > 3 then
                rAttemptInMethod = 1
                rMethodIdx = (rMethodIdx % #methods) + 1
            end
        end

        local function rFormatTarget(id, methodName)
            local maxP = tonumber(rPlayers.MaxPlayers) or 12
            if not id or methodName == "Teleport" then
                return "Đích: Place hiện tại (ngẫu nhiên) • Người: " .. (#rPlayers:GetPlayers()) .. "/" .. maxP
            end
            local sInfo = rServers[id]
            local name = sInfo and sInfo.region
            local cnt = (sInfo and tonumber(sInfo.count)) or 0
            local srvLabel = name or ("ID " .. tostring(id):sub(1, 8))
            local pingStr
            if name then
                pingStr = ("~%d ms"):format(rRegionPing(name))
            elseif sInfo and tonumber(sInfo.apiPing) then
                pingStr = ("API %d ms"):format(tonumber(sInfo.apiPing))
            else
                pingStr = "Chưa rõ ping"
            end
            return ("Đích: %s • %s • Người: %d/%d"):format(srvLabel, pingStr, cnt, maxP)
        end

        local function rHop(myRun, myTurn, ready)
            rAdvanceAttempt()
            local methodName = rCurrentMethodName()
            local id = nil
            if methodName ~= "Teleport" then
                if rPrechosenId and not rIsBad(rPrechosenId) and rPrechosenId ~= game.JobId and rServers[rPrechosenId] then
                    id = rPrechosenId
                else
                    id = rChoose()
                end
            end
            rPrechosenId = nil
            if rRun ~= myRun or rTurn ~= myTurn then return end
            rTarget = id
            local sInfo = id and rServers[id]
            local name = sInfo and sInfo.region
            rData.last = id and { id = id, region = name } or nil
            rSave()
            ready()

            local line1 = rFormatTarget(id, methodName)
            local line2 = ("Lần %d/3: %s"):format(rAttemptInMethod, methodName)
            local bodyTxt = line1 .. "\n" .. line2
            local waitStart = tick()
            local waitDur = 2.0
            local firstTick = true
            local amber = Color3.fromRGB(245, 186, 62)
            while rRun == myRun and alive do
                local left = waitDur - (tick() - waitStart)
                if left <= 0 then break end
                local titleTxt = ("Đang dịch chuyển... %.1fs"):format(left)
                if firstTick then
                    firstTick = false
                    rStatus(bodyTxt, amber, true, titleTxt)
                else
                    rStatus(bodyTxt, amber, "live", titleTxt)
                end
                task.wait(0.1)
            end
            if rRun ~= myRun or not alive then return end
            local green = Color3.fromRGB(22, 163, 74)
            rStatus(bodyTxt, green, "live", '<font color="#16a34a">Đang dịch chuyển ✓</font>')
            if State.autoLoad and not LowGfx.teleportQueued then
                pcall(queueAutoLoad, false)
            end
            local okTp, errTp
            if methodName == "Teleport" or not id then
                local safePlaceId = game.PlaceId
                okTp, errTp = pcall(function()
                    rTs:Teleport(safePlaceId, rLp)
                end)
            elseif methodName == "__ServerBrowser" then
                local browser = rGetBrowser()
                if browser then
                    okTp, errTp = pcall(function()
                        browser:InvokeServer("teleport", id)
                    end)
                else
                    okTp, errTp = pcall(function()
                        rTs:TeleportToPlaceInstance(game.PlaceId, id, rLp)
                    end)
                end
            else
                okTp, errTp = pcall(function()
                    rTs:TeleportToPlaceInstance(game.PlaceId, id, rLp)
                end)
            end
            if not okTp then
                rStarted = false
                rFastFail = true
                rLastError = methodName .. ": " .. tostring(errTp)
            end
        end

        local rFloodCount = 0
        local rDeniedCount = 0
        local rDeniedMethods = {}
        local function rLoop(myRun)
            rMethodIdx = 1
            rAttemptInMethod = 0
            rDeniedMethods = {}
            rPrechosenId = nil
            rFloodCount = 0
            rDeniedCount = 0
            while rRun == myRun and alive do
                rTurn = rTurn + 1
                local myTurn, done = rTurn, false
                rStarted, rFlooded, rBusy, rFastFail, rTarget = false, false, false, false, nil
                task.spawn(function()
                    local ok, err = pcall(rHop, myRun, myTurn, function()
                        done = true
                    end)
                    if not ok then
                        rFastFail = true
                        rLastError = "Lỗi chọn/gọi server: " .. tostring(err)
                        done = true
                    end
                end)
                local begin = tick()
                while rRun == myRun and alive and not done and tick() - begin < rChooseTimeout do
                    task.wait(0.2)
                end
                local showedLiveFail = false
                if not done and rRun == myRun and alive then
                    rTurn = (rTurn or 0) + 1
                    rFastFail = true
                    rLastError = "Hết thời gian chọn server (" .. tostring(rChooseTimeout) .. "s), thử lại..."
                    rStatus(rLastError, Color3.fromRGB(240, 170, 72), "live", "Đang thử lại...")
                    task.wait(2.5)
                end
                if done then
                    begin = tick()
                    local failAt = nil
                    local nextMethodPreview = nil
                    local nextAttemptPreview = nil
                    while rRun == myRun and alive do
                        local elapsed = tick() - begin
                        if rFastFail then
                            if not failAt then
                                failAt = tick()
                                if rTarget then rBan(rTarget, rShortBan) end
                                local methods = rGetMethods()
                                local nAtt = rAttemptInMethod + 1
                                local nIdx = rMethodIdx
                                if nAtt > 3 then
                                    nAtt = 1
                                    nIdx = (nIdx % #methods) + 1
                                end
                                nextAttemptPreview = nAtt
                                nextMethodPreview = methods[nIdx]
                                if nextMethodPreview ~= "Teleport" then
                                    rPrechosenId = rChoose()
                                else
                                    rPrechosenId = nil
                                end
                            end
                            local waitAfterFail = rFlooded and math.min(60, 15 * math.max(1, rFloodCount)) or rFailRetryDelay
                            local left = waitAfterFail - (tick() - failAt)
                            if left <= 0 then break end
                            local failTitle = ("Dịch chuyển thất bại (đang thử lại... %.1fs)"):format(left)
                            local line1 = rFormatTarget(rPrechosenId, nextMethodPreview)
                            local line2 = ("Lần %d/3: %s"):format(nextAttemptPreview, nextMethodPreview)
                            local red = Color3.fromRGB(240, 96, 96)
                            if not showedLiveFail then
                                showedLiveFail = true
                                rStatus(line1 .. "\n" .. line2, red, true, failTitle)
                            else
                                rStatus(line1 .. "\n" .. line2, red, "live", failTitle)
                            end
                        elseif elapsed >= (rFlooded and 10 or rInterval) and (not rStarted or elapsed >= 18) then
                            break
                        end
                        task.wait(0.1)
                    end
                end
                if rRun ~= myRun or not alive then return end
                if not rFlooded and not rBusy and done then
                    if not rFastFail and not rStarted then
                        pcall(function() rTs:TeleportCancel() end)
                        if rTarget then rBan(rTarget, rShortBan) end
                        local methods = rGetMethods()
                        local nAtt = rAttemptInMethod + 1
                        local nIdx = rMethodIdx
                        if nAtt > 3 then
                            nAtt = 1
                            nIdx = (nIdx % #methods) + 1
                        end
                        if methods[nIdx] ~= "Teleport" then
                            rPrechosenId = rChoose()
                        else
                            rPrechosenId = nil
                        end
                        local waitStart = tick()
                        local waitDur = rFailRetryDelay
                        local red = Color3.fromRGB(240, 96, 96)
                        while rRun == myRun and alive do
                            local left = waitDur - (tick() - waitStart)
                            if left <= 0 then break end
                            local failTitle = ("Dịch chuyển thất bại (đang thử lại... %.1fs)"):format(left)
                            local line1 = rFormatTarget(rPrechosenId, methods[nIdx])
                            local line2 = ("Lần %d/3: %s"):format(nAtt, methods[nIdx])
                            if not showedLiveFail then
                                showedLiveFail = true
                                rStatus(line1 .. "\n" .. line2, red, true, failTitle)
                            else
                                rStatus(line1 .. "\n" .. line2, red, "live", failTitle)
                            end
                            task.wait(0.1)
                        end
                    end
                    if rRun ~= myRun or not alive then return end
                    rFails = rFails + 1
                end
            end
        end

        track(rTs.TeleportInitFailed:Connect(function(who, result, message)
            if who ~= rLp or not rRunning then return end
            if result == Enum.TeleportResult.IsTeleporting then
                rBusy = true
                pcall(function() rTs:TeleportCancel() end)
                rStatus("Đang kích hoạt dịch chuyển: chờ phiên dịch chuyển hiện tại hoàn tất...", Color3.fromRGB(92, 162, 248))
                return
            end
            rStarted = false
            rFastFail = true
            rLastError = rDescribeResult(result, message)
            if result == Enum.TeleportResult.Flooded then
                rFlooded = true
                rFloodCount = (rFloodCount or 0) + 1
                rDeniedCount = 0
            elseif result == Enum.TeleportResult.Unauthorized or tostring(message or ""):lower():find("teleport token", 1, true) or tostring(message or ""):lower():find("restricted", 1, true) or tostring(message or ""):lower():find("private", 1, true) or tostring(message or ""):lower():find("vip", 1, true) then
                if rTarget then
                    rBan(rTarget, rRestrictedBan)
                end
                rTarget = nil
                rPrechosenId = nil
                local methods = rGetMethods()
                local curMethod = rCurrentMethodName()
                rDeniedMethods[curMethod] = true
                rDeniedCount = (rDeniedCount or 0) + 1
                local nextIdx = nil
                for step = 1, #methods do
                    local idx = ((rMethodIdx - 1 + step) % #methods) + 1
                    if not rDeniedMethods[methods[idx]] then
                        nextIdx = idx
                        break
                    end
                end
                if not nextIdx then
                    rRunning = false
                    rRun = rRun + 1
                    LowGfx.rejoinActive = false
                    restoreBtn.Text = rModeLabel()
                    if rUpdateModeBtns then rUpdateModeBtns() end
                    restoreBtn.BackgroundColor3 = Color3.fromRGB(46, 78, 128)
                    rbStroke.Color = Color3.fromRGB(118, 178, 255)
                    rtStopBtn.Visible = false
                    pcall(function() rTs:TeleportCancel() end)
                    rStatus("Đã thử hết tất cả phương thức (" .. table.concat(methods, ", ") .. ") nhưng đều bị Unauthorized — đã dừng lại.", Color3.fromRGB(240, 96, 96), true, "Đã dừng (Error 773)")
                    pcall(function() rGs:ClearError() end)
                    return
                end
                rMethodIdx = nextIdx
                rAttemptInMethod = 0
                rStatus(("%s bị Unauthorized → chuyển sang %s..."):format(curMethod, methods[nextIdx]), Color3.fromRGB(245, 186, 62))
                pcall(function() rGs:ClearError() end)
                return
            elseif result == Enum.TeleportResult.GameFull then
                rDeniedCount = 0
                if rTarget then
                    rBan(rTarget, 90)
                end
            else
                rDeniedCount = 0
                if rTarget then
                    rBan(rTarget, rLongBan)
                end
            end
            rStatus("Dịch chuyển thất bại (Lần " .. rTurn .. ")!\nLý do: " .. rLastError, Color3.fromRGB(240, 96, 96))
            pcall(function() rGs:ClearError() end)
        end))

        if rLp then
            track(rLp.OnTeleport:Connect(function(state)
                rStarted = state ~= Enum.TeleportState.Failed
                if not rRunning then return end
                if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
                    rStatus("Đang kích hoạt dịch chuyển: Roblox đang kết nối vào server mới...", Color3.fromRGB(76, 198, 118))
                elseif state == Enum.TeleportState.Failed then
                    rFastFail = true
                    if rLastError == "" then
                        rLastError = "Roblox hủy dịch chuyển (TeleportState.Failed)"
                    end
                    rStatus("Dịch chuyển thất bại!\nLý do: " .. rLastError, Color3.fromRGB(240, 96, 96))
                end
            end))
        end

        local rLoadedAt = tick()
        local rSamples = {}
        task.spawn(function()
            while alive do
                if not rRecorded and rCurrentRegion and tick() - rLoadedAt >= 10 then
                    local ping = rGetPing()
                    if ping and ping > 0 then
                        table.insert(rSamples, ping)
                    end
                    if #rSamples >= 5 then
                        table.sort(rSamples)
                        local value, old = rSamples[3], rData.pings[rCurrentRegion]
                        rData.pings[rCurrentRegion] = old and math.floor((old + value) / 2) or value
                        rRecorded = true
                        rSave()
                    end
                end
                rRender()
                task.wait(1)
            end
        end)

        local function rShowReadyStatus(scanning)
            if restoreBtn and not rRunning then restoreBtn.Text = rModeLabel() end
            if rRunning or not alive then return end
            local found = rCandidates(false)
            if #found == 0 then
                rStatus(scanning and "Đang quét server..." or "Chưa quét được server • đang thử lại...", Color3.fromRGB(245, 186, 62), false)
                return false
            end
            local bestIds = rBestByPingAndPlayers(found)
            local bestTxt = ""
            if #bestIds > 0 then
                local bid = bestIds[1]
                local bs = rServers[bid]
                local bName = (bs and bs.region) or ("ID " .. tostring(bid):sub(1, 8))
                local bCnt = (bs and tonumber(bs.count)) or 0
                local maxP = tonumber(rPlayers.MaxPlayers) or 12
                local bPingStr = (bs and bs.region) and ("~%d ms"):format(rRegionPing(bs.region)) or ((bs and tonumber(bs.apiPing)) and ("API %d ms"):format(tonumber(bs.apiPing)) or "Chưa rõ ping")
                bestTxt = ("\nTốt nhất: %s • %s (%d/%d)"):format(bName, bPingStr, bCnt, maxP)
            end
            local tail = scanning and " (đang quét thêm...)" or ""
            rStatus(("Sẵn sàng • %d server hợp lệ%s%s"):format(#found, tail, bestTxt), Color3.fromRGB(76, 198, 118), false)
            return true
        end

        task.spawn(function()
            if not rRunning then
                rShowReadyStatus(true)
            end
            for attempt = 1, 8 do
                if not alive then return end
                if not rGetBrowser() then
                    pcall(function() rRs:WaitForChild("__ServerBrowser", 8) end)
                end
                if not alive then return end
                rScan(false)
                if not alive then return end
                local found = rCandidates(false)
                if #found > 0 then
                    rSaveCache()
                end
                if #found < 25 then
                    if not rRunning then rShowReadyStatus(true) end
                    rListWeb()
                    found = rCandidates(false)
                end
                local here = rServers[game.JobId]
                rCurrentRegion = rCurrentRegion or (here and here.region)
                if not rRunning then
                    rShowReadyStatus(false)
                end
                if #found >= 25 then break end
                if attempt < 8 then
                    task.wait(attempt <= 2 and 5 or 15)
                end
            end
        end)

        local function rForceRestoreGraphicsNow()
            local _savedUiScale = State.uiScaleMain
            LowGfx.boostToggleRequested = false
            LowGfx.boostToggleToken = (LowGfx.boostToggleToken or 0) + 1
            if LowGfx.applyBoostFFlags then pcall(LowGfx.applyBoostFFlags, false) end
            if State.hideMap and LowGfx.setHideMap then pcall(LowGfx.setHideMap, false, true) end
            if setNoSound then pcall(setNoSound, false) end
            if setStopFarAnim then pcall(setStopFarAnim, false) end
            if setGraySky then pcall(setGraySky, false) end
            if setNoFog then pcall(setNoFog, false) end
            if setFullBright then pcall(setFullBright, false) end
            if LowGfx.clearPlasticLocks then pcall(LowGfx.clearPlasticLocks) end
            if LowGfx.LiteActive and LowGfx.setLiteQueue then pcall(LowGfx.setLiteQueue, false, true) end
            pcall(stopLow, true)
            -- Force-restore all modified instances & environment even if Giảm ĐH was already OFF
            if restoreAllMods then pcall(restoreAllMods, true) end
            if LowGfx.restoreLiteSaved then pcall(LowGfx.restoreLiteSaved, true) end
            if LowGfx.clearAllStuds then pcall(LowGfx.clearAllStuds) end
            if LowGfx.restoreEnvModsNow then pcall(LowGfx.restoreEnvModsNow) end
            if LowGfx.restoreOrigEnv then pcall(LowGfx.restoreOrigEnv) end
            -- Huy moi yeu cau teleport ngam va quet tra lai 100% do trong suot map
            LowGfx.rejoinActive = false
            pcall(function() rTs:TeleportCancel() end)
            task.spawn(function()
                local stack = workspace:GetChildren()
                local top = #stack
                local t0 = os.clock()
                while top > 0 do
                    local inst = stack[top]
                    stack[top] = nil
                    top = top - 1
                    if inst and inst.Parent then
                        if inst:IsA("BasePart") then
                            pcall(function()
                                if inst.LocalTransparencyModifier ~= 0 then
                                    inst.LocalTransparencyModifier = 0
                                end
                            end)
                        end
                        local kids = inst:GetChildren()
                        for ci = 1, #kids do
                            top = top + 1
                            stack[top] = kids[ci]
                        end
                    end
                    if os.clock() - t0 >= 0.002 then
                        task.wait()
                        t0 = os.clock()
                    end
                end
            end)
            if applyEnabled then pcall(applyEnabled, false) end
            State.enabled = false
            State.lowGfx = false
            State.graySky = false
            State.fullBright = false
            State.noFog = false
            State.noSound = false
            State.stopFarAnim = false
            State.hideMap = false
            State.plasticSkills = false
            State.gfxLevel = "AUTO"
            if restoreRobloxGfxLevel then pcall(restoreRobloxGfxLevel) end
            pcall(function()
                local rs = settings().Rendering
                rs.MeshPartDetailLevel = Enum.MeshPartDetailLevel.DistanceBased
                rs.QualityLevel = Enum.QualityLevel.Automatic
                pcall(function() rs.GraphicsMode = Enum.GraphicsMode.Automatic end)
                pcall(function() rs.EnableFRM = true end)
            end)
            pcall(function()
                UserSettings():GetService("UserGameSettings").SavedQualityLevel = Enum.SavedQualitySetting.Automatic
            end)
            if tonumber(_savedUiScale) then State.uiScaleMain = _savedUiScale end
            if fit then pcall(fit) end
            if saveSettings then pcall(saveSettings) end
            if LowGfx.refreshUI then pcall(LowGfx.refreshUI) end
        end

        local function toggleRestoreRejoin()
            rRun = rRun + 1
            rRunning = not rRunning
            if rRunning then
                local myRun = rRun
                local mode = LowGfx.restoreMode or 1
                LowGfx.rejoinActive = (mode ~= 2)
                rTurn, rFails, rTokenFails, rLastError = 0, 0, 0, ""
                restoreBtn.Text = ("Dừng" .. (" (" .. (CONFIG.KEYS.Rejoin and CONFIG.KEYS.Rejoin.Name or "Home") .. ")"))
                restoreBtn.BackgroundColor3 = Color3.fromRGB(148, 102, 28)
                rbStroke.Color = Color3.fromRGB(245, 196, 72)
                rtStopBtn.Visible = true
                if setRender3D then pcall(setRender3D, true) end
                if LowGfx.setHidden then pcall(LowGfx.setHidden, false) end

                task.spawn(function()
                    if mode == 2 then
                        -- CHỨC NĂNG 2: Khôi phục riêng (ngay lập tức + chờ 2.0s đếm ngược từng 0.1s)
                        local darkGreen = Color3.fromRGB(22, 163, 74)
                        rCustomTitle = "Đang Khôi Phục."
                        rShowToast("Đang Khôi Phục.", "Đang khôi phục đồ họa gốc...", Color3.fromRGB(92, 162, 248), 5.0)
                        rStatus("Đang khôi phục đồ họa gốc...", Color3.fromRGB(92, 162, 248), "live", "Đang Khôi Phục.")
                        rForceRestoreGraphicsNow()
                        local tStart = tick()
                        local waitDur = 2.0
                        local dotStep = 0
                        while rRun == myRun and alive do
                            local left = waitDur - (tick() - tStart)
                            if left <= 0 then break end
                            dotStep = dotStep + 1
                            local dots = string.rep(".", ((math.floor(dotStep / 3)) % 3) + 1)
                            rCustomTitle = "Đang Khôi Phục" .. dots
                            rStatus(
                                ("<font color=\"#16a34a\">Khôi phục đồ họa gốc ✓</font>\nChờ map tải lại sạch... %.1fs"):format(left),
                                Color3.fromRGB(92, 162, 248),
                                "live",
                                "Đang Khôi Phục" .. dots
                            )
                            task.wait(0.1)
                        end
                        if rRun ~= myRun or not alive then return end
                        rCustomTitle = "Khôi Phục Hoàn Tất ✓"
                        rStatus(
                            "<font color=\"#16a34a\">Khôi phục đồ họa gốc ✓</font>\n<font color=\"#16a34a\">Map đã sẵn sàng ✓</font>",
                            darkGreen,
                            "live",
                            '<font color="#16a34a">Khôi Phục Hoàn Tất ✓</font>'
                        )
                        rRunning = false
                        LowGfx.rejoinActive = false
                        restoreBtn.Text = rModeLabel()
                        restoreBtn.BackgroundColor3 = Color3.fromRGB(46, 78, 128)
                        rbStroke.Color = darkGreen
                        rtStopBtn.Visible = false
                        task.spawn(function()
                            task.wait(2.2)
                            if rRun == myRun and not rRunning and alive then
                                rbStroke.Color = Color3.fromRGB(118, 178, 255)
                                rCustomTitle = nil
                                rShowReadyStatus()
                            end
                        end)
                        return
                    elseif mode == 3 then
                        -- CHỨC NĂNG 3: Đổi Server riêng (không reset map)
                        local darkGreen = Color3.fromRGB(22, 163, 74)
                        rCustomTitle = "Đang Dịch Chuyển."
                        rShowToast("Đang Dịch Chuyển.", "Đang kiếm server...", Color3.fromRGB(92, 162, 248), 8.0)
                        rStatus("Đang kiếm server...", Color3.fromRGB(92, 162, 248), "live", "Đang Dịch Chuyển.")
                        local dotStep = 0
                        local targetCand = nil
                        local searchStart = tick()
                        while rRun == myRun and alive do
                            local cands = rCandidates(false)
                            if #cands > 0 then
                                targetCand = cands[1]
                                break
                            end
                            dotStep = dotStep + 1
                            local dots = string.rep(".", ((math.floor(dotStep / 3)) % 3) + 1)
                            rCustomTitle = "Đang Dịch Chuyển" .. dots
                            rStatus("Đang kiếm server" .. dots, Color3.fromRGB(92, 162, 248), "live", "Đang Dịch Chuyển" .. dots)
                            if (tick() - searchStart) >= 0.8 then
                                pcall(rScan, false)
                                pcall(rListWeb)
                                searchStart = tick()
                            end
                            task.wait(0.25)
                        end
                        if rRun ~= myRun or not alive then return end
                        local srvId = targetCand and tostring(targetCand.id or "?") or "?"
                        local srvShort = (#srvId > 10) and (srvId:sub(1, 8) .. "…") or srvId
                        local srvPing = targetCand and tonumber(targetCand.ping) or 0
                        local srvPlr = targetCand and tonumber(targetCand.playing) or 0
                        local srvMax = targetCand and tonumber(targetCand.maxPlayers) or 0
                        local infoTxt = ("<font color=\"#16a34a\">Đang kiếm server ✓</font>\nĐích: Server %s | Ping: %d ms | Người chơi: %d/%d"):format(
                            srvShort, math.floor(srvPing + 0.5), srvPlr, srvMax
                        )
                        rCustomTitle = "Đang Dịch Chuyển ✓"
                        rStatus(infoTxt, darkGreen, "live", '<font color="#16a34a">Đang Dịch Chuyển ✓</font>')
                        rbStroke.Color = darkGreen
                        if State.autoLoad and not LowGfx.teleportQueued then pcall(queueAutoLoad, false) end
                        task.wait(0.4)
                        if rRun ~= myRun or not alive then return end
                        rLoop(myRun)
                        return
                    end

                    -- CHỨC NĂNG 1: Khôi phục & Đổi server (giữ nguyên + ép đồ họa map về gốc ngay cả khi đã tắt Giảm ĐH)
                    rCustomTitle = "Đang thiết lập."
                    rShowToast("Đang thiết lập.", "Settings RESET...", Color3.fromRGB(92, 162, 248), 8.0)
                    rStatus("Settings RESET...", Color3.fromRGB(92, 162, 248), "live", "Đang thiết lập.")
                    rForceRestoreGraphicsNow()
                    task.wait(0.25)
                    if rRun ~= myRun or not alive then return end

                    local restoreStart = tick()
                    local restoreDur = 3.5
                    local dotStep = 0
                    while rRun == myRun and alive do
                        local left = restoreDur - (tick() - restoreStart)
                        if left <= 0 then break end
                        dotStep = dotStep + 1
                        local dots = string.rep(".", ((math.floor(dotStep / 3)) % 3) + 1)
                        rStatus(("<font color=\"#16a34a\">Settings RESET ✓</font>\nNhập code đồ họa gốc Roblox... %.1fs"):format(left), Color3.fromRGB(92, 162, 248), "live", "Đang thiết lập" .. dots)
                        task.wait(0.1)
                    end
                    if rRun ~= myRun or not alive then return end

                    local prepStart = tick()
                    local prepDur = 2.0
                    while rRun == myRun and alive do
                        local left = prepDur - (tick() - prepStart)
                        if left <= 0 then break end
                        dotStep = dotStep + 1
                        local dots = string.rep(".", ((math.floor(dotStep / 3)) % 3) + 1)
                        rStatus(("<font color=\"#16a34a\">Settings RESET ✓</font>\n<font color=\"#16a34a\">Nhập code đồ họa gốc Roblox ✓</font>\nRejoin Server... %.1fs"):format(left), Color3.fromRGB(245, 186, 62), "live", "Đang thiết lập" .. dots)
                        task.wait(0.1)
                    end
                    if rRun ~= myRun or not alive then return end

                    if State.autoLoad and not LowGfx.teleportQueued then pcall(queueAutoLoad, false) end
                    rStatus("<font color=\"#16a34a\">Settings RESET ✓</font>\n<font color=\"#16a34a\">Nhập code đồ họa gốc Roblox ✓</font>\n<font color=\"#16a34a\">Rejoin Server ✓</font>\nĐang kích hoạt dịch chuyển...", Color3.fromRGB(22, 163, 74), "live", "Đang thiết lập...")
                    task.wait(0.5)
                    if rRun ~= myRun or not alive then return end
                    rLoop(myRun)
                end)
            else
                LowGfx.rejoinActive = false
                restoreBtn.Text = rModeLabel()
                restoreBtn.BackgroundColor3 = Color3.fromRGB(46, 78, 128)
                rbStroke.Color = Color3.fromRGB(118, 178, 255)
                rtStopBtn.Visible = false
                if setRender3D then pcall(setRender3D, true) end
                if LowGfx.setHidden then pcall(LowGfx.setHidden, false) end
                local stopRun = rRun
                rStatus("Đã dừng", Color3.fromRGB(120, 140, 170), true, rModeLabel())
                task.spawn(function()
                    task.wait(1.5)
                    if rRun == stopRun and not rRunning and alive then
                        rCustomTitle = nil
                        rShowReadyStatus()
                    end
                end)
            end
        end
        LowGfx.toggleRestoreRejoin = toggleRestoreRejoin
        LowGfx.restoreBtn = restoreBtn
        LowGfx.isRestoreRunning = function() return rRunning end

        rtStopBtn.Activated:Connect(function()
            if rRunning then
                toggleRestoreRejoin()
            end
        end)

        restoreBtn.Activated:Connect(function()
            toggleRestoreRejoin()
        end)

        -- Second notice block: Contact info
        local contactBox = Instance.new("Frame")
        contactBox.Name = "SupportContactBox"
        contactBox.BackgroundColor3 = Color3.fromRGB(20, 28, 40)
        contactBox.BorderSizePixel = 0
        contactBox.Size = UDim2.new(1, 0, 0, 0)
        contactBox.AutomaticSize = Enum.AutomaticSize.Y
        contactBox.LayoutOrder = 5
        local ctCorner = Instance.new("UICorner")
        ctCorner.CornerRadius = UDim.new(0, 6)
        ctCorner.Parent = contactBox
        local ctStroke = Instance.new("UIStroke")
        ctStroke.Color = Color3.fromRGB(82, 140, 206)
        ctStroke.Thickness = 1
        ctStroke.Transparency = 0.4
        ctStroke.Parent = contactBox
        local ctPad = Instance.new("UIPadding")
        ctPad.PaddingTop = UDim.new(0, 6)
        ctPad.PaddingBottom = UDim.new(0, 6)
        ctPad.PaddingLeft = UDim.new(0, 7)
        ctPad.PaddingRight = UDim.new(0, 7)
        ctPad.Parent = contactBox
        local ctLbl = Instance.new("TextLabel")
        ctLbl.BackgroundTransparency = 1
        ctLbl.Size = UDim2.new(1, 0, 0, 0)
        ctLbl.AutomaticSize = Enum.AutomaticSize.Y
        ctLbl.Font = info.Font
        ctLbl.TextSize = math.max(10, info.TextSize)
        ctLbl.TextColor3 = Color3.fromRGB(224, 232, 244)
        ctLbl.TextXAlignment = Enum.TextXAlignment.Left
        ctLbl.TextYAlignment = Enum.TextYAlignment.Top
        ctLbl.TextWrapped = true
        ctLbl.RichText = true
        ctLbl.Text = table.concat({
            col(LowGfx.YELLOW, "Mọi vấn đề về Fixlag vui lòng liên hệ dưới đây:"),
            col(LowGfx.BLUE, "Discord:") .. " ka2le5",
            col(LowGfx.BLUE, "FB:") .. " Nguyễn Phạm Hòa An",
            col(LowGfx.GREEN, "Zalo:") .. " 0852714346",
        }, "\n")
        ctLbl.Parent = contactBox
        contactBox.Parent = card

        card.Parent = info.Parent
        LowGfx.noticeCard = card
    end
    if not LowGfx.guideLbl and info and info.Parent then
        if not info.Parent:FindFirstChildOfClass("UIListLayout") then
            local lay = Instance.new("UIListLayout")
            lay.SortOrder = Enum.SortOrder.LayoutOrder
            lay.Padding = UDim.new(0, 6)
            lay.Parent = info.Parent
            info.LayoutOrder = 1
        end
        local gl = Instance.new("TextLabel")
        gl.Name = "GuideNotes"
        gl.BackgroundTransparency = 1
        gl.Size = UDim2.new(1, -8, 0, 0)
        gl.AutomaticSize = Enum.AutomaticSize.Y
        gl.Font = info.Font
        gl.TextSize = info.TextSize
        gl.TextColor3 = info.TextColor3
        gl.TextXAlignment = Enum.TextXAlignment.Left
        gl.TextYAlignment = Enum.TextYAlignment.Top
        gl.TextWrapped = true
        gl.RichText = true
        gl.LayoutOrder = 4
        gl.Text = table.concat({
            col(LowGfx.YELLOW, "GHI CHÚ CHẾ ĐỘ & HƯỚNG DẪN"),
            col(LowGfx.GREEN, "- Chỉnh sửa (PC):") .. " Lưu cấu hình riêng từng tài khoản (UserId), tự load khi đổi server, tối ưu hàng đợi Lite chống đơ/tụt FPS, dropdown Lite bám nút khi kéo UI, giữ nguyên Render 3D và mở khóa chuột.",
            col("#14b8a6", "• Lite lv 1:") .. " Giảm mỗi map giống Scenery (SmoothPlastic, gỡ texture, ẩn lá), giữ nguyên 100% chiêu thức.",
            col("#3b82f6", "• Lite X2:") .. " Dùng nguyên engine ALL Game (Universal) đã được chuyển vào đây — studs mượt toàn map, nhựa hóa chiêu và NPC ổn định.",
            col("#f97316", "• Lite X4:") .. " Gỡ texture, giữ sàn/cột đặc biệt/nước/nhân vật, ép toàn bộ chiêu về khối xám lì RGB(152,152,152) và khóa màu chống trả về gốc.",
            col("#a855f7", "• Lite X6:") .. " Chỉ giữ nhân vật của mình và người chơi khác; ẩn toàn bộ map và NPC để tối đa FPS.",
            col(LowGfx.BLUE, "• Scenery:") .. " Giảm đồ họa toàn map, xóa hiệu ứng chiêu thức, phù hợp cho FARM/TREO FARM.",
            col(LowGfx.YELLOW, "• Khôi phục & Đổi Server (3 chế độ):") .. " 1. Chung (tắt hệ thống + khôi phục gốc + đổi server) | 2. Khôi phục riêng (đếm 2s tải map sạch) | 3. Đổi Server riêng (hiện tên server/ping/người chơi).",
            col(LowGfx.BLUE, "• RAM WARNING:") .. " Có thể chỉnh sửa số, chọn cấp L1/L2/L3; vượt ngưỡng cảnh báo hiện cảnh báo nổi bật và dọn RAM tự động.",
        }, "\n") .. "\n\n" .. hotkeyNotes
        gl.Parent = info.Parent
        LowGfx.guideLbl = gl
    end

    local qStatusLine = ""
    if LowGfx.LiteActive then
        local rem = math.max(0, (LowGfx.LiteTail or 0) - (LowGfx.LiteHead or 1) + 1)
        qStatusLine = (rem > 0) and ("\nHàng đợi Lite: còn " .. tostring(rem) .. " mục") or "\nHàng đợi Lite: 100% sẵn sàng"
    elseif LowGfx.active and LowGfx.fastTail and LowGfx.fastHead and LowGfx.fastTail >= LowGfx.fastHead then
        local rem = math.max(0, LowGfx.fastTail - LowGfx.fastHead + 1)
        qStatusLine = "\nHàng đợi Low: còn " .. tostring(rem) .. " mục"
    end
    local nextInfoTxt = statsText .. "\n" .. scanLine .. qStatusLine
    if nextInfoTxt ~= LowGfx.lastInfoRendered then
        LowGfx.lastInfoRendered = nextInfoTxt
        info.Text = nextInfoTxt
    end

    local uc = LowGfx._uiCache
    if not uc then uc = setmetatable({}, { __mode = "k" }); LowGfx._uiCache = uc end
    local function setTxt(obj, txt)
        if obj and uc[obj] ~= txt then uc[obj] = txt; obj.Text = txt end
    end
    local ubg = LowGfx._uiBgCache
    if not ubg then ubg = setmetatable({}, { __mode = "k" }); LowGfx._uiBgCache = ubg end
    local function setBg(obj, bg)
        if obj and ubg[obj] ~= bg then ubg[obj] = bg; obj.BackgroundColor3 = bg end
    end
    setSwitch(LowGfx.btnToggle, State.enabled, "Hệ thống (" .. CONFIG.KEYS.Toggle.Name .. ")")
    if LowGfx.btnHideMap then LowGfx.btnHideMap.Visible = false end
    if LowGfx.btnRamNotify then setSwitch(LowGfx.btnRamNotify, State.ramNotify, "Thông báo RAM") end
    setTxt(LowGfx.btnHide, (State.uiHidden and "Hiện UI" or "Ẩn UI") .. " (" .. CONFIG.KEYS.HideUI.Name .. ")")
    setSwitch(LowGfx.btnRender, State.render3d, "Render 3D (" .. CONFIG.KEYS.Render3D.Name .. ")")
    setSwitch(LowGfx.btnLow, State.lowGfx, "Giảm ĐH")
    setSwitch(LowGfx.btnGraySky, State.graySky, "Trời xám")
    setSwitch(LowGfx.btnAutoLoad, State.autoLoad, "Tự động bật (Auto Load)")
    setTxt(LowGfx.btnSave, savedFlash and "Đã lưu ✓" or "Lưu cài đặt")
    setBg(LowGfx.btnSave, savedFlash and C.on or C.save)
    local gfxStr = (State.gfxLevel == "AUTO") and "Auto" or ("Mức " .. tostring(State.gfxLevel) .. "/10")
    setTxt(LowGfx.btnGfxLevel, "Mức ĐH: " .. gfxStr .. (LowGfx.gfxDropdown and LowGfx.gfxDropdown.Visible and " ▲" or " ▼"))
    setBg(LowGfx.btnGfxLevel, (State.gfxLevel == "AUTO") and C.btn or C.sel)
    for val, ob in pairs(LowGfx.gfxOptionBtns) do
        setBg(ob, (State.gfxLevel == val) and C.sel or C.btn)
    end
    local mInactive = Color3.fromRGB(26, 33, 49)
    if LowGfx.btnModeLite then
        local lvl = State.liteLevel or 1
        local liteArrow = (LowGfx.liteDropdown and LowGfx.liteDropdown.Visible) and " ▲" or " ▼"
        local liteActive = (State.mode == "Lite" or State.mode == "Universal")
        local showLvl = (State.mode == "Universal") and 2 or lvl
        local liteLabel = ((showLvl == 2 and "Lite X2") or (showLvl == 3 and "Lite X4") or (showLvl == 4 and "Lite X6") or "Lite") .. liteArrow
        local liteColor = (showLvl == 2 and Color3.fromRGB(59, 130, 246)) or (showLvl == 3 and Color3.fromRGB(249, 115, 22)) or (showLvl == 4 and Color3.fromRGB(168, 85, 247)) or Color3.fromRGB(20, 184, 166)
        setTxt(LowGfx.btnModeLite, liteLabel)
        setBg(LowGfx.btnModeLite, liteActive and liteColor or mInactive)
        if LowGfx.liteOptionBtns then
            for k, entry in pairs(LowGfx.liteOptionBtns) do
                setBg(entry.btn, (State.mode == "Lite" and lvl == k) and entry.col or C.btn)
            end
        end
    end
    setTxt(LowGfx.btnModeScenery, "Scenery")
    setTxt(LowGfx.btnModeUniversal, "ALL Game")
    setBg(LowGfx.btnModeScenery, (State.mode == "Scenery") and Color3.fromRGB(40, 158, 102) or mInactive)
    setBg(LowGfx.btnModeUniversal, (State.mode == "Universal") and Color3.fromRGB(118, 86, 224) or mInactive)
    setTxt(LowGfx.btnScanMode, ModeScan.scanning and ("Đang quét (%ds)"):format(math.max(0, math.ceil(ModeScan.duration - ModeScan.elapsed))) or "Quét chế độ (15s)")
    setBg(LowGfx.btnScanMode, ModeScan.scanning and C.reset or C.btn)
    local showPlastic = false
    if LowGfx.btnPlasticize then
        LowGfx.btnPlasticize.Visible = showPlastic
        if showPlastic then
            LowGfx.btnPlasticize.Position = UDim2.fromOffset(0, 278)
            LowGfx.btnPlasticize.Size = UDim2.fromOffset(288, 36)
            setSwitch(LowGfx.btnPlasticize, State.plasticSkills, "Thay đổi MAP + SKILL")
        end
    end
    if LowGfx.btnScanMode then
        LowGfx.btnScanMode.Position = showPlastic and UDim2.fromOffset(0, 318) or UDim2.fromOffset(0, 278)
        LowGfx.btnScanMode.Size = UDim2.fromOffset(288, 36)
    end
    if LowGfx._lastShowPlastic ~= showPlastic and left then
        LowGfx._lastShowPlastic = showPlastic
        if not LowGfx._leftBaseY then
            local base = {}
            for _, ch in ipairs(left:GetChildren()) do
                if ch:IsA("GuiObject") and ch ~= LowGfx.btnPlasticize and ch ~= LowGfx.btnScanMode then
                    local by = ch.Position.Y.Offset
                    if by >= 290 then base[ch] = by end
                end
            end
            LowGfx._leftBaseY = base
        end
        local yOff = showPlastic and 0 or -40
        for ch, by in pairs(LowGfx._leftBaseY) do
            if ch and ch.Parent then
                ch.Position = UDim2.fromOffset(ch.Position.X.Offset, by + yOff)
            end
        end
    end
    if LowGfx.btnFullBright then
        setSwitch(LowGfx.btnFullBright, State.fullBright, "Full Bright")
    end
    if LowGfx.btnNoFog then
        setSwitch(LowGfx.btnNoFog, State.noFog, "Xóa sương")
    end
    if LowGfx.btnNoSound then
        setSwitch(LowGfx.btnNoSound, State.noSound, "Tắt âm FX")
    end
    if LowGfx.btnStopFarAnim then
        setSwitch(LowGfx.btnStopFarAnim, State.stopFarAnim, "Dừng Anim xa")
    end
    if LowGfx.btnResetMain then
        setTxt(LowGfx.btnResetMain, "RESET cài đặt đã thay đổi (" .. CONFIG.KEYS.Reset.Name .. ")")
    end
    for kid, btn in pairs(Keybind.buttons) do
        if Keybind.listening == kid then
            setTxt(btn, "Nhấn phím... (Esc hủy)")
            setBg(btn, C.reset)
        else
            setTxt(btn, CONFIG.KEYS[kid].Name)
            setBg(btn, C.btn)
        end
    end
    if LowGfx.btnRenderDropArrow then
        local dropOpen = LowGfx.renderThemeDrop and LowGfx.renderThemeDrop.Visible
        setTxt(LowGfx.btnRenderDropArrow, dropOpen and "▲" or "▼")
        setBg(LowGfx.btnRenderDropArrow, State.render3dTheme == "WHITE" and C.sel or C.btn)
        if LowGfx.optThemeBlack then setBg(LowGfx.optThemeBlack, State.render3dTheme == "BLACK" and C.sel or C.btn) end
        if LowGfx.optThemeWhite then setBg(LowGfx.optThemeWhite, State.render3dTheme == "WHITE" and C.sel or C.btn) end
    end
    if LowGfx.btnMouseUnlock then
        local muKey = CONFIG.KEYS.UnlockMouse and CONFIG.KEYS.UnlockMouse.Name or "F4"
        local muLbl = "Mở khóa Chuột (" .. muKey .. ")" .. (State.unlockMouse and State.uiHidden and " • Chờ UI" or "")
        setSwitch(LowGfx.btnMouseUnlock, State.unlockMouse, muLbl)
    end
    if LowGfx.restoreBtn then
        local rjKey = CONFIG.KEYS.Rejoin and CONFIG.KEYS.Rejoin.Name or "Home"
        local rjOn = LowGfx.isRestoreRunning and LowGfx.isRestoreRunning() or false
        local rm = LowGfx.restoreMode or 1
        local idleLbl = (rm == 2 and "Khôi phục Map") or (rm == 3 and "Đổi Server") or "Khôi phục & Đổi server"
        setTxt(LowGfx.restoreBtn, (rjOn and "Dừng" or idleLbl) .. " (" .. rjKey .. ")")
    end
    if Overlay3D and Overlay3D.gui and Overlay3D.gui.Enabled then
        local nowT = os.clock()
        if nowT - (Overlay3D.lastUpdate or 0) >= 0.5 then
            Overlay3D.lastUpdate = nowT
            pcall(updateOverlay3DData)
        end
    end
    if LowGfx.btnBoostToggleAll then
        local allOn = State.enabled and State.lowGfx and State.graySky and State.plasticSkills and State.fullBright and State.noFog
        setTxt(LowGfx.btnBoostToggleAll, allOn and "Tắt hết: Fix Lag + FFlag (BẬT)" or "Bật hết: Fix Lag + FFlag (TẮT)")
        if LowGfx.boostDescLbl then
            local baseDesc = "Gồm: Hệ thống, FFlag ĐH (fallback Lua), Trời xám, Full Bright, Xóa sương, Giảm ĐH & MAP/SKILL (trừ 3D)."
            local st = (LowGfx.fflagStatusText and LowGfx.fflagStatusText ~= "") and (LowGfx.fflagStatusText .. " • " .. baseDesc) or baseDesc
            setTxt(LowGfx.boostDescLbl, st)
        end
        setBg(LowGfx.btnBoostToggleAll, allOn and C.off or C.on)
    end
    for mode, b in pairs(LowGfx.fpsButtons) do
        setBg(b, (State.fpsMode == mode) and C.sel or C.btn)
    end
    for k, b in pairs(LowGfx.levelButtons) do
        setBg(b, (State.level == k) and C.sel or C.btn)
    end
    if not LowGfx.fpsBox:IsFocused() then setTxt(LowGfx.fpsBox, tostring(State.customFps)) end
    for k, b in pairs(LowGfx.levelBoxes) do
        if not b:IsFocused() then setTxt(b, tostring(State.levels[k])) end
    end
    if LowGfx.mainSizeLbl then setTxt(LowGfx.mainSizeLbl, ("%d%%"):format(math.floor((State.uiScaleMain or 1.2) * 100 + 0.5))) end
end

LowGfx.loadSavedSettings()
ENV._BF_Monitor_Job = tostring(game.JobId)
LowGfx.teleportQueued = false
LowGfx.settleUntil = os.clock() + 4
pcall(LowGfx.refreshUI)
task.spawn(function()
    task.wait()
    if not alive then return end
    if State.fullBright then setFullBright(true) end
    if State.noFog then setNoFog(true) end
    if State.noSound then setNoSound(true) end
    if State.stopFarAnim then setStopFarAnim(true) end
    if State.unlockMouse then setMouseUnlock(true) end
    syncOverlay3D()
    if State.autoLoad and not LowGfx.teleportQueued then pcall(queueAutoLoad, false) end
    if State.gfxLevel ~= "AUTO" then task.delay(0.25, function() if alive and State.gfxLevel ~= "AUTO" then pcall(applyRobloxGfxLevel, State.gfxLevel) end end) end
    task.delay(2.5, function() if alive then pcall(LowGfx.loadDeepScanCache) end end)
    setRender3D(State.render3d)
    setGraySky(State.graySky)
    applyEnabled(State.enabled)
    pcall(LowGfx.refreshUI)
end)

LowGfx.lastLoopBeat = os.clock()
LowGfx.loopToken = 0
function LowGfx.startMainLoop()
    LowGfx.loopToken = LowGfx.loopToken + 1
    local myToken = LowGfx.loopToken
    task.spawn(function()
        local lastCap, lastEnforce, lastPrune, lastRamT = 0, tick(), tick(), 0
        local function loopStep()
            local nowT = tick()
            local threshold = State.levels[State.level]
            local ramInt = Clean.active and 2.0 or 4.0
            local ram, extRam = LowGfx.lastRam or 0, LowGfx.lastExtRam
            if lastRamT == 0 or (nowT - lastRamT) >= ramInt then
                lastRamT = nowT
                ram, extRam = currentRam()
                LowGfx.lastRam = ram
                LowGfx.lastExtRam = extRam
            end

            if State.fpsMode ~= "DEFAULT" then
                local capInt = (type(getfpscap) == "function") and 1.5 or 4.0
                if nowT - lastCap >= capInt then
                    local tgt = targetFps()
                    if tgt and tgt > 0 then
                        if type(getfpscap) == "function" then
                            local okC, curC = pcall(getfpscap)
                            local numC = tonumber(curC)
                            if (not okC) or numC == nil or numC <= 0 or math.abs(numC - tgt) >= 1 then
                                applyFps(true, true)
                            end
                        else
                            applyFps(true, true)
                        end
                    end
                    lastCap = nowT
                end
            end

            if State.enabled and State.lowGfx and LowGfx.active and nowT - lastEnforce >= math.max(CONFIG.LOW.ENFORCE_SECONDS or 30, 60) then
                lastEnforce = nowT
                pcall(applyLowEnv)
            end

            if nowT - lastPrune >= 20 then
                lastPrune = nowT
                pcall(pruneMods)
            end

            updateClean(ram)

            if State.enabled and ram >= threshold then
                State.overSince = State.overSince or nowT
                if not Clean.autoHudBase then
                    Clean.autoHudBase = ram
                    Clean.autoHudFreed = 0
                else
                    Clean.autoHudFreed = math.max(Clean.autoHudFreed, Clean.autoHudBase - ram)
                end
                if LowGfx.active and not Clean.active and nowT >= Clean.nextAllowed then
                    pcall(startClean, ram)
                end
            else
                State.overSince = nil
                Clean.autoHudBase = nil
                Clean.autoHudFreed = 0
            end

            if LowGfx.ramAlertHud then
                local nowRamT = os.clock()
                local thRam = threshold or (State.levels[State.level] or 0)
                if State.enabled and State.ramNotify and thRam > 0 and ram >= thRam then
                    if LowGfx.lastRamToast == 0 or (nowRamT - LowGfx.lastRamToast) >= 15 then
                        LowGfx.lastRamToast = nowRamT
                        LowGfx.ramToastHideAt = nowRamT + 4.5
                        if LowGfx.ramAlertLbl then
                            LowGfx.ramAlertLbl.Text = ("⚠ CẢNH BÁO RAM (%s)\n%.0f / %d MB — Đã vượt ngưỡng\nĐANG TỰ ĐỘNG DỌN RAM..."):format(State.level, ram, thRam)
                        end
                        LowGfx.ramAlertHud.Visible = true
                    end
                elseif ram < thRam then
                    LowGfx.lastRamToast = 0
                end
                if LowGfx.ramAlertHud.Visible and (not State.enabled or not State.ramNotify or nowRamT >= (LowGfx.ramToastHideAt or 0)) then
                    LowGfx.ramAlertHud.Visible = false
                end
            end

            if not State.uiHidden then
                pcall(LowGfx.refreshUI, ram, threshold, extRam)
            end
        end
        while alive and myToken == LowGfx.loopToken do
            LowGfx.lastLoopBeat = os.clock()
            pcall(loopStep)
            LowGfx.lastLoopBeat = os.clock()
            task.wait((Clean.active or ModeScan.scanning) and 1.0 or 1.5)
        end
    end)
end
LowGfx.startMainLoop()
