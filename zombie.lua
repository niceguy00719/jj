--[[
    Sypher Hub • Zombie Edition
    - Powered by WindUI
    - Native WindUI minimize support for PC & Mobile
    - Minimizes via [-] topbar button or [RightShift] / [Keybind]
    - Features:
        * Info: Session stats (FPS, Ping, Players, Server Time)
        * Main: Head Hitbox Expander & Visualizer, Auto Toss, TP Walk, No Slow Heavy Machine Gun, Melee Aura, Auto Shoot
        * Pick Up: Auto Pickup Item (Ammo, Food, Refuel, Medical, Tools)
        * Store: Auto Store Backpack (Resources, Fuel, Food, Ammo)
        * ESP: Fuel ESP (workspace.DroppedItems), Crates ESP (workspace.Map.Crates)
        * Player: Infinite Jump, Instant Use Proximity Prompts
        * Misc: Infinite Yield Anti-AFK, Fullbright, Rejoin, Server Hop
        * Settings: Keybinds, Config Manager (Create/Save/Load/AutoLoad), Theme Selector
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
        if child.Name:match("^WindUI_FloatingLogo_") or child.Name == "SypherHub_QuickButtons" then
            child:Destroy()
        end
    end
    if gethui then
        for _, child in ipairs(gethui():GetChildren()) do
            if child.Name == "SypherHub_QuickButtons" then
                child:Destroy()
            end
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

-- Register custom image-backed theme (matched to Bocchi sakura pink + sky-cyan + gold cube palette) and set Rose as default
pcall(function()
    if WindUI.AddTheme then
        WindUI:AddTheme({
            Name = "Bocchi",
            Accent = Color3.fromHex("#F48FB1"),       -- Sakura pink hair / tracksuit
            Primary = Color3.fromHex("#63C5F2"),      -- Sky-cyan hair cube & eyes
            Dialog = Color3.fromHex("#332131"),       -- Soft plum-berry glass
            Text = Color3.fromHex("#FFF4F7"),         -- Crisp blush white
            Placeholder = Color3.fromHex("#E69DB6"),  -- Soft pastel pink hint text
            Background = Color3.fromHex("#1F1520"),   -- Warm dark berry base for contrast behind artwork
            Button = Color3.fromHex("#F06292"),       -- Vibrant sakura pink buttons
            Toggle = Color3.fromHex("#F48FB1"),       -- Sakura pink active toggles
            Icon = Color3.fromHex("#7BD3F7"),         -- Sky-cyan icons
            Slider = Color3.fromHex("#63C5F2"),       -- Sky-cyan slider bar
            SliderThumb = Color3.fromHex("#F7D454"),  -- Golden-yellow hair cube thumb
            Checkbox = Color3.fromHex("#63C5F2"),     -- Sky-cyan checkboxes
            ElementBackground = Color3.fromHex("#362232"),
            ElementBackgroundTransparency = 0.35,
            SectionBox = Color3.fromHex("#F9B8CB"),
            SectionBoxBorder = Color3.fromHex("#F9B8CB"),
            SectionBoxBorderTransparency = 0.7,
            TabBorder = Color3.fromHex("#7BD3F7"),
            TabBackgroundActiveTransparency = 0.82,
        })
    end
    if WindUI.SetTheme then
        WindUI:SetTheme("Rose")
    end
end)

-- ========================================================
-- 2. Create WindUI Window with Native OpenButton & Topbar
-- ========================================================
local Window = WindUI:CreateWindow({
    Title = "Sypher Hub • Zombie",
    Author = "Sypher Hub",
    Folder = "SypherHub_Zombie",
    Icon = "solar:danger-triangle-bold",
    Background = "",
    BackgroundImageTransparency = 1,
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

local setQuickButtonsVisible = nil

Window:OnClose(function()
    task.spawn(function()
        task.wait(0.42)
        if not scriptUnloaded and Window.Closed then
            if Window.OpenButtonMain and Window.IsOpenButtonEnabled ~= false then
                pcall(function()
                    Window.OpenButtonMain:Visible(true)
                end)
            end
            if setQuickButtonsVisible then
                pcall(setQuickButtonsVisible, true)
            end
        end
    end)
end)

Window:OnOpen(function()
    pcall(function()
        if Window.OpenButtonMain then
            Window.OpenButtonMain:Visible(false)
        end
    end)
    if setQuickButtonsVisible then
        pcall(setQuickButtonsVisible, false)
    end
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
    PickUp = MainSection:Tab({
        Title = "Pick Up",
        Icon = "solar:box-bold",
    }),
    Store = MainSection:Tab({
        Title = "Store",
        Icon = "solar:bag-bold",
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
    Flag = "HitboxSize",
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
    Flag = "HeadHitboxExpander",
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
        Flag = "HeadHitboxShortcut",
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
    Flag = "AutoToss",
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
    Flag = "TpWalk",
    Value = false,
    Callback = function(state)
        setTpWalkState(state)
    end,
})

pcall(function()
    TpWalkSection:Keybind({
        Title = "TP Walk Shortcut",
        Flag = "TpWalkShortcut",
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
    Flag = "NoSlowHmg",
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

-- Safely reads health for both Humanoid NPCs and MockHumanoid (Configuration) targets
local function getEntityHealth(entity)
    if not entity or not entity.Parent then
        return 0
    end
    local hum = entity:FindFirstChildOfClass("Humanoid") or entity:FindFirstChild("Humanoid")
    if hum and hum:IsA("Humanoid") then
        return hum.Health
    end
    local mockHum = entity:FindFirstChild("MockHumanoid")
    if mockHum then
        local attrHp = mockHum:GetAttribute("Health")
        if type(attrHp) == "number" then
            return attrHp
        end
        if mockHum:IsA("Humanoid") then
            return mockHum.Health
        end
        local hpVal = mockHum:FindFirstChild("Health")
        if hpVal and (hpVal:IsA("NumberValue") or hpVal:IsA("IntValue")) then
            return hpVal.Value
        end
    end
    return 0
end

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
            if getEntityHealth(entity) > 0 then
                local targetPart = entity:FindFirstChild("HumanoidRootPart")
                    or entity.PrimaryPart
                    or entity:FindFirstChild("Torso")
                    or entity:FindFirstChild("Head")
                    or entity:FindFirstChildWhichIsA("BasePart")
                    or entity:FindFirstChildWhichIsA("BasePart", true)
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
                        if m and m.Parent and not m:GetAttribute("Dead") and getEntityHealth(m) > 0 then
                            table.insert(aliveTargets, m)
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
    Flag = "MeleeAura",
    Value = false,
    Callback = function(state)
        isMeleeAuraActive = state
        local weapon = getMeleeAuraWeapon()
        updateMeleeStatus(weapon and weapon.Name or nil)
    end,
})

MeleeAuraSection:Slider({
    Title = "Attack Range",
    Flag = "MeleeAuraRange",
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
            if getEntityHealth(entity) > 0 then
                local part = entity:FindFirstChild("Head")
                    or entity:FindFirstChild("Torso")
                    or entity:FindFirstChild("HumanoidRootPart")
                    or entity.PrimaryPart
                    or entity:FindFirstChildWhichIsA("BasePart")
                    or entity:FindFirstChildWhichIsA("BasePart", true)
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
    Flag = "AutoShoot",
    Value = false,
    Callback = function(state)
        isAutoShootActive = state
    end,
})

AutoShootSection:Toggle({
    Title = "Auto Reload",
    Flag = "AutoReload",
    Value = true,
    Callback = function(state)
        isAutoReloadActive = state
    end,
})

AutoShootSection:Slider({
    Title = "Attack Range",
    Flag = "AutoShootRange",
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
-- Shared Pickup & Backpack Store Helpers
-- --------------------------------------------------------
local PickUpRemote, AdjustBackpackRemote
pcall(function()
    local remotes = ReplicatedStorage:FindFirstChild("Remotes")
    local interaction = remotes and remotes:FindFirstChild("Interaction")
    local tools = remotes and remotes:FindFirstChild("Tools")
    PickUpRemote = interaction and interaction:FindFirstChild("PickUpItem")
    AdjustBackpackRemote = tools and tools:FindFirstChild("AdjustBackpack")
end)

local isAutoPickupActive = false
local isAutoStoreActive = false
local autoEquipBackpack = false
local autoPickupRange = 14
local autoStoreRange = 14

local pickupFilters = {
    Ammo = true,
    Food = false,
    FuelForTool = true,
    Medical = false,
    Tools = false,
}

local storeFilters = {
    Resource = true,
    Fuel = true,
    Food = false,
    Ammo = false,
}

local recentItemAttempt = {}
local lastLootUiUpdate = 0

local function getBackpackTool(char)
    if char then
        for _, child in ipairs(char:GetChildren()) do
            if child:IsA("Tool") and child:GetAttribute("ToolType") == "Backpack" then
                return child, true
            end
        end
    end
    local bp = LocalPlayer:FindFirstChild("Backpack")
    if bp then
        for _, child in ipairs(bp:GetChildren()) do
            if child:IsA("Tool") and child:GetAttribute("ToolType") == "Backpack" then
                return child, false
            end
        end
    end
    return nil, false
end

local function getBackpackUsage(bpTool)
    local capacity = 0
    if bpTool and bpTool:FindFirstChild("Stats") then
        capacity = bpTool.Stats:GetAttribute("Capacity") or 0
    end
    local count = 0
    local storage = ReplicatedStorage:FindFirstChild("BackpackStorage")
    if storage then
        local uid = LocalPlayer.UserId
        for _, item in ipairs(storage:GetChildren()) do
            if item:GetAttribute("LastBackpack") == uid then
                count += 1
            end
        end
    end
    return count, capacity
end

local function getDroppedItemPosition(item)
    if not item then return nil end
    local ok, pivot = pcall(function() return item:GetPivot() end)
    if ok and pivot then
        return pivot.Position
    end
    local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
    return part and part.Position or nil
end

local function shouldPickUpDroppedItem(item, heldTool)
    if not item or not item.Parent then return false end
    local itemType = item:GetAttribute("ItemType")
    local toolType = item:GetAttribute("ToolType")

    if item:IsA("Tool") then
        if toolType == "Medical" then
            return pickupFilters.Medical
        end
        return pickupFilters.Tools
    end

    if item:GetAttribute("CanPickUp") then
        if itemType == "Ammo" then return pickupFilters.Ammo end
        if itemType == "Food" then return pickupFilters.Food end
        return true
    end

    if itemType == "Fuel" and pickupFilters.FuelForTool and heldTool then
        local stats = heldTool:FindFirstChild("Stats")
        if stats and stats:GetAttribute("AmmoType") == "Fuel" then
            return true
        end
    end

    return false
end

local function shouldStoreDroppedItem(item)
    if not item or not item.Parent or item:IsA("Tool") then
        return false
    end
    local itemType = item:GetAttribute("ItemType")
    if itemType == "Resource" then return storeFilters.Resource end
    if itemType == "Fuel" then return storeFilters.Fuel end
    if itemType == "Food" then return storeFilters.Food end
    if itemType == "Ammo" then return storeFilters.Ammo end
    return false
end

local function findNearestDroppedItem(dropped, rootPos, maxRange, predicateFn)
    local bestItem = nil
    local bestDist = maxRange
    for _, item in ipairs(dropped:GetChildren()) do
        if not recentItemAttempt[item] and predicateFn(item) then
            local pos = getDroppedItemPosition(item)
            if pos then
                local dist = (pos - rootPos).Magnitude
                if dist <= bestDist then
                    bestDist = dist
                    bestItem = item
                end
            end
        end
    end
    return bestItem
end

-- --------------------------------------------------------
-- Tab: Pick Up (Auto Pickup Item)
-- --------------------------------------------------------
local PickUpSection = Tabs.PickUp:Section({ Title = "Auto Pickup Item", Opened = true })

local autoPickupToggleRef = nil
local autoStoreToggleRef = nil
local refreshQuickButtons = nil

local pickupStatusParagraph = PickUpSection:Paragraph({
    Title = "Pickup Status",
    Desc = "Auto Pickup: Disabled  •  Range: 14 studs",
    Image = "solar:box-bold",
    ImageSize = 20,
})

autoPickupToggleRef = PickUpSection:Toggle({
    Title = "Auto Pickup",
    Flag = "AutoPickup",
    Value = false,
    Callback = function(state)
        isAutoPickupActive = state
        pcall(function()
            pickupStatusParagraph:SetDesc(string.format(
                "Auto Pickup: %s  •  Range: %d studs",
                isAutoPickupActive and "Enabled" or "Disabled",
                autoPickupRange
            ))
        end)
        if refreshQuickButtons then
            refreshQuickButtons()
        end
    end,
})

PickUpSection:Slider({
    Title = "Pickup Range",
    Flag = "AutoPickupRange",
    Step = 1,
    Value = {
        Min = 5,
        Max = 70,
        Default = 14,
    },
    Callback = function(value)
        autoPickupRange = value
        pcall(function()
            pickupStatusParagraph:SetDesc(string.format(
                "Auto Pickup: %s  •  Range: %d studs",
                isAutoPickupActive and "Enabled" or "Disabled",
                autoPickupRange
            ))
        end)
    end,
})

PickUpSection:Toggle({ Title = "Pickup Ammo", Flag = "PickupAmmo", Value = true, Callback = function(v) pickupFilters.Ammo = v end })
PickUpSection:Toggle({ Title = "Pickup Food", Flag = "PickupFood", Value = false, Callback = function(v) pickupFilters.Food = v end })
PickUpSection:Toggle({ Title = "Refuel Held Fuel Tool", Flag = "PickupFuelForTool", Value = true, Callback = function(v) pickupFilters.FuelForTool = v end })
PickUpSection:Toggle({ Title = "Pickup Medical Tools", Flag = "PickupMedical", Value = false, Callback = function(v) pickupFilters.Medical = v end })
PickUpSection:Toggle({ Title = "Pickup Other Tools", Flag = "PickupTools", Value = false, Callback = function(v) pickupFilters.Tools = v end })

pcall(function()
    if PickUpSection.Open then
        PickUpSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Store (Auto Store Backpack)
-- --------------------------------------------------------
local StoreSection = Tabs.Store:Section({ Title = "Auto Store Backpack", Opened = true })

local storeStatusParagraph = StoreSection:Paragraph({
    Title = "Backpack Status",
    Desc = "Backpack: 0 / 0  •  Store: Disabled  •  Range: 14 studs",
    Image = "solar:bag-bold",
    ImageSize = 20,
})

local function updateStoreStatus(force)
    local now = os.clock()
    if not force and (now - lastLootUiUpdate) < 0.5 then return end
    lastLootUiUpdate = now

    local char = getLocalCharacter()
    local bpTool = getBackpackTool(char)
    local count, cap = getBackpackUsage(bpTool)
    pcall(function()
        storeStatusParagraph:SetDesc(string.format(
            "Backpack: %d / %d  •  Store: %s  •  Range: %d studs",
            count,
            cap,
            isAutoStoreActive and "Enabled" or "Disabled",
            autoStoreRange
        ))
    end)
end

autoStoreToggleRef = StoreSection:Toggle({
    Title = "Auto Store Backpack",
    Flag = "AutoStore",
    Value = false,
    Callback = function(state)
        isAutoStoreActive = state
        updateStoreStatus(true)
        if refreshQuickButtons then
            refreshQuickButtons()
        end
    end,
})

StoreSection:Toggle({
    Title = "Auto-Equip Backpack When Storing",
    Flag = "AutoEquipBackpack",
    Value = false,
    Callback = function(state)
        autoEquipBackpack = state
    end,
})

StoreSection:Slider({
    Title = "Store Range",
    Flag = "AutoStoreRange",
    Step = 1,
    Value = {
        Min = 5,
        Max = 70,
        Default = 14,
    },
    Callback = function(value)
        autoStoreRange = value
        updateStoreStatus(true)
    end,
})

StoreSection:Toggle({ Title = "Store Resources", Flag = "StoreResource", Value = true, Callback = function(v) storeFilters.Resource = v end })
StoreSection:Toggle({ Title = "Store Fuel", Flag = "StoreFuel", Value = true, Callback = function(v) storeFilters.Fuel = v end })
StoreSection:Toggle({ Title = "Store Food", Flag = "StoreFood", Value = false, Callback = function(v) storeFilters.Food = v end })
StoreSection:Toggle({ Title = "Store Ammo", Flag = "StoreAmmo", Value = false, Callback = function(v) storeFilters.Ammo = v end })

StoreSection:Button({
    Title = "Drop 1 Item From Backpack",
    Callback = function()
        if not AdjustBackpackRemote then return end
        local char = getLocalCharacter()
        local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
        if root then
            AdjustBackpackRemote:FireServer(nil, root.CFrame * CFrame.new(0, 0, -3))
        end
    end,
})

pcall(function()
    if StoreSection.Open then
        StoreSection:Open()
    end
end)

task.spawn(function()
    while not scriptUnloaded do
        if isAutoPickupActive or isAutoStoreActive then
            pcall(function()
                local char = getLocalCharacter()
                local hum = char and (char:FindFirstChildOfClass("Humanoid") or char:FindFirstChild("Humanoid"))
                local root = char and (char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart)
                local dropped = Workspace:FindFirstChild("DroppedItems")
                if not char or not hum or not root or hum.Health <= 0 or not dropped then
                    return
                end

                local now = os.clock()
                for k, t in pairs(recentItemAttempt) do
                    if not k.Parent or (now - t) > 1.0 then
                        recentItemAttempt[k] = nil
                    end
                end

                if isAutoPickupActive and PickUpRemote then
                    local heldTool = char:FindFirstChildOfClass("Tool")
                    local bestPickup = findNearestDroppedItem(dropped, root.Position, autoPickupRange, function(item)
                        return shouldPickUpDroppedItem(item, heldTool)
                    end)
                    if bestPickup then
                        recentItemAttempt[bestPickup] = now
                        PickUpRemote:FireServer(bestPickup)
                    end
                end

                if isAutoStoreActive and AdjustBackpackRemote then
                    local bpTool, isEquipped = getBackpackTool(char)
                    local count, cap = getBackpackUsage(bpTool)
                    if bpTool and cap > 0 and count < cap then
                        local bestStore = findNearestDroppedItem(dropped, root.Position, autoStoreRange, shouldStoreDroppedItem)
                        if bestStore then
                            if autoEquipBackpack and not isEquipped then
                                hum:EquipTool(bpTool)
                                task.wait(0.08)
                            end
                            recentItemAttempt[bestStore] = os.clock()
                            AdjustBackpackRemote:FireServer(bestStore)
                        end
                    end
                end
            end)
            updateStoreStatus(false)
            task.wait(0.18)
        else
            updateStoreStatus(false)
            task.wait(0.3)
        end
    end
end)

updateStoreStatus(true)

-- --------------------------------------------------------
-- Minimized Top-Right Draggable Quick Buttons (Auto Store / Auto Pick Up)
-- --------------------------------------------------------
local quickButtonsGui = nil
do
    local uiParent = (gethui and gethui())
        or cloneref(game:GetService("CoreGui"))
        or LocalPlayer:FindFirstChildOfClass("PlayerGui")

    quickButtonsGui = Instance.new("ScreenGui")
    quickButtonsGui.Name = "SypherHub_QuickButtons"
    quickButtonsGui.ResetOnSpawn = false
    quickButtonsGui.IgnoreGuiInset = true
    quickButtonsGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    quickButtonsGui.DisplayOrder = 50
    quickButtonsGui.Enabled = false
    quickButtonsGui.Parent = uiParent

    local function createQuickButton(labelText, defaultPos, onActivate)
        local btn = Instance.new("TextButton")
        btn.Name = labelText:gsub("%s+", "") .. "QuickBtn"
        btn.AnchorPoint = Vector2.new(1, 0)
        btn.Position = defaultPos
        btn.Size = UDim2.fromOffset(146, 36)
        btn.BackgroundColor3 = Color3.fromRGB(22, 24, 30)
        btn.BackgroundTransparency = 0.08
        btn.AutoButtonColor = false
        btn.Text = ""
        btn.Parent = quickButtonsGui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = btn

        local stroke = Instance.new("UIStroke")
        stroke.Thickness = 1.5
        stroke.Color = Color3.fromRGB(68, 72, 84)
        stroke.Parent = btn

        local dot = Instance.new("Frame")
        dot.Size = UDim2.fromOffset(9, 9)
        dot.AnchorPoint = Vector2.new(0, 0.5)
        dot.Position = UDim2.new(0, 12, 0.5, 0)
        dot.BackgroundColor3 = Color3.fromRGB(160, 165, 175)
        dot.BorderSizePixel = 0
        dot.Parent = btn

        local dotCorner = Instance.new("UICorner")
        dotCorner.CornerRadius = UDim.new(1, 0)
        dotCorner.Parent = dot

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -30, 1, 0)
        lbl.Position = UDim2.fromOffset(26, 0)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.GothamBold
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextColor3 = Color3.fromRGB(235, 238, 245)
        lbl.Text = labelText .. ": OFF"
        lbl.Parent = btn

        local dragging = false
        local moved = false
        local dragInput = nil
        local dragStartPos = nil
        local btnStartPos = nil

        trackConnection(btn.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                moved = false
                dragInput = input
                dragStartPos = input.Position
                btnStartPos = btn.Position
            end
        end))

        trackConnection(UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement then
                local delta = input.Position - dragStartPos
                if delta.Magnitude > 6 then
                    moved = true
                end
                if moved then
                    btn.Position = UDim2.new(
                        btnStartPos.X.Scale,
                        btnStartPos.X.Offset + delta.X,
                        btnStartPos.Y.Scale,
                        btnStartPos.Y.Offset + delta.Y
                    )
                end
            end
        end))

        trackConnection(UserInputService.InputEnded:Connect(function(input)
            if dragging and (input == dragInput
                or input.UserInputType == Enum.UserInputType.MouseButton1
                or input.UserInputType == Enum.UserInputType.Touch) then
                dragging = false
                if not moved then
                    pcall(onActivate)
                end
            end
        end))

        return function(isOn)
            if isOn then
                stroke.Color = Color3.fromRGB(46, 229, 157)
                dot.BackgroundColor3 = Color3.fromRGB(46, 229, 157)
                lbl.TextColor3 = Color3.fromRGB(235, 255, 247)
                lbl.Text = labelText .. ": ON"
            else
                stroke.Color = Color3.fromRGB(68, 72, 84)
                dot.BackgroundColor3 = Color3.fromRGB(160, 165, 175)
                lbl.TextColor3 = Color3.fromRGB(220, 224, 232)
                lbl.Text = labelText .. ": OFF"
            end
        end
    end

    local setStoreQuickVisual = createQuickButton("Auto Store", UDim2.new(1, -16, 0, 56), function()
        local target = not isAutoStoreActive
        if autoStoreToggleRef and autoStoreToggleRef.Set then
            autoStoreToggleRef:Set(target)
        else
            isAutoStoreActive = target
            updateStoreStatus(true)
            if refreshQuickButtons then refreshQuickButtons() end
        end
    end)

    local setPickupQuickVisual = createQuickButton("Auto Pick Up", UDim2.new(1, -16, 0, 98), function()
        local target = not isAutoPickupActive
        if autoPickupToggleRef and autoPickupToggleRef.Set then
            autoPickupToggleRef:Set(target)
        else
            isAutoPickupActive = target
            if refreshQuickButtons then refreshQuickButtons() end
        end
    end)

    refreshQuickButtons = function()
        pcall(setStoreQuickVisual, isAutoStoreActive)
        pcall(setPickupQuickVisual, isAutoPickupActive)
    end

    setQuickButtonsVisible = function(visible)
        if quickButtonsGui and quickButtonsGui.Parent then
            refreshQuickButtons()
            quickButtonsGui.Enabled = (visible == true) and (not scriptUnloaded)
        end
    end

    refreshQuickButtons()
end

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
    Flag = "FuelESP",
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
    Flag = "SelectedFuels",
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
    Flag = "CratesESP",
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
    Flag = "InfiniteJump",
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
    Flag = "InstantUse",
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
    Flag = "AntiAFK",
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
    Flag = "Fullbright",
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
    Flag = "ToggleUIKeybind",
    Value = "RightShift",
    Callback = function(key)
        local resolved = resolveKeyCode(key)
        if not resolved then return end
        pcall(function()
            Window:SetToggleKey(resolved)
        end)
    end,
})

local isUnlockCameraActive = false
local camUnlockConns = {}
local savedCamSettings = nil

local function clearCamUnlockConns()
    for _, conn in ipairs(camUnlockConns) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(camUnlockConns)
end

local function applyUnlockCameraState()
    if not isUnlockCameraActive then return end
    pcall(function()
        if LocalPlayer.CameraMaxZoomDistance < 100000 then
            LocalPlayer.CameraMaxZoomDistance = 100000
        end
        if LocalPlayer.CameraMinZoomDistance ~= 0.5 then
            LocalPlayer.CameraMinZoomDistance = 0.5
        end
        if LocalPlayer.CameraMode ~= Enum.CameraMode.Classic then
            LocalPlayer.CameraMode = Enum.CameraMode.Classic
        end
    end)
end

local function setUnlockCamera(enabled)
    isUnlockCameraActive = enabled
    clearCamUnlockConns()

    if enabled then
        if not savedCamSettings then
            savedCamSettings = {
                MaxZoom = LocalPlayer.CameraMaxZoomDistance,
                MinZoom = LocalPlayer.CameraMinZoomDistance,
                Mode = LocalPlayer.CameraMode,
            }
        end
        applyUnlockCameraState()
        for _, prop in ipairs({ "CameraMaxZoomDistance", "CameraMinZoomDistance", "CameraMode" }) do
            table.insert(camUnlockConns, LocalPlayer:GetPropertyChangedSignal(prop):Connect(applyUnlockCameraState))
        end
    elseif savedCamSettings then
        local prev = savedCamSettings
        savedCamSettings = nil
        pcall(function()
            LocalPlayer.CameraMaxZoomDistance = prev.MaxZoom
            LocalPlayer.CameraMinZoomDistance = prev.MinZoom
            LocalPlayer.CameraMode = prev.Mode
        end)
    end
end

KeybindSection:Toggle({
    Title = "Unlock Camera",
    Flag = "UnlockCamera",
    Value = false,
    Callback = function(state)
        setUnlockCamera(state)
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
        isAutoPickupActive = false
        isAutoStoreActive = false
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
        pcall(function() setUnlockCamera(false) end)
        pcall(function() setFullbright(false) end)
        pcall(cleanupAllFuelEsp)
        pcall(cleanupAllCratesEsp)
        pcall(restoreAllHitboxes)
        pcall(function()
            if quickButtonsGui then
                quickButtonsGui:Destroy()
            end
        end)
        pcall(function() Window:Destroy() end)
    end,
})

pcall(function()
    if KeybindSection.Open then
        KeybindSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Settings -> Config Manager
-- --------------------------------------------------------
local ConfigSection = Tabs.Settings:Section({ Title = "Config Manager", Opened = true })

local HttpService = cloneref(game:GetService("HttpService"))
local ConfigManager = Window.ConfigManager
local currentConfigName = "default"
local activeConfigObj = nil
local configDropdown = nil
local autoLoadToggle = nil
local syncingAutoLoadUi = false

local configStatusParagraph = ConfigSection:Paragraph({
    Title = "Config Status",
    Desc = "Config: default  •  Auto Load: OFF",
    Image = "solar:diskette-bold",
    ImageSize = 20,
})

local function sanitizeConfigName(name)
    local cleaned = tostring(name or ""):gsub("[^%w%-%_%s]", ""):match("^%s*(.-)%s*$")
    if not cleaned or cleaned == "" then
        return "default"
    end
    return cleaned
end

local function readConfigAutoLoadFlag(name)
    if not ConfigManager or not ConfigManager.Path or not isfile or not readfile then
        return false
    end
    local path = ConfigManager.Path .. name .. ".json"
    if not isfile(path) then
        return false
    end
    local ok, data = pcall(function()
        return HttpService:JSONDecode(readfile(path))
    end)
    return ok and type(data) == "table" and data.__autoload == true
end

local function updateConfigStatus()
    local isAuto = activeConfigObj and activeConfigObj.AutoLoad == true
    pcall(function()
        configStatusParagraph:SetDesc(string.format(
            "Config: %s  •  Auto Load: %s",
            tostring(currentConfigName),
            isAuto and "ON" or "OFF"
        ))
    end)
    if autoLoadToggle and not syncingAutoLoadUi then
        syncingAutoLoadUi = true
        pcall(function()
            if autoLoadToggle.Set then
                autoLoadToggle:Set(isAuto)
            end
        end)
        syncingAutoLoadUi = false
    end
end

local function getSavedConfigNames()
    local list = {}
    if ConfigManager then
        local ok, all = pcall(function()
            return ConfigManager:AllConfigs()
        end)
        if ok and type(all) == "table" then
            for _, name in ipairs(all) do
                table.insert(list, name)
            end
        end
    end
    if #list == 0 then
        table.insert(list, currentConfigName)
    elseif not table.find(list, currentConfigName) then
        table.insert(list, 1, currentConfigName)
    end
    table.sort(list)
    return list
end

local function refreshConfigDropdown()
    if configDropdown and configDropdown.Refresh then
        pcall(function()
            configDropdown:Refresh(getSavedConfigNames())
            if configDropdown.Select then
                configDropdown:Select(currentConfigName)
            end
        end)
    end
end

local currentThemeName = "Rose"
local bgImageTransparency = 0.45
pcall(function()
    currentThemeName = WindUI:GetCurrentTheme() or "Rose"
end)
local themeDropdownRef = nil
local bgTransparencySliderRef = nil

local bocchiBgUrl = "https://raw.githubusercontent.com/niceguy00719/jj/main/download%20(1).jpg"
local bocchiBgAsset = nil
local bocchiBgLoading = false

local function ensureBocchiBackgroundLoaded()
    if bocchiBgAsset and Window.SetBackgroundImage then
        pcall(function() Window:SetBackgroundImage(bocchiBgAsset) end)
        return
    end
    if bocchiBgLoading or type(getcustomasset) ~= "function" then return end
    bocchiBgLoading = true
    task.spawn(function()
        local filePath = "SypherHub_bocchi_bg.jpg"
        if type(isfile) == "function" and type(writefile) == "function" and not isfile(filePath) then
            pcall(function()
                local data = game:HttpGet(bocchiBgUrl)
                if type(data) == "string" and #data > 100 then
                    writefile(filePath, data)
                end
            end)
        end
        local okAsset, asset = pcall(getcustomasset, filePath)
        if okAsset and type(asset) == "string" and asset ~= "" then
            bocchiBgAsset = asset
            if not scriptUnloaded and currentThemeName == "Bocchi" and Window.SetBackgroundImage then
                pcall(function() Window:SetBackgroundImage(asset) end)
            end
        end
        bocchiBgLoading = false
    end)
end

local function applySelectedTheme(themeName)
    if not themeName or themeName == "" then return end
    currentThemeName = themeName
    pcall(function()
        WindUI:SetTheme(themeName)
    end)
    pcall(function()
        if themeName == "Bocchi" then
            ensureBocchiBackgroundLoaded()
        end
        if Window.SetBackgroundImageTransparency then
            Window:SetBackgroundImageTransparency(themeName == "Bocchi" and bgImageTransparency or 1)
        end
    end)
end

local function saveConfigWithTheme(cfg)
    if not cfg then return end
    pcall(function()
        if cfg.Set then
            cfg:Set("UITheme", currentThemeName)
            cfg:Set("BgImageTransparency", bgImageTransparency)
        end
        cfg:Save()
    end)
end

local function loadConfigWithTheme(cfg)
    if not cfg then return end
    local ok, custom = pcall(function()
        return cfg:Load()
    end)

    local savedTheme = ok and type(custom) == "table" and custom.UITheme or nil
    local savedTrans = ok and type(custom) == "table" and custom.BgImageTransparency or nil

    local function syncThemeFromConfig()
        if type(savedTrans) == "number" then
            bgImageTransparency = savedTrans
            if bgTransparencySliderRef and bgTransparencySliderRef.Set then
                pcall(function() bgTransparencySliderRef:Set(savedTrans) end)
            end
        elseif bgTransparencySliderRef and bgTransparencySliderRef.Value and type(bgTransparencySliderRef.Value.Default) == "number" then
            bgImageTransparency = bgTransparencySliderRef.Value.Default
        end

        local targetTheme = savedTheme
        if (not targetTheme or targetTheme == "") and themeDropdownRef then
            local raw = themeDropdownRef.Value
            targetTheme = type(raw) == "table" and raw[1] or raw
        end
        if targetTheme and targetTheme ~= "" then
            if themeDropdownRef and themeDropdownRef.Select then
                pcall(function() themeDropdownRef:Select(targetTheme) end)
            end
            applySelectedTheme(targetTheme)
        end
    end

    syncThemeFromConfig()
    task.delay(0.06, function()
        if not scriptUnloaded then
            syncThemeFromConfig()
        end
    end)
end

local function selectOrCreateConfig(name, shouldSaveIfNew)
    if not ConfigManager then return nil end
    local cleanName = sanitizeConfigName(name)
    currentConfigName = cleanName
    local isExisting = isfile and ConfigManager.Path and isfile(ConfigManager.Path .. cleanName .. ".json")
    local cfg = ConfigManager:CreateConfig(cleanName)
    if cfg then
        activeConfigObj = cfg
        if cfg.SetAsCurrent then
            cfg:SetAsCurrent()
        end
        if not isExisting and shouldSaveIfNew then
            saveConfigWithTheme(cfg)
        end
    end
    updateConfigStatus()
    return cfg
end

local configNameInput = ConfigSection:Input({
    Title = "Config Name",
    Placeholder = "Enter config name...",
    Value = "default",
    Callback = function(text)
        local cleaned = sanitizeConfigName(text)
        if cleaned ~= "" then
            currentConfigName = cleaned
        end
    end,
})

configDropdown = ConfigSection:Dropdown({
    Title = "Saved Configs",
    Values = getSavedConfigNames(),
    Value = currentConfigName,
    AllowNone = false,
    Callback = function(selected)
        local name = type(selected) == "table" and selected[1] or selected
        if name and name ~= "" then
            currentConfigName = sanitizeConfigName(name)
            selectOrCreateConfig(currentConfigName, false)
            if configNameInput and configNameInput.Set then
                pcall(function() configNameInput:Set(currentConfigName) end)
            end
        end
    end,
})

ConfigSection:Button({
    Title = "Create Config",
    Icon = "solar:add-square-bold",
    Callback = function()
        local inputVal = configNameInput and configNameInput.Value or currentConfigName
        local name = sanitizeConfigName(inputVal)
        selectOrCreateConfig(name, true)
        refreshConfigDropdown()
    end,
})

ConfigSection:Button({
    Title = "Save Config",
    Icon = "solar:diskette-bold",
    Callback = function()
        local cfg = activeConfigObj or selectOrCreateConfig(currentConfigName, false)
        if cfg then
            saveConfigWithTheme(cfg)
            refreshConfigDropdown()
            updateConfigStatus()
        end
    end,
})

ConfigSection:Button({
    Title = "Load Config",
    Icon = "solar:folder-open-bold",
    Callback = function()
        local cfg = activeConfigObj or selectOrCreateConfig(currentConfigName, false)
        if cfg then
            loadConfigWithTheme(cfg)
            updateConfigStatus()
        end
    end,
})

local function clearOtherAutoLoads(keepName)
    if not ConfigManager or not ConfigManager.Path or not isfile or not readfile or not writefile then
        return
    end
    for _, otherName in ipairs(getSavedConfigNames()) do
        if otherName ~= keepName then
            local path = ConfigManager.Path .. otherName .. ".json"
            if isfile(path) then
                local ok, data = pcall(function()
                    return HttpService:JSONDecode(readfile(path))
                end)
                if ok and type(data) == "table" and data.__autoload then
                    data.__autoload = false
                    pcall(function()
                        writefile(path, HttpService:JSONEncode(data))
                    end)
                end
            end
        end
    end
end

autoLoadToggle = ConfigSection:Toggle({
    Title = "Auto Load Config",
    Value = false,
    Callback = function(state)
        if syncingAutoLoadUi then return end
        local cfg = activeConfigObj or selectOrCreateConfig(currentConfigName, false)
        if not cfg then return end

        if state then
            clearOtherAutoLoads(currentConfigName)
            if cfg.SetAsCurrent then
                cfg:SetAsCurrent()
            end
        end

        pcall(function()
            cfg:SetAutoLoad(state)
        end)
        saveConfigWithTheme(cfg)
        refreshConfigDropdown()
        updateConfigStatus()
    end,
})

pcall(function()
    if ConfigSection.Open then
        ConfigSection:Open()
    end
end)

-- --------------------------------------------------------
-- Tab: Settings -> Theme Section (Last Section)
-- --------------------------------------------------------
local ThemeSection = Tabs.Settings:Section({ Title = "Theme", Opened = true })

local availableThemes = {}
pcall(function()
    local themesTbl = WindUI:GetThemes()
    if type(themesTbl) == "table" then
        for themeName in pairs(themesTbl) do
            table.insert(availableThemes, themeName)
        end
    end
end)
if #availableThemes == 0 then
    availableThemes = { "Rose", "Bocchi", "Dark", "Light", "Amber", "Emerald" }
else
    if not table.find(availableThemes, "Bocchi") then
        table.insert(availableThemes, "Bocchi")
    end
    table.sort(availableThemes)
end

themeDropdownRef = ThemeSection:Dropdown({
    Title = "UI Theme",
    Flag = "UITheme",
    Values = availableThemes,
    Value = currentThemeName,
    AllowNone = false,
    Callback = function(selected)
        local themeName = type(selected) == "table" and selected[1] or selected
        applySelectedTheme(themeName)
    end,
})

bgTransparencySliderRef = ThemeSection:Slider({
    Title = "Background Image Transparency",
    Flag = "BgImageTransparency",
    Step = 0.05,
    Value = {
        Min = 0,
        Max = 0.95,
        Default = 0.45,
    },
    Callback = function(value)
        bgImageTransparency = value
        if currentThemeName == "Bocchi" then
            pcall(function()
                if Window.SetBackgroundImageTransparency then
                    Window:SetBackgroundImageTransparency(bgImageTransparency)
                end
            end)
        end
    end,
})

applySelectedTheme(currentThemeName)

pcall(function()
    if ThemeSection.Open then
        ThemeSection:Open()
    end
end)

-- Startup: Auto-load any saved config marked with __autoload = true
pcall(function()
    if ConfigManager then
        local autoLoaded = false
        for _, name in ipairs(ConfigManager:AllConfigs() or {}) do
            if readConfigAutoLoadFlag(name) then
                currentConfigName = name
                local cfg = selectOrCreateConfig(name, false)
                if cfg then
                    loadConfigWithTheme(cfg)
                end
                if configNameInput and configNameInput.Set then
                    pcall(function() configNameInput:Set(name) end)
                end
                refreshConfigDropdown()
                updateConfigStatus()
                autoLoaded = true
                break
            end
        end
        if not autoLoaded then
            selectOrCreateConfig(currentConfigName, false)
            refreshConfigDropdown()
            updateConfigStatus()
        end
    end
end)

pcall(function()
    Tabs.Main:Select()
end)
