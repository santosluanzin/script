-- ======================================================
-- SCRIPT: Respect Arena Aimbot - Camera Turn & Lock Fix
-- ======================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

-- ✅ TABELA CONFIG
local Config = {
    Enabled = false, AimPart = "Neck", FOV = 25, FOV_Sticky = 45, MaxDistance = 100,
    FOVShape = "ROUND", FOVWidth = 50, FOVHeight = 50, HideFOVs = false,
    TracerEnabled = false, TracerMaxDistance = 500,
    Smoothness = 0.15, Prediction = 0.08, Locked = false, IgnoreTeam = true,
    IgnoreWalls = false, ShowHealth = false, CameraForce = false, CameraOffsetRight = 2.5,
    LockScreenEnabled = false, LockScreenFixed = false, AutoPromptEnabled = false,
    AutoPromptFixed = false, LockBtnX = 0.15, LockBtnY = 0.4, PromptBtnX = 0.7,
    PromptBtnY = 0.6, HeadDelay = 1.5, ESPAllPlayers = false, ShowFriendMarker = true,
    ShowKillCounter = true, HealthBarHeight = 10.8, CameraDistance = 80,
    CameraLocked = false, RaiseCamera = false, CameraRaiseOffset = 3.5,
    SizeBoostEnabled = false, SizeBoost = 1.0,
    DamageDetectEnabled = true, DamageThreatTime = 4,
    BulletHoleRadius = 60, BulletHoleShooterDist = 800, SoundRadius = 200, SoundShooterDist = 500,
    ThreatMaxDistance = 1500,
    ArmedLockEnabled = false, ShowArmedLabel = true,
    ManualReleaseTime = 2.0,
}

local function SaveConfig()
    pcall(function()
        if writefile then
            writefile("RespectAimbot_Config.json", HttpService:JSONEncode(Config))
        end
    end)
    pcall(function()
        for k, v in pairs(Config) do
            LocalPlayer:SetAttribute("Aimbot_" .. k, v)
        end
    end)
end

local function LoadConfig()
    pcall(function()
        if isfile and readfile and isfile("RespectAimbot_Config.json") then
            local ok, data = pcall(function() return HttpService:JSONDecode(readfile("RespectAimbot_Config.json")) end)
            if ok and type(data) == "table" then
                for k, v in pairs(data) do
                    if Config[k] ~= nil then Config[k] = v end
                end
                Config.HealthBarHeight = 10.8
                return
            end
        end
    end)
    pcall(function()
        for k in pairs(Config) do
            local v = LocalPlayer:GetAttribute("Aimbot_" .. k)
            if v ~= nil then Config[k] = v end
        end
    end)
    Config.HealthBarHeight = 10.8
end
LoadConfig()

local RobloxMenuOpen = false
pcall(function()
    GuiService.MenuOpened:Connect(function() RobloxMenuOpen = true end)
    GuiService.MenuClosed:Connect(function()
        RobloxMenuOpen = false
        task.wait(0.15)
        if Config.CameraForce then
            pcall(function()
                local c = LocalPlayer.Character
                local h = c and c:FindFirstChildOfClass("Humanoid")
                if h then
                    local yOffset = Config.RaiseCamera and Config.CameraRaiseOffset or 0
                    h.CameraOffset = Vector3.new(Config.CameraOffsetRight, yOffset, 0)
                end
            end)
        end
    end)
end)

local isAimingHead = false
local lastInputPosition = nil
local isRotatingScreen = false
local headshotTimer = 0
local MyTeamIDs = {}
local BlockedPlayers = {}
local LastCacheUpdate = 0

local FriendCache = {}
local FriendCacheTime = 0
local FRIEND_CACHE_TTL = 30

local function IsRobloxFriend(tp)
    if not tp then return false end
    if tick() - FriendCacheTime > FRIEND_CACHE_TTL then
        FriendCache = {}
        FriendCacheTime = tick()
    end
    if FriendCache[tp.UserId] ~= nil then return FriendCache[tp.UserId] end
    local ok, f = pcall(function() return LocalPlayer:IsFriendsWith(tp.UserId) end)
    FriendCache[tp.UserId] = (ok and f) or false
    return FriendCache[tp.UserId]
end

local WEAPON_KEYWORDS = {
    "gun", "rifle", "pistol", "smg", "shotgun", "sniper", "ar", "ak", "m4",
    "glock", "uzi", "mp5", "revolver", "carbine", "weapon", "arma", "fuzil", "sub"
}

local function NameLooksLikeWeapon(name)
    if not name or name == "" then return false end
    local lower = string.lower(name)
    for _, kw in ipairs(WEAPON_KEYWORDS) do
        if string.find(lower, kw, 1, true) then
            return true
        end
    end
    return false
end

local function HasWeaponInHand(player)
    if not player or not player.Character then return false end
    local char = player.Character

    for _, child in ipairs(char:GetChildren()) do
        if child:IsA("Tool") and child.Enabled ~= false then
            local handle = child:FindFirstChild("Handle")
            if handle and handle:IsA("BasePart") then
                if handle.Transparency < 0.95 and handle.LocalTransparencyModifier < 0.95 then
                    return true
                end
            else
                return true
            end
        elseif (child:IsA("Model") or child:IsA("Folder")) and NameLooksLikeWeapon(child.Name) then
            return true
        end
    end

    if char:GetAttribute("Armed") == true or char:GetAttribute("HasWeapon") == true or player:GetAttribute("Armed") == true then
        return true
    end

    return false
end

local function IsInSafeZone(player)
    if not player or not player.Character then return false end
    local char = player.Character
    if char:FindFirstChildOfClass("ForceField") then return true end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum and hum:FindFirstChildOfClass("ForceField") then return true end
    for _, attr in ipairs({ "Safe", "InSafe", "IsSafe", "Protected", "God" }) do
        if char:GetAttribute(attr) or player:GetAttribute(attr) then return true end
    end
    local root = char:FindFirstChild("HumanoidRootPart")
    if root then
        local rp = RaycastParams.new()
        rp.FilterType = Enum.RaycastFilterType.Exclude
        rp.FilterDescendantsInstances = { char }
        local result = workspace:Raycast(root.Position, Vector3.new(0, -3, 0), rp)
        if result and result.Instance then
            local name = string.lower(result.Instance.Name)
            if string.find(name, "safe") or string.find(name, "protect") then return true end
        end
    end
    return false
end

local function GetGuiParent()
    if gethui then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local ok, cg = pcall(function() return game:GetService("CoreGui") end)
    if ok and cg then return cg end
    return LocalPlayer:WaitForChild("PlayerGui")
end

-- ======================================================
-- GUI PRINCIPAL
-- ======================================================
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RespectArenaAimbot"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = GetGuiParent()

local FovCircle = Instance.new("Frame", ScreenGui)
FovCircle.BackgroundTransparency = 1
FovCircle.BorderSizePixel = 0
FovCircle.Visible = Config.Enabled and (not Config.HideFOVs)
FovCircle.ZIndex = 999
local FovCorner = Instance.new("UICorner", FovCircle)
FovCorner.CornerRadius = UDim.new(1, 0)
local FS = Instance.new("UIStroke", FovCircle)
FS.Thickness = 2
FS.Color = Color3.fromRGB(255, 0, 0)

local StickyCircle = Instance.new("Frame", ScreenGui)
StickyCircle.BackgroundTransparency = 1
StickyCircle.BorderSizePixel = 0
StickyCircle.Visible = Config.Enabled and (not Config.HideFOVs)
StickyCircle.ZIndex = 998
Instance.new("UICorner", StickyCircle).CornerRadius = UDim.new(1, 0)
local SS = Instance.new("UIStroke", StickyCircle)
SS.Thickness = 1.5
SS.Color = Color3.fromRGB(135, 206, 235)
SS.Transparency = 0.5

local function UpdateFovVisuals()
    if Config.FOVShape == "SQUARE" then
        local w = math.max(10, tonumber(Config.FOVWidth) or 50)
        local h = math.max(10, tonumber(Config.FOVHeight) or 50)
        FovCorner.CornerRadius = UDim.new(0, 0)
        FovCircle.Size = UDim2.new(0, w * 2, 0, h * 2)
        FovCircle.Position = UDim2.new(0.5, -w, 0.5, -h)
    else
        FovCorner.CornerRadius = UDim.new(1, 0)
        FovCircle.Size = UDim2.new(0, Config.FOV * 2, 0, Config.FOV * 2)
        FovCircle.Position = UDim2.new(0.5, -Config.FOV, 0.5, -Config.FOV)
    end
    StickyCircle.Size = UDim2.new(0, Config.FOV_Sticky * 2, 0, Config.FOV_Sticky * 2)
    StickyCircle.Position = UDim2.new(0.5, -Config.FOV_Sticky, 0.5, -Config.FOV_Sticky)
    local showFov = Config.Enabled and (not Config.HideFOVs)
    FovCircle.Visible = showFov
    StickyCircle.Visible = showFov
end
UpdateFovVisuals()

local MainFrame = Instance.new("Frame", ScreenGui)
MainFrame.Size = UDim2.new(0, 235, 0, 340)
MainFrame.Position = UDim2.new(0.5, -117, 0.5, -170)
MainFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true

local Title = Instance.new("TextLabel", MainFrame)
Title.Size = UDim2.new(1, 0, 0, 30)
Title.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
Title.Text = "  Respect Arena Aimbot"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Font = Enum.Font.SourceSansBold
Title.TextSize = 16
Title.Active = true

local MinimizeBtn = Instance.new("TextButton", Title)
MinimizeBtn.Size = UDim2.new(0, 30, 0, 30)
MinimizeBtn.Position = UDim2.new(1, -30, 0, 0)
MinimizeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
MinimizeBtn.Text = "-"
MinimizeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
MinimizeBtn.Font = Enum.Font.SourceSansBold
MinimizeBtn.TextSize = 20

local ContentScroll = Instance.new("ScrollingFrame", MainFrame)
ContentScroll.Size = UDim2.new(1, 0, 1, -30)
ContentScroll.Position = UDim2.new(0, 0, 0, 30)
ContentScroll.BackgroundTransparency = 1
ContentScroll.BorderSizePixel = 0
ContentScroll.ScrollBarThickness = 6
ContentScroll.CanvasSize = UDim2.new(0, 0, 0, 1600)

local AimToggle = Instance.new("TextButton", ContentScroll)
AimToggle.Size = UDim2.new(0, 200, 0, 35)
AimToggle.Position = UDim2.new(0.5, -100, 0, 10)
AimToggle.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
AimToggle.Text = "AIM: OFF"
AimToggle.TextColor3 = Color3.fromRGB(255, 255, 255)
AimToggle.Font = Enum.Font.SourceSansBold

local function MakeLabel(text, y, w)
    local l = Instance.new("TextLabel", ContentScroll)
    l.Size = UDim2.new(0, w or 115, 0, 30)
    l.Position = UDim2.new(0, 10, 0, y)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = Color3.fromRGB(200, 200, 200)
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Font = Enum.Font.SourceSans
    l.TextSize = 12
    return l
end

local function MakeBox(y, val)
    local b = Instance.new("TextBox", ContentScroll)
    b.Size = UDim2.new(0, 75, 0, 30)
    b.Position = UDim2.new(1, -85, 0, y)
    b.BackgroundColor3 = Color3.fromRGB(50, 50, 50)
    b.Text = tostring(val)
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Font = Enum.Font.SourceSansBold
    b.TextSize = 14
    return b
end

MakeLabel("FOV Trava:", 55) local FovBox = MakeBox(55, Config.FOV)
MakeLabel("FOV Deslize:", 95) local StickyBox = MakeBox(95, Config.FOV_Sticky)
MakeLabel("Dist. Metros:", 135) local MaxDistBox = MakeBox(135, Config.MaxDistance)
MakeLabel("Suavidade:", 175) local SmoothBox = MakeBox(175, Config.Smoothness)
MakeLabel("Delay Head:", 215) local DelayBox = MakeBox(215, Config.HeadDelay)

local function MakeBtn(text, y, color)
    local b = Instance.new("TextButton", ContentScroll)
    b.Size = UDim2.new(0, 200, 0, 30)
    b.Position = UDim2.new(0.5, -100, 0, y)
    b.BackgroundColor3 = color or Color3.fromRGB(50, 50, 50)
    b.Text = text
    b.TextColor3 = Color3.fromRGB(255, 255, 255)
    b.Font = Enum.Font.SourceSansBold
    b.TextSize = 12
    return b
end

local FovShapeBtn = MakeBtn("FORMATO FOV: " .. (Config.FOVShape == "SQUARE" and "QUADRADO" or "REDONDO"), 255, Config.FOVShape == "SQUARE" and Color3.fromRGB(180, 90, 20) or Color3.fromRGB(50, 50, 50))
local HideFovBtn = MakeBtn("ESCONDER FOVs: " .. (Config.HideFOVs and "ON" or "OFF"), 295, Config.HideFOVs and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50))
MakeLabel("FOV Largura (Lados):", 335, 115) local FovWidthBox = MakeBox(335, Config.FOVWidth)
MakeLabel("FOV Altura (Cima/Baixo):", 375, 115) local FovHeightBox = MakeBox(375, Config.FOVHeight)

