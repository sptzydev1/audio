-- ==== SCRIPT IMPOORT by ikyy PAKE INI (Game A -> Game B JSON File Copy & Import Panel)

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local ENV = _G
pcall(function()
    if type(getgenv) == "function" then
        local e = getgenv()
        if type(e) == "table" then ENV = e end
    end
end)

local function getFn(name)
    local f
    pcall(function() f = ENV[name] end)
    if type(f) == "function" then return f end
    pcall(function() f = _G[name] end)
    if type(f) == "function" then return f end
    return nil
end

local listfiles    = getFn("listfiles")
local isfolder     = getFn("isfolder")
local isfile       = getFn("isfile")
local makefolder   = getFn("makefolder")
local readfile     = getFn("readfile")
local writefile    = getFn("writefile")
local setclipboard = getFn("setclipboard") or getFn("toclipboard")

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CoreGui           = game:GetService("CoreGui")
local TweenService      = game:GetService("TweenService")
local HttpService       = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")

local COPY_DIR = "IKYY_Copies"
local VERSION  = "v21.0-CROSSGAME"

local C = {
    bg0        = Color3.fromRGB(255, 255, 255),
    bg1        = Color3.fromRGB(250, 250, 252),
    bg2        = Color3.fromRGB(244, 244, 247),
    bg3        = Color3.fromRGB(238, 238, 242),
    bg4        = Color3.fromRGB(230, 230, 236),
    border     = Color3.fromRGB(215, 215, 222),
    btnWhite   = Color3.fromRGB(242, 242, 246),
    btnWhiteH  = Color3.fromRGB(228, 228, 235),
    txt0       = Color3.fromRGB(15,  15,  15),
    txt1       = Color3.fromRGB(25,  25,  25),
    txt2       = Color3.fromRGB(55,  55,  55),
    txt3       = Color3.fromRGB(90,  90,  90),
    ok         = Color3.fromRGB(20,  120, 70),
    warn       = Color3.fromRGB(165, 90,  10),
}

-- ════════════════════════════════
--   ENGINE: SNAPSHOT & CHUNK REBUILD
-- ════════════════════════════════
local Engine = {}
local SKIP_CLASSES = {
    Camera = true, Terrain = true, Script = true, LocalScript = true, ModuleScript = true,
}

local function vec3ToTable(v) return { x = v.X, y = v.Y, z = v.Z } end
local function color3ToHex(c)
    return string.format("#%02X%02X%02X",
        math.clamp(math.round(c.R * 255), 0, 255),
        math.clamp(math.round(c.G * 255), 0, 255),
        math.clamp(math.round(c.B * 255), 0, 255))
end
local function cframeToTable(cf)
    local p = cf.Position
    local rx, ry, rz = cf:ToEulerAnglesXYZ()
    return { pos = vec3ToTable(p), rotDeg = { x = math.deg(rx), y = math.deg(ry), z = math.deg(rz) } }
end
local function parseColor3(v)
    if typeof(v) == "Color3" then return v end
    if type(v) == "string" then
        local h = v:gsub("^#", "")
        if #h == 6 then
            local r, g, b = tonumber(h:sub(1,2),16), tonumber(h:sub(3,4),16), tonumber(h:sub(5,6),16)
            if r and g and b then return Color3.fromRGB(r,g,b) end
        end
    end
    return nil
end
local function parseVector3(v)
    if typeof(v) == "Vector3" then return v end
    if type(v) == "table" then
        local x, y, z = tonumber(v.x), tonumber(v.y), tonumber(v.z)
        if x and y and z then return Vector3.new(x,y,z) end
    end
    return nil
end
local function parseCFrame(v, origin)
    if type(v) ~= "table" then return nil end
    local pos = parseVector3(v.pos); if not pos then return nil end
    local cf = CFrame.new(pos)
    if type(v.rotDeg) == "table" then
        cf = cf * CFrame.Angles(
            math.rad(tonumber(v.rotDeg.x) or 0),
            math.rad(tonumber(v.rotDeg.y) or 0),
            math.rad(tonumber(v.rotDeg.z) or 0)
        )
    end
    return origin * cf
end
local function safeGet(inst, prop)
    local ok, val = pcall(function() return inst[prop] end)
    return ok and val or nil
end
local function isPlayerCharacter(inst)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then
            return true
        end
    end
    return false
