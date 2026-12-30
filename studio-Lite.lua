if not game:IsLoaded() then
    game.Loaded:Wait()
end

local ALLOWED_PLACE_ID = 0
if ALLOWED_PLACE_ID ~= 0 and game.PlaceId ~= ALLOWED_PLACE_ID then
    warn("[IKYY Stage] PlaceId tidak diizinkan: " .. tostring(game.PlaceId))
    return
end

local Players      = game:GetService("Players")
local HttpService  = game:GetService("HttpService")
local CoreGui      = game:GetService("CoreGui")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v1.7-STUDIO-RAY-FLOOR"

local C = {
    bg0        = Color3.fromRGB(255, 255, 255),
    bg1        = Color3.fromRGB(250, 250, 252),
    bg2        = Color3.fromRGB(244, 244, 247),
    bg3        = Color3.fromRGB(238, 238, 242),
    bg4        = Color3.fromRGB(230, 230, 236),
    border     = Color3.fromRGB(215, 215, 222),
    borderHi   = Color3.fromRGB(190, 190, 200),
    borderGlow = Color3.fromRGB(220, 220, 228),
    btnWhite   = Color3.fromRGB(242, 242, 246),
    btnWhiteH  = Color3.fromRGB(228, 228, 235),
    txt0       = Color3.fromRGB(15,  15,  15),
    txt1       = Color3.fromRGB(25,  25,  25),
    txt2       = Color3.fromRGB(55,  55,  55),
    txt3       = Color3.fromRGB(90,  90,  90),
    ok         = Color3.fromRGB(20,  120, 70),
    warn       = Color3.fromRGB(140, 95,  10),
}

local IKYYStage = {}
IKYYStage.FolderName = "IKYY_StageBuild"

local PART_LIST = {
    { key = "Blok",      label = "Blok",       meta = "PartType.Block" },
    { key = "Ball",      label = "Ball",       meta = "PartType.Ball" },
    { key = "Silinder",  label = "Silinder",   meta = "PartType.Cylinder" },
    { key = "Baji",      label = "Baji",       meta = "WedgePart" },
    { key = "BajiSudut", label = "Baji Sudut", meta = "CornerWedgePart" },
}