local PartBtn = MakeBtn("PARTE: " .. Config.AimPart, 415)
local TeamBtn = MakeBtn("IGNORAR AMIGOS/EQUIPE: " .. (Config.IgnoreTeam and "ON" or "OFF"), 455, Config.IgnoreTeam and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50))
local WallBtn = MakeBtn("NÃO ATRAVESSAR PAREDES: " .. (Config.IgnoreWalls and "ON" or "OFF"), 495, Config.IgnoreWalls and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50))
local HealthBtn = MakeBtn("MOSTRAR VIDA: " .. (Config.ShowHealth and "ON" or "OFF"), 535, Config.ShowHealth and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50))
local FriendListBtn = MakeBtn("LISTA DE AMIGOS/INIMIGOS", 575, Color3.fromRGB(150, 50, 200))
local CameraBtn = MakeBtn("SAIR DA 1ª PESSOA: OFF", 615)
local RaiseCamBtn = MakeBtn("LEVANTAR CÂMERA: OFF", 655, Color3.fromRGB(200, 50, 50))
MakeLabel("Subir Câmera:", 695) local RaiseAmountBox = MakeBox(695, Config.CameraRaiseOffset)
MakeLabel("Dist. Direita:", 735) local OffsetBox = MakeBox(735, Config.CameraOffsetRight)
MakeLabel("Câmera ↑perto:", 775, 130) local CameraDistBox = MakeBox(775, Config.CameraDistance)
local CameraLockBtn = MakeBtn("TRAVAR CÂMERA: OFF", 815, Color3.fromRGB(200, 50, 50))
local ScreenLockMenuBtn = MakeBtn("CADEADO TELA: OFF", 855)
local ScreenLockFixedBtn = MakeBtn("TRAVAR CADEADO TELA: OFF", 895)
local AutoPromptMenuBtn = MakeBtn("AUTO PROMPT: OFF", 935)
local AutoPromptFixedBtn = MakeBtn("TRAVAR AUTO PROMPT: OFF", 975)
local ESPAllBtn = MakeBtn("ESP EM TODOS: OFF", 1015, Color3.fromRGB(200, 50, 50))
local FriendMarkerBtn = MakeBtn("LETRA A AMIGO: ON", 1055, Color3.fromRGB(50, 200, 50))
local KillCounterBtn = MakeBtn("CONTADOR MORTES: ON", 1095, Color3.fromRGB(50, 200, 50))

local SizeBoostBtn = MakeBtn("AUMENTAR TAMANHO: OFF", 1135, Color3.fromRGB(200, 50, 50))
local SizeRow = Instance.new("Frame", ContentScroll)
SizeRow.Size = UDim2.new(0, 200, 0, 35)
SizeRow.Position = UDim2.new(0.5, -100, 0, 1175)
SizeRow.BackgroundTransparency = 1

local SizeMinus = Instance.new("TextButton", SizeRow)
SizeMinus.Size = UDim2.new(0, 55, 1, 0)
SizeMinus.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
SizeMinus.Text = "− MENOR"
SizeMinus.TextColor3 = Color3.fromRGB(255, 255, 255)
SizeMinus.Font = Enum.Font.SourceSansBold
SizeMinus.TextSize = 12
Instance.new("UICorner", SizeMinus).CornerRadius = UDim.new(0, 4)

local SizeValue = Instance.new("TextLabel", SizeRow)
SizeValue.Size = UDim2.new(0, 80, 1, 0)
SizeValue.Position = UDim2.new(0.5, -40, 0, 0)
SizeValue.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
SizeValue.Text = "1.0x"
SizeValue.TextColor3 = Color3.fromRGB(255, 255, 255)
SizeValue.Font = Enum.Font.SourceSansBold
SizeValue.TextSize = 16
Instance.new("UICorner", SizeValue).CornerRadius = UDim.new(0, 4)

local SizePlus = Instance.new("TextButton", SizeRow)
SizePlus.Size = UDim2.new(0, 55, 1, 0)
SizePlus.Position = UDim2.new(1, -55, 0, 0)
SizePlus.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
SizePlus.Text = "+ MAIOR"
SizePlus.TextColor3 = Color3.fromRGB(255, 255, 255)
SizePlus.Font = Enum.Font.SourceSansBold
SizePlus.TextSize = 12
Instance.new("UICorner", SizePlus).CornerRadius = UDim.new(0, 4)

local DamageDetectBtn = MakeBtn("DETECTAR TIRO TOMADO: ON", 1215, Color3.fromRGB(50, 200, 50))
MakeLabel("Tempo Rastreio:", 1255, 130) local DamageTimeBox = MakeBox(1255, Config.DamageThreatTime)
MakeLabel("Hole.Rad:", 1295, 60) local HoleRadBox = MakeBox(1295, Config.BulletHoleRadius)
HoleRadBox.Position = UDim2.new(0, 80, 0, 1295)
MakeLabel("Hole.Shooter:", 1295, 90) local HoleShooterBox = MakeBox(1295, Config.BulletHoleShooterDist)
HoleShooterBox.Position = UDim2.new(0, 170, 0, 1295)
MakeLabel("Snd.Rad:", 1335, 60) local SndRadBox = MakeBox(1335, Config.SoundRadius)
SndRadBox.Position = UDim2.new(0, 80, 0, 1335)
MakeLabel("Snd.Shooter:", 1335, 90) local SndShooterBox = MakeBox(1335, Config.SoundShooterDist)
SndShooterBox.Position = UDim2.new(0, 170, 0, 1335)

local ArmedLockBtn = MakeBtn("TRAVAR SÓ ARMADOS: OFF", 1375, Color3.fromRGB(200, 50, 50))
local ArmedLabelBtn = MakeBtn("MOSTRAR 'ARMADO': ON", 1415, Color3.fromRGB(50, 200, 50))
MakeLabel("Tempo Retorno (s):", 1455, 130) local ReleaseTimeBox = MakeBox(1455, Config.ManualReleaseTime)

local TracerBtn = MakeBtn("LINHAS NOS PÉS: " .. (Config.TracerEnabled and "ON" or "OFF"), 1495, Config.TracerEnabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50))
MakeLabel("Dist. Linha:", 1535, 130) local TracerDistBox = MakeBox(1535, Config.TracerMaxDistance)

-- ======================================================
-- BOTÕES FLUTUANTES CADEADO / AUTO PROMPT
-- ======================================================
local ScreenLockBtn = Instance.new("TextButton", ScreenGui)
ScreenLockBtn.Size = UDim2.new(0, 45, 0, 45)
ScreenLockBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
ScreenLockBtn.BackgroundTransparency = 0.3
ScreenLockBtn.Text = "🔓"
ScreenLockBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
ScreenLockBtn.TextSize = 22
ScreenLockBtn.Font = Enum.Font.SourceSansBold
ScreenLockBtn.Visible = Config.LockScreenEnabled
ScreenLockBtn.Position = UDim2.new(Config.LockBtnX, 0, Config.LockBtnY, 0)
Instance.new("UICorner", ScreenLockBtn).CornerRadius = UDim.new(1, 0)
Instance.new("UIStroke", ScreenLockBtn).Thickness = 2

local isScreenLocked = false

local AutoPromptBtn = Instance.new("TextButton", ScreenGui)
AutoPromptBtn.Size = UDim2.new(0, 45, 0, 45)
AutoPromptBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
AutoPromptBtn.BackgroundTransparency = 0.3
AutoPromptBtn.Text = "⚡ OFF"
AutoPromptBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
AutoPromptBtn.TextSize = 11
AutoPromptBtn.Font = Enum.Font.SourceSansBold
AutoPromptBtn.Visible = Config.AutoPromptEnabled
AutoPromptBtn.Position = UDim2.new(Config.PromptBtnX, 0, Config.PromptBtnY, 0)
Instance.new("UICorner", AutoPromptBtn).CornerRadius = UDim.new(1, 0)
Instance.new("UIStroke", AutoPromptBtn).Thickness = 2

local isAutoPromptActive = false

local TargetInfo = Instance.new("TextLabel", ScreenGui)
TargetInfo.Size = UDim2.new(0, 250, 0, 30)
TargetInfo.Position = UDim2.new(0.5, -125, 0, 10)
TargetInfo.BackgroundTransparency = 0.5
TargetInfo.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
TargetInfo.TextColor3 = Color3.fromRGB(0, 255, 0)
TargetInfo.Font = Enum.Font.SourceSansBold
TargetInfo.TextSize = 14
TargetInfo.Text = "Procurando Alvo..."
TargetInfo.ZIndex = 10

-- ======================================================
-- TAMANHO
-- ======================================================
local OriginalHipHeight = nil
local function ApplySizeBoost()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end
    if not Config.SizeBoostEnabled then
        if hum.RigType == Enum.HumanoidRigType.R15 then
            pcall(function()
                if hum.BodyHeightScale ~= 1 then hum.BodyHeightScale = 1 end
                if hum.BodyWidthScale ~= 1 then hum.BodyWidthScale = 1 end
                if hum.BodyDepthScale ~= 1 then hum.BodyDepthScale = 1 end
                if hum.HeadScale ~= 1 then hum.HeadScale = 1 end
            end)
        end
        if OriginalHipHeight then
            pcall(function() if hum.HipHeight ~= OriginalHipHeight then hum.HipHeight = OriginalHipHeight end end)
        end
        return
    end
    if not OriginalHipHeight then OriginalHipHeight = hum.HipHeight end
    local scale = Config.SizeBoost
    local expectedHip = OriginalHipHeight + (scale - 1) * 3
    if hum.RigType == Enum.HumanoidRigType.R15 then
        pcall(function()
            if hum.BodyHeightScale ~= scale then hum.BodyHeightScale = scale end
            if hum.BodyWidthScale ~= scale then hum.BodyWidthScale = scale end
            if hum.BodyDepthScale ~= scale then hum.BodyDepthScale = scale end
            local hs = math.min(scale, 1.5)
            if hum.HeadScale ~= hs then hum.HeadScale = hs end
        end)
    end
    pcall(function() if hum.HipHeight ~= expectedHip then hum.HipHeight = expectedHip end end)
end

-- ======================================================
-- CÂMERA
-- ======================================================
local cameraConns = {}
local propConns = {}
local lastWasInVehicle = false

local function IsInVehicle()
    local char = LocalPlayer.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    if hum.SeatPart ~= nil then return true end
    if Camera and Camera.CameraSubject and Camera.CameraSubject ~= hum then
        local cs = Camera.CameraSubject
        if cs:IsA("VehicleSeat") or cs:IsA("Seat") then return true end
    end
    return false
end

local function GetEffectiveDistance()
    local t = math.clamp(Config.CameraDistance or 80, 1, 100)
    return math.max(1, 51 - t * 0.5)
end

local function forceThirdPerson()
    if RobloxMenuOpen then return end
    Camera = workspace.CurrentCamera
    if not Camera then return end
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum or hum.Health <= 0 then return end
    if IsInVehicle() then
        if hum.CameraOffset ~= Vector3.new(0, 0, 0) then
            pcall(function() hum.CameraOffset = Vector3.new(0, 0, 0) end)
        end
        lastWasInVehicle = true
        return
    end
    if lastWasInVehicle then
        lastWasInVehicle = false
        pcall(function() hum.CameraOffset = Vector3.new(0, 0, 0) end)
    end
    pcall(function()
        if Config.CameraLocked then
            local dist = GetEffectiveDistance()
            if LocalPlayer.CameraMinZoomDistance ~= dist then LocalPlayer.CameraMinZoomDistance = dist end
            if LocalPlayer.CameraMaxZoomDistance ~= dist then LocalPlayer.CameraMaxZoomDistance = dist end
        else
            if LocalPlayer.CameraMinZoomDistance > 0.6 then LocalPlayer.CameraMinZoomDistance = 0.5 end
            if LocalPlayer.CameraMaxZoomDistance < 128 then LocalPlayer.CameraMaxZoomDistance = 128 end
        end
        if LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then LocalPlayer.CameraMode = Enum.CameraMode.Classic end
        if Camera.CameraType ~= Enum.CameraType.Custom then Camera.CameraType = Enum.CameraType.Custom end
        if Camera.CameraSubject ~= hum then Camera.CameraSubject = hum end
        local yOffset = Config.RaiseCamera and Config.CameraRaiseOffset or 0
        local off = Vector3.new(Config.CameraOffsetRight, yOffset, 0)
        if hum.CameraOffset ~= off then hum.CameraOffset = off end
    end)
end

