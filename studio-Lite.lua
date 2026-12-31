-- ==== SCRIPT IMPOORT by ikyy v3.5 (FULL WORKSPACE CLIENT CLONE + Lossless Props + IMPORT/HAPUS)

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

local readfile     = getFn("readfile")
local isfolder     = getFn("isfolder")
local makefolder   = getFn("makefolder")
local listfiles    = getFn("listfiles")
local writefile    = getFn("writefile")
local delfile      = getFn("delfile")
local setclipboard = getFn("setclipboard") or getFn("toclipboard")

local Players            = game:GetService("Players")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local InsertService      = game:GetService("InsertService")
local CoreGui            = game:GetService("CoreGui")
local TweenService       = game:GetService("TweenService")
local HttpService        = game:GetService("HttpService")
local CollectionService  = game:GetService("CollectionService")
local RunService         = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
    Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    LocalPlayer = Players.LocalPlayer
end

local CoreDest = (pcall(function() return CoreGui.Name end) and CoreGui)
    or LocalPlayer:WaitForChild("PlayerGui")

local COPY_DIR = "IKYY_Copies"
local VERSION  = "v3.5-FULL-WS-PARITY"

local totalLoaded = 0

-- ════════════════════════════════
--   FULL WORKSPACE CLIENT COPY, LOSSLESS PROPS & BUILD ENGINE (v3.5)
-- ════════════════════════════════
local MapJsonEngine = {}

local SKIP_CLIENT_CLASSES = {
    Camera = true,
    Terrain = true,
    Script = true,
    LocalScript = true,
    ModuleScript = true,
}

local function vec3ToTable(v) return { x = v.X, y = v.Y, z = v.Z } end
local function vec2ToTable(v) return { x = v.X, y = v.Y } end

local function color3ToRGB(c)
    return {
        r = math.clamp(math.round(c.R * 255), 0, 255),
        g = math.clamp(math.round(c.G * 255), 0, 255),
        b = math.clamp(math.round(c.B * 255), 0, 255),
    }
end

local function color3ToHex(c)
    local rgb = color3ToRGB(c)
    return string.format("#%02X%02X%02X", rgb.r, rgb.g, rgb.b)
end

local function cframeToTable(cf)
    local pos = cf.Position
    local rx, ry, rz = cf:ToEulerAnglesXYZ()
    local comp = { cf:GetComponents() }
    return {
        pos = vec3ToTable(pos),
        rotDeg = { x = math.deg(rx), y = math.deg(ry), z = math.deg(rz) },
        components = comp,
    }
end

local function udimToTable(u) return { scale = u.Scale, offset = u.Offset } end
local function udim2ToTable(u)
    return { x = udimToTable(u.X), y = udimToTable(u.Y) }
end

local function numberRangeToTable(nr) return { min = nr.Min, max = nr.Max } end

local function colorSequenceToTable(cs)
    local kp = {}
    for _, k in ipairs(cs.Keypoints) do
        table.insert(kp, { time = k.Time, color = color3ToHex(k.Value), rgb = color3ToRGB(k.Value) })
    end
    return kp
end

local function numberSequenceToTable(ns)
    local kp = {}
    for _, k in ipairs(ns.Keypoints) do
        table.insert(kp, { time = k.Time, value = k.Value, envelope = k.Envelope })
    end
    return kp
end

local function getRelativePath(inst, root)
    if not inst or not root then return nil end
    if inst == root then return "" end
    local parts = {}
    local cur = inst
    while cur and cur ~= root do
        local parent = cur.Parent
        if not parent then return nil end
        local idx = 1
        for _, ch in ipairs(parent:GetChildren()) do
            if ch == cur then break end
            if ch.Name == cur.Name then idx += 1 end
        end
        table.insert(parts, 1, cur.Name .. "#" .. tostring(idx))
        cur = parent
    end
    if cur ~= root then return nil end
    return table.concat(parts, "/")
end

local function parseColor3(value)
    if typeof(value) == "Color3" then return value end
    if type(value) == "table" then
        if value.r ~= nil and value.g ~= nil and value.b ~= nil then
            local r, g, b = tonumber(value.r) or 0, tonumber(value.g) or 0, tonumber(value.b) or 0
            if r > 1 or g > 1 or b > 1 then
                return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
            end
            return Color3.new(math.clamp(r, 0, 1), math.clamp(g, 0, 1), math.clamp(b, 0, 1))
        end
    elseif type(value) == "string" then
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

local function parseVector2(value)
    if typeof(value) == "Vector2" then return value end
    if type(value) == "table" then
        local x, y = tonumber(value.x), tonumber(value.y)
        if x and y then return Vector2.new(x, y) end
    end
    return nil
end

local function parseUDim2(value)
    if typeof(value) == "UDim2" then return value end
    if type(value) == "table" and value.x and value.y then
        return UDim2.new(
            tonumber(value.x.scale) or 0, tonumber(value.x.offset) or 0,
            tonumber(value.y.scale) or 0, tonumber(value.y.offset) or 0
        )
    end
    return nil
end

local function parseNumberRange(value)
    if typeof(value) == "NumberRange" then return value end
    if type(value) == "table" then
        return NumberRange.new(tonumber(value.min) or 0, tonumber(value.max) or 0)
    end
    return nil
end

local function parseColorSequence(value)
    if typeof(value) == "ColorSequence" then return value end
    if type(value) == "table" and #value > 0 then
        local kps = {}
        for _, k in ipairs(value) do
            local col = parseColor3(k.rgb or k.color) or Color3.new(1, 1, 1)
            table.insert(kps, ColorSequenceKeypoint.new(tonumber(k.time) or 0, col))
        end
        return ColorSequence.new(kps)
    end
    return nil
end

local function parseNumberSequence(value)
    if typeof(value) == "NumberSequence" then return value end
    if type(value) == "table" and #value > 0 then
        local kps = {}
        for _, k in ipairs(value) do
            table.insert(kps, NumberSequenceKeypoint.new(
                tonumber(k.time) or 0,
                tonumber(k.value) or 0,
                tonumber(k.envelope) or 0
            ))
        end
        return NumberSequence.new(kps)
    end
    return nil
end

local function parseCFrame(value, origin)
    if typeof(value) == "CFrame" then return origin * value end
    if type(value) ~= "table" then return nil end
    local cf
    if type(value.components) == "table" and #value.components == 12 then
        local ok, res = pcall(function()
            return CFrame.new(unpack(value.components))
        end)
        if ok and typeof(res) == "CFrame" then cf = res end
    end
    if not cf then
        local pos = parseVector3(value.pos)
        if not pos then return nil end
        cf = CFrame.new(pos)
        local rot = value.rotDeg
        if type(rot) == "table" then
            cf = cf * CFrame.Angles(
                math.rad(tonumber(rot.x) or 0),
                math.rad(tonumber(rot.y) or 0),
                math.rad(tonumber(rot.z) or 0)
            )
        end
    end
    return origin * cf
end

local function isPlayerCharacter(inst)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Character and (inst == plr.Character or inst:IsDescendantOf(plr.Character)) then
            return true
        end
    end
    return false
end

local function safeGet(inst, prop)
    local ok, val = pcall(function() return inst[prop] end)
    return ok and val or nil
end

local function sanitizeFilePart(s)
    s = tostring(s or "Place"):gsub("[^%w%-%_ ]", "_"):gsub("%s+", "_")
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

local function collectAssets(inst, assetSet)
    local function scan(node)
        if node:IsA("MeshPart") then
            if node.MeshId ~= "" then assetSet[node.MeshId] = true end
            if node.TextureID ~= "" then assetSet[node.TextureID] = true end
        elseif node:IsA("Decal") or node:IsA("Texture") then
            if node.Texture ~= "" then assetSet[node.Texture] = true end
        elseif node:IsA("SpecialMesh") then
            if node.MeshId ~= "" then assetSet[node.MeshId] = true end
            if node.TextureId ~= "" then assetSet[node.TextureId] = true end
        elseif node:IsA("UnionOperation") or node:IsA("PartOperation") then
            local aid = safeGet(node, "AssetId")
            if type(aid) == "string" and aid ~= "" then assetSet[aid] = true end
        elseif node:IsA("Sound") then
            if node.SoundId ~= "" then assetSet[node.SoundId] = true end
        elseif node:IsA("ParticleEmitter") or node:IsA("Trail") or node:IsA("Beam") then
            local tex = safeGet(node, "Texture")
            if type(tex) == "string" and tex ~= "" then assetSet[tex] = true end
        elseif node:IsA("ImageLabel") or node:IsA("ImageButton") then
            if node.Image ~= "" then assetSet[node.Image] = true end
        end
        for _, ch in ipairs(node:GetChildren()) do scan(ch) end
    end
    scan(inst)
