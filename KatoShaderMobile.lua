---@diagnostic disable: undefined-global, undefined-field, deprecated
local ENV = (getgenv and getgenv()) or shared
if ENV.Kato_Shader and type(ENV.Kato_Shader.Destroy) == "function" then
    pcall(ENV.Kato_Shader.Destroy)
end
ENV.Kato_Shader = nil

local CONFIG = {
    SKILL_RADIUS = 85,
    LIGHT_CAP = 0.65,
    LAMP_CAP = 2.6,
    STARS = { Combat = 2000, [1] = 2500, [2] = 3800, [3] = 5000 },
    SUNSET = {
        Combat = { hold = 60,  fade = 20, rays = 0.04, glare = 0.04, tint = 0.12, atm = 0.20 },
        [1]    = { hold = 90,  fade = 20, rays = 0.09, glare = 0.08, tint = 0.20, atm = 0.35 },
        [2]    = { hold = 150, fade = 20, rays = 0.13, glare = 0.12, tint = 0.30, atm = 0.50 },
        [3]    = { hold = 210, fade = 20, rays = 0.17, glare = 0.15, tint = 0.40, atm = 0.65 },
    },
}

local PRESETS = {
    Combat = {
        bright = 1.95, exposure = 0.02, sat = 0.26, contrast = 0.12,
        bloom = 0.18, bloomSize = 20, bloomThr = 1.35, rays = 0.03, raysSpread = 0.70,
        tint = Color3.fromRGB(255, 250, 243), warm = Color3.fromRGB(255, 236, 206), warmMix = 0.14,
        sunGold = Color3.fromRGB(255, 218, 140), sunMix = 0.12, glare = 0.02,
        ambient = Color3.fromRGB(128, 134, 150), ambMix = 0.20,
        atmDensity = 0.18, atmOffset = 0.14, atmHaze = 0.85, shadowSoft = 0.22,
        envDiff = 0.78, envSpec = 0.62, dof = false, autoFog = false,
    },
    [1] = {
        bright = 2.05, exposure = 0.00, sat = 0.14, contrast = 0.08,
        bloom = 0.16, bloomSize = 22, bloomThr = 1.34, rays = 0.04, raysSpread = 0.72,
        tint = Color3.fromRGB(255, 248, 236), warm = Color3.fromRGB(255, 230, 184), warmMix = 0.16,
        sunGold = Color3.fromRGB(255, 214, 128), sunMix = 0.14, glare = 0.03,
        ambient = Color3.fromRGB(118, 120, 130), ambMix = 0.18,
        atmDensity = 0.28, atmOffset = 0.20, atmHaze = 1.35, shadowSoft = 0.32,
        envDiff = 0.60, envSpec = 0.50, dof = false, autoFog = true,
    },
    [2] = {
        bright = 2.08, exposure = 0.00, sat = 0.18, contrast = 0.10,
        bloom = 0.16, bloomSize = 24, bloomThr = 1.36, rays = 0.05, raysSpread = 0.76,
        tint = Color3.fromRGB(255, 248, 234), warm = Color3.fromRGB(255, 226, 174), warmMix = 0.18,
        sunGold = Color3.fromRGB(255, 210, 116), sunMix = 0.16, glare = 0.035,
        ambient = Color3.fromRGB(122, 126, 140), ambMix = 0.18,
        atmDensity = 0.30, atmOffset = 0.22, atmHaze = 1.48, shadowSoft = 0.24,
        envDiff = 0.70, envSpec = 0.60, dof = true, autoFog = true,
    },
    [3] = {
        bright = 2.25, exposure = 0.03, sat = 0.22, contrast = 0.13,
        bloom = 0.19, bloomSize = 24, bloomThr = 1.32, rays = 0.07, raysSpread = 0.80,
        tint = Color3.fromRGB(255, 247, 230), warm = Color3.fromRGB(255, 222, 164), warmMix = 0.20,
        sunGold = Color3.fromRGB(255, 205, 108), sunMix = 0.18, glare = 0.045,
        ambient = Color3.fromRGB(128, 132, 146), ambMix = 0.20,
        atmDensity = 0.33, atmOffset = 0.25, atmHaze = 1.65, shadowSoft = 0.18,
        envDiff = 0.80, envSpec = 0.68, dof = true, autoFog = true,
    },
}

local SCENERY_NAMES = {
    "Cấp 1 • 4K Dịu mắt",
    "Cấp 2 • 4K Cân bằng",
    "Cấp 3 • 4K Tối đa",
}

local Players            = game:GetService("Players")
local Lighting           = game:GetService("Lighting")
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

local function makeModeSettings(modeName)
    if modeName == "Combat" then
        return {
            bright = 0,
            contrast = 0.04,
            vibrance = 0.06,
            skillLight = 1.0,
            skillDetail = 1.1,
            skillRadius = CONFIG.SKILL_RADIUS,
            lightCap = CONFIG.LIGHT_CAP,
            lampCap = CONFIG.LAMP_CAP,
            shadowSoft = PRESETS.Combat.shadowSoft,
            atmDensity = PRESETS.Combat.atmDensity,
            lock = false,
            features = {
                bloom = true,
                rays = true,
                color = true,
                atmo = true,
                shadows = true,
                tame = true,
                skillLightOn = true,
                skillDetailOn = true,
            },
        }
    end
    return {
        bright = 0,
        contrast = 0,
        vibrance = 0,
        scenery = 1,
        shadowSoft = PRESETS[1].shadowSoft,
        atmDensity = PRESETS[1].atmDensity,
        envReflect = 0.55,
        dofFar = 0.08,
        features = {
            bloom = true,
            rays = true,
            color = true,
            atmo = true,
            shadows = true,
            reflect = true,
            aa = true,
        },
    }
end

local State = {
    enabled = false,
    mode = "Combat",
    hidden = false,
    future = false,
    lockVals = nil,
    Combat = makeModeSettings("Combat"),
    Scenery = makeModeSettings("Scenery"),
    fps = 0,
    ram = 0,
    skills = 0,
    exitReason = nil,
    gameName = tostring(game.Name),
    simStatus = "Ổn định",
}

task.spawn(function()
    local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
    if ok and type(info) == "table" and info.Name then State.gameName = info.Name end
end)

local LIGHT_PROPS = {
    "Brightness", "Ambient", "OutdoorAmbient", "ColorShift_Top", "ColorShift_Bottom",
    "ExposureCompensation", "GlobalShadows", "ShadowSoftness",
    "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
    "FogStart", "FogEnd", "FogColor",
}
local SKY_PROPS = { "StarCount", "CelestialBodiesShown" }
local ATM_PROPS = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }
local TERRAIN_PROPS = { "WaterWaveSize", "WaterWaveSpeed", "WaterReflectance", "WaterTransparency", "Decoration" }

local Orig = setmetatable({}, { __mode = "k" })
local Count = { changed = 0, up = 0, down = 0 }
local Fx = { muted = {}, atmOwn = false, terrainBacked = false }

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

local function backup(obj, names)
    if not obj or Orig[obj] then return end
    local t = {}
    for _, n in ipairs(names) do
        local ok, v = pcall(function() return obj[n] end)
        if ok then t[n] = v end
    end
    Orig[obj] = t
end

local function restoreObj(obj)
    if not obj then return end
    local t = Orig[obj]
    if not t then return end
    for n, v in pairs(t) do
        pcall(function() obj[n] = v end)
    end
end

local function put(obj, name, value)
    if not obj then return end
    local o = Orig[obj]
    local old = o and o[name]
    pcall(function() obj[name] = value end)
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
        a.Color = Color3.fromRGB(204, 218, 238)
        a.Decay = Color3.fromRGB(112, 118, 134)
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
    ensureAtmosphere()
end

