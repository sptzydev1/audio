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
local VERSION = "v2.4-MESHPART"
local DEFAULT_MESH_ID = "rbxassetid://11294911" -- fallback mesh (bisa diganti di UI)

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
IKYYStage.InsertedParts = {}
IKYYStage.CurrentMeshId = DEFAULT_MESH_ID

local PART_LIST = {
    { key = "Blok",      label = "Blok" },
    { key = "Ball",      label = "Ball" },
    { key = "Silinder",  label = "Silinder" },
    { key = "Baji",      label = "Baji" },
    { key = "BajiSudut", label = "Baji Sudut" },
    { key = "MeshPart",  label = "MeshPart" },
}

local PART_PRESETS = {
    Blok = {
        ClassName = "Part",
        Shape = Enum.PartType.Block,
        Size = Vector3.new(4, 1, 2),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = false,
    },
    Ball = {
        ClassName = "Part",
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(4, 4, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = false,
    },
    Silinder = {
        ClassName = "Part",
        Shape = Enum.PartType.Cylinder,
        Size = Vector3.new(4, 1, 1),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = false,
    },
    Baji = {
        ClassName = "WedgePart",
        Size = Vector3.new(4, 1, 2),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = false,
    },
    BajiSudut = {
        ClassName = "CornerWedgePart",
        Size = Vector3.new(2, 1, 2),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = false,
    },
    MeshPart = {
        ClassName = "MeshPart",
        Size = Vector3.new(4, 4, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.Plastic,
        Anchored = false,
        MeshId = DEFAULT_MESH_ID,
    },
}

local function normalizeAssetId(raw, fallback)
    local s = tostring(raw or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if s == "" then
        return fallback or ""
    end
    if s:match("^rbxassetid://") or s:match("^rbxasset://") or s:match("^https?://") then
        return s
    end
    local digits = s:match("%d+")
    if digits then
        return "rbxassetid://" .. digits
    end
    return fallback or ""
end

local function trySet(inst, prop, val)
    pcall(function()
        inst[prop] = val
    end)
end

local function resetAssemblyVelocity(part)
    if part and part:IsA("BasePart") then
        pcall(function()
            part.AssemblyLinearVelocity = Vector3.zero
            part.AssemblyAngularVelocity = Vector3.zero
        end)
    end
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

local function findTemplateMeshPart()
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("MeshPart") then
            local ok, clone = pcall(function() return d:Clone() end)
            if ok and clone then
                for _, c in ipairs(clone:GetChildren()) do
                    pcall(function() c:Destroy() end)
                end
                return clone
            end
        end
    end
    return nil
end

local function applyDefaultPartProps(part, spec)
    part.Name = spec.Name or "Part"
    local anchored = (spec.Anchored ~= nil) and spec.Anchored or false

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

    if spec.Shape and part:IsA("Part") then
        trySet(part, "Shape", spec.Shape)
    end
    if spec.Size then
        trySet(part, "Size", typeof(spec.Size) == "Vector3" and spec.Size or toVector3(spec.Size))
    end
    if spec.Color then
        trySet(part, "Color", typeof(spec.Color) == "Color3" and spec.Color or toColor3(spec.Color))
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
    resetAssemblyVelocity(part)
end

function IKYYStage.createPart(spec, parent)
    local className = spec.ClassName or "Part"
    local part, usedFallbackMesh = nil, false

    if className == "MeshPart" then
        local template = findTemplateMeshPart()
        if template then
            part = template
        else
            local okM, mp = pcall(Instance.new, "MeshPart")
            if okM and mp then
                part = mp
            end
        end

        if part then
            local meshId = normalizeAssetId(spec.MeshId, DEFAULT_MESH_ID)
            local setOk = pcall(function() part.MeshId = meshId end)
            if not setOk and typeof(setfflag) == "nil" then
                -- beberapa executor memblokir write MeshId pada MeshPart baru
            end
            if spec.TextureId and spec.TextureId ~= "" then
                trySet(part, "TextureID", normalizeAssetId(spec.TextureId, ""))
            end
            pcall(function() part:SetAttribute("MeshId", meshId) end)
        else
            local okP, p = pcall(Instance.new, "Part")
            if not okP or not p then return nil end
            part = p
            usedFallbackMesh = true
            local sm = Instance.new("SpecialMesh")
            sm.MeshType = Enum.MeshType.FileMesh
            sm.MeshId = normalizeAssetId(spec.MeshId, DEFAULT_MESH_ID)
            if spec.TextureId and spec.TextureId ~= "" then
                sm.TextureId = normalizeAssetId(spec.TextureId, "")
            end
            sm.Parent = part
        end
    else
        local ok, p = pcall(Instance.new, className)
        if not ok or not p then
            return nil
        end
        part = p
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

    if usedFallbackMesh then
        pcall(function() part:SetAttribute("MeshFallback", "SpecialMesh") end)
    end

    part.Parent = parent
    resetAssemblyVelocity(part)
    task.defer(function()
        resetAssemblyVelocity(part)
    end)
    return part, usedFallbackMesh
end

local function cleanupInsertedRefs()
    local alive = {}
    for _, inst in ipairs(IKYYStage.InsertedParts) do
        if typeof(inst) == "Instance" and inst.Parent ~= nil then
            table.insert(alive, inst)
        end
    end
    IKYYStage.InsertedParts = alive
end

function IKYYStage.setAllAnchored(anchored)
    cleanupInsertedRefs()
    local count = 0

    local function applyToPart(d)
        if d:IsA("BasePart") then
            trySet(d, "Anchored", anchored)
            resetAssemblyVelocity(d)
            count += 1
        end
    end

    for _, inst in ipairs(IKYYStage.InsertedParts) do
        applyToPart(inst)
    end

    local root = workspace:FindFirstChild(IKYYStage.FolderName)
    if root then
        for _, d in ipairs(root:GetDescendants()) do
            applyToPart(d)
        end
    end

    return count
end

local function getStudioLiteSpawnPos(sizeY)
    local cam = workspace.CurrentCamera
    local char = LocalPlayer.Character
    local root = workspace:FindFirstChild(IKYYStage.FolderName)

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    rayParams.FilterDescendantsInstances = { char, root }

    if cam then
        local camCF = cam.CFrame
        local hit = workspace:Raycast(camCF.Position, camCF.LookVector * 80, rayParams)
        local p = hit and hit.Position or (camCF.Position + camCF.LookVector * 16)
        local floorHit = workspace:Raycast(p + Vector3.new(0, 10, 0), Vector3.new(0, -40, 0), rayParams)
        local baseY = floorHit and floorHit.Position.Y or p.Y
        return Vector3.new(p.X, baseY + (sizeY * 0.5), p.Z)
    end

    return Vector3.new(0, sizeY * 0.5, 0)
end

function IKYYStage.insertStudioPart(kind, anchored, meshIdOverride)
    local preset = PART_PRESETS[kind] or PART_PRESETS.Blok
    local spawnPos = getStudioLiteSpawnPos(preset.Size.Y)
    local meshId = kind == "MeshPart" and normalizeAssetId(meshIdOverride or IKYYStage.CurrentMeshId, DEFAULT_MESH_ID) or nil

    local obj, fallback = IKYYStage.createPart({
        Name = kind == "MeshPart" and "MeshPart" or "Part",
        ClassName = preset.ClassName,
        Shape = preset.Shape,
        Size = preset.Size,
        Color = preset.Color,
        Material = preset.Material,
        Anchored = anchored == true,
        MeshId = meshId,
        CFrame = CFrame.new(spawnPos),
    }, workspace)

    if obj then
        table.insert(IKYYStage.InsertedParts, obj)
    end
    return obj, fallback
end

function IKYYStage.buildPreset(originPos, clearExisting)
    local o = originPos or { 0, 0, 0 }
    local root = IKYYStage.getRoot(clearExisting == true)

    local specs = {
        {
            Name = "MainDeck",
            Anchored = true,
            Size = { 36, 1.5, 24 },
            Pos = { o[1], o[2] + 0.75, o[3] },
            Color = { 18, 20, 26 },
            Material = Enum.Material.SmoothPlastic,
            Attributes = { Role = "Deck" },
        },
        {
            Name = "FrontTrim_Cyan",
            Anchored = true,
            Size = { 36, 0.35, 0.6 },
            Pos = { o[1], o[2] + 1.45, o[3] + 11.75 },
            Color = { 0, 229, 255 },
            Material = Enum.Material.Neon,
            Attributes = { Role = "Trim" },
        },
        {
            Name = "Ramp_Left",
            Anchored = true,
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
            Anchored = true,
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
            Anchored = true,
            ClassName = "TrussPart",
            Size = { 2, 14, 2 },
            Pos = { o[1] - 15, o[2] + 8.5, o[3] - 9 },
            Color = { 235, 240, 248 },
            Attributes = { Role = "Rig" },
        },
        {
            Name = "Rig_Right",
            Anchored = true,
            ClassName = "TrussPart",
            Size = { 2, 14, 2 },
            Pos = { o[1] + 15, o[2] + 8.5, o[3] - 9 },
            Color = { 235, 240, 248 },
            Attributes = { Role = "Rig" },
        },
        {
            Name = "TopHeader",
            Anchored = true,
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
    local removed = false
    local root = workspace:FindFirstChild(IKYYStage.FolderName)
    if root then
        root:Destroy()
        removed = true
    end
    for _, inst in ipairs(IKYYStage.InsertedParts) do
        if typeof(inst) == "Instance" and inst.Parent then
            pcall(function() inst:Destroy() end)
            removed = true
        end
    end
    IKYYStage.InsertedParts = {}
    return removed
end

function IKYYStage.exportSnapshot(fileName)
    cleanupInsertedRefs()
    local items = {}

    local function pushPart(d)
        if not d:IsA("BasePart") then return end
        local pos = d.Position
        local col = d.Color
        local shapeName = d:IsA("Part") and d.Shape.Name or d.ClassName
        local meshId = nil
        if d:IsA("MeshPart") then
            meshId = d.MeshId
        else
            local sm = d:FindFirstChildOfClass("SpecialMesh")
            if sm then meshId = sm.MeshId end
        end
        table.insert(items, {
            Name = d.Name,
            ClassName = d.ClassName,
            Shape = shapeName,
            MeshId = meshId,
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

    for _, inst in ipairs(IKYYStage.InsertedParts) do
        pushPart(inst)
    end

    local root = workspace:FindFirstChild(IKYYStage.FolderName)
    if root then
        for _, d in ipairs(root:GetDescendants()) do
            pushPart(d)
        end
    end

    if #items == 0 then
        return nil, 0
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
Panel.Size = UDim2.new(0, 260, 0, 366)
Panel.Position = UDim2.new(0.5, -130, 0.5, -183)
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

lbl(mainCard, "SISIPKAN PART", UDim2.new(1, -48, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, VERSION, UDim2.new(1, -48, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

local listCard = Instance.new("Frame")
listCard.Size = UDim2.new(1, -24, 0, 198)
listCard.Position = UDim2.new(0, 12, 0, 44)
listCard.BackgroundColor3 = C.bg0
listCard.BorderSizePixel = 0
listCard.ZIndex = 17
listCard.Parent = mainCard
corner(listCard, 8)
stroke(listCard, C.border, 1.2)

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 3)
listLayout.Parent = listCard

local listPad = Instance.new("UIPadding")
listPad.PaddingTop = UDim.new(0, 4)
listPad.PaddingBottom = UDim.new(0, 4)
listPad.PaddingLeft = UDim.new(0, 4)
listPad.PaddingRight = UDim.new(0, 4)
listPad.Parent = listCard

local anchorState = false
local statusLbl
local meshInput

for _, item in ipairs(PART_LIST) do
    local optBtn = mkBtn(listCard, item.label, UDim2.new(1, 0, 0, 29), UDim2.new(0, 0, 0, 0), C.bg2, C.txt0, 10, 19)
    corner(optBtn, 6)
    addHover(optBtn, C.bg2, C.bg4)
    optBtn.MouseButton1Click:Connect(function()
        local meshOverride = meshInput and meshInput.Text or IKYYStage.CurrentMeshId
        IKYYStage.CurrentMeshId = normalizeAssetId(meshOverride, DEFAULT_MESH_ID)
        local obj, fallback = IKYYStage.insertStudioPart(item.key, anchorState, IKYYStage.CurrentMeshId)
        if obj and statusLbl then
            local p = obj.Position
            local suffix = fallback and " (SpecialMesh)" or ""
            statusLbl.Text = string.format("%s%s @ %.1f, %.1f, %.1f", item.label, suffix, p.X, p.Y, p.Z)
            statusLbl.TextColor3 = C.ok
        end
    end)
end

local meshFrame = Instance.new("Frame")
meshFrame.Size = UDim2.new(1, -24, 0, 26)
meshFrame.Position = UDim2.new(0, 12, 0, 247)
meshFrame.BackgroundColor3 = C.bg0
meshFrame.BorderSizePixel = 0
meshFrame.ZIndex = 17
meshFrame.Parent = mainCard
corner(meshFrame, 6)
stroke(meshFrame, C.border, 1)

lbl(meshFrame, "MESH ID", UDim2.new(0, 52, 1, 0), UDim2.new(0, 6, 0, 0), C.txt2, 8, "GothamBold", "Left", 18)

meshInput = Instance.new("TextBox")
meshInput.Size = UDim2.new(1, -64, 1, 0)
meshInput.Position = UDim2.new(0, 58, 0, 0)
meshInput.BackgroundTransparency = 1
meshInput.Text = DEFAULT_MESH_ID
meshInput.PlaceholderText = "rbxassetid://..."
meshInput.TextColor3 = C.txt0
meshInput.Font = Enum.Font.Gotham
meshInput.TextSize = 8.5
meshInput.ClearTextOnFocus = false
meshInput.ZIndex = 19
meshInput.Parent = meshFrame

local anchorToggleBtn = mkBtn(mainCard, "ANCHOR: OFF", UDim2.new(0.5, -15, 0, 26), UDim2.new(0, 12, 0, 278), C.bg3, C.txt2, 8.5)
corner(anchorToggleBtn, 6)
stroke(anchorToggleBtn, C.border, 1)

local resetBtn = mkBtn(mainCard, "RESET", UDim2.new(0.5, -15, 0, 26), UDim2.new(0.5, 3, 0, 278), C.bg3, C.txt0, 8.5)
corner(resetBtn, 6)
stroke(resetBtn, C.border, 1)
addHover(resetBtn, C.bg3, C.bg4)

local buildBtn = mkBtn(mainCard, "STAGE", UDim2.new(0.5, -15, 0, 24), UDim2.new(0, 12, 0, 309), C.bg2, C.txt0, 8.5)
corner(buildBtn, 6)
stroke(buildBtn, C.border, 1)
addHover(buildBtn, C.bg2, C.bg4)

local exportBtn = mkBtn(mainCard, "EXPORT JSON", UDim2.new(0.5, -15, 0, 24), UDim2.new(0.5, 3, 0, 309), C.bg2, C.txt0, 8.5)
corner(exportBtn, 6)
stroke(exportBtn, C.border, 1)
addHover(exportBtn, C.bg2, C.bg4)

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 24)
statusCard.Position = UDim2.new(0, 12, 0, 337)
statusCard.BackgroundColor3 = C.bg2
statusCard.BorderSizePixel = 0
statusCard.ZIndex = 17
statusCard.Parent = mainCard
corner(statusCard, 6)
stroke(statusCard, C.border, 1.2)

statusLbl = lbl(statusCard, "Klik part untuk langsung insert", UDim2.new(1, -12, 1, 0), UDim2.new(0, 6, 0, 0), C.txt0, 8.5, "GothamBold", "Left")

anchorToggleBtn.MouseButton1Click:Connect(function()
    anchorState = not anchorState
    anchorToggleBtn.Text = anchorState and "ANCHOR: ON" or "ANCHOR: OFF"
    anchorToggleBtn.BackgroundColor3 = anchorState and Color3.fromRGB(225, 245, 235) or C.bg3
    anchorToggleBtn.TextColor3 = anchorState and C.ok or C.txt2
    local updated = IKYYStage.setAllAnchored(anchorState)
    statusLbl.Text = string.format("ANCHOR %s (%d part)", anchorState and "ON" or "OFF", updated)
    statusLbl.TextColor3 = anchorState and C.ok or C.warn
end)

resetBtn.MouseButton1Click:Connect(function()
    local removed = IKYYStage.clearStage()
    statusLbl.Text = removed and "CLEARED" or "TIDAK ADA PART"
    statusLbl.TextColor3 = removed and C.ok or C.warn
end)

buildBtn.MouseButton1Click:Connect(function()
    local _, created = IKYYStage.buildPreset({ 0, 0, 0 }, true)
    statusLbl.Text = string.format("STAGE BUILT (%d part)", #created)
    statusLbl.TextColor3 = C.ok
end)

exportBtn.MouseButton1Click:Connect(function()
    local encoded, count = IKYYStage.exportSnapshot("ikyy_stage_snapshot.json")
    if encoded then
        statusLbl.Text = string.format("EXPORTED: %d part", count)
        statusLbl.TextColor3 = C.ok
    else
        statusLbl.Text = "BELUM ADA PART"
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
