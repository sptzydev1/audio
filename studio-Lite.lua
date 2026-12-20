-- IKYY PANEL (version 1.0) | by ikyyXD / @sptzyy
-- Mode: Break Restraints (No BodyMover) + Physics Unanchored Part Access (V1) + Exact Location Spin (V2)

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local GuiParent = (pcall(function() return CoreGui.Name end) and CoreGui) or LocalPlayer:WaitForChild("PlayerGui")

for _, oldName in ipairs({ "IKYY_PANEL_V1", "IKYY_Importer", "IKYY_PlaceKit" }) do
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
    off = Color3.fromRGB(175, 178, 186),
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

-- Tombol toggle kecil di toolbar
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

-- Panel utama ringkas (support scroll list player)
local Panel = Instance.new("Frame")
Panel.Size = UDim2.new(0, 265, 0, 310)
Panel.Position = UDim2.new(0.5, -132, 0.5, -155)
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
VerLbl.Text = "version 1.0"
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

-- Baris V1 (toggle switch ON/OFF) & V2 (physics lock tepat + putar)
local CtrlRow = Instance.new("Frame")
CtrlRow.Size = UDim2.new(1, -20, 0, 30)
CtrlRow.Position = UDim2.new(0, 10, 0, 42)
CtrlRow.BackgroundColor3 = C.bg2
CtrlRow.Parent = Panel
corner(CtrlRow, 7)
stroke(CtrlRow, C.border, 1)

local V1Lbl = Instance.new("TextLabel")
V1Lbl.Size = UDim2.new(0, 26, 1, 0)
V1Lbl.Position = UDim2.new(0, 8, 0, 0)
V1Lbl.BackgroundTransparency = 1
V1Lbl.Text = "V1"
V1Lbl.TextColor3 = C.txt0
V1Lbl.Font = Enum.Font.GothamBold
V1Lbl.TextSize = 10
V1Lbl.TextXAlignment = Enum.TextXAlignment.Left
V1Lbl.Parent = CtrlRow

local V1Switch = Instance.new("TextButton")
V1Switch.Size = UDim2.new(0, 44, 0, 20)
V1Switch.Position = UDim2.new(0, 34, 0.5, -10)
V1Switch.BackgroundColor3 = C.off
V1Switch.Text = "OFF"
V1Switch.TextColor3 = C.bg0
V1Switch.Font = Enum.Font.GothamBold
V1Switch.TextSize = 8
V1Switch.AutoButtonColor = false
V1Switch.Parent = CtrlRow
corner(V1Switch, 10)

local V1Knob = Instance.new("Frame")
V1Knob.Size = UDim2.new(0, 14, 0, 14)
V1Knob.Position = UDim2.new(0, 3, 0.5, -7)
V1Knob.BackgroundColor3 = C.bg0
V1Knob.BorderSizePixel = 0
V1Knob.Parent = V1Switch
corner(V1Knob, 7)

local V2Btn = Instance.new("TextButton")
V2Btn.Size = UDim2.new(0, 72, 0, 20)
V2Btn.Position = UDim2.new(1, -78, 0.5, -10)
V2Btn.BackgroundColor3 = C.bg0
V2Btn.Text = "V2: OFF"
V2Btn.TextColor3 = C.txt1
V2Btn.Font = Enum.Font.GothamBold
V2Btn.TextSize = 8
V2Btn.AutoButtonColor = false
V2Btn.Parent = CtrlRow
corner(V2Btn, 6)
stroke(V2Btn, C.border, 1)

-- Loop progress speed kanan-kiri + (jumlah%)
local LoopBox = Instance.new("Frame")
LoopBox.Size = UDim2.new(1, -20, 0, 26)
LoopBox.Position = UDim2.new(0, 10, 0, 78)
LoopBox.BackgroundColor3 = C.bg2
LoopBox.Parent = Panel
corner(LoopBox, 7)
stroke(LoopBox, C.border, 1)

local LoopPctLbl = Instance.new("TextLabel")
LoopPctLbl.Size = UDim2.new(0, 38, 1, 0)
LoopPctLbl.Position = UDim2.new(1, -42, 0, 0)
LoopPctLbl.BackgroundTransparency = 1
LoopPctLbl.Text = "0%"
LoopPctLbl.TextColor3 = C.txt0
LoopPctLbl.Font = Enum.Font.GothamBold
LoopPctLbl.TextSize = 9
LoopPctLbl.TextXAlignment = Enum.TextXAlignment.Right
LoopPctLbl.Parent = LoopBox

local LoopTrack = Instance.new("Frame")
LoopTrack.Size = UDim2.new(1, -54, 0, 10)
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

