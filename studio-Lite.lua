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
local VERSION = "v1.1-STAGE-PARTS"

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

local PART_PRESETS = {
    Blok = {
        ClassName = "Part",
        Shape = Enum.PartType.Block,
        Size = Vector3.new(4, 1.2, 2),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.SmoothPlastic,
    },
    Ball = {
        ClassName = "Part",
        Shape = Enum.PartType.Ball,
        Size = Vector3.new(4, 4, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.SmoothPlastic,
    },
    Silinder = {
        ClassName = "Part",
        Shape = Enum.PartType.Cylinder,
        Size = Vector3.new(4, 3, 3),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.SmoothPlastic,
        Rot = Vector3.new(0, 0, 90),
    },
    Baji = {
        ClassName = "WedgePart",
        Size = Vector3.new(4, 2, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.SmoothPlastic,
    },
    BajiSudut = {
        ClassName = "CornerWedgePart",
        Size = Vector3.new(4, 2, 4),
        Color = Color3.fromRGB(163, 162, 165),
        Material = Enum.Material.SmoothPlastic,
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

function IKYYStage.createPart(spec, parent)
    local ok, part = pcall(Instance.new, spec.ClassName or "Part")
    if not ok or not part then
        return nil
    end

    part.Name = spec.Name or "StagePart"
    trySet(part, "Anchored", spec.Anchored ~= false)
    trySet(part, "CanCollide", spec.CanCollide ~= false)
    trySet(part, "Material", spec.Material or Enum.Material.SmoothPlastic)
    trySet(part, "TopSurface", Enum.SurfaceType.Smooth)
    trySet(part, "BottomSurface", Enum.SurfaceType.Smooth)

    if spec.Shape and part:IsA("Part") then
        trySet(part, "Shape", spec.Shape)
    end
    if spec.Size then
        trySet(part, "Size", typeof(spec.Size) == "Vector3" and spec.Size or toVector3(spec.Size))
    end
    if spec.Color then
        trySet(part, "Color", typeof(spec.Color) == "Color3" and spec.Color or toColor3(spec.Color))
    end
    if spec.Transparency ~= nil then
        trySet(part, "Transparency", spec.Transparency)
    end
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

function IKYYStage.insertBasicPart(kind, originPos, useCharFront, count)
    local preset = PART_PRESETS[kind] or PART_PRESETS.Blok
    local root = IKYYStage.getRoot(false)
    local qty = math.clamp(math.floor(tonumber(count) or 1), 1, 25)
    local created = {}

    local baseCF
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if useCharFront and hrp then
        baseCF = hrp.CFrame * CFrame.new(0, 0, -8)
    else
        local o = originPos or { 0, 0, 0 }
        baseCF = CFrame.new(o[1], o[2] + (preset.Size.Y * 0.5), o[3])
    end

    for i = 1, qty do
        local offsetCF = baseCF * CFrame.new((i - 1) * (preset.Size.X + 1.5), 0, 0)
        if preset.Rot then
            offsetCF *= CFrame.Angles(
                math.rad(preset.Rot.X),
                math.rad(preset.Rot.Y),
                math.rad(preset.Rot.Z)
            )
        end
        local obj = IKYYStage.createPart({
            Name = kind .. "_" .. tostring(i),
            ClassName = preset.ClassName,
            Shape = preset.Shape,
            Size = preset.Size,
            Color = preset.Color,
            Material = preset.Material,
            CFrame = offsetCF,
            Attributes = { Role = "InsertPart", Kind = kind },
        }, root)
        if obj then
            table.insert(created, obj)
        end
    end

    return created
end

function IKYYStage.buildPreset(originPos, clearExisting)
    local o = originPos or { 0, 0, 0 }
    local root = IKYYStage.getRoot(clearExisting == true)

    local specs = {
        {
            Name = "MainDeck",
            Size = { 36, 1.5, 24 },
            Pos = { o[1], o[2] + 0.75, o[3] },
            Color = { 18, 20, 26 },
            Material = Enum.Material.SmoothPlastic,
            Attributes = { Role = "Deck" },
        },
        {
            Name = "FrontTrim_Cyan",
            Size = { 36, 0.35, 0.6 },
            Pos = { o[1], o[2] + 1.45, o[3] + 11.75 },
            Color = { 0, 229, 255 },
            Material = Enum.Material.Neon,
            Attributes = { Role = "Trim" },
        },
        {
            Name = "Ramp_Left",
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
            ClassName = "TrussPart",
            Size = { 2, 14, 2 },
            Pos = { o[1] - 15, o[2] + 8.5, o[3] - 9 },
            Color = { 235, 240, 248 },
            Attributes = { Role = "Rig" },
        },
        {
            Name = "Rig_Right",
            ClassName = "TrussPart",
            Size = { 2, 14, 2 },
            Pos = { o[1] + 15, o[2] + 8.5, o[3] - 9 },
            Color = { 235, 240, 248 },
            Attributes = { Role = "Rig" },
        },
        {
            Name = "TopHeader",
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

local function lbl(parent, txt, sz, pos, col, fs, font, xalign)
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
    l.ZIndex = 18
    l.Parent = parent
    return l
end

local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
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
    b.ZIndex = 18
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
Panel.Size = UDim2.new(0, 356, 0, 388)
Panel.Position = UDim2.new(0.5, -178, 0.5, -194)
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

lbl(mainCard, "IKYY STAGE BUILDER", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "STAGE + SISIPKAN PART (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

local originCard = Instance.new("Frame")
originCard.Size = UDim2.new(1, -24, 0, 72)
originCard.Position = UDim2.new(0, 12, 0, 46)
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

-- Sisipkan Part Card (Blok, Ball, Silinder, Baji, Baji Sudut)
local partCard = Instance.new("Frame")
partCard.Size = UDim2.new(1, -24, 0, 124)
partCard.Position = UDim2.new(0, 12, 0, 124)
partCard.BackgroundColor3 = C.bg2
partCard.BorderSizePixel = 0
partCard.ZIndex = 17
partCard.Parent = mainCard
corner(partCard, 7)
stroke(partCard, C.border, 1.2)

lbl(partCard, "SISIPKAN PART", UDim2.new(0, 120, 0, 14), UDim2.new(0, 8, 0, 6), C.txt1, 8.5, "GothamBold", "Left")

local useCharFront = true
local spawnModeBtn = mkBtn(partCard, "SPAWN: DEPAN", UDim2.new(0, 96, 0, 18), UDim2.new(1, -104, 0, 5), Color3.fromRGB(225, 245, 235), C.ok, 7.5)
corner(spawnModeBtn, 5)
stroke(spawnModeBtn, C.border, 1)

spawnModeBtn.MouseButton1Click:Connect(function()
    useCharFront = not useCharFront
    spawnModeBtn.Text = useCharFront and "SPAWN: DEPAN" or "SPAWN: ORIGIN"
    spawnModeBtn.BackgroundColor3 = useCharFront and Color3.fromRGB(225, 245, 235) or C.bg3
    spawnModeBtn.TextColor3 = useCharFront and C.ok or C.txt2
end)

local qtyFrame = Instance.new("Frame")
qtyFrame.Size = UDim2.new(0, 54, 0, 22)
qtyFrame.Position = UDim2.new(1, -62, 0, 28)
qtyFrame.BackgroundColor3 = C.bg0
qtyFrame.BorderSizePixel = 0
qtyFrame.ZIndex = 18
qtyFrame.Parent = partCard
corner(qtyFrame, 5)
stroke(qtyFrame, C.border, 1)

local qtyInput = Instance.new("TextBox")
qtyInput.Size = UDim2.new(1, -8, 1, 0)
qtyInput.Position = UDim2.new(0, 4, 0, 0)
qtyInput.BackgroundTransparency = 1
qtyInput.Text = "1"
qtyInput.PlaceholderText = "1"
qtyInput.TextColor3 = C.txt0
qtyInput.Font = Enum.Font.GothamBold
qtyInput.TextSize = 9
qtyInput.ClearTextOnFocus = false
qtyInput.ZIndex = 19
qtyInput.Parent = qtyFrame

lbl(partCard, "QTY", UDim2.new(0, 32, 0, 22), UDim2.new(1, -96, 0, 28), C.txt2, 8, "GothamBold", "Right")

local partKinds = {
    { key = "Blok",      label = "Blok" },
    { key = "Ball",      label = "Ball" },
    { key = "Silinder",  label = "Silinder" },
    { key = "Baji",      label = "Baji" },
    { key = "BajiSudut", label = "Baji Sudut" },
}

for idx, item in ipairs(partKinds) do
    local col = (idx - 1) % 3
    local row = math.floor((idx - 1) / 3)
    local w = (row == 0) and 76 or 116
    local xPos = (row == 0) and (8 + col * 82) or (8 + col * 122)
    local yPos = 28 + row * 34

    local btn = mkBtn(partCard, item.label, UDim2.new(0, w, 0, 28), UDim2.new(0, xPos, 0, yPos), C.bg0, C.txt0, 8.5)
    if row == 0 then
        btn.Size = UDim2.new(0, 74, 0, 28)
        btn.Position = UDim2.new(0, 8 + col * 79, 0, yPos)
    end
    corner(btn, 6)
    stroke(btn, C.border, 1)
    addHover(btn, C.bg0, C.bg4)

    btn.MouseButton1Click:Connect(function()
        local ox = tonumber(xInput.Text) or 0
        local oy = tonumber(yInput.Text) or 0
        local oz = tonumber(zInput.Text) or 0
        local created = IKYYStage.insertBasicPart(item.key, { ox, oy, oz }, useCharFront, qtyInput.Text)
        statusLbl.Text = string.format("INSERT %s: %d part(s)", item.label, #created)
        statusLbl.TextColor3 = C.ok
    end)
end

local clearOld = true
local clearToggleBtn = mkBtn(mainCard, "CLEAR OLD: ON", UDim2.new(1, -24, 0, 26), UDim2.new(0, 12, 0, 254), Color3.fromRGB(225, 245, 235), C.ok, 8.5)
corner(clearToggleBtn, 7)
stroke(clearToggleBtn, C.border, 1)

clearToggleBtn.MouseButton1Click:Connect(function()
    clearOld = not clearOld
    clearToggleBtn.Text = clearOld and "CLEAR OLD: ON" or "CLEAR OLD: OFF"
    clearToggleBtn.BackgroundColor3 = clearOld and Color3.fromRGB(225, 245, 235) or C.bg2
    clearToggleBtn.TextColor3 = clearOld and C.ok or C.txt2
end)

local buildBtn = mkBtn(mainCard, "BUILD STAGE", UDim2.new(1, -24, 0, 32), UDim2.new(0, 12, 0, 286), C.btnWhite, C.txt0, 10)
corner(buildBtn, 7)
stroke(buildBtn, C.border, 1.2)
shimmerBtn(buildBtn)
addHover(buildBtn, C.btnWhite, C.btnWhiteH)

local resetBtn = mkBtn(mainCard, "RESET STAGE", UDim2.new(0.5, -15, 0, 28), UDim2.new(0, 12, 0, 324), C.bg3, C.txt0, 8.5)
corner(resetBtn, 7)
stroke(resetBtn, C.border, 1)
addHover(resetBtn, C.bg3, C.bg4)

local exportBtn = mkBtn(mainCard, "EXPORT JSON", UDim2.new(0.5, -15, 0, 28), UDim2.new(0.5, 3, 0, 324), C.bg2, C.txt0, 8.5)
corner(exportBtn, 7)
stroke(exportBtn, C.border, 1)
addHover(exportBtn, C.bg2, C.bg4)

local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 26)
statusCard.Position = UDim2.new(0, 12, 0, 356)
statusCard.BackgroundColor3 = C.bg2
statusCard.BorderSizePixel = 0
statusCard.ZIndex = 17
statusCard.Parent = mainCard
corner(statusCard, 7)
stroke(statusCard, C.border, 1.2)

statusLbl = lbl(statusCard, "READY — Folder: " .. IKYYStage.FolderName, UDim2.new(1, -14, 1, 0), UDim2.new(0, 7, 0, 0), C.txt0, 8.5, "GothamBold", "Left")

buildBtn.MouseButton1Click:Connect(function()
    local ox = tonumber(xInput.Text) or 0
    local oy = tonumber(yInput.Text) or 0
    local oz = tonumber(zInput.Text) or 0
    local _, created = IKYYStage.buildPreset({ ox, oy, oz }, clearOld)
    statusLbl.Text = string.format("BUILT: %d part(s) @ (%.0f, %.0f, %.0f)", #created, ox, oy, oz)
    statusLbl.TextColor3 = C.ok
end)

resetBtn.MouseButton1Click:Connect(function()
    local removed = IKYYStage.clearStage()
    statusLbl.Text = removed and "STAGE CLEARED" or "TIDAK ADA STAGE UNTUK DIHAPUS"
    statusLbl.TextColor3 = removed and C.ok or C.warn
end)

exportBtn.MouseButton1Click:Connect(function()
    local encoded, count = IKYYStage.exportSnapshot("ikyy_stage_snapshot.json")
    if encoded then
        statusLbl.Text = string.format("EXPORTED: %d part(s) -> JSON", count)
        statusLbl.TextColor3 = C.ok
    else
        statusLbl.Text = "EXPORT GAGAL: Build stage dulu"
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
print("[IKYY Studio] Stage & Part Builder GUI " .. VERSION .. " loaded!")