end

local function extractProps(inst, exportRoot)
    local props = {}
    if inst:IsA("BasePart") then
        props.cframe = cframeToTable(inst.CFrame)
        props.size = vec3ToTable(inst.Size)
        props.color = color3ToHex(inst.Color)
        props.colorRGB = color3ToRGB(inst.Color)
        props.material = inst.Material.Name
        local mv = safeGet(inst, "MaterialVariant")
        if type(mv) == "string" and mv ~= "" then props.materialVariant = mv end
        props.transparency = inst.Transparency
        props.reflectance = inst.Reflectance
        props.anchored = inst.Anchored
        props.canCollide = inst.CanCollide
        props.canTouch = safeGet(inst, "CanTouch")
        props.canQuery = safeGet(inst, "CanQuery")
        props.castShadow = inst.CastShadow
        props.massless = safeGet(inst, "Massless")
        props.collisionGroup = safeGet(inst, "CollisionGroup")
        local ltm = safeGet(inst, "LocalTransparencyModifier")
        if type(ltm) == "number" then props.localTransparencyModifier = ltm end
        if inst:IsA("MeshPart") then
            props.meshId = inst.MeshId
            props.textureId = inst.TextureID
            props.doubleSided = safeGet(inst, "DoubleSided")
            local cfid = safeGet(inst, "CollisionFidelity")
            if cfid then props.collisionFidelity = cfid.Name end
            local rfid = safeGet(inst, "RenderFidelity")
            if rfid then props.renderFidelity = rfid.Name end
        elseif inst:IsA("Part") or inst:IsA("SpawnLocation") then
            if inst:IsA("Part") then props.shape = inst.Shape.Name end
            local ts = safeGet(inst, "TopSurface")
            local bs = safeGet(inst, "BottomSurface")
            if ts then props.topSurface = ts.Name end
            if bs then props.bottomSurface = bs.Name end
        elseif inst:IsA("UnionOperation") or inst:IsA("PartOperation") then
            props.assetId = safeGet(inst, "AssetId")
            props.usePartColor = safeGet(inst, "UsePartColor")
        end
    elseif inst:IsA("Model") then
        local okP, pivot = pcall(function() return inst:GetPivot() end)
        if okP then props.pivot = cframeToTable(pivot) end
        local scale = safeGet(inst, "Scale")
        if type(scale) == "number" then props.scale = scale end
        if inst.PrimaryPart then
            props.primaryPartName = inst.PrimaryPart.Name
            props.primaryPartPath = getRelativePath(inst.PrimaryPart, exportRoot)
        end
        local lod = safeGet(inst, "LevelOfDetail")
        if lod then props.levelOfDetail = lod.Name end
    elseif inst:IsA("Light") then
        props.enabled = inst.Enabled
        props.color = color3ToHex(inst.Color)
        props.colorRGB = color3ToRGB(inst.Color)
        props.brightness = inst.Brightness
        props.shadows = safeGet(inst, "Shadows")
        if inst:IsA("PointLight") or inst:IsA("SpotLight") then props.range = inst.Range end
        if inst:IsA("SpotLight") then
            props.angle = inst.Angle
            props.face = inst.Face.Name
        elseif inst:IsA("SurfaceLight") then
            props.face = inst.Face.Name
            props.range = inst.Range
            props.angle = inst.Angle
        end
    elseif inst:IsA("Decal") or inst:IsA("Texture") then
        props.texture = inst.Texture
        props.color3 = color3ToHex(inst.Color3)
        props.colorRGB = color3ToRGB(inst.Color3)
        props.transparency = inst.Transparency
        props.face = inst.Face.Name
        props.zIndex = safeGet(inst, "ZIndex")
        if inst:IsA("Texture") then
            props.studsPerTileU = inst.StudsPerTileU
            props.studsPerTileV = inst.StudsPerTileV
            props.offsetStudsU = safeGet(inst, "OffsetStudsU")
            props.offsetStudsV = safeGet(inst, "OffsetStudsV")
        end
    elseif inst:IsA("SurfaceAppearance") then
        props.colorMap = safeGet(inst, "ColorMap")
        props.normalMap = safeGet(inst, "NormalMap")
        props.roughnessMap = safeGet(inst, "RoughnessMap")
        props.metalnessMap = safeGet(inst, "MetalnessMap")
        local c = safeGet(inst, "Color")
        if typeof(c) == "Color3" then
            props.color = color3ToHex(c)
            props.colorRGB = color3ToRGB(c)
        end
        local am = safeGet(inst, "AlphaMode")
        if am then props.alphaMode = am.Name end
    elseif inst:IsA("SpecialMesh") then
        props.meshType = inst.MeshType.Name
        props.meshId = inst.MeshId
        props.textureId = inst.TextureId
        props.scale = vec3ToTable(inst.Scale)
        props.offset = vec3ToTable(inst.Offset)
        props.vertexColor = vec3ToTable(inst.VertexColor)
    elseif inst:IsA("Attachment") then
        props.cframe = cframeToTable(inst.CFrame)
        props.visible = safeGet(inst, "Visible")
    elseif inst:IsA("WeldConstraint") then
        props.enabled = inst.Enabled
        props.part0Path = getRelativePath(inst.Part0, exportRoot)
        props.part1Path = getRelativePath(inst.Part1, exportRoot)
    elseif inst:IsA("JointInstance") then
        props.enabled = inst.Enabled
        props.c0 = cframeToTable(inst.C0)
        props.c1 = cframeToTable(inst.C1)
        props.part0Path = getRelativePath(inst.Part0, exportRoot)
        props.part1Path = getRelativePath(inst.Part1, exportRoot)
    elseif inst:IsA("Constraint") then
        props.enabled = inst.Enabled
        props.visible = safeGet(inst, "Visible")
        props.attachment0Path = getRelativePath(inst.Attachment0, exportRoot)
        props.attachment1Path = getRelativePath(inst.Attachment1, exportRoot)
    elseif inst:IsA("Sound") then
        props.soundId = inst.SoundId
        props.volume = inst.Volume
        props.playbackSpeed = inst.PlaybackSpeed
        props.looped = inst.Looped
        props.rollOffMaxDistance = inst.RollOffMaxDistance
        props.rollOffMinDistance = safeGet(inst, "RollOffMinDistance")
        local rmode = safeGet(inst, "RollOffMode")
        if rmode then props.rollOffMode = rmode.Name end
    elseif inst:IsA("ParticleEmitter") then
        props.enabled = inst.Enabled
        props.texture = inst.Texture
        props.color = colorSequenceToTable(inst.Color)
        props.size = numberSequenceToTable(inst.Size)
        props.transparency = numberSequenceToTable(inst.Transparency)
        props.lifetime = numberRangeToTable(inst.Lifetime)
        props.rate = inst.Rate
        props.speed = numberRangeToTable(inst.Speed)
        props.spreadAngle = vec2ToTable(inst.SpreadAngle)
        props.rotation = numberRangeToTable(inst.Rotation)
        props.rotSpeed = numberRangeToTable(inst.RotSpeed)
        props.drag = inst.Drag
        props.acceleration = vec3ToTable(inst.Acceleration)
        props.lightEmission = inst.LightEmission
        props.lightInfluence = inst.LightInfluence
        props.lockedToPart = inst.LockedToPart
    elseif inst:IsA("Beam") then
        props.enabled = inst.Enabled
        props.texture = inst.Texture
        props.color = colorSequenceToTable(inst.Color)
        props.transparency = numberSequenceToTable(inst.Transparency)
        props.width0 = inst.Width0
        props.width1 = inst.Width1
        props.curveSize0 = inst.CurveSize0
        props.curveSize1 = inst.CurveSize1
        props.segments = inst.Segments
        props.faceCamera = inst.FaceCamera
        props.lightEmission = inst.LightEmission
        props.lightInfluence = inst.LightInfluence
        props.textureMode = inst.TextureMode.Name
        props.textureSpeed = inst.TextureSpeed
        props.attachment0Path = getRelativePath(inst.Attachment0, exportRoot)
        props.attachment1Path = getRelativePath(inst.Attachment1, exportRoot)
    elseif inst:IsA("Trail") then
        props.enabled = inst.Enabled
        props.texture = inst.Texture
        props.color = colorSequenceToTable(inst.Color)
        props.transparency = numberSequenceToTable(inst.Transparency)
        props.lifetime = inst.Lifetime
        props.minLength = inst.MinLength
        props.maxLength = inst.MaxLength
        props.widthScale = numberSequenceToTable(inst.WidthScale)
        props.faceCamera = inst.FaceCamera
        props.lightEmission = inst.LightEmission
        props.lightInfluence = inst.LightInfluence
        props.attachment0Path = getRelativePath(inst.Attachment0, exportRoot)
        props.attachment1Path = getRelativePath(inst.Attachment1, exportRoot)
    elseif inst:IsA("Highlight") then
        props.enabled = inst.Enabled
        props.fillColor = color3ToHex(inst.FillColor)
        props.fillTransparency = inst.FillTransparency
        props.outlineColor = color3ToHex(inst.OutlineColor)
        props.outlineTransparency = inst.OutlineTransparency
        props.depthMode = inst.DepthMode.Name
    elseif inst:IsA("SurfaceGui") then
        props.enabled = inst.Enabled
        props.face = inst.Face.Name
        props.sizingMode = inst.SizingMode.Name
        props.canvasSize = vec2ToTable(inst.CanvasSize)
        props.pixelsPerStud = inst.PixelsPerStud
        props.alwaysOnTop = inst.AlwaysOnTop
        props.lightInfluence = inst.LightInfluence
        props.zIndexBehavior = inst.ZIndexBehavior.Name
    elseif inst:IsA("BillboardGui") then
        props.enabled = inst.Enabled
        props.size = udim2ToTable(inst.Size)
        props.studsOffset = vec3ToTable(inst.StudsOffset)
        props.studsOffsetWorldSpace = vec3ToTable(inst.StudsOffsetWorldSpace)
        props.extentsOffset = vec3ToTable(inst.ExtentsOffset)
        props.alwaysOnTop = inst.AlwaysOnTop
        props.maxDistance = inst.MaxDistance
        props.lightInfluence = inst.LightInfluence
    elseif inst:IsA("GuiObject") then
        props.visible = inst.Visible
        props.position = udim2ToTable(inst.Position)
        props.size = udim2ToTable(inst.Size)
        props.anchorPoint = vec2ToTable(inst.AnchorPoint)
        props.rotation = inst.Rotation
        props.zIndex = inst.ZIndex
        props.layoutOrder = inst.LayoutOrder
        props.backgroundColor3 = color3ToHex(inst.BackgroundColor3)
        props.backgroundTransparency = inst.BackgroundTransparency
        props.borderSizePixel = inst.BorderSizePixel
        props.borderColor3 = color3ToHex(inst.BorderColor3)
        if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
            props.text = inst.Text
            props.textColor3 = color3ToHex(inst.TextColor3)
            props.textSize = inst.TextSize
            props.textScaled = inst.TextScaled
            props.textWrapped = inst.TextWrapped
            props.textTransparency = inst.TextTransparency
            props.font = inst.Font.Name
            props.richText = inst.RichText
            props.textXAlignment = inst.TextXAlignment.Name
            props.textYAlignment = inst.TextYAlignment.Name
        end
        if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
            props.image = inst.Image
            props.imageColor3 = color3ToHex(inst.ImageColor3)
            props.imageTransparency = inst.ImageTransparency
            props.scaleType = inst.ScaleType.Name
            props.tileSize = udim2ToTable(inst.TileSize)
        end
    elseif inst:IsA("UICorner") then
        props.cornerRadius = udimToTable(inst.CornerRadius)
    elseif inst:IsA("UIStroke") then
        props.color = color3ToHex(inst.Color)
        props.thickness = inst.Thickness
        props.transparency = inst.Transparency
        props.applyStrokeMode = inst.ApplyStrokeMode.Name
        props.lineJoinMode = inst.LineJoinMode.Name
    elseif inst:IsA("UIPadding") then
        props.paddingTop = udimToTable(inst.PaddingTop)
        props.paddingBottom = udimToTable(inst.PaddingBottom)
        props.paddingLeft = udimToTable(inst.PaddingLeft)
        props.paddingRight = udimToTable(inst.PaddingRight)
    elseif inst:IsA("ValueBase") then
        local val = safeGet(inst, "Value")
        if val ~= nil then
            local t = typeof(val)
            if t == "Vector3" then props.value = vec3ToTable(val)
            elseif t == "Color3" then props.value = color3ToHex(val)
            else props.value = val end
        end
    end
    return props
