-- ==== IKYY PANEL version 1.0 (JAIL V1 & JAIL V2) by ikyy

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local TweenService      = game:GetService("TweenService")
local CoreGui           = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")

local VERSION = "version 1.0"

-- ════════════════════════════════
--   PALETTE (White & Soft Gray — IKYY Style)
-- ════════════════════════════════
local C = {
    bg0        = Color3.fromRGB(255, 255, 255),
    bg1        = Color3.fromRGB(250, 250, 252),
    bg2        = Color3.fromRGB(244, 244, 247),
    bg3        = Color3.fromRGB(238, 238, 242),
    bg4        = Color3.fromRGB(228, 228, 235),
    border     = Color3.fromRGB(215, 215, 222),
    borderGlow = Color3.fromRGB(220, 220, 228),
    btnWhite   = Color3.fromRGB(242, 242, 246),
    btnWhiteH  = Color3.fromRGB(228, 228, 235),
    txt0       = Color3.fromRGB(15,  15,  15),
    txt1       = Color3.fromRGB(25,  25,  25),
    txt2       = Color3.fromRGB(55,  55,  55),
    txt3       = Color3.fromRGB(90,  90,  90),
    ok         = Color3.fromRGB(20,  120, 70),
    v2         = Color3.fromRGB(35,  95,  175),
    off        = Color3.fromRGB(185, 185, 195),
}

-- Bersihkan UI lama
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_PANEL" }) do
    local old = CoreDest:FindFirstChild(name)
    if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_PANEL"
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
        local tween = TweenService:Create(
            gradient,
            TweenInfo.new(2.5, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
            { Offset = Vector2.new(1, 0) }
        )
        tween:Play()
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
        local tween = TweenService:Create(
            gradient,
            TweenInfo.new(2.8, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
            { Offset = Vector2.new(1.2, 0) }
        )
        tween:Play()
    end)

    return gradient
end

local function addHover(btn, n, h)
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = h }):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = n }):Play()
    end)
end

-- Letak & ukuran icon dipertahankan seperti sebelumnya
local ToolbarBtn = Instance.new("TextButton")
ToolbarBtn.Size = UDim2.new(0, 52, 0, 30)
ToolbarBtn.Position = UDim2.new(0, 710, 0, 38)
ToolbarBtn.BackgroundColor3 = C.bg0
ToolbarBtn.BorderSizePixel = 0
ToolbarBtn.Text = "IKYY"
ToolbarBtn.TextColor3 = C.txt0
ToolbarBtn.TextSize = 10
ToolbarBtn.Font = Enum.Font.GothamBold
ToolbarBtn.AutoButtonColor = false
ToolbarBtn.ZIndex = 20
ToolbarBtn.Parent = ScreenGui
corner(ToolbarBtn, 7)
glow(ToolbarBtn, C.borderGlow, 0.5)
stroke(ToolbarBtn, C.border, 1.2)
addHover(ToolbarBtn, C.bg0, C.bg2)

local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6)
ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.off
ActiveDot.BorderSizePixel = 0
ActiveDot.ZIndex = 21
ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

-- Panel utama (360 x 446)
local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"
Panel.Size = UDim2.new(0, 360, 0, 446)
Panel.Position = UDim2.new(0.5, -180, 0.5, -223)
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

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -54, 0, 18)
titleLbl.Position = UDim2.new(0, 12, 0, 10)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "IKYY PANEL"
titleLbl.TextColor3 = C.txt0
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 12
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.ZIndex = 17
titleLbl.Parent = mainCard

local verLbl = Instance.new("TextLabel")
verLbl.Size = UDim2.new(1, -54, 0, 12)
verLbl.Position = UDim2.new(0, 12, 0, 27)
verLbl.BackgroundTransparency = 1
verLbl.Text = VERSION
verLbl.TextColor3 = C.txt2
verLbl.Font = Enum.Font.Gotham
verLbl.TextSize = 8
verLbl.TextXAlignment = Enum.TextXAlignment.Left
verLbl.ZIndex = 17
verLbl.Parent = mainCard

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 26, 0, 26)
CloseBtn.Position = UDim2.new(1, -36, 0, 9)
CloseBtn.BackgroundColor3 = C.bg2
CloseBtn.BorderSizePixel = 0
CloseBtn.Text = "X"
CloseBtn.TextColor3 = C.txt0
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 11
CloseBtn.AutoButtonColor = false
CloseBtn.ZIndex = 18
CloseBtn.Parent = Panel
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

