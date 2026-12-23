-- IKYY PANEL (version 2.9) | by ikyyXD / @sptzyy
-- Strict No-Visual Phys: V1 Throw | V2 Lock Spin | V3 Overhead Carry | V4 Glitch Drop | V5 Phys Void Yeet | V6 High-Head Sticky Bug | V7 No-Touch | V8 Touch-Then-Head | V9 Drop-Then-Anchor + CLR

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
    warn = Color3.fromRGB(180, 62, 52),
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
Panel.Size = UDim2.new(0, 522, 0, 310)
Panel.Position = UDim2.new(0.5, -261, 0.5, -155)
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
VerLbl.Text = "version 2.9 • no-visual"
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

local CtrlRow = Instance.new("Frame")
CtrlRow.Size = UDim2.new(1, -20, 0, 30)
CtrlRow.Position = UDim2.new(0, 10, 0, 42)
CtrlRow.BackgroundColor3 = C.bg2
CtrlRow.Parent = Panel
corner(CtrlRow, 7)
stroke(CtrlRow, C.border, 1)

local function makeModeBtn(text, posX, width, bgCol, txtCol)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, width, 0, 20)
    b.Position = UDim2.new(0, posX, 0.5, -10)
    b.BackgroundColor3 = bgCol or C.bg0
    b.Text = text
    b.TextColor3 = txtCol or C.txt1
    b.Font = Enum.Font.GothamBold
    b.TextSize = 8
    b.AutoButtonColor = false
    b.Parent = CtrlRow
    corner(b, 6)
    stroke(b, C.border, 1)
    return b
end

local V1Switch = makeModeBtn("V1:OFF", 4, 46, C.off, C.bg0)
local V2Btn = makeModeBtn("V2:OFF", 53, 46)
local V3Btn = makeModeBtn("V3:OFF", 102, 46)
local V4Btn = makeModeBtn("V4:OFF", 151, 46)
local V5Btn = makeModeBtn("V5:OFF", 200, 46)
local V6Btn = makeModeBtn("V6:OFF", 249, 46)
local V7Btn = makeModeBtn("V7:OFF", 298, 50)
local V8Btn = makeModeBtn("V8:OFF", 351, 50)
local V9Btn = makeModeBtn("V9:OFF", 404, 50)
local ClearBtn = makeModeBtn("CLR", 457, 41, C.bg0, C.warn)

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

local SCAN_INTERVAL = 1.6
local RADIUS_INTERVAL = 0.25
local ROPE_SCAN_INTERVAL = 2.0
local ROPE_BREAK_COOLDOWN = 0.85
local FRAME_BUDGET_SEC = 0.006
local BASE_PARTS_PER_TICK = 110
local V2_PARTS_PER_TICK = 76
local V3_PARTS_PER_TICK = 64
local V4_PARTS_PER_TICK = 68
local V5_PARTS_PER_TICK = 80
local V6_PARTS_PER_TICK = 56
local V7_PARTS_PER_TICK = 140
local V8_PARTS_PER_TICK = 56
local V9_PARTS_PER_TICK = 60
local MAX_DISTANCE = 650
local SIM_RADIUS = 3500
local WAKE_COOLDOWN = 0.35
local HEAD_ABOVE_HEIGHT = 12.5
local ORBIT_RADIUS = 3.5
local V6_HEAD_HEIGHT = 18.5
local V6_SPREAD_RADIUS = 7.5
local V8_HEAD_HEIGHT = 5.2
local V8_TOUCH_DIST_SQ = 28
local V9_ANCHOR_DROP_DIST = 140
local VOID_DROP_DEPTH = 1800

local v1Enabled, v2Enabled, v3Enabled, v4Enabled, v5Enabled, v6Enabled, v7Enabled, v8Enabled, v9Enabled =
    false, false, false, false, false, false, false, false, false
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
local ropeBrokenTotal = 0

local function nowServerTime()
    local ok, t = pcall(function()
        return Workspace:GetServerTimeNow()
    end)
    return (ok and type(t) == "number" and t) or os.clock()
end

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