end

function MapJsonEngine.Export(root, opts)
    opts = opts or {}
    local maxDepth = opts.maxDepth or 50
    local maxNodes = opts.maxNodes or 25000
    local includeCharacters = opts.includeCharacters == true
    local modeTag = opts.mode or "workspace_snapshot"
    local counter = { count = 0, skipped = 0, truncated = false }
    local assetSet = {}

    local function serializeNode(inst, depth, relPath)
        if SKIP_CLIENT_CLASSES[inst.ClassName] then
            counter.skipped += 1
            return nil
        end
        if not includeCharacters and isPlayerCharacter(inst) then
            counter.skipped += 1
            return nil
        end
        if counter.count >= maxNodes then
            counter.truncated = true
            return nil
        end
        counter.count += 1
        collectAssets(inst, assetSet)

        local node = {
            name = inst.Name,
            className = inst.ClassName,
            path = relPath,
            props = extractProps(inst, root),
        }

        local okTags, tags = pcall(function() return inst:GetTags() end)
        if okTags and type(tags) == "table" and #tags > 0 then node.tags = tags end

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
            local nameCounts = {}
            for _, child in ipairs(inst:GetChildren()) do
                nameCounts[child.Name] = (nameCounts[child.Name] or 0) + 1
                local seg = child.Name .. "#" .. tostring(nameCounts[child.Name])
                local childPath = (relPath == "") and seg or (relPath .. "/" .. seg)
                local ser = serializeNode(child, depth + 1, childPath)
                if ser then table.insert(children, ser) end
                if counter.truncated then break end
            end
            if #children > 0 then node.children = children end
        end
        return node
    end

    local assets = {}
    for uri in pairs(assetSet) do table.insert(assets, uri) end
    table.sort(assets)

    local placeName = getPlaceTitle()
    local payload = {
        meta = {
            version = "v3.5",
            mode = modeTag,
            exportedAtUtc = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            placeId = game.PlaceId,
            placeName = placeName,
            rootName = root.Name,
            rootClass = root.ClassName,
            nodeCount = 0,
            skippedCount = 0,
            truncated = false,
            assets = assets,
        },
        tree = serializeNode(root, 0, ""),
    }
    payload.meta.nodeCount = counter.count
    payload.meta.skippedCount = counter.skipped
    payload.meta.truncated = counter.truncated

    local ok, jsonStr = pcall(function() return HttpService:JSONEncode(payload) end)
    if not ok then return false, tostring(jsonStr), payload end
    return true, jsonStr, payload
end

local memoryCopies = {}

local function ensureCopyDir()
    if type(makefolder) == "function" then
        local okE = false
        if type(isfolder) == "function" then
            pcall(function() okE = isfolder(COPY_DIR) end)
        end
        if not okE then pcall(makefolder, COPY_DIR) end
    end
end

function MapJsonEngine.SaveAutoCopy(jsonStr, payload, prefix)
    ensureCopyDir()
    local meta = (type(payload) == "table" and type(payload.meta) == "table") and payload.meta or {}
    local placeName = meta.placeName or getPlaceTitle()
    local tag = prefix and (sanitizeFilePart(prefix) .. "_") or ""
    local fileName = string.format("%s%s_%d_%s.json", tag, sanitizeFilePart(placeName), game.PlaceId, tostring(os.time()))
    local filePath = COPY_DIR .. "/" .. fileName

    if type(writefile) == "function" then
        local ok = pcall(writefile, filePath, jsonStr)
        if ok then
            return true, filePath, {
                fileName = fileName,
                path = filePath,
                placeName = placeName,
                placeId = game.PlaceId,
                nodeCount = meta.nodeCount or 0,
                fromMemory = false,
            }
        end
    end

    local memEntry = {
        fileName = fileName,
        path = "MEMORY://" .. fileName,
        placeName = placeName,
        placeId = game.PlaceId,
        nodeCount = meta.nodeCount or 0,
        jsonStr = jsonStr,
        fromMemory = true,
    }
    table.insert(memoryCopies, 1, memEntry)
    if setclipboard then pcall(setclipboard, jsonStr) end
    return true, memEntry.path, memEntry
end