local function makeSwitchCard(yPos, labelText, subText, activeColor)
    local card = Instance.new("Frame")
    card.Size = UDim2.new(1, -24, 0, 42)
    card.Position = UDim2.new(0, 12, 0, yPos)
    card.BackgroundColor3 = C.bg2
    card.BorderSizePixel = 0
    card.ZIndex = 17
    card.Parent = mainCard
    corner(card, 8)
    stroke(card, C.border, 1)

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -82, 0, 16)
    lbl.Position = UDim2.new(0, 11, 0, 5)
    lbl.BackgroundTransparency = 1
    lbl.Text = labelText
    lbl.TextColor3 = C.txt0
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 10
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.ZIndex = 18
    lbl.Parent = card

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -82, 0, 12)
    sub.Position = UDim2.new(0, 11, 0, 22)
    sub.BackgroundTransparency = 1
    sub.Text = subText
    sub.TextColor3 = C.txt2
    sub.Font = Enum.Font.Gotham
    sub.TextSize = 8
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.ZIndex = 18
    sub.Parent = card

    local switchBg = Instance.new("TextButton")
    switchBg.Size = UDim2.new(0, 50, 0, 24)
    switchBg.Position = UDim2.new(1, -60, 0.5, -12)
    switchBg.BackgroundColor3 = C.off
    switchBg.BorderSizePixel = 0
    switchBg.Text = ""
    switchBg.AutoButtonColor = false
    switchBg.ZIndex = 18
    switchBg.Parent = card
    corner(switchBg, 12)

    local switchKnob = Instance.new("Frame")
    switchKnob.Size = UDim2.new(0, 18, 0, 18)
    switchKnob.Position = UDim2.new(0, 3, 0.5, -9)
    switchKnob.BackgroundColor3 = C.bg0
    switchKnob.BorderSizePixel = 0
    switchKnob.ZIndex = 19
    switchKnob.Parent = switchBg
    corner(switchKnob, 9)

    local state = false
    local function setState(v)
        state = v
        TweenService:Create(switchBg, TweenInfo.new(0.15), {
            BackgroundColor3 = state and activeColor or C.off
        }):Play()
        TweenService:Create(switchKnob, TweenInfo.new(0.15), {
            Position = state and UDim2.new(1, -21, 0.5, -9) or UDim2.new(0, 3, 0.5, -9)
        }):Play()
    end

    return switchBg, setState, function() return state end
end

-- ════════════════════════════════
--   TOGGLE SWITCH: JAIL V1 & JAIL V2
-- ════════════════════════════════
local jailV1Enabled = false
local jailV2Enabled = false

local function refreshDot()
    if jailV2Enabled then
        ActiveDot.BackgroundColor3 = C.v2
    elseif jailV1Enabled then
        ActiveDot.BackgroundColor3 = C.ok
    else
        ActiveDot.BackgroundColor3 = C.off
    end
end

local switchV1, setV1Visual = makeSwitchCard(46, "JAIL V1", "Gravity orbit lock tepat di titik target", C.ok)
local switchV2, setV2Visual = makeSwitchCard(94, "JAIL V2", "Gravity lempar & putar ulang berulang", C.v2)

switchV1.MouseButton1Click:Connect(function()
    jailV1Enabled = not jailV1Enabled
    setV1Visual(jailV1Enabled)
    refreshDot()
end)

switchV2.MouseButton1Click:Connect(function()
    jailV2Enabled = not jailV2Enabled
    setV2Visual(jailV2Enabled)
    refreshDot()
end)