-- Input search player
local SearchBox = Instance.new("TextBox")
SearchBox.Size = UDim2.new(1, -20, 0, 25)
SearchBox.Position = UDim2.new(0, 10, 0, 110)
SearchBox.BackgroundColor3 = C.bg0
SearchBox.PlaceholderText = "Search player..."
SearchBox.PlaceholderColor3 = C.txt1
SearchBox.Text = ""
SearchBox.TextColor3 = C.txt0
SearchBox.Font = Enum.Font.Gotham
SearchBox.TextSize = 9
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.ClearTextOnFocus = false
SearchBox.Parent = Panel
corner(SearchBox, 6)
stroke(SearchBox, C.border, 1)

local SearchPad = Instance.new("UIPadding")
SearchPad.PaddingLeft = UDim.new(0, 7)
SearchPad.PaddingRight = UDim.new(0, 7)
SearchPad.Parent = SearchBox

-- Scroll list player (format: icon - name - button box pilih/unpilih)
local ListScroll = Instance.new("ScrollingFrame")
ListScroll.Size = UDim2.new(1, -20, 0, 156)
ListScroll.Position = UDim2.new(0, 10, 0, 142)
ListScroll.BackgroundColor3 = C.bg2
ListScroll.BorderSizePixel = 0
ListScroll.ScrollBarThickness = 3
ListScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
ListScroll.Parent = Panel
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
local v1Enabled = false
local v2Enabled = false
local selectedPlayers = {}
local playerRows = {}
local cachedParts = {}
local lastCacheTime = 0
local lastBreakTime = {}
local partConstraints = {}
local targetAnchors = {}

local function claimSimulationRadius()
    if type(sethidden) ~= "function" then return end
    pcall(function()
        sethidden(LocalPlayer, "SimulationRadius", 1000)
        sethidden(LocalPlayer, "MaxSimulationRadius", 1000)
    end)
end

local function isOwnCharacterPart(part)
    local char = LocalPlayer.Character
    return char and part:IsDescendantOf(char)
end

local function isCharacterModel(model)
    if not model then return false end
    if Players:GetPlayerFromCharacter(model) ~= nil then
        return true
    end
    return model:FindFirstChildOfClass("Humanoid") ~= nil
end

local function isRestraintInstance(inst)
    if inst.Name == "IKYY_Att" or inst.Name == "IKYY_TargetAtt" then
        return false
    end
    return inst:IsA("Constraint")
        or inst:IsA("JointInstance")
        or inst:IsA("NoCollisionConstraint")
end