end
local function sanitizeName(s)
    s = tostring(s or "Place"):gsub("[^%w%-%_ ]", "_")
    s = s:gsub("%s+", "_")
    return #s > 0 and s or "Place"
end
local function getPlaceTitle()
    local title = "Place_" .. tostring(game.PlaceId)
    pcall(function()
        local info = MarketplaceService:GetProductInfoAsync(game.PlaceId)
        if info and type(info.Name) == "string" and #info.Name > 0 then
            title = info.Name
        end
    end)
    return title
end

local function extractProps(inst)
    local props = {}
    if inst:IsA("BasePart") then
        props.cframe = cframeToTable(inst.CFrame)
        props.size = vec3ToTable(inst.Size)
        props.color = color3ToHex(inst.Color)
        props.material = inst.Material.Name
        local mv = safeGet(inst, "MaterialVariant")
        if type(mv) == "string" and mv ~= "" then props.materialVariant = mv end
        props.transparency = inst.Transparency
        props.anchored = inst.Anchored
        props.canCollide = inst.CanCollide
        props.castShadow = inst.CastShadow
        if inst:IsA("MeshPart") then
            props.meshId = inst.MeshId
            props.textureId = inst.TextureID
        elseif inst:IsA("Part") then
            props.shape = inst.Shape.Name
        elseif inst:IsA("UnionOperation") or inst:IsA("PartOperation") then
            props.assetId = safeGet(inst, "AssetId")
        end
    elseif inst:IsA("Model") then
        local okP, pv = pcall(function() return inst:GetPivot() end)
        if okP then props.pivot = cframeToTable(pv) end
        local sc = safeGet(inst, "Scale")
        if type(sc) == "number" then props.scale = sc end
    elseif inst:IsA("Light") then
        props.enabled = inst.Enabled
        props.color = color3ToHex(inst.Color)
        props.brightness = inst.Brightness
        if inst:IsA("PointLight") or inst:IsA("SpotLight") then props.range = inst.Range end
        if inst:IsA("SpotLight") then props.angle = inst.Angle end
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        props.texture = inst.Texture
        props.color3 = color3ToHex(inst.Color3)
        props.transparency = inst.Transparency
        props.face = inst.Face.Name
    elseif inst:IsA("SpecialMesh") then
        props.meshType = inst.MeshType.Name
        props.meshId = inst.MeshId
        props.textureId = inst.TextureId
        props.scale = vec3ToTable(inst.Scale)
        props.offset = vec3ToTable(inst.Offset)
    elseif inst:IsA("Sound") then
        props.soundId = inst.SoundId
        props.volume = inst.Volume
        props.looped = inst.Looped
    elseif inst:IsA("ValueBase") then
        local v = safeGet(inst, "Value")
        if v ~= nil then
            local t = typeof(v)
            if t == "Vector3" then props.value = vec3ToTable(v)
            elseif t == "Color3" then props.value = color3ToHex(v)
            else props.value = v end
        end
    end
    return props
end

function Engine.ExportWorkspace(maxNodes, maxDepth)
    maxNodes = maxNodes or 25000
    maxDepth = maxDepth or 50
    local count, skipped, truncated = 0, 0, false

    local function serialize(inst, depth)
        if SKIP_CLASSES[inst.ClassName] or isPlayerCharacter(inst) then
            skipped += 1
            return nil
        end
        if count >= maxNodes then
            truncated = true
            return nil
        end
        count += 1

        local node = { name = inst.Name, className = inst.ClassName, props = extractProps(inst) }
        local okT, tags = pcall(function() return inst:GetTags() end)
        if okT and type(tags) == "table" and #tags > 0 then node.tags = tags end

        local okA, attrs = pcall(function() return inst:GetAttributes() end)
        if okA and type(attrs) == "table" then
            local out, hasAny = {}, false
            for k, v in pairs(attrs) do
                hasAny = true
                local t = typeof(v)
                if t == "Vector3" then out[k] = vec3ToTable(v)
                elseif t == "Color3" then out[k] = color3ToHex(v)
                else out[k] = v end
            end
            if hasAny then node.attributes = out end
        end

        if depth < maxDepth then
            local kids = {}
            for _, ch in ipairs(inst:GetChildren()) do
                local s = serialize(ch, depth + 1)
                if s then table.insert(kids, s) end
                if truncated then break end
            end
            if #kids > 0 then node.children = kids end
        end
        return node
    end

    local roots = {}
    for _, ch in ipairs(workspace:GetChildren()) do
        local s = serialize(ch, 1)
        if s then table.insert(roots, s) end
        if truncated then break end
    end

    local placeName = getPlaceTitle()
    local payload = {
        meta = {
            placeId = game.PlaceId,
            placeName = placeName,
            exportedAtUtc = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            nodeCount = count,
            skippedCount = skipped,
            truncated = truncated,
        },
        tree = { name = "Workspace", className = "Folder", children = roots },
    }

    local ok, jsonStr = pcall(function() return HttpService:JSONEncode(payload) end)
    if not ok then return false, tostring(jsonStr), payload end
    return true, jsonStr, payload