local function startCameraForce()
    forceThirdPerson()
    for _, c in ipairs(cameraConns) do pcall(function() c:Disconnect() end) end
    cameraConns = {}
    table.insert(cameraConns, RunService.Stepped:Connect(forceThirdPerson))
    table.insert(cameraConns, RunService.Heartbeat:Connect(forceThirdPerson))
    for _, c in ipairs(propConns) do pcall(function() c:Disconnect() end) end
    propConns = {}
    table.insert(propConns, LocalPlayer:GetPropertyChangedSignal("CameraMode"):Connect(forceThirdPerson))
    table.insert(propConns, LocalPlayer:GetPropertyChangedSignal("CameraMinZoomDistance"):Connect(forceThirdPerson))
    table.insert(propConns, LocalPlayer:GetPropertyChangedSignal("CameraMaxZoomDistance"):Connect(forceThirdPerson))
    table.insert(propConns, Camera:GetPropertyChangedSignal("CameraType"):Connect(forceThirdPerson))
    table.insert(propConns, Camera:GetPropertyChangedSignal("CameraSubject"):Connect(forceThirdPerson))
end

local function stopCameraForce()
    for _, c in ipairs(cameraConns) do pcall(function() c:Disconnect() end) end
    for _, c in ipairs(propConns) do pcall(function() c:Disconnect() end) end
    cameraConns = {}
    propConns = {}
    lastWasInVehicle = false
    local c = LocalPlayer.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    if h then pcall(function() h.CameraOffset = Vector3.new(0, 0, 0) end) end
end

-- ======================================================
-- LINHAS NOS PÉS (TRACERS BRANCOS E GROSSOS)
-- ======================================================
local TracerFolder = Instance.new("Folder")
TracerFolder.Name = "FeetTracersFolder"
TracerFolder.Parent = workspace

local TracerLines = {}

local function RemoveTracer(player)
    local line = TracerLines[player]
    if line then
        pcall(function() line:Destroy() end)
        TracerLines[player] = nil
    end
end

local function ClearAllTracers()
    for p in pairs(TracerLines) do
        RemoveTracer(p)
    end
end

local function GetOrCreateTracer(player)
    local line = TracerLines[player]
    if line and line.Parent then return line end
    local part = Instance.new("Part")
    part.Name = "Tracer_" .. tostring(player.UserId)
    part.Material = Enum.Material.Neon
    part.Color = Color3.fromRGB(255, 255, 255)
    part.Anchored = true
    part.CanCollide = false
    part.CanTouch = false
    part.CanQuery = false
    part.CastShadow = false
    part.Transparency = 0
    part.Size = Vector3.new(0.22, 0.22, 1)
    part.Parent = TracerFolder
    TracerLines[player] = part
    return part
end

local function GetFeetPosition(char)
    if not char then return nil end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hrp then
        local drop = (hum and hum.HipHeight and hum.HipHeight > 0) and (hum.HipHeight + 1.2) or 3.0
        return hrp.Position - Vector3.new(0, drop, 0)
    end
    local foot = char:FindFirstChild("LeftFoot") or char:FindFirstChild("RightFoot") or char:FindFirstChild("Left Leg") or char:FindFirstChild("Right Leg")
    if foot and foot:IsA("BasePart") then
        return foot.Position - Vector3.new(0, foot.Size.Y * 0.5, 0)
    end
    return nil
end

local function UpdateFeetTracers()
    if not Config.TracerEnabled or RobloxMenuOpen then
        if next(TracerLines) then ClearAllTracers() end
        return
    end

    local myChar = LocalPlayer.Character
    local myFeet = GetFeetPosition(myChar)
    if not myFeet then
        if next(TracerLines) then ClearAllTracers() end
        return
    end

    local maxDist = tonumber(Config.TracerMaxDistance) or 500
    local activePlayers = {}

    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local char = p.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local theirFeet = GetFeetPosition(char)
            local isFriend = IsRobloxFriend(p)
            local inSafe = IsInSafeZone(p)

            if char and hum and hum.Health > 0 and theirFeet and not isFriend and not inSafe then
                local dist = (theirFeet - myFeet).Magnitude
                if dist <= maxDist and dist > 0.05 then
                    activePlayers[p] = true
                    local line = GetOrCreateTracer(p)
                    line.Size = Vector3.new(0.22, 0.22, dist)
                    line.CFrame = CFrame.lookAt(myFeet, theirFeet) * CFrame.new(0, 0, -dist * 0.5)
                    line.Color = Color3.fromRGB(255, 255, 255)
                    line.Material = Enum.Material.Neon
                    line.Transparency = 0
                else
                    RemoveTracer(p)
                end
            else
                RemoveTracer(p)
            end
        end
    end

    for p in pairs(TracerLines) do
        if not activePlayers[p] then
            RemoveTracer(p)
        end
    end
end

-- ======================================================
-- BARRA VIDA / KILL / ESP / AMIGOS / VISIBILIDADE (GRADES & CARROS)
-- ======================================================
local HealthBars = {}
local HealthVisibilityCache = {}
local HEALTH_VIS_TTL = 0.08

local FENCE_KEYWORDS = {
    "grade", "grades", "fence", "fences", "cerca", "alambrado",
    "barra", "barras", "bars", "rail", "railing", "corrimao", "corrimão", "portao", "portão"
}

local VEHICLE_KEYWORDS = {
    "car", "carro", "carros", "vehicle", "vehicles", "veiculo", "veículos",
    "moto", "motos", "bike", "caminhao", "caminhão", "truck", "van", "bus", "onibus",
    "chassis", "wheel", "roda", "rodas", "bodykit", "lataria"
}

local function NameHasAny(str, list)
    if not str or str == "" then return false end
    local lower = string.lower(str)
    for _, kw in ipairs(list) do
        if string.find(lower, kw, 1, true) then
            return true
        end
    end
    return false
end

local function GetPlayerVehicleRoot(player)
    if not player or not player.Character then return nil end
    local hum = player.Character:FindFirstChildOfClass("Humanoid")
    local seat = hum and hum.SeatPart
    if seat and seat:IsA("BasePart") then
        local node = seat.Parent
        local depth = 0
        while node and depth < 8 and node ~= workspace do
            if node:IsA("Model") or node:IsA("Folder") then
                return node
            end
            node = node.Parent
            depth = depth + 1
        end
        return seat.Parent
    end
    return nil
end

local function IsPlayerInVehicle(player)
    return GetPlayerVehicleRoot(player) ~= nil
end

local function IsFencePart(inst)
    if not inst or not inst:IsA("BasePart") then return false end
    if NameHasAny(inst.Name, FENCE_KEYWORDS) then
        return true
    end
    local node = inst.Parent
    local depth = 0
    while node and depth < 8 and node ~= workspace do
        if (node:IsA("Model") or node:IsA("Folder")) and NameHasAny(node.Name, FENCE_KEYWORDS) then
            return true
        end
        node = node.Parent
        depth = depth + 1
    end
    return false
end

local function IsVehiclePart(inst)
    if not inst or not inst:IsA("BasePart") then return false end
    if NameHasAny(inst.Name, VEHICLE_KEYWORDS) then
        return true
    end
    local node = inst.Parent
    local depth = 0
    while node and depth < 8 and node ~= workspace do
        if node:IsA("VehicleSeat") then
            return true
        end
        if node:IsA("Model") then
            if node:FindFirstChildWhichIsA("VehicleSeat", true) then
                return true
            end
            if NameHasAny(node.Name, VEHICLE_KEYWORDS) then
                return true
            end
        elseif node:IsA("Folder") then
            if NameHasAny(node.Name, VEHICLE_KEYWORDS) then
                return true
            end
        end
        node = node.Parent
        depth = depth + 1
    end
    return false
end

local function IsPointVisible(origin, targetPos, targetChar, targetPlayer)
    if not origin or not targetPos then return false end
    local dir = targetPos - origin
    local dist = dir.Magnitude
    if dist <= 0.05 then return true end

    local targetVehicle = targetPlayer and GetPlayerVehicleRoot(targetPlayer) or nil

    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local ignoreList = {}
    if LocalPlayer.Character then table.insert(ignoreList, LocalPlayer.Character) end
    if targetChar then table.insert(ignoreList, targetChar) end
    if TracerFolder then table.insert(ignoreList, TracerFolder) end
    rp.FilterDescendantsInstances = ignoreList
    rp.IgnoreWater = true

    local currentOrigin = origin
    local remainingDist = dist
    local steps = 0

    while remainingDist > 0.05 and steps < 8 do
        steps = steps + 1
        local stepDir = (targetPos - currentOrigin)
        local stepDist = stepDir.Magnitude
        if stepDist <= 0.05 then return true end

        local result = workspace:Raycast(currentOrigin, stepDir, rp)
        if not result then
            return true
        end

        local hit = result.Instance
        if not hit or not hit:IsA("BasePart") then
            return false
        end

        if IsFencePart(hit) then
            return false
        end

        if targetVehicle and hit:IsDescendantOf(targetVehicle) then
            table.insert(ignoreList, hit)
            rp.FilterDescendantsInstances = ignoreList
            currentOrigin = result.Position + stepDir.Unit * 0.05
            remainingDist = (targetPos - currentOrigin).Magnitude
        elseif IsVehiclePart(hit) then
            return false
        else
            local isPureGlassOrEffect = (not hit.CanCollide) and (hit.Transparency >= 0.92)
                and (not string.find(string.lower(hit.Name), "wall"))
                and (not string.find(string.lower(hit.Name), "parede"))

            if isPureGlassOrEffect then
                table.insert(ignoreList, hit)
                rp.FilterDescendantsInstances = ignoreList
                currentOrigin = result.Position + stepDir.Unit * 0.05
                remainingDist = (targetPos - currentOrigin).Magnitude
            else
                return false
            end
        end
    end

    return false
end

local function IsHeadVisible(player)
    Camera = workspace.CurrentCamera
    if not Camera then return false end
    local char = player.Character
    local head = char and char:FindFirstChild("Head")
    if not char or not head then return false end
    local cache = HealthVisibilityCache[player]
    if cache and tick() - cache.time < HEALTH_VIS_TTL then return cache.visible end
    local visible = IsPointVisible(Camera.CFrame.Position, head.Position, char, player)
    HealthVisibilityCache[player] = { visible = visible, time = tick() }
    return visible
end

local function GetHealthBar(player)
    local data = HealthBars[player]
    if data and data.gui and data.gui.Parent then return data end
    local bgui = Instance.new("BillboardGui", ScreenGui)
    bgui.Name = "hp_" .. tostring(player.UserId)
    bgui.Size = UDim2.new(0, 32, 0, 4)
    bgui.StudsOffset = Vector3.new(0, Config.HealthBarHeight, 0)
    bgui.AlwaysOnTop = true
    bgui.MaxDistance = math.huge
    bgui.LightInfluence = 0
    bgui.ResetOnSpawn = false
    bgui.Enabled = false
    local bg = Instance.new("Frame", bgui)
    bg.Size = UDim2.new(1, 0, 1, 0)
    bg.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    bg.BorderSizePixel = 0
    Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 2)
    local st = Instance.new("UIStroke", bg)
    st.Thickness = 1
    st.Color = Color3.fromRGB(0, 0, 0)
    local hp = Instance.new("Frame", bg)
    hp.Name = "HP"
    hp.Size = UDim2.new(1, 0, 1, 0)
    hp.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
    hp.BorderSizePixel = 0
    Instance.new("UICorner", hp).CornerRadius = UDim.new(0, 2)
    HealthBars[player] = { gui = bgui, hp = hp }
    return HealthBars[player]
end

local function UpdateHealthBar(player)
    if player == LocalPlayer then return end
    local data = HealthBars[player]
    if not Config.ShowHealth then
        if data and data.gui then data.gui.Enabled = false end
        return
    end
    local char = player.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    local head = char and char:FindFirstChild("Head")
    if not hum or not head or hum.Health <= 0 or not IsHeadVisible(player) then
        if data and data.gui then data.gui.Enabled = false end
        return
    end
    data = data or GetHealthBar(player)
    if data.gui.Adornee ~= head then data.gui.Adornee = head end
    data.gui.StudsOffset = Vector3.new(0, Config.HealthBarHeight, 0)
    data.gui.Enabled = true
    local pct = math.clamp(hum.Health / math.max(hum.MaxHealth, 1), 0, 1)
    data.hp.Size = UDim2.new(pct, 0, 1, 0)
    data.hp.BackgroundColor3 = pct > 0.5 and Color3.fromRGB(0, 255, 0) or (pct > 0.25 and Color3.fromRGB(255, 200, 0) or Color3.fromRGB(255, 30, 30))
end

