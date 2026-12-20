-- IKYY PANEL (version 1.7) | by ikyyXD / @sptzyy
-- Mode: V1 Throw | V2 Exact Lock Spin | V3 Overhead Carry + External Rope Break + Counter-Gravity Spin
-- Update: Extended access range (420 studs) + higher radius claim + tuned tick budgets

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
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

-- Panel utama ringkas
local Panel = Instance.new("Frame")
Panel.Size = UDim2.new(0, 275, 0, 310)
Panel.Position = UDim2.new(0.5, -137, 0.5, -155)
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
VerLbl.Text = "version 1.7 • range 420"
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

-- Baris V1, V2, V3
local CtrlRow = Instance.new("Frame")
CtrlRow.Size = UDim2.new(1, -20, 0, 30)
CtrlRow.Position = UDim2.new(0, 10, 0, 42)
CtrlRow.BackgroundColor3 = C.bg2
CtrlRow.Parent = Panel
corner(CtrlRow, 7)
stroke(CtrlRow, C.border, 1)

local V1Lbl = Instance.new("TextLabel")
V1Lbl.Size = UDim2.new(0, 22, 1, 0)
V1Lbl.Position = UDim2.new(0, 7, 0, 0)
V1Lbl.BackgroundTransparency = 1
V1Lbl.Text = "V1"
V1Lbl.TextColor3 = C.txt0
V1Lbl.Font = Enum.Font.GothamBold
V1Lbl.TextSize = 10
V1Lbl.TextXAlignment = Enum.TextXAlignment.Left
V1Lbl.Parent = CtrlRow

local V1Switch = Instance.new("TextButton")
V1Switch.Size = UDim2.new(0, 42, 0, 20)
V1Switch.Position = UDim2.new(0, 29, 0.5, -10)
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
V2Btn.Size = UDim2.new(0, 62, 0, 20)
V2Btn.Position = UDim2.new(1, -134, 0.5, -10)
V2Btn.BackgroundColor3 = C.bg0
V2Btn.Text = "V2: OFF"
V2Btn.TextColor3 = C.txt1
V2Btn.Font = Enum.Font.GothamBold
V2Btn.TextSize = 8
V2Btn.AutoButtonColor = false
V2Btn.Parent = CtrlRow
corner(V2Btn, 6)
stroke(V2Btn, C.border, 1)

local V3Btn = Instance.new("TextButton")
V3Btn.Size = UDim2.new(0, 62, 0, 20)
V3Btn.Position = UDim2.new(1, -68, 0.5, -10)
V3Btn.BackgroundColor3 = C.bg0
V3Btn.Text = "V3: OFF"
V3Btn.TextColor3 = C.txt1
V3Btn.Font = Enum.Font.GothamBold
V3Btn.TextSize = 8
V3Btn.AutoButtonColor = false
V3Btn.Parent = CtrlRow
corner(V3Btn, 6)
stroke(V3Btn, C.border, 1)

-- Slider speed manual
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
LoopPctLbl.Text = "28%"
LoopPctLbl.TextColor3 = C.txt0
LoopPctLbl.Font = Enum.Font.GothamBold
LoopPctLbl.TextSize = 9
LoopPctLbl.TextXAlignment = Enum.TextXAlignment.Right
LoopPctLbl.Parent = LoopBox

local LoopTrack = Instance.new("TextButton")
LoopTrack.Size = UDim2.new(1, -54, 0, 12)
LoopTrack.Position = UDim2.new(0, 6, 0.5, -6)
LoopTrack.BackgroundColor3 = C.bg3
LoopTrack.BorderSizePixel = 0
LoopTrack.Text = ""
LoopTrack.AutoButtonColor = false
LoopTrack.Parent = LoopBox
corner(LoopTrack, 6)

local LoopBar = Instance.new("Frame")
LoopBar.Size = UDim2.new(0.28, 0, 1, 0)
LoopBar.Position = UDim2.new(0, 0, 0, 0)
LoopBar.BackgroundColor3 = C.txt0
LoopBar.BorderSizePixel = 0
LoopBar.Parent = LoopTrack
corner(LoopBar, 6)

local LoopKnob = Instance.new("Frame")
LoopKnob.Size = UDim2.new(0, 14, 0, 14)
LoopKnob.AnchorPoint = Vector2.new(0.5, 0.5)
LoopKnob.Position = UDim2.new(0.28, 0, 0.5, 0)
LoopKnob.BackgroundColor3 = C.bg0
LoopKnob.BorderSizePixel = 0
LoopKnob.Parent = LoopTrack
corner(LoopKnob, 7)
local LoopKnobStroke = stroke(LoopKnob, C.txt0, 1.5)