end

local memoryCopies = {} -- fallback jika executor tidak punya writefile/listfiles

local function ensureCopyDir()
    if type(makefolder) == "function" then
        pcall(makefolder, COPY_DIR)
    end
end

function Engine.SaveAutoCopy(jsonStr, payload)
    ensureCopyDir()
    local placeName = sanitizeName(payload.meta.placeName)
    local stamp = tostring(os.time())
    local fileName = string.format("%s_%d_%s.json", placeName, game.PlaceId, stamp)
    local filePath = COPY_DIR .. "/" .. fileName

    if type(writefile) == "function" then
        local ok = pcall(writefile, filePath, jsonStr)
        if ok then
            return true, filePath, {
                fileName = fileName,
                path = filePath,
                placeName = payload.meta.placeName,
                placeId = payload.meta.placeId,
                nodeCount = payload.meta.nodeCount,
                fromMemory = false,
            }
        end
    end

    table.insert(memoryCopies, 1, {
        fileName = fileName,
        path = "MEMORY://" .. fileName,
        placeName = payload.meta.placeName,
        placeId = payload.meta.placeId,
        nodeCount = payload.meta.nodeCount,
        jsonStr = jsonStr,
        fromMemory = true,
    })
    if setclipboard then pcall(setclipboard, jsonStr) end
    return true, "MEMORY://" .. fileName, memoryCopies[1]
end

function Engine.ListCopyFiles()
    local list = {}
    local seen = {}

    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, COPY_DIR)
        if ok and type(files) == "table" then
            for _, p in ipairs(files) do
                if tostring(p):lower():match("%.json$") and not seen[p] then
                    seen[p] = true
                    local fname = tostring(p):match("([^/\\]+)$") or tostring(p)
                    local placeName = fname:match("^(.-)_%d+_") or fname
                    local nodeCount = "?"
                    if type(readfile) == "function" then
                        pcall(function()
                            local raw = readfile(p)
                            local dec = HttpService:JSONDecode(raw)
                            if dec and dec.meta then
                                if type(dec.meta.placeName) == "string" and #dec.meta.placeName > 0 then
                                    placeName = dec.meta.placeName
                                end
                                if dec.meta.nodeCount then nodeCount = tostring(dec.meta.nodeCount) end
                            end
                        end)
                    end
                    table.insert(list, {
                        path = p,
                        fileName = fname,
                        placeName = placeName,
                        nodeCount = nodeCount,
                        fromMemory = false,
                    })
                end
            end
        end
    end

    for _, m in ipairs(memoryCopies) do
        table.insert(list, m)
    end
    return list
end