local KILL_COLORS = {
    Color3.fromRGB(0, 255, 100), Color3.fromRGB(80, 180, 255), Color3.fromRGB(255, 220, 50),
    Color3.fromRGB(255, 100, 220), Color3.fromRGB(255, 140, 50), Color3.fromRGB(100, 255, 255)
}
local function GetPlayerKillColor(p) return KILL_COLORS[(p.UserId % #KILL_COLORS) + 1] end
local KillDiff = {}
local KillBGUIs = {}

local function UpdateKillDisplay(player)
    if player == LocalPlayer then return end
    local count = KillDiff[player] or 0
    if count <= 0 or not Config.ShowKillCounter then
        if KillBGUIs[player] then KillBGUIs[player].Enabled = false end
        return
    end
    local char = player.Character
    local head = char and char:FindFirstChild("Head")
    if not head then
        if KillBGUIs[player] then KillBGUIs[player].Enabled = false end
        return
    end
    local bgui = KillBGUIs[player]
    if not bgui or not bgui.Parent then
        bgui = Instance.new("BillboardGui", ScreenGui)
        bgui.Name = "kill_" .. tostring(player.UserId)
        bgui.AlwaysOnTop = true
        bgui.MaxDistance = math.huge
        bgui.LightInfluence = 0
        bgui.ResetOnSpawn = false
        bgui.StudsOffset = Vector3.new(0, Config.HealthBarHeight + 1.2, 0)
        local lbl = Instance.new("TextLabel", bgui)
        lbl.Name = "Count"
        lbl.Size = UDim2.new(1, 0, 1, 0)
        lbl.BackgroundTransparency = 1
        lbl.TextStrokeTransparency = 0
        lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
        lbl.Font = Enum.Font.SourceSansBold
        lbl.TextSize = 11
        lbl.Text = "x"
        KillBGUIs[player] = bgui
    end
    bgui.StudsOffset = Vector3.new(0, Config.HealthBarHeight + 1.2, 0)
    local txt = ""
    for i = 1, count do
        if i > 1 then txt = txt .. " " end
        txt = txt .. "x"
    end
    bgui.Count.Text = txt
    bgui.Count.TextColor3 = GetPlayerKillColor(player)
    bgui.Size = UDim2.new(0, math.max(14, count * 10 + 4), 0, 12)
    bgui.Adornee = head
    bgui.Enabled = true
end

local function HookLocalDeath(char)
    task.spawn(function()
        local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
        if not hum then return end
        hum.Died:Connect(function()
            local creator = hum:FindFirstChild("creator")
            if creator and creator.Value and creator.Value:IsA("Player") then
                local killer = creator.Value
                if killer ~= LocalPlayer then
                    KillDiff[killer] = (KillDiff[killer] or 0) + 1
                    task.wait(0.3)
                    UpdateKillDisplay(killer)
                end
            end
        end)
    end)
end
if LocalPlayer.Character then HookLocalDeath(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(HookLocalDeath)

local function HookEnemyDeath(player)
    if player == LocalPlayer then return end
    local function attach(char)
        task.spawn(function()
            local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
            if not hum then return end
            hum.Died:Connect(function()
                local creator = hum:FindFirstChild("creator")
                if creator and creator.Value == LocalPlayer then
                    local cur = KillDiff[player] or 0
                    if cur > 0 then
                        KillDiff[player] = cur - 1
                        UpdateKillDisplay(player)
                    end
                end
            end)
        end)
    end
    if player.Character then attach(player.Character) end
    player.CharacterAdded:Connect(attach)
end

local ESPHighlights = {}
local EnemyPlusFrames = {}

local function RemoveESP(player)
    if ESPHighlights[player] then ESPHighlights[player]:Destroy() ESPHighlights[player] = nil end
    if EnemyPlusFrames[player] then EnemyPlusFrames[player]:Destroy() EnemyPlusFrames[player] = nil end
end

local function ApplyESP(player)
    if not player or player == LocalPlayer then return end
    if IsRobloxFriend(player) then RemoveESP(player) return end
    local char = player.Character
    if not char or not char:FindFirstChildOfClass("Humanoid") then RemoveESP(player) return end
    if not ESPHighlights[player] or ESPHighlights[player].Adornee ~= char then
        RemoveESP(player)
        local hl = Instance.new("Highlight", ScreenGui)
        hl.Name = "hl"
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.55
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Adornee = char
        ESPHighlights[player] = hl
    end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart")
    if torso and hum then
        if not EnemyPlusFrames[player] or EnemyPlusFrames[player].Adornee ~= torso then
            if EnemyPlusFrames[player] then EnemyPlusFrames[player]:Destroy() end
            local bgui = Instance.new("BillboardGui", ScreenGui)
            bgui.Name = "plus_" .. tostring(player.UserId)
            bgui.Size = UDim2.new(0, 15, 0, 15)
            bgui.StudsOffset = Vector3.new(0, -1, 0)
            bgui.AlwaysOnTop = true
            bgui.MaxDistance = math.huge
            bgui.LightInfluence = 0
            bgui.ResetOnSpawn = false
            local lbl = Instance.new("TextLabel", bgui)
            lbl.Name = "PlusLabel"
            lbl.Size = UDim2.new(1, 0, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.Text = "+"
            lbl.Font = Enum.Font.SourceSansBold
            lbl.TextScaled = true
            lbl.TextStrokeTransparency = 0
            lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            bgui.Adornee = torso
            bgui.Enabled = true
            EnemyPlusFrames[player] = bgui
        end
        local inSafe = IsInSafeZone(player)
        local plusLbl = EnemyPlusFrames[player]:FindFirstChild("PlusLabel")
        local hl = ESPHighlights[player]
        if inSafe then
            if hl then hl.FillColor = Color3.fromRGB(0, 255, 0) end
            if plusLbl then plusLbl.TextColor3 = Color3.fromRGB(0, 255, 0) end
        else
            if hl then hl.FillColor = Color3.fromRGB(255, 30, 30) end
            if plusLbl then plusLbl.TextColor3 = hum.Health > 0 and Color3.fromRGB(255, 0, 0) or Color3.fromRGB(255, 165, 0) end
        end
    end
end

local function ClearAllESP()
    for _, hl in pairs(ESPHighlights) do if hl then hl:Destroy() end end
    ESPHighlights = {}
    for _, plus in pairs(EnemyPlusFrames) do if plus then plus:Destroy() end end
    EnemyPlusFrames = {}
end

local function RefreshAllESP()
    if not Config.ESPAllPlayers then ClearAllESP() return end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then ApplyESP(p) end
    end
end

local AFrames = {}
local function CreateAFrame(player)
    local bgui = Instance.new("BillboardGui", ScreenGui)
    bgui.Name = "fm_" .. tostring(player.UserId)
    bgui.Size = UDim2.new(0, 22, 0, 22)
    bgui.StudsOffset = Vector3.new(0, Config.HealthBarHeight + 0.6, 0)
    bgui.AlwaysOnTop = true
    bgui.MaxDistance = math.huge
    bgui.LightInfluence = 0
    bgui.ResetOnSpawn = false
    local frame = Instance.new("Frame", bgui)
    frame.Name = "BadgeFrame"
    frame.Size = UDim2.new(1, 0, 1, 0)
    frame.BackgroundColor3 = Color3.fromRGB(0, 220, 0)
    frame.BorderSizePixel = 0
    Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 6)
    local st = Instance.new("UIStroke", frame)
    st.Name = "BadgeStroke"
    st.Thickness = 2
    st.Color = Color3.fromRGB(0, 90, 0)
    local lbl = Instance.new("TextLabel", frame)
    lbl.Name = "BadgeLabel"
    lbl.Size = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = "A"
    lbl.TextColor3 = Color3.fromRGB(0, 0, 0)
    lbl.Font = Enum.Font.SourceSansBold
    lbl.TextScaled = true
    AFrames[player] = bgui
    return bgui
end

local function UpdateFriendMarkers()
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer then
            local isFriend = IsRobloxFriend(player)
            local char = player.Character
            local head = char and char:FindFirstChild("Head")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if isFriend and Config.ShowFriendMarker and head and hum then
                local bgui = AFrames[player] or CreateAFrame(player)
                if bgui.Adornee ~= head then bgui.Adornee = head end
                bgui.StudsOffset = Vector3.new(0, Config.HealthBarHeight + 0.6, 0)
                local frame = bgui:FindFirstChild("BadgeFrame")
                local st = frame and frame:FindFirstChild("BadgeStroke")
                local isDead = hum.Health <= 0
                if frame then
                    frame.BackgroundColor3 = isDead and Color3.fromRGB(255, 140, 0) or Color3.fromRGB(0, 220, 0)
                end
                if st then
                    st.Color = isDead and Color3.fromRGB(130, 55, 0) or Color3.fromRGB(0, 90, 0)
                end
                bgui.Enabled = true
            elseif AFrames[player] then
                AFrames[player].Enabled = false
            end
        end
    end
    for p, bgui in pairs(AFrames) do
        if not p.Parent then bgui:Destroy() AFrames[p] = nil end
    end
end

local function HookPlayer(player)
    if player == LocalPlayer then return end
    HookEnemyDeath(player)
    player.CharacterAdded:Connect(function()
        task.wait(0.15)
        if Config.ESPAllPlayers then ApplyESP(player) end
        UpdateFriendMarkers()
        UpdateKillDisplay(player)
    end)
    if Config.ESPAllPlayers then ApplyESP(player) end
    UpdateFriendMarkers()
    UpdateKillDisplay(player)
end

for _, p in ipairs(Players:GetPlayers()) do HookPlayer(p) end
Players.PlayerAdded:Connect(function(player)
    HookPlayer(player)
    task.wait(0.5)
    if Config.ESPAllPlayers then ApplyESP(player) end
    UpdateFriendMarkers()
    UpdateKillDisplay(player)
end)

-- ======================================================
-- LISTA DE ALVOS
-- ======================================================
local ListFrame = Instance.new("Frame", ScreenGui)
ListFrame.Size = UDim2.new(0, 250, 0, 400)
ListFrame.Position = UDim2.new(0.5, 130, 0.5, -200)
ListFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
ListFrame.BorderSizePixel = 0
ListFrame.Active = true
ListFrame.Draggable = true
ListFrame.Visible = false
ListFrame.ZIndex = 50

local LT = Instance.new("TextLabel", ListFrame)
LT.Size = UDim2.new(1, 0, 0, 30)
LT.BackgroundColor3 = Color3.fromRGB(150, 50, 200)
LT.Text = "Gerenciar Alvos"
LT.TextColor3 = Color3.fromRGB(255, 255, 255)
LT.Font = Enum.Font.SourceSansBold
LT.TextSize = 16
LT.ZIndex = 51

local LS2 = Instance.new("ScrollingFrame", ListFrame)
LS2.Size = UDim2.new(1, -10, 1, -40)
LS2.Position = UDim2.new(0, 5, 0, 35)
LS2.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
LS2.BorderSizePixel = 0
LS2.ScrollBarThickness = 6
LS2.ZIndex = 51
local LL = Instance.new("UIListLayout", LS2)
LL.SortOrder = Enum.SortOrder.Name
LL.Padding = UDim.new(0, 4)

local function UpdateTargetList()
    for _, c in ipairs(LS2:GetChildren()) do
        if c:IsA("TextButton") or c:IsA("TextLabel") then c:Destroy() end
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local isT = MyTeamIDs[tostring(p.UserId)] or IsRobloxFriend(p)
            local row = Instance.new("TextButton", LS2)
            row.Size = UDim2.new(1, 0, 0, 30)
            row.BackgroundColor3 = isT and Color3.fromRGB(0, 100, 200) or Color3.fromRGB(200, 50, 50)
            row.Text = ""
            row.ZIndex = 52
            local nl = Instance.new("TextLabel", row)
            nl.Size = UDim2.new(1, -50, 1, 0)
            nl.Position = UDim2.new(0, 5, 0, 0)
            nl.BackgroundTransparency = 1
            nl.Text = p.Name
            nl.TextColor3 = Color3.fromRGB(255, 255, 255)
            nl.TextXAlignment = Enum.TextXAlignment.Left
            nl.Font = Enum.Font.SourceSansBold
            nl.TextSize = 14
            nl.ZIndex = 53
            local tb = Instance.new("TextButton", row)
            tb.Size = UDim2.new(0, 40, 0, 20)
            tb.Position = UDim2.new(1, -45, 0.5, -10)
            tb.BackgroundColor3 = BlockedPlayers[p] and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
            tb.Text = BlockedPlayers[p] and "ON" or "OFF"
            tb.TextColor3 = Color3.fromRGB(255, 255, 255)
            tb.Font = Enum.Font.SourceSansBold
            tb.TextSize = 12
            tb.ZIndex = 54
            tb.MouseButton1Click:Connect(function()
                BlockedPlayers[p] = not BlockedPlayers[p]
                tb.Text = BlockedPlayers[p] and "ON" or "OFF"
                tb.BackgroundColor3 = BlockedPlayers[p] and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
            end)
        end
    end
    LS2.CanvasSize = UDim2.new(0, 0, 0, LL.AbsoluteContentSize.Y + 10)
end

local function UpdateTeamCache()
    MyTeamIDs = {}
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    local hud = pg:FindFirstChild("GTA_CleanStats_HUD")
    if not hud then return end
    local isBlue = false
    for _, o in ipairs(hud:GetDescendants()) do
        if o:IsA("TextLabel") then
            local t = o.Text
            if t == "BLUE TEAM" then isBlue = true
            elseif t == "RED TEAM" then isBlue = false
            elseif isBlue and string.match(t, "^%d+$") and string.len(t) > 3 then MyTeamIDs[t] = true end
        end
    end
end

local function IsPlayerMyTeammate(tp)
    if tp == LocalPlayer then return true end
    if BlockedPlayers[tp] then return true end
    if not Config.IgnoreTeam then return false end
    if IsRobloxFriend(tp) then return true end
    if MyTeamIDs[tostring(tp.UserId)] then return true end
    return false
end

-- ======================================================
-- CÍRCULO AZUL (FOV_STICKY) DESGRUDA AO GIRAR TELA E SAIR DO CÍRCULO
-- ======================================================
local DamageThreats = {}
local CurrentTarget = nil
local ManualRelease = {}
local activeTouch = nil
local lastAimAppliedLook = nil

local function IsManuallyReleased(p)
    local until_t = ManualRelease[p]
    if until_t and tick() < until_t then return true end
    return false
end

local function ReleaseTargetNow(p)
    if not p then return end
    ManualRelease[p] = tick() + (Config.ManualReleaseTime or 2.0)
    DamageThreats[p] = nil
    if CurrentTarget == p then
        CurrentTarget = nil
    end
    lastAimAppliedLook = nil
end

UserInputService.InputBegan:Connect(function(i, gp)
    if RobloxMenuOpen then return end
    if i.UserInputType == Enum.UserInputType.MouseButton1 then
        if not gp then
            lastInputPosition = i.Position
            isRotatingScreen = true
        end
    elseif i.UserInputType == Enum.UserInputType.Touch then
        if not gp or (Camera and i.Position.X > (Camera.ViewportSize.X * 0.35)) then
            activeTouch = i
            lastInputPosition = i.Position
        end
    end
end)

UserInputService.InputChanged:Connect(function(i, gp)
    if RobloxMenuOpen then return end
    if i.UserInputType == Enum.UserInputType.MouseMovement then
        if lastInputPosition and (lastInputPosition.Y - i.Position.Y) > 15 then
            isAimingHead = true
            headshotTimer = tick() + Config.HeadDelay
        end
        lastInputPosition = i.Position
        if i.Delta and i.Delta.Magnitude > 0.25 then
            isRotatingScreen = true
        end
    elseif i.UserInputType == Enum.UserInputType.Touch and (i == activeTouch or activeTouch == nil) then
        if lastInputPosition then
            local delta = i.Position - lastInputPosition
            if (-delta.Y) > 15 then
                isAimingHead = true
                headshotTimer = tick() + Config.HeadDelay
            end
            if delta.Magnitude > 3 then
                isRotatingScreen = true
            end
        end
        lastInputPosition = i.Position
    end
end)

UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        if i == activeTouch or i.UserInputType == Enum.UserInputType.MouseButton1 then
            activeTouch = nil
            lastInputPosition = nil
            isAimingHead = false
            isRotatingScreen = false
        end
    end
end)

local TargetHighlight = Instance.new("Highlight", ScreenGui)
TargetHighlight.Name = "hl_target"
TargetHighlight.FillColor = Color3.fromRGB(255, 30, 30)
TargetHighlight.FillTransparency = 0.55
TargetHighlight.OutlineColor = Color3.fromRGB(255, 255, 255)
TargetHighlight.OutlineTransparency = 0
TargetHighlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop

-- ======================================================
-- UTILITÁRIOS DE MIRA E VISIBILIDADE
-- ======================================================
local function IsVisible(part)
    Camera = workspace.CurrentCamera
    if not part or not Camera then return false end
    local char = part.Parent
    if char and not char:IsA("Model") then
        char = char:FindFirstAncestorOfClass("Model")
    end
    local ownerPlayer = char and Players:GetPlayerFromCharacter(char) or nil
    return IsPointVisible(Camera.CFrame.Position, part.Position, char, ownerPlayer)
end

local function IsPlayerClearlyVisible(p)
    Camera = workspace.CurrentCamera
    if not p or not p.Character or not Camera then return false end
    local char = p.Character
    local camPos = Camera.CFrame.Position

    if IsPlayerInVehicle(p) then
        return true
    end

    local primaryPart = char:FindFirstChild(Config.AimPart)
        or char:FindFirstChild("Head")
        or char:FindFirstChild("UpperTorso")
        or char:FindFirstChild("Torso")
        or char:FindFirstChild("HumanoidRootPart")

    if not primaryPart then return false end

    if IsPointVisible(camPos, primaryPart.Position, char, p) then
        return true
    end

    local root = char:FindFirstChild("HumanoidRootPart")
    if root and root ~= primaryPart then
        if IsPointVisible(camPos, root.Position, char, p) then
            return true
        end
    end

    return false
end

local function GetPlayerDistance3D(p)
    local mc = LocalPlayer.Character
    local tc = p and p.Character
    if not mc or not tc then return math.huge end
    local mh = mc:FindFirstChild("HumanoidRootPart")
    local th = tc:FindFirstChild("HumanoidRootPart") or tc:FindFirstChild(Config.AimPart)
    if not mh or not th then return math.huge end
    return (th.Position - mh.Position).Magnitude
end

local function IsTargetValid(p)
    if not p or not p.Character then return false end
    local h = p.Character:FindFirstChildOfClass("Humanoid")
    local part = p.Character:FindFirstChild(Config.AimPart) or p.Character:FindFirstChild("HumanoidRootPart") or p.Character:FindFirstChild("Head")
    if not h or h.Health <= 0 or not part then return false end
    if GetPlayerDistance3D(p) > Config.MaxDistance then return false end
    if IsInSafeZone(p) then return false end
    if IsPlayerMyTeammate(p) then return false end
    if Config.IgnoreWalls and not IsPlayerClearlyVisible(p) then return false end
    return true
end

local function IsArmedTargetValid(p)
    if not p or not p.Character then return false end
    local h = p.Character:FindFirstChildOfClass("Humanoid")
    local part = p.Character:FindFirstChild(Config.AimPart) or p.Character:FindFirstChild("HumanoidRootPart") or p.Character:FindFirstChild("Head")
    if not h or h.Health <= 0 or not part then return false end
    if GetPlayerDistance3D(p) > Config.MaxDistance then return false end
    if IsInSafeZone(p) then return false end
    if IsPlayerMyTeammate(p) then return false end
    if not HasWeaponInHand(p) then return false end
    if Config.IgnoreWalls and not IsPlayerClearlyVisible(p) then return false end
    return true
end

local function IsThreatTargetValid(p)
    if not p or not p.Character then return false end
    local h = p.Character:FindFirstChildOfClass("Humanoid")
    if not h or h.Health <= 0 then return false end
    if IsInSafeZone(p) then return false end
    if IsPlayerMyTeammate(p) then return false end
    local anyPart = p.Character:FindFirstChild(Config.AimPart)
        or p.Character:FindFirstChild("HumanoidRootPart")
        or p.Character:FindFirstChild("Head")
    if not anyPart then return false end
    if GetPlayerDistance3D(p) > (Config.ThreatMaxDistance or 1500) then return false end
    return true
end

local function IsThreatValid(p)
    if not p or not p.Character then return false end
    local h = p.Character:FindFirstChildOfClass("Humanoid")
    if not h or h.Health <= 0 then return false end
    if GetPlayerDistance3D(p) > 800 then return false end
    if IsInSafeZone(p) then return false end
    if IsPlayerMyTeammate(p) then return false end
    return true
end

local function GetStickyCircleStatus(p)
    Camera = workspace.CurrentCamera
    if not p or not p.Character or not Camera then return math.huge, false end
    local part = p.Character:FindFirstChild(Config.AimPart)
        or p.Character:FindFirstChild("Head")
        or p.Character:FindFirstChild("HumanoidRootPart")
    if not part then return math.huge, false end
    local sp, on = Camera:WorldToViewportPoint(part.Position)
    if not on then return math.huge, false end
    local c = Camera.ViewportSize / 2
    local distFromCenter = Vector2.new(sp.X - c.X, sp.Y - c.Y).Magnitude
    local stickyRadius = math.max(5, tonumber(Config.FOV_Sticky) or 45)
    return distFromCenter, (distFromCenter <= stickyRadius)
end

local function GetScreenDistanceToPlayer(p)
    Camera = workspace.CurrentCamera
    if not p or not p.Character or not Camera then return math.huge, false end
    local part = p.Character:FindFirstChild(Config.AimPart) or p.Character:FindFirstChild("HumanoidRootPart")
    if not part then return math.huge, false end
    local sp, on = Camera:WorldToViewportPoint(part.Position)
    if not on then return math.huge, false end
    local c = Camera.ViewportSize / 2
    local dx = math.abs(sp.X - c.X)
    local dy = math.abs(sp.Y - c.Y)
    if Config.FOVShape == "SQUARE" then
        local hw = math.max(10, tonumber(Config.FOVWidth) or 50)
        local hh = math.max(10, tonumber(Config.FOVHeight) or 50)
        local inside = (dx <= hw and dy <= hh)
        local score = math.max(dx / hw, dy / hh) * 50
        return inside and score or (math.huge), inside
    end
    return Vector2.new(sp.X - c.X, sp.Y - c.Y).Magnitude, true
end

-- ======================================================
-- LABELS "ARMADO" (SOMENTE VISÍVEIS / SEM PAREDE)
-- ======================================================
local ArmedLabels = {}

local function GetArmedLabel(player)
    local bgui = ArmedLabels[player]
    if bgui and bgui.Parent then return bgui end
    bgui = Instance.new("BillboardGui", ScreenGui)
    bgui.Name = "armed_" .. tostring(player.UserId)
    bgui.Size = UDim2.new(0, 110, 0, 22)
    bgui.StudsOffset = Vector3.new(0, Config.HealthBarHeight + 3.0, 0)
    bgui.AlwaysOnTop = true
    bgui.MaxDistance = math.huge
    bgui.LightInfluence = 0
    bgui.ResetOnSpawn = false
    bgui.Enabled = false
    local lbl = Instance.new("TextLabel", bgui)
    lbl.Size = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = "🔫 ARMADO"
    lbl.TextColor3 = Color3.fromRGB(255, 30, 30)
    lbl.Font = Enum.Font.SourceSansBold
    lbl.TextSize = 15
    lbl.TextStrokeTransparency = 0
    lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    ArmedLabels[player] = bgui
    return bgui
end

local function UpdateAllArmedLabels()
    if not Config.ShowArmedLabel then
        for _, bgui in pairs(ArmedLabels) do
            if bgui then bgui.Enabled = false end
        end
        return
    end
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            local char = p.Character
            local head = char and char:FindFirstChild("Head")
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            local hasWep = HasWeaponInHand(p)
            local inRange = true
            if myRoot and hrp then
                inRange = ((hrp.Position - myRoot.Position).Magnitude <= Config.MaxDistance)
            end
            local visible = (not Config.IgnoreWalls) or IsPlayerClearlyVisible(p)
            if hasWep and visible and inRange and head and hum and hum.Health > 0 and not IsPlayerMyTeammate(p) and not IsInSafeZone(p) then
                local bgui = GetArmedLabel(p)
                if bgui.Adornee ~= head then bgui.Adornee = head end
                bgui.StudsOffset = Vector3.new(0, Config.HealthBarHeight + 3.0, 0)
                bgui.Enabled = true
            elseif ArmedLabels[p] then
                ArmedLabels[p].Enabled = false
            end
        end
    end
    for p, bgui in pairs(ArmedLabels) do
        if not p.Parent then bgui:Destroy() ArmedLabels[p] = nil end
    end
end

local function DestroyLockRing() TargetHighlight.Adornee = nil end
local function UpdateLockRing(tp)
    if not tp or not tp.Character then TargetHighlight.Adornee = nil return end
    TargetHighlight.Adornee = tp.Character
end

-- ======================================================
-- DETECÇÃO DE TIROS E AMEAÇAS
-- ======================================================
local function GetEmitterPosition(sound)
    local node = sound
    local depth = 0
    while node and depth < 15 and node ~= game do
        if node:IsA("BasePart") then return node.Position end
        if node:IsA("Attachment") then return node.WorldPosition end
        if node:IsA("Model") then
            local hrp = node:FindFirstChild("HumanoidRootPart") or node:FindFirstChild("Head") or node.PrimaryPart
            if hrp and hrp:IsA("BasePart") then return hrp.Position end
        end
        node = node.Parent
        depth = depth + 1
    end
    for _, child in ipairs(sound:GetChildren()) do
        if child:IsA("Attachment") then return child.WorldPosition end
    end
    return nil
end

local function FindNearestShooterByPosition(sourcePos, maxSourceDist, maxShooterDist)
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end
    local myPos = myRoot.Position
    if sourcePos and (sourcePos - myPos).Magnitude > maxSourceDist then return nil end

    local best, bestScore = nil, -math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and IsThreatValid(p) then
            local char = p.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp and HasWeaponInHand(p) then
                local score = 0
                if sourcePos then
                    local dToSource = (hrp.Position - sourcePos).Magnitude
                    if dToSource <= maxShooterDist then
                        score = score - dToSource * 3
                    end
                end
                local dToMe = (hrp.Position - myPos).Magnitude
                score = score + (500 - dToMe) * 0.5
                local pHum = char:FindFirstChildOfClass("Humanoid")
                local pHead = char:FindFirstChild("Head")
                if pHum and pHum.Health > 0 and pHead then
                    local toMe = myPos - pHead.Position
                    if toMe.Magnitude > 0.1 then
                        local lookDot = pHead.CFrame.LookVector:Dot(toMe.Unit)
                        if lookDot > 0.5 then score = score + lookDot * 150 end
                    end
                end
                if score > bestScore then
                    bestScore = score
                    best = p
                end
            end
        end
    end
    return best
end

local function FindShooterFromDamage()
    local myChar = LocalPlayer.Character
    local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end
    local myPos = myRoot.Position
    local best, bestScore = nil, -math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and IsThreatValid(p) then
            local char = p.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local dist = (hrp.Position - myPos).Magnitude
                if dist <= 400 then
                    local score = -dist
                    if HasWeaponInHand(p) then
                        local pHum = char:FindFirstChildOfClass("Humanoid")
                        local pHead = char:FindFirstChild("Head")
                        if pHum and pHum.Health > 0 and pHead then
                            local toMe = myPos - pHead.Position
                            if toMe.Magnitude > 0.1 then
                                local lookDot = pHead.CFrame.LookVector:Dot(toMe.Unit)
                                if lookDot > 0.5 then
                                    local angle = math.deg(math.acos(math.clamp(lookDot, -1, 1)))
                                    score = score + (60 - angle) * 20
                                end
                            end
                        end
                    end
                    if score > bestScore then
                        bestScore = score
                        best = p
                    end
                end
            end
        end
    end
    if best then
        DamageThreats[best] = { startTime = tick(), angle = 0, distance = 0, fromDamage = true, reason = "damage" }
    end
end

local watchedBulletFolders = {}
local trackedHoleParts = {}
local holeLastPositions = {}

local function OnBulletHoleAdded(part)
    if not Config.DamageDetectEnabled or not part or not part.Position then return end
    local shooter = FindNearestShooterByPosition(
        part.Position,
        Config.BulletHoleRadius or 60,
        Config.BulletHoleShooterDist or 800
    )
    if shooter then
        DamageThreats[shooter] = { startTime = tick(), angle = 0, distance = 0, fromDamage = true, reason = "bullet" }
    end
end

local function TrackHole(part)
    if not part:IsA("BasePart") or trackedHoleParts[part] then return end
    trackedHoleParts[part] = true
    holeLastPositions[part] = part.Position
    part:GetPropertyChangedSignal("Position"):Connect(function()
        local last = holeLastPositions[part]
        if last and (part.Position - last).Magnitude > 3 then
            OnBulletHoleAdded(part)
        end
        holeLastPositions[part] = part.Position
    end)
end

local function WatchBulletHoles(folder)
    if watchedBulletFolders[folder] then return end
    watchedBulletFolders[folder] = true
    for _, desc in ipairs(folder:GetDescendants()) do
        if desc:IsA("BasePart") then TrackHole(desc) end
    end
    folder.DescendantAdded:Connect(function(desc)
        task.wait(0.03)
        if desc:IsA("BasePart") then
            TrackHole(desc)
            OnBulletHoleAdded(desc)
        elseif desc:IsA("Decal") or desc:IsA("Texture") then
            local p = desc.Parent
            if p and p:IsA("BasePart") then OnBulletHoleAdded(p) end
        elseif desc:IsA("Model") then
            local any = desc:FindFirstChildWhichIsA("BasePart", true)
            if any then
                TrackHole(any)
                OnBulletHoleAdded(any)
            end
        end
    end)
end

local existingBH = workspace:FindFirstChild("BulletHoles", true)
if existingBH then WatchBulletHoles(existingBH) end
workspace.DescendantAdded:Connect(function(d)
    if d:IsA("Folder") and d.Name == "BulletHoles" then WatchBulletHoles(d) end
end)

local watchedSounds = {}
local function IsTiroSound(name)
    local n = string.lower(name)
    if n == "tiro" or string.find(n, "^tiro_") or string.find(n, "^tirolonge") then return true end
    if string.find(n, "shot") or string.find(n, "gunfire") or string.find(n, "muzzle") then return true end
    return false
end

local function OnShotSoundPlayed(sound)
    if not Config.DamageDetectEnabled then return end
    local pos = GetEmitterPosition(sound)
    local isFar = string.find(sound.Name, "Longe") ~= nil
    if pos then
        local maxDist = isFar and 60 or (Config.SoundRadius or 200)
        local shooter = FindNearestShooterByPosition(pos, maxDist, Config.SoundShooterDist or 500)
        if shooter then
            DamageThreats[shooter] = { startTime = tick(), angle = 0, distance = 0, fromDamage = true, reason = "sound" }
            return
        end
    end
    local shooter = FindNearestShooterByPosition(nil, 0, 9999)
    if shooter and GetPlayerDistance3D(shooter) < 200 then
        DamageThreats[shooter] = { startTime = tick(), angle = 0, distance = 0, fromDamage = true, reason = "sound_nopos" }
    end
end

local function WatchSound(s)
    if not s or not s:IsA("Sound") or watchedSounds[s] then return end
    if not IsTiroSound(s.Name) then return end
    watchedSounds[s] = true
    s.Played:Connect(function() OnShotSoundPlayed(s) end)
end

task.spawn(function()
    local desc = workspace:GetDescendants()
    for i = 1, #desc do
        pcall(WatchSound, desc[i])
        if i % 250 == 0 then task.wait() end
    end
end)
workspace.DescendantAdded:Connect(function(d) pcall(WatchSound, d) end)

local function HookDamageDetection(char)
    task.spawn(function()
        local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
        if not hum then return end
        local lastHP = hum.Health
        hum.HealthChanged:Connect(function(newHP)
            if newHP < lastHP and Config.DamageDetectEnabled then
                local creator = hum:FindFirstChild("creator")
                if creator and creator.Value and creator.Value:IsA("Player") and creator.Value ~= LocalPlayer then
                    local p = creator.Value
                    if IsThreatValid(p) then
                        DamageThreats[p] = { startTime = tick(), angle = 0, distance = 0, fromDamage = true, reason = "creator" }
                        lastHP = newHP
                        return
                    end
                end
                FindShooterFromDamage()
            end
            lastHP = newHP
        end)
    end)
end
if LocalPlayer.Character then HookDamageDetection(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(HookDamageDetection)

-- ======================================================
-- TARGETING (SOLTA NA HORA AO TIRAR DO FOV AZUL)
-- ======================================================
local function GetThreatTarget()
    if next(DamageThreats) then
        local bestP, bestTime = nil, -math.huge
        for p, t in pairs(DamageThreats) do
            if IsThreatTargetValid(p) and not IsManuallyReleased(p) and t.startTime > bestTime then
                bestTime = t.startTime
                bestP = p
            end
        end
        if bestP then return bestP, "damage" end
    end
    return nil, nil
end

local function FindArmedTarget(maxScreenRadius)
    if CurrentTarget and not IsManuallyReleased(CurrentTarget) then
        local valid = Config.ArmedLockEnabled and IsArmedTargetValid(CurrentTarget) or IsTargetValid(CurrentTarget)
        if valid then
            local _, insideSticky = GetStickyCircleStatus(CurrentTarget)
            if not insideSticky then
                ReleaseTargetNow(CurrentTarget)
                CurrentTarget = nil
            else
                return CurrentTarget, "armed_sticky"
            end
        else
            CurrentTarget = nil
        end
    end

    local bestArmed, bestScore = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and IsArmedTargetValid(p) and not IsManuallyReleased(p) then
            local d, on = GetScreenDistanceToPlayer(p)
            local dist3D = GetPlayerDistance3D(p)
            if on and (not maxScreenRadius or d <= maxScreenRadius) then
                local score = d + (dist3D * 0.5)
                if score < bestScore then
                    bestScore = score
                    bestArmed = p
                end
            end
        end
    end
    return bestArmed, "armed"
end

local function GetNormalTarget()
    if CurrentTarget and IsTargetValid(CurrentTarget) and not IsManuallyReleased(CurrentTarget) then
        local _, insideSticky = GetStickyCircleStatus(CurrentTarget)
        if not insideSticky then
            ReleaseTargetNow(CurrentTarget)
            CurrentTarget = nil
        else
            return CurrentTarget, "sticky"
        end
    else
        CurrentTarget = nil
    end

    local best, bestD = nil, Config.FOV
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and IsTargetValid(p) and not IsManuallyReleased(p) then
            local d, on = GetScreenDistanceToPlayer(p)
            if on and d < bestD then
                bestD = d
                best = p
            end
        end
    end
    return best, "fov"
end

local function GetTarget()
    if CurrentTarget and not IsManuallyReleased(CurrentTarget) then
        local stillValid = Config.ArmedLockEnabled and IsArmedTargetValid(CurrentTarget) or IsTargetValid(CurrentTarget)
        if stillValid then
            local _, insideSticky = GetStickyCircleStatus(CurrentTarget)
            if not insideSticky then
                ReleaseTargetNow(CurrentTarget)
                CurrentTarget = nil
            else
                local src = Config.ArmedLockEnabled and "armed_sticky" or "sticky"
                return CurrentTarget, src
            end
        else
            CurrentTarget = nil
        end
    end

    if Config.ArmedLockEnabled then
        local armedP, armedS = FindArmedTarget(nil)
        if armedP then return armedP, armedS end
    end

    local normalP, normalS = GetNormalTarget()
    if normalP then return normalP, normalS end

    local t, s = GetThreatTarget()
    if t then
        local _, insideSticky = GetStickyCircleStatus(t)
        if not insideSticky and isRotatingScreen then
            ReleaseTargetNow(t)
            t, s = nil, nil
        end
        if t then return t, s end
    end

    return nil, nil
end

-- ======================================================
-- ATUALIZAÇÃO VISUAL DA UI
-- ======================================================
function UpdateVisuals()
    AimToggle.BackgroundColor3 = Config.Enabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    AimToggle.Text = Config.Enabled and "AIM: ON" or "AIM: OFF"
    FovShapeBtn.BackgroundColor3 = Config.FOVShape == "SQUARE" and Color3.fromRGB(180, 90, 20) or Color3.fromRGB(50, 50, 50)
    FovShapeBtn.Text = "FORMATO FOV: " .. (Config.FOVShape == "SQUARE" and "QUADRADO" or "REDONDO")
    HideFovBtn.BackgroundColor3 = Config.HideFOVs and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    HideFovBtn.Text = "ESCONDER FOVs: " .. (Config.HideFOVs and "ON" or "OFF")
    FovWidthBox.Text = tostring(Config.FOVWidth)
    FovHeightBox.Text = tostring(Config.FOVHeight)
    PartBtn.Text = "PARTE: " .. Config.AimPart
    TeamBtn.BackgroundColor3 = Config.IgnoreTeam and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    TeamBtn.Text = "IGNORAR AMIGOS/EQUIPE: " .. (Config.IgnoreTeam and "ON" or "OFF")
    WallBtn.BackgroundColor3 = Config.IgnoreWalls and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    WallBtn.Text = "NÃO ATRAVESSAR PAREDES: " .. (Config.IgnoreWalls and "ON" or "OFF")
    HealthBtn.BackgroundColor3 = Config.ShowHealth and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    HealthBtn.Text = "MOSTRAR VIDA: " .. (Config.ShowHealth and "ON" or "OFF")
    CameraBtn.BackgroundColor3 = Config.CameraForce and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(50, 50, 50)
    CameraBtn.Text = "SAIR DA 1ª PESSOA: " .. (Config.CameraForce and "ON" or "OFF")
    RaiseCamBtn.BackgroundColor3 = Config.RaiseCamera and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    RaiseCamBtn.Text = "LEVANTAR CÂMERA: " .. (Config.RaiseCamera and "ON" or "OFF")
    CameraLockBtn.BackgroundColor3 = Config.CameraLocked and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    CameraLockBtn.Text = "TRAVAR CÂMERA: " .. (Config.CameraLocked and "ON" or "OFF")
    OffsetBox.Text = tostring(Config.CameraOffsetRight)
    CameraDistBox.Text = tostring(Config.CameraDistance)
    RaiseAmountBox.Text = tostring(Config.CameraRaiseOffset)
    MaxDistBox.Text = tostring(Config.MaxDistance)
    ScreenLockMenuBtn.BackgroundColor3 = Config.LockScreenEnabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(50, 50, 50)
    ScreenLockMenuBtn.Text = "CADEADO TELA: " .. (Config.LockScreenEnabled and "ON" or "OFF")
    ScreenLockFixedBtn.BackgroundColor3 = Config.LockScreenFixed and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(50, 50, 50)
    ScreenLockFixedBtn.Text = "TRAVAR CADEADO TELA: " .. (Config.LockScreenFixed and "ON" or "OFF")
    AutoPromptMenuBtn.BackgroundColor3 = Config.AutoPromptEnabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(50, 50, 50)
    AutoPromptMenuBtn.Text = "AUTO PROMPT: " .. (Config.AutoPromptEnabled and "ON" or "OFF")
    AutoPromptFixedBtn.BackgroundColor3 = Config.AutoPromptFixed and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(50, 50, 50)
    AutoPromptFixedBtn.Text = "TRAVAR AUTO PROMPT: " .. (Config.AutoPromptFixed and "ON" or "OFF")
    ESPAllBtn.BackgroundColor3 = Config.ESPAllPlayers and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    ESPAllBtn.Text = "ESP EM TODOS: " .. (Config.ESPAllPlayers and "ON" or "OFF")
    FriendMarkerBtn.BackgroundColor3 = Config.ShowFriendMarker and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    FriendMarkerBtn.Text = "LETRA A AMIGO: " .. (Config.ShowFriendMarker and "ON" or "OFF")
    KillCounterBtn.BackgroundColor3 = Config.ShowKillCounter and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    KillCounterBtn.Text = "CONTADOR MORTES: " .. (Config.ShowKillCounter and "ON" or "OFF")
    SizeBoostBtn.BackgroundColor3 = Config.SizeBoostEnabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    SizeBoostBtn.Text = "AUMENTAR TAMANHO: " .. (Config.SizeBoostEnabled and "ON" or "OFF")
    SizeValue.Text = string.format("%.1fx", Config.SizeBoost)
    DamageDetectBtn.BackgroundColor3 = Config.DamageDetectEnabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    DamageDetectBtn.Text = "DETECTAR TIRO TOMADO: " .. (Config.DamageDetectEnabled and "ON" or "OFF")
    DamageTimeBox.Text = tostring(Config.DamageThreatTime)
    HoleRadBox.Text = tostring(Config.BulletHoleRadius)
    HoleShooterBox.Text = tostring(Config.BulletHoleShooterDist)
    SndRadBox.Text = tostring(Config.SoundRadius)
    SndShooterBox.Text = tostring(Config.SoundShooterDist)
    ScreenLockBtn.Visible = Config.LockScreenEnabled
    ScreenLockBtn.Position = UDim2.new(Config.LockBtnX, 0, Config.LockBtnY, 0)
    AutoPromptBtn.Visible = Config.AutoPromptEnabled
    AutoPromptBtn.Position = UDim2.new(Config.PromptBtnX, 0, Config.PromptBtnY, 0)
    ArmedLockBtn.BackgroundColor3 = Config.ArmedLockEnabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    ArmedLockBtn.Text = "TRAVAR SÓ ARMADOS: " .. (Config.ArmedLockEnabled and "ON" or "OFF")
    ArmedLabelBtn.BackgroundColor3 = Config.ShowArmedLabel and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    ArmedLabelBtn.Text = "MOSTRAR 'ARMADO': " .. (Config.ShowArmedLabel and "ON" or "OFF")
    ReleaseTimeBox.Text = tostring(Config.ManualReleaseTime)
    TracerBtn.BackgroundColor3 = Config.TracerEnabled and Color3.fromRGB(50, 200, 50) or Color3.fromRGB(200, 50, 50)
    TracerBtn.Text = "LINHAS NOS PÉS: " .. (Config.TracerEnabled and "ON" or "OFF")
    TracerDistBox.Text = tostring(Config.TracerMaxDistance)
end

-- ======================================================
-- HANDLERS DE BOTÕES E CAIXAS
-- ======================================================
local minimized = false
MinimizeBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    ContentScroll.Visible = not minimized
    MainFrame.Size = minimized and UDim2.new(0, 235, 0, 30) or UDim2.new(0, 235, 0, 340)
end)

AimToggle.MouseButton1Click:Connect(function() Config.Enabled = not Config.Enabled UpdateFovVisuals() UpdateVisuals() SaveConfig() end)
FovShapeBtn.MouseButton1Click:Connect(function()
    Config.FOVShape = (Config.FOVShape == "SQUARE") and "ROUND" or "SQUARE"
    UpdateFovVisuals()
    UpdateVisuals()
    SaveConfig()
end)
HideFovBtn.MouseButton1Click:Connect(function()
    Config.HideFOVs = not Config.HideFOVs
    UpdateFovVisuals()
    UpdateVisuals()
    SaveConfig()
end)
TracerBtn.MouseButton1Click:Connect(function()
    Config.TracerEnabled = not Config.TracerEnabled
    if not Config.TracerEnabled then ClearAllTracers() end
    UpdateVisuals()
    SaveConfig()
end)
TeamBtn.MouseButton1Click:Connect(function() Config.IgnoreTeam = not Config.IgnoreTeam FriendCache = {} FriendCacheTime = 0 UpdateVisuals() SaveConfig() end)
WallBtn.MouseButton1Click:Connect(function() Config.IgnoreWalls = not Config.IgnoreWalls CurrentTarget = nil UpdateVisuals() SaveConfig() end)
HealthBtn.MouseButton1Click:Connect(function() Config.ShowHealth = not Config.ShowHealth UpdateVisuals() SaveConfig() end)
FriendListBtn.MouseButton1Click:Connect(function()
    ListFrame.Visible = not ListFrame.Visible
    if ListFrame.Visible then UpdateTargetList() end
end)

CameraBtn.MouseButton1Click:Connect(function()
    Config.CameraForce = not Config.CameraForce
    if Config.CameraForce then startCameraForce() else stopCameraForce() end
    UpdateVisuals()
    SaveConfig()
end)

RaiseCamBtn.MouseButton1Click:Connect(function()
    Config.RaiseCamera = not Config.RaiseCamera
    if Config.CameraForce then forceThirdPerson() end
    UpdateVisuals()
    SaveConfig()
end)

CameraLockBtn.MouseButton1Click:Connect(function()
    Config.CameraLocked = not Config.CameraLocked
    if Config.CameraForce then forceThirdPerson() end
    UpdateVisuals()
    SaveConfig()
end)

ScreenLockMenuBtn.MouseButton1Click:Connect(function()
    Config.LockScreenEnabled = not Config.LockScreenEnabled
    ScreenLockBtn.Visible = Config.LockScreenEnabled
    if not Config.LockScreenEnabled then
        isScreenLocked = false
        ScreenLockBtn.Text = "🔓"
        ScreenLockBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    end
    UpdateVisuals()
    SaveConfig()
end)

ScreenLockFixedBtn.MouseButton1Click:Connect(function() Config.LockScreenFixed = not Config.LockScreenFixed UpdateVisuals() SaveConfig() end)

AutoPromptMenuBtn.MouseButton1Click:Connect(function()
    Config.AutoPromptEnabled = not Config.AutoPromptEnabled
    AutoPromptBtn.Visible = Config.AutoPromptEnabled
    if not Config.AutoPromptEnabled then
        isAutoPromptActive = false
        AutoPromptBtn.Text = "⚡ OFF"
        AutoPromptBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    end
    UpdateVisuals()
    SaveConfig()
end)

AutoPromptFixedBtn.MouseButton1Click:Connect(function() Config.AutoPromptFixed = not Config.AutoPromptFixed UpdateVisuals() SaveConfig() end)
ESPAllBtn.MouseButton1Click:Connect(function() Config.ESPAllPlayers = not Config.ESPAllPlayers RefreshAllESP() UpdateVisuals() SaveConfig() end)
FriendMarkerBtn.MouseButton1Click:Connect(function() Config.ShowFriendMarker = not Config.ShowFriendMarker UpdateFriendMarkers() UpdateVisuals() SaveConfig() end)
KillCounterBtn.MouseButton1Click:Connect(function() Config.ShowKillCounter = not Config.ShowKillCounter UpdateVisuals() SaveConfig() end)

SizeBoostBtn.MouseButton1Click:Connect(function() Config.SizeBoostEnabled = not Config.SizeBoostEnabled ApplySizeBoost() UpdateVisuals() SaveConfig() end)
SizeMinus.MouseButton1Click:Connect(function()
    if Config.SizeBoost > 1.0 then
        Config.SizeBoost = math.max(1.0, Config.SizeBoost - 0.1)
        SizeValue.Text = string.format("%.1fx", Config.SizeBoost)
        if Config.SizeBoostEnabled then ApplySizeBoost() end
        SaveConfig()
    end
end)
SizePlus.MouseButton1Click:Connect(function()
    if Config.SizeBoost < 5.0 then
        Config.SizeBoost = math.min(5.0, Config.SizeBoost + 0.1)
        SizeValue.Text = string.format("%.1fx", Config.SizeBoost)
        if Config.SizeBoostEnabled then ApplySizeBoost() end
        SaveConfig()
    end
end)

DamageDetectBtn.MouseButton1Click:Connect(function()
    Config.DamageDetectEnabled = not Config.DamageDetectEnabled
    if not Config.DamageDetectEnabled then DamageThreats = {} end
    UpdateVisuals()
    SaveConfig()
end)

ArmedLockBtn.MouseButton1Click:Connect(function()
    Config.ArmedLockEnabled = not Config.ArmedLockEnabled
    CurrentTarget = nil
    UpdateVisuals()
    SaveConfig()
end)

ArmedLabelBtn.MouseButton1Click:Connect(function()
    Config.ShowArmedLabel = not Config.ShowArmedLabel
    UpdateAllArmedLabels()
    UpdateVisuals()
    SaveConfig()
end)

ScreenLockBtn.MouseButton1Click:Connect(function()
    isScreenLocked = not isScreenLocked
    if isScreenLocked then
        ScreenLockBtn.Text = "🔒"
        ScreenLockBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 50)
    else
        ScreenLockBtn.Text = "🔓"
        ScreenLockBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
    end
end)

AutoPromptBtn.MouseButton1Click:Connect(function()
    isAutoPromptActive = not isAutoPromptActive
    if isAutoPromptActive then
        AutoPromptBtn.Text = "⚡ ON"
        AutoPromptBtn.BackgroundColor3 = Color3.fromRGB(50, 200, 50)
    else
        AutoPromptBtn.Text = "⚡ OFF"
        AutoPromptBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    end
end)

PartBtn.MouseButton1Click:Connect(function()
    if Config.AimPart == "Head" then Config.AimPart = "Torso"
    elseif Config.AimPart == "Torso" then Config.AimPart = "Neck"
    else Config.AimPart = "Head" end
    UpdateVisuals()
    SaveConfig()
end)

FovBox.FocusLost:Connect(function() local n = tonumber(FovBox.Text) if n and n > 5 then Config.FOV = n UpdateFovVisuals() SaveConfig() else FovBox.Text = tostring(Config.FOV) end end)
StickyBox.FocusLost:Connect(function() local n = tonumber(StickyBox.Text) if n and n >= 5 then Config.FOV_Sticky = n UpdateFovVisuals() SaveConfig() else StickyBox.Text = tostring(Config.FOV_Sticky) end end)
FovWidthBox.FocusLost:Connect(function() local n = tonumber(FovWidthBox.Text) if n and n >= 10 then Config.FOVWidth = n UpdateFovVisuals() SaveConfig() else FovWidthBox.Text = tostring(Config.FOVWidth) end end)
FovHeightBox.FocusLost:Connect(function() local n = tonumber(FovHeightBox.Text) if n and n >= 10 then Config.FOVHeight = n UpdateFovVisuals() SaveConfig() else FovHeightBox.Text = tostring(Config.FOVHeight) end end)
MaxDistBox.FocusLost:Connect(function() local n = tonumber(MaxDistBox.Text) if n and n > 0 then Config.MaxDistance = n SaveConfig() else MaxDistBox.Text = tostring(Config.MaxDistance) end end)
SmoothBox.FocusLost:Connect(function() local n = tonumber(SmoothBox.Text) if n and n > 0 and n <= 1 then Config.Smoothness = n SaveConfig() else SmoothBox.Text = tostring(Config.Smoothness) end end)
DelayBox.FocusLost:Connect(function() local n = tonumber(DelayBox.Text) if n and n >= 0 then Config.HeadDelay = n SaveConfig() else DelayBox.Text = tostring(Config.HeadDelay) end end)
OffsetBox.FocusLost:Connect(function() local n = tonumber(OffsetBox.Text) if n then Config.CameraOffsetRight = n SaveConfig() if Config.CameraForce then startCameraForce() end else OffsetBox.Text = tostring(Config.CameraOffsetRight) end end)
RaiseAmountBox.FocusLost:Connect(function() local n = tonumber(RaiseAmountBox.Text) if n and n >= 0 then Config.CameraRaiseOffset = n SaveConfig() if Config.CameraForce then forceThirdPerson() end else RaiseAmountBox.Text = tostring(Config.CameraRaiseOffset) end end)
CameraDistBox.FocusLost:Connect(function() local n = tonumber(CameraDistBox.Text) if n and n >= 1 and n <= 100 then Config.CameraDistance = n SaveConfig() if Config.CameraForce and Config.CameraLocked then forceThirdPerson() end else CameraDistBox.Text = tostring(Config.CameraDistance) end end)
DamageTimeBox.FocusLost:Connect(function() local n = tonumber(DamageTimeBox.Text) if n and n >= 1 then Config.DamageThreatTime = n SaveConfig() else DamageTimeBox.Text = tostring(Config.DamageThreatTime) end end)
HoleRadBox.FocusLost:Connect(function() local n = tonumber(HoleRadBox.Text) if n and n > 0 then Config.BulletHoleRadius = n SaveConfig() else HoleRadBox.Text = tostring(Config.BulletHoleRadius) end end)
HoleShooterBox.FocusLost:Connect(function() local n = tonumber(HoleShooterBox.Text) if n and n > 0 then Config.BulletHoleShooterDist = n SaveConfig() else HoleShooterBox.Text = tostring(Config.BulletHoleShooterDist) end end)
SndRadBox.FocusLost:Connect(function() local n = tonumber(SndRadBox.Text) if n and n > 0 then Config.SoundRadius = n SaveConfig() else SndRadBox.Text = tostring(Config.SoundRadius) end end)
SndShooterBox.FocusLost:Connect(function() local n = tonumber(SndShooterBox.Text) if n and n > 0 then Config.SoundShooterDist = n SaveConfig() else SndShooterBox.Text = tostring(Config.SoundShooterDist) end end)
ReleaseTimeBox.FocusLost:Connect(function() local n = tonumber(ReleaseTimeBox.Text) if n and n >= 0 then Config.ManualReleaseTime = n SaveConfig() else ReleaseTimeBox.Text = tostring(Config.ManualReleaseTime) end end)
TracerDistBox.FocusLost:Connect(function() local n = tonumber(TracerDistBox.Text) if n and n >= 0 then Config.TracerMaxDistance = n SaveConfig() else TracerDistBox.Text = tostring(Config.TracerMaxDistance) end end)

local function MakeDraggable(g, f)
    local dr, di, ds, sp
    g.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dr = true
            ds = i.Position
            sp = f.Position
            i.Changed:Connect(function()
                if i.UserInputState == Enum.UserInputState.End then dr = false end
            end)
        end
    end)
    g.InputChanged:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
            di = i
        end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if i == di and dr then
            local d = i.Position - ds
            f.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y)
        end
    end)