function MapJsonEngine.ListCopyFiles()
    local out = {}
    local seen = {}

    if type(listfiles) == "function" then
        local ok, files = pcall(listfiles, COPY_DIR)
        if ok and type(files) == "table" then
            for _, p in ipairs(files) do
                local ps = tostring(p)
                if ps:lower():match("%.json$") and not seen[ps] then
                    seen[ps] = true
                    local fname = ps:match("([^/\\]+)$") or ps
                    local placeName = fname:match("^(.-)_%d+_") or fname
                    local nodeCount = "?"
                    if type(readfile) == "function" then
                        pcall(function()
                            local raw = readfile(ps)
                            local dec = HttpService:JSONDecode(raw)
                            if dec and dec.meta then
                                if type(dec.meta.placeName) == "string" and #dec.meta.placeName > 0 then
                                    placeName = dec.meta.placeName
                                end
                                if dec.meta.nodeCount ~= nil then nodeCount = tostring(dec.meta.nodeCount) end
                            end
                        end)
                    end
                    table.insert(out, {
                        path = ps,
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
        table.insert(out, m)
    end
    return out
end

function MapJsonEngine.DeleteCopyEntry(entry)
    if not entry then return false, "Entry kosong." end
    if entry.fromMemory then
        for i, m in ipairs(memoryCopies) do
            if m == entry or m.path == entry.path then
                table.remove(memoryCopies, i)
                return true, "Hapus memori: " .. entry.fileName
            end
        end
        return false, "Entry memori tidak ditemukan."
    end
    if type(delfile) ~= "function" then
        return false, "Executor tidak mendukung delfile."
    end
    local ok, err = pcall(delfile, entry.path)
    if not ok then return false, tostring(err) end
    return true, "Terhapus: " .. entry.fileName
end

function MapJsonEngine.CloneWorkspaceToFileAsync(sourceRoot, opts)
    opts = opts or {}
    local chunkSize = math.max(1, opts.chunkSize or 120)
    local yieldDelay = math.max(0, opts.yieldDelay or 0.02)
    local includeCharacters = opts.includeCharacters == true
    local includeDefaultBase = (opts.includeDefaultBase ~= false)

    local staging = Instance.new("Folder")
    staging.Name = "IKYY_CloneStaging"

    local candidates = {}
    for _, ch in ipairs(sourceRoot:GetChildren()) do
        local isImportedFolder = ch.Name:match("^IKYY_Imported_") ~= nil
        local isDefaultBase = (ch.Name == "Baseplate" or ch.Name == "Pelat dasar")
        if not SKIP_CLIENT_CLASSES[ch.ClassName]
            and not isImportedFolder
            and (includeDefaultBase or not isDefaultBase)
            and (includeCharacters or not isPlayerCharacter(ch)) then
            table.insert(candidates, ch)
        end
    end

    local done = false
    local stats = { clonedCount = 0, skippedCount = 0, chunkCount = 0, savedPath = nil, entry = nil, error = nil }
    local doneEvent = Instance.new("BindableEvent")

    task.spawn(function()
        local i = 1
        while i <= #candidates do
            stats.chunkCount += 1
            local last = math.min(i + chunkSize - 1, #candidates)

            for k = i, last do
                local src = candidates[k]
                local ok, clone = pcall(function() return src:Clone() end)
                if ok and clone then
                    for _, d in ipairs(clone:GetDescendants()) do
                        if d:IsA("BasePart") then
                            d.Anchored = true
                        elseif d:IsA("Script") or d:IsA("LocalScript") then
                            pcall(function() d.Disabled = true end)
                        end
                    end
                    if clone:IsA("BasePart") then clone.Anchored = true end
                    clone.Parent = staging
                    stats.clonedCount += 1
                else
                    stats.skippedCount += 1
                end
            end

            i = last + 1
            if i <= #candidates then task.wait(yieldDelay) end
        end

        local okExp, jsonStr, payload = MapJsonEngine.Export(staging, {
            maxDepth = 50,
            maxNodes = opts.maxNodes or 25000,
            includeCharacters = includeCharacters,
            mode = "full_workspace_client_v3_5",
        })
        pcall(function() staging:Destroy() end)

        if not okExp then
            stats.error = tostring(jsonStr)
            done = true
            doneEvent:Fire(stats)
            return
        end

        if type(payload) == "table" and type(payload.meta) == "table" then
            payload.meta.clonedCount = stats.clonedCount
            payload.meta.cloneSkippedCount = stats.skippedCount
            payload.meta.cloneChunkCount = stats.chunkCount
            local okRe, reJson = pcall(function() return HttpService:JSONEncode(payload) end)
            if okRe and type(reJson) == "string" then jsonStr = reJson end
        end

        local _, savedPath, entry = MapJsonEngine.SaveAutoCopy(jsonStr, payload, "WS_V3_5")
        stats.savedPath = savedPath
        stats.entry = entry
        stats.jsonStr = jsonStr
        done = true
        doneEvent:Fire(stats)
    end)

    return {
        Wait = function() if not done then doneEvent.Event:Wait() end; return stats end,
    }
end

function MapJsonEngine.BuildChunkedAsync(jsonString, opts)
    opts = opts or {}
    local okDec, payload = pcall(function() return HttpService:JSONDecode(jsonString) end)
    if not okDec or type(payload) ~= "table" or type(payload.tree) ~= "table" then
        return nil, "JSON tidak valid: field 'tree' wajib ada."
    end

    local parent = opts.parent or workspace
    local origin = opts.originCFrame or CFrame.identity
    local maxDepth = opts.maxDepth or 50
    local maxNodes = opts.maxNodes or 25000
    local chunkSize = math.max(1, opts.chunkSize or 200)
    local yieldDelay = math.max(0, opts.yieldDelay or 0.02)
    local yieldMode = opts.yieldMode or "task.wait"
    local anchorAll = (opts.anchorAllParts ~= false)
    local skipRootContainer = (opts.skipRootContainer == true)

    local builtCount, skippedCount, chunkCount, fallbackCount, missingLinkCount = 0, 0, 0, 0, 0
    local createdRoots = {}
    local pathToInst = {}
    local deferredLinks = {}
    local deferredPivots = {}
    local allPostSync = {}
    local stats = {
        roots = createdRoots,
        builtCount = 0,
        skippedCount = 0,
        chunkCount = 0,
        fallbackCount = 0,
        missingLinkCount = 0,
    }
    local done = false
    local doneEvent = Instance.new("BindableEvent")

    local function yieldStep()
        if yieldMode == "heartbeat" then
            RunService.Heartbeat:Wait()
            if yieldDelay > 0 then task.wait(yieldDelay) end
        else
            task.wait(yieldDelay)
        end
    end

    local function createInstanceForNode(node)
        local className = (type(node.className) == "string") and node.className or "Folder"
        local props = type(node.props) == "table" and node.props or {}

        if className == "MeshPart" and type(props.meshId) == "string" and props.meshId ~= "" then
            local cfid = Enum.CollisionFidelity.Default
            local rfid = Enum.RenderFidelity.Automatic
            if type(props.collisionFidelity) == "string" then
                pcall(function() cfid = Enum.CollisionFidelity[props.collisionFidelity] end)
            end
            if type(props.renderFidelity) == "string" then
                pcall(function() rfid = Enum.RenderFidelity[props.renderFidelity] end)
            end
            local okMesh, meshInst = pcall(function()
                return InsertService:CreateMeshPartAsync(props.meshId, cfid, rfid)
            end)
            if okMesh and meshInst then
                if type(props.textureId) == "string" and props.textureId ~= "" then
                    pcall(function() meshInst.TextureID = props.textureId end)
                end
                return meshInst
            end
        end

        local ok, inst = pcall(Instance.new, className)
        if ok and inst then return inst end

        if className == "MeshPart" or className == "UnionOperation" or className == "PartOperation" or className == "WedgePart" or className == "CornerWedgePart" then
            local part = Instance.new("Part")
            part:SetAttribute("OriginalClassName", className)
            fallbackCount += 1
            if className == "MeshPart" and type(props.meshId) == "string" and props.meshId ~= "" then
                local sm = Instance.new("SpecialMesh")
                sm.MeshType = Enum.MeshType.FileMesh
                sm.MeshId = props.meshId
                if type(props.textureId) == "string" then sm.TextureId = props.textureId end
                sm.Parent = part
            end
            return part
        end
        return nil
    end

    local function syncBasePartProps(inst, props, cf, sz)
        if sz then pcall(function() inst.Size = sz end) end
        local col = parseColor3(props.colorRGB or props.color)
        if col then pcall(function() inst.Color = col end) end
        if type(props.material) == "string" then
            pcall(function() inst.Material = Enum.Material[props.material] end)
        end
        if type(props.materialVariant) == "string" and props.materialVariant ~= "" then
            pcall(function() inst.MaterialVariant = props.materialVariant end)
        end
        if type(props.transparency) == "number" then
            inst.Transparency = math.clamp(props.transparency, 0, 1)
        end
        if type(props.reflectance) == "number" then
            inst.Reflectance = props.reflectance
        end
        if type(props.castShadow) == "boolean" then
            inst.CastShadow = props.castShadow
        end
        if type(props.localTransparencyModifier) == "number" then
            pcall(function() inst.LocalTransparencyModifier = props.localTransparencyModifier end)
        end
        if inst:IsA("Part") or inst:IsA("SpawnLocation") then
            if type(props.topSurface) == "string" then
                pcall(function() inst.TopSurface = Enum.SurfaceType[props.topSurface] end)
            end
            if type(props.bottomSurface) == "string" then
                pcall(function() inst.BottomSurface = Enum.SurfaceType[props.bottomSurface] end)
            end
        end
        if inst:IsA("MeshPart") then
            if type(props.doubleSided) == "boolean" then pcall(function() inst.DoubleSided = props.doubleSided end) end
            if type(props.textureId) == "string" and props.textureId ~= "" then pcall(function() inst.TextureID = props.textureId end) end
        end
        if cf then inst.CFrame = cf end
    end

    local function applyProps(inst, props, postSyncList)
        if type(props) ~= "table" then return end
        if inst:IsA("BasePart") then
            local sz = parseVector3(props.size)
            if type(props.canCollide) == "boolean" then inst.CanCollide = props.canCollide end
            if type(props.canTouch) == "boolean" then pcall(function() inst.CanTouch = props.canTouch end) end
            if type(props.canQuery) == "boolean" then pcall(function() inst.CanQuery = props.canQuery end) end
            if type(props.massless) == "boolean" then pcall(function() inst.Massless = props.massless end) end
            if type(props.collisionGroup) == "string" and props.collisionGroup ~= "" then pcall(function() inst.CollisionGroup = props.collisionGroup end) end
            if (inst:IsA("UnionOperation") or inst:IsA("PartOperation")) and type(props.usePartColor) == "boolean" then
                pcall(function() inst.UsePartColor = props.usePartColor end)
            end
            inst.Anchored = anchorAll and true or (props.anchored == true)
            if inst:IsA("Part") and type(props.shape) == "string" then pcall(function() inst.Shape = Enum.PartType[props.shape] end) end
            local cf = parseCFrame(props.cframe, origin)
            syncBasePartProps(inst, props, cf, sz)
            if postSyncList then
                local rec = { inst = inst, cframe = cf, size = sz, props = props }
                table.insert(postSyncList, rec)
                table.insert(allPostSync, rec)
            end
        elseif inst:IsA("Model") then
            if type(props.pivot) == "table" then
                table.insert(deferredPivots, { inst = inst, props = props })
            end
            if type(props.levelOfDetail) == "string" then pcall(function() inst.LevelOfDetail = Enum.ModelLevelOfDetail[props.levelOfDetail] end) end
            if type(props.primaryPartPath) == "string" or type(props.primaryPartName) == "string" then
                table.insert(deferredLinks, { inst = inst, kind = "Model", props = props })
            end
        elseif inst:IsA("Light") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            local col = parseColor3(props.colorRGB or props.color); if col then inst.Color = col end
            if type(props.brightness) == "number" then inst.Brightness = props.brightness end
            if type(props.shadows) == "boolean" then pcall(function() inst.Shadows = props.shadows end) end
            if (inst:IsA("PointLight") or inst:IsA("SpotLight") or inst:IsA("SurfaceLight")) and type(props.range) == "number" then inst.Range = props.range end
            if (inst:IsA("SpotLight") or inst:IsA("SurfaceLight")) and type(props.angle) == "number" then inst.Angle = props.angle end
            if (inst:IsA("SpotLight") or inst:IsA("SurfaceLight")) and type(props.face) == "string" then pcall(function() inst.Face = Enum.NormalId[props.face] end) end
        elseif inst:IsA("Decal") or inst:IsA("Texture") then
            if type(props.texture) == "string" then inst.Texture = props.texture end
            local col = parseColor3(props.colorRGB or props.color3); if col then inst.Color3 = col end
            if type(props.transparency) == "number" then inst.Transparency = props.transparency end
            if type(props.face) == "string" then pcall(function() inst.Face = Enum.NormalId[props.face] end) end
            if type(props.zIndex) == "number" then pcall(function() inst.ZIndex = props.zIndex end) end
            if inst:IsA("Texture") then
                if type(props.studsPerTileU) == "number" then inst.StudsPerTileU = props.studsPerTileU end
                if type(props.studsPerTileV) == "number" then inst.StudsPerTileV = props.studsPerTileV end
                if type(props.offsetStudsU) == "number" then pcall(function() inst.OffsetStudsU = props.offsetStudsU end) end
                if type(props.offsetStudsV) == "number" then pcall(function() inst.OffsetStudsV = props.offsetStudsV end) end
            end
        elseif inst:IsA("SurfaceAppearance") then
            if type(props.colorMap) == "string" then pcall(function() inst.ColorMap = props.colorMap end) end
            if type(props.normalMap) == "string" then pcall(function() inst.NormalMap = props.normalMap end) end
            if type(props.roughnessMap) == "string" then pcall(function() inst.RoughnessMap = props.roughnessMap end) end
            if type(props.metalnessMap) == "string" then pcall(function() inst.MetalnessMap = props.metalnessMap end) end
            local col = parseColor3(props.colorRGB or props.color)
            if col then pcall(function() inst.Color = col end) end
            if type(props.alphaMode) == "string" then pcall(function() inst.AlphaMode = Enum.AlphaMode[props.alphaMode] end) end
        elseif inst:IsA("SpecialMesh") then
            if type(props.meshType) == "string" then pcall(function() inst.MeshType = Enum.MeshType[props.meshType] end) end
            if type(props.meshId) == "string" then inst.MeshId = props.meshId end
            if type(props.textureId) == "string" then inst.TextureId = props.textureId end
            local sc = parseVector3(props.scale); if sc then inst.Scale = sc end
            local off = parseVector3(props.offset); if off then inst.Offset = off end
            local vc = parseVector3(props.vertexColor); if vc then inst.VertexColor = vc end
        elseif inst:IsA("Attachment") then
            local cf = parseCFrame(props.cframe, CFrame.identity); if cf then inst.CFrame = cf end
            if type(props.visible) == "boolean" then pcall(function() inst.Visible = props.visible end) end
        elseif inst:IsA("WeldConstraint") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            table.insert(deferredLinks, { inst = inst, kind = "WeldConstraint", props = props })
        elseif inst:IsA("JointInstance") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            local c0 = parseCFrame(props.c0, CFrame.identity); if c0 then inst.C0 = c0 end
            local c1 = parseCFrame(props.c1, CFrame.identity); if c1 then inst.C1 = c1 end
            table.insert(deferredLinks, { inst = inst, kind = "JointInstance", props = props })
        elseif inst:IsA("Constraint") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            if type(props.visible) == "boolean" then pcall(function() inst.Visible = props.visible end) end
            table.insert(deferredLinks, { inst = inst, kind = "AttachmentPair", props = props })
        elseif inst:IsA("Sound") then
            if type(props.soundId) == "string" then inst.SoundId = props.soundId end
            if type(props.volume) == "number" then inst.Volume = props.volume end
            if type(props.playbackSpeed) == "number" then inst.PlaybackSpeed = props.playbackSpeed end
            if type(props.looped) == "boolean" then inst.Looped = props.looped end
            if type(props.rollOffMaxDistance) == "number" then inst.RollOffMaxDistance = props.rollOffMaxDistance end
            if type(props.rollOffMinDistance) == "number" then pcall(function() inst.RollOffMinDistance = props.rollOffMinDistance end) end
            if type(props.rollOffMode) == "string" then pcall(function() inst.RollOffMode = Enum.RollOffMode[props.rollOffMode] end) end
        elseif inst:IsA("ParticleEmitter") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            if type(props.texture) == "string" then inst.Texture = props.texture end
            local cs = parseColorSequence(props.color); if cs then inst.Color = cs end
            local nsSize = parseNumberSequence(props.size); if nsSize then inst.Size = nsSize end
            local nsTr = parseNumberSequence(props.transparency); if nsTr then inst.Transparency = nsTr end
            local nrLife = parseNumberRange(props.lifetime); if nrLife then inst.Lifetime = nrLife end
            if type(props.rate) == "number" then inst.Rate = props.rate end
            local nrSpd = parseNumberRange(props.speed); if nrSpd then inst.Speed = nrSpd end
            local spr = parseVector2(props.spreadAngle); if spr then inst.SpreadAngle = spr end
            local nrRot = parseNumberRange(props.rotation); if nrRot then inst.Rotation = nrRot end
            local nrRotSpd = parseNumberRange(props.rotSpeed); if nrRotSpd then inst.RotSpeed = nrRotSpd end
            if type(props.drag) == "number" then inst.Drag = props.drag end
            local acc = parseVector3(props.acceleration); if acc then inst.Acceleration = acc end
            if type(props.lightEmission) == "number" then inst.LightEmission = props.lightEmission end
            if type(props.lightInfluence) == "number" then inst.LightInfluence = props.lightInfluence end
            if type(props.lockedToPart) == "boolean" then inst.LockedToPart = props.lockedToPart end
        elseif inst:IsA("Beam") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            if type(props.texture) == "string" then inst.Texture = props.texture end
            local cs = parseColorSequence(props.color); if cs then inst.Color = cs end
            local nsTr = parseNumberSequence(props.transparency); if nsTr then inst.Transparency = nsTr end
            if type(props.width0) == "number" then inst.Width0 = props.width0 end
            if type(props.width1) == "number" then inst.Width1 = props.width1 end
            if type(props.curveSize0) == "number" then inst.CurveSize0 = props.curveSize0 end
            if type(props.curveSize1) == "number" then inst.CurveSize1 = props.curveSize1 end
            if type(props.segments) == "number" then inst.Segments = props.segments end
            if type(props.faceCamera) == "boolean" then inst.FaceCamera = props.faceCamera end
            if type(props.lightEmission) == "number" then inst.LightEmission = props.lightEmission end
            if type(props.lightInfluence) == "number" then inst.LightInfluence = props.lightInfluence end
            if type(props.textureMode) == "string" then pcall(function() inst.TextureMode = Enum.TextureMode[props.textureMode] end) end
            if type(props.textureSpeed) == "number" then inst.TextureSpeed = props.textureSpeed end
            table.insert(deferredLinks, { inst = inst, kind = "AttachmentPair", props = props })
        elseif inst:IsA("Trail") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            if type(props.texture) == "string" then inst.Texture = props.texture end
            local cs = parseColorSequence(props.color); if cs then inst.Color = cs end
            local nsTr = parseNumberSequence(props.transparency); if nsTr then inst.Transparency = nsTr end
            if type(props.lifetime) == "number" then inst.Lifetime = props.lifetime end
            if type(props.minLength) == "number" then inst.MinLength = props.minLength end
            if type(props.maxLength) == "number" then inst.MaxLength = props.maxLength end
            local nsW = parseNumberSequence(props.widthScale); if nsW then inst.WidthScale = nsW end
            if type(props.faceCamera) == "boolean" then inst.FaceCamera = props.faceCamera end
            if type(props.lightEmission) == "number" then inst.LightEmission = props.lightEmission end
            if type(props.lightInfluence) == "number" then inst.LightInfluence = props.lightInfluence end
            table.insert(deferredLinks, { inst = inst, kind = "AttachmentPair", props = props })
        elseif inst:IsA("Highlight") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            local fc = parseColor3(props.fillColor); if fc then inst.FillColor = fc end
            if type(props.fillTransparency) == "number" then inst.FillTransparency = props.fillTransparency end
            local oc = parseColor3(props.outlineColor); if oc then inst.OutlineColor = oc end
            if type(props.outlineTransparency) == "number" then inst.OutlineTransparency = props.outlineTransparency end
            if type(props.depthMode) == "string" then pcall(function() inst.DepthMode = Enum.HighlightDepthMode[props.depthMode] end) end
        elseif inst:IsA("SurfaceGui") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            if type(props.face) == "string" then pcall(function() inst.Face = Enum.NormalId[props.face] end) end
            if type(props.sizingMode) == "string" then pcall(function() inst.SizingMode = Enum.SurfaceGuiSizingMode[props.sizingMode] end) end
            local cs = parseVector2(props.canvasSize); if cs then inst.CanvasSize = cs end
            if type(props.pixelsPerStud) == "number" then inst.PixelsPerStud = props.pixelsPerStud end
            if type(props.alwaysOnTop) == "boolean" then inst.AlwaysOnTop = props.alwaysOnTop end
            if type(props.lightInfluence) == "number" then inst.LightInfluence = props.lightInfluence end
            if type(props.zIndexBehavior) == "string" then pcall(function() inst.ZIndexBehavior = Enum.ZIndexBehavior[props.zIndexBehavior] end) end
        elseif inst:IsA("BillboardGui") then
            if type(props.enabled) == "boolean" then inst.Enabled = props.enabled end
            local sz = parseUDim2(props.size); if sz then inst.Size = sz end
            local so = parseVector3(props.studsOffset); if so then inst.StudsOffset = so end
            local sow = parseVector3(props.studsOffsetWorldSpace); if sow then inst.StudsOffsetWorldSpace = sow end
            local eo = parseVector3(props.extentsOffset); if eo then inst.ExtentsOffset = eo end
            if type(props.alwaysOnTop) == "boolean" then inst.AlwaysOnTop = props.alwaysOnTop end
            if type(props.maxDistance) == "number" then inst.MaxDistance = props.maxDistance end
            if type(props.lightInfluence) == "number" then inst.LightInfluence = props.lightInfluence end
        elseif inst:IsA("GuiObject") then
            if type(props.visible) == "boolean" then inst.Visible = props.visible end
            local pos = parseUDim2(props.position); if pos then inst.Position = pos end
            local sz = parseUDim2(props.size); if sz then inst.Size = sz end
            local ap = parseVector2(props.anchorPoint); if ap then inst.AnchorPoint = ap end
            if type(props.rotation) == "number" then inst.Rotation = props.rotation end
            if type(props.zIndex) == "number" then inst.ZIndex = props.zIndex end
            if type(props.layoutOrder) == "number" then inst.LayoutOrder = props.layoutOrder end
            local bgc = parseColor3(props.backgroundColor3); if bgc then inst.BackgroundColor3 = bgc end
            if type(props.backgroundTransparency) == "number" then inst.BackgroundTransparency = props.backgroundTransparency end
            if type(props.borderSizePixel) == "number" then inst.BorderSizePixel = props.borderSizePixel end
            local bcc = parseColor3(props.borderColor3); if bcc then inst.BorderColor3 = bcc end
            if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
                if type(props.text) == "string" then inst.Text = props.text end
                local tc = parseColor3(props.textColor3); if tc then inst.TextColor3 = tc end
                if type(props.textSize) == "number" then inst.TextSize = props.textSize end
                if type(props.textScaled) == "boolean" then inst.TextScaled = props.textScaled end
                if type(props.textWrapped) == "boolean" then inst.TextWrapped = props.textWrapped end
                if type(props.textTransparency) == "number" then inst.TextTransparency = props.textTransparency end
                if type(props.font) == "string" then pcall(function() inst.Font = Enum.Font[props.font] end) end
                if type(props.richText) == "boolean" then inst.RichText = props.richText end
                if type(props.textXAlignment) == "string" then pcall(function() inst.TextXAlignment = Enum.TextXAlignment[props.textXAlignment] end) end
                if type(props.textYAlignment) == "string" then pcall(function() inst.TextYAlignment = Enum.TextYAlignment[props.textYAlignment] end) end
            end
            if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
                if type(props.image) == "string" then inst.Image = props.image end
                local ic = parseColor3(props.imageColor3); if ic then inst.ImageColor3 = ic end
                if type(props.imageTransparency) == "number" then inst.ImageTransparency = props.imageTransparency end
                if type(props.scaleType) == "string" then pcall(function() inst.ScaleType = Enum.ScaleType[props.scaleType] end) end
                local ts = parseUDim2(props.tileSize); if ts then inst.TileSize = ts end
            end
        elseif inst:IsA("UICorner") and type(props.cornerRadius) == "table" then
            inst.CornerRadius = UDim.new(tonumber(props.cornerRadius.scale) or 0, tonumber(props.cornerRadius.offset) or 0)
        elseif inst:IsA("UIStroke") then
            local sc = parseColor3(props.color); if sc then inst.Color = sc end
            if type(props.thickness) == "number" then inst.Thickness = props.thickness end
            if type(props.transparency) == "number" then inst.Transparency = props.transparency end
            if type(props.applyStrokeMode) == "string" then pcall(function() inst.ApplyStrokeMode = Enum.ApplyStrokeMode[props.applyStrokeMode] end) end
            if type(props.lineJoinMode) == "string" then pcall(function() inst.LineJoinMode = Enum.LineJoinMode[props.lineJoinMode] end) end
        elseif inst:IsA("UIPadding") then
            if type(props.paddingTop) == "table" then inst.PaddingTop = UDim.new(tonumber(props.paddingTop.scale) or 0, tonumber(props.paddingTop.offset) or 0) end
            if type(props.paddingBottom) == "table" then inst.PaddingBottom = UDim.new(tonumber(props.paddingBottom.scale) or 0, tonumber(props.paddingBottom.offset) or 0) end
            if type(props.paddingLeft) == "table" then inst.PaddingLeft = UDim.new(tonumber(props.paddingLeft.scale) or 0, tonumber(props.paddingLeft.offset) or 0) end
            if type(props.paddingRight) == "table" then inst.PaddingRight = UDim.new(tonumber(props.paddingRight.scale) or 0, tonumber(props.paddingRight.offset) or 0) end
        elseif inst:IsA("ValueBase") and props.value ~= nil then
            local v = props.value
            if type(v) == "table" and v.x then v = parseVector3(v) or v
            elseif type(v) == "string" and v:match("^#%x%x%x%x%x%x$") then v = parseColor3(v) or v end
            pcall(function() inst.Value = v end)
        end
    end

    local function resolveDeferredLinks()
        for _, entry in ipairs(deferredLinks) do
            local inst = entry.inst
            local props = entry.props
            if entry.kind == "Model" then
                local target = (type(props.primaryPartPath) == "string") and pathToInst[props.primaryPartPath] or nil
                if not target and type(props.primaryPartName) == "string" then
                    target = inst:FindFirstChild(props.primaryPartName, true)
                end
                if target and target:IsA("BasePart") then
                    pcall(function() inst.PrimaryPart = target end)
                else
                    missingLinkCount += 1
                end
            elseif entry.kind == "WeldConstraint" or entry.kind == "JointInstance" then
                local p0 = (type(props.part0Path) == "string") and pathToInst[props.part0Path] or nil
                local p1 = (type(props.part1Path) == "string") and pathToInst[props.part1Path] or nil
                if p0 and p0:IsA("BasePart") then pcall(function() inst.Part0 = p0 end) else missingLinkCount += 1 end
                if p1 and p1:IsA("BasePart") then pcall(function() inst.Part1 = p1 end) else missingLinkCount += 1 end
            elseif entry.kind == "AttachmentPair" then
                local a0 = (type(props.attachment0Path) == "string") and pathToInst[props.attachment0Path] or nil
                local a1 = (type(props.attachment1Path) == "string") and pathToInst[props.attachment1Path] or nil
                if a0 and a0:IsA("Attachment") then pcall(function() inst.Attachment0 = a0 end) else missingLinkCount += 1 end
                if a1 and a1:IsA("Attachment") then pcall(function() inst.Attachment1 = a1 end) else missingLinkCount += 1 end
            end
        end

        for _, sync in ipairs(allPostSync) do
            if sync.inst and sync.inst:IsA("BasePart") then
                syncBasePartProps(sync.inst, sync.props, sync.cframe, sync.size)
            end
        end

        for _, entry in ipairs(deferredPivots) do
            local pv = parseCFrame(entry.props.pivot, origin)
            if pv and not entry.inst.PrimaryPart then
                pcall(function() entry.inst:PivotTo(pv) end)
            end
        end
    end

    task.spawn(function()
        local queue = {}
        if skipRootContainer and type(payload.tree.children) == "table" then
            for _, ch in ipairs(payload.tree.children) do
                if type(ch) == "table" then
                    table.insert(queue, { node = ch, parent = parent, depth = 1, isRoot = true })
                end
            end
        else
            table.insert(queue, { node = payload.tree, parent = parent, depth = 0, isRoot = true })
        end
        local head = 1

        while head <= #queue do
            if builtCount >= maxNodes then skippedCount += (#queue - head + 1); break end
            chunkCount += 1
            local inChunk = 0
            local pendingParents = {}
            local postSyncList = {}

            while head <= #queue and inChunk < chunkSize do
                if builtCount >= maxNodes then skippedCount += 1; head += 1; continue end
                local item = queue[head]; head += 1; inChunk += 1
                local node = item.node
                local inst = createInstanceForNode(node)
                if not inst then skippedCount += 1; continue end

                local clsName = (type(node.className) == "string") and node.className or "Folder"
                inst.Name = (type(node.name) == "string" and #node.name > 0) and node.name or clsName
                if type(node.path) == "string" then
                    pathToInst[node.path] = inst
                end

                applyProps(inst, node.props, postSyncList)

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

            for _, entry in ipairs(pendingParents) do entry.inst.Parent = entry.parent end
            for _, sync in ipairs(postSyncList) do
                if sync.inst and sync.inst:IsA("BasePart") then
                    syncBasePartProps(sync.inst, sync.props, sync.cframe, sync.size)
                end
            end
            if head <= #queue and builtCount < maxNodes then yieldStep() end
        end

        resolveDeferredLinks()

        stats.builtCount = builtCount
        stats.skippedCount = skippedCount
        stats.chunkCount = chunkCount
        stats.fallbackCount = fallbackCount
        stats.missingLinkCount = missingLinkCount
        done = true
        doneEvent:Fire(stats)
    end)

    return {
        Wait = function() if not done then doneEvent.Event:Wait() end; return stats end,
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
    if id then pcall(function() serverFuncs:InvokeServer("LoadMeshToRuntimeMeshes", tonumber(id)) end) end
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
            elseif node:IsA("UnionOperation") or node:IsA("PartOperation") then
                triggerServerLoad(node.AssetId)
            end
        end)
        for _, child in ipairs(node:GetChildren()) do scan(child) end
    end
    scan(obj)
end

local function finalizeFolder(folder)
    pcall(function() ApplyStudioLiteProperties(folder) end)
    pcall(function() LoadAssetsToSLServer(folder) end)
end

-- ════════════════════════════════
--   DESTROY OLD GUI & BUILD MINIMAL GUI
-- ════════════════════════════════
for _, name in ipairs({ "MA_Importer", "LANGZImporterUI", "VNY_Importer", "IKYY_Importer", "IKYY_Importer_Panel", "IKYY_CrossGame_GUI" }) do
    local old = CoreDest:FindFirstChild(name)
    if old then old:Destroy() end
end

local C = {
    bg0       = Color3.fromRGB(255, 255, 255),
    bg1       = Color3.fromRGB(250, 250, 252),
    bg2       = Color3.fromRGB(244, 244, 247),
    bg3       = Color3.fromRGB(238, 238, 242),
    btnWhite  = Color3.fromRGB(242, 242, 246),
    btnWhiteH = Color3.fromRGB(228, 228, 235),
    border    = Color3.fromRGB(215, 215, 222),
    txt0      = Color3.fromRGB(15,  15,  15),
    txt2      = Color3.fromRGB(55,  55,  55),
    txt3      = Color3.fromRGB(90,  90,  90),
    ok        = Color3.fromRGB(20,  120, 70),
    danger    = Color3.fromRGB(175, 45,  45),
}

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "IKYY_Importer"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.DisplayOrder = 999
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = CoreDest

local function corner(p, r)
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or 7); c.Parent = p; return c
end
local function stroke(p, col, th)
    local s = Instance.new("UIStroke"); s.Color = col or C.border; s.Thickness = th or 1.2; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = p
    return s
end
local function mkBtn(parent, txt, sz, pos, bg, tc, fs)
    local b = Instance.new("TextButton")
    b.Size = sz; b.Position = pos; b.BackgroundColor3 = bg; b.BorderSizePixel = 0
    b.Text = txt; b.TextColor3 = tc or C.txt0; b.TextSize = fs or 10
    b.Font = Enum.Font.GothamBold; b.AutoButtonColor = false; b.ZIndex = 18; b.Parent = parent
    corner(b, 6); stroke(b, C.border, 1)
    b.MouseEnter:Connect(function() TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = C.btnWhiteH }):Play() end)
    b.MouseLeave:Connect(function() TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = bg }):Play() end)
    return b
