-- IKYY PANEL (version 1.2) | by ikyyXD / @sptzyy
-- UI Panel + No World Visuals (physics-only GLITCH & TARGET V2 shell/laser)

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local GuiParent = (pcall(function() return CoreGui.Name end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")

for _, oldName in ipairs({ "IKYY_PANEL_V1", "IKYY_GLITCHER_V1", "IKYY_Importer", "IKYY_PlaceKit" }) do
    local old = GuiParent:FindFirstChild(oldName)
    if old then old:Destroy() end
end

local ENV = _G
pcall(function()
    if type(getgenv) == "function" then
        local e = getgenv()
        if type(e) == "table" then ENV = e end
    end
end)

if type(ENV.IKYY_PANEL_STOP) == "function" then
    pcall(ENV.IKYY_PANEL_STOP)
end

local sethidden = ENV.sethiddenproperty or sethiddenproperty

local C = {
    bg0 = Color3.fromRGB(255, 255, 255),
    bg1 = Color3.fromRGB(249, 249, 251),
    bg2 = Color3.fromRGB(241, 241, 245),
    bg3 = Color3.fromRGB(232, 232, 238),
    border = Color3.fromRGB(212, 212, 220),
    txt0 = Color3.fromRGB(15, 15, 18),
    txt1 = Color3.fromRGB(65, 65, 75),
    ok = Color3.fromRGB(22, 130, 78),
    accent = Color3.fromRGB(185, 45, 55),
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_PANEL_V1"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = GuiParent

local function corner(inst, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = inst
    return c
end

local function stroke(inst, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or C.border
    s.Thickness = th or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
    return s
end

local ToggleBtn = Instance.new("TextButton")
ToggleBtn.Size = UDim2.new(0, 56, 0, 28)
ToggleBtn.Position = UDim2.new(0, 12, 0, 110)
ToggleBtn.BackgroundColor3 = C.bg0
ToggleBtn.Text = "IKYY"
ToggleBtn.TextColor3 = C.txt0
ToggleBtn.Font = Enum.Font.GothamBold
ToggleBtn.TextSize = 10
ToggleBtn.AutoButtonColor = false
ToggleBtn.Parent = ScreenGui
corner(ToggleBtn, 7)
stroke(ToggleBtn, C.border, 1.2)

local Panel = Instance.new("Frame")
Panel.Size = UDim2.new(0, 270, 0, 326)
Panel.Position = UDim2.new(0.5, -135, 0.5, -163)
Panel.BackgroundColor3 = C.bg1
Panel.BorderSizePixel = 0
Panel.Visible = false
Panel.Parent = ScreenGui
corner(Panel, 10)
stroke(Panel, C.border, 1.3)

local TitleLbl = Instance.new("TextLabel")
TitleLbl.Size = UDim2.new(1, -64, 0, 18)
TitleLbl.Position = UDim2.new(0, 10, 0, 7)
TitleLbl.BackgroundTransparency = 1
TitleLbl.Text = "IKYY PANEL"
TitleLbl.TextColor3 = C.txt0
TitleLbl.Font = Enum.Font.GothamBold
TitleLbl.TextSize = 12
TitleLbl.TextXAlignment = Enum.TextXAlignment.Left
TitleLbl.Parent = Panel

local VerLbl = Instance.new("TextLabel")
VerLbl.Size = UDim2.new(1, -64, 0, 12)
VerLbl.Position = UDim2.new(0, 10, 0, 24)
VerLbl.BackgroundTransparency = 1
VerLbl.Text = "version 1.2 • no visual"
VerLbl.TextColor3 = C.txt1
VerLbl.Font = Enum.Font.Gotham
VerLbl.TextSize = 9
VerLbl.TextXAlignment = Enum.TextXAlignment.Left
VerLbl.Parent = Panel

local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 22, 0, 22)
CloseBtn.Position = UDim2.new(1, -30, 0, 9)
CloseBtn.BackgroundColor3 = C.bg2
CloseBtn.Text = "X"
CloseBtn.TextColor3 = C.txt0
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextSize = 10
CloseBtn.Parent = Panel
corner(CloseBtn, 5)
stroke(CloseBtn, C.border, 1)

-- Tabs: GLITCH & TARGET
local TabRow = Instance.new("Frame")
TabRow.Size = UDim2.new(1, -20, 0, 24)
TabRow.Position = UDim2.new(0, 10, 0, 40)
TabRow.BackgroundColor3 = C.bg2
TabRow.Parent = Panel
corner(TabRow, 6)
stroke(TabRow, C.border, 1)

local GlitchTabBtn = Instance.new("TextButton")
GlitchTabBtn.Size = UDim2.new(0.5, -2, 1, -4)
GlitchTabBtn.Position = UDim2.new(0, 2, 0, 2)
GlitchTabBtn.BackgroundColor3 = C.bg0
GlitchTabBtn.Text = "GLITCH"
GlitchTabBtn.TextColor3 = C.txt0
GlitchTabBtn.Font = Enum.Font.GothamBold
GlitchTabBtn.TextSize = 9
GlitchTabBtn.Parent = TabRow
corner(GlitchTabBtn, 5)

local TargetTabBtn = Instance.new("TextButton")
TargetTabBtn.Size = UDim2.new(0.5, -2, 1, -4)
TargetTabBtn.Position = UDim2.new(0.5, 0, 0, 2)
TargetTabBtn.BackgroundColor3 = C.bg2
TargetTabBtn.Text = "TARGET"
TargetTabBtn.TextColor3 = C.txt1
TargetTabBtn.Font = Enum.Font.GothamBold
TargetTabBtn.TextSize = 9
TargetTabBtn.Parent = TabRow
corner(TargetTabBtn, 5)

-- Shared Loop & Speed bar (1.0x - 5.0x)
local LoopBox = Instance.new("Frame")
LoopBox.Size = UDim2.new(1, -20, 0, 26)
LoopBox.Position = UDim2.new(0, 10, 0, 70)
LoopBox.BackgroundColor3 = C.bg2
LoopBox.Parent = Panel
corner(LoopBox, 7)
stroke(LoopBox, C.border, 1)

local LoopPctLbl = Instance.new("TextLabel")
LoopPctLbl.Size = UDim2.new(0, 74, 1, 0)
LoopPctLbl.Position = UDim2.new(1, -78, 0, 0)
LoopPctLbl.BackgroundTransparency = 1
LoopPctLbl.Text = "0% 1.0x"
LoopPctLbl.TextColor3 = C.txt0
LoopPctLbl.Font = Enum.Font.GothamBold
LoopPctLbl.TextSize = 8
LoopPctLbl.TextXAlignment = Enum.TextXAlignment.Right
LoopPctLbl.Parent = LoopBox

local LoopTrack = Instance.new("Frame")
LoopTrack.Size = UDim2.new(1, -92, 0, 10)
LoopTrack.Position = UDim2.new(0, 6, 0.5, -5)
LoopTrack.BackgroundColor3 = C.bg3
LoopTrack.BorderSizePixel = 0
LoopTrack.Parent = LoopBox
corner(LoopTrack, 5)

local LoopBar = Instance.new("Frame")
LoopBar.Size = UDim2.new(0.28, 0, 1, 0)
LoopBar.Position = UDim2.new(0, 0, 0, 0)
LoopBar.BackgroundColor3 = C.txt0
LoopBar.BorderSizePixel = 0
LoopBar.Parent = LoopTrack
corner(LoopBar, 5)

-- TAB 1: GLITCH
local GlitchPage = Instance.new("Frame")
GlitchPage.Size = UDim2.new(1, -20, 0, 214)
GlitchPage.Position = UDim2.new(0, 10, 0, 102)
GlitchPage.BackgroundTransparency = 1
GlitchPage.Parent = Panel

local ToggleGlitchBtn = Instance.new("TextButton")
ToggleGlitchBtn.Size = UDim2.new(1, -62, 0, 30)
ToggleGlitchBtn.BackgroundColor3 = C.accent
ToggleGlitchBtn.Text = "AKTIFKAN GLITCH"
ToggleGlitchBtn.TextColor3 = C.bg0
ToggleGlitchBtn.Font = Enum.Font.GothamBold
ToggleGlitchBtn.TextSize = 10
ToggleGlitchBtn.Parent = GlitchPage
corner(ToggleGlitchBtn, 7)

local ClearBtn = Instance.new("TextButton")
ClearBtn.Size = UDim2.new(0, 56, 0, 30)
ClearBtn.Position = UDim2.new(1, -56, 0, 0)
ClearBtn.BackgroundColor3 = C.bg0
ClearBtn.Text = "CLR"
ClearBtn.TextColor3 = C.txt0
ClearBtn.Font = Enum.Font.GothamBold
ClearBtn.TextSize = 9
ClearBtn.Parent = GlitchPage
corner(ClearBtn, 7)
stroke(ClearBtn, C.border, 1)

local ModeRow = Instance.new("Frame")
ModeRow.Size = UDim2.new(1, 0, 0, 28)
ModeRow.Position = UDim2.new(0, 0, 0, 36)
ModeRow.BackgroundTransparency = 1
ModeRow.Parent = GlitchPage

local glitchMode = 3
local modeButtons = {}
for i = 1, 5 do
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0.2, -4, 1, 0)
    b.Position = UDim2.new((i - 1) * 0.2, 2, 0, 0)
    b.BackgroundColor3 = (i == glitchMode) and C.ok or C.bg0
    b.Text = tostring(i)
    b.TextColor3 = (i == glitchMode) and C.bg0 or C.txt0
    b.Font = Enum.Font.GothamBold
    b.TextSize = 10
    b.Parent = ModeRow
    corner(b, 6)
    stroke(b, C.border, 1)
    modeButtons[i] = b
    b.MouseButton1Click:Connect(function()
        glitchMode = i
        for idx, btn in ipairs(modeButtons) do
            local active = (idx == glitchMode)
            btn.BackgroundColor3 = active and C.ok or C.bg0
            btn.TextColor3 = active and C.bg0 or C.txt0
        end
    end)
end

local FeatGrid = Instance.new("Frame")
FeatGrid.Size = UDim2.new(1, 0, 0, 140)
FeatGrid.Position = UDim2.new(0, 0, 0, 72)
FeatGrid.BackgroundTransparency = 1
FeatGrid.Parent = GlitchPage

local GridLayout = Instance.new("UIGridLayout")
GridLayout.CellSize = UDim2.new(0.5, -4, 0, 34)
GridLayout.CellPadding = UDim2.new(0, 8, 0, 8)
GridLayout.Parent = FeatGrid

local flags = { SPIN = false, SWIM = false, FLY = false, DIE = false, NOCLIP = false }
for _, name in ipairs({ "SPIN", "SWIM", "FLY", "DIE", "NOCLIP" }) do
    local btn = Instance.new("TextButton")
    btn.BackgroundColor3 = C.bg0
    btn.Text = name
    btn.TextColor3 = C.txt0
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 9
    btn.Parent = FeatGrid
    corner(btn, 6)
    stroke(btn, C.border, 1)

    btn.MouseButton1Click:Connect(function()
        if name == "DIE" then
            local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
            if hum then hum.Health = 0 end
            return
        end
        flags[name] = not flags[name]
        btn.BackgroundColor3 = flags[name] and C.ok or C.bg0
        btn.TextColor3 = flags[name] and C.bg0 or C.txt0
    end)
end

-- TAB 2: TARGET (V2 shell/laser physics + player list)
local TargetPage = Instance.new("Frame")
TargetPage.Size = UDim2.new(1, -20, 0, 214)
TargetPage.Position = UDim2.new(0, 10, 0, 102)
TargetPage.BackgroundTransparency = 1
TargetPage.Visible = false
TargetPage.Parent = Panel

local V2Row = Instance.new("Frame")
V2Row.Size = UDim2.new(1, 0, 0, 28)
V2Row.BackgroundColor3 = C.bg2
V2Row.Parent = TargetPage
corner(V2Row, 7)
stroke(V2Row, C.border, 1)

local V2Lbl = Instance.new("TextLabel")
V2Lbl.Size = UDim2.new(1, -138, 1, 0)
V2Lbl.Position = UDim2.new(0, 8, 0, 0)
V2Lbl.BackgroundTransparency = 1
V2Lbl.Text = "PHYSICS"
V2Lbl.TextColor3 = C.txt0
V2Lbl.Font = Enum.Font.GothamBold
V2Lbl.TextSize = 9
V2Lbl.TextXAlignment = Enum.TextXAlignment.Left
V2Lbl.Parent = V2Row

local LaserModeBtn = Instance.new("TextButton")
LaserModeBtn.Size = UDim2.new(0, 56, 0, 20)
LaserModeBtn.Position = UDim2.new(1, -134, 0.5, -10)
LaserModeBtn.BackgroundColor3 = C.bg0
LaserModeBtn.Text = "SHELL"
LaserModeBtn.TextColor3 = C.txt1
LaserModeBtn.Font = Enum.Font.GothamBold
LaserModeBtn.TextSize = 8
LaserModeBtn.Parent = V2Row
corner(LaserModeBtn, 6)
stroke(LaserModeBtn, C.border, 1)

local V2Btn = Instance.new("TextButton")
V2Btn.Size = UDim2.new(0, 72, 0, 20)
V2Btn.Position = UDim2.new(1, -74, 0.5, -10)
V2Btn.BackgroundColor3 = C.bg0
V2Btn.Text = "V2: OFF"
V2Btn.TextColor3 = C.txt1
V2Btn.Font = Enum.Font.GothamBold
V2Btn.TextSize = 8
V2Btn.Parent = V2Row
corner(V2Btn, 6)
stroke(V2Btn, C.border, 1)

local SearchBox = Instance.new("TextBox")
SearchBox.Size = UDim2.new(1, 0, 0, 24)
SearchBox.Position = UDim2.new(0, 0, 0, 34)
SearchBox.BackgroundColor3 = C.bg0
SearchBox.PlaceholderText = "Search player..."
SearchBox.PlaceholderColor3 = C.txt1
SearchBox.Text = ""
SearchBox.TextColor3 = C.txt0
SearchBox.Font = Enum.Font.Gotham
SearchBox.TextSize = 9
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.ClearTextOnFocus = false
SearchBox.Parent = TargetPage
corner(SearchBox, 6)
stroke(SearchBox, C.border, 1)

local SearchPad = Instance.new("UIPadding")
SearchPad.PaddingLeft = UDim.new(0, 7)
SearchPad.PaddingRight = UDim.new(0, 7)
SearchPad.Parent = SearchBox

local ListScroll = Instance.new("ScrollingFrame")
ListScroll.Size = UDim2.new(1, 0, 0, 148)
ListScroll.Position = UDim2.new(0, 0, 0, 64)
ListScroll.BackgroundColor3 = C.bg2
ListScroll.BorderSizePixel = 0
ListScroll.ScrollBarThickness = 3
ListScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
ListScroll.Parent = TargetPage
corner(ListScroll, 7)
stroke(ListScroll, C.border, 1)

local ListLayout = Instance.new("UIListLayout")
ListLayout.Padding = UDim.new(0, 4)
ListLayout.SortOrder = Enum.SortOrder.Name
ListLayout.Parent = ListScroll

local ListPad = Instance.new("UIPadding")
ListPad.PaddingTop = UDim.new(0, 5)
ListPad.PaddingBottom = UDim.new(0, 5)
ListPad.PaddingLeft = UDim.new(0, 5)
ListPad.PaddingRight = UDim.new(0, 5)
ListPad.Parent = ListScroll

ListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
    ListScroll.CanvasSize = UDim2.new(0, 0, 0, ListLayout.AbsoluteContentSize.Y + 10)
end)

-- State
local glitchEnabled = false
local v2Enabled = false
local laserPhysics = false
local speedMult = 1.0
local MAX_PART_DIST = 140
local selectedPlayers = {}
local playerRows = {}
local cachedParts = {}
local lastCacheTime = 0
local lastBreakTime = {}
local savedCollide = {}
local partConstraints = {}
local targetAnchors = {}
local active = true

local function setTab(isGlitch)
    GlitchPage.Visible = isGlitch
    TargetPage.Visible = not isGlitch
    GlitchTabBtn.BackgroundColor3 = isGlitch and C.bg0 or C.bg2
    GlitchTabBtn.TextColor3 = isGlitch and C.txt0 or C.txt1
    TargetTabBtn.BackgroundColor3 = (not isGlitch) and C.bg0 or C.bg2
    TargetTabBtn.TextColor3 = (not isGlitch) and C.txt0 or C.txt1
end

GlitchTabBtn.MouseButton1Click:Connect(function() setTab(true) end)
TargetTabBtn.MouseButton1Click:Connect(function() setTab(false) end)

local function claimSimulationRadius()
    if type(sethidden) ~= "function" then return end
    pcall(function()
        sethidden(LocalPlayer, "SimulationRadius", 1000)
        sethidden(LocalPlayer, "MaxSimulationRadius", 1000)
    end)
end

local function isOwnOutfitAccessoryPart(part)
    local char = LocalPlayer.Character
    if not char or not part:IsDescendantOf(char) then return false end
    if part.Name == "HumanoidRootPart" then return false end
    return part.Parent and part.Parent:IsA("Accessory")
end

local function isCharacterModel(model)
    if not model then return false end
    if Players:GetPlayerFromCharacter(model) ~= nil then return true end
    return model:FindFirstChildOfClass("Humanoid") ~= nil
end

local function isRestraintInstance(inst)
    if inst.Name == "IKYY_Att" or inst.Name == "IKYY_TargetAtt" then return false end
    return inst:IsA("Constraint") or inst:IsA("JointInstance") or inst:IsA("NoCollisionConstraint")
end

local function breakUnanchoredRestraints(part, now)
    local prev = lastBreakTime[part]
    if prev and (now - prev) < 0.75 then return end
    lastBreakTime[part] = now

    local parentModel = part.Parent
    local isOwnAcc = isOwnOutfitAccessoryPart(part)
    if not isOwnAcc and parentModel and isCharacterModel(parentModel) then return end

    if isOwnAcc and parentModel:IsA("Accessory") then
        local handle = parentModel:FindFirstChild("Handle")
        if handle == part then pcall(function() parentModel.Parent = Workspace end) end
    end

    pcall(function() part:BreakJoints() end)

    local searchRoots = { part }
    if parentModel and parentModel ~= Workspace and not isCharacterModel(parentModel) then
        searchRoots[#searchRoots + 1] = parentModel
    end

    for _, root in ipairs(searchRoots) do
        for _, desc in ipairs(root:GetDescendants()) do
            if isRestraintInstance(desc) then pcall(function() desc:Destroy() end) end
        end
    end
end

local function getTargetRoots()
    local targets = {}
    for plr, isSel in pairs(selectedPlayers) do
        if isSel and plr and plr.Parent == Players then
            local char = plr.Character
            local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart"))
            if root then targets[#targets + 1] = root end
        end
    end
    return targets
end

local function getUnanchoredParts(now, anchorPos)
    if now - lastCacheTime >= 1.0 or #cachedParts == 0 then
        lastCacheTime = now
        local list = {}
        local ownChar = LocalPlayer.Character
        for _, inst in ipairs(Workspace:GetDescendants()) do
            if inst:IsA("BasePart") and not inst.Anchored then
                local inOwnChar = ownChar and inst:IsDescendantOf(ownChar)
                if not inOwnChar or isOwnOutfitAccessoryPart(inst) then
                    if not anchorPos or (inst.Position - anchorPos).Magnitude <= MAX_PART_DIST then
                        list[#list + 1] = inst
                    end
                end
            end
        end
        cachedParts = list
    end
    return cachedParts
end

local function cleanupConstraints()
    for part, pack in pairs(partConstraints) do
        pcall(function()
            if pack.ap then pack.ap:Destroy() end
            if pack.av then pack.av:Destroy() end
            if pack.att then pack.att:Destroy() end
        end)
        partConstraints[part] = nil
    end
    for part, att in pairs(targetAnchors) do
        pcall(function() if att then att:Destroy() end end)
        targetAnchors[part] = nil
    end
end

local function restoreNoclip()
    for part, prevCollide in pairs(savedCollide) do
        if part and part.Parent then
            pcall(function() part.CanCollide = prevCollide end)
        end
        savedCollide[part] = nil
    end
end

local function ensurePartConstraints(part)
    local pack = partConstraints[part]
    if pack and pack.att and pack.att.Parent == part then return pack end

    local att = Instance.new("Attachment")
    att.Name = "IKYY_Att"
    att.Parent = part

    local ap = Instance.new("AlignPosition")
    ap.Attachment0 = att
    ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
    ap.MaxForce = 1e6
    ap.MaxVelocity = 340
    ap.Responsiveness = 160
    ap.Enabled = false
    ap.Parent = part

    local av = Instance.new("AngularVelocity")
    av.Attachment0 = att
    av.MaxTorque = 1e6
    av.RelativeTo = Enum.ActuatorRelativeTo.World
    av.Enabled = false
    av.Parent = part

    pack = { att = att, ap = ap, av = av }
    partConstraints[part] = pack
    return pack
end

local function ensureTargetAttachment(part, targetRoot, worldPos)
    local att = targetAnchors[part]
    if not att or att.Parent ~= targetRoot then
        if att then pcall(function() att:Destroy() end) end
        att = Instance.new("Attachment")
        att.Name = "IKYY_TargetAtt"
        att.Parent = targetRoot
        targetAnchors[part] = att
    end
    att.WorldPosition = worldPos
    return att
end

local function refreshPlayerList()
    local query = SearchBox.Text:lower():gsub("^%s+", ""):gsub("%s+$", "")

    for plr, entry in pairs(playerRows) do
        if plr.Parent ~= Players then
            entry.frame:Destroy()
            playerRows[plr] = nil
            selectedPlayers[plr] = nil
        end
    end

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local entry = playerRows[plr]
            if not entry then
                local row = Instance.new("Frame")
                row.Size = UDim2.new(1, 0, 0, 30)
                row.BackgroundColor3 = C.bg0
                row.BorderSizePixel = 0
                row.Parent = ListScroll
                corner(row, 6)
                stroke(row, C.border, 1)

                local icon = Instance.new("ImageLabel")
                icon.Size = UDim2.new(0, 22, 0, 22)
                icon.Position = UDim2.new(0, 4, 0.5, -11)
                icon.BackgroundColor3 = C.bg3
                icon.BorderSizePixel = 0
                icon.Parent = row
                corner(icon, 11)

                task.spawn(function()
                    local ok, content = pcall(function()
                        return Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
                    end)
                    if ok and content and icon.Parent then icon.Image = content end
                end)

                local nameLbl = Instance.new("TextLabel")
                nameLbl.Size = UDim2.new(1, -64, 1, 0)
                nameLbl.Position = UDim2.new(0, 31, 0, 0)
                nameLbl.BackgroundTransparency = 1
                nameLbl.Text = plr.DisplayName
                nameLbl.TextColor3 = C.txt0
                nameLbl.Font = Enum.Font.GothamMedium
                nameLbl.TextSize = 9
                nameLbl.TextXAlignment = Enum.TextXAlignment.Left
                nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
                nameLbl.Parent = row

                local boxBtn = Instance.new("TextButton")
                boxBtn.Size = UDim2.new(0, 22, 0, 22)
                boxBtn.Position = UDim2.new(1, -26, 0.5, -11)
                boxBtn.BackgroundColor3 = C.bg2
                boxBtn.Text = ""
                boxBtn.TextColor3 = C.bg0
                boxBtn.Font = Enum.Font.GothamBold
                boxBtn.TextSize = 11
                boxBtn.AutoButtonColor = false
                boxBtn.Parent = row
                corner(boxBtn, 5)
                stroke(boxBtn, C.border, 1)

                local function syncBox()
                    local picked = selectedPlayers[plr] == true
                    boxBtn.BackgroundColor3 = picked and C.ok or C.bg2
                    boxBtn.Text = picked and "✓" or ""
                end

                boxBtn.MouseButton1Click:Connect(function()
                    selectedPlayers[plr] = not (selectedPlayers[plr] == true)
                    syncBox()
                end)

                entry = { frame = row, syncBox = syncBox }
                playerRows[plr] = entry
            end

            entry.syncBox()
            local match = (query == "")
                or plr.Name:lower():find(query, 1, true) ~= nil
                or plr.DisplayName:lower():find(query, 1, true) ~= nil
            entry.frame.Visible = match
        end
    end
end

ToggleGlitchBtn.MouseButton1Click:Connect(function()
    glitchEnabled = not glitchEnabled
    ToggleGlitchBtn.Text = glitchEnabled and "MATIKAN GLITCH" or "AKTIFKAN GLITCH"
    ToggleGlitchBtn.BackgroundColor3 = glitchEnabled and C.ok or C.accent
    if glitchEnabled then claimSimulationRadius() end
end)

ClearBtn.MouseButton1Click:Connect(function()
    cleanupConstraints()
    restoreNoclip()
end)

LaserModeBtn.MouseButton1Click:Connect(function()
    laserPhysics = not laserPhysics
    LaserModeBtn.Text = laserPhysics and "LASER" or "SHELL"
    LaserModeBtn.BackgroundColor3 = laserPhysics and C.ok or C.bg0
    LaserModeBtn.TextColor3 = laserPhysics and C.bg0 or C.txt1
end)

V2Btn.MouseButton1Click:Connect(function()
    v2Enabled = not v2Enabled
    V2Btn.Text = v2Enabled and "V2: ON" or "V2: OFF"
    V2Btn.BackgroundColor3 = v2Enabled and C.ok or C.bg0
    V2Btn.TextColor3 = v2Enabled and C.bg0 or C.txt1
    if v2Enabled then claimSimulationRadius() else cleanupConstraints() end
end)

SearchBox:GetPropertyChangedSignal("Text"):Connect(refreshPlayerList)

local adjustingSpeed = false
local function applySpeedFromX(xPos)
    local absX = LoopTrack.AbsolutePosition.X
    local width = math.max(1, LoopTrack.AbsoluteSize.X)
    local ratio = math.clamp((xPos - absX) / width, 0, 1)
    speedMult = math.floor((1.0 + ratio * 4.0) * 10 + 0.5) / 10
end

LoopTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        adjustingSpeed = true
        applySpeedFromX(input.Position.X)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if adjustingSpeed and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        applySpeedFromX(input.Position.X)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        adjustingSpeed = false
    end
end)

Players.PlayerAdded:Connect(refreshPlayerList)
Players.PlayerRemoving:Connect(function(plr)
    selectedPlayers[plr] = nil
    refreshPlayerList()
end)

local dragging = false
local dragStart, startPos
Panel.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Panel.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
Panel.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    Panel.Visible = not Panel.Visible
    if Panel.Visible then refreshPlayerList() end
end)
CloseBtn.MouseButton1Click:Connect(function()
    Panel.Visible = false
end)

local charConn = LocalPlayer.CharacterAdded:Connect(function()
    cachedParts = {}
    lastCacheTime = 0
    table.clear(savedCollide)
end)

local loopClock = 0
local radiusTick = 0

local hbConn
hbConn = RunService.Heartbeat:Connect(function(dt)
    if not active then return end

    loopClock += dt * (2.4 * speedMult)
    local wave = (math.sin(loopClock) + 1) * 0.5
    local pct = math.floor(wave * 100)
    local maxOffset = math.max(0, 1 - LoopBar.Size.X.Scale)
    LoopBar.Position = UDim2.new(wave * maxOffset, 0, 0, 0)
    LoopPctLbl.Text = string.format("%d%% %.1fx", pct, speedMult)

    local char = LocalPlayer.Character
    local myRoot = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart"))
    local hum = char and char:FindFirstChildOfClass("Humanoid")

    if char and myRoot and hum then
        if flags.NOCLIP then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
                    if savedCollide[p] == nil then
                        savedCollide[p] = p.CanCollide
                    end
                    p.CanCollide = false
                end
            end
        elseif next(savedCollide) ~= nil then
            restoreNoclip()
        end

        if flags.SWIM then
            hum:ChangeState(Enum.HumanoidStateType.Swimming)
        end

        if flags.FLY then
            myRoot.AssemblyLinearVelocity = Vector3.new(myRoot.AssemblyLinearVelocity.X, 12 * speedMult, myRoot.AssemblyLinearVelocity.Z)
        end

        if flags.SPIN or glitchEnabled then
            local ang = (flags.SPIN and 18 or 8) * speedMult
            myRoot.AssemblyAngularVelocity = Vector3.new(0, ang, 0)
        end

        if glitchEnabled then
            local amp = glitchMode * 6 * speedMult
            if glitchMode == 1 then
                myRoot.AssemblyLinearVelocity = Vector3.new(math.sin(loopClock * 5.8) * amp, 0, math.cos(loopClock * 5.8) * amp)
            elseif glitchMode == 2 then
                myRoot.AssemblyLinearVelocity = Vector3.new(0, math.sin(loopClock * 7.5) * amp, 0)
            elseif glitchMode == 3 then
                myRoot.AssemblyLinearVelocity = Vector3.new(math.cos(loopClock * 8.3) * amp, math.sin(loopClock * 5.0) * (amp * 0.5), math.sin(loopClock * 8.3) * amp)
            elseif glitchMode == 4 then
                myRoot.AssemblyLinearVelocity = myRoot.CFrame.LookVector * (amp * 2)
            else
                myRoot.AssemblyLinearVelocity = Vector3.new(math.random(-1, 1), math.random(-1, 1), math.random(-1, 1)) * (amp * 1.5)
            end
        end
    end

    if not v2Enabled then
        if next(partConstraints) ~= nil then cleanupConstraints() end
        return
    end

    radiusTick += dt
    if radiusTick >= 0.5 then
        radiusTick = 0
        claimSimulationRadius()
    end

    local targets = getTargetRoots()
    if #targets == 0 then
        if next(partConstraints) ~= nil then cleanupConstraints() end
        return
    end

    local now = os.clock()
    local parts = getUnanchoredParts(now, targets[1].Position)
    if #parts == 0 then return end

    local spinSpeed = (12 + wave * 24) * speedMult
    local total = #parts
    for idx, part in ipairs(parts) do
        if part.Parent and not part.Anchored then
            breakUnanchoredRestraints(part, now)
            local pack = ensurePartConstraints(part)
            local targetRoot = targets[((idx - 1) % #targets) + 1]

            local goalPos
            if laserPhysics and myRoot then
                local t = idx / math.max(1, total)
                local sweep = Vector3.new(
                    math.sin(loopClock * 2.5 + idx * 0.4) * 0.6,
                    math.cos(loopClock * 2.0 + idx * 0.4) * 0.4,
                    math.sin(loopClock * 2.5 + idx * 0.4) * 0.6
                )
                goalPos = myRoot.Position:Lerp(targetRoot.Position, t) + sweep
            else
                local angle = loopClock * 2.2 + idx * 0.85
                local radius = 2.6 + wave * 1.8
                goalPos = targetRoot.Position + Vector3.new(
                    math.cos(angle) * radius,
                    math.sin(loopClock * 1.4 + idx) * 1.5,
                    math.sin(angle) * radius
                )
            end

            pcall(function()
                pack.av.Enabled = true
                pack.av.AngularVelocity = Vector3.new(0, spinSpeed, 0)
                local targetAtt = ensureTargetAttachment(part, targetRoot, goalPos)
                pack.ap.Attachment1 = targetAtt
                pack.ap.Responsiveness = math.clamp(150 * speedMult, 70, 260)
                pack.ap.MaxVelocity = math.clamp(300 * speedMult, 120, 500)
                pack.ap.Enabled = true
            end)
        end
    end
end)

ENV.IKYY_PANEL_STOP = function()
    active = false
    if hbConn then hbConn:Disconnect() end
    if charConn then charConn:Disconnect() end
    cleanupConstraints()
    restoreNoclip()
    if ScreenGui then ScreenGui:Destroy() end
end

refreshPlayerList()