-- ════════════════════════════════
--   LOOP PROGRESS SPEED (KANAN-KIRI + %)
-- ════════════════════════════════
local speedCard = Instance.new("Frame")
speedCard.Size = UDim2.new(1, -24, 0, 56)
speedCard.Position = UDim2.new(0, 12, 0, 142)
speedCard.BackgroundColor3 = C.bg2
speedCard.BorderSizePixel = 0
speedCard.ZIndex = 17
speedCard.Parent = mainCard
corner(speedCard, 8)
stroke(speedCard, C.border, 1)

local speedTitle = Instance.new("TextLabel")
speedTitle.Size = UDim2.new(1, -72, 0, 16)
speedTitle.Position = UDim2.new(0, 11, 0, 6)
speedTitle.BackgroundTransparency = 1
speedTitle.Text = "Loop Progress Speed"
speedTitle.TextColor3 = C.txt0
speedTitle.Font = Enum.Font.GothamBold
speedTitle.TextSize = 10
speedTitle.TextXAlignment = Enum.TextXAlignment.Left
speedTitle.ZIndex = 18
speedTitle.Parent = speedCard

local speedPctLbl = Instance.new("TextLabel")
speedPctLbl.Size = UDim2.new(0, 56, 0, 16)
speedPctLbl.Position = UDim2.new(1, -67, 0, 6)
speedPctLbl.BackgroundTransparency = 1
speedPctLbl.Text = "50%"
speedPctLbl.TextColor3 = C.txt0
speedPctLbl.Font = Enum.Font.GothamBold
speedPctLbl.TextSize = 10
speedPctLbl.TextXAlignment = Enum.TextXAlignment.Right
speedPctLbl.ZIndex = 18
speedPctLbl.Parent = speedCard

local sliderTrack = Instance.new("Frame")
sliderTrack.Size = UDim2.new(1, -22, 0, 13)
sliderTrack.Position = UDim2.new(0, 11, 0, 31)
sliderTrack.BackgroundColor3 = C.bg3
sliderTrack.BorderSizePixel = 0
sliderTrack.ZIndex = 18
sliderTrack.Parent = speedCard
corner(sliderTrack, 6)
stroke(sliderTrack, C.border, 1)

local sliderFill = Instance.new("Frame")
sliderFill.Size = UDim2.new(0.5, 0, 1, 0)
sliderFill.BackgroundColor3 = C.txt0
sliderFill.BorderSizePixel = 0
sliderFill.ZIndex = 19
sliderFill.Parent = sliderTrack
corner(sliderFill, 6)
shimmerBtn(sliderFill)

local sliderKnob = Instance.new("TextButton")
sliderKnob.Size = UDim2.new(0, 17, 0, 17)
sliderKnob.Position = UDim2.new(0.5, -8.5, 0.5, -8.5)
sliderKnob.BackgroundColor3 = C.bg0
sliderKnob.BorderSizePixel = 0
sliderKnob.Text = ""
sliderKnob.AutoButtonColor = false
sliderKnob.ZIndex = 20
sliderKnob.Parent = sliderTrack
corner(sliderKnob, 9)
stroke(sliderKnob, C.txt0, 1.4)

-- ════════════════════════════════
--   INPUT SEARCH PLAYER
-- ════════════════════════════════
local searchBoxFrame = Instance.new("Frame")
searchBoxFrame.Size = UDim2.new(1, -24, 0, 30)
searchBoxFrame.Position = UDim2.new(0, 12, 0, 204)
searchBoxFrame.BackgroundColor3 = C.bg2
searchBoxFrame.BorderSizePixel = 0
searchBoxFrame.ZIndex = 17
searchBoxFrame.Parent = mainCard
corner(searchBoxFrame, 8)
stroke(searchBoxFrame, C.border, 1.1)

local searchInput = Instance.new("TextBox")
searchInput.Size = UDim2.new(1, -16, 1, 0)
searchInput.Position = UDim2.new(0, 8, 0, 0)
searchInput.BackgroundTransparency = 1
searchInput.PlaceholderText = "Search player..."
searchInput.PlaceholderColor3 = C.txt3
searchInput.Text = ""
searchInput.TextColor3 = C.txt0
searchInput.Font = Enum.Font.Gotham
searchInput.TextSize = 10
searchInput.TextXAlignment = Enum.TextXAlignment.Left
searchInput.ClearTextOnFocus = false
searchInput.ZIndex = 18
searchInput.Parent = searchBoxFrame