function Engine.StartChunkImport(entry, parent, opts, onLog, onProgress, onDone)
    opts = opts or {}
    local chunkSize  = math.max(1, opts.chunkSize or 180)
    local yieldDelay = math.max(0, opts.yieldDelay or 0.02)
    local cancelFlag = { cancelled = false }

    task.spawn(function()
        onLog("Baca file: " .. entry.fileName)
        local rawJson
        if entry.fromMemory then
            rawJson = entry.jsonStr
        elseif type(readfile) == "function" then
            local okR, data = pcall(readfile, entry.path)
            if not okR or type(data) ~= "string" then
                onLog("ERR: gagal baca file " .. tostring(data))
                onDone(false, 0)
                return
            end
            rawJson = data
        else
            onLog("ERR: readfile tidak tersedia.")
            onDone(false, 0)
            return
        end

        local okD, payload = pcall(function() return HttpService:JSONDecode(rawJson) end)
        if not okD or type(payload) ~= "table" or type(payload.tree) ~= "table" then
            onLog("ERR: JSON tidak valid.")
            onDone(false, 0)
            return
        end

        local totalEst = (payload.meta and type(payload.meta.nodeCount) == "number" and payload.meta.nodeCount > 0)
            and payload.meta.nodeCount or 1000
        local queue = {}
        for _, child in ipairs(payload.tree.children or {}) do
            table.insert(queue, { node = child, parent = parent })
        end

        local head, built, chunkIdx = 1, 0, 0
        local function makeFallback(cls)
            local ok, inst = pcall(Instance.new, cls)
            if ok and inst then return inst end
            if cls == "MeshPart" or cls == "UnionOperation" or cls == "WedgePart" or cls == "CornerWedgePart" then
                local p = Instance.new("Part")
                p:SetAttribute("OriginalClassName", cls)
                return p
            end
            return nil
        end

        local function applyProps(inst, props)
            if type(props) ~= "table" then return end
            if inst:IsA("BasePart") then
                local sz = parseVector3(props.size); if sz then inst.Size = sz end
                local col = parseColor3(props.color); if col then inst.Color = col end
                if type(props.material) == "string" then pcall(function() inst.Material = Enum.Material[props.material] end) end
                if type(props.materialVariant) == "string" and props.materialVariant ~= "" then pcall(function() inst.MaterialVariant = props.materialVariant end) end
                if type(props.transparency) == "number" then inst.Transparency = math.clamp(props.transparency, 0, 1) end
                inst.Anchored = true
                if type(props.canCollide) == "boolean" then inst.CanCollide = props.canCollide end
                if type(props.castShadow) == "boolean" then inst.CastShadow = props.castShadow end
                if inst:IsA("Part") and type(props.shape) == "string" then pcall(function() inst.Shape = Enum.PartType[props.shape] end) end
                local cf = parseCFrame(props.cframe, CFrame.identity); if cf then inst.CFrame = cf end
            elseif inst:IsA("Model") then
                local pv = parseCFrame(props.pivot, CFrame.identity)
                if pv then pcall(function() inst:PivotTo(pv) end) end
                if type(props.scale) == "number" then pcall(function() inst:ScaleTo(props.scale) end) end
            elseif inst:IsA("Light") then
                if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
                local col = parseColor3(props.color); if col then inst.Color = col end
                if type(props.brightness) == "number" then inst.Brightness = props.brightness end
                if (inst:IsA("PointLight") or inst:IsA("SpotLight")) and type(props.range) == "number" then inst.Range = props.range end
                if inst:IsA("SpotLight") and type(props.angle) == "number" then inst.Angle = props.angle end
            elseif inst:IsA("Decal") or inst:IsA("Texture") then
                if type(props.texture) == "string" then inst.Texture = props.texture end
                local col = parseColor3(props.color3); if col then inst.Color3 = col end
                if type(props.transparency) == "number" then inst.Transparency = props.transparency end
                if type(props.face) == "string" then pcall(function() inst.Face = Enum.NormalId[props.face] end) end
            elseif inst:IsA("SpecialMesh") then
                if type(props.meshType) == "string" then pcall(function() inst.MeshType = Enum.MeshType[props.meshType] end) end
                if type(props.meshId) == "string" then inst.MeshId = props.meshId end
                if type(props.textureId) == "string" then inst.TextureId = props.textureId end
                local sc = parseVector3(props.scale); if sc then inst.Scale = sc end
                local off = parseVector3(props.offset); if off then inst.Offset = off end
            elseif inst:IsA("Sound") then
                if type(props.soundId) == "string" then inst.SoundId = props.soundId end
                if type(props.volume) == "number" then inst.Volume = props.volume end
                if type(props.looped) == "boolean" then inst.Looped = props.looped end
            elseif inst:IsA("ValueBase") and props.value ~= nil then
                local v = props.value
                if type(v) == "table" and v.x then v = parseVector3(v) or v
                elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then v = parseColor3(v) or v end
                pcall(function() inst.Value = v end)
            end
        end

        while head <= #queue and not cancelFlag.cancelled do
            chunkIdx += 1
            local inChunk = 0
            local pending = {}

            while head <= #queue and inChunk < chunkSize and not cancelFlag.cancelled do
                local item = queue[head]; head += 1; inChunk += 1
                local node = item.node
                local cls = (type(node.className) == "string") and node.className or "Folder"
                local inst = makeFallback(cls)
                if inst then
                    inst.Name = (type(node.name) == "string" and #node.name > 0) and node.name or cls
                    applyProps(inst, node.props)
                    if type(node.attributes) == "table" then
                        for k, v in pairs(node.attributes) do
                            if type(v) == "table" and v.x then v = parseVector3(v) or v
                            elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then v = parseColor3(v) or v end
                            pcall(function() inst:SetAttribute(k, v) end)
                        end
                    end
                    if type(node.tags) == "table" then
                        for _, t in ipairs(node.tags) do
                            if type(t) == "string" then pcall(function() CollectionService:AddTag(inst, t) end) end
                        end
                    end
                    table.insert(pending, { inst = inst, parent = item.parent })
                    built += 1
                    for _, ch in ipairs(node.children or {}) do
                        table.insert(queue, { node = ch, parent = inst })
                    end
                end
            end

            for _, p in ipairs(pending) do p.inst.Parent = p.parent end
            local pct = math.clamp(built / math.max(totalEst, built, 1), 0, 1)
            onProgress(pct, string.format("Loop #%d | %d node", chunkIdx, built))
            if chunkIdx % 5 == 0 then
                onLog(string.format("Chunk #%d selesai (%d node)", chunkIdx, built))
            end

            if head <= #queue and not cancelFlag.cancelled then
                task.wait(yieldDelay)
            end
        end

        if cancelFlag.cancelled then
            pcall(function() parent:Destroy() end)
            onLog("Import dibatalkan & folder dibersihkan.")
            onDone(false, built)
            return
        end

        onLog("Selesai import " .. entry.placeName .. " (" .. built .. " node)")
        onDone(true, built)
    end)

    return {
        Cancel = function() cancelFlag.cancelled = true end,
    }
end

-- ════════════════════════════════
--   GUI (Search | Copy | Import | Console List | Loop Progress | Console)
-- ════════════════════════════════
for _, n in ipairs({ "IKYY_Importer", "IKYY_CrossGame_GUI" }) do
    local old = CoreDest:FindFirstChild(n)
    if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_CrossGame_GUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.Parent = CoreDest

local function corner(p, r)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p
end
local function stroke(p, col, th)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1; s.Parent = p
end
local function mkBtn(parent, txt, sz, pos, bg, tc)
    local b = Instance.new("TextButton")
    b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0
    b.Text = txt; b.TextColor3 = tc or C.txt0; b.Font = Enum.Font.GothamBold; b.TextSize = 10
    b.AutoButtonColor = false; b.Parent = parent; corner(b, 6); stroke(b, C.border, 1)
    b.MouseEnter:Connect(function() TweenService:Create(b, TweenInfo.new(0.1), { BackgroundColor3 = C.btnWhiteH }):Play() end)
    b.MouseLeave:Connect(function() TweenService:Create(b, TweenInfo.new(0.1), { BackgroundColor3 = bg }):Play() end)
    return b
end

local ToggleBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 56, 0, 30), UDim2.new(0, 16, 0, 60), C.bg0, C.txt0)
ToggleBtn.Position = UDim2.new(0, 710, 0, 38)