end

local ToolbarBtn = mkBtn(ScreenGui, "IKYY", UDim2.new(0, 52, 0, 30), UDim2.new(0, 710, 0, 38), C.bg0, C.txt0, 10)
local ActiveDot = Instance.new("Frame")
ActiveDot.Size = UDim2.new(0, 6, 0, 6); ActiveDot.Position = UDim2.new(1, -7, 0, 1)
ActiveDot.BackgroundColor3 = C.txt3; ActiveDot.BorderSizePixel = 0; ActiveDot.ZIndex = 21; ActiveDot.Parent = ToolbarBtn
corner(ActiveDot, 10)

local Panel = Instance.new("Frame")
Panel.Name = "MainPanel"; Panel.Size = UDim2.new(0, 360, 0, 260)
Panel.Position = UDim2.new(0.5, -180, 0.5, -130)
Panel.BackgroundColor3 = C.bg1; Panel.BorderSizePixel = 0; Panel.Visible = false; Panel.ZIndex = 15; Panel.Parent = ScreenGui
corner(Panel, 12); stroke(Panel, C.border, 1.5)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -54, 0, 20); titleLbl.Position = UDim2.new(0, 12, 0, 8)
titleLbl.BackgroundTransparency = 1; titleLbl.Text = "IKYY (" .. VERSION .. ")"
titleLbl.TextColor3 = C.txt0; titleLbl.Font = Enum.Font.GothamBold; titleLbl.TextSize = 11
titleLbl.TextXAlignment = Enum.TextXAlignment.Left; titleLbl.ZIndex = 18; titleLbl.Parent = Panel