local function anyModeActive()
    return v1Enabled or v2Enabled or v3Enabled or v4Enabled or v5Enabled or v6Enabled or v7Enabled or v8Enabled or v9Enabled
end

local function syncSliderColor()
    local active = anyModeActive()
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

local function setPartNoTouch(part, pack, enabled)
    if not part or not part.Parent then return end
    if enabled then
        if not pack.touchSaved then
            pack.touchSaved = true
            pack.origCollide = part.CanCollide
            local ok, t = pcall(function() return part.CanTouch end)
            pack.origTouch = ok and t or true
        end
        pcall(function()
            if part.CanCollide then part.CanCollide = false end
            part.CanTouch = false
        end)
    elseif pack.touchSaved then
        pcall(function()
            part.CanCollide = pack.origCollide
            part.CanTouch = pack.origTouch
        end)
        pack.touchSaved = false
    end
end

local function restorePartAnchor(part, pack)
    if not part or not part.Parent then return end
    if pack.anchorSaved then
        pcall(function()
            part.Anchored = pack.origAnchored
        end)
        pack.anchorSaved = false
    end
    pack.v9Anchored = false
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
            if i % 1200 == 0 then
                RunService.Heartbeat:Wait()
            end
        end
        ropeCache = found
        isScanningRopes = false
    end)
end

local function breakRopesConnectedToPart(part, pack, now)
    if now - pack.lastRopeBreak < ROPE_BREAK_COOLDOWN then return false end
    pack.lastRopeBreak = now
    scheduleRopeScan(now, false)

    local brokeAny = false
    for _, inst in ipairs(part:GetDescendants()) do
        if inst:IsA("RopeConstraint") or inst:IsA("RodConstraint") or inst:IsA("SpringConstraint") then
            brokeAny = true
            ropeBrokenTotal += 1
            pcall(function() inst.Enabled = false; inst:Destroy() end)
        end
    end

    local parent = part.Parent
    if parent then
        for _, inst in ipairs(parent:GetDescendants()) do
            if (inst:IsA("WeldConstraint") or inst:IsA("Weld")) and not isAnyCharacterDescendant(inst) then
                if inst.Part0 == part or inst.Part1 == part then
                    brokeAny = true
                    pcall(function() inst:Destroy() end)
                end
            end
        end
    end

    for i = #ropeCache, 1, -1 do
        local rope = ropeCache[i]
        if rope and rope.Parent then
            if isAttachmentOnPart(rope.Attachment0, part) or isAttachmentOnPart(rope.Attachment1, part) then
                brokeAny = true
                ropeBrokenTotal += 1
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
    return brokeAny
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
        for i = 1, #desc do
            local inst = desc[i]
            if inst:IsA("BasePart") and not inst.Anchored and not isOwnCharacterPart(inst) then
                list[#list + 1] = inst
            end
            if i % 1200 == 0 then
                RunService.Heartbeat:Wait()
            end
        end
        cachedParts = list
        isScanning = false
    end)
end

local function getTargetRoots()
    if v3Enabled or v8Enabled then
        local root = activeChar and activeChar:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") then
            return { root }
        end
        return {}
    end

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

    if (v4Enabled or v5Enabled or v6Enabled or v7Enabled or v9Enabled) and #roots == 0 then
        local root = activeChar and activeChar:FindFirstChild("HumanoidRootPart")
        if root and root:IsA("BasePart") then
            roots[1] = root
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

local function pruneInvalidConstraints()
    for part, pack in pairs(partConstraints) do
        if not part or not part.Parent or (part.Anchored and not pack.v9Anchored) then
            setPartNoTouch(part, pack, false)
            restorePartAnchor(part, pack)
            if pack.touchConn then pack.touchConn:Disconnect() end
            if pack.ap then pack.ap:Destroy() end
            if pack.lv then pack.lv:Destroy() end
            if pack.av then pack.av:Destroy() end
            if pack.vf then pack.vf:Destroy() end
            if pack.att then pack.att:Destroy() end
            partConstraints[part] = nil
        end
    end
    for root, att in pairs(rootAttachments) do
        if not root or not root.Parent then
            if att then att:Destroy() end
            rootAttachments[root] = nil
        end
    end