-- Search player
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

-- Scroll list player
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

-- Tuning realtime sync + extended range + V3 overhead carry
local SCAN_INTERVAL = 1.8
local RADIUS_INTERVAL = 0.2
local ROPE_SCAN_INTERVAL = 1.5
local ROPE_BREAK_COOLDOWN = 0.65
local BASE_PARTS_PER_TICK = 110
local V2_PARTS_PER_TICK = 72
local V3_PARTS_PER_TICK = 60
local MAX_DISTANCE = 420
local SIM_RADIUS = 2500
local WAKE_COOLDOWN = 0.25
local HEAD_ABOVE_HEIGHT = 12.5
local ORBIT_RADIUS = 3.5

-- State
local v1Enabled = false
local v2Enabled = false
local v3Enabled = false
local speedAlpha = 0.28
local slidingSpeed = false
local selectedPlayers = {}
local playerRows = {}
local cachedParts = {}
local ropeCache = {}
local isScanning = false
local isScanningRopes = false
local lastScanTime = 0
local lastRopeScanTime = 0
local partConstraints = {}
local rootAttachments = {}
local activeChar = nil

local function setSpeedAlpha(alpha)
    speedAlpha = math.clamp(alpha, 0, 1)
    LoopBar.Size = UDim2.new(speedAlpha, 0, 1, 0)
    LoopKnob.Position = UDim2.new(speedAlpha, 0, 0.5, 0)
    LoopPctLbl.Text = math.floor(speedAlpha * 100 + 0.5) .. "%"
end

local function updateSliderFromX(posX)
    local absPos = LoopTrack.AbsolutePosition.X
    local absSize = LoopTrack.AbsoluteSize.X
    if absSize <= 0 then return end
    setSpeedAlpha((posX - absPos) / absSize)
end

local function syncSliderColor()
    local active = v1Enabled or v2Enabled or v3Enabled
    LoopBar.BackgroundColor3 = active and C.ok or C.txt0
    LoopKnobStroke.Color = active and C.ok or C.txt0
end

setSpeedAlpha(speedAlpha)

local function updateCharRef()
    activeChar = LocalPlayer.Character
end
updateCharRef()
LocalPlayer.CharacterAdded:Connect(function(c) activeChar = c end)
LocalPlayer.CharacterRemoving:Connect(function() activeChar = nil end)

local function claimSimulationRadius()
    if type(sethidden) ~= "function" then return end
    pcall(function()
        sethidden(LocalPlayer, "SimulationRadius", SIM_RADIUS)
        sethidden(LocalPlayer, "MaxSimulationRadius", SIM_RADIUS)
    end)
end

local function isOwnCharacterPart(part)
    return activeChar ~= nil and part:IsDescendantOf(activeChar)
end

local function isAnyCharacterDescendant(inst)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character and inst:IsDescendantOf(plr.Character) then
            return true
        end
    end
    return false
end

local function isAttachmentOnPart(att, part)
    if not att then return false end
    return att.Parent == part or att:IsDescendantOf(part)
end