local function destroyFx()
    for _, k in ipairs({ "bloom", "cc", "rays", "dof" }) do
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
    Fx.sunsetColor = false
end

local function muteBlur()
    for _, e in ipairs(Lighting:GetChildren()) do
        if (e:IsA("BlurEffect") or e:IsA("DepthOfFieldEffect")) and e.Name ~= "KATO_AA_DOF" then
            if not Orig[e] then
                backup(e, { "Enabled" })
                Fx.muted[#Fx.muted + 1] = e
            end
            put(e, "Enabled", false)
        end
    end
end

local function getTechSetter()
    if type(sethiddenproperty) == "function" then
        return function(v) return pcall(sethiddenproperty, Lighting, "Technology", v) end
    end
    if type(setfflag) == "function" then
        return function(v)
            if v == Enum.Technology.Future then
                return pcall(setfflag, "DebugForceFutureIsBrightPhase3", "True")
            end
            return false
        end
    end
    return nil
end

local setTechFn = getTechSetter()
local canTech = setTechFn ~= nil

local function restoreTech()
    if Fx.techOn and Fx.techOrig ~= nil and type(sethiddenproperty) == "function" then
        pcall(sethiddenproperty, Lighting, "Technology", Fx.techOrig)
    end
    Fx.techOn = false
    Fx.techOrig = nil
end

local function applyTech()
    if not canTech then return end
    if State.future and State.enabled then
        if Fx.techOrig == nil and type(gethiddenproperty) == "function" then
            local ok, v = pcall(gethiddenproperty, Lighting, "Technology")
            if ok then Fx.techOrig = v end
        end
        if not Fx.techOn then
            local ok = setTechFn(Enum.Technology.Future)
            if ok then Fx.techOn = true end
        end
    else
        restoreTech()
    end
end

local function activeCfg()
    return State.mode == "Combat" and State.Combat or State.Scenery
end

local function currentPreset()
    if State.mode == "Combat" then return PRESETS.Combat end
    return PRESETS[State.Scenery.scenery]
end

local function getCameraMetrics()
    local cam = workspace.CurrentCamera
    if not cam then return 0, 20, 25 end
    local camPos = cam.CFrame.Position
    local char = LocalPlayer.Character
    local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
    local dist = root and (camPos - root.Position).Magnitude or 20
    local nearFactor = 1 - math.clamp((dist - 3.0) / 8.0, 0, 1)
    return nearFactor, dist, camPos.Y
end

local function computeTimeProfile()
    local clock = Lighting.ClockTime % 24
    local dayFactor = math.clamp(math.sin(math.clamp((clock - 5.5) / 13, 0, 1) * math.pi), 0, 1)
    local duskFactor = math.clamp(1 - math.abs(clock - 18.2) / 2.2, 0, 1) + math.clamp(1 - math.abs(clock - 5.8) / 2.0, 0, 1)
    duskFactor = math.clamp(duskFactor, 0, 1)
    local nightFactor = math.clamp(1 - dayFactor - duskFactor * 0.45, 0, 1)
    return dayFactor, duskFactor, nightFactor
end

local SUNSET_TINT = Color3.fromRGB(255, 178, 118)
local SUNSET_SHIFT = Color3.fromRGB(255, 170, 96)
local SUNSET_FOG = Color3.fromRGB(240, 150, 100)
local SUNSET_DECAY = Color3.fromRGB(156, 92, 78)
local SUNSET_AMB = Color3.fromRGB(176, 128, 104)
local Sunset = { armed = true, active = false, startedAt = 0 }

local function sunsetProfile()
    if State.mode == "Combat" then return CONFIG.SUNSET.Combat end
    return CONFIG.SUNSET[State.Scenery.scenery]
end

local function sunsetState()
    local now = tick()
    local clock = Lighting.ClockTime % 24
    local dusk = math.clamp(1 - math.abs(clock - 18.2) / 2.2, 0, 1)
    if dusk > 0.2 and Sunset.armed then
        Sunset.armed = false
        Sunset.active = true
        Sunset.startedAt = now
    elseif dusk < 0.05 then
        Sunset.armed = true
    end
    if not Sunset.active then return 0, 0 end
    local sp = sunsetProfile()
    local elapsed = now - Sunset.startedAt
    local total = sp.hold + sp.fade
    if elapsed >= total then
        Sunset.active = false
        return 0, 0
    end
    local s = math.clamp(elapsed / 6, 0, 1)
    if elapsed > sp.hold then s = s * (1 - (elapsed - sp.hold) / sp.fade) end
    return s, total - elapsed
end

local function computeAutoFog(p, baseDensity, camY, camDist)
    local dayFactor, duskFactor, nightFactor = computeTimeProfile()
    local altFactor = 1 - math.clamp((camY - 15) / 180, 0, 0.35)
    local farCap = camDist > 80 and 0.34 or 0.44
    local density = math.clamp((baseDensity + nightFactor * 0.04 + duskFactor * 0.03) * altFactor, 0.02, 0.85)
    local haze = math.clamp((p.atmHaze + nightFactor * 0.30 + duskFactor * 0.25) * altFactor, 0.2, 4.0)
    local fogColor = Color3.fromRGB(54, 68, 102)
        :Lerp(Color3.fromRGB(228, 224, 210), dayFactor)
        :Lerp(p.sunGold or Color3.fromRGB(255, 214, 130), dayFactor * (p.sunMix or 0.2))
        :Lerp(Color3.fromRGB(238, 152, 108), duskFactor * 0.55)
        :Lerp(Color3.fromRGB(48, 62, 96), nightFactor * 0.55)
    fogColor = floorColor(fogColor, Color3.fromRGB(96, 106, 130))
    local decayColor = Color3.fromRGB(36, 46, 74)
        :Lerp(Color3.fromRGB(142, 134, 118), dayFactor)
        :Lerp(Color3.fromRGB(110, 76, 84), duskFactor * 0.45)
        :Lerp(Color3.fromRGB(32, 42, 68), nightFactor * 0.6)
    decayColor = floorColor(decayColor, Color3.fromRGB(104, 110, 128))
    density = math.min(density, farCap)
    haze = math.min(haze, 1.75)
    return density, haze, fogColor, decayColor
end

local Tamed = setmetatable({}, { __mode = "k" })

local function restoreTamed()
    Fx.lastSweep = 0
    for inst, props in pairs(Tamed) do
        for n, v in pairs(props) do
            pcall(function() inst[n] = v end)
        end
        Tamed[inst] = nil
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

local function applySkillEnhancements(inst)
    local c = State.Combat
    local f = c.features
    if Tamed[inst] then return end
    local props = {}

    if inst:IsA("ParticleEmitter") or inst:IsA("Beam") or inst:IsA("Trail") then
        local le = inst.LightEmission
        props.LightEmission = le
        local isAdditiveBlackBg = le >= 0.35
        local targetLe = le
        if f.skillLightOn then
            if isAdditiveBlackBg then
                targetLe = math.clamp(le * (0.90 + c.skillLight * 0.10), 0.35, 1.0)
            else
                targetLe = math.clamp(le * (0.90 + c.skillLight * 0.10), 0, 0.96)
            end
        end
        if f.tame and not isAdditiveBlackBg and targetLe > c.lightCap then
            targetLe = c.lightCap
        end
        pcall(function() inst.LightEmission = targetLe end)
        if f.tame and isAdditiveBlackBg and le > c.lightCap then
            softenTransparency(inst, props, math.clamp((le - c.lightCap) / math.max(0.05, 1 - c.lightCap) * 0.22, 0, 0.28))
        end

        if f.skillDetailOn then
            local detMult = math.clamp(c.skillDetail, 0.25, 3.0)
            local sizeMult = math.clamp(0.88 + detMult * 0.12, 0.5, 1.3)
            if inst:IsA("ParticleEmitter") then
                local okS, seq = pcall(function() return inst.Size end)
                if okS and typeof(seq) == "NumberSequence" then
                    props.Size = seq
                    local kps = {}
                    for idx, kp in ipairs(seq.Keypoints) do
                        local val = math.max(0, kp.Value * sizeMult)
                        local env = math.clamp(kp.Envelope * (0.88 + detMult * 0.10), 0, val)
                        kps[idx] = NumberSequenceKeypoint.new(kp.Time, val, env)
                    end
                    pcall(function() inst.Size = NumberSequence.new(kps) end)
                end
                local okR, rate = pcall(function() return inst.Rate end)
                if okR and typeof(rate) == "number" and rate > 0 then
                    props.Rate = rate
                    pcall(function() inst.Rate = math.clamp(rate * (0.88 + detMult * 0.12), 1, 240) end)
                end
            elseif inst:IsA("Beam") then
                local okW0, w0 = pcall(function() return inst.Width0 end)
                local okW1, w1 = pcall(function() return inst.Width1 end)
                if okW0 and typeof(w0) == "number" then
                    props.Width0 = w0
                    pcall(function() inst.Width0 = math.max(0, w0 * sizeMult) end)
                end
                if okW1 and typeof(w1) == "number" then
                    props.Width1 = w1
                    pcall(function() inst.Width1 = math.max(0, w1 * sizeMult) end)
                end
            elseif inst:IsA("Trail") then
                local okT, tr = pcall(function() return inst.Lifetime end)
                if okT and typeof(tr) == "number" then
                    props.Lifetime = tr
                    pcall(function() inst.Lifetime = math.clamp(tr * (0.90 + detMult * 0.09), 0.05, 4.5) end)
                end
            end
        end
    else
        local br = inst.Brightness
        props.Brightness = br
        local targetBr = br
        if f.skillLightOn then
            targetBr = math.clamp(targetBr * (0.90 + c.skillLight * 0.10), 0, 18)
        end
        if f.tame and targetBr > c.lampCap then
            targetBr = c.lampCap
        end
        pcall(function() inst.Brightness = targetBr end)

        if f.skillDetailOn then
            local okRg, rg = pcall(function() return inst.Range end)
            if okRg and typeof(rg) == "number" then
                props.Range = rg
                pcall(function() inst.Range = math.max(0, rg * math.clamp(0.90 + c.skillDetail * 0.09, 0.5, 2.2)) end)
            end
        end
    end

    Tamed[inst] = props
end

local function sweepNearbyCombatEffects()
    if not (alive and State.enabled and State.mode == "Combat") then return end
    if Fx.sweeping then return end
    local nowT = tick()
    if nowT - (Fx.lastSweep or 0) < 5 then return end
    Fx.lastSweep = nowT
    Fx.sweeping = true
    task.spawn(function()
        pcall(function()
            local char = LocalPlayer.Character
            local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head"))
            if not root then return end
            local rad = State.Combat.skillRadius
            local list = workspace:GetDescendants()
            for i, inst in ipairs(list) do
                if not (alive and State.enabled and State.mode == "Combat") then break end
                pcall(function()
                    if SKILL_CLASSES[inst.ClassName] and not Tamed[inst] then
                        local pos = effectPosition(inst)
                        if pos and (pos - root.Position).Magnitude <= rad then
                            State.skills = State.skills + 1
                            applySkillEnhancements(inst)
                        end
                    end
                end)
                if i % 1500 == 0 then task.wait() end
            end
        end)
        Fx.sweeping = false
    end)
end

local function applyAll()
    if not State.enabled or not alive then return end
    Count.changed, Count.up, Count.down = 0, 0, 0

    local cfg = activeCfg()
    local p = currentPreset()
    local f = cfg.features
    local combat = State.mode == "Combat"
    local dayFactor, duskFactor, nightFactor = computeTimeProfile()
    local nearFactor, camDist, camY = getCameraMetrics()
    local ss = sunsetState()
    local sp = sunsetProfile()

    local b = p.bright + cfg.bright
    local e = p.exposure + cfg.bright * 0.5
    local contrastVal = p.contrast + cfg.contrast
    local satVal = p.sat + cfg.vibrance
    local bloomInt = p.bloom
    local bloomThrVal = p.bloomThr
    local raysInt = p.rays
    local ambMixVal = p.ambMix
    local warmMixVal = p.warmMix

    if combat then
        b = b - nightFactor * 0.22 - duskFactor * 0.06
        e = e - nightFactor * 0.04 - duskFactor * 0.01
        contrastVal = contrastVal + nightFactor * 0.04
        satVal = satVal + nightFactor * 0.05
        bloomInt = math.clamp(bloomInt - nightFactor * 0.03, 0.14, 0.48)
        bloomThrVal = math.max(1.08, bloomThrVal + nightFactor * 0.04)
        raysInt = raysInt * math.clamp(dayFactor + duskFactor * 0.45, 0.15, 1)
        ambMixVal = math.clamp(ambMixVal + nightFactor * 0.08, 0, 0.5)
    else
        b = b - nightFactor * 0.48 - duskFactor * 0.14
        e = e - nightFactor * 0.12 - duskFactor * 0.04
        contrastVal = contrastVal + nightFactor * 0.04 + duskFactor * 0.03
        satVal = satVal + duskFactor * 0.05 + nightFactor * 0.02
        bloomInt = bloomInt + nightFactor * 0.07
        bloomThrVal = math.max(0.75, bloomThrVal - nightFactor * 0.16)
        raysInt = raysInt * math.clamp(dayFactor + duskFactor * 0.45, 0.15, 1)
        ambMixVal = math.clamp(ambMixVal + nightFactor * 0.06, 0, 0.55)
        warmMixVal = math.clamp(warmMixVal + duskFactor * 0.10, 0, 0.65)
    end

    if f.rays and ss > 0 then
        raysInt = math.max(raysInt, sp.rays * ss)
        warmMixVal = math.clamp(warmMixVal + sp.tint * ss * 0.5, 0, 0.8)
    end

    if combat and cfg.lock then
        if not State.lockVals then
            State.lockVals = { b = b, e = e, clock = Lighting.ClockTime }
        end
        b, e = State.lockVals.b, State.lockVals.e
    end

    makeFx()
    applyTech()

    put(Lighting, "Brightness", math.clamp(b, combat and 1.25 or 0.85, 3.6))
    put(Lighting, "ExposureCompensation", math.clamp(e, combat and -0.5 or -1.2, 1.0))

    local o = Orig[Lighting]
    if o then
        local nightAmb = combat and Color3.fromRGB(88, 102, 142) or Color3.fromRGB(66, 80, 116)
        local targetAmb = p.ambient:Lerp(nightAmb, nightFactor * (combat and 0.42 or 0.58))
        if ss > 0 then targetAmb = targetAmb:Lerp(SUNSET_AMB, sp.tint * ss * 0.5) end
        local ambFloor = Color3.fromRGB(96, 100, 112):Lerp(Color3.fromRGB(70, 76, 96), nightFactor)
        if o.Ambient then put(Lighting, "Ambient", floorColor(o.Ambient:Lerp(targetAmb, ambMixVal), ambFloor)) end
        if o.OutdoorAmbient then put(Lighting, "OutdoorAmbient", floorColor(o.OutdoorAmbient:Lerp(targetAmb, ambMixVal), ambFloor)) end
        if o.ColorShift_Top then
            local nightShift = Color3.fromRGB(108, 134, 188)
            local sunShift = p.warm
                :Lerp(p.sunGold or p.warm, (not combat and f.rays) and (0.45 * math.clamp(dayFactor + duskFactor, 0, 1)) or 0)
                :Lerp(nightShift, (not combat) and (nightFactor * 0.45) or (nightFactor * 0.25))
            if f.rays and ss > 0 then sunShift = sunShift:Lerp(SUNSET_SHIFT, sp.tint * ss) end
            put(Lighting, "ColorShift_Top", o.ColorShift_Top:Lerp(sunShift, warmMixVal))
        end
    end

    if f.shadows then
        put(Lighting, "GlobalShadows", true)
        put(Lighting, "ShadowSoftness", math.clamp(cfg.shadowSoft, 0, 1))
    elseif o then
        pcall(function()
            if o.GlobalShadows ~= nil then Lighting.GlobalShadows = o.GlobalShadows end
            if o.ShadowSoftness ~= nil then Lighting.ShadowSoftness = o.ShadowSoftness end
        end)
    end

    if combat then
        put(Lighting, "EnvironmentDiffuseScale", math.clamp(math.max(p.envDiff, 0.92) - nightFactor * 0.04, 0.85, 1))
        put(Lighting, "EnvironmentSpecularScale", math.clamp(p.envSpec - nightFactor * 0.05, 0.4, 0.8))
    elseif f.reflect then
        local refVal = math.clamp(cfg.envReflect, 0, 1)
        put(Lighting, "EnvironmentDiffuseScale", math.clamp(math.max(refVal, 0.85) * (1 - nightFactor * 0.1), 0.7, 1))
        put(Lighting, "EnvironmentSpecularScale", math.clamp(refVal + 0.08 + nightFactor * 0.08, 0, 1))
    elseif o then
        pcall(function()
            if o.EnvironmentDiffuseScale ~= nil then Lighting.EnvironmentDiffuseScale = o.EnvironmentDiffuseScale end
            if o.EnvironmentSpecularScale ~= nil then Lighting.EnvironmentSpecularScale = o.EnvironmentSpecularScale end
        end)
    end

    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        if not Fx.terrainBacked then
            backup(terrain, TERRAIN_PROPS)
            Fx.terrainBacked = true
        end
        if not combat and State.Scenery.scenery == 3 then
            put(terrain, "WaterReflectance", 0.6)
            put(terrain, "WaterWaveSize", 0.18)
            put(terrain, "WaterWaveSpeed", 12)
            pcall(function() terrain.Decoration = true end)
        else
            restoreObj(terrain)
        end
    end

    pcall(function()
        local safeBloom = bloomInt
        safeBloom = math.min(safeBloom, 0.26)
        if nearFactor > 0.35 then
            safeBloom = math.min(safeBloom, 0.18)
        end
        Fx.bloom.Enabled = f.bloom
        Fx.bloom.Intensity = safeBloom
        Fx.bloom.Size = p.bloomSize
        Fx.bloom.Threshold = bloomThrVal

        Fx.cc.Enabled = f.color
        Fx.cc.Brightness = 0.025 + ((not combat) and (nightFactor * 0.02) or (nightFactor * 0.01))
        local maxContrast = combat and 0.16 or 0.14
        local safeContrast = math.clamp(contrastVal, -1, maxContrast)
        Fx.cc.Contrast = safeContrast
        Fx.cc.Saturation = math.clamp(satVal, -1, 1)
        local tintCol = p.tint
        if not combat and f.rays and p.sunGold then
            tintCol = tintCol:Lerp(p.sunGold, 0.14 * math.clamp(dayFactor + duskFactor * 0.7, 0, 1))
        end
        if not combat then
            tintCol = tintCol:Lerp(Color3.fromRGB(204, 220, 250), nightFactor * 0.24)
        else
            tintCol = tintCol:Lerp(Color3.fromRGB(224, 234, 254), nightFactor * 0.12)
        end
        if f.rays and ss > 0 then tintCol = tintCol:Lerp(SUNSET_TINT, sp.tint * ss * 0.6) end
        Fx.cc.TintColor = tintCol

        Fx.rays.Enabled = f.rays and raysInt > 0.005
        Fx.rays.Intensity = raysInt
        Fx.rays.Spread = p.raysSpread or 0.72

        local useAA = (not combat) and f.aa and p.dof and nearFactor < 0.25
        Fx.dof.Enabled = useAA
        Fx.dof.FocusDistance = math.max(65, camDist * 0.9)
        Fx.dof.InFocusRadius = State.Scenery.scenery == 3 and 95 or 80
        Fx.dof.NearIntensity = 0
        Fx.dof.FarIntensity = useAA and math.clamp(cfg.dofFar, 0, 1) or 0
    end)

    local starClear = 1 - nightFactor * (combat and 0.2 or 0.45)
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if sky then
        backup(sky, SKY_PROPS)
        local so = Orig[sky]
        local starTarget = combat and CONFIG.STARS.Combat or CONFIG.STARS[State.Scenery.scenery]
        local starBase = (so and so.StarCount) or sky.StarCount
        if f.atmo and nightFactor > 0.02 and starTarget > starBase then
            put(sky, "StarCount", math.floor(starBase + (starTarget - starBase) * nightFactor))
            put(sky, "CelestialBodiesShown", true)
        elseif so then
            pcall(function()
                if so.StarCount ~= nil then sky.StarCount = so.StarCount end
                if so.CelestialBodiesShown ~= nil then sky.CelestialBodiesShown = so.CelestialBodiesShown end
            end)
        end
    end

    if Fx.atm then
        if f.atmo then
            if p.autoFog then
                local dens, hz, fogCol, decayCol = computeAutoFog(p, cfg.atmDensity, camY, camDist)
                if ss > 0 and f.rays then
                    fogCol = fogCol:Lerp(SUNSET_FOG, sp.atm * ss)
                    decayCol = decayCol:Lerp(SUNSET_DECAY, sp.atm * ss * 0.8)
                    hz = hz + sp.atm * ss * 0.5
                end
                put(Fx.atm, "Density", dens * starClear)
                put(Fx.atm, "Offset", math.min(p.atmOffset, 0.06))
                put(Fx.atm, "Haze", hz * starClear)
                put(Fx.atm, "Color", fogCol)
                put(Fx.atm, "Decay", decayCol)
                put(Fx.atm, "Glare", math.max(f.rays and ((p.glare or 0.08) * math.clamp(dayFactor + duskFactor * 0.5, 0.15, 1)) or 0.02, f.rays and sp.glare * ss or 0))
            else
                local densCap = camDist > 80 and 0.34 or 1
                put(Fx.atm, "Density", math.clamp(cfg.atmDensity, 0, densCap) * starClear)
                put(Fx.atm, "Offset", math.min(p.atmOffset, 0.06))
                put(Fx.atm, "Haze", math.min(p.atmHaze, 1.25) * starClear)
                do
                    local oa = Orig[Fx.atm]
                    local baseDecay = (oa and oa.Decay) or Fx.atm.Decay
                    local dc = floorColor(baseDecay, Color3.fromRGB(150, 158, 176))
                    if ss > 0 and f.rays then dc = dc:Lerp(SUNSET_DECAY, sp.atm * ss * 0.8) end
                    put(Fx.atm, "Decay", dc)
                    local baseCol = (oa and oa.Color) or Color3.fromRGB(204, 218, 238)
                    if ss > 0 and f.rays then
                        put(Fx.atm, "Color", baseCol:Lerp(SUNSET_FOG, sp.atm * ss))
                        Fx.sunsetColor = true
                    elseif Fx.sunsetColor then
                        put(Fx.atm, "Color", baseCol)
                        Fx.sunsetColor = false
                    end
                end
                put(Fx.atm, "Glare", math.max(f.rays and (p.glare or 0.02) or 0, f.rays and sp.glare * ss or 0))
            end
        elseif Fx.atmOwn then
            pcall(function() Fx.atm.Density = 0 end)
        else
            restoreObj(Fx.atm)
        end
    end

    muteBlur()
    if combat then
        sweepNearbyCombatEffects()
    end
end

local function runSimulatorSelfCheck()
    if not alive or not State.enabled then return end
    local fixed = 0
    local nearFactor, camDist = getCameraMetrics()

    if Lighting.Brightness < 0.85 then
        Lighting.Brightness = 1.05
        fixed = fixed + 1
    elseif Lighting.Brightness > 3.8 then
        Lighting.Brightness = 3.4
        fixed = fixed + 1
    end

    if Lighting.ExposureCompensation < -1.2 then
        Lighting.ExposureCompensation = -0.8
        fixed = fixed + 1
    elseif Lighting.ExposureCompensation > 1.2 then
        Lighting.ExposureCompensation = 0.8
        fixed = fixed + 1
    end

    if Fx.bloom and Fx.bloom.Enabled and Fx.bloom.Intensity > 0.30 then
        Fx.bloom.Intensity = 0.24
        fixed = fixed + 1
    end

    if Fx.dof and nearFactor > 0.25 and Fx.dof.Enabled then
        Fx.dof.Enabled = false
        Fx.dof.FarIntensity = 0
        fixed = fixed + 1
    end

    if Fx.atm and camDist > 80 and Fx.atm.Density > 0.38 then
        Fx.atm.Density = 0.32
        fixed = fixed + 1
    end

    State.simStatus = fixed == 0 and "Ổn định" or ("Đã chỉnh " .. fixed)
end

local function twinkleStars()
    if not (alive and State.enabled) then return end
    local cfg = activeCfg()
    if not cfg.features.atmo then return end
    local sky = Lighting:FindFirstChildOfClass("Sky")
    if not sky then return end
    local so = Orig[sky]
    if not so or so.StarCount == nil then return end
    local _, _, nightFactor = computeTimeProfile()
    if nightFactor < 0.15 then return end
    local combat = State.mode == "Combat"
    local target = combat and CONFIG.STARS.Combat or CONFIG.STARS[State.Scenery.scenery]
    if target <= so.StarCount then return end
    local base = so.StarCount + (target - so.StarCount) * nightFactor
    local t = tick()
    local wave = math.sin(t * 2.3) * 0.5 + math.sin(t * 3.7 + 1.3) * 0.3 + math.sin(t * 5.9 + 2.1) * 0.2
    local amp = (combat and 0.03 or 0.06) * nightFactor
    pcall(function()
        sky.StarCount = math.clamp(math.floor(base * (1 + wave * amp)), 0, 5000)
    end)
end

local function restoreAll()
    restoreObj(Lighting)
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then restoreObj(terrain) end
    local skyObj = Lighting:FindFirstChildOfClass("Sky")
    if skyObj then restoreObj(skyObj) end
    Fx.terrainBacked = false
    for _, e in ipairs(Fx.muted) do restoreObj(e) end
    Fx.muted = {}
    destroyFx()
    restoreTamed()
    restoreTech()
    State.lockVals = nil
end

local function setEnabled(on)
    if on == State.enabled then return end
    if on then
        State.exitReason = nil
        State.enabled = true
        backup(Lighting, LIGHT_PROPS)
        Fx.muted = {}
        Fx.lastSweep = 0
        Sunset.armed = true
        Sunset.active = false
        applyAll()
        runSimulatorSelfCheck()
    else
        State.enabled = false
        restoreAll()
    end
end

local function onDescendant(inst)
    if not (alive and State.enabled and State.mode == "Combat") then return end
    if not SKILL_CLASSES[inst.ClassName] then return end
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return end
    local pos = effectPosition(inst)
    if not pos then return end
    if (pos - root.Position).Magnitude > State.Combat.skillRadius then return end

    State.skills = State.skills + 1
    applySkillEnhancements(inst)
end

track(workspace.DescendantAdded:Connect(function(inst)
    pcall(onDescendant, inst)
end))

track(Lighting:GetPropertyChangedSignal("ClockTime"):Connect(function()
    if alive and State.enabled then
        pcall(applyAll)
    end
end))

task.spawn(function()
    while alive do
        task.wait(0.2)
        if not alive then break end
        if State.enabled then pcall(twinkleStars) end
        if State.enabled and State.mode == "Combat" then
            pcall(function()
                local o = Orig[Lighting]
                local p = PRESETS.Combat
                if State.Combat.lock and State.lockVals then
                    Lighting.Brightness = math.clamp(State.lockVals.b, 0, 6)
                    Lighting.ExposureCompensation = math.clamp(State.lockVals.e, -3, 3)
                    Lighting.ClockTime = State.lockVals.clock
                elseif o then
                    local t = tick()
                    local k = (math.sin(t * 0.35) + 1) / 2
                    local ssl = sunsetState()
                    local sc = CONFIG.SUNSET.Combat
                    local useSun = ssl > 0 and State.Combat.features.rays
                    if o.ColorShift_Top then
                        local shiftTarget = p.warm:Lerp(Color3.fromRGB(234, 245, 255), k * 0.45)
                        local shiftMix = p.warmMix
                        if useSun then
                            shiftTarget = shiftTarget:Lerp(SUNSET_SHIFT, sc.tint * ssl)
                            shiftMix = math.clamp(shiftMix + sc.tint * ssl * 0.5, 0, 0.8)
                        end
                        Lighting.ColorShift_Top = o.ColorShift_Top:Lerp(shiftTarget, shiftMix)
                    end
                    if Fx.cc and State.Combat.features.color then
                        local tc = p.tint:Lerp(Color3.fromRGB(242, 249, 255), ((math.sin(t * 0.25) + 1) / 2) * 0.45)
                        if useSun then tc = tc:Lerp(SUNSET_TINT, sc.tint * ssl * 0.6) end
                        Fx.cc.TintColor = tc
                    end
                end
            end)
        elseif State.enabled and State.mode == "Scenery" then
            pcall(applyAll)
        end
    end
end)

do
    local frames, last = 0, tick()
    track(RunService.Heartbeat:Connect(function()
        frames = frames + 1
    end))
    task.spawn(function()
        while alive do
            task.wait(0.5)
            if not alive then break end
            local now = tick()
            State.fps = frames / math.max(0.001, now - last)
            frames, last = 0, now
            local ok, v = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
            State.ram = ok and tonumber(v) or 0
        end
    end)
end

local C = {
    bg = Color3.fromRGB(15, 17, 24),
    card = Color3.fromRGB(23, 26, 37),
    bar = Color3.fromRGB(29, 33, 47),
    btn = Color3.fromRGB(44, 49, 67),
    input = Color3.fromRGB(14, 17, 26),
    on = Color3.fromRGB(26, 134, 84),
    off = Color3.fromRGB(165, 52, 60),
    sel = Color3.fromRGB(54, 108, 216),
    reset = Color3.fromRGB(184, 112, 26),
    stroke = Color3.fromRGB(80, 88, 118),
    text = Color3.fromRGB(244, 246, 253),
    sub = Color3.fromRGB(170, 180, 204),
}
local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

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

local function mountGui(gui)
    if type(protectgui) == "function" then pcall(protectgui, gui) end
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
    local targets = {}
    if type(gethui) == "function" then
        local ok, hg = pcall(gethui)
        if ok and hg then table.insert(targets, hg) end
    end
    table.insert(targets, CoreGui)
    local pg = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then table.insert(targets, pg) end
    for _, parent in ipairs(targets) do
        local ok = pcall(function() gui.Parent = parent end)
        if ok and gui.Parent == parent then return end
    end
    gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "KATO_" .. HttpService:GenerateGUID(false):sub(1, 6)
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
mountGui(gui)

local function destroy()
    if not alive and not ENV.Kato_Shader then return end
    alive = false
    for _, c in ipairs(connections) do pcall(function() c:Disconnect() end) end
    table.clear(connections)
    State.enabled = false
    restoreAll()
    pcall(function() gui:Destroy() end)
    ENV.Kato_Shader = nil
end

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
    track(LocalPlayer.OnTeleport:Connect(function(state)
        if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress then
            destroy()
        end
    end))
end)
pcall(function()
    track(game.Close:Connect(function() destroy() end))
end)
pcall(function()
    track(GuiService.ErrorMessageChanged:Connect(function(msg)
        if tostring(msg) ~= "" then destroy() end
    end))
end)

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
        return active.UserInputType == Enum.UserInputType.MouseButton1 and i.UserInputType == mouseType
    end
    track(handle.InputBegan:Connect(function(i)
        if not isPointer(i.UserInputType) then return end
        active, dragStart, startPos, moved = i, i.Position, target.Position, false
    end))
    track(UserInputService.InputChanged:Connect(function(i)
        if not active or not mine(i, Enum.UserInputType.MouseMovement) then return end
        local dx, dy = i.Position.X - dragStart.X, i.Position.Y - dragStart.Y
        if not moved and math.abs(dx) + math.abs(dy) < 10 then return end
        moved = true
        place(target, startPos.X.Offset + dx, startPos.Y.Offset + dy)
    end))
    track(UserInputService.InputEnded:Connect(function(i)
        if not active or not mine(i, Enum.UserInputType.MouseButton1) then return end
        active = nil
        if onTap and not moved then pcall(onTap) end
    end))