local PART_PRESETS = {
    Blok = {
        ClassName = "Part",
        Shape = Enum.PartType.Block,
        Size = Vector3.new(4, 1, 2),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = true,
    },
    Ball = {
        ClassName = "Part",
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(4, 4, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = true,
    },
    Silinder = {
        ClassName = "Part",
        Shape = Enum.PartType.Cylinder,
        Size = Vector3.new(4, 3, 3),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = true,
        Rot = Vector3.new(0, 0, 90),
    },
    Baji = {
        ClassName = "WedgePart",
        Size = Vector3.new(4, 2, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = true,
    },
    BajiSudut = {
        ClassName = "CornerWedgePart",
        Size = Vector3.new(4, 2, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = true,
    },
}

local function trySet(inst, prop, val)
    pcall(function()
        inst[prop] = val
    end)
end

local function toColor3(rgb)
    return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function toVector3(v)
    return Vector3.new(v[1], v[2], v[3])
end

local function toCFrame(pos, rotDeg)
    local cf = CFrame.new(pos[1], pos[2], pos[3])
    if rotDeg then
        cf *= CFrame.Angles(
            math.rad(rotDeg[1] or 0),
            math.rad(rotDeg[2] or 0),
            math.rad(rotDeg[3] or 0)
        )
    end
    return cf
end

function IKYYStage.getRoot(clearExisting)
    local root = workspace:FindFirstChild(IKYYStage.FolderName)
    if root and clearExisting then
        root:Destroy()
        root = nil
    end
    if not root then
        root = Instance.new("Folder")
        root.Name = IKYYStage.FolderName
        root.Parent = workspace
    end
    return root
end

local function applyDefaultPartProps(part, spec)
    part.Name = spec.Name or "Part"
    local anchored = (spec.Anchored ~= nil) and spec.Anchored or true

    trySet(part, "Anchored", anchored)
    trySet(part, "Archivable", true)
    trySet(part, "Locked", false)
    trySet(part, "Massless", false)
    trySet(part, "CanCollide", spec.CanCollide ~= false)
    trySet(part, "CanQuery", true)
    trySet(part, "CanTouch", true)
    trySet(part, "AudioCanCollide", true)
    trySet(part, "CastShadow", true)
    trySet(part, "EnableFluidForces", true)
    trySet(part, "CollisionGroup", "Default")
    trySet(part, "RootPriority", 0)
    trySet(part, "Reflectance", 0)
    trySet(part, "Transparency", spec.Transparency or 0)
    trySet(part, "Material", spec.Material or Enum.Material.Plastic)
    trySet(part, "MaterialVariant", "")
    trySet(part, "BrickColor", BrickColor.new("Medium stone grey"))

    if spec.Color then
        trySet(part, "Color", typeof(spec.Color) == "Color3" and spec.Color or toColor3(spec.Color))
    end
    if spec.Shape and part:IsA("Part") then
        trySet(part, "Shape", spec.Shape)
    end
    if spec.Size then
        trySet(part, "Size", typeof(spec.Size) == "Vector3" and spec.Size or toVector3(spec.Size))
    end

    pcall(function()
        part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.3, 0.5, 1, 1)
    end)

    trySet(part, "PivotOffset", CFrame.new(0, 0, 0))
    trySet(part, "TopSurface", Enum.SurfaceType.Smooth)
    trySet(part, "BottomSurface", Enum.SurfaceType.Smooth)
    trySet(part, "FrontSurface", Enum.SurfaceType.Smooth)
    trySet(part, "BackSurface", Enum.SurfaceType.Smooth)
    trySet(part, "LeftSurface", Enum.SurfaceType.Smooth)
    trySet(part, "RightSurface", Enum.SurfaceType.Smooth)
end

function IKYYStage.createPart(spec, parent)
    local ok, part = pcall(Instance.new, spec.ClassName or "Part")
    if not ok or not part then
        return nil
    end

    applyDefaultPartProps(part, spec)

    if spec.CFrame then
        trySet(part, "CFrame", spec.CFrame)
    elseif spec.Pos then
        trySet(part, "CFrame", toCFrame(spec.Pos, spec.Rot))
    end

    if spec.Light then
        local okL, light = pcall(Instance.new, spec.Light.Type or "PointLight")
        if okL and light then
            trySet(light, "Color", toColor3(spec.Light.Color or { 0, 229, 255 }))
            trySet(light, "Brightness", spec.Light.Brightness or 2)
            trySet(light, "Range", spec.Light.Range or 18)
            light.Parent = part
        end
    end

    if spec.Attributes then
        for k, v in pairs(spec.Attributes) do
            pcall(function()
                part:SetAttribute(k, v)
            end)
        end
    end

    part.Parent = parent
    return part
end

function IKYYStage.setAllAnchored(anchored)
    local root = workspace:FindFirstChild(IKYYStage.FolderName)
    if not root then return 0 end
    local count = 0
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("BasePart") then
            trySet(d, "Anchored", anchored)
            count += 1
        end
    end
    return count
end

local function getStudioSpawnCFrame(originPos, useCharFront)
    local cam = workspace.CurrentCamera
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local root = workspace:FindFirstChild(IKYYStage.FolderName)

    if useCharFront and cam then
        local camCF = cam.CFrame
        local flatLook = Vector3.new(camCF.LookVector.X, 0, camCF.LookVector.Z)
        flatLook = (flatLook.Magnitude < 1e-4) and Vector3.new(0, 0, -1) or flatLook.Unit

        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude
        rayParams.FilterDescendantsInstances = { root, char }

        local hit = workspace:Raycast(camCF.Position, camCF.LookVector * 80, rayParams)
        local anchorPoint
        if hit then
            local proj = (hit.Position - camCF.Position):Dot(camCF.LookVector)
            local dist = math.clamp(proj, 14, 34)
            anchorPoint = camCF.Position + camCF.LookVector * dist
        else
            anchorPoint = camCF.Position + flatLook * 20
        end

        local floorHit = workspace:Raycast(anchorPoint + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), rayParams)
        local finalPos = floorHit and Vector3.new(anchorPoint.X, floorHit.Position.Y, anchorPoint.Z) or anchorPoint
        return CFrame.lookAt(finalPos, finalPos + flatLook)
    end

    if useCharFront and hrp then
        local flatLook = Vector3.new(hrp.CFrame.LookVector.X, 0, hrp.CFrame.LookVector.Z)
        flatLook = (flatLook.Magnitude < 1e-4) and Vector3.new(0, 0, -1) or flatLook.Unit
        local targetPos = hrp.Position + flatLook * 18
        return CFrame.lookAt(targetPos, targetPos + flatLook)
    end

    local o = originPos or { 0, 0, 0 }
    return CFrame.new(o[1], o[2], o[3])
end

function IKYYStage.insertBasicPart(kind, originPos, useCharFront, count, anchored)
    local preset = PART_PRESETS[kind] or PART_PRESETS.Blok
    local root = IKYYStage.getRoot(false)
    local qty = math.clamp(math.floor(tonumber(count) or 1), 1, 25)
    local created = {}

    local baseCF = getStudioSpawnCFrame(originPos, useCharFront)
    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = { root, LocalPlayer.Character }

    local centerOffset = (qty - 1) * 0.5

    for i = 1, qty do
        local spacing = (i - 1 - centerOffset) * (preset.Size.X + 1.5)
        local targetCF = baseCF * CFrame.new(spacing, 0, 0)
        local pos = targetCF.Position

        if useCharFront then
            local hit = workspace:Raycast(pos + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), rayParams)
            if hit then
                pos = Vector3.new(pos.X, hit.Position.Y + (preset.Size.Y * 0.5), pos.Z)
            else
                pos = Vector3.new(pos.X, pos.Y + (preset.Size.Y * 0.5), pos.Z)
            end
        else
            pos = Vector3.new(pos.X, pos.Y + (preset.Size.Y * 0.5), pos.Z)
        end

        local finalCF = CFrame.lookAt(pos, pos + baseCF.LookVector)
        if preset.Rot then
            finalCF *= CFrame.Angles(
                math.rad(preset.Rot.X),
                math.rad(preset.Rot.Y),
                math.rad(preset.Rot.Z)
            )
        end

        local obj = IKYYStage.createPart({
            Name = "Part",
            ClassName = preset.ClassName,
            Shape = preset.Shape,
            Size = preset.Size,
            Color = preset.Color,
            Material = preset.Material,
            Anchored = (anchored ~= nil) and anchored or true,
            CFrame = finalCF,
            Attributes = { Role = "InsertPart", Kind = kind },
        }, root)
        if obj then
            table.insert(created, obj)
        end
    end

    return created
