-- ==== SCRIPT IMPOORT by ikyy PAKE INI (JSON Export & Chunked Rebuild Panel)

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local ALLOWED_PLACE_ID = 0
if ALLOWED_PLACE_ID ~= 0 and game.PlaceId ~= ALLOWED_PLACE_ID then
    warn("[IKYY Importer] PlaceId tidak diizinkan: " .. tostring(game.PlaceId))
    return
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

local listfiles = getFn("listfiles")
local isfolder  = getFn("isfolder")
local readfile  = getFn("readfile")
local writefile = getFn("writefile")

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService     = game:GetService("InsertService")
local CoreGui           = game:GetService("CoreGui")
local TweenService      = game:GetService("TweenService")
local HttpService       = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local RunService        = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")
local VERSION = "v20.4-JSON-PANEL"

_G.MA_IMPORTER_SOURCES = _G.MA_IMPORTER_SOURCES or {}

-- ════════════════════════════════
--   SOURCE SANITIZER & REWRITER
-- ════════════════════════════════
local HTML_ENTITIES = {
    ["&lt;"] = "<",
    ["&gt;"] = ">",
    ["&quot;"] = '"',
    ["&apos;"] = "'",
    ["&amp;"] = "&",
}

local function sanitizeSource(src)
    if type(src) ~= "string" or src == "" then
        return src
    end

    if src:find("<font", 1, true)
        or src:find("<b>", 1, true)
        or src:find("<br", 1, true)
        or src:find("&lt;", 1, true)
        or src:find("&gt;", 1, true)
        or src:find("&amp;", 1, true)
        or src:find("&#", 1, true)
    then
        src = src:gsub("<br%s*/?>", "\n")
        src = src:gsub("<[^>]+>", "")
        src = src:gsub("&#[xX](%x+);", function(h)
            local n = tonumber(h, 16)
            return n and string.char(n) or ""
        end)
        src = src:gsub("&#(%d+);", function(d)
            local n = tonumber(d)
            return n and string.char(n) or ""
        end)
        src = src:gsub("&(%a+);", function(name)
            local key = "&" .. name .. ";"
            return HTML_ENTITIES[key] or key
        end)
    end

    src = src:gsub("\r\n", "\n")
    src = src:gsub(string.char(0) .. "*$", "")
    return src
end

local function rewriteSource(src, inst, mode)
    local cleaned = sanitizeSource(src)
    if type(cleaned) ~= "string" then
        return cleaned
    end
    if mode == "runtime" then
        return cleaned
    end

    local name = (typeof(inst) == "Instance") and inst.Name or "Unknown"
    local cls  = (typeof(inst) == "Instance") and inst.ClassName or "Script"

    if cleaned == "" then
        return string.format("-- [IKYY Rewrite] %s (%s) kosong\n", cls, name)
    end

    if not cleaned:find("^%-%-%s*%[IKYY Rewrite%]") then
        cleaned = string.format("-- [IKYY Rewrite] %s: %s\n%s", cls, name, cleaned)
    end

    local maxLen = 150000
    if #cleaned > maxLen then
        cleaned = string.sub(cleaned, 1, maxLen)
            .. "\n\n-- [IKYY Rewrite] Terpotong karena melebihi batas UI."
    end
    return cleaned
end

ENV.IKYY_SanitizeSource = sanitizeSource
ENV.IKYY_RewriteSource  = rewriteSource

-- ════════════════════════════════
--   PALETTE (White & Soft Gray — IKYY Style)
-- ════════════════════════════════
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
    hiWhite    = Color3.fromRGB(255, 255, 255),
    ok         = Color3.fromRGB(20,  120, 70),
    warn       = Color3.fromRGB(140, 95,  10),
}

local totalLoaded = 0

-- ════════════════════════════════
--   JSON EXPORTER & CHUNKED LOADER ENGINE
-- ════════════════════════════════
local MapJsonEngine = {}

local function vec3ToTable(v)
    return { x = v.X, y = v.Y, z = v.Z }
end

local function color3ToHex(c)
    return string.format(
        "#%02X%02X%02X",
        math.clamp(math.round(c.R * 255), 0, 255),
        math.clamp(math.round(c.G * 255), 0, 255),
        math.clamp(math.round(c.B * 255), 0, 255)
    )
end

local function cframeToTable(cf)
    local pos = cf.Position
    local rx, ry, rz = cf:ToEulerAnglesXYZ()
    return {
        pos = vec3ToTable(pos),
        rotDeg = { x = math.deg(rx), y = math.deg(ry), z = math.deg(rz) },
    }