local Panel = Instance.new("Frame")
Panel.Size = UDim2.new(0, 440, 0, 390)
Panel.Position = UDim2.new(0.5, -220, 0.5, -195)
Panel.BackgroundColor3 = C.bg1; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.Parent = ScreenGui
corner(Panel, 10); stroke(Panel, C.border, 1.4)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -80, 0, 26); titleLbl.Position = UDim2.new(0, 12, 0, 6)
titleLbl.BackgroundTransparency = 1; titleLbl.Text = "IKYY CROSS-GAME COPY / IMPORT (" .. VERSION .. ")"
titleLbl.TextColor3 = C.txt0; titleLbl.Font = Enum.Font.GothamBold; titleLbl.TextSize = 11
titleLbl.TextXAlignment = Enum.TextXAlignment.Left; titleLbl.Parent = Panel

local closeBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 24), UDim2.new(1, -36, 0, 7), C.bg2, C.txt0)

-- Baris: SEARCH (kiri) | COPY (tengah) | IMPORT (kanan)
local searchBox = Instance.new("TextBox")
searchBox.Size = UDim2.new(0, 210, 0, 30); searchBox.Position = UDim2.new(0, 12, 0, 38)
searchBox.BackgroundColor3 = C.bg2; searchBox.PlaceholderText = "Search nama place / file..."
searchBox.PlaceholderColor3 = C.txt3; searchBox.Text = ""; searchBox.TextColor3 = C.txt0
searchBox.Font = Enum.Font.Gotham; searchBox.TextSize = 10; searchBox.ClearTextOnFocus = false
searchBox.Parent = Panel; corner(searchBox, 6); stroke(searchBox, C.border, 1)