-- ════════════════════════════════
--   LIST PLAYER (icon - name - button box)
-- ════════════════════════════════
local listScroll = Instance.new("ScrollingFrame")
listScroll.Size = UDim2.new(1, -24, 0, 192)
listScroll.Position = UDim2.new(0, 12, 0, 242)
listScroll.BackgroundColor3 = C.bg2
listScroll.BorderSizePixel = 0
listScroll.ScrollBarThickness = 3
listScroll.ScrollBarImageColor3 = C.border
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
listScroll.ZIndex = 17
listScroll.Parent = mainCard
corner(listScroll, 8)
stroke(listScroll, C.border, 1.1)

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 5)
listLayout.SortOrder = Enum.SortOrder.Name
listLayout.Parent = listScroll

local listPad = Instance.new("UIPadding")
listPad.PaddingTop = UDim.new(0, 6)
listPad.PaddingBottom = UDim.new(0, 6)
listPad.PaddingLeft = UDim.new(0, 6)
listPad.PaddingRight = UDim.new(0, 6)
listPad.Parent = listScroll

listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    listScroll.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
end)

-- ════════════════════════════════
--   STATE & CONTROLS
-- ════════════════════════════════
local loopSpeedPct = 50
local selectedTargets = {} -- [Player] = true
local playerRows = {}    -- [Player] = Frame

local draggingSlider = false
local function updateSliderFromX(xPos)
    local rel = math.clamp((xPos - sliderTrack.AbsolutePosition.X) / math.max(sliderTrack.AbsoluteSize.X, 1), 0, 1)
    loopSpeedPct = math.floor(rel * 100 + 0.5)
    local norm = loopSpeedPct / 100
    sliderFill.Size = UDim2.new(norm, 0, 1, 0)
    sliderKnob.Position = UDim2.new(norm, -8.5, 0.5, -8.5)
    speedPctLbl.Text = loopSpeedPct .. "%"
end

sliderTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingSlider = true
        updateSliderFromX(input.Position.X)
    end
end)

sliderKnob.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingSlider = true
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        updateSliderFromX(input.Position.X)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingSlider = false
    end
end)

local function applyFilter()
    local q = searchInput.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")
    for plr, row in pairs(playerRows) do
        local match = (q == "")
            or plr.Name:lower():find(q, 1, true) ~= nil
            or plr.DisplayName:lower():find(q, 1, true) ~= nil
        row.Visible = match
    end
end