end

local function parseColor3(value)
    if typeof(value) == "Color3" then return value end
    if type(value) == "string" then
        local hex = value:gsub("^#", "")
        if #hex == 6 then
            local r = tonumber(hex:sub(1, 2), 16)
            local g = tonumber(hex:sub(3, 4), 16)
            local b = tonumber(hex:sub(5, 6), 16)
            if r and g and b then return Color3.fromRGB(r, g, b) end
        end
    end
    return nil
end

local function parseVector3(value)
    if typeof(value) == "Vector3" then return value end
    if type(value) == "table" then
        local x, y, z = tonumber(value.x), tonumber(value.y), tonumber(value.z)
        if x and y and z then return Vector3.new(x, y, z) end
    end
    return nil
end

local function parseCFrame(value, origin)
    if typeof(value) == "CFrame" then return origin * value end
    if type(value) ~= "table" then return nil end
    local pos = parseVector3(value.pos)
    if not pos then return nil end
    local cf = CFrame.new(pos)
    local rot = value.rotDeg
    if type(rot) == "table" then
        cf = cf * CFrame.Angles(
            math.rad(tonumber(rot.x) or 0),
            math.rad(tonumber(rot.y) or 0),
            math.rad(tonumber(rot.z) or 0)
        )
    end
    return origin * cf
end

function MapJsonEngine.Export(root, opts)
    opts = opts or {}
    local maxDepth = opts.maxDepth or 40
    local maxNodes = opts.maxNodes or 15000
    local counter = { count = 0, truncated = false }

    local function extractProps(inst)
        local props = {}
        if inst:IsA("BasePart") then
            props.cframe = cframeToTable(inst.CFrame)
            props.size = vec3ToTable(inst.Size)
            props.color = color3ToHex(inst.Color)
            props.material = inst.Material.Name
            props.transparency = inst.Transparency
            props.anchored = inst.Anchored
            props.canCollide = inst.CanCollide
            props.castShadow = inst.CastShadow
            if inst:IsA("MeshPart") then
                props.meshId = inst.MeshId
                props.textureId = inst.TextureID
            elseif inst:IsA("Part") then
                props.shape = inst.Shape.Name
            end
        elseif inst:IsA("Light") then
            props.enabled = inst.Enabled
            props.color = color3ToHex(inst.Color)
            props.brightness = inst.Brightness
            if inst:IsA("PointLight") or inst:IsA("SpotLight") then props.range = inst.Range end
            if inst:IsA("SpotLight") then props.angle = inst.Angle end
        elseif inst:IsA("ValueBase") then
            local ok, val = pcall(function() return inst.Value end)
            if ok then
                local t = typeof(val)
                if t == "Vector3" then props.value = vec3ToTable(val)
                elseif t == "Color3" then props.value = color3ToHex(val)
                else props.value = val end
            end
        end
        return props
    end

    local function serializeNode(inst, depth)
        if counter.count >= maxNodes then
            counter.truncated = true
            return nil
        end
        counter.count += 1

        local node = {
            name = inst.Name,
            className = inst.ClassName,
            props = extractProps(inst),
        }

        local okTags, tags = pcall(function() return inst:GetTags() end)
        if okTags and type(tags) == "table" and #tags > 0 then
            node.tags = tags
        end

        local okAttrs, attrs = pcall(function() return inst:GetAttributes() end)
        if okAttrs and type(attrs) == "table" then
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
            local children = {}
            for _, child in ipairs(inst:GetChildren()) do
                local ser = serializeNode(child, depth + 1)
                if ser then table.insert(children, ser) else break end
            end
            if #children > 0 then node.children = children end
        end
        return node
    end

    local payload = {
        meta = {
            exportedAtUtc = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            placeId = game.PlaceId,
            rootName = root.Name,
            rootClass = root.ClassName,
            nodeCount = 0,
            truncated = false,
        },
        tree = serializeNode(root, 0),
    }
    payload.meta.nodeCount = counter.count
    payload.meta.truncated = counter.truncated

    local ok, jsonStr = pcall(function()
        return HttpService:JSONEncode(payload)
    end)
    if not ok then
        return false, tostring(jsonStr), counter
    end
    return true, jsonStr, counter
end