local closeBtn = mkBtn(Panel, "X", UDim2.new(0, 26, 0, 24), UDim2.new(1, -36, 0, 8), C.bg2, C.txt0, 11)

-- Hanya tombol CLONE WS di atas
local cloneBtn = mkBtn(Panel, "CLONE WS", UDim2.new(1, -24, 0, 28), UDim2.new(0, 12, 0, 38), C.btnWhite, C.txt0, 9)

-- Console List File
local listHeader = Instance.new("TextLabel")
listHeader.Size = UDim2.new(1, -24, 0, 18); listHeader.Position = UDim2.new(0, 12, 0, 74)
listHeader.BackgroundTransparency = 1; listHeader.Text = "CONSOLE LIST FILE (" .. COPY_DIR .. ")"
listHeader.TextColor3 = C.txt2; listHeader.Font = Enum.Font.GothamBold; listHeader.TextSize = 9
listHeader.TextXAlignment = Enum.TextXAlignment.Left; listHeader.ZIndex = 18; listHeader.Parent = Panel

local listScroll = Instance.new("ScrollingFrame")
listScroll.Size = UDim2.new(1, -24, 1, -106); listScroll.Position = UDim2.new(0, 12, 0, 94)
listScroll.BackgroundColor3 = C.bg2; listScroll.BorderSizePixel = 0; listScroll.ScrollBarThickness = 4
listScroll.CanvasSize = UDim2.new(0, 0, 0, 0); listScroll.ZIndex = 17; listScroll.Parent = Panel
corner(listScroll, 6); stroke(listScroll, C.border, 1)