end
MakeDraggable(Title, MainFrame)

LocalPlayer.CharacterAdded:Connect(function()
    OriginalHipHeight = nil
    task.wait(0.6)
    if Config.SizeBoostEnabled then ApplySizeBoost() end
    if Config.CameraForce then startCameraForce() end
end)

Players.PlayerRemoving:Connect(function(p)
    RemoveESP(p)
    RemoveTracer(p)
    if ArmedLabels[p] then ArmedLabels[p]:Destroy() ArmedLabels[p] = nil end
    ManualRelease[p] = nil
    if AFrames[p] then AFrames[p]:Destroy() AFrames[p] = nil end
    if KillBGUIs[p] then KillBGUIs[p]:Destroy() KillBGUIs[p] = nil end
    if HealthBars[p] then
        if HealthBars[p].gui then HealthBars[p].gui:Destroy() end
        HealthBars[p] = nil
    end
    KillDiff[p] = nil
    HealthVisibilityCache[p] = nil
    DamageThreats[p] = nil
end)

-- ======================================================
-- LOOPS PRINCIPAIS
-- ======================================================
RunService.RenderStepped:Connect(function()
    if RobloxMenuOpen then
        if next(TracerLines) then ClearAllTracers() end
        return
    end
    Camera = workspace.CurrentCamera
    if not Camera then return end

    pcall(UpdateFeetTracers)

    pcall(function()
        if isScreenLocked and Config.LockScreenEnabled then
            local c = LocalPlayer.Character
            local hrp = c and c:FindFirstChild("HumanoidRootPart")
            local h = c and c:FindFirstChildOfClass("Humanoid")
            if hrp and h and h.Health > 0 and not h.SeatPart then
                local look = Camera.CFrame.LookVector
                local flat = Vector3.new(look.X, 0, look.Z)
                if flat.Magnitude > 0 then
                    flat = flat.Unit
                    hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + flat)
                end
            end
        end
    end)

    if Config.ShowHealth then
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then pcall(UpdateHealthBar, p) end
        end
    end

    if tick() - LastCacheUpdate > 2 then
        LastCacheUpdate = tick()
        task.spawn(UpdateTeamCache)
    end

    local now = tick()
    local ttl = Config.DamageThreatTime or 4
    for p, t in pairs(DamageThreats) do
        if now - t.startTime > ttl then DamageThreats[p] = nil end
    end

    -- Detecta se houve giro manual da câmera além do que o aimbot aplicou
    local curLook = Camera.CFrame.LookVector
    if CurrentTarget and lastAimAppliedLook then
        local manualDelta = (curLook - lastAimAppliedLook).Magnitude
        if manualDelta > 0.003 then
            isRotatingScreen = true
        end
    end

    -- Se o jogador mexer a câmera e o alvo sair do círculo azul claro, solta na hora (mesmo com TRAVAR SÓ ARMADOS ON)
    if CurrentTarget then
        local _, insideSticky = GetStickyCircleStatus(CurrentTarget)
        if not insideSticky and isRotatingScreen then
            ReleaseTargetNow(CurrentTarget)
        end
    end

    local targetPlayer, source = nil, nil
    if Config.Enabled then
        targetPlayer, source = GetTarget()
        local showFov = not Config.HideFOVs
        FovCircle.Visible = showFov
        StickyCircle.Visible = showFov
    else
        if CurrentTarget and not IsManuallyReleased(CurrentTarget) then
            local valid = Config.ArmedLockEnabled and IsArmedTargetValid(CurrentTarget) or IsThreatTargetValid(CurrentTarget)
            if valid then
                targetPlayer, source = CurrentTarget, Config.ArmedLockEnabled and "armed_sticky" or "damage"
            else
                CurrentTarget = nil
            end
        end
        if not targetPlayer and Config.ArmedLockEnabled then
            targetPlayer, source = FindArmedTarget(nil)
        end
        if not targetPlayer then
            targetPlayer, source = GetThreatTarget()
        end
        FovCircle.Visible = false
        StickyCircle.Visible = false
    end

    FS.Color = targetPlayer and Color3.fromRGB(0, 255, 0) or Color3.fromRGB(255, 0, 0)

    if not targetPlayer or not targetPlayer.Character then
        CurrentTarget = nil
        lastAimAppliedLook = nil
        DestroyLockRing()
        TargetInfo.Text = Config.Enabled and "Procurando Inimigo..." or "Aimbot OFF (Vigiando...)"
        TargetInfo.TextColor3 = Config.Enabled and Color3.fromRGB(255, 0, 0) or Color3.fromRGB(150, 150, 150)
        return
    end

    local targetPart = nil
    local aimingNeck = (Config.AimPart == "Neck")
    local isHeadshot = isAimingHead and tick() < headshotTimer

    if aimingNeck then
        if isHeadshot then
            targetPart = targetPlayer.Character:FindFirstChild("Head")
        end
        if not targetPart then
            local torso = targetPlayer.Character:FindFirstChild("UpperTorso") or targetPlayer.Character:FindFirstChild("Torso")
            if torso then
                local ncf = torso.CFrame * CFrame.new(0, torso.Size.Y / 2.5, 0)
                targetPart = { Position = ncf.Position, AssemblyLinearVelocity = torso.AssemblyLinearVelocity }
            end
        end
    end

    if not targetPart then
        targetPart = targetPlayer.Character:FindFirstChild(Config.AimPart)
            or targetPlayer.Character:FindFirstChild("Head")
            or targetPlayer.Character:FindFirstChild("HumanoidRootPart")
    end

    if not targetPart then
        CurrentTarget = nil
        lastAimAppliedLook = nil
        DestroyLockRing()
        TargetInfo.Text = Config.Enabled and "Procurando Inimigo..." or "Aimbot OFF (Vigiando...)"
        TargetInfo.TextColor3 = Config.Enabled and Color3.fromRGB(255, 0, 0) or Color3.fromRGB(150, 150, 150)
        return
    end

    CurrentTarget = targetPlayer
    UpdateLockRing(targetPlayer)
    local d3 = math.floor(GetPlayerDistance3D(targetPlayer))

    if source == "damage" then
        TargetInfo.Text = "💥 ALVO: " .. targetPlayer.Name .. " (" .. d3 .. "m)"
        TargetInfo.TextColor3 = Color3.fromRGB(255, 60, 60)
    elseif source == "armed" or source == "armed_sticky" then
        TargetInfo.Text = "🔫 ARMADO: " .. targetPlayer.Name .. " (" .. d3 .. "m)"
        TargetInfo.TextColor3 = Color3.fromRGB(255, 120, 0)
    elseif Config.Enabled then
        TargetInfo.Text = "Travado: " .. targetPlayer.Name .. " (" .. d3 .. "m)"
        TargetInfo.TextColor3 = Color3.fromRGB(0, 255, 0)
    else
        TargetInfo.Text = "📡 FOCO: " .. targetPlayer.Name .. " (" .. d3 .. "m)"
        TargetInfo.TextColor3 = Color3.fromRGB(255, 180, 60)
    end

    local vel = targetPart.AssemblyLinearVelocity or Vector3.zero
    local camPos = Camera.CFrame.Position
    local rDist = (targetPart.Position - camPos).Magnitude
    local pred = Config.Prediction
    if rDist < 30 then pred = Config.Prediction * 0.3
    elseif rDist < 70 then pred = Config.Prediction * 0.7 end
    local predictedPos = targetPart.Position + (vel * pred)
    if aimingNeck and isHeadshot then
        local h = targetPlayer.Character:FindFirstChild("Head")
        if h then
            local top = h.Position + Vector3.new(0, h.Size.Y / 2, 0)
            local cur = (predictedPos - camPos).Unit
            if (camPos + cur * rDist).Y > top.Y then predictedPos = top end
        end
    end
    local aimDir = (predictedPos - camPos).Unit
    local targetCF = CFrame.new(camPos, camPos + aimDir)
    local lerpAmount = Config.Enabled and Config.Smoothness or 0.15
    if source == "damage" or source == "armed" or source == "armed_sticky" then
        local lookDot = Camera.CFrame.LookVector:Dot(aimDir)
        if lookDot < 0.85 then lerpAmount = 0.65
        elseif lookDot < 0.95 then lerpAmount = 0.45
        elseif lookDot < 0.98 then lerpAmount = 0.32 end
    end
    local newCF = Camera.CFrame:Lerp(targetCF, lerpAmount)
    Camera.CFrame = newCF
    lastAimAppliedLook = newCF.LookVector