end

local function cleanupConstraints(keepV6Sticky)
    for part, pack in pairs(partConstraints) do
        if keepV6Sticky and pack.mode == "V6" then
            if pack.ap then pack.ap.Responsiveness = 250 end
            if pack.av then pack.av.AngularVelocity = Vector3.new(120, 180, 120) end
        else
            setPartNoTouch(part, pack, false)
            restorePartAnchor(part, pack)
            if pack.touchConn then pack.touchConn:Disconnect() end
            if pack.ap then pack.ap:Destroy() end
            if pack.lv then pack.lv:Destroy() end
            if pack.av then pack.av:Destroy() end
            if pack.vf then pack.vf:Destroy() end
            if pack.att then pack.att:Destroy() end
            partConstraints[part] = nil
        end
    end
    if not keepV6Sticky then
        for root, att in pairs(rootAttachments) do
            if att then att:Destroy() end
            rootAttachments[root] = nil
        end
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

    pack = {
        att = att, ap = ap, lv = lv, av = av, vf = vf,
        mode = "", lastWake = 0, lastRopeBreak = 0,
        touchSaved = false, origCollide = part.CanCollide, origTouch = true,
        anchorSaved = false, origAnchored = part.Anchored, v9Anchored = false,
        touchedPart = false, touchConn = nil,
    }

    pack.touchConn = part.Touched:Connect(function(hit)
        if not v8Enabled or not hit then return end
        if activeChar and hit:IsDescendantOf(activeChar) then
            pack.touchedPart = true
        end
    end)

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

local function resetModeButtons(except)
    if except ~= "V1" then
        v1Enabled = false
        V1Switch.Text = "V1:OFF"
        V1Switch.BackgroundColor3 = C.off
    end
    local map = { V2 = V2Btn, V3 = V3Btn, V4 = V4Btn, V5 = V5Btn, V6 = V6Btn, V7 = V7Btn, V8 = V8Btn, V9 = V9Btn }
    for k, b in pairs(map) do
        if except ~= k then
            if k == "V2" then v2Enabled = false end
            if k == "V3" then v3Enabled = false end
            if k == "V4" then v4Enabled = false end
            if k == "V5" then v5Enabled = false end
            if k == "V6" then v6Enabled = false end
            if k == "V7" then v7Enabled = false end
            if k == "V8" then v8Enabled = false end
            if k == "V9" then v9Enabled = false end
            b.Text = k .. ":OFF"; b.BackgroundColor3 = C.bg0; b.TextColor3 = C.txt1
        end
    end
end

local function onModeChanged(prevMode)
    syncSliderColor()
    if anyModeActive() then
        local now = os.clock()
        claimSimulationRadius()
        schedulePartScan(now, true)
        scheduleRopeScan(now, true)
    else
        cleanupConstraints(prevMode == "V6")
        VerLbl.Text = (prevMode == "V6") and "version 2.9 • V6 sticky bug left" or "version 2.9 • idle"
    end
end

local function setV1(state)
    local prev = v6Enabled and "V6" or nil
    v1Enabled = state
    if state then resetModeButtons("V1") end
    V1Switch.Text = v1Enabled and "V1:ON" or "V1:OFF"
    V1Switch.BackgroundColor3 = v1Enabled and C.ok or C.off
    onModeChanged(prev)
end

local function setModeBtn(flagName, btn, state)
    local prev = v6Enabled and "V6" or nil
    v1Enabled, v2Enabled, v3Enabled, v4Enabled, v5Enabled, v6Enabled, v7Enabled, v8Enabled, v9Enabled =
        false, false, false, false, false, false, false, false, false
    resetModeButtons(state and flagName or nil)
    if state then
        if flagName == "V2" then v2Enabled = true end
        if flagName == "V3" then v3Enabled = true end
        if flagName == "V4" then v4Enabled = true end
        if flagName == "V5" then v5Enabled = true end
        if flagName == "V6" then v6Enabled = true end
        if flagName == "V7" then v7Enabled = true end
        if flagName == "V8" then v8Enabled = true end
        if flagName == "V9" then v9Enabled = true end
        btn.Text = flagName .. ":ON"; btn.BackgroundColor3 = C.ok; btn.TextColor3 = C.bg0
    end
    onModeChanged(prev)