end

function IKYYStage.buildPreset(originPos, clearExisting, anchored)
    local o = originPos or { 0, 0, 0 }
    local root = IKYYStage.getRoot(clearExisting == true)
    local isAnchored = (anchored ~= nil) and anchored or true

    local specs = {
        {
            Name = "MainDeck",
            Anchored = isAnchored,
            Size = { 36, 1.5, 24 },
            Pos = { o[1], o[2] + 0.75, o[3] },
            Color = { 18, 20, 26 },
            Material = Enum.Material.SmoothPlastic,
            Attributes = { Role = "Deck" },
        },
        {
            Name = "FrontTrim_Cyan",
            Anchored = isAnchored,
            Size = { 36, 0.35, 0.6 },
            Pos = { o[1], o[2] + 1.45, o[3] + 11.75 },
            Color = { 0, 229, 255 },
            Material = Enum.Material.Neon,
            Attributes = { Role = "Trim" },
        },
        {
            Name = "Ramp_Left",
            Anchored = isAnchored,
            ClassName = "WedgePart",
            Size = { 8, 1.5, 8 },
            Pos = { o[1] - 22, o[2] + 0.75, o[3] },
            Rot = { 0, -90, 0 },
            Color = { 32, 36, 46 },
            Material = Enum.Material.DiamondPlate,
            Attributes = { Role = "Ramp" },
        },
        {
            Name = "Ramp_Right",
            Anchored = isAnchored,
            ClassName = "WedgePart",
            Size = { 8, 1.5, 8 },
            Pos = { o[1] + 22, o[2] + 0.75, o[3] },
            Rot = { 0, 90, 0 },
            Color = { 32, 36, 46 },
            Material = Enum.Material.DiamondPlate,
            Attributes = { Role = "Ramp" },
        },
        {
            Name = "Rig_Left",
            Anchored = isAnchored,
            ClassName = "TrussPart",
            Size = { 2, 14, 2 },
            Pos = { o[1] - 15, o[2] + 8.5, o[3] - 9 },
            Color = { 235, 240, 248 },
            Attributes = { Role = "Rig" },
        },
        {
            Name = "Rig_Right",
            Anchored = isAnchored,
            ClassName = "TrussPart",
            Size = { 2, 14, 2 },
            Pos = { o[1] + 15, o[2] + 8.5, o[3] - 9 },
            Color = { 235, 240, 248 },
            Attributes = { Role = "Rig" },
        },
        {
            Name = "TopHeader",
            Anchored = isAnchored,
            Size = { 34, 1.2, 2.2 },
            Pos = { o[1], o[2] + 15.8, o[3] - 9 },
            Color = { 14, 16, 22 },
            Material = Enum.Material.Metal,
            Light = { Type = "PointLight", Color = { 0, 229, 255 }, Brightness = 3, Range = 28 },
            Attributes = { Role = "Header" },
        },
    }

    local created = {}
    for _, spec in ipairs(specs) do
        local obj = IKYYStage.createPart(spec, root)
        if obj then
            table.insert(created, obj)
        end
    end

    return root, created