end)

RunService.Heartbeat:Connect(function()
    if Config.SizeBoostEnabled and not RobloxMenuOpen then
        pcall(ApplySizeBoost)
    end
end)

task.spawn(function()
    while true do
        task.wait(0.15)
        if Config.AutoPromptEnabled and isAutoPromptActive and not RobloxMenuOpen and fireproximityprompt then
            pcall(function()
                local c = LocalPlayer.Character
                local hrp = c and c:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local p = hrp.Position
                    for _, o in ipairs(workspace:GetDescendants()) do
                        if o:IsA("ProximityPrompt") then
                            local pp = o.Parent
                            if pp and pp:IsA("BasePart") then
                                local d = (pp.Position - p).Magnitude
                                local m = (o.MaxActivationDistance and o.MaxActivationDistance > 0) and (o.MaxActivationDistance + 12) or 25
                                if d <= m then
                                    o.Enabled = true
                                    fireproximityprompt(o)
                                end
                            end
                        end
                    end
                end
            end)
        end
    end
end)

task.spawn(function()
    while true do
        task.wait(0.2)
        if not RobloxMenuOpen then
            if Config.ESPAllPlayers then
                for _, player in ipairs(Players:GetPlayers()) do
                    if player ~= LocalPlayer then
                        local char = player.Character
                        local isFriend = IsRobloxFriend(player)
                        if char and char:FindFirstChildOfClass("Humanoid") then
                            if isFriend then
                                if ESPHighlights[player] or EnemyPlusFrames[player] then RemoveESP(player) end
                            else
                                local hl = ESPHighlights[player]
                                if not hl or hl.Adornee ~= char then ApplyESP(player) end
                            end
                        end
                    end
                end
            end
            pcall(UpdateFriendMarkers)
            pcall(UpdateAllArmedLabels)
            if ListFrame.Visible then pcall(UpdateTargetList) end
        end
    end
end)

if Config.CameraForce then startCameraForce() end
RefreshAllESP()
UpdateFriendMarkers()
UpdateVisuals()
if Config.SizeBoostEnabled then ApplySizeBoost() end