end

V1Switch.MouseButton1Click:Connect(function() setV1(not v1Enabled) end)
V2Btn.MouseButton1Click:Connect(function() setModeBtn("V2", V2Btn, not v2Enabled) end)
V3Btn.MouseButton1Click:Connect(function() setModeBtn("V3", V3Btn, not v3Enabled) end)
V4Btn.MouseButton1Click:Connect(function() setModeBtn("V4", V4Btn, not v4Enabled) end)
V5Btn.MouseButton1Click:Connect(function() setModeBtn("V5", V5Btn, not v5Enabled) end)
V6Btn.MouseButton1Click:Connect(function() setModeBtn("V6", V6Btn, not v6Enabled) end)
V7Btn.MouseButton1Click:Connect(function() setModeBtn("V7", V7Btn, not v7Enabled) end)
V8Btn.MouseButton1Click:Connect(function() setModeBtn("V8", V8Btn, not v8Enabled) end)
V9Btn.MouseButton1Click:Connect(function() setModeBtn("V9", V9Btn, not v9Enabled) end)

ClearBtn.MouseButton1Click:Connect(function()
    v1Enabled, v2Enabled, v3Enabled, v4Enabled, v5Enabled, v6Enabled, v7Enabled, v8Enabled, v9Enabled =
        false, false, false, false, false, false, false, false, false
    resetModeButtons(nil)
    syncSliderColor()
    cleanupConstraints(false)
    VerLbl.Text = "version 2.9 • cleared & restored"
end)

SearchBox:GetPropertyChangedSignal("Text"):Connect(refreshPlayerList)

Players.PlayerAdded:Connect(refreshPlayerList)
Players.PlayerRemoving:Connect(function(plr)
    selectedPlayers[plr] = nil
    refreshPlayerList()
end)

LoopTrack.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        slidingSpeed = true
        updateSliderFromX(input.Position.X)
    end
end)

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

local radiusTick, pruneTick, statusTick = 0, 0, 0
local maxDistSq = MAX_DISTANCE * MAX_DISTANCE
local candidates = {}