end

function IKYYStage.clearStage()
    local root = workspace:FindFirstChild(IKYYStage.FolderName)
    if root then
        root:Destroy()
        return true
    end
    return false
end

function IKYYStage.exportSnapshot(fileName)
    local root = workspace:FindFirstChild(IKYYStage.FolderName)
    if not root then
        return nil, 0
    end

    local items = {}
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("BasePart") then
            local pos = d.Position
            local col = d.Color
            local shapeName = d:IsA("Part") and d.Shape.Name or d.ClassName
            table.insert(items, {
                Name = d.Name,
                ClassName = d.ClassName,
                Shape = shapeName,
                Material = d.Material.Name,
                Anchored = d.Anchored,
                CanCollide = d.CanCollide,
                Transparency = d.Transparency,
                Size = { d.Size.X, d.Size.Y, d.Size.Z },
                Position = { pos.X, pos.Y, pos.Z },
                ColorRGB = {
                    math.round(col.R * 255),
                    math.round(col.G * 255),
                    math.round(col.B * 255),
                },
            })
        end
    end

    local encoded = HttpService:JSONEncode({
        Root = IKYYStage.FolderName,
        Count = #items,
        Items = items,
    })

    if typeof(writefile) == "function" then
        pcall(writefile, fileName or "ikyy_stage_snapshot.json", encoded)
    end
    if type(setclipboard) == "function" then
        pcall(setclipboard, encoded)
    end

    return encoded, #items
end

for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_StageGUI" }) do
    local old = CoreDest:FindFirstChild(name)
    if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_StageGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreDest

local function corner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 7)
    c.Parent = p
    return c
end

local function glow(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.borderGlow
    s.Thickness = (th or 1) + 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Transparency = 0.35
    s.Parent = p
    return s
end

local function stroke(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.border
    s.Thickness = th or 1.2
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = p

    local gradient = Instance.new("UIGradient")
    gradient.Name = "IKYYShimmer"
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,   Color3.fromRGB(225, 225, 232)),
        ColorSequenceKeypoint.new(0.4, Color3.fromRGB(245, 245, 250)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.6, Color3.fromRGB(245, 245, 250)),
        ColorSequenceKeypoint.new(1,   Color3.fromRGB(225, 225, 232)),
    })
    gradient.Rotation = 120
    gradient.Parent = s

    task.spawn(function()
        gradient.Offset = Vector2.new(-1, 0)
        TweenService:Create(
            gradient,
            TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
            { Offset = Vector2.new(1, 0) }
        ):Play()
    end)

    return s
end