end

local function onClick(b, scroller, fn)
    local startY
    if scroller then
        track(b.InputBegan:Connect(function(i)
            if isPointer(i.UserInputType) then startY = scroller.CanvasPosition.Y end
        end))
    end
    track(b.Activated:Connect(function()
        if startY and math.abs(scroller.CanvasPosition.Y - startY) > 6 then return end
        pcall(fn)
    end))
end

local PANEL_W, PANEL_H = 698, 360

local main = new("TextButton", {
    Name = "Main",
    Size = UDim2.fromOffset(PANEL_W, PANEL_H),
    Position = UDim2.fromOffset(60, 24),
    BackgroundColor3 = C.bg,
    BorderSizePixel = 0,
    Text = "",
    AutoButtonColor = false,
    Active = true,
}, gui)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, main)
new("UIStroke", { Color = C.stroke, Thickness = 1.5 }, main)
local mainScale = new("UIScale", { Scale = 1 }, main)

local titleBar = new("TextButton", {
    Name = "TitleBar",
    Text = "",
    AutoButtonColor = false,
    Size = UDim2.new(1, 0, 0, 44),
    BackgroundColor3 = C.bar,
    BorderSizePixel = 0,
}, main)
new("UICorner", { CornerRadius = UDim.new(0, 12) }, titleBar)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 12),
    Position = UDim2.new(0, 0, 1, -12),
    BackgroundColor3 = C.bar,
    BorderSizePixel = 0,
}, titleBar)