function MapJsonEngine.BuildChunkedAsync(jsonString, opts)
    opts = opts or {}
    local okDec, payload = pcall(function() return HttpService:JSONDecode(jsonString) end)
    if not okDec or type(payload) ~= "table" or type(payload.tree) ~= "table" then
        return nil, "JSON tidak valid: field 'tree' wajib ada."
    end

    local parent = opts.parent or workspace
    local origin = opts.originCFrame or CFrame.identity
    local maxDepth = opts.maxDepth or 40
    local maxNodes = opts.maxNodes or 15000
    local chunkSize = math.max(1, opts.chunkSize or 200)
    local yieldDelay = math.max(0, opts.yieldDelay or 0.02)
    local yieldMode = opts.yieldMode or "task.wait"
    local anchorAll = (opts.anchorAllParts ~= false)
    local cleanupOnCancel = (opts.cleanupOnCancel == true)

    local metaCount = (type(payload.meta) == "table" and type(payload.meta.nodeCount) == "number") and payload.meta.nodeCount or maxNodes
    local totalEst = math.min(maxNodes, metaCount > 0 and metaCount or maxNodes)

    local cancelled, done = false, false
    local builtCount, skippedCount, chunkCount = 0, 0, 0
    local createdRoots = {}
    local stats = { roots = createdRoots, builtCount = 0, skippedCount = 0, totalEstimated = totalEst, chunkCount = 0, cancelled = false }
    local doneEvent = Instance.new("BindableEvent")

    local function yieldStep()
        if yieldMode == "heartbeat" then
            RunService.Heartbeat:Wait()
            if yieldDelay > 0 then task.wait(yieldDelay) end
        else
            task.wait(yieldDelay)
        end
    end

    local function createFallback(className)
        local ok, inst = pcall(Instance.new, className)
        if ok and inst then return inst end
        if className == "MeshPart" or className == "UnionOperation" or className == "WedgePart" or className == "CornerWedgePart" then
            local part = Instance.new("Part")
            part:SetAttribute("OriginalClassName", className)
            return part
        end
        return nil
    end

    local function applyProps(inst, props)
        if type(props) ~= "table" then return end
        if inst:IsA("BasePart") then
            local sz = parseVector3(props.size); if sz then inst.Size = sz end
            local col = parseColor3(props.color); if col then inst.Color = col end
            if type(props.material) == "string" then
                pcall(function() inst.Material = Enum.Material[props.material] end)
            end
            if type(props.transparency) == "number" then inst.Transparency = math.clamp(props.transparency, 0, 1) end
            if type(props.canCollide) == "boolean" then inst.CanCollide = props.canCollide end
            if type(props.castShadow) == "boolean" then inst.CastShadow = props.castShadow end
            inst.Anchored = anchorAll and true or (props.anchored == true)
            if inst:IsA("Part") and type(props.shape) == "string" then
                pcall(function() inst.Shape = Enum.PartType[props.shape] end)
            end
            local cf = parseCFrame(props.cframe, origin); if cf then inst.CFrame = cf end
        elseif inst:IsA("Light") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            local col = parseColor3(props.color); if col then inst.Color = col end
            if type(props.brightness) == "number" then inst.Brightness = props.brightness end
            if (inst:IsA("PointLight") or inst:IsA("SpotLight")) and type(props.range) == "number" then inst.Range = props.range end
            if inst:IsA("SpotLight") and type(props.angle) == "number" then inst.Angle = props.angle end
        elseif inst:IsA("ValueBase") and props.value ~= nil then
            local v = props.value
            if type(v) == "table" and v.x then v = parseVector3(v) or v
            elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then v = parseColor3(v) or v end
            pcall(function() inst.Value = v end)
        end
    end

    task.spawn(function()
        local queue = { { node = payload.tree, parent = parent, depth = 0, isRoot = true } }
        local head = 1

        while head <= #queue and not cancelled do
            if builtCount >= maxNodes then
                skippedCount += (#queue - head + 1)
                break
            end

            chunkCount += 1
            local inChunk = 0
            local pendingParents = {}

            while head <= #queue and inChunk < chunkSize and not cancelled do
                if builtCount >= maxNodes then skippedCount += 1; head += 1; continue end
                local item = queue[head]; head += 1; inChunk += 1
                local node = item.node
                local clsName = (type(node.className) == "string") and node.className or "Folder"
                local inst = createFallback(clsName)
                if not inst then skippedCount += 1; continue end

                inst.Name = (type(node.name) == "string" and #node.name > 0) and node.name or clsName
                applyProps(inst, node.props)

                if type(node.attributes) == "table" then
                    for k, v in pairs(node.attributes) do
                        if type(v) == "table" and v.x then v = parseVector3(v) or v
                        elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then v = parseColor3(v) or v end
                        pcall(function() inst:SetAttribute(k, v) end)
                    end
                end
                if type(node.tags) == "table" then
                    for _, tag in ipairs(node.tags) do
                        if type(tag) == "string" then pcall(function() CollectionService:AddTag(inst, tag) end) end
                    end
                end

                table.insert(pendingParents, { inst = inst, parent = item.parent })
                builtCount += 1
                if item.isRoot then table.insert(createdRoots, inst) end

                if item.depth < maxDepth and type(node.children) == "table" then
                    for _, child in ipairs(node.children) do
                        if type(child) == "table" then
                            table.insert(queue, { node = child, parent = inst, depth = item.depth + 1, isRoot = false })
                        end
                    end
                end
            end

            for _, entry in ipairs(pendingParents) do
                entry.inst.Parent = entry.parent
            end

            if opts.onProgress then
                pcall(opts.onProgress, builtCount, skippedCount, totalEst, chunkCount)
            end

            if head <= #queue and not cancelled and builtCount < maxNodes then
                yieldStep()
            end
        end

        if cancelled and cleanupOnCancel then
            for _, r in ipairs(createdRoots) do pcall(function() r:Destroy() end) end
            table.clear(createdRoots)
        end

        stats.builtCount = builtCount
        stats.skippedCount = skippedCount
        stats.chunkCount = chunkCount
        stats.cancelled = cancelled
        done = true
        doneEvent:Fire(stats)
    end)

    return {
        Cancel = function() cancelled = true end,
        IsDone = function() return done end,
        Wait = function()
            if not done then doneEvent.Event:Wait() end
            return stats
        end,
    }
end

ENV.IKYY_MapJsonEngine = MapJsonEngine

-- ════════════════════════════════
--   STUDIO LITE INTEGRATION
-- ════════════════════════════════
local slFolder    = ReplicatedStorage:FindFirstChild("StudioLiteFolder")
local serverFuncs = slFolder and slFolder:FindFirstChild("ServerFunctions")

local function triggerServerLoad(idStr)
    if not serverFuncs or not idStr or idStr == "" then return end
    local id = tostring(idStr):match("%d+")
    if id then
        pcall(function()
            serverFuncs:InvokeServer("LoadMeshToRuntimeMeshes", tonumber(id))
        end)
    end
end

local SL_CACHE = {}

local function injectStudioLiteUI(scr, sourceMap)
    if not scr or not scr:IsA("LuaSourceContainer") then return end
    local realSource
    if type(sourceMap) == "table" then
        realSource = sourceMap[scr]
            or sourceMap[scr.ClassName .. ":" .. scr.Name]
            or sourceMap[scr.ClassName .. scr.Name]
    end
    if type(realSource) ~= "string" or realSource == "" then
        realSource = _G.MA_IMPORTER_SOURCES[scr]
    end
    if type(realSource) ~= "string" or realSource == "" then
        pcall(function() realSource = scr.Source end)
    end

    if type(realSource) == "string" and #realSource > 0 then
        realSource = rewriteSource(realSource, scr, "runtime")
    else
        realSource = "-- [IKYY Importer] Source tidak ditemukan."
    end

    _G.MA_IMPORTER_SOURCES[scr] = realSource
    local UI_TEXT = rewriteSource(realSource, scr, "ui")

    local existingTB = scr:FindFirstChild("SL_CodeTextBox")
    if existingTB then
        pcall(function() existingTB.Text = UI_TEXT end)
        if scr.ClassName == "ModuleScript" then
            local ro = scr:FindFirstChild("SL_1ReadOnly")
            if ro then pcall(function() ro.ContentText = UI_TEXT; ro.Text = UI_TEXT end) end
        end
        return
    end

    if not serverFuncs then return end
    local map = {
        Script = "InsertScriptScript",
        LocalScript = "InsertLocalScriptLocalScript",
        ModuleScript = "InsertModuleScriptModuleScript",
    }
    local assetName = map[scr.ClassName]
    if not assetName then return end

    if not SL_CACHE[assetName] then
        pcall(function()
            serverFuncs:InvokeServer("LoadAssetToPlayerGui", assetName)
            local guiF = LocalPlayer:WaitForChild("PlayerGui"):WaitForChild(assetName, 3)
            if guiF then
                SL_CACHE[assetName] = {}
                for _, c in ipairs(guiF:GetChildren()) do table.insert(SL_CACHE[assetName], c:Clone()) end
                serverFuncs:InvokeServer("ClearAssetFromPlayerGui", assetName)
            end
        end)
    end

    if not SL_CACHE[assetName] then return end
    pcall(function()
        for _, c in ipairs(SL_CACHE[assetName]) do c:Clone().Parent = scr end
        local tb = scr:FindFirstChild("SL_CodeTextBox")
        if tb then
            tb.Text = UI_TEXT
            if scr.ClassName == "ModuleScript" then
                local ro = scr:FindFirstChild("SL_1ReadOnly")
                if ro then ro.ContentText = UI_TEXT; ro.Text = UI_TEXT end
            end
        end
    end)
end

local function injectAllScripts(root, sourceMap)
    if not root then return 0 end
    local list = {}
    if root:IsA("LuaSourceContainer") then table.insert(list, root) end
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("LuaSourceContainer") then table.insert(list, d) end
    end
    local count = 0
    for _, s in ipairs(list) do
        pcall(injectStudioLiteUI, s, sourceMap)
        count += 1
        task.wait(0.02)
    end
    return count
end

local function ApplyStudioLiteProperties(obj)
    if not obj then return end
    pcall(function()
        if obj:IsA("BasePart") then
            local oa, oc = obj.Anchored, obj.CanCollide
            obj.Anchored = true
            if obj:GetAttribute("SL_Anchored") == nil then obj:SetAttribute("SL_Anchored", oa) end
            if obj:GetAttribute("SL_CanCollide") == nil then obj:SetAttribute("SL_CanCollide", oc) end
        end
    end)
    for _, child in ipairs(obj:GetChildren()) do ApplyStudioLiteProperties(child) end
end

local function LoadAssetsToSLServer(obj)
    if not obj then return end
    local function scan(node)
        pcall(function()
            if node:IsA("MeshPart") then
                triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureID)
            elseif node:IsA("Decal") or node:IsA("Texture") then
                triggerServerLoad(node.Texture)
            elseif node:IsA("SpecialMesh") then
                triggerServerLoad(node.MeshId); triggerServerLoad(node.TextureId)
            elseif node:IsA("Clothing") or node:IsA("ShirtGraphic") then
                local prop = (node.ClassName == "ShirtGraphic") and node.Graphic or node[node.ClassName .. "Template"]
                triggerServerLoad(prop)
            elseif node:IsA("UnionOperation") or node:IsA("PartOperation") then
                triggerServerLoad(node.AssetId)
            end
        end)
        for _, child in ipairs(node:GetChildren()) do scan(child) end
    end
    scan(obj)
end

-- ════════════════════════════════
--   DESTROY OLD GUI & BUILD GUI
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_Importer_Panel" }) do
    local old = CoreDest:FindFirstChild(name)
    if old then old:Destroy() end
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_Importer"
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
Panel.Size = UDim2.new(0, 390, 0, 345)
Panel.Position = UDim2.new(0.5, -195, 0.5, -172)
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

lbl(mainCard, "IKYY JSON PANEL", UDim2.new(1, -52, 0, 18), UDim2.new(0, 12, 0, 10), C.txt0, 12, "GothamBold", "Left")
lbl(mainCard, "EXPORT & CHUNKED REBUILD (" .. VERSION .. ")", UDim2.new(1, -52, 0, 11), UDim2.new(0, 12, 0, 27), C.txt2, 8, "Gotham", "Left")

local CloseBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 26), UDim2.new(1, -36, 0, 9), C.bg2, C.txt0, 11)
corner(CloseBtn, 6)
stroke(CloseBtn, C.border, 1)
addHover(CloseBtn, C.bg2, C.bg4)