local function breakUnanchoredRestraints(part, now)
    local prev = lastBreakTime[part]
    if prev and (now - prev) < 0.75 then
        return
    end
    lastBreakTime[part] = now

    local parentModel = part.Parent
    if parentModel and isCharacterModel(parentModel) then
        return
    end

    pcall(function()
        part:BreakJoints()
    end)

    local searchRoots = { part }
    if parentModel and parentModel ~= Workspace then
        searchRoots[#searchRoots + 1] = parentModel
    end

    for _, root in ipairs(searchRoots) do
        for _, desc in ipairs(root:GetDescendants()) do
            if isRestraintInstance(desc) then
                pcall(function()
                    desc:Destroy()
                end)
            end
        end
    end
end

local function getUnanchoredParts(now)
    if now - lastCacheTime >= 1.0 or #cachedParts == 0 then
        lastCacheTime = now
        local list = {}
        for _, inst in ipairs(Workspace:GetDescendants()) do
            if inst:IsA("BasePart") and not inst.Anchored and not isOwnCharacterPart(inst) then
                list[#list + 1] = inst
            end
        end
        cachedParts = list
    end
    return cachedParts
end

local function getTargetRoots()
    local targets = {}
    for plr, isSel in pairs(selectedPlayers) do
        if isSel and plr and plr.Parent == Players then
            local char = plr.Character
            local root = char and (char:FindFirstChild("HumanoidRootPart") or char:FindFirstChildWhichIsA("BasePart"))
            if root then
                targets[#targets + 1] = root
            end
        end
    end
    return targets
end

local function cleanupConstraints()
    for part, pack in pairs(partConstraints) do
        pcall(function()
            if pack.ap then pack.ap:Destroy() end
            if pack.lv then pack.lv:Destroy() end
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

local function ensurePartConstraints(part)
    local pack = partConstraints[part]
    if pack and pack.att and pack.att.Parent == part then
        return pack
    end

    local att = Instance.new("Attachment")
    att.Name = "IKYY_Att"
    att.Parent = part

    local ap = Instance.new("AlignPosition")
    ap.Attachment0 = att
    ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
    ap.MaxForce = 1e6
    ap.MaxVelocity = 250
    ap.Responsiveness = 120
    ap.Enabled = false
    ap.Parent = part

    local lv = Instance.new("LinearVelocity")
    lv.Attachment0 = att
    lv.MaxForce = 1e6
    lv.RelativeTo = Enum.ActuatorRelativeTo.World
    lv.Enabled = false
    lv.Parent = part

    local av = Instance.new("AngularVelocity")
    av.Attachment0 = att
    av.MaxTorque = 1e6
    av.RelativeTo = Enum.ActuatorRelativeTo.World
    av.Enabled = false
    av.Parent = part

    pack = { att = att, ap = ap, lv = lv, av = av }
    partConstraints[part] = pack
    return pack
end

local function ensureTargetAttachment(part, targetRoot)
    local att = targetAnchors[part]
    if not att or att.Parent ~= targetRoot then
        if att then pcall(function() att:Destroy() end) end
        att = Instance.new("Attachment")
        att.Name = "IKYY_TargetAtt"
        att.Position = Vector3.zero
        att.Parent = targetRoot
        targetAnchors[part] = att
    end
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
                    if ok and content and icon.Parent then
                        icon.Image = content
                    end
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

local function setV1(state)
    v1Enabled = state
    V1Switch.Text = v1Enabled and "ON" or "OFF"
    TweenService:Create(V1Switch, TweenInfo.new(0.14), { BackgroundColor3 = v1Enabled and C.ok or C.off }):Play()
    TweenService:Create(V1Knob, TweenInfo.new(0.14), { Position = v1Enabled and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7) }):Play()
    if v1Enabled then claimSimulationRadius() elseif not v2Enabled then cleanupConstraints() end
end

local function setV2(state)
    v2Enabled = state
    V2Btn.Text = v2Enabled and "V2: ON" or "V2: OFF"
    V2Btn.BackgroundColor3 = v2Enabled and C.ok or C.bg0
    V2Btn.TextColor3 = v2Enabled and C.bg0 or C.txt1
    if v2Enabled then claimSimulationRadius() elseif not v1Enabled then cleanupConstraints() end
end

V1Switch.MouseButton1Click:Connect(function() setV1(not v1Enabled) end)
V2Btn.MouseButton1Click:Connect(function() setV2(not v2Enabled) end)
SearchBox:GetPropertyChangedSignal("Text"):Connect(refreshPlayerList)

Players.PlayerAdded:Connect(refreshPlayerList)
Players.PlayerRemoving:Connect(function(plr)
    selectedPlayers[plr] = nil
    refreshPlayerList()
end)

-- Drag panel langsung di InputChanged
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

-- Loop progres speed kanan-kiri + putus restraint + manipulasi fisika V1 / V2
local loopClock = 0
local radiusTick = 0

RunService.Heartbeat:Connect(function(dt)
    loopClock += dt * 2.4
    local wave = (math.sin(loopClock) + 1) * 0.5
    local pct = math.floor(wave * 100)
    local maxOffset = math.max(0, 1 - LoopBar.Size.X.Scale)
    LoopBar.Position = UDim2.new(wave * maxOffset, 0, 0, 0)
    LoopPctLbl.Text = pct .. "%"

    if not v1Enabled and not v2Enabled then return end

    radiusTick += dt
    if radiusTick >= 0.5 then
        radiusTick = 0
        claimSimulationRadius()
    end

    local targets = getTargetRoots()
    if #targets == 0 then return end

    local now = os.clock()
    local parts = getUnanchoredParts(now)
    if #parts == 0 then return end

    local spinSpeed = 12 + wave * 24

    for idx, part in ipairs(parts) do
        if part.Parent and not part.Anchored then
            breakUnanchoredRestraints(part, now)

            local targetRoot = targets[((idx - 1) % #targets) + 1]
            local pack = ensurePartConstraints(part)
            local targetAtt = ensureTargetAttachment(part, targetRoot)

            pcall(function()
                pack.av.Enabled = true
                pack.av.AngularVelocity = Vector3.new(0, spinSpeed, 0)

                if v2Enabled then
                    pack.lv.Enabled = false
                    pack.ap.Attachment1 = targetAtt
                    pack.ap.Responsiveness = 160
                    pack.ap.MaxVelocity = 300
                    pack.ap.Enabled = true
                elseif v1Enabled then
                    pack.ap.Enabled = false
                    local delta = targetRoot.Position - part.Position
                    local dist = delta.Magnitude
                    pack.lv.Enabled = true
                    if dist > 0.2 then
                        pack.lv.VectorVelocity = delta.Unit * (85 + wave * 135)
                    else
                        pack.lv.VectorVelocity = Vector3.zero
                    end
                end
            end)
        end
    end
end)

refreshPlayerList()