local copyBtn   = mkBtn(Panel, "COPY",   UDim2.new(0, 96, 0, 30), UDim2.new(0, 230, 0, 38), C.btnWhite, C.txt0)
local importBtn = mkBtn(Panel, "IMPORT", UDim2.new(0, 96, 0, 30), UDim2.new(1, -108, 0, 38), C.btnWhite, C.txt0)

-- Console List File (contoh list: namaplace    import)
local listHeader = Instance.new("TextLabel")
listHeader.Size = UDim2.new(1, -24, 0, 18); listHeader.Position = UDim2.new(0, 12, 0, 74)
listHeader.BackgroundTransparency = 1; listHeader.Text = "CONSOLE LIST FILE (Game A -> Game B)"
listHeader.TextColor3 = C.txt2; listHeader.Font = Enum.Font.GothamBold; listHeader.TextSize = 9
listHeader.TextXAlignment = Enum.TextXAlignment.Left; listHeader.Parent = Panel

local listScroll = Instance.new("ScrollingFrame")
listScroll.Size = UDim2.new(1, -24, 0, 130); listScroll.Position = UDim2.new(0, 12, 0, 92)
listScroll.BackgroundColor3 = C.bg2; listScroll.BorderSizePixel = 0; listScroll.ScrollBarThickness = 4
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0); listScroll.Parent = Panel
corner(listScroll, 6); stroke(listScroll, C.border, 1)

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4); listLayout.Parent = listScroll

-- Loop Loading Proses
local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -24, 0, 12); barBg.Position = UDim2.new(0, 12, 0, 230)
barBg.BackgroundColor3 = C.bg3; barBg.BorderSizePixel = 0; barBg.Parent = Panel; corner(barBg, 6)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0); barFill.BackgroundColor3 = C.ok; barFill.BorderSizePixel = 0; barFill.Parent = barBg; corner(barFill, 6)

local loopLbl = Instance.new("TextLabel")
loopLbl.Size = UDim2.new(1, -110, 0, 20); loopLbl.Position = UDim2.new(0, 12, 0, 246)
loopLbl.BackgroundTransparency = 1; loopLbl.Text = "Loop: Idle"
loopLbl.TextColor3 = C.txt1; loopLbl.Font = Enum.Font.Gotham; loopLbl.TextSize = 9
loopLbl.TextXAlignment = Enum.TextXAlignment.Left; loopLbl.Parent = Panel

local cancelBtn = mkBtn(Panel, "BATAL", UDim2.new(0, 84, 0, 22), UDim2.new(1, -96, 0, 245), C.bg3, C.warn)

-- Console Log
local consoleBox = Instance.new("TextBox")
consoleBox.Size = UDim2.new(1, -24, 0, 102); consoleBox.Position = UDim2.new(0, 12, 0, 274)
consoleBox.BackgroundColor3 = C.bg0; consoleBox.TextColor3 = C.txt1; consoleBox.Font = Enum.Font.Code
consoleBox.TextSize = 9; consoleBox.MultiLine = true; consoleBox.TextEditable = false
consoleBox.ClearTextOnFocus = false; consoleBox.TextXAlignment = Enum.TextXAlignment.Left
consoleBox.TextYAlignment = Enum.TextYAlignment.Top; consoleBox.Text = "[console siap]\n"
consoleBox.Parent = Panel; corner(consoleBox, 6); stroke(consoleBox, C.border, 1)

local logLines = { "[console siap]" }
local function pushLog(msg)
    table.insert(logLines, tostring(msg))
    if #logLines > 25 then table.remove(logLines, 1) end
    consoleBox.Text = table.concat(logLines, "\n")
end

local filesCache = {}
local selectedEntry = nil
local busy = false
local activeJob = nil