-- ════════════════════════════════
--   FITUR BARU: JSON EXPORT & CHUNKED REBUILD
-- ════════════════════════════════
local jsonTab = Instance.new("Frame")
jsonTab.Size = UDim2.new(1, 0, 1, -48)
jsonTab.Position = UDim2.new(0, 0, 0, 48)
jsonTab.BackgroundTransparency = 1
jsonTab.ZIndex = 17
jsonTab.Parent = mainCard

-- Baris Target Root & ChunkSize
local rootBoxFrame = Instance.new("Frame")
rootBoxFrame.Size = UDim2.new(1, -124, 0, 26)
rootBoxFrame.Position = UDim2.new(0, 12, 0, 0)
rootBoxFrame.BackgroundColor3 = C.bg2
rootBoxFrame.BorderSizePixel = 0
rootBoxFrame.ZIndex = 17
rootBoxFrame.Parent = jsonTab
corner(rootBoxFrame, 7)
stroke(rootBoxFrame, C.border, 1)

local rootBox = Instance.new("TextBox")
rootBox.Size = UDim2.new(1, -12, 1, 0)
rootBox.Position = UDim2.new(0, 6, 0, 0)
rootBox.BackgroundTransparency = 1
rootBox.PlaceholderText = "Target Workspace (cth: MapFolder)"
rootBox.PlaceholderColor3 = C.txt3
rootBox.Text = ""
rootBox.TextColor3 = C.txt0
rootBox.Font = Enum.Font.Gotham
rootBox.TextSize = 9
rootBox.TextXAlignment = Enum.TextXAlignment.Left
rootBox.ClearTextOnFocus = false
rootBox.ZIndex = 18
rootBox.Parent = rootBoxFrame