local function scheduleRopeScan(now, force)
    if isScanningRopes or (not force and (now - lastRopeScanTime < ROPE_SCAN_INTERVAL)) then
        return
    end
    isScanningRopes = true
    lastRopeScanTime = now

    task.spawn(function()
        local found = {}
        local desc = Workspace:GetDescendants()
        for i = 1, #desc do
            local inst = desc[i]
            if inst:IsA("RopeConstraint") or inst:IsA("RodConstraint") or inst:IsA("SpringConstraint") then
                found[#found + 1] = inst
            end
            if i % 950 == 0 then
                task.wait()
            end
        end
        ropeCache = found
        isScanningRopes = false
    end)
end

local function breakRopesConnectedToPart(part, pack, now)
    if now - pack.lastRopeBreak < ROPE_BREAK_COOLDOWN then return end
    pack.lastRopeBreak = now

    scheduleRopeScan(now, false)

    for _, inst in ipairs(part:GetDescendants()) do
        if inst:IsA("RopeConstraint") or inst:IsA("RodConstraint") or inst:IsA("SpringConstraint") then
            pcall(function()
                inst.Enabled = false
                inst:Destroy()
            end)
        end
    end

    local parent = part.Parent
    if parent then
        for _, inst in ipairs(parent:GetDescendants()) do
            if (inst:IsA("WeldConstraint") or inst:IsA("Weld")) and not isAnyCharacterDescendant(inst) then
                if inst.Part0 == part or inst.Part1 == part then
                    pcall(function() inst:Destroy() end)
                end
            end
        end
    end

    for i = #ropeCache, 1, -1 do
        local rope = ropeCache[i]
        if rope and rope.Parent then
            local a0 = rope.Attachment0
            local a1 = rope.Attachment1
            if isAttachmentOnPart(a0, part) or isAttachmentOnPart(a1, part) then
                pcall(function()
                    rope.Enabled = false
                    rope.Attachment0 = nil
                    rope.Attachment1 = nil
                    rope:Destroy()
                end)
                table.remove(ropeCache, i)
            end
        else
            table.remove(ropeCache, i)
        end
    end
end

local function schedulePartScan(now, force)
    if isScanning or (not force and now - lastScanTime < SCAN_INTERVAL and #cachedParts > 0) then
        return
    end
    isScanning = true
    lastScanTime = now

    task.spawn(function()
        local list = {}
        local desc = Workspace:GetDescendants()
        local total = #desc
        for i = 1, total do
            local inst = desc[i]
            if inst:IsA("BasePart") and not inst.Anchored and not isOwnCharacterPart(inst) then
                list[#list + 1] = inst
            end
            if i % 950 == 0 then
                task.wait()
            end
        end
        cachedParts = list
        isScanning = false
    end)
end

local function getTargetRoots()
    local roots = {}
    for plr, isSel in pairs(selectedPlayers) do
        if isSel and plr.Parent == Players then
            local char = plr.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if root and root:IsA("BasePart") then
                roots[#roots + 1] = root
            end
        end
    end
    return roots
end

local function getPooledRootAttachment(root)
    local att = rootAttachments[root]
    if att and att.Parent == root then
        return att
    end
    att = Instance.new("Attachment")
    att.Name = "IKYY_RootAtt"
    att.Position = Vector3.zero
    att.Parent = root
    rootAttachments[root] = att
    return att
end

local function cleanupConstraints()
    for part, pack in pairs(partConstraints) do
        if pack.ap then pack.ap:Destroy() end
        if pack.lv then pack.lv:Destroy() end
        if pack.av then pack.av:Destroy() end
        if pack.vf then pack.vf:Destroy() end
        if pack.att then pack.att:Destroy() end
        partConstraints[part] = nil
    end
    for root, att in pairs(rootAttachments) do
        if att then att:Destroy() end
        rootAttachments[root] = nil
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
    ap.Mode = Enum.PositionAlignmentMode.OneAttachment
    ap.MaxForce = 1e7
    ap.MaxVelocity = 450
    ap.Responsiveness = 200
    ap.Enabled = false
    ap.Parent = part

    local lv = Instance.new("LinearVelocity")
    lv.Attachment0 = att
    lv.MaxForce = 1e7
    lv.RelativeTo = Enum.ActuatorRelativeTo.World
    lv.Enabled = false
    lv.Parent = part

    local av = Instance.new("AngularVelocity")
    av.Attachment0 = att
    av.MaxTorque = 1e7
    av.RelativeTo = Enum.ActuatorRelativeTo.World
    av.Enabled = false
    av.Parent = part

    local vf = Instance.new("VectorForce")
    vf.Attachment0 = att
    vf.RelativeTo = Enum.ActuatorRelativeTo.World
    vf.ApplyAtCenterOfMass = true
    vf.Force = Vector3.zero
    vf.Enabled = false
    vf.Parent = part

    pack = { att = att, ap = ap, lv = lv, av = av, vf = vf, mode = "", lastWake = 0, lastRopeBreak = 0 }
    partConstraints[part] = pack
    return pack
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
                        return Players:GetUserThumbnailAsync(
                            plr.UserId,
                            Enum.ThumbnailType.HeadShot,
                            Enum.ThumbnailSize.Size48x48
                        )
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

local function anyModeActive()
    return v1Enabled or v2Enabled or v3Enabled
end

local function setV1(state)
    v1Enabled = state
    if state then v2Enabled = false; v3Enabled = false end
    V1Switch.Text = v1Enabled and "ON" or "OFF"
    TweenService:Create(V1Switch, TweenInfo.new(0.14), { BackgroundColor3 = v1Enabled and C.ok or C.off }):Play()
    TweenService:Create(V1Knob, TweenInfo.new(0.14), {
        Position = v1Enabled and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)
    }):Play()
    V2Btn.Text = "V2: OFF"; V2Btn.BackgroundColor3 = C.bg0; V2Btn.TextColor3 = C.txt1
    V3Btn.Text = "V3: OFF"; V3Btn.BackgroundColor3 = C.bg0; V3Btn.TextColor3 = C.txt1
    syncSliderColor()
    if anyModeActive() then
        claimSimulationRadius()
        schedulePartScan(os.clock(), true)
        scheduleRopeScan(os.clock(), true)
    else
        cleanupConstraints()
    end
end

local function setV2(state)
    v2Enabled = state
    if state then v1Enabled = false; v3Enabled = false end
    V2Btn.Text = v2Enabled and "V2: ON" or "V2: OFF"
    V2Btn.BackgroundColor3 = v2Enabled and C.ok or C.bg0
    V2Btn.TextColor3 = v2Enabled and C.bg0 or C.txt1
    V1Switch.Text = "OFF"
    TweenService:Create(V1Switch, TweenInfo.new(0.14), { BackgroundColor3 = C.off }):Play()
    TweenService:Create(V1Knob, TweenInfo.new(0.14), { Position = UDim2.new(0, 3, 0.5, -7) }):Play()
    V3Btn.Text = "V3: OFF"; V3Btn.BackgroundColor3 = C.bg0; V3Btn.TextColor3 = C.txt1
    syncSliderColor()
    if anyModeActive() then
        claimSimulationRadius()
        schedulePartScan(os.clock(), true)
        scheduleRopeScan(os.clock(), true)
    else
        cleanupConstraints()
    end
end

local function setV3(state)
    v3Enabled = state
    if state then v1Enabled = false; v2Enabled = false end
    V3Btn.Text = v3Enabled and "V3: ON" or "V3: OFF"
    V3Btn.BackgroundColor3 = v3Enabled and C.ok or C.bg0
    V3Btn.TextColor3 = v3Enabled and C.bg0 or C.txt1
    V1Switch.Text = "OFF"
    TweenService:Create(V1Switch, TweenInfo.new(0.14), { BackgroundColor3 = C.off }):Play()
    TweenService:Create(V1Knob, TweenInfo.new(0.14), { Position = UDim2.new(0, 3, 0.5, -7) }):Play()
    V2Btn.Text = "V2: OFF"; V2Btn.BackgroundColor3 = C.bg0; V2Btn.TextColor3 = C.txt1
    syncSliderColor()
    if anyModeActive() then
        claimSimulationRadius()
        schedulePartScan(os.clock(), true)
        scheduleRopeScan(os.clock(), true)
    else
        cleanupConstraints()
    end
end

V1Switch.MouseButton1Click:Connect(function() setV1(not v1Enabled) end)
V2Btn.MouseButton1Click:Connect(function() setV2(not v2Enabled) end)
V3Btn.MouseButton1Click:Connect(function() setV3(not v3Enabled) end)
SearchBox:GetPropertyChangedSignal("Text"):Connect(refreshPlayerList)

Players.PlayerAdded:Connect(refreshPlayerList)
Players.PlayerRemoving:Connect(function(plr)
    selectedPlayers[plr] = nil
    refreshPlayerList()
end)

-- Slider manual drag
LoopTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        slidingSpeed = true
        updateSliderFromX(input.Position.X)
    end
end)

-- Drag panel
local dragging = false
local dragStart, startPos
Panel.InputBegan:Connect(function(input)
    if slidingSpeed then return end
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = Panel.Position
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        if slidingSpeed then
            updateSliderFromX(input.Position.X)
        elseif dragging then
            local delta = input.Position - dragStart
            Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        slidingSpeed = false
        dragging = false
    end
end)

ToggleBtn.MouseButton1Click:Connect(function()
    Panel.Visible = not Panel.Visible
    if Panel.Visible then refreshPlayerList() end
end)
CloseBtn.MouseButton1Click:Connect(function()
    Panel.Visible = false
end)

-- Loop utama V1 / V2 / V3
local radiusTick = 0
local orbitClock = 0
local maxDistSq = MAX_DISTANCE * MAX_DISTANCE
local candidates = {}

RunService.Heartbeat:Connect(function(dt)
    if not anyModeActive() then return end

    local clampedDt = math.min(dt, 0.05)
    orbitClock += clampedDt * (2.5 + speedAlpha * 9)
    local now = os.clock()

    radiusTick += clampedDt
    if radiusTick >= RADIUS_INTERVAL then
        radiusTick = 0
        claimSimulationRadius()
    end

    schedulePartScan(now, false)
    scheduleRopeScan(now, false)

    local totalParts = #cachedParts
    if totalParts == 0 then return end

    local targets = getTargetRoots()
    local numTargets = #targets
    if numTargets == 0 then return end

    table.clear(candidates)
    for i = 1, totalParts do
        local part = cachedParts[i]
        if part and part.Parent and not part.Anchored then
            local bestDistSq = math.huge
            local bestRoot = nil
            local pPos = part.Position
            for t = 1, numTargets do
                local root = targets[t]
                local d = root.Position - pPos
                local dSq = d.X * d.X + d.Y * d.Y + d.Z * d.Z
                if dSq < bestDistSq then
                    bestDistSq = dSq
                    bestRoot = root
                end
            end
            if bestRoot and bestDistSq <= maxDistSq then
                candidates[#candidates + 1] = { part = part, root = bestRoot, distSq = bestDistSq }
            end
        end
    end

    if #candidates == 0 then return end

    table.sort(candidates, function(a, b)
        return a.distSq < b.distSq
    end)

    local cap = v3Enabled and V3_PARTS_PER_TICK or (v2Enabled and V2_PARTS_PER_TICK or BASE_PARTS_PER_TICK)
    local budget = math.min(#candidates, cap)
    local gravity = Workspace.Gravity

    local v3Spin = Vector3.new(0, 18 + speedAlpha * 95, 0)
    local v2Spin = Vector3.new(0, 14 + speedAlpha * 78, 0)
    local v1Spin = Vector3.new(0, 8 + speedAlpha * 56, 0)
    local v1ThrowSpeed = 55 + speedAlpha * 340
    local v2MaxVel = 220 + speedAlpha * 680
    local v2Resp = 175 + speedAlpha * 25
    local v3MaxVel = 260 + speedAlpha * 740
    local v3Resp = 210 + speedAlpha * 35

    for i = 1, budget do
        local item = candidates[i]
        local part = item.part
        local targetRoot = item.root
        local distSq = item.distSq
        local pack = ensurePartConstraints(part)

        if v3Enabled then
            breakRopesConnectedToPart(part, pack, now)

            local angle = orbitClock + (i * 0.65)
            local orbitOffset = Vector3.new(
                math.cos(angle) * ORBIT_RADIUS,
                HEAD_ABOVE_HEIGHT,
                math.sin(angle) * ORBIT_RADIUS
            )
            local goalPos = targetRoot.Position + orbitOffset

            if pack.mode ~= "V3" then
                pack.mode = "V3"
                pack.lv.Enabled = false
                pack.ap.Mode = Enum.PositionAlignmentMode.OneAttachment
                pack.ap.Enabled = true
                pack.av.Enabled = true
                pack.vf.Enabled = true
            end

            local mass = part.AssemblyMass
            pack.vf.Force = Vector3.new(0, mass * gravity * 1.05, 0)
            pack.ap.Responsiveness = v3Resp
            pack.ap.MaxVelocity = v3MaxVel
            pack.ap.Position = goalPos
            pack.av.AngularVelocity = v3Spin

            if distSq > 16 and (now - pack.lastWake >= WAKE_COOLDOWN) then
                pack.lastWake = now
                local delta = goalPos - part.Position
                part.AssemblyLinearVelocity = delta.Unit * (110 + speedAlpha * 260)
            end

        elseif v2Enabled then
            pack.vf.Enabled = false
            local rootAtt = getPooledRootAttachment(targetRoot)
            if pack.mode ~= "V2" then
                pack.mode = "V2"
                pack.lv.Enabled = false
                pack.ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
                pack.ap.Enabled = true
            end
            pack.ap.Responsiveness = v2Resp
            pack.ap.MaxVelocity = v2MaxVel
            pack.ap.Attachment1 = rootAtt

            if distSq > 16 and (now - pack.lastWake >= WAKE_COOLDOWN) then
                pack.lastWake = now
                local delta = targetRoot.Position - part.Position
                part.AssemblyLinearVelocity = delta.Unit * (90 + speedAlpha * 280)
                pack.av.Enabled = false
            else
                pack.av.Enabled = true
                pack.av.AngularVelocity = v2Spin
            end
        else
            pack.vf.Enabled = false
            if now - pack.lastWake >= WAKE_COOLDOWN then
                pack.lastWake = now
                if part.AssemblyLinearVelocity.Magnitude < 1 then
                    part.AssemblyLinearVelocity = Vector3.new(0, 1.5, 0)
                end
            end
            if pack.mode ~= "V1" then
                pack.mode = "V1"
                pack.ap.Enabled = false
                pack.lv.Enabled = true
            end
            pack.av.Enabled = true
            pack.av.AngularVelocity = v1Spin
            if distSq > 0.04 then
                local delta = targetRoot.Position - part.Position
                pack.lv.VectorVelocity = delta.Unit * v1ThrowSpeed
            else
                pack.lv.VectorVelocity = Vector3.zero
            end
        end
    end
end)

refreshPlayerList()
