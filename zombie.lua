--[[
    Sypher Hub • Zombie Edition
    - Powered by WindUI
    - Native WindUI minimize support for PC & Mobile
    - Minimizes via [-] topbar button or [RightShift] / [Keybind]
    - Features:
        * Info: Session stats (FPS, Ping, Players, Server Time)
        * Main: Head Hitbox Expander & Visualizer, Auto Toss, TP Walk, No Slow Heavy Machine Gun, Melee Aura, Auto Shoot
        * ESP: Fuel ESP (workspace.DroppedItems), Crates ESP (workspace.Map.Crates)
        * Player: Infinite Jump, Instant Use Proximity Prompts
        * Misc: Infinite Yield Anti-AFK, Fullbright, Rejoin, Server Hop
]]

local cloneref = (cloneref or clonereference or function(instance) return instance end)
local Players = cloneref(game:GetService("Players"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))
local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local MarketplaceService = cloneref(game:GetService("MarketplaceService"))
local Lighting = cloneref(game:GetService("Lighting"))
local Workspace = cloneref(game:GetService("Workspace"))
local ProximityPromptService = cloneref(game:GetService("ProximityPromptService"))

local LocalPlayer = Players.LocalPlayer

-- Lifecycle & connection tracking for clean unload
local scriptUnloaded = false
local managedConnections = {}

local function trackConnection(conn)
    if conn then
        table.insert(managedConnections, conn)
    end
    return conn
end

local function makeVector(x, y, z)
    if vector and type(vector.create) == "function" then
        return vector.create(x, y, z)
    end
    return Vector3.new(x, y, z)
end

local function resolveKeyCode(key)
    if typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode then
        return key
    elseif type(key) == "string" then
        local cleaned = key:gsub("^Enum%.KeyCode%.", "")
        if Enum.KeyCode[cleaned] then
            return Enum.KeyCode[cleaned]
        end
    end
    return nil
end

-- Clean up any previous custom logo if it existed
pcall(function()
    local CoreGui = cloneref(game:GetService("CoreGui"))
    for _, child in ipairs(CoreGui:GetChildren()) do
        if child.Name:match("^WindUI_FloatingLogo_") then
            child:Destroy()
        end
    end
end)

-- Detect Place / Game Name
local gameTitle = "Zombie Survival"
pcall(function()
    local productInfo = MarketplaceService:GetProductInfo(game.PlaceId)
    if productInfo and productInfo.Name then
        gameTitle = productInfo.Name
    end
end)

-- ========================================================
-- 1. Load WindUI Library
-- ========================================================
local WindUI
do
    local success, result = pcall(function()
        return loadstring(game:HttpGet("https://raw.githubusercontent.com/Footagesus/WindUI/refs/heads/main/dist/main.lua"))()
    end)
    if success and result then
        WindUI = result
    else
        warn("[Sypher Hub] Failed to load WindUI:", result)
        return
    end
end

-- ========================================================
-- 2. Create WindUI Window with Native OpenButton & Topbar
-- ========================================================
local Window = WindUI:CreateWindow({
    Title = "Sypher Hub • Zombie",
    Author = "Sypher Hub",
    Folder = "SypherHub_Zombie",
    Icon = "solar:danger-triangle-bold",
    NewElements = true,
    HideSearchBar = false,
    ToggleKey = Enum.KeyCode.RightShift,

    OpenButton = {
        Title = "Open Sypher Hub",
        Icon = "solar:danger-triangle-bold",
        CornerRadius = UDim.new(1, 0),
        StrokeThickness = 2,
        Enabled = true,
        Draggable = true,
        OnlyMobile = false,
        Scale = 0.9,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromHex("#FF4B4B")),
            ColorSequenceKeypoint.new(1, Color3.fromHex("#7775F2")),
        }),
    },

    Topbar = {
        Height = 44,
        ButtonsType = "Default",
    },
})

-- ========================================================
-- 3. PC Fix for WindUI Native OpenButton
-- ========================================================
pcall(function()
    Window.IsPC = false
end)

Window:OnClose(function()
    task.spawn(function()
        task.wait(0.42)
        if not scriptUnloaded and Window.Closed and Window.OpenButtonMain and Window.IsOpenButtonEnabled ~= false then
            pcall(function()
                Window.OpenButtonMain:Visible(true)
            end)
        end
    end)
end)

Window:OnOpen(function()
    pcall(function()
        if Window.OpenButtonMain then
            Window.OpenButtonMain:Visible(false)
        end
    end)
end)

-- Topbar Tags
Window:Tag({
    Title = "Zombie Edition",
    Icon = "solar:skull-bold",
    Color = Color3.fromHex("#221b1b"),
    Border = true,
})

Window:Tag({
    Title = gameTitle,
    Icon = "solar:gamepad-minimalistic-bold",
    Color = Color3.fromHex("#FF4B4B"),
    Border = false,
})

-- ========================================================
-- 4. Sections & Tabs (Clean UI Layout)
-- ========================================================
local MainSection = Window:Section({
    Title = "Main Navigation",
    Opened = true,
})

local Tabs = {
    Info = MainSection:Tab({
        Title = "Info",
        Icon = "solar:info-circle-bold",
    }),
    Main = MainSection:Tab({
        Title = "Main",
        Icon = "solar:target-bold",
    }),
    ESP = MainSection:Tab({
        Title = "ESP",
        Icon = "solar:eye-bold",
    }),
    Player = MainSection:Tab({
        Title = "Player",
        Icon = "solar:user-bold",
    }),
    Misc = MainSection:Tab({
        Title = "Miscellaneous",
        Icon = "solar:widget-2-bold",
    }),
    Settings = Window:Section({ Title = "System", Opened = true }):Tab({
        Title = "Settings",
        Icon = "solar:settings-minimalistic-bold",
    }),
}

-- --------------------------------------------------------
-- Tab: Info (Session & Player Stats)
-- --------------------------------------------------------
local InfoSection = Tabs.Info:Section({ Title = "Session Overview", Opened = true })

local fpsParagraph = InfoSection:Paragraph({
    Title = "Performance",
    Desc = "FPS: Calculating... | Ping: Calculating...",
    Image = "solar:speedometer-bold",
    ImageSize = 20,
})