local chunkBoxFrame = Instance.new("Frame")
chunkBoxFrame.Size = UDim2.new(0, 96, 0, 26)
chunkBoxFrame.Position = UDim2.new(1, -108, 0, 0)
chunkBoxFrame.BackgroundColor3 = C.bg2
chunkBoxFrame.BorderSizePixel = 0
chunkBoxFrame.ZIndex = 17
chunkBoxFrame.Parent = jsonTab
corner(chunkBoxFrame, 7)
stroke(chunkBoxFrame, C.border, 1)

local chunkBox = Instance.new("TextBox")
chunkBox.Size = UDim2.new(1, -10, 1, 0)
chunkBox.Position = UDim2.new(0, 5, 0, 0)
chunkBox.BackgroundTransparency = 1
chunkBox.Text = "200"
chunkBox.PlaceholderText = "Chunk"
chunkBox.PlaceholderColor3 = C.txt3
chunkBox.TextColor3 = C.txt0
chunkBox.Font = Enum.Font.Gotham
chunkBox.TextSize = 9
chunkBox.ClearTextOnFocus = false
chunkBox.ZIndex = 18
chunkBox.Parent = chunkBoxFrame

-- Tombol Aksi JSON
local exportBtn = mkBtn(jsonTab, "EXPORT JSON", UDim2.new(0, 114, 0, 26), UDim2.new(0, 12, 0, 32), C.btnWhite, C.txt0, 9)
corner(exportBtn, 7); stroke(exportBtn, C.border, 1); addHover(exportBtn, C.btnWhite, C.btnWhiteH)