local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 4); listLayout.Parent = listScroll

local busy = false
local filesCache = {}
local selectedEntry = nil
local refreshList

local function importEntry(entry)
    if busy or not entry then return end
    selectedEntry = entry
    busy = true

    task.spawn(function()
        local rawJson
        if entry.fromMemory then
            rawJson = entry.jsonStr
        elseif type(readfile) == "function" then
            local okR, data = pcall(readfile, entry.path)
            if not okR or type(data) ~= "string" then
                warn("[IKYY] ERR baca: " .. tostring(data))
                busy = false; return
            end
            rawJson = data
        else
            warn("[IKYY] readfile tidak tersedia.")
            busy = false; return
        end

        local outFolder = Instance.new("Folder")
        outFolder.Name = "IKYY_Imported_v3_5_" .. tostring(game.PlaceId)
        outFolder.Parent = workspace

        local job, err = MapJsonEngine.BuildChunkedAsync(rawJson, {
            parent = outFolder,
            originCFrame = CFrame.identity,
            skipRootContainer = true,
            chunkSize = 200,
            yieldDelay = 0.02,
            yieldMode = "task.wait",
            anchorAllParts = true,
        })
        if not job then
            outFolder:Destroy()
            warn("[IKYY] ERR import: " .. tostring(err))
            busy = false; return
        end

        local stats = job.Wait()
        finalizeFolder(outFolder)
        totalLoaded += stats.builtCount
        print(string.format(
            "[IKYY] Import v3.5 OK: %s (built=%d, skip=%d, fallback=%d, missingLink=%d)",
            entry.placeName,
            stats.builtCount,
            stats.skippedCount,
            stats.fallbackCount,
            stats.missingLinkCount
        ))
        busy = false
    end)