-- Live FPS & Ping tracker
do
    local frameCount = 0
    local lastTime = tick()
    local currentFps = 60

    trackConnection(RunService.RenderStepped:Connect(function()
        if scriptUnloaded then return end
        frameCount = frameCount + 1
        local now = tick()
        if now - lastTime >= 1 then
            currentFps = frameCount
            frameCount = 0
            lastTime = now

            local ping = 0
            pcall(function()
                local statsService = cloneref(game:GetService("Stats"))
                local network = statsService:FindFirstChild("Network")
                if network and network:FindFirstChild("ServerStatsItem") then
                    ping = math.floor(network.ServerStatsItem["Data Ping"]:GetValue())
                end
            end)

            pcall(function()
                fpsParagraph:SetDesc(string.format("FPS: %d  •  Ping: %d ms  •  Players: %d", currentFps, ping, #Players:GetPlayers()))
            end)
        end
    end))
end

-- Server Time Tracker
local sessionJoinTick = tick()
local serverTimeParagraph = InfoSection:Paragraph({
    Title = "Time in Server",
    Desc = "Calculating stay time...",
    Image = "solar:clock-circle-bold",
    ImageSize = 20,
})

task.spawn(function()
    while not scriptUnloaded do
        local elapsed = math.floor(tick() - sessionJoinTick)
        local hours = math.floor(elapsed / 3600)
        local minutes = math.floor((elapsed % 3600) / 60)
        local seconds = elapsed % 60

        local formattedTime
        if hours > 0 then
            formattedTime = string.format("%dh %dm %ds  (%02d:%02d:%02d)", hours, minutes, seconds, hours, minutes, seconds)
        elseif minutes > 0 then
            formattedTime = string.format("%dm %ds  (%02d:%02d)", minutes, seconds, minutes, seconds)
        else
            formattedTime = string.format("%ds  (00:%02d)", seconds, seconds)
        end

        pcall(function()
            serverTimeParagraph:SetDesc(formattedTime)
        end)
        task.wait(1)
    end
end)

InfoSection:Paragraph({
    Title = "Player Information",
    Desc = string.format("User: %s (@%s)\nUserId: %d", LocalPlayer.DisplayName, LocalPlayer.Name, LocalPlayer.UserId),
    Image = "solar:user-bold",
    ImageSize = 20,
})

pcall(function()
    if InfoSection.Open then
        InfoSection:Open()
    end
end)

-- --------------------------------------------------------
-- Shared Entity Filtering (Players, Teammates, Follow)
-- --------------------------------------------------------
local function isPlayerCharacter(charModel)
    if not charModel or not charModel:IsA("Model") then
        return true
    end
    if charModel == LocalPlayer.Character then
        return true
    end
    if Players:FindFirstChild(charModel.Name) then
        return true
    end
    if Players:GetPlayerFromCharacter(charModel) then
        return true
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character == charModel or player.Name == charModel.Name or player.DisplayName == charModel.Name then
            return true
        end
    end
    return false
end

-- Returns true if the entity should be ignored by Head Hitbox Expander & Auto Toss
local function isIgnoredEntity(charModel)
    if isPlayerCharacter(charModel) then
        return true
    end
    -- Ignore friendly/companion NPCs that have a "Follow" child (e.g. workspace.Characters[i].Follow)
    if charModel:FindFirstChild("Follow") ~= nil then
        return true
    end
    return false
end

local function getEligibleEnemies()
    local entityList = {}
    local charactersContainer = Workspace:FindFirstChild("Characters")
    if charactersContainer then
        for _, child in ipairs(charactersContainer:GetChildren()) do
            if child:IsA("Model") and not isIgnoredEntity(child) then
                table.insert(entityList, child)
            end
        end
    else
        for _, child in ipairs(Workspace:GetChildren()) do
            if child:IsA("Model") and child:FindFirstChild("Head") and child:FindFirstChildOfClass("Humanoid") and not isIgnoredEntity(child) then
                table.insert(entityList, child)
            end
        end
    end
    return entityList
end

-- --------------------------------------------------------
-- Tab: Main (Head Hitbox Expander, Auto Toss, TP Walk)
-- --------------------------------------------------------
local MainTabSection = Tabs.Main:Section({ Title = "Hitbox Expander & Visualizer", Opened = true })

local hitboxStatsParagraph = MainTabSection:Paragraph({
    Title = "Hitbox Status",
    Desc = "Head Hitbox Expander: Disabled  •  Size: 10 studs",
    Image = "solar:box-minimalistic-bold",
    ImageSize = 20,
})

local isHitboxExpanderActive = false
local currentHitboxSize = 10
local originalHeadAttributes = {}

local function disableHitboxForEntity(entity)
    if not entity then return end
    pcall(function()
        local fakeHead = entity:FindFirstChild("FakeVisualHead")
        if fakeHead then
            fakeHead:Destroy()
        end

        local head = entity:FindFirstChild("Head")
        if head then
            local edgeBox = head:FindFirstChild("HitboxEdgeVisualizer")
            if edgeBox then
                edgeBox:Destroy()
            end
            local oldBox = head:FindFirstChild("HitboxVisualizer")
            if oldBox then
                oldBox:Destroy()
            end

            local original = originalHeadAttributes[head]
            if original then
                head.Size = original.Size
                head.Transparency = original.Transparency
                head.CanCollide = original.CanCollide
                head.CanQuery = original.CanQuery
                head.CanTouch = original.CanTouch
                head.Massless = original.Massless
                if original.Decals then
                    for decal, trans in pairs(original.Decals) do
                        if decal and decal.Parent == head then
                            decal.Transparency = trans
                        end
                    end
                end
                originalHeadAttributes[head] = nil
            end
        end
    end)
end

local function applyHeadHitbox(charModel)
    if not isHitboxExpanderActive then return end
    if isIgnoredEntity(charModel) then
        disableHitboxForEntity(charModel)
        return
    end

    local humanoid = charModel:FindFirstChildOfClass("Humanoid") or charModel:FindFirstChild("Humanoid")
    if not humanoid or humanoid.Health <= 0 then
        disableHitboxForEntity(charModel)
        return
    end

    local head = charModel:FindFirstChild("Head")
    if not head or not head:IsA("BasePart") then return end

    if not charModel:FindFirstChild("SypherDeathCleanup") then
        local marker = Instance.new("BoolValue")
        marker.Name = "SypherDeathCleanup"
        marker.Parent = charModel

        local function checkHealthAndStatus()
            if not humanoid or humanoid.Health <= 0 or charModel:FindFirstChild("Follow") ~= nil then
                disableHitboxForEntity(charModel)
            end
        end

        trackConnection(humanoid:GetPropertyChangedSignal("Health"):Connect(checkHealthAndStatus))
        trackConnection(humanoid.Died:Connect(checkHealthAndStatus))
        trackConnection(humanoid.AncestryChanged:Connect(function(_, parent)
            if not parent then
                disableHitboxForEntity(charModel)
            end
        end))
        trackConnection(charModel.ChildRemoved:Connect(function(child)
            if child == humanoid then
                disableHitboxForEntity(charModel)
            end
        end))
        trackConnection(charModel.ChildAdded:Connect(function(child)
            if child.Name == "Follow" then
                disableHitboxForEntity(charModel)
            end
        end))
    end

    if not originalHeadAttributes[head] then
        local decalMap = {}
        for _, child in ipairs(head:GetChildren()) do
            if child:IsA("Decal") then
                decalMap[child] = child.Transparency
            end
        end

        originalHeadAttributes[head] = {
            Size = head.Size,
            Transparency = head.Transparency,
            CanCollide = head.CanCollide,
            CanQuery = head.CanQuery,
            CanTouch = head.CanTouch,
            Massless = head.Massless,
            Decals = decalMap,
        }
    end

    local original = originalHeadAttributes[head]
    local targetSize = Vector3.new(currentHitboxSize, currentHitboxSize, currentHitboxSize)

    pcall(function()
        local fakeHead = charModel:FindFirstChild("FakeVisualHead")
        if not fakeHead then
            fakeHead = Instance.new("Part")
            fakeHead.Name = "FakeVisualHead"
            fakeHead.Size = original.Size
            fakeHead.CFrame = head.CFrame
            fakeHead.Color = head.Color
            fakeHead.Material = head.Material
            fakeHead.Transparency = original.Transparency
            fakeHead.CanCollide = false
            fakeHead.CanQuery = false
            fakeHead.CanTouch = false
            fakeHead.Massless = true

            local mesh = head:FindFirstChildOfClass("SpecialMesh")
            if mesh then
                local cloneMesh = mesh:Clone()
                cloneMesh.Parent = fakeHead
            end

            for _, child in ipairs(head:GetChildren()) do
                if child:IsA("Decal") then
                    local cloneDecal = child:Clone()
                    cloneDecal.Transparency = original.Decals[child] or 0
                    cloneDecal.Parent = fakeHead
                end
            end

            local weld = Instance.new("WeldConstraint")
            weld.Part0 = fakeHead
            weld.Part1 = head
            weld.Parent = fakeHead

            fakeHead.Parent = charModel
        end

        if head.Size ~= targetSize then
            head.Size = targetSize
        end
        head.Transparency = 1
        head.CanCollide = false
        head.CanQuery = true
        head.CanTouch = true
        head.Massless = true

        for _, child in ipairs(head:GetChildren()) do
            if child:IsA("Decal") then
                child.Transparency = 1
            end
        end

        local oldBox = head:FindFirstChild("HitboxVisualizer")
        if oldBox then
            oldBox:Destroy()
        end

        local edgeBox = head:FindFirstChild("HitboxEdgeVisualizer")
        if not edgeBox or not edgeBox:IsA("SelectionBox") then
            if edgeBox then edgeBox:Destroy() end
            edgeBox = Instance.new("SelectionBox")
            edgeBox.Name = "HitboxEdgeVisualizer"
            edgeBox.Parent = head
        end
        edgeBox.Adornee = head
        edgeBox.Color3 = Color3.fromRGB(255, 30, 30)
        edgeBox.LineThickness = 0.1
        edgeBox.SurfaceTransparency = 1
        edgeBox.AlwaysOnTop = true
    end)
end

local function restoreAllHitboxes()
    for head, original in pairs(originalHeadAttributes) do
        pcall(function()
            if head and head.Parent then
                head.Size = original.Size
                head.Transparency = original.Transparency
                head.CanCollide = original.CanCollide
                head.CanQuery = original.CanQuery
                head.CanTouch = original.CanTouch
                head.Massless = original.Massless

                if original.Decals then
                    for decal, trans in pairs(original.Decals) do
                        if decal and decal.Parent == head then
                            decal.Transparency = trans
                        end
                    end
                end

                local edgeBox = head:FindFirstChild("HitboxEdgeVisualizer")
                if edgeBox then edgeBox:Destroy() end

                local oldBox = head:FindFirstChild("HitboxVisualizer")
                if oldBox then oldBox:Destroy() end

                local charModel = head.Parent
                if charModel then
                    local fakeHead = charModel:FindFirstChild("FakeVisualHead")
                    if fakeHead then fakeHead:Destroy() end
                end
            end
        end)
    end
    table.clear(originalHeadAttributes)

    pcall(function()
        local charactersContainer = Workspace:FindFirstChild("Characters")
        if charactersContainer then
            for _, entity in ipairs(charactersContainer:GetChildren()) do
                if entity:IsA("Model") and not isPlayerCharacter(entity) then
                    disableHitboxForEntity(entity)
                end
            end
        end
    end)
end

local function syncHitboxEligibility()
    local charactersContainer = Workspace:FindFirstChild("Characters")
    if charactersContainer then
        for _, child in ipairs(charactersContainer:GetChildren()) do
            if child:IsA("Model") and not isPlayerCharacter(child) then
                local hum = child:FindFirstChildOfClass("Humanoid") or child:FindFirstChild("Humanoid")
                if isIgnoredEntity(child) or not hum or hum.Health <= 0 then
                    disableHitboxForEntity(child)
                end
            end
        end
    end
end

local function updateAllHitboxes()
    syncHitboxEligibility()
    if not isHitboxExpanderActive then return end
    local entities = getEligibleEnemies()
    for _, entity in ipairs(entities) do
        local hum = entity:FindFirstChildOfClass("Humanoid") or entity:FindFirstChild("Humanoid")
        if not hum or hum.Health <= 0 then
            disableHitboxForEntity(entity)
        else
            applyHeadHitbox(entity)
        end
    end
    for head in pairs(originalHeadAttributes) do
        if not head or not head.Parent then
            originalHeadAttributes[head] = nil
        end
    end
end

task.spawn(function()
    while not scriptUnloaded do
        pcall(function()
            syncHitboxEligibility()
            if isHitboxExpanderActive then
                updateAllHitboxes()
            end
        end)
        task.wait(0.5)
    end
end)

pcall(function()
    local function hookCharactersFolder(folder)
        trackConnection(folder.ChildAdded:Connect(function(child)
            if not scriptUnloaded and isHitboxExpanderActive then
                task.wait(0.1)
                applyHeadHitbox(child)
            end
        end))
    end

    local charFolder = Workspace:FindFirstChild("Characters")
    if charFolder then
        hookCharactersFolder(charFolder)
    end
    trackConnection(Workspace.ChildAdded:Connect(function(child)
        if child.Name == "Characters" then
            hookCharactersFolder(child)
        end
    end))
end)

MainTabSection:Slider({
    Title = "Hitbox Size",
    Step = 1,
    Value = {
        Min = 3,
        Max = 20,
        Default = 10,
    },
    Callback = function(value)
        currentHitboxSize = value
        pcall(function()
            hitboxStatsParagraph:SetDesc(string.format("Head Hitbox Expander: %s  •  Size: %d studs", isHitboxExpanderActive and "Enabled" or "Disabled", currentHitboxSize))
        end)
        if isHitboxExpanderActive then
            updateAllHitboxes()
        end
    end,
})

local function setHitboxExpanderState(state)
    if isHitboxExpanderActive == state then return end
    isHitboxExpanderActive = state
    pcall(function()
        hitboxStatsParagraph:SetDesc(string.format("Head Hitbox Expander: %s  •  Size: %d studs", isHitboxExpanderActive and "Enabled" or "Disabled", currentHitboxSize))
    end)
    if state then
        updateAllHitboxes()
    else
        restoreAllHitboxes()
    end
end

local hitboxExpanderToggle = MainTabSection:Toggle({
    Title = "Head Hitbox Expander",
    Value = false,
    Callback = function(state)
        setHitboxExpanderState(state)
    end,
})

local hitboxToggleKey = Enum.KeyCode.Q
local lastHitboxKeybindChange = 0

pcall(function()
    MainTabSection:Keybind({
        Title = "Head Hitbox Shortcut",
        Value = "Q",
        Callback = function(key)
            local resolved = resolveKeyCode(key)
            if resolved and resolved ~= hitboxToggleKey then
                hitboxToggleKey = resolved
                lastHitboxKeybindChange = tick()
            end
        end,
    })
end)

local function toggleHitboxExpanderFromShortcut()
    local newState = not isHitboxExpanderActive
    local previousState = isHitboxExpanderActive
    if hitboxExpanderToggle then
        pcall(function()
            if type(hitboxExpanderToggle.Set) == "function" then
                hitboxExpanderToggle:Set(newState)
            elseif type(hitboxExpanderToggle.SetValue) == "function" then
                hitboxExpanderToggle:SetValue(newState)
            end
        end)
    end
    if isHitboxExpanderActive == previousState then
        setHitboxExpanderState(newState)
    end
end

trackConnection(UserInputService.InputBegan:Connect(function(input)
    if scriptUnloaded then return end
    if UserInputService:GetFocusedTextBox() then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if hitboxToggleKey and input.KeyCode == hitboxToggleKey then
        task.defer(function()
            if tick() - lastHitboxKeybindChange < 0.25 then return end
            toggleHitboxExpanderFromShortcut()
        end)
    end
end))

MainTabSection:Button({
    Title = "Refresh Hitboxes Now",
    Icon = "solar:refresh-bold",
    Callback = function()
        if isHitboxExpanderActive then
            updateAllHitboxes()
        end
    end,
})

pcall(function()
    if MainTabSection.Open then
        MainTabSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Main -> Auto Toss Section (Nearest Enemy)
-- --------------------------------------------------------
local AutoTossSection = Tabs.Main:Section({ Title = "Auto Toss", Opened = true })

local isAutoTossActive = false

local function getTossTool()
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        local tool = backpack:FindFirstChild("Toss")
        if tool then return tool end
    end
    local char = LocalPlayer.Character
    if char then
        local tool = char:FindFirstChild("Toss")
        if tool then return tool end
    end
    return nil
end

local function isTossOnCooldown(tossTool)
    if not tossTool then return true end

    -- Check Attribute "Cooldown"
    local attr = tossTool:GetAttribute("Cooldown")
    if attr ~= nil then
        if type(attr) == "number" and attr > 0 then
            return true
        elseif type(attr) == "boolean" and attr == true then
            return true
        elseif type(attr) == "string" and attr ~= "" and attr ~= "0" then
            return true
        end
    end

    -- Check Child "Cooldown" (ValueBase or non-empty container)
    local cdChild = tossTool:FindFirstChild("Cooldown")
    if cdChild then
        if cdChild:IsA("ValueBase") then
            local val = cdChild.Value
            if type(val) == "number" and val > 0 then
                return true
            elseif type(val) == "boolean" and val == true then
                return true
            elseif type(val) == "string" and val ~= "" and val ~= "0" then
                return true
            end
        elseif #cdChild:GetChildren() > 0 then
            return true
        end
    end

    -- Check Tool.Enabled property
    if tossTool:IsA("Tool") and tossTool.Enabled == false then
        return true
    end

    return false
end

local function getNearestEnemyPosition()
    local localChar = LocalPlayer.Character
    local localRoot = localChar and (localChar:FindFirstChild("HumanoidRootPart") or localChar.PrimaryPart or localChar:FindFirstChild("Head"))
    if not localRoot then return nil end

    local origin = localRoot.Position
    local bestPos = nil
    local shortestDist = math.huge

    for _, entity in ipairs(getEligibleEnemies()) do
        local hum = entity:FindFirstChildOfClass("Humanoid") or entity:FindFirstChild("Humanoid")
        if hum and hum.Health > 0 then
            local targetPart = entity:FindFirstChild("HumanoidRootPart")
                or entity.PrimaryPart
                or entity:FindFirstChild("Head")
                or entity:FindFirstChildWhichIsA("BasePart")

            if targetPart then
                local dist = (targetPart.Position - origin).Magnitude
                if dist < shortestDist then
                    shortestDist = dist
                    bestPos = targetPart.Position
                end
            end
        end
    end

    return bestPos
end

task.spawn(function()
    while not scriptUnloaded do
        if isAutoTossActive then
            pcall(function()
                local tossTool = getTossTool()
                if tossTool and not isTossOnCooldown(tossTool) then
                    local useRemote = tossTool:FindFirstChild("Use")
                    local targetPos = getNearestEnemyPosition()
                    if useRemote and useRemote:IsA("RemoteEvent") and targetPos then
                        local args = {
                            makeVector(targetPos.X, targetPos.Y, targetPos.Z)
                        }
                        useRemote:FireServer(unpack(args))
                    end
                end
            end)
        end
        task.wait(0.2)
    end
end)

AutoTossSection:Toggle({
    Title = "Auto Toss",
    Value = false,
    Callback = function(state)
        isAutoTossActive = state
    end,
})

pcall(function()
    if AutoTossSection.Open then
        AutoTossSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Main -> TP Walk Section (9 studs / 0.5s for 4s)
-- --------------------------------------------------------
local TpWalkSection = Tabs.Main:Section({ Title = "TP Walk", Opened = true })

local isTpWalkActive = false
local tpWalkRunId = 0
local tpWalkToggleKey = Enum.KeyCode.CapsLock
local lastTpWalkKeybindChange = 0
local tpWalkToggle = nil

local function setTpWalkState(state)
    if isTpWalkActive == state then return end
    isTpWalkActive = state
    tpWalkRunId = tpWalkRunId + 1
    local currentRunId = tpWalkRunId

    if state then
        task.spawn(function()
            local startTime = tick()
            while not scriptUnloaded and isTpWalkActive and tpWalkRunId == currentRunId and (tick() - startTime) < 4 do
                pcall(function()
                    local char = LocalPlayer.Character
                    local hrp = char and char:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        hrp.CFrame = hrp.CFrame + (hrp.CFrame.LookVector * 9)
                    end
                end)
                task.wait(0.5)
            end

            -- Auto turn off after 4 seconds if this run is still the active one
            if not scriptUnloaded and isTpWalkActive and tpWalkRunId == currentRunId then
                isTpWalkActive = false
                if tpWalkToggle then
                    pcall(function()
                        if type(tpWalkToggle.Set) == "function" then
                            tpWalkToggle:Set(false)
                        elseif type(tpWalkToggle.SetValue) == "function" then
                            tpWalkToggle:SetValue(false)
                        end
                    end)
                end
            end
        end)
    end
end

tpWalkToggle = TpWalkSection:Toggle({
    Title = "TP Walk",
    Value = false,
    Callback = function(state)
        setTpWalkState(state)
    end,
})

pcall(function()
    TpWalkSection:Keybind({
        Title = "TP Walk Shortcut",
        Value = "CapsLock",
        Callback = function(key)
            local resolved = resolveKeyCode(key)
            if resolved and resolved ~= tpWalkToggleKey then
                tpWalkToggleKey = resolved
                lastTpWalkKeybindChange = tick()
            end
        end,
    })
end)

local function toggleTpWalkFromShortcut()
    local newState = not isTpWalkActive
    local previousState = isTpWalkActive
    if tpWalkToggle then
        pcall(function()
            if type(tpWalkToggle.Set) == "function" then
                tpWalkToggle:Set(newState)
            elseif type(tpWalkToggle.SetValue) == "function" then
                tpWalkToggle:SetValue(newState)
            end
        end)
    end
    if isTpWalkActive == previousState then
        setTpWalkState(newState)
    end
end

trackConnection(UserInputService.InputBegan:Connect(function(input)
    if scriptUnloaded then return end
    if UserInputService:GetFocusedTextBox() then return end
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    if tpWalkToggleKey and input.KeyCode == tpWalkToggleKey then
        task.defer(function()
            if tick() - lastTpWalkKeybindChange < 0.25 then return end
            toggleTpWalkFromShortcut()
        end)
    end
end))

pcall(function()
    if TpWalkSection.Open then
        TpWalkSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Main -> No Slow Heavy Machine Gun Section
-- --------------------------------------------------------
local NoSlowHmgSection = Tabs.Main:Section({ Title = "No Slow Heavy Machine Gun", Opened = true })

local isNoSlowHmgActive = false
local hmgSpeedApplied = false
local lastNormalWalkSpeed = 16
local hmgCharConns = {}

local function clearHmgCharConns()
    for _, conn in ipairs(hmgCharConns) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(hmgCharConns)
end

local function getLocalCharacter()
    if LocalPlayer.Character and LocalPlayer.Character.Parent then
        return LocalPlayer.Character
    end
    local charactersFolder = Workspace:FindFirstChild("Characters")
    if charactersFolder then
        return charactersFolder:FindFirstChild(LocalPlayer.Name)
    end
    return nil
end

local function syncNoSlowHmg()
    local char = getLocalCharacter()
    local hum = char and (char:FindFirstChildOfClass("Humanoid") or char:FindFirstChild("Humanoid"))
    if not hum then return end

    local hasHmg = char:FindFirstChild("Heavy Machine Gun") ~= nil

    if isNoSlowHmgActive and hasHmg then
        if hum.WalkSpeed ~= 26 then
            hum.WalkSpeed = 26
        end
        hmgSpeedApplied = true
    else
        if hmgSpeedApplied then
            hum.WalkSpeed = lastNormalWalkSpeed or 16
            hmgSpeedApplied = false
        elseif not hasHmg and hum.WalkSpeed ~= 26 then
            lastNormalWalkSpeed = hum.WalkSpeed
        end
    end
end

local function bindNoSlowHmgCharacter(char)
    clearHmgCharConns()
    if not char or scriptUnloaded then return end

    local function attachHumanoid(hum)
        if not hum then return end
        table.insert(hmgCharConns, hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
            if scriptUnloaded then return end
            if isNoSlowHmgActive and char:FindFirstChild("Heavy Machine Gun") ~= nil then
                if hum.WalkSpeed ~= 26 then
                    hum.WalkSpeed = 26
                end
                hmgSpeedApplied = true
            elseif char:FindFirstChild("Heavy Machine Gun") == nil and hum.WalkSpeed ~= 26 then
                lastNormalWalkSpeed = hum.WalkSpeed
            end
        end))
    end

    local existingHum = char:FindFirstChildOfClass("Humanoid") or char:FindFirstChild("Humanoid")
    if existingHum then
        attachHumanoid(existingHum)
    end

    table.insert(hmgCharConns, char.ChildAdded:Connect(function(child)
        if scriptUnloaded then return end
        if child:IsA("Humanoid") then
            attachHumanoid(child)
        end
        if child.Name == "Heavy Machine Gun" then
            syncNoSlowHmg()
        end
    end))

    table.insert(hmgCharConns, char.ChildRemoved:Connect(function(child)
        if scriptUnloaded then return end
        if child.Name == "Heavy Machine Gun" then
            syncNoSlowHmg()
        end
    end))

    syncNoSlowHmg()
end

local function disableNoSlowHmg()
    isNoSlowHmgActive = false
    syncNoSlowHmg()
    clearHmgCharConns()
end

do
    local initialChar = getLocalCharacter()
    if initialChar then
        bindNoSlowHmgCharacter(initialChar)
    end

    trackConnection(LocalPlayer.CharacterAdded:Connect(function(char)
        if not scriptUnloaded then
            hmgSpeedApplied = false
            bindNoSlowHmgCharacter(char)
        end
    end))

    local function hookCharactersForLocal(folder)
        trackConnection(folder.ChildAdded:Connect(function(child)
            if not scriptUnloaded and child.Name == LocalPlayer.Name then
                hmgSpeedApplied = false
                bindNoSlowHmgCharacter(child)
            end
        end))
    end

    local charsFolder = Workspace:FindFirstChild("Characters")
    if charsFolder then
        hookCharactersForLocal(charsFolder)
    end
    trackConnection(Workspace.ChildAdded:Connect(function(child)
        if child.Name == "Characters" then
            hookCharactersForLocal(child)
        end
    end))
end

NoSlowHmgSection:Toggle({
    Title = "No Slow Heavy Machine Gun",
    Value = false,
    Callback = function(state)
        isNoSlowHmgActive = state
        syncNoSlowHmg()
    end,
})

pcall(function()
    if NoSlowHmgSection.Open then
        NoSlowHmgSection:Open()
    end
end)

-- --------------------------------------------------------
-- Shared Combat Modules (Bullet & Hitbox)
-- --------------------------------------------------------
local BulletModule, HitboxModule
pcall(function()
    local modules = ReplicatedStorage:FindFirstChild("Modules")
    local combat = modules and modules:FindFirstChild("Combat")
    if combat then
        if combat:FindFirstChild("Bullet") then
            BulletModule = require(combat.Bullet)
        end
        if combat:FindFirstChild("Hitbox") then
            HitboxModule = require(combat.Hitbox)
        end
    end
end)

-- --------------------------------------------------------
-- Tab: Main -> Melee Aura Section (Any Melee Weapon, No Wall Check)
-- --------------------------------------------------------
local MeleeAuraSection = Tabs.Main:Section({ Title = "Melee Aura", Opened = true })

local isMeleeAuraActive = false
local meleeAuraRange = 25

local meleeStatusParagraph = MeleeAuraSection:Paragraph({
    Title = "Melee Status",
    Desc = "Melee Aura: Disabled  •  Range: 25 studs",
    Image = "solar:target-bold",
    ImageSize = 20,
})

local function updateMeleeStatus(weaponName)
    pcall(function()
        if weaponName then
            meleeStatusParagraph:SetDesc(string.format(
                "Melee Aura: %s  •  Weapon: %s  •  Range: %d studs",
                isMeleeAuraActive and "Enabled" or "Disabled",
                weaponName,
                meleeAuraRange
            ))
        else
            meleeStatusParagraph:SetDesc(string.format(
                "Melee Aura: %s  •  Range: %d studs",
                isMeleeAuraActive and "Enabled" or "Disabled",
                meleeAuraRange
            ))
        end
    end)
end

local function isMeleeWeaponTool(inst)
    return inst and inst:IsA("Tool") and inst:FindFirstChild("HitTargets") ~= nil and inst:FindFirstChild("Stats") ~= nil
end

local function getMeleeAuraWeapon()
    local seen = {}
    local charCandidates = {
        LocalPlayer.Character,
        Workspace:FindFirstChild("Characters") and Workspace.Characters:FindFirstChild(LocalPlayer.Name) or nil,
    }

    for _, char in ipairs(charCandidates) do
        if char and not seen[char] then
            seen[char] = true
            for _, child in ipairs(char:GetChildren()) do
                if isMeleeWeaponTool(child) then
                    return child, char
                end
            end
        end
    end

    local char = getLocalCharacter()
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if backpack then
        for _, child in ipairs(backpack:GetChildren()) do
            if isMeleeWeaponTool(child) then
                return child, char
            end
        end
    end

    return nil, char
end

local function getMeleeAuraTargets(maxRange, maxHit, attackerChar)
    local localRoot = attackerChar and (attackerChar:FindFirstChild("HumanoidRootPart") or attackerChar.PrimaryPart or attackerChar:FindFirstChild("Head"))
    if not localRoot then return {} end

    local origin = localRoot.Position
    local candidates = {}

    for _, entity in ipairs(getEligibleEnemies()) do
        if not entity:GetAttribute("Dead")
            and not entity:GetAttribute("Untouchable")
            and (entity:GetAttribute("ProjectedHealth") or 100) > 0
            and not (HitboxModule and attackerChar and HitboxModule.OnSameTeam(attackerChar, entity)) then
            local hum = entity:FindFirstChildOfClass("Humanoid") or entity:FindFirstChild("Humanoid") or entity:FindFirstChild("MockHumanoid")
            if hum and hum.Health > 0 then
                local targetPart = entity:FindFirstChild("HumanoidRootPart")
                    or entity.PrimaryPart
                    or entity:FindFirstChild("Torso")
                    or entity:FindFirstChild("Head")
                    or entity:FindFirstChildWhichIsA("BasePart")
                if targetPart and targetPart:IsA("BasePart") then
                    local dist = (targetPart.Position - origin).Magnitude
                    if dist <= maxRange then
                        table.insert(candidates, { model = entity, dist = dist })
                    end
                end
            end
        end
    end

    if #candidates == 0 then
        return {}
    end
    if #candidates > 1 then
        table.sort(candidates, function(a, b)
            return a.dist < b.dist
        end)
    end

    local targets = {}
    for _, cand in ipairs(candidates) do
        table.insert(targets, cand.model)
        if #targets >= maxHit then
            break
        end
    end
    return targets
end

task.spawn(function()
    while not scriptUnloaded do
        if isMeleeAuraActive then
            local waitTime = 0.25
            pcall(function()
                local weapon, char = getMeleeAuraWeapon()
                if not weapon or not char then return end

                local attrs = weapon.Stats:GetAttributes()
                if attrs.EnergyUse and (char:GetAttribute("AlienEnergy") or 0) < attrs.EnergyUse then
                    waitTime = 0.25
                    return
                end

                local maxHit = attrs.MaxHit or 3
                local targets = getMeleeAuraTargets(meleeAuraRange, maxHit, char)
                if #targets == 0 then
                    waitTime = 0.15
                    return
                end

                local atkSpeed = 1 + (char:GetAttribute("MeleeAttackSpeed") or 0)
                local windUp = (attrs.WindUp or 0.2) / atkSpeed
                local endlag = (attrs.Endlag or 0.4) / atkSpeed

                local swingRemote = weapon:FindFirstChild("Swing")
                local hitRemote = weapon:FindFirstChild("HitTargets")

                if swingRemote and swingRemote:IsA("RemoteEvent") then
                    swingRemote:FireServer()
                    if windUp > 0 then
                        task.wait(windUp)
                    end
                end

                if not scriptUnloaded and isMeleeAuraActive and hitRemote and hitRemote:IsA("RemoteEvent") then
                    local aliveTargets = {}
                    for _, m in ipairs(targets) do
                        if m and m.Parent and not m:GetAttribute("Dead") then
                            local hum = m:FindFirstChildOfClass("Humanoid") or m:FindFirstChild("Humanoid") or m:FindFirstChild("MockHumanoid")
                            if hum and hum.Health > 0 then
                                table.insert(aliveTargets, m)
                            end
                        end
                    end

                    if #aliveTargets > 0 then
                        hitRemote:FireServer(aliveTargets)
                    end
                end

                waitTime = math.max(0.05, endlag)
            end)
            task.wait(waitTime)
        else
            task.wait(0.2)
        end
    end
end)

MeleeAuraSection:Toggle({
    Title = "Melee Aura",
    Value = false,
    Callback = function(state)
        isMeleeAuraActive = state
        local weapon = getMeleeAuraWeapon()
        updateMeleeStatus(weapon and weapon.Name or nil)
    end,
})

MeleeAuraSection:Slider({
    Title = "Attack Range",
    Step = 1,
    Value = {
        Min = 5,
        Max = 60,
        Default = 25,
    },
    Callback = function(value)
        meleeAuraRange = value
        local weapon = getMeleeAuraWeapon()
        updateMeleeStatus(weapon and weapon.Name or nil)
    end,
})

pcall(function()
    if MeleeAuraSection.Open then
        MeleeAuraSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Main -> Auto Shoot Section (Wall-Check & Lightweight)
-- --------------------------------------------------------
local AutoShootSection = Tabs.Main:Section({ Title = "Auto Shoot", Opened = true })

local isAutoShootActive = false
local isAutoReloadActive = true
local autoShootRange = 120
local autoShootCounters = {}

local shootWallParams = RaycastParams.new()
shootWallParams.FilterType = Enum.RaycastFilterType.Include
shootWallParams.RespectCanCollide = true
shootWallParams.CollisionGroup = "Default"

local function refreshShootWallFilter()
    local list = {}
    local map = Workspace:FindFirstChild("Map")
    local structures = Workspace:FindFirstChild("Structures")
    if map then table.insert(list, map) end
    if structures then table.insert(list, structures) end
    shootWallParams.FilterDescendantsInstances = list
end
refreshShootWallFilter()

local function hasShootLineOfSight(origin, targetPos, targetModel)
    if #shootWallParams.FilterDescendantsInstances == 0 then
        refreshShootWallFilter()
    end
    local offset = targetPos - origin
    if offset.Magnitude <= 0.1 then
        return true
    end
    local hit = Workspace:Raycast(origin, offset, shootWallParams)
    if not hit then
        return true
    end
    local inst = hit.Instance
    if not inst or inst:IsDescendantOf(targetModel) or inst:GetAttribute("BulletUncollidable") then
        return true
    end
    local ancestorModel = inst:FindFirstAncestorOfClass("Model")
    if ancestorModel and ancestorModel.Name == "Forcefield" then
        return true
    end
    return false
end

local function getEquippedShootGun()
    local seen = {}
    local candidates = {
        LocalPlayer.Character,
        Workspace:FindFirstChild("Characters") and Workspace.Characters:FindFirstChild(LocalPlayer.Name) or nil,
    }
    for _, char in ipairs(candidates) do
        if char and not seen[char] then
            seen[char] = true
            for _, child in ipairs(char:GetChildren()) do
                if child:IsA("Tool") and child:FindFirstChild("Shoot") and child:FindFirstChild("Stats") then
                    return child, char
                end
            end
        end
    end
    return nil, getLocalCharacter()
end

local function getNearestVisibleShootTarget(maxRange, attackerChar, origin)
    if not origin then return nil, nil end
    local candidates = {}

    for _, entity in ipairs(getEligibleEnemies()) do
        if not entity:GetAttribute("Dead")
            and (entity:GetAttribute("ProjectedHealth") or 100) > 0
            and not (HitboxModule and attackerChar and HitboxModule.OnSameTeam(attackerChar, entity)) then
            local hum = entity:FindFirstChildOfClass("Humanoid") or entity:FindFirstChild("Humanoid") or entity:FindFirstChild("MockHumanoid")
            if hum and hum.Health > 0 then
                local part = entity:FindFirstChild("Head")
                    or entity:FindFirstChild("Torso")
                    or entity:FindFirstChild("HumanoidRootPart")
                    or entity.PrimaryPart
                    or entity:FindFirstChildWhichIsA("BasePart")
                if part and part:IsA("BasePart") then
                    local dist = (part.Position - origin).Magnitude
                    if dist <= maxRange then
                        table.insert(candidates, { model = entity, part = part, dist = dist })
                    end
                end
            end
        end
    end

    if #candidates == 0 then
        return nil, nil
    end
    if #candidates > 1 then
        table.sort(candidates, function(a, b)
            return a.dist < b.dist
        end)
    end

    for _, cand in ipairs(candidates) do
        if hasShootLineOfSight(origin, cand.part.Position, cand.model) then
            return cand.model, cand.part
        end
    end
    return nil, nil
end

local function runAutoShootTick()
    if not BulletModule then return 0.5 end
    local gun, char = getEquippedShootGun()
    if not char or not gun then
        return 0.25
    end

    local shootRemote = gun:FindFirstChild("Shoot")
    local statsObj = gun:FindFirstChild("Stats")
    if not shootRemote or not shootRemote:IsA("RemoteEvent") or not statsObj then
        return 0.25
    end

    local attrs = statsObj:GetAttributes()
    if attrs.Projectile then
        return 0.3
    end

    local charAttrs = char:GetAttributes()
    local ammo = gun:GetAttribute("Ammo") or 0
    if ammo <= 0 then
        local reloadRemote = gun:FindFirstChild("Reload")
        if isAutoReloadActive and reloadRemote and reloadRemote:IsA("RemoteFunction") then
            local syncAmmo = gun:FindFirstChild("SyncAmmo")
            if syncAmmo and syncAmmo:IsA("RemoteEvent") then
                pcall(function() syncAmmo:FireServer() end)
            end
            local ok, newAmmo = pcall(function()
                return reloadRemote:InvokeServer()
            end)
            if ok and type(newAmmo) == "number" and newAmmo > 0 then
                gun:SetAttribute("Ammo", newAmmo)
                return 0.05
            end
            return 0.35
        end
        return 0.3
    end

    local barrel = gun:FindFirstChild("Barrel")
    local handle = gun:FindFirstChild("Handle")
    local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
    local origin = (barrel and barrel:IsA("Attachment") and barrel.WorldPosition)
        or (handle and handle:IsA("BasePart") and handle.Position)
        or (root and root.Position)
    if not origin then
        return 0.2
    end

    local maxSearchRange = math.min(autoShootRange, attrs.BulletRange or autoShootRange)
    local targetModel, targetPart = getNearestVisibleShootTarget(maxSearchRange, char, origin)
    if not targetModel or not targetPart then
        return 0.2
    end

    local pellets = attrs.Pellets or 1
    local shotPayload = {}
    local hitCount = 0

    for j = 1, pellets do
        local hitData, rayResult, _, effectResults = BulletModule.BulletHitscan(
            origin,
            targetPart.Position,
            {
                Attacker = char,
                Penetration = (attrs.Penetration or 0) + (charAttrs.GunPenetration or 0),
                HitAllies = attrs.Healing ~= nil,
                Radius = attrs.BulletRadius or 0,
                Range = attrs.BulletRange or 1000,
                RicochetMax = charAttrs.RicochetMax,
                RicochetChance = charAttrs.RicochetChance,
            }
        )

        hitCount += #hitData
        shotPayload[j] = {
            Target = (rayResult and rayResult.Position) or targetPart.Position,
            HitData = hitData,
            EffectResults = effectResults,
        }

        for _, fx in ipairs(effectResults) do
            fx.RayResult = nil
        end
    end

    if hitCount > 0 then
        autoShootCounters[gun] = (autoShootCounters[gun] or 0) + 1
        gun:SetAttribute("Ammo", math.max(0, ammo - 1))
        shootRemote:FireServer(origin, shotPayload, 0, autoShootCounters[gun])
    else
        return 0.15
    end

    local fireRate = (attrs.FireRate or 300) * (1 + (charAttrs.FireRate or 0))
    return math.max(0.06, 60 / fireRate)
end

task.spawn(function()
    while not scriptUnloaded do
        if isAutoShootActive then
            local waitTime = 0.2
            local ok, res = pcall(runAutoShootTick)
            if ok and type(res) == "number" then
                waitTime = res
            end
            task.wait(waitTime)
        else
            task.wait(0.25)
        end
    end
end)

AutoShootSection:Toggle({
    Title = "Auto Shoot",
    Value = false,
    Callback = function(state)
        isAutoShootActive = state
    end,
})

AutoShootSection:Toggle({
    Title = "Auto Reload",
    Value = true,
    Callback = function(state)
        isAutoReloadActive = state
    end,
})

AutoShootSection:Slider({
    Title = "Attack Range",
    Step = 5,
    Value = {
        Min = 10,
        Max = 300,
        Default = 120,
    },
    Callback = function(value)
        autoShootRange = value
    end,
})

pcall(function()
    if AutoShootSection.Open then
        AutoShootSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: ESP (Fuel ESP Section)
-- --------------------------------------------------------
local FuelESPSection = Tabs.ESP:Section({ Title = "Fuel ESP", Opened = true })

local isFuelEspActive = false
local selectedFuels = {
    ["Fuel"] = true,
    ["Refined Fuel"] = true,
    ["Nuclear Fuel"] = true,
}

local function updateSelectedFuels(options)
    if type(options) == "table" then
        selectedFuels["Fuel"] = false
        selectedFuels["Refined Fuel"] = false
        selectedFuels["Nuclear Fuel"] = false

        for key, val in pairs(options) do
            local itemStr = ""
            if type(val) == "string" then
                itemStr = val
            elseif type(val) == "table" and (val.Title or val.Name) then
                itemStr = val.Title or val.Name
            elseif type(val) == "boolean" and val == true then
                itemStr = tostring(key)
            else
                itemStr = tostring(val)
            end

            if string.find(itemStr, "Nuclear") then
                selectedFuels["Nuclear Fuel"] = true
            elseif string.find(itemStr, "Refined") then
                selectedFuels["Refined Fuel"] = true
            elseif string.find(itemStr, "Fuel") then
                selectedFuels["Fuel"] = true
            end
        end
    elseif type(options) == "string" then
        selectedFuels["Fuel"] = (string.find(options, "Fuel") ~= nil and string.find(options, "Refined") == nil and string.find(options, "Nuclear") == nil)
        selectedFuels["Refined Fuel"] = string.find(options, "Refined") ~= nil
        selectedFuels["Nuclear Fuel"] = string.find(options, "Nuclear") ~= nil
    end

    if not selectedFuels["Fuel"] and not selectedFuels["Refined Fuel"] and not selectedFuels["Nuclear Fuel"] then
        selectedFuels["Fuel"] = true
        selectedFuels["Refined Fuel"] = true
        selectedFuels["Nuclear Fuel"] = true
    end
end

local function getFuelType(item)
    if not item then return nil end
    local name = string.lower(item.Name or "")

    if string.find(name, "nuclear") then
        return "Nuclear Fuel"
    elseif string.find(name, "refined") then
        return "Refined Fuel"
    elseif string.find(name, "fuel") or string.find(name, "gas") or string.find(name, "canister") then
        return "Fuel"
    end

    local attr = item:GetAttribute("ItemName") or item:GetAttribute("Type") or item:GetAttribute("Name")
    if attr then
        local attrLower = string.lower(tostring(attr))
        if string.find(attrLower, "nuclear") then
            return "Nuclear Fuel"
        elseif string.find(attrLower, "refined") then
            return "Refined Fuel"
        elseif string.find(attrLower, "fuel") or string.find(attrLower, "gas") then
            return "Fuel"
        end
    end

    local valObj = item:FindFirstChild("ItemName") or item:FindFirstChild("Type")
    if valObj and valObj:IsA("ValueBase") then
        local valLower = string.lower(tostring(valObj.Value))
        if string.find(valLower, "nuclear") then
            return "Nuclear Fuel"
        elseif string.find(valLower, "refined") then
            return "Refined Fuel"
        elseif string.find(valLower, "fuel") or string.find(valLower, "gas") then
            return "Fuel"
        end
    end

    return nil
end

local function isCurrentFuelSelected(fuelType)
    return selectedFuels[fuelType] == true
end

local function applyFuelHighlight(item, fuelType)
    local fuelColor = (fuelType == "Nuclear Fuel" and Color3.fromRGB(50, 255, 75))
        or (fuelType == "Refined Fuel" and Color3.fromRGB(45, 140, 255))
        or Color3.fromRGB(255, 45, 45)

    local hl = item:FindFirstChild("SypherFuelHighlight")
    if not hl or not hl:IsA("Highlight") then
        if hl then hl:Destroy() end
        hl = Instance.new("Highlight")
        hl.Name = "SypherFuelHighlight"
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.4
        hl.OutlineTransparency = 0
        hl.Adornee = item
        hl.Parent = item
    end
    hl.FillColor = fuelColor

    local adorneePart = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart")
    if adorneePart then
        local tag = item:FindFirstChild("SypherFuelTag")
        if not tag or not tag:IsA("BillboardGui") then
            if tag then tag:Destroy() end
            tag = Instance.new("BillboardGui")
            tag.Name = "SypherFuelTag"
            tag.Adornee = adorneePart
            tag.Size = UDim2.new(0, 130, 0, 30)
            tag.StudsOffset = Vector3.new(0, 1.8, 0)
            tag.AlwaysOnTop = true
            tag.MaxDistance = 1500

            local lbl = Instance.new("TextLabel")
            lbl.Name = "FuelLabel"
            lbl.Size = UDim2.new(1, 0, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.TextStrokeTransparency = 0.2
            lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 12
            lbl.Parent = tag

            tag.Parent = item
        end

        local lbl = tag:FindFirstChild("FuelLabel")
        if lbl then
            lbl.TextColor3 = fuelColor
            lbl.Text = "[" .. fuelType .. "]"
        end
    end
end

local function removeFuelHighlight(item)
    local hl = item:FindFirstChild("SypherFuelHighlight")
    if hl then hl:Destroy() end
    local tag = item:FindFirstChild("SypherFuelTag")
    if tag then tag:Destroy() end
end

local function cleanupAllFuelEsp()
    local dropped = Workspace:FindFirstChild("DroppedItems")
    if dropped then
        for _, item in ipairs(dropped:GetChildren()) do
            removeFuelHighlight(item)
        end
    end
end

local function updateAllFuelEsp()
    local dropped = Workspace:FindFirstChild("DroppedItems")
    if not dropped then return end

    if not isFuelEspActive then
        cleanupAllFuelEsp()
        return
    end

    for _, item in ipairs(dropped:GetChildren()) do
        local fuelType = getFuelType(item)
        if fuelType then
            if isCurrentFuelSelected(fuelType) then
                applyFuelHighlight(item, fuelType)
            else
                removeFuelHighlight(item)
            end
        end
    end
end

pcall(function()
    local function hookDroppedFolder(folder)
        trackConnection(folder.ChildAdded:Connect(function(child)
            if not scriptUnloaded and isFuelEspActive then
                task.wait(0.1)
                local fuelType = getFuelType(child)
                if fuelType and isCurrentFuelSelected(fuelType) then
                    applyFuelHighlight(child, fuelType)
                end
            end
        end))
    end

    local dropped = Workspace:FindFirstChild("DroppedItems")
    if dropped then
        hookDroppedFolder(dropped)
    end
    trackConnection(Workspace.ChildAdded:Connect(function(child)
        if child.Name == "DroppedItems" then
            hookDroppedFolder(child)
        end
    end))
end)

task.spawn(function()
    while not scriptUnloaded do
        if isFuelEspActive then
            pcall(updateAllFuelEsp)
        end
        task.wait(1.5)
    end
end)

FuelESPSection:Toggle({
    Title = "FUEL ESP",
    Value = false,
    Callback = function(state)
        isFuelEspActive = state
        if state then
            updateAllFuelEsp()
        else
            cleanupAllFuelEsp()
        end
    end,
})

FuelESPSection:Dropdown({
    Title = "Select Fuel",
    Values = {
        "Fuel [Red]",
        "Refined Fuel [Blue]",
        "Nuclear Fuel [Green]",
    },
    Value = {
        "Fuel [Red]",
        "Refined Fuel [Blue]",
        "Nuclear Fuel [Green]",
    },
    AllowNone = false,
    Multi = true,
    Callback = function(selectedOptions)
        updateSelectedFuels(selectedOptions)
        if isFuelEspActive then
            updateAllFuelEsp()
        end
    end,
})

pcall(function()
    if FuelESPSection.Open then
        FuelESPSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: ESP (Crates ESP Section - workspace.Map.Crates)
-- --------------------------------------------------------
local CratesESPSection = Tabs.ESP:Section({ Title = "Crates ESP", Opened = true })

local isCratesEspActive = false

local function getCratesFolder()
    local map = Workspace:FindFirstChild("Map")
    if not map then return nil end
    return map:FindFirstChild("Crates")
end

local function applyCrateHighlight(crate)
    if not crate then return end
    local crateColor = Color3.fromRGB(255, 195, 50)

    local hl = crate:FindFirstChild("SypherCrateHighlight")
    if not hl or not hl:IsA("Highlight") then
        if hl then hl:Destroy() end
        hl = Instance.new("Highlight")
        hl.Name = "SypherCrateHighlight"
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.FillColor = crateColor
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = 0.45
        hl.OutlineTransparency = 0
        hl.Adornee = crate
        hl.Parent = crate
    end

    local adorneePart = crate:IsA("BasePart") and crate or crate:FindFirstChildWhichIsA("BasePart")
    if adorneePart then
        local tag = crate:FindFirstChild("SypherCrateTag")
        if not tag or not tag:IsA("BillboardGui") then
            if tag then tag:Destroy() end
            tag = Instance.new("BillboardGui")
            tag.Name = "SypherCrateTag"
            tag.Adornee = adorneePart
            tag.Size = UDim2.new(0, 150, 0, 30)
            tag.StudsOffset = Vector3.new(0, 2.2, 0)
            tag.AlwaysOnTop = true
            tag.MaxDistance = 1500

            local lbl = Instance.new("TextLabel")
            lbl.Name = "CrateLabel"
            lbl.Size = UDim2.new(1, 0, 1, 0)
            lbl.BackgroundTransparency = 1
            lbl.TextColor3 = crateColor
            lbl.TextStrokeTransparency = 0.2
            lbl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
            lbl.Font = Enum.Font.GothamBold
            lbl.TextSize = 12
            lbl.Parent = tag

            tag.Parent = crate
        end

        local lbl = tag:FindFirstChild("CrateLabel")
        if lbl then
            lbl.Text = "[" .. tostring(crate.Name) .. "]"
        end
    end
end

local function removeCrateHighlight(crate)
    if not crate then return end
    local hl = crate:FindFirstChild("SypherCrateHighlight")
    if hl then hl:Destroy() end
    local tag = crate:FindFirstChild("SypherCrateTag")
    if tag then tag:Destroy() end
end

local function cleanupAllCratesEsp()
    local cratesFolder = getCratesFolder()
    if cratesFolder then
        for _, crate in ipairs(cratesFolder:GetChildren()) do
            removeCrateHighlight(crate)
        end
    end
end

local function updateAllCratesEsp()
    local cratesFolder = getCratesFolder()
    if not cratesFolder then return end

    if not isCratesEspActive then
        cleanupAllCratesEsp()
        return
    end

    for _, crate in ipairs(cratesFolder:GetChildren()) do
        applyCrateHighlight(crate)
    end
end

pcall(function()
    local function hookCratesFolder(folder)
        trackConnection(folder.ChildAdded:Connect(function(crate)
            if not scriptUnloaded and isCratesEspActive then
                task.wait(0.1)
                applyCrateHighlight(crate)
            end
        end))
    end

    local function hookMapFolder(mapFolder)
        local crates = mapFolder:FindFirstChild("Crates")
        if crates then
            hookCratesFolder(crates)
        end
        trackConnection(mapFolder.ChildAdded:Connect(function(child)
            if child.Name == "Crates" then
                hookCratesFolder(child)
                if not scriptUnloaded and isCratesEspActive then
                    updateAllCratesEsp()
                end
            end
        end))
    end

    local map = Workspace:FindFirstChild("Map")
    if map then
        hookMapFolder(map)
    end
    trackConnection(Workspace.ChildAdded:Connect(function(child)
        if child.Name == "Map" then
            hookMapFolder(child)
        end
    end))
end)

task.spawn(function()
    while not scriptUnloaded do
        if isCratesEspActive then
            pcall(updateAllCratesEsp)
        end
        task.wait(1.5)
    end
end)

CratesESPSection:Toggle({
    Title = "Crates ESP",
    Value = false,
    Callback = function(state)
        isCratesEspActive = state
        if state then
            updateAllCratesEsp()
        else
            cleanupAllCratesEsp()
        end
    end,
})

pcall(function()
    if CratesESPSection.Open then
        CratesESPSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Player (Movement & Interaction Mods)
-- --------------------------------------------------------
local PlayerTabSection = Tabs.Player:Section({ Title = "Movement & Interaction", Opened = true })

local playerStatusParagraph = PlayerTabSection:Paragraph({
    Title = "Player Status",
    Desc = "Infinite Jump: Disabled  •  Instant Use: Disabled",
    Image = "solar:user-bold",
    ImageSize = 20,
})

local isInfJumpActive = false
local isInstantUseActive = false

local function updatePlayerStatus()
    pcall(function()
        playerStatusParagraph:SetDesc(string.format(
            "Infinite Jump: %s  •  Instant Use: %s",
            isInfJumpActive and "Enabled" or "Disabled",
            isInstantUseActive and "Enabled" or "Disabled"
        ))
    end)
end

local infJumpConn = nil
local infJumpDebounce = false

local function enableInfJump()
    if infJumpConn then
        infJumpConn:Disconnect()
        infJumpConn = nil
    end
    infJumpDebounce = false
    infJumpConn = UserInputService.JumpRequest:Connect(function()
        if not infJumpDebounce then
            infJumpDebounce = true
            local char = LocalPlayer.Character
            if char then
                local hum = char:FindFirstChildWhichIsA("Humanoid")
                if hum then
                    hum:ChangeState(Enum.HumanoidStateType.Jumping)
                end
            end
            task.wait()
            infJumpDebounce = false
        end
    end)
end

local function disableInfJump()
    if infJumpConn then
        infJumpConn:Disconnect()
        infJumpConn = nil
    end
    infJumpDebounce = false
end

local PromptButtonHoldBegan = nil
local promptHoldCache = {}
local promptAddedConn = nil

local function enableInstantUse()
    if PromptButtonHoldBegan ~= nil then
        PromptButtonHoldBegan:Disconnect()
        PromptButtonHoldBegan = nil
    end
    if promptAddedConn ~= nil then
        promptAddedConn:Disconnect()
        promptAddedConn = nil
    end

    if fireproximityprompt then
        task.wait(0.1)
        PromptButtonHoldBegan = ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt)
            pcall(function()
                fireproximityprompt(prompt)
            end)
        end)
    else
        for _, prompt in ipairs(Workspace:GetDescendants()) do
            if prompt:IsA("ProximityPrompt") then
                if promptHoldCache[prompt] == nil then
                    promptHoldCache[prompt] = prompt.HoldDuration
                end
                prompt.HoldDuration = 0
            end
        end
        promptAddedConn = Workspace.DescendantAdded:Connect(function(descendant)
            if descendant:IsA("ProximityPrompt") then
                if promptHoldCache[descendant] == nil then
                    promptHoldCache[descendant] = descendant.HoldDuration
                end
                descendant.HoldDuration = 0
            end
        end)
    end
end

local function disableInstantUse()
    if PromptButtonHoldBegan ~= nil then
        PromptButtonHoldBegan:Disconnect()
        PromptButtonHoldBegan = nil
    end
    if promptAddedConn ~= nil then
        promptAddedConn:Disconnect()
        promptAddedConn = nil
    end
    for prompt, originalDuration in pairs(promptHoldCache) do
        pcall(function()
            if prompt and prompt.Parent then
                prompt.HoldDuration = originalDuration
            end
        end)
    end
    table.clear(promptHoldCache)
end

PlayerTabSection:Toggle({
    Title = "Infinite Jump",
    Value = false,
    Callback = function(state)
        isInfJumpActive = state
        updatePlayerStatus()
        if state then
            enableInfJump()
        else
            disableInfJump()
        end
    end,
})

PlayerTabSection:Toggle({
    Title = "Instant Use",
    Value = false,
    Callback = function(state)
        isInstantUseActive = state
        updatePlayerStatus()
        if state then
            enableInstantUse()
        else
            disableInstantUse()
        end
    end,
})

pcall(function()
    if PlayerTabSection.Open then
        PlayerTabSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Miscellaneous (Anti-AFK & Server Utilities)
-- --------------------------------------------------------
local MiscSection = Tabs.Misc:Section({ Title = "Utilities", Opened = true })

local antiAfkConn = nil
local isAntiAfkActive = false

local function enableAntiAfk()
    if isAntiAfkActive and antiAfkConn then
        return
    end

    isAntiAfkActive = true

    local GC = getconnections or get_signal_cons
    if GC then
        pcall(function()
            for _, conn in pairs(GC(LocalPlayer.Idled)) do
                if conn["Disable"] then
                    conn["Disable"](conn)
                elseif conn["Disconnect"] then
                    conn["Disconnect"](conn)
                end
            end
        end)
    end

    local VirtualUser = cloneref(game:GetService("VirtualUser"))
    antiAfkConn = LocalPlayer.Idled:Connect(function()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end)
end

local function disableAntiAfk()
    if antiAfkConn then
        pcall(function() antiAfkConn:Disconnect() end)
        antiAfkConn = nil
    end
    isAntiAfkActive = false
end

local antiAfkToggleRef = nil

antiAfkToggleRef = MiscSection:Toggle({
    Title = "Anti-AFK",
    Value = false,
    Callback = function(state)
        if state then
            enableAntiAfk()
        else
            disableAntiAfk()
        end
    end,
})

MiscSection:Button({
    Title = "Activate Anti-AFK",
    Icon = "solar:shield-check-bold",
    Callback = function()
        enableAntiAfk()
        pcall(function()
            if antiAfkToggleRef and antiAfkToggleRef.Set then
                antiAfkToggleRef:Set(true)
            end
        end)
    end,
})

local originalBrightness = Lighting.Brightness
local originalClockTime = Lighting.ClockTime
local originalFogEnd = Lighting.FogEnd
local originalGlobalShadows = Lighting.GlobalShadows
local isFullbrightActive = false

local function setFullbright(state)
    isFullbrightActive = state
    pcall(function()
        if state then
            Lighting.Brightness = 2
            Lighting.ClockTime = 14
            Lighting.FogEnd = 100000
            Lighting.GlobalShadows = false
        else
            Lighting.Brightness = originalBrightness
            Lighting.ClockTime = originalClockTime
            Lighting.FogEnd = originalFogEnd
            Lighting.GlobalShadows = originalGlobalShadows
        end
    end)
end

MiscSection:Toggle({
    Title = "Fullbright / Clear Night Vision",
    Value = false,
    Callback = function(state)
        setFullbright(state)
    end,
})

MiscSection:Button({
    Title = "Rejoin Current Server",
    Icon = "solar:refresh-bold",
    Callback = function()
        local TeleportService = cloneref(game:GetService("TeleportService"))
        if #Players:GetPlayers() <= 1 then
            LocalPlayer:Kick("\nRejoining...")
            task.wait()
            TeleportService:Teleport(game.PlaceId, LocalPlayer)
        else
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer)
        end
    end,
})

MiscSection:Button({
    Title = "Server Hop",
    Icon = "solar:transfer-horizontal-bold",
    Callback = function()
        task.spawn(function()
            local HttpService = cloneref(game:GetService("HttpService"))
            local TeleportService = cloneref(game:GetService("TeleportService"))
            local requestFunc = request or http_request or (syn and syn.request) or (http and http.request)
            if not requestFunc then return end

            local success, res = pcall(function()
                return requestFunc({
                    Url = string.format("https://games.roblox.com/v1/games/%s/servers/Public?sortOrder=Asc&limit=100", tostring(game.PlaceId)),
                    Method = "GET"
                })
            end)
            if success and res and res.Body then
                local decodeOk, data = pcall(function()
                    return HttpService:JSONDecode(res.Body)
                end)
                if decodeOk and data and data.data then
                    for _, srv in ipairs(data.data) do
                        if srv.id ~= game.JobId and srv.playing < srv.maxPlayers then
                            TeleportService:TeleportToPlaceInstance(game.PlaceId, srv.id, LocalPlayer)
                            break
                        end
                    end
                end
            end
        end)
    end,
})

pcall(function()
    if MiscSection.Open then
        MiscSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Settings
-- --------------------------------------------------------
local KeybindSection = Tabs.Settings:Section({ Title = "UI Keybinds & Window Controls", Opened = true })

KeybindSection:Keybind({
    Title = "Toggle UI Keybind",
    Value = "RightShift",
    Callback = function(key)
        local resolved = resolveKeyCode(key)
        if not resolved then return end
        pcall(function()
            Window:SetToggleKey(resolved)
        end)
    end,
})

KeybindSection:Button({
    Title = "Minimize Window",
    Icon = "solar:minimize-square-bold",
    Callback = function()
        Window:Close()
    end,
})

KeybindSection:Button({
    Title = "Unload / Destroy UI",
    Color = Color3.fromHex("#EF4F1D"),
    Icon = "solar:trash-bin-trash-bold",
    Callback = function()
        scriptUnloaded = true
        isHitboxExpanderActive = false
        isAutoTossActive = false
        isMeleeAuraActive = false
        isAutoShootActive = false
        isTpWalkActive = false
        isFuelEspActive = false
        isCratesEspActive = false

        for _, conn in ipairs(managedConnections) do
            pcall(function() conn:Disconnect() end)
        end
        table.clear(managedConnections)

        pcall(disableNoSlowHmg)
        pcall(disableInfJump)
        pcall(disableInstantUse)
        pcall(disableAntiAfk)
        pcall(function() setFullbright(false) end)
        pcall(cleanupAllFuelEsp)
        pcall(cleanupAllCratesEsp)
        pcall(restoreAllHitboxes)
        pcall(function() Window:Destroy() end)
    end,
})

pcall(function()
    if KeybindSection.Open then
        KeybindSection:Open()
    end
end)

pcall(function()
    Tabs.Main:Select()
end)