local rebuildBtn = mkBtn(jsonTab, "REBUILD CHUNK", UDim2.new(0, 120, 0, 26), UDim2.new(0, 132, 0, 32), C.btnWhite, C.txt0, 9)
corner(rebuildBtn, 7); stroke(rebuildBtn, C.border, 1); addHover(rebuildBtn, C.btnWhite, C.btnWhiteH)

local copyBtn = mkBtn(jsonTab, "COPY", UDim2.new(0, 56, 0, 26), UDim2.new(0, 258, 0, 32), C.bg3, C.txt0, 9)
corner(copyBtn, 7); stroke(copyBtn, C.border, 1); addHover(copyBtn, C.bg3, C.bg4)

local cancelBtn = mkBtn(jsonTab, "BATAL", UDim2.new(0, 58, 0, 26), UDim2.new(1, -70, 0, 32), C.bg3, C.txt0, 9)
corner(cancelBtn, 7); stroke(cancelBtn, C.border, 1); addHover(cancelBtn, C.bg3, C.bg4)

-- Input / Output JSON Box
local jsonInputFrame = Instance.new("Frame")
jsonInputFrame.Size = UDim2.new(1, -24, 0, 136)
jsonInputFrame.Position = UDim2.new(0, 12, 0, 64)
jsonInputFrame.BackgroundColor3 = C.bg2
jsonInputFrame.BorderSizePixel = 0
jsonInputFrame.ZIndex = 17
jsonInputFrame.Parent = jsonTab
corner(jsonInputFrame, 7); stroke(jsonInputFrame, C.border, 1)

local jsonBox = Instance.new("TextBox")
jsonBox.Size = UDim2.new(1, -12, 1, -10)
jsonBox.Position = UDim2.new(0, 6, 0, 5)
jsonBox.BackgroundTransparency = 1
jsonBox.PlaceholderText = "Tempel JSON map di sini untuk REBUILD, atau tekan EXPORT JSON..."
jsonBox.PlaceholderColor3 = C.txt3
jsonBox.Text = ""
jsonBox.TextColor3 = C.txt0
jsonBox.Font = Enum.Font.Code
jsonBox.TextSize = 9
jsonBox.MultiLine = true
jsonBox.TextWrapped = false
jsonBox.ClearTextOnFocus = false
jsonBox.TextXAlignment = Enum.TextXAlignment.Left
jsonBox.TextYAlignment = Enum.TextYAlignment.Top
jsonBox.ZIndex = 18
jsonBox.Parent = jsonInputFrame