local function createPlayerRow(plr)
    if playerRows[plr] then return end

    local row = Instance.new("Frame")
    row.Name = plr.Name
    row.Size = UDim2.new(1, 0, 0, 38)
    row.BackgroundColor3 = C.bg3
    row.BorderSizePixel = 0
    row.ZIndex = 18
    row.Parent = listScroll
    corner(row, 7)
    stroke(row, C.border, 1)

    -- Icon
    local icon = Instance.new("ImageLabel")
    icon.Size = UDim2.new(0, 28, 0, 28)
    icon.Position = UDim2.new(0, 5, 0.5, -14)
    icon.BackgroundColor3 = C.bg0
    icon.BorderSizePixel = 0
    icon.ZIndex = 19
    icon.Parent = row
    corner(icon, 14)

    task.spawn(function()
        local ok, content = pcall(function()
            return Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
        end)
        if ok and content and icon.Parent then
            icon.Image = content
        end
    end)

    -- Name
    local nameLbl = Instance.new("TextLabel")
    nameLbl.Size = UDim2.new(1, -110, 1, 0)
    nameLbl.Position = UDim2.new(0, 40, 0, 0)
    nameLbl.BackgroundTransparency = 1
    nameLbl.Text = plr.DisplayName .. " (@" .. plr.Name .. ")"
    nameLbl.TextColor3 = C.txt0
    nameLbl.Font = Enum.Font.GothamBold
    nameLbl.TextSize = 9
    nameLbl.TextXAlignment = Enum.TextXAlignment.Left
    nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
    nameLbl.ZIndex = 19
    nameLbl.Parent = row

    -- Button Box (Pilih / Unpilih)
    local boxBtn = Instance.new("TextButton")
    boxBtn.Size = UDim2.new(0, 62, 0, 26)
    boxBtn.Position = UDim2.new(1, -67, 0.5, -13)
    boxBtn.BackgroundColor3 = C.bg0
    boxBtn.BorderSizePixel = 0
    boxBtn.Text = "PILIH"
    boxBtn.TextColor3 = C.txt0
    boxBtn.Font = Enum.Font.GothamBold
    boxBtn.TextSize = 8
    boxBtn.AutoButtonColor = false
    boxBtn.ZIndex = 19
    boxBtn.Parent = row
    corner(boxBtn, 6)
    stroke(boxBtn, C.border, 1)

    local function refreshBox()
        local isSel = selectedTargets[plr] == true
        boxBtn.Text = isSel and "DIPILIH" or "PILIH"
        boxBtn.BackgroundColor3 = isSel and C.ok or C.bg0
        boxBtn.TextColor3 = isSel and C.bg0 or C.txt0
    end

    boxBtn.MouseButton1Click:Connect(function()
        if selectedTargets[plr] then
            selectedTargets[plr] = nil
        else
            selectedTargets[plr] = true
        end
        refreshBox()
    end)

    playerRows[plr] = row
    applyFilter()
end

local function removePlayerRow(plr)
    selectedTargets[plr] = nil
    local row = playerRows[plr]
    if row then
        row:Destroy()
        playerRows[plr] = nil
    end
end

for _, plr in ipairs(Players:GetPlayers()) do
    createPlayerRow(plr)
end

Players.PlayerAdded:Connect(createPlayerRow)
Players.PlayerRemoving:Connect(removePlayerRow)
searchInput:GetPropertyChangedSignal("Text"):Connect(applyFilter)

-- ════════════════════════════════
--   GRAVITY ENGINE (JAIL V1 & V2)
-- ════════════════════════════════
local function isCharacterPart(part, char)
    return char ~= nil and part:IsDescendantOf(char)
end

local function collectUnanchoredParts()
    local parts = {}
    local myChar = LocalPlayer.Character
    for _, inst in ipairs(workspace:GetDescendants()) do
        if inst:IsA("BasePart") and not inst.Anchored and not isCharacterPart(inst, myChar) then
            local skip = false
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr.Character and isCharacterPart(inst, plr.Character) then
                    skip = true
                    break
                end
            end
            if not skip then
                table.insert(parts, inst)
            end
        end
    end
    return parts
end

local function ensureGravityForces(part)
    local att = part:FindFirstChild("IKYY_JailAtt")
    if not att then
        att = Instance.new("Attachment")
        att.Name = "IKYY_JailAtt"
        att.Parent = part
    end

    local lp = part:FindFirstChild("IKYY_JailPull")
    if not lp then
        lp = Instance.new("LinearVelocity")
        lp.Name = "IKYY_JailPull"
        lp.Attachment0 = att
        lp.MaxForce = math.huge
        lp.RelativeTo = Enum.ActuatorRelativeTo.World
        lp.Parent = part
    end

    local av = part:FindFirstChild("IKYY_JailSpin")
    if not av then
        av = Instance.new("AngularVelocity")
        av.Name = "IKYY_JailSpin"
        av.Attachment0 = att
        av.MaxTorque = math.huge
        av.RelativeTo = Enum.ActuatorRelativeTo.World
        av.Parent = part
    end

    return lp, av
end

local function clearGravityForces(part)
    for _, name in ipairs({ "IKYY_JailAtt", "IKYY_JailPull", "IKYY_JailSpin" }) do
        local obj = part:FindFirstChild(name)
        if obj then
            pcall(function() obj:Destroy() end)
        end
    end