local function shimmerBtn(btn)
    local gradient = Instance.new("UIGradient")
    gradient.Name = "IKYYBtnShimmer"
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0,    Color3.fromRGB(236, 236, 242)),
        ColorSequenceKeypoint.new(0.35, Color3.fromRGB(246, 246, 250)),
        ColorSequenceKeypoint.new(0.5,  Color3.fromRGB(255, 255, 255)),
        ColorSequenceKeypoint.new(0.65, Color3.fromRGB(246, 246, 250)),
        ColorSequenceKeypoint.new(1,    Color3.fromRGB(236, 236, 242)),
    })
    gradient.Rotation = 45
    gradient.Parent = btn

    task.spawn(function()
        gradient.Offset = Vector2.new(-1.2, 0)
        TweenService:Create(
            gradient,
            TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
            { Offset = Vector2.new(1.2, 0) }
        ):Play()
    end)

    return gradient
end

local function lbl(parent, txt, sz, pos, col, fs, font, xalign, zidx)
    local l = Instance.new("TextLabel")
    l.Size = sz
    l.Position = pos
    l.BackgroundTransparency = 1
    l.Text = txt
    l.TextColor3 = col or C.txt0
    l.TextSize = fs or 10
    l.Font = font or Enum.Font.Gotham
    l.TextXAlignment = xalign or Enum.TextXAlignment.Left
    l.TextTruncate = Enum.TextTruncate.AtEnd
    l.ZIndex = zidx or 18
    l.Parent = parent
    return l
end

local function mkBtn(parent, txt, sz, pos, bg, tc, fs, zidx)
    local b = Instance.new("TextButton")
    b.Size = sz
    b.Position = pos
    b.BackgroundColor3 = bg
    b.BorderSizePixel = 0
    b.Text = txt
    b.TextColor3 = tc or C.txt0
    b.TextSize = fs or 10
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = false
    b.ZIndex = zidx or 18
    b.Parent = parent
    return b
end

local function addHover(btn, n, h)
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = h }):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = n }):Play()
    end)
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
corner(ToolbarBtn, 7)
glow(ToolbarBtn, C.borderGlow, 0.5)
stroke(ToolbarBtn, C.border, 1.2)
addHover(ToolbarBtn, C.bg0, C.bg2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6)
ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3
ActiveDot.BorderSizePixel = 0
ActiveDot.ZIndex = 21
ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 356, 0, 384)
Panel.Position = UDim2.new(0.5, -178, 0.5, -192)
Panel.BackgroundColor3 = C.bg0
Panel.BorderSizePixel = 0
Panel.Visible = false
Panel.ClipsDescendants = false
Panel.ZIndex = 15
Panel.Parent = ScreenGui
corner(Panel, 12)
glow(Panel, C.borderGlow, 1)
stroke(Panel, C.border, 1.5)

local mainCard = Instance.new("Frame")
mainCard.Size = UDim2.new(1, 0, 1, 0)
mainCard.BackgroundColor3 = C.bg1
mainCard.BorderSizePixel = 0
mainCard.ZIndex = 16
mainCard.Parent = Panel
corner(mainCard, 12)