-- Progress Bar
local barBg = Instance.new("Frame")
barBg.Size = UDim2.new(1, -24, 0, 10)
barBg.Position = UDim2.new(0, 12, 0, 206)
barBg.BackgroundColor3 = C.bg3
barBg.BorderSizePixel = 0
barBg.ZIndex = 17
barBg.Parent = jsonTab
corner(barBg, 5)

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = C.ok
barFill.BorderSizePixel = 0
barFill.ZIndex = 18
barFill.Parent = barBg
corner(barFill, 5)

-- Status Card
local statusCard = Instance.new("Frame")
statusCard.Size = UDim2.new(1, -24, 0, 62)
statusCard.Position = UDim2.new(0, 12, 0, 222)
statusCard.BackgroundColor3 = C.bg2
statusCard.BorderSizePixel = 0
statusCard.ZIndex = 17
statusCard.Parent = jsonTab
corner(statusCard, 7); stroke(statusCard, C.border, 1)

local statusLbl = lbl(statusCard, "Siap. Kosongkan Target untuk export Workspace, atau isi nama folder/model.", UDim2.new(1, -14, 1, -8), UDim2.new(0, 7, 0, 4), C.txt1, 9, "Gotham", "Left")
statusLbl.TextWrapped = true
statusLbl.TextYAlignment = Enum.TextYAlignment.Top

local busy = false
local activeJob = nil

local function resolveTargetRoot()
    local raw = (rootBox.Text or ""):match("^%s*(.-)%s*$")
    if raw == "" then return workspace end
    local found = workspace:FindFirstChild(raw, true)
    return found or workspace
end

exportBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true
    local root = resolveTargetRoot()
    statusLbl.Text = "Exporting " .. root:GetFullName() .. "..."
    barFill.Size = UDim2.new(0.35, 0, 1, 0)

    task.spawn(function()
        local ok, resultOrErr, counter = MapJsonEngine.Export(root, { maxDepth = 40, maxNodes = 15000 })
        if not ok then
            statusLbl.Text = "Gagal export: " .. tostring(resultOrErr)
            barFill.Size = UDim2.new(0, 0, 1, 0)
            busy = false
            return
        end
        jsonBox.Text = resultOrErr
        local setClip = getFn("setclipboard") or getFn("toclipboard")
        if setClip then pcall(setClip, resultOrErr) end
        barFill.Size = UDim2.new(1, 0, 1, 0)
        statusLbl.Text = string.format(
            "Export %d node dari %s%s%s",
            counter.count,
            root.Name,
            counter.truncated and " [TERPOTONG]" or "",
            setClip and " (copied)" or ""
        )
        busy = false
    end)
end)