new("TextLabel", {
    Position = UDim2.fromOffset(14, 0),
    Size = UDim2.new(1, -110, 1, 0),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 18,
    TextColor3 = C.text,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    Text = "KATO SHADER GAME",
}, titleBar)

new("TextLabel", {
    Position = UDim2.new(1, -128, 0, 0),
    Size = UDim2.fromOffset(116, 44),
    BackgroundTransparency = 1,
    Font = FONT,
    TextSize = 14,
    TextColor3 = C.sub,
    TextXAlignment = Enum.TextXAlignment.Right,
    Text = "Kéo để dời",
    Active = false,
}, titleBar)

local scroll = new("ScrollingFrame", {
    Name = "ContentScroll",
    Position = UDim2.fromOffset(8, 52),
    Size = UDim2.new(0, 410, 1, -60),
    Active = true,
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    ScrollBarImageColor3 = Color3.fromRGB(118, 132, 174),
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
    ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
}, main)

new("UIListLayout", {
    SortOrder = Enum.SortOrder.LayoutOrder,
    Padding = UDim.new(0, 10),
}, scroll)
new("UIPadding", {
    PaddingRight = UDim.new(0, 6),
    PaddingBottom = UDim.new(0, 14),
}, scroll)

local side = new("ScrollingFrame", {
    Name = "PerfScroll",
    Position = UDim2.fromOffset(426, 52),
    Size = UDim2.new(0, 264, 1, -60),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Active = true,
    ScrollBarThickness = 6,
    ScrollBarImageColor3 = Color3.fromRGB(118, 132, 174),
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
}, main)
new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) }, side)
new("UIPadding", { PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, side)

local function makeSideLabel(order)
    local card = new("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundColor3 = C.card,
        BorderSizePixel = 0,
    }, side)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, card)
    new("UIPadding", {
        PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8),
        PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
    }, card)
    return new("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Font = FONT,
        TextSize = 14,
        RichText = true,
        TextWrapped = true,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Text = "",
    }, card)