end

refreshList = function()
    for _, ch in ipairs(listScroll:GetChildren()) do
        if ch:IsA("Frame") then ch:Destroy() end
    end
    filesCache = MapJsonEngine.ListCopyFiles()
    local shown = 0

    for _, entry in ipairs(filesCache) do
        shown += 1
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -8, 0, 28)
        row.BackgroundColor3 = (selectedEntry == entry) and C.btnWhiteH or C.bg3
        row.ZIndex = 18; row.Parent = listScroll; corner(row, 5)

        local selectBtn = Instance.new("TextButton")
        selectBtn.Size = UDim2.new(1, -130, 1, 0); selectBtn.Position = UDim2.new(0, 6, 0, 0)
        selectBtn.BackgroundTransparency = 1; selectBtn.AutoButtonColor = false
        selectBtn.Text = string.format("%s (%s)", entry.placeName, tostring(entry.nodeCount))
        selectBtn.TextColor3 = C.txt0; selectBtn.Font = Enum.Font.Gotham; selectBtn.TextSize = 9
        selectBtn.TextXAlignment = Enum.TextXAlignment.Left; selectBtn.TextTruncate = Enum.TextTruncate.AtEnd
        selectBtn.ZIndex = 19; selectBtn.Parent = row
        selectBtn.MouseButton1Click:Connect(function()
            selectedEntry = entry
            refreshList()
        end)

        local rowImp = mkBtn(row, "IMPORT", UDim2.new(0, 64, 0, 20), UDim2.new(1, -124, 0.5, -10), C.btnWhite, C.txt0, 8)
        rowImp.MouseButton1Click:Connect(function()
            importEntry(entry)
        end)

        local rowDel = mkBtn(row, "HAPUS", UDim2.new(0, 54, 0, 20), UDim2.new(1, -58, 0.5, -10), C.bg2, C.danger, 8)
        rowDel.MouseButton1Click:Connect(function()
            if busy then return end
            local okDel, msg = MapJsonEngine.DeleteCopyEntry(entry)
            if selectedEntry == entry then selectedEntry = nil end
            refreshList()
            print("[IKYY] " .. (okDel and msg or ("ERR hapus: " .. msg)))
        end)
    end
    listScroll.CanvasSize = UDim2.new(0, 0, 0, shown * 32 + 6)
end

cloneBtn.MouseButton1Click:Connect(function()
    if busy then return end
    busy = true
    local job = MapJsonEngine.CloneWorkspaceToFileAsync(workspace, {
        chunkSize = 120,
        yieldDelay = 0.02,
        maxNodes = 25000,
        includeCharacters = false,
        includeDefaultBase = true,
    })
    task.spawn(function()
        local stats = job.Wait()
        if stats.error then
            warn("[IKYY] ERR clone: " .. stats.error)
        else
            selectedEntry = stats.entry
            totalLoaded += stats.clonedCount
            refreshList()
            print(string.format("[IKYY] Clone v3.5 saved: %s (cloned=%d, skip=%d)", tostring(stats.savedPath), stats.clonedCount, stats.skippedCount))
        end
        busy = false
    end)
end)

local panelOpen = false
local function togglePanel(f)
    panelOpen = (f ~= nil) and f or (not panelOpen)
    Panel.Visible = panelOpen
    ActiveDot.BackgroundColor3 = panelOpen and C.ok or C.txt3
    if panelOpen then refreshList() end
end

ToolbarBtn.MouseButton1Click:Connect(function() togglePanel() end)
closeBtn.MouseButton1Click:Connect(function() togglePanel(false) end)

local drag, dragStart, startPos
Panel.InputBegan:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseButton1 then
        drag, dragStart, startPos = true, i.Position, Panel.Position
    end
end)
Panel.InputChanged:Connect(function(i)
    if drag and (i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseMovement) then
        local d = i.Position - dragStart
        Panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)
Panel.InputEnded:Connect(function(i)
    if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType.MouseButton1 then drag = false end
end)

-- Studio Lite Hooks
task.spawn(function()
    local hookfn = getFn("hookfunction")
    if type(hookfn) == "function" then
        local oldGetObjects
        oldGetObjects = hookfn(game.GetObjects, function(self, url, ...)
            local assetId = tostring(url or ""):match("%d+")
            if assetId then triggerServerLoad(assetId) end
            local objects = oldGetObjects(self, url, ...)
            if type(objects) == "table" then
                for _, obj in ipairs(objects) do finalizeFolder(obj) end
                totalLoaded += #objects
            end
            return objects
        end)
        if InsertService then
            local oldLoadAsset
            oldLoadAsset = hookfn(InsertService.LoadAsset, function(self, assetId, ...)
                triggerServerLoad(tostring(assetId or ""))
                local obj = oldLoadAsset(self, assetId, ...)
                if obj then finalizeFolder(obj); totalLoaded += 1 end
                return obj
            end)
        end
    end
end)

togglePanel(false)
print("[IKYY Studio] Panel " .. VERSION .. " loaded!")
return MapJsonEngine
-- ====by ikyy