end

local activeControlledParts = {}
local angleClock = 0
local lastScan = 0
local lastThrowBurst = 0

RunService.Heartbeat:Connect(function(dt)
    local anyActive = jailV1Enabled or jailV2Enabled
    if not anyActive then
        if next(activeControlledParts) ~= nil then
            for part in pairs(activeControlledParts) do
                clearGravityForces(part)
                activeControlledParts[part] = nil
            end
        end
        return
    end

    local targets = {}
    for plr in pairs(selectedTargets) do
        if plr and plr.Parent == Players and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            if hrp and hrp:IsA("BasePart") then
                table.insert(targets, hrp.Position)
            end
        end
    end
    if #targets == 0 then return end

    local speedFactor = math.max(loopSpeedPct / 100, 0.05)
    angleClock += dt * (4 + speedFactor * 28)

    if os.clock() - lastScan >= 0.6 then
        lastScan = os.clock()
        local found = collectUnanchoredParts()
        local keep = {}
        for _, p in ipairs(found) do
            keep[p] = true
            activeControlledParts[p] = true
        end
        for p in pairs(activeControlledParts) do
            if not keep[p] or not p.Parent or p.Anchored then
                clearGravityForces(p)
                activeControlledParts[p] = nil
            end
        end
    end

    local throwInterval = math.clamp(0.45 - (speedFactor * 0.35), 0.08, 0.45)
    local doThrowCycle = jailV2Enabled and ((os.clock() - lastThrowBurst) >= throwInterval)
    if doThrowCycle then
        lastThrowBurst = os.clock()
    end

    local idx = 0
    for part in pairs(activeControlledParts) do
        idx += 1
        local center = targets[((idx - 1) % #targets) + 1]
        local theta = angleClock + idx * 0.75
        local toTarget = center - part.Position

        pcall(function()
            if type(sethiddenproperty) == "function" then
                pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", 1000)
            end

            local lp, av = ensureGravityForces(part)

            if jailV2Enabled then
                if doThrowCycle then
                    part.CFrame = CFrame.new(center) * CFrame.Angles(theta, theta * 1.6, theta * 0.7)
                    part.AssemblyLinearVelocity = Vector3.new(math.cos(theta), 0.25, math.sin(theta)) * (25 + speedFactor * 75)
                    part.AssemblyAngularVelocity = Vector3.new(18, 35 + speedFactor * 80, 18)
                else
                    part.AssemblyLinearVelocity = toTarget * (10 + speedFactor * 28)
                    part.AssemblyAngularVelocity = Vector3.new(0, 28 + speedFactor * 70, 0)
                end
                lp.VectorVelocity = toTarget * (16 + speedFactor * 36)
                av.AngularVelocity = Vector3.new(0, 32 + speedFactor * 75, 0)
            else
                part.CFrame = CFrame.new(center) * CFrame.Angles(0, theta, 0)
                part.AssemblyLinearVelocity = toTarget * (5 + speedFactor * 16)
                part.AssemblyAngularVelocity = Vector3.new(0, 8 + speedFactor * 26, 0)
                lp.VectorVelocity = toTarget * (10 + speedFactor * 20)
                av.AngularVelocity = Vector3.new(0, 10 + speedFactor * 28, 0)
            end
        end)
    end
end)

-- ════════════════════════════════
--   PANEL TOGGLE & DRAG
-- ════════════════════════════════
local panelOpen = false
local function togglePanel(force)
    if force ~= nil then
        panelOpen = force
    else
        panelOpen = not panelOpen
    end
    Panel.Visible = panelOpen
    if not panelOpen then
        refreshDot()
    end
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)
CloseBtn.MouseButton1Click:Connect(function() togglePanel(false) end)

local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        drag = true
        dragStart = i.Position
        startPos = Panel.Position
    end
end)

Panel.InputChanged:Connect(function(i)
    if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

Panel.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        drag = false
    end
end)

togglePanel(false)
print("[IKYY PANEL] " .. VERSION .. " (JAIL V1 & JAIL V2) loaded.")
-- ====by ikyy