end

local function makeCard(order, height)
    local f = new("Frame", {
        LayoutOrder = order,
        Size = UDim2.new(1, 0, 0, height),
        BackgroundColor3 = C.card,
        BorderSizePixel = 0,
    }, scroll)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, f)
    new("UIStroke", { Color = Color3.fromRGB(52, 58, 78), Thickness = 1 }, f)
    return f
end

local function makeActionButton(parent, text, x, y, w, h, bgCol, fn, textSize)
    local b = new("TextButton", {
        Position = UDim2.fromOffset(x, y),
        Size = UDim2.fromOffset(w, h),
        BackgroundColor3 = bgCol or C.btn,
        BorderSizePixel = 0,
        Font = FONT_BOLD,
        TextSize = textSize or 16,
        TextScaled = false,
        TextWrapped = true,
        TextColor3 = C.text,
        Text = text,
        AutoButtonColor = true,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
    new("UIStroke", { Color = Color3.fromRGB(84, 92, 122), Thickness = 1 }, b)
    onClick(b, scroll, fn)
    return b
end

local refreshUI

local function setMode(m)
    if State.mode ~= m then
        State.lockVals = nil
        if m == "Scenery" then
            restoreTamed()
        end
    end
    State.mode = m
    Fx.lastSweep = 0
    applyAll()
    runSimulatorSelfCheck()
    refreshUI()
end

local function actToggle() setEnabled(not State.enabled); refreshUI() end
local function actMode() setMode(State.mode == "Combat" and "Scenery" or "Combat") end
local function actHide()
    State.hidden = not State.hidden
    main.Visible = not State.hidden
    refreshUI()
end

local function actFuture()
    State.future = not State.future
    applyTech()
    refreshUI()
end

local function actSceneryCycle()
    if State.mode ~= "Scenery" then return end
    State.Scenery.scenery = (State.Scenery.scenery % 3) + 1
    applyAll()
    runSimulatorSelfCheck()
    refreshUI()
end

local function actScenery(i)
    if State.mode ~= "Scenery" then return end
    State.Scenery.scenery = i
    applyAll()
    runSimulatorSelfCheck()
    refreshUI()
end

local function actLock()
    if State.mode ~= "Combat" then return end
    State.Combat.lock = not State.Combat.lock
    State.lockVals = nil
    applyAll()
    refreshUI()
end

local function actFeature(modeName, key)
    if State.mode ~= modeName then return end
    local cfg = State[modeName]
    cfg.features[key] = not cfg.features[key]
    if modeName == "Combat" and (key == "tame" or key == "skillLightOn" or key == "skillDetailOn") and not cfg.features[key] then
        restoreTamed()
    end
    applyAll()
    runSimulatorSelfCheck()
    refreshUI()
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
    cfg[field] = clamped
    if field == "bright" and modeName == "Combat" then
        State.lockVals = nil
    end
    if modeName == "Combat" and (field == "skillLight" or field == "skillDetail" or field == "lightCap" or field == "lampCap") then
        restoreTamed()
    end
    applyAll()
    runSimulatorSelfCheck()
    refreshUI()
end

local function adjustField(modeName, field, delta, lo, hi, decimals)
    local cfg = State[modeName]
    setFieldValue(modeName, field, cfg[field] + delta, lo, hi, decimals)
end

local function actReset()
    local cur = State.mode
    State[cur] = makeModeSettings(cur)
    State.lockVals = nil
    if cur == "Combat" then
        restoreTamed()
    end
    if State.enabled then
        applyAll()
        runSimulatorSelfCheck()
    end
    refreshUI()
end

local function buildNumberRow(parent, modeName, def, y)
    local lbl = new("TextLabel", {
        Position = UDim2.fromOffset(12, y),
        Size = UDim2.fromOffset(146, 36),
        BackgroundTransparency = 1,
        Font = FONT_BOLD,
        TextSize = 15,
        TextColor3 = C.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = def.name,
    }, parent)

    local btnMinus = makeActionButton(parent, "-", 162, y, 42, 36, C.btn, function()
        adjustField(modeName, def.field, -def.step, def.lo, def.hi, def.dec)
    end, 19)

    local box = new("TextBox", {
        Position = UDim2.fromOffset(208, y),
        Size = UDim2.fromOffset(104, 36),
        BackgroundColor3 = C.input,
        BorderSizePixel = 0,
        Font = FONT_BOLD,
        TextSize = 15,
        TextColor3 = Color3.fromRGB(147, 197, 253),
        ClearTextOnFocus = false,
        Text = "",
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, box)
    new("UIStroke", { Color = Color3.fromRGB(72, 82, 112), Thickness = 1 }, box)

    track(box.FocusLost:Connect(function()
        if not alive then return end
        setFieldValue(modeName, def.field, box.Text, def.lo, def.hi, def.dec)
    end))

    local btnPlus = makeActionButton(parent, "+", 316, y, 66, 36, C.btn, function()
        adjustField(modeName, def.field, def.step, def.lo, def.hi, def.dec)
    end, 19)

    def.label = lbl
    def.btnMinus = btnMinus
    def.box = box
    def.btnPlus = btnPlus
end

local lblInfo = makeSideLabel(2)
local lblPerfSum = makeSideLabel(1)

local cardCtrl = makeCard(2, 162)
local btnPower = makeActionButton(cardCtrl, "", 10, 10, 186, 40, C.on, actToggle, 16)
local btnMode  = makeActionButton(cardCtrl, "", 204, 10, 190, 40, C.sel, actMode, 16)

local sceneButtons = {}
for i = 1, 3 do
    sceneButtons[i] = makeActionButton(cardCtrl, "Scenery " .. i, 10 + (i - 1) * 130, 56, 124, 40, C.btn, function() actScenery(i) end, 15)
end
local btnLock = makeActionButton(cardCtrl, "", 10, 56, 384, 40, C.btn, actLock, 16)

makeActionButton(cardCtrl, "RESET cài đặt đã sửa", 10, 102, 248, 44, C.reset, actReset, 16)
makeActionButton(cardCtrl, "Ẩn bảng", 266, 102, 128, 44, C.btn, actHide, 16)

local combatStepDefs = {
    { field = "bright", name = "Độ sáng", step = 0.1, lo = -2, hi = 2, dec = 1, fmt = "%+.1f" },
    { field = "contrast", name = "Tương phản", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "vibrance", name = "Rực rỡ", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "skillLight", name = "Độ sáng chiêu", step = 0.1, lo = 0, hi = 3, dec = 2, fmt = "%.2f" },
    { field = "skillDetail", name = "Chi tiết chiêu", step = 0.1, lo = 0.25, hi = 3, dec = 2, fmt = "%.2f" },
    { field = "skillRadius", name = "Bán kính chiêu", step = 5, lo = 10, hi = 250, dec = 0, fmt = "%.0f" },
    { field = "lightCap", name = "Giới hạn chói", step = 0.05, lo = 0.05, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "lampCap", name = "Giới hạn đèn", step = 0.1, lo = 0.2, hi = 10, dec = 2, fmt = "%.2f" },
    { field = "shadowSoft", name = "Độ mềm bóng", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "atmDensity", name = "Khí quyển", step = 0.02, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
}

local sceneryStepDefs = {
    { field = "bright", name = "Độ sáng 4K", step = 0.1, lo = -2, hi = 2, dec = 1, fmt = "%+.1f" },
    { field = "contrast", name = "Tương phản 4K", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "vibrance", name = "Rực rỡ 4K", step = 0.05, lo = -0.8, hi = 0.8, dec = 2, fmt = "%+.2f" },
    { field = "atmDensity", name = "Sương mù 4K", step = 0.02, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "shadowSoft", name = "Độ mềm bóng", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "envReflect", name = "Phản chiếu 4K", step = 0.05, lo = 0, hi = 1, dec = 2, fmt = "%.2f" },
    { field = "dofFar", name = "Khử răng cưa", step = 0.02, lo = 0, hi = 0.5, dec = 2, fmt = "%.2f" },
}

local cardAdjust = makeCard(3, 402)
new("TextLabel", {
    Position = UDim2.fromOffset(12, 8),
    Size = UDim2.fromOffset(380, 22),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 15,
    TextColor3 = Color3.fromRGB(125, 211, 252),
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "THÔNG SỐ (GÕ SỐ HOẶC DÙNG +/-)",
}, cardAdjust)

for idx, def in ipairs(combatStepDefs) do
    buildNumberRow(cardAdjust, "Combat", def, 34 + (idx - 1) * 42)
end
for idx, def in ipairs(sceneryStepDefs) do
    buildNumberRow(cardAdjust, "Scenery", def, 34 + (idx - 1) * 42)
end

local cardFx = makeCard(4, 214)
new("TextLabel", {
    Position = UDim2.fromOffset(12, 8),
    Size = UDim2.fromOffset(380, 22),
    BackgroundTransparency = 1,
    Font = FONT_BOLD,
    TextSize = 16,
    TextColor3 = Color3.fromRGB(110, 231, 183),
    TextXAlignment = Enum.TextXAlignment.Left,
    Text = "HỆ THỐNG HIỆU ỨNG",
}, cardFx)

local combatToggles = {
    { key = "bloom", name = "Bloom", x = 10, y = 34, w = 124 },
    { key = "rays", name = "Tia nắng", x = 140, y = 34, w = 124 },
    { key = "color", name = "Màu sắc", x = 270, y = 34, w = 124 },
    { key = "atmo", name = "Khí quyển", x = 10, y = 78, w = 124 },
    { key = "shadows", name = "Bóng đổ", x = 140, y = 78, w = 124 },
    { key = "tame", name = "Giảm chói", x = 270, y = 78, w = 124 },
    { key = "skillLightOn", name = "Sáng chiêu", x = 10, y = 122, w = 188 },
    { key = "skillDetailOn", name = "Chi tiết chiêu", x = 206, y = 122, w = 188 },
}
for _, d in ipairs(combatToggles) do
    d.button = makeActionButton(cardFx, "", d.x, d.y, d.w, 38, C.btn, function() actFeature("Combat", d.key) end, 14)
end

local sceneryToggles = {
    { key = "bloom", name = "Bloom 4K", x = 10, y = 34, w = 124 },
    { key = "rays", name = "Nắng vàng", x = 140, y = 34, w = 124 },
    { key = "color", name = "Màu sắc", x = 270, y = 34, w = 124 },
    { key = "atmo", name = "Sương tự động", x = 10, y = 78, w = 124 },
    { key = "shadows", name = "Đổ bóng", x = 140, y = 78, w = 124 },
    { key = "reflect", name = "Phản chiếu", x = 270, y = 78, w = 124 },
    { key = "aa", name = "Khử răng cưa 4K", x = 10, y = 122, w = 384 },
}
for _, d in ipairs(sceneryToggles) do
    d.button = makeActionButton(cardFx, "", d.x, d.y, d.w, 38, C.btn, function() actFeature("Scenery", d.key) end, 15)
end

local btnFuture = makeActionButton(cardFx, "", 10, 166, 384, 38, C.btn, actFuture, 15)

local mini = new("TextButton", {
    Name = "Mini",
    Position = UDim2.fromOffset(8, 118),
    Size = UDim2.fromOffset(46, 46),
    BackgroundColor3 = C.reset,
    BorderSizePixel = 0,
    Font = FONT_BOLD,
    TextSize = 13,
    TextColor3 = C.text,
    Text = "SHD",
    AutoButtonColor = true,
    Active = true,
    ZIndex = 10,
}, gui)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, mini)

makeDraggable(titleBar, main)
makeDraggable(mini, mini, function()
    actHide()
    if not State.hidden then
        ENV.Kato_Z = (ENV.Kato_Z or 1000) + 1
        gui.DisplayOrder = ENV.Kato_Z
    end
end)

local function fit()
    local screen = gui.AbsoluteSize
    if screen.X <= 0 or screen.Y <= 0 then return end
    mainScale.Scale = math.clamp(math.min((screen.X - 72) / PANEL_W, (screen.Y - 16) / PANEL_H), 0.4, 1)
    place(main, main.Position.X.Offset, main.Position.Y.Offset)
    place(mini, mini.Position.X.Offset, mini.Position.Y.Offset)
end
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))
fit()

local GREEN, RED, YELLOW, BLUE, CYAN, PURPLE, ORANGE = "#4ade80", "#f87171", "#fbbf24", "#93c5fd", "#38bdf8", "#c4b5fd", "#fb923c"
local function col(hex, text) return ('<font color="%s">%s</font>'):format(hex, text) end

local function countAdded()
    local n = 0
    if Fx.bloom then n = n + 1 end
    if Fx.cc then n = n + 1 end
    if Fx.rays then n = n + 1 end
    if Fx.dof and Fx.dof.Enabled then n = n + 1 end
    if Fx.atm and Fx.atmOwn then n = n + 1 end
    return n
end

local function syncStepList(list, active, modeName)
    for idx, def in ipairs(list) do
        local y = 34 + (idx - 1) * 42
        def.label.Visible = active
        def.btnMinus.Visible = active
        def.box.Visible = active
        def.btnPlus.Visible = active
        if active then
            def.label.Position = UDim2.fromOffset(12, y)
            def.btnMinus.Position = UDim2.fromOffset(162, y)
            def.box.Position = UDim2.fromOffset(208, y)
            def.btnPlus.Position = UDim2.fromOffset(316, y)
            if not def.box:IsFocused() then
                def.box.Text = def.fmt:format(State[modeName][def.field])
            end
        end
    end
end

refreshUI = function()
    if not alive or State.hidden then return end

    local combat = State.mode == "Combat"
    local modeText
    if combat then
        modeText = col(GREEN, "Combat") .. "  |  Khóa sáng: " .. (State.Combat.lock and col(GREEN, "ON") or col(RED, "OFF"))
    else
        modeText = col(GREEN, ("Scenery %d (%s)"):format(State.Scenery.scenery, SCENERY_NAMES[State.Scenery.scenery]))
    end

    local statusText = State.enabled and col(GREEN, "ĐANG BẬT") or col(RED, "ĐANG TẮT")
    local accountDays = tonumber(LocalPlayer.AccountAge) or 0
    local inGameAge = formatInGameAge()

    lblInfo.Text = table.concat({
        col(CYAN, "GAME & TÀI KHOẢN"),
        "Game: " .. col(BLUE, State.gameName),
        "Tài khoản: " .. col(BLUE, "@" .. LocalPlayer.Name),
        "Tuổi TK: " .. col(YELLOW, accountDays .. " ngày") .. "\nTrong game: " .. col(ORANGE, inGameAge),
        "Script: " .. statusText .. "\nChế độ: " .. modeText,
    }, "\n")

    btnPower.Text = "Script: " .. (State.enabled and "BẬT" or "TẮT")
    btnPower.BackgroundColor3 = State.enabled and C.on or C.off
    btnMode.Text = "Chế độ: " .. (combat and "Combat" or "Scenery 4K")
    btnMode.BackgroundColor3 = C.sel

    btnLock.Visible = combat
    btnLock.Text = "Khóa sáng: " .. (State.Combat.lock and "ON" or "OFF")
    btnLock.BackgroundColor3 = State.Combat.lock and C.on or C.btn

    for i, b in ipairs(sceneButtons) do
        b.Visible = not combat
        b.Text = "Cấp " .. i
        b.BackgroundColor3 = (not combat and State.Scenery.scenery == i) and C.sel or C.btn
    end

    syncStepList(combatStepDefs, combat, "Combat")
    syncStepList(sceneryStepDefs, not combat, "Scenery")

    local activeRows = combat and #combatStepDefs or #sceneryStepDefs
    cardAdjust.Size = UDim2.new(1, 0, 0, 42 + activeRows * 42)

    for _, d in ipairs(combatToggles) do
        d.button.Visible = combat
        if combat then
            local on = State.Combat.features[d.key]
            d.button.Text = d.name .. ": " .. (on and "ON" or "OFF")
            d.button.BackgroundColor3 = on and C.on or C.off
        end
    end

    for _, d in ipairs(sceneryToggles) do
        d.button.Visible = not combat
        if not combat then
            local on = State.Scenery.features[d.key]
            d.button.Text = d.name .. ": " .. (on and "ON" or "OFF")
            d.button.BackgroundColor3 = on and C.on or C.off
        end
    end
    cardFx.Size = UDim2.new(1, 0, 0, 214)

    if canTech then
        btnFuture.Text = "Future Lighting: " .. (State.future and "ON" or "OFF")
        btnFuture.BackgroundColor3 = State.future and C.on or C.off
    else
        btnFuture.Text = "Future Lighting: executor không hỗ trợ"
        btnFuture.BackgroundColor3 = C.btn
    end

    local _, sunsetLeft = sunsetState()
    local fpsColor = State.fps >= 30 and GREEN or (State.fps >= 15 and YELLOW or RED)
    local extraStat = combat and ("Chiêu đã xử lý: " .. col(BLUE, State.skills)) or ("Chất lượng: " .. col(GREEN, "4K Ultra"))
    lblPerfSum.Text = table.concat({
        col(GREEN, "HIỆU NĂNG & TỔNG HỢP"),
        ("FPS: %s  |  RAM: %s MB\n%s"):format(col(fpsColor, ("%.0f"):format(State.fps)), col(BLUE, ("%d"):format(State.ram)), col(CYAN, State.simStatus)),
        ("Đã sửa: %s\nTăng: %s  |  Giảm: %s"):format(
            col(BLUE, Count.changed), col(GREEN, Count.up), col(RED, Count.down)),
        ("Đã thêm: %s\n%s"):format(col(BLUE, countAdded()), extraStat),
        "Hoàng hôn: " .. (sunsetLeft > 0 and col(ORANGE, ("còn %d giây"):format(math.floor(sunsetLeft))) or col(YELLOW, "đang chờ / đã hết")),
    }, "\n")

end

task.spawn(function()
    local tickCount = 0
    while alive do
        task.wait(0.5)
        if not alive then break end
        tickCount = tickCount + 1
        if State.enabled and tickCount % 2 == 0 then
            pcall(applyAll)
            pcall(runSimulatorSelfCheck)
        end
        pcall(refreshUI)
    end
end)

ENV.Kato_Shader = { Destroy = destroy, State = State }

setEnabled(true)
refreshUI()