copyBtn.MouseButton1Click:Connect(function()
    local txt = jsonBox.Text or ""
    if txt == "" then
        statusLbl.Text = "Tidak ada JSON untuk disalin."
        return
    end
    local setClip = getFn("setclipboard") or getFn("toclipboard")
    if setClip and pcall(setClip, txt) then
        statusLbl.Text = "JSON disalin ke clipboard (" .. tostring(#txt) .. " chars)."
    else
        statusLbl.Text = "Executor tidak punya setclipboard; blok manual di kotak JSON."
    end
end)

rebuildBtn.MouseButton1Click:Connect(function()
    if busy then return end
    local rawJson = jsonBox.Text or ""
    if rawJson:match("^%s*$") then
        statusLbl.Text = "Tempel JSON terlebih dahulu."
        return
    end

    local chunkSize = tonumber(chunkBox.Text) or 200
    local outFolder = Instance.new("Folder")
    outFolder.Name = "IKYY_RebuiltJSON"
    outFolder.Parent = workspace

    busy = true
    barFill.Size = UDim2.new(0, 0, 1, 0)
    statusLbl.Text = "Decoding JSON..."

    local job, err = MapJsonEngine.BuildChunkedAsync(rawJson, {
        parent = outFolder,
        chunkSize = chunkSize,
        yieldDelay = 0.02,
        yieldMode = "task.wait",
        anchorAllParts = true,
        cleanupOnCancel = true,
        onProgress = function(built, skipped, totalEst, chunkIdx)
            local pct = math.clamp(built / math.max(1, totalEst), 0, 1)
            barFill.Size = UDim2.new(pct, 0, 1, 0)
            statusLbl.Text = string.format("[Chunk #%d] %d/%d built (skip: %d)", chunkIdx, built, totalEst, skipped)
        end,
    })

    if not job then
        outFolder:Destroy()
        statusLbl.Text = "Gagal rebuild: " .. tostring(err)
        busy = false
        return
    end

    activeJob = job
    task.spawn(function()
        local stats = job.Wait()
        activeJob = nil
        if stats.cancelled then
            pcall(function() outFolder:Destroy() end)
            barFill.Size = UDim2.new(0, 0, 1, 0)
            statusLbl.Text = "Rebuild dibatalkan & dibersihkan."
        else
            pcall(function() injectAllScripts(outFolder, {}) end)
            pcall(function() ApplyStudioLiteProperties(outFolder) end)
            pcall(function() LoadAssetsToSLServer(outFolder) end)
            totalLoaded += (stats.builtCount or 0)
            barFill.Size = UDim2.new(1, 0, 1, 0)
            statusLbl.Text = string.format(
                "Selesai: %d built, %d skip, %d chunks",
                stats.builtCount, stats.skippedCount, stats.chunkCount
            )
        end
        busy = false
    end)
end)

cancelBtn.MouseButton1Click:Connect(function()
    if activeJob then
        activeJob.Cancel()
        statusLbl.Text = "Membatalkan rebuild chunk..."
    end
end)

-- ════════════════════════════════
--   PANEL TOGGLE & DRAG
-- ════════════════════════════════
local panelOpen = false
local function togglePanel(f)
    if f ~= nil then panelOpen = f else panelOpen = not panelOpen end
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

-- ════════════════════════════════
--   STUDIO LITE HOOKS
-- ════════════════════════════════
task.spawn(function()
    local hookmeta = getFn("hookmetamethod")
    local getnm = getFn("getnamecallmethod")
    local checkc = getFn("checkcaller")
    if type(hookmeta) == "function" and type(getnm) == "function" and type(checkc) == "function" then
        local oldNamecall
        oldNamecall = hookmeta(game, "__namecall", function(self, ...)
            local method = getnm()
            local args = { ... }
            if not checkc() and method == "InvokeServer" and typeof(self) == "Instance" then
                if self.Name == "GetScriptSourceServerFunction" then
                    local target = tostring(args[1] or "")
                    for obj, src in pairs(_G.MA_IMPORTER_SOURCES) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target then
                            if type(src) == "string" and src ~= "" then return sanitizeSource(src) end
                        end
                    end
                elseif self.Name == "SaveScriptSourceServerFunction" then
                    local target = tostring(args[1] or "")
                    local rawNew = tostring(args[2] or "")
                    for obj, _ in pairs(_G.MA_IMPORTER_SOURCES) do
                        if typeof(obj) == "Instance" and (obj.ClassName .. obj.Name) == target then
                            _G.MA_IMPORTER_SOURCES[obj] = rewriteSource(rawNew, obj, "runtime")
                            break
                        end
                    end
                end
            end
            if type(oldNamecall) == "function" then return oldNamecall(self, ...) end
        end)
    end

    local hookfn = getFn("hookfunction")
    if type(hookfn) == "function" then
        local oldGetObjects
        oldGetObjects = hookfn(game.GetObjects, function(self, url, ...)
            local assetId = tostring(url or ""):match("%d+")
            if assetId then triggerServerLoad(assetId) end
            local objects = oldGetObjects(self, url, ...)
            if type(objects) == "table" then
                for _, obj in ipairs(objects) do
                    pcall(function() injectAllScripts(obj, {}) end)
                    pcall(function() ApplyStudioLiteProperties(obj) end)
                    pcall(function() LoadAssetsToSLServer(obj) end)
                end
                totalLoaded += #objects
            end
            return objects
        end)

        if InsertService then
            local oldLoadAsset
            oldLoadAsset = hookfn(InsertService.LoadAsset, function(self, assetId, ...)
                triggerServerLoad(tostring(assetId or ""))
                local obj = oldLoadAsset(self, assetId, ...)
                if obj then
                    pcall(function() injectAllScripts(obj, {}) end)
                    pcall(function() ApplyStudioLiteProperties(obj) end)
                    pcall(function() LoadAssetsToSLServer(obj) end)
                    totalLoaded += 1
                end
                return obj
            end)
        end
    end
end)

togglePanel(false)
print("[IKYY Studio] JSON Export & Chunked Rebuild Panel " .. VERSION .. " loaded!")
return MapJsonEngine
-- ====by ikyy