lbl(mainCard, "IKYY PART CREATOR", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "INSERT PART LIST + STAGE (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

local partCard = Instance.new("Frame")
partCard.Size = UDim2.new(1, -24, 0, 118)
partCard.Position = UDim2.new(0, 12, 0, 46)
partCard.BackgroundColor3 = C.bg2
partCard.BorderSizePixel = 0
partCard.ClipsDescendants = false
partCard.ZIndex = 20
partCard.Parent = mainCard
corner(partCard, 7)
stroke(partCard, C.border, 1.2)

lbl(partCard, "JENIS PART (LIST)", UDim2.new(0, 140, 0, 14), UDim2.new(0, 8, 0, 6), C.txt1, 8.5, "GothamBold", "Left", 21)

local useCharFront = true
local spawnModeBtn = mkBtn(partCard, "SPAWN: DEPAN", UDim2.new(0, 104, 0, 18), UDim2.new(1, -112, 0, 5), Color3.fromRGB(225, 245, 235), C.ok, 7.5, 21)
corner(spawnModeBtn, 5)
stroke(spawnModeBtn, C.border, 1)

spawnModeBtn.MouseButton1Click:Connect(function()
    useCharFront = not useCharFront
    spawnModeBtn.Text = useCharFront and "SPAWN: DEPAN" or "SPAWN: ORIGIN"
    spawnModeBtn.BackgroundColor3 = useCharFront and Color3.fromRGB(225, 245, 235) or C.bg3
    spawnModeBtn.TextColor3 = useCharFront and C.ok or C.txt2
end)

local selectedPart = PART_LIST[1]
local dropdownBtn = mkBtn(partCard, selectedPart.label .. "  v", UDim2.new(1, -96, 0, 30), UDim2.new(0, 8, 0, 28), C.bg0, C.txt0, 9.5, 22)
corner(dropdownBtn, 6)
stroke(dropdownBtn, C.border, 1)
addHover(dropdownBtn, C.bg0, C.bg4)

local qtyFrame = Instance.new("Frame")
qtyFrame.Size = UDim2.new(0, 74, 0, 30)
qtyFrame.Position = UDim2.new(1, -82, 0, 28)
qtyFrame.BackgroundColor3 = C.bg0
qtyFrame.BorderSizePixel = 0
qtyFrame.ZIndex = 21
qtyFrame.Parent = partCard
corner(qtyFrame, 6)
stroke(qtyFrame, C.border, 1)

lbl(qtyFrame, "QTY", UDim2.new(0, 28, 1, 0), UDim2.new(0, 4, 0, 0), C.txt3, 7.5, "GothamBold", "Left", 22)

local qtyInput = Instance.new("TextBox")
qtyInput.Size = UDim2.new(1, -34, 1, 0)
qtyInput.Position = UDim2.new(0, 30, 0, 0)
qtyInput.BackgroundTransparency = 1
qtyInput.Text = "1"
qtyInput.PlaceholderText = "1"
qtyInput.TextColor3 = C.txt0
qtyInput.Font = Enum.Font.GothamBold
qtyInput.TextSize = 9.5
qtyInput.ClearTextOnFocus = false
qtyInput.ZIndex = 22
qtyInput.Parent = qtyFrame

local insertPartBtn = mkBtn(partCard, "INSERT PART", UDim2.new(1, -16, 0, 38), UDim2.new(0, 8, 0, 68), C.btnWhite, C.txt0, 10.5, 21)
corner(insertPartBtn, 7)
stroke(insertPartBtn, C.border, 1.2)
shimmerBtn(insertPartBtn)
addHover(insertPartBtn, C.btnWhite, C.btnWhiteH)

local dropdownMenu = Instance.new("Frame")
dropdownMenu.Size = UDim2.new(1, -96, 0, #PART_LIST * 30 + 6)
dropdownMenu.Position = UDim2.new(0, 8, 0, 60)
dropdownMenu.BackgroundColor3 = C.bg0
dropdownMenu.BorderSizePixel = 0
dropdownMenu.Visible = false
dropdownMenu.ZIndex = 40
dropdownMenu.Parent = partCard
corner(dropdownMenu, 7)
stroke(dropdownMenu, C.borderHi, 1.4)

local ddLayout = Instance.new("UIListLayout")
ddLayout.Padding = UDim.new(0, 2)
ddLayout.Parent = dropdownMenu

local ddPad = Instance.new("UIPadding")
ddPad.PaddingTop = UDim.new(0, 3)
ddPad.PaddingBottom = UDim.new(0, 3)
ddPad.PaddingLeft = UDim.new(0, 3)
ddPad.PaddingRight = UDim.new(0, 3)
ddPad.Parent = dropdownMenu

for _, item in ipairs(PART_LIST) do
    local optBtn = mkBtn(dropdownMenu, item.label .. "  (" .. item.meta .. ")", UDim2.new(1, 0, 0, 28), UDim2.new(0, 0, 0, 0), C.bg2, C.txt0, 8.5, 41)
    corner(optBtn, 5)
    addHover(optBtn, C.bg2, C.bg4)
    optBtn.MouseButton1Click:Connect(function()
        selectedPart = item
        dropdownBtn.Text = item.label .. "  v"
        dropdownMenu.Visible = false
    end)
end

dropdownBtn.MouseButton1Click:Connect(function()
    dropdownMenu.Visible = not dropdownMenu.Visible
end)

local originCard = Instance.new("Frame")
originCard.Size = UDim2.new(1, -24, 0, 72)
originCard.Position = UDim2.new(0, 12, 0, 172)
originCard.BackgroundColor3 = C.bg2
originCard.BorderSizePixel = 0
originCard.ZIndex = 17
originCard.Parent = mainCard
corner(originCard, 7)
stroke(originCard, C.border, 1.2)

lbl(originCard, "ORIGIN POSITION (X, Y, Z)", UDim2.new(1, -16, 0, 14), UDim2.new(0, 8, 0, 6), C.txt1, 8.5, "GothamBold", "Left")

local function mkAxisBox(labelText, defaultVal, xPos)
    lbl(originCard, labelText, UDim2.new(0, 16, 0, 28), UDim2.new(0, xPos, 0, 25), C.txt2, 9, "GothamBold", "Left")
    local boxFrame = Instance.new("Frame")
    boxFrame.Size = UDim2.new(0, 76, 0, 28)
    boxFrame.Position = UDim2.new(0, xPos + 16, 0, 25)
    boxFrame.BackgroundColor3 = C.bg0
    boxFrame.BorderSizePixel = 0
    boxFrame.ZIndex = 18
    boxFrame.Parent = originCard
    corner(boxFrame, 6)
    stroke(boxFrame, C.border, 1)

    local tb = Instance.new("TextBox")
    tb.Size = UDim2.new(1, -10, 1, 0)
    tb.Position = UDim2.new(0, 5, 0, 0)
    tb.BackgroundTransparency = 1
    tb.Text = tostring(defaultVal)
    tb.PlaceholderText = "0"
    tb.PlaceholderColor3 = C.txt3
    tb.TextColor3 = C.txt0
    tb.Font = Enum.Font.GothamBold
    tb.TextSize = 10
    tb.ClearTextOnFocus = false
    tb.ZIndex = 19
    tb.Parent = boxFrame
    return tb
end

local xInput = mkAxisBox("X", 0, 8)
local yInput = mkAxisBox("Y", 0, 114)
local zInput = mkAxisBox("Z", 0, 220)

local anchorState = true
local anchorToggleBtn = mkBtn(mainCard, "ANCHOR: ON", UDim2.new(0.5, -15, 0, 28), UDim2.new(0, 12, 0, 252), Color3.fromRGB(225, 245, 235), C.ok, 8.5)
corner(anchorToggleBtn, 7)
stroke(anchorToggleBtn, C.border, 1)

local clearOld = true
local clearToggleBtn = mkBtn(mainCard, "CLEAR OLD: ON", UDim2.new(0.5, -15, 0, 28), UDim2.new(0.5, 3, 0, 252), Color3.fromRGB(225, 245, 235), C.ok, 8.5)
corner(clearToggleBtn, 7)
stroke(clearToggleBtn, C.border, 1)

local buildBtn = mkBtn(mainCard, "BUILD STAGE", UDim2.new(1, -24, 0, 28), UDim2.new(0, 12, 0, 286), C.bg2, C.txt0, 9)
corner(buildBtn, 7)
stroke(buildBtn, C.border, 1)
addHover(buildBtn, C.bg2, C.bg4)

local resetBtn = mkBtn(mainCard, "RESET STAGE", UDim2.new(0.5, -15, 0, 28), UDim2.new(0, 12, 0, 320), C.bg3, C.txt0, 8.5)
corner(resetBtn, 7)
stroke(resetBtn, C.border, 1)
addHover(resetBtn, C.bg3, C.bg4)

local exportBtn = mkBtn(mainCard, "EXPORT JSON", UDim2.new(0.5, -15, 0, 28), UDim2.new(0.5, 3, 0, 320), C.bg2, C.txt0, 8.5)
corner(exportBtn, 7)
stroke(exportBtn, C.border, 1)
addHover(exportBtn, C.bg2, C.bg4)

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 26)
statusCard.Position = UDim2.new(0, 12, 0, 353)
statusCard.BackgroundColor3 = C.bg2
statusCard.BorderSizePixel = 0
statusCard.ZIndex = 17
statusCard.Parent = mainCard
corner(statusCard, 7)
stroke(statusCard, C.border, 1.2)

local statusLbl = lbl(statusCard, "READY — ANCHOR: ON (aman di runtime)", UDim2.new(1, -14, 1, 0), UDim2.new(0, 7, 0, 0), C.txt0, 8.5, "GothamBold", "Left")

anchorToggleBtn.MouseButton1Click:Connect(function()
    anchorState = not anchorState
    anchorToggleBtn.Text = anchorState and "ANCHOR: ON" or "ANCHOR: OFF"
    anchorToggleBtn.BackgroundColor3 = anchorState and Color3.fromRGB(225, 245, 235) or C.bg3
    anchorToggleBtn.TextColor3 = anchorState and C.ok or C.txt2
    local updated = IKYYStage.setAllAnchored(anchorState)
    statusLbl.Text = string.format("ANCHOR %s (%d part)", anchorState and "ON" or "OFF", updated)
    statusLbl.TextColor3 = anchorState and C.ok or C.warn
end)

clearToggleBtn.MouseButton1Click:Connect(function()
    clearOld = not clearOld
    clearToggleBtn.Text = clearOld and "CLEAR OLD: ON" or "CLEAR OLD: OFF"
    clearToggleBtn.BackgroundColor3 = clearOld and Color3.fromRGB(225, 245, 235) or C.bg2
    clearToggleBtn.TextColor3 = clearOld and C.ok or C.txt2
end)

insertPartBtn.MouseButton1Click:Connect(function()
    dropdownMenu.Visible = false
    local ox = tonumber(xInput.Text) or 0
    local oy = tonumber(yInput.Text) or 0
    local oz = tonumber(zInput.Text) or 0
    local created = IKYYStage.insertBasicPart(selectedPart.key, { ox, oy, oz }, useCharFront, qtyInput.Text, anchorState)
    if created[1] then
        local p = created[1].Position
        statusLbl.Text = string.format("INSERT %s (%d) @ %.1f, %.1f, %.1f", selectedPart.label, #created, p.X, p.Y, p.Z)
        statusLbl.TextColor3 = C.ok
    else
        statusLbl.Text = "INSERT GAGAL"
        statusLbl.TextColor3 = C.warn
    end
end)

buildBtn.MouseButton1Click:Connect(function()
    dropdownMenu.Visible = false
    local ox = tonumber(xInput.Text) or 0
    local oy = tonumber(yInput.Text) or 0
    local oz = tonumber(zInput.Text) or 0
    local _, created = IKYYStage.buildPreset({ ox, oy, oz }, clearOld, anchorState)
    statusLbl.Text = string.format("BUILT: %d part(s) @ (%.0f, %.0f, %.0f)", #created, ox, oy, oz)
    statusLbl.TextColor3 = C.ok
end)

resetBtn.MouseButton1Click:Connect(function()
    dropdownMenu.Visible = false
    local removed = IKYYStage.clearStage()
    statusLbl.Text = removed and "STAGE CLEARED" or "TIDAK ADA STAGE UNTUK DIHAPUS"
    statusLbl.TextColor3 = removed and C.ok or C.warn
end)

exportBtn.MouseButton1Click:Connect(function()
    dropdownMenu.Visible = false
    local encoded, count = IKYYStage.exportSnapshot("ikyy_stage_snapshot.json")
    if encoded then
        statusLbl.Text = string.format("EXPORTED: %d part(s) -> JSON", count)
        statusLbl.TextColor3 = C.ok
    else
        statusLbl.Text = "EXPORT GAGAL: Belum ada part di folder"
        statusLbl.TextColor3 = C.warn
    end
end)

local panelOpen = false
local function togglePanel(f)
    if f ~= nil then
        panelOpen = f
    else
        panelOpen = not panelOpen
    end
    if not panelOpen then
        dropdownMenu.Visible = false
    end
    Panel.Visible = panelOpen
    ActiveDot.BackgroundColor3 = panelOpen and C.ok or C.txt3
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)
CloseBtn.MouseButton1Click:Connect(function() togglePanel(false) end)

local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        drag = true
        dragStart = i.Position
        startPos = Panel.Position
    end
end)

Panel.InputChanged:Connect(function(i)
    if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseMovement) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

Panel.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
        drag = false
    end
end)

togglePanel(false)
print("[IKYY Studio] Part Creator GUI " .. VERSION .. " loaded!")