local function runImportEntry(entry)
    if busy or not entry then return end
    busy = true
    selectedEntry = entry
    barFill.Size = UDim2.new(0, 0, 1, 0)
    loopLbl.Text = "Loop: memulai..."

    local outFolder = Instance.new("Folder")
    outFolder.Name = "IKYY_Imported_" .. tostring(game.PlaceId)
    outFolder.Parent = workspace

    activeJob = Engine.StartChunkImport(
        entry,
        outFolder,
        { chunkSize = 180, yieldDelay = 0.02 },
        pushLog,
        function(pct, statusText)
            barFill.Size = UDim2.new(pct, 0, 1, 0)
            loopLbl.Text = "Loop: " .. statusText
        end,
        function(ok, built)
            activeJob = nil
            busy = false
            if ok then
                barFill.Size = UDim2.new(1, 0, 1, 0)
                loopLbl.Text = string.format("Loop: selesai (%d node)", built)
            else
                barFill.Size = UDim2.new(0, 0, 1, 0)
                loopLbl.Text = "Loop: berhenti"
            end
        end
    )
end

local function refreshList()
    for _, ch in ipairs(listScroll:GetChildren()) do
        if ch:IsA("Frame") then ch:Destroy() end
    end
    filesCache = Engine.ListCopyFiles()
    local q = string.lower(searchBox.Text or "")
    local shown = 0

    for _, entry in ipairs(filesCache) do
        local hay = string.lower(entry.placeName .. " " .. entry.fileName)
        if q == "" or hay:find(q, 1, true) then
            shown += 1
            local row = Instance.new("Frame")
            row.Size = UDim2.new(1, -8, 0, 28)
            row.BackgroundColor3 = (selectedEntry == entry) and C.btnWhiteH or C.bg3
            row.Parent = listScroll; corner(row, 5)

            local nameLbl = Instance.new("TextLabel")
            nameLbl.Size = UDim2.new(1, -86, 1, 0); nameLbl.Position = UDim2.new(0, 8, 0, 0)
            nameLbl.BackgroundTransparency = 1
            nameLbl.Text = string.format("%s  (%s node)", entry.placeName, entry.nodeCount)
            nameLbl.TextColor3 = C.txt0; nameLbl.Font = Enum.Font.Gotham; nameLbl.TextSize = 9
            nameLbl.TextXAlignment = Enum.TextXAlignment.Left; nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
            nameLbl.Parent = row

            local rowImport = mkBtn(row, "IMPORT", UDim2.new(0, 72, 0, 20), UDim2.new(1, -78, 0.5, -10), C.btnWhite, C.txt0)
            rowImport.MouseButton1Click:Connect(function()
                runImportEntry(entry)
            end)
        end
    end
    listScroll.CanvasSize = UDim2.new(0, 0, 0, shown * 32 + 6)
end

copyBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true
    loopLbl.Text = "Loop: menyalin Workspace..."
    barFill.Size = UDim2.new(0.45, 0, 1, 0)
    task.spawn(function()
        local ok, jsonStr, payload = Engine.ExportWorkspace(25000, 50)
        if not ok then
            pushLog("ERR copy: " .. tostring(jsonStr))
            busy = false; barFill.Size = UDim2.new(0, 0, 1, 0); loopLbl.Text = "Loop: gagal"
            return
        end
        local _, savedPath, metaEntry = Engine.SaveAutoCopy(jsonStr, payload)
        selectedEntry = metaEntry
        refreshList()
        barFill.Size = UDim2.new(1, 0, 1, 0)
        loopLbl.Text = "Loop: auto-save selesai"
        pushLog("Auto-save: " .. savedPath .. " (" .. tostring(payload.meta.nodeCount) .. " node)")
        busy = false
    end)
end)

importBtn.MouseButton1Click:Connect(function()
    if busy then return end
    refreshList()
    local target = selectedEntry or filesCache[1]
    if not target then
        pushLog("Belum ada file copy. Tekan COPY di Game A dulu.")
        return
    end
    runImportEntry(target)
end)

cancelBtn.MouseButton1Click:Connect(function()
    if activeJob then
        activeJob.Cancel()
        loopLbl.Text = "Loop: membatalkan..."
    end
end)

searchBox:GetPropertyChangedSignal("Text"):Connect(refreshList)

-- Drag & Toggle
local open = false
ToggleBtn.MouseButton1Click:Connect(function()
    open = not open
    Panel.Visible = open
    if open then refreshList() end
end)
closeBtn.MouseButton1Click:Connect(function()
    open = false
    Panel.Visible = false
end)

local dragging, dragStart, startPos
Panel.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType.Touch then
        dragging, dragStart, startPos = true, i.Position, Panel.Position
    end
end)
Panel.InputChanged:Connect(function(i)
    if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType.Touch) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
Panel.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

pushLog("Loaded " .. VERSION .. " | Dir: " .. COPY_DIR)
-- ====by ikyy