RunService.Heartbeat:Connect(function(dt)
    if not anyModeActive() then return end

    local tickStart = os.clock()
    local clampedDt = math.min(dt, 0.05)
    local serverNow = nowServerTime()
    local orbitClock = serverNow * (2.2 + speedAlpha * 8)
    local v4Clock = serverNow * (3.5 + speedAlpha * 10)

    radiusTick += clampedDt
    if radiusTick >= RADIUS_INTERVAL then
        radiusTick = 0
        claimSimulationRadius()
    end

    pruneTick += clampedDt
    if pruneTick >= 2.5 then
        pruneTick = 0
        pruneInvalidConstraints()
    end

    schedulePartScan(tickStart, false)
    scheduleRopeScan(tickStart, false)

    local totalParts = #cachedParts
    local targets = getTargetRoots()
    local numTargets = #targets

    statusTick += clampedDt
    if statusTick >= 0.45 then
        statusTick = 0
        local modeName = v9Enabled and "V9(DROP-ANCHOR)"
            or (v8Enabled and "V8(TOUCH-HEAD)"
            or (v7Enabled and "V7(NOTOUCH)"
            or (v6Enabled and "V6(HIGH)"
            or (v5Enabled and "V5(YEET)"
            or (v4Enabled and "V4(DROP)"
            or (v3Enabled and "V3(SELF)"
            or (v2Enabled and "V2" or "V1")))))))
        local fpsEst = math.clamp(math.floor(1 / math.max(dt, 1 / 240) + 0.5), 1, 240)
        VerLbl.Text = string.format("v2.9 • %s | %dfps | rope:%d", modeName, fpsEst, ropeBrokenTotal)
    end

    if totalParts == 0 or numTargets == 0 then return end

    table.clear(candidates)
    for i = 1, totalParts do
        local part = cachedParts[i]
        if part and part.Parent and (not part.Anchored or (v9Enabled and partConstraints[part] and partConstraints[part].v9Anchored)) then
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

    local cap = v9Enabled and V9_PARTS_PER_TICK
        or (v8Enabled and V8_PARTS_PER_TICK
        or (v7Enabled and V7_PARTS_PER_TICK
        or (v6Enabled and V6_PARTS_PER_TICK
        or (v5Enabled and V5_PARTS_PER_TICK
        or (v4Enabled and V4_PARTS_PER_TICK
        or (v3Enabled and V3_PARTS_PER_TICK
        or (v2Enabled and V2_PARTS_PER_TICK or BASE_PARTS_PER_TICK)))))))
    if dt > 0.035 then
        cap = math.max(18, math.floor(cap * 0.6))
    end
    local budget = math.min(#candidates, cap)
    local gravity = Workspace.Gravity

    local v6Spin = Vector3.new(95 + speedAlpha * 240, 140 + speedAlpha * 280, 95 + speedAlpha * 240)
    local v4Spin = Vector3.new(26 + speedAlpha * 90, 32 + speedAlpha * 110, 22 + speedAlpha * 85)
    local v3Spin = Vector3.new(0, 18 + speedAlpha * 95, 0)
    local v2Spin = Vector3.new(0, 14 + speedAlpha * 78, 0)
    local v1Spin = Vector3.new(0, 8 + speedAlpha * 56, 0)
    local v1ThrowSpeed = 55 + speedAlpha * 340
    local v2MaxVel = 220 + speedAlpha * 680
    local v2Resp = 175 + speedAlpha * 25
    local v3MaxVel = 260 + speedAlpha * 740
    local v3Resp = 210 + speedAlpha * 35

    for i = 1, budget do
        if (i % 12 == 0) and (os.clock() - tickStart > FRAME_BUDGET_SEC) then
            break
        end

        local item = candidates[i]
        local part = item.part
        local targetRoot = item.root
        local distSq = item.distSq
        local pack = ensurePartConstraints(part)

        if v9Enabled then
            if not pack.anchorSaved then
                pack.anchorSaved = true
                pack.origAnchored = part.Anchored
                pack.v9Anchored = false
            end

            if not pack.v9Anchored then
                breakRopesConnectedToPart(part, pack, tickStart)
                if pack.mode ~= "V9_DROP" then
                    pack.mode = "V9_DROP"
                    pack.ap.Enabled = false
                    pack.vf.Enabled = false
                    pack.av.Enabled = false
                    pack.lv.Enabled = true
                end

                local dropSpeed = -(260 + speedAlpha * 540)
                pack.lv.VectorVelocity = Vector3.new(0, dropSpeed, 0)

                if tickStart - pack.lastWake >= WAKE_COOLDOWN then
                    pack.lastWake = tickStart
                    pcall(function()
                        part.AssemblyLinearVelocity = Vector3.new(0, dropSpeed, 0)
                    end)
                end

                local deltaY = targetRoot.Position.Y - part.Position.Y
                if deltaY >= V9_ANCHOR_DROP_DIST then
                    pack.v9Anchored = true
                    pack.mode = "V9_LOCK"
                    pack.lv.Enabled = false
                    pcall(function()
                        part.Anchored = true
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.AssemblyAngularVelocity = Vector3.zero
                    end)
                end
            else
                pack.ap.Enabled = false
                pack.lv.Enabled = false
                pack.av.Enabled = false
                pack.vf.Enabled = false
            end

        elseif v8Enabled then
            breakRopesConnectedToPart(part, pack, tickStart)
            local rootAtt = getPooledRootAttachment(targetRoot)
            local mass = part.AssemblyMass

            if pack.mode ~= "V8" then
                pack.mode = "V8"
                pack.touchedPart = false
                pack.av.Enabled = false
                pack.vf.Enabled = true
            end

            if distSq <= V8_TOUCH_DIST_SQ then
                pack.touchedPart = true
            end

            if not pack.touchedPart then
                rootAtt.Position = Vector3.zero
                pack.lv.Enabled = false
                pack.ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
                pack.ap.Enabled = true
                pack.ap.Responsiveness = 220 + speedAlpha * 40
                pack.ap.MaxVelocity = 380 + speedAlpha * 520
                pack.ap.Attachment1 = rootAtt
                pack.vf.Force = mass > 0 and Vector3.new(0, mass * gravity * 0.35, 0) or Vector3.zero

                if tickStart - pack.lastWake >= WAKE_COOLDOWN then
                    pack.lastWake = tickStart
                    local delta = targetRoot.Position - part.Position
                    if delta.Magnitude > 0.01 then
                        part.AssemblyLinearVelocity = delta.Unit * (85 + speedAlpha * 160)
                    end
                end
            else
                local slotAngle = orbitClock * 0.8 + i * 1.15
                local spread = 1.4 + (i % 3) * 1.35
                rootAtt.Position = Vector3.new(
                    math.cos(slotAngle) * spread,
                    V8_HEAD_HEIGHT + (i % 2) * 1.4,
                    math.sin(slotAngle) * spread
                )
                pack.lv.Enabled = false
                pack.ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
                pack.ap.Enabled = true
                pack.ap.Responsiveness = 180 + speedAlpha * 60
                pack.ap.MaxVelocity = 260 + speedAlpha * 340
                pack.ap.Attachment1 = rootAtt
                pack.vf.Force = mass > 0 and Vector3.new(0, mass * gravity * 1.02, 0) or Vector3.zero
            end

        elseif v7Enabled then
            if pack.mode ~= "V7" then
                pack.mode = "V7"
                pack.ap.Enabled = false
                pack.lv.Enabled = false
                pack.av.Enabled = false
                pack.vf.Enabled = false
            end
            setPartNoTouch(part, pack, true)

        elseif v6Enabled then
            breakRopesConnectedToPart(part, pack, tickStart)
            local rootAtt = getPooledRootAttachment(targetRoot)
            local angle = orbitClock * 1.4 + i * 0.85
            local ringR = V6_SPREAD_RADIUS + (i % 4) * 2.2
            local jitterY = math.sin(serverNow * 41 + i * 1.7) * (2.0 + speedAlpha * 4.5)
            rootAtt.Position = Vector3.new(
                math.cos(angle) * ringR + math.sin(serverNow * 53 + i) * 1.8,
                V6_HEAD_HEIGHT + jitterY,
                math.sin(angle) * ringR + math.cos(serverNow * 59 + i) * 1.8
            )

            if pack.mode ~= "V6" then
                pack.mode = "V6"
                pack.lv.Enabled = false
                pack.ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
                pack.ap.Enabled = true
                pack.av.Enabled = true
                pack.vf.Enabled = true
            end

            local mass = part.AssemblyMass
            pack.vf.Force = mass > 0 and Vector3.new(0, mass * gravity * 1.15, 0) or Vector3.zero
            pack.ap.Responsiveness = 250
            pack.ap.MaxVelocity = 1200
            pack.ap.Attachment1 = rootAtt
            pack.av.AngularVelocity = v6Spin

            if tickStart - pack.lastWake >= WAKE_COOLDOWN then
                pack.lastWake = tickStart
                part.AssemblyLinearVelocity = Vector3.new(
                    math.cos(serverNow * 59 + i) * 140,
                    math.sin(serverNow * 61 + i) * 120,
                    math.cos(serverNow * 67 + i) * 140
                )
            end

        elseif v5Enabled then
            breakRopesConnectedToPart(part, pack, tickStart)
            local rootAtt = getPooledRootAttachment(targetRoot)
            rootAtt.Position = Vector3.new(0, -VOID_DROP_DEPTH, 0)

            if pack.mode ~= "V5" then
                pack.mode = "V5"
                pack.vf.Enabled = false
                pack.av.Enabled = false
                pack.lv.Enabled = true
                pack.ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
                pack.ap.Enabled = true
            end

            pack.ap.Responsiveness = 245
            pack.ap.MaxVelocity = 950
            pack.ap.Attachment1 = rootAtt
            pack.lv.VectorVelocity = Vector3.new(0, -(320 + speedAlpha * 480), 0)

            if tickStart - pack.lastWake >= WAKE_COOLDOWN then
                pack.lastWake = tickStart
                part.AssemblyLinearVelocity = Vector3.new(0, -(360 + speedAlpha * 420), 0)
            end

        elseif v4Enabled then
            local broke = breakRopesConnectedToPart(part, pack, tickStart)
            local phase = (v4Clock + i * 0.37) % 1.0

            if pack.mode ~= "V4" then
                pack.mode = "V4"
                pack.ap.Enabled = false
                pack.lv.Enabled = true
                pack.av.Enabled = true
                pack.vf.Enabled = true
            end

            local mass = part.AssemblyMass
            pack.av.AngularVelocity = v4Spin

            if phase < 0.45 then
                pack.vf.Force = mass > 0 and Vector3.new(0, mass * gravity * 1.45, 0) or Vector3.zero
                pack.lv.VectorVelocity = Vector3.new(
                    math.sin(v4Clock * 29 + i) * 35,
                    85 + speedAlpha * 210,
                    math.cos(v4Clock * 31 + i) * 35
                )
            else
                pack.vf.Force = mass > 0 and Vector3.new(0, -mass * gravity * 0.65, 0) or Vector3.zero
                local dropSpeed = -(140 + speedAlpha * 320)
                pack.lv.VectorVelocity = Vector3.new(0, dropSpeed, 0)
                if broke or (tickStart - pack.lastWake >= WAKE_COOLDOWN) then
                    pack.lastWake = tickStart
                    part.AssemblyLinearVelocity = Vector3.new(0, dropSpeed, 0)
                end
            end

        elseif v3Enabled then
            local broke = breakRopesConnectedToPart(part, pack, tickStart)
            local rootAtt = getPooledRootAttachment(targetRoot)
            local angle = orbitClock + (i * 0.65)
            rootAtt.Position = Vector3.new(
                math.cos(angle) * ORBIT_RADIUS,
                HEAD_ABOVE_HEIGHT,
                math.sin(angle) * ORBIT_RADIUS
            )

            if pack.mode ~= "V3" then
                pack.mode = "V3"
                pack.lv.Enabled = false
                pack.ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
                pack.ap.Enabled = true
                pack.av.Enabled = true
                pack.vf.Enabled = true
            end

            local mass = part.AssemblyMass
            pack.vf.Force = mass > 0 and Vector3.new(0, mass * gravity * 1.08, 0) or Vector3.zero
            pack.ap.Responsiveness = v3Resp
            pack.ap.MaxVelocity = v3MaxVel
            pack.ap.Attachment1 = rootAtt
            pack.av.AngularVelocity = v3Spin

            if broke or (distSq > 25 and (tickStart - pack.lastWake >= WAKE_COOLDOWN)) then
                pack.lastWake = tickStart
                local goalWorld = targetRoot.Position + rootAtt.Position
                local delta = goalWorld - part.Position
                part.AssemblyLinearVelocity = delta.Unit * (120 + speedAlpha * 240)
            end

        elseif v2Enabled then
            pack.vf.Enabled = false
            local rootAtt = getPooledRootAttachment(targetRoot)
            rootAtt.Position = Vector3.zero
            if pack.mode ~= "V2" then
                pack.mode = "V2"
                pack.lv.Enabled = false
                pack.ap.Mode = Enum.PositionAlignmentMode.TwoAttachment
                pack.ap.Enabled = true
            end
            pack.ap.Responsiveness = v2Resp
            pack.ap.MaxVelocity = v2MaxVel
            pack.ap.Attachment1 = rootAtt

            if distSq > 16 and (tickStart - pack.lastWake >= WAKE_COOLDOWN) then
                pack.lastWake = tickStart
                local delta = targetRoot.Position - part.Position
                part.AssemblyLinearVelocity = delta.Unit * (90 + speedAlpha * 280)
                pack.av.Enabled = false
            else
                pack.av.Enabled = true
                pack.av.AngularVelocity = v2Spin
            end
        else
            pack.vf.Enabled = false
            if tickStart - pack.lastWake >= WAKE_COOLDOWN then
                pack.lastWake = tickStart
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
