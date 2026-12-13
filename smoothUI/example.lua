local NeverZen = loadstring(game:HttpGet(""))()

local Window = NeverZen.new({
    Name = "My Script",
    Description = "v1.0",
    Logo = "rbxassetid://113673727213113",
    Keybind = Enum.KeyCode.RightControl,
    Scale = UDim2.fromOffset(625, 465),
    Acrylic = true,
    ConfigFolder = "MyScriptConfigs",
    Transparency = 0,
    KeybindList = false,
    LoadingScreen = true,
    LoadingDuration = 2.5,
    LoadingIcon = "rbxassetid://113673727213113"
})

local MainTab = Window:AddTab({
    Name = "Main",
    Icon = "house" 
})

local LeftSection = MainTab:AddSection({
    Name = "General",
    Icon = "settings",
    Position = "Left"
})

local RightSection = MainTab:AddSection({
    Name = "Misc",
    Icon = "sparkles",
    Position = "Right"
})

local VisualsTab = Window:AddTab({ Name = "Visuals", Icon = "eye" })

local PlayersSub = VisualsTab:AddSubTab({ Name = "Players", Icon = "users" })
local WorldSub   = VisualsTab:AddSubTab({ Name = "World", Icon = "globe" })

local EspSection = PlayersSub:AddSection({ Name = "ESP", Position = "Left" })
local ChamsSection = PlayersSub:AddSection({ Name = "Chams", Position = "Right" })

local AimToggle = LeftSection:AddToggle({
    Name = "Aimbot",
    Default = false,
    Flag = "AimbotEnabled",
    Tooltip = "info",
    Callback = function(value)
        print("Aimbot:", value)
    end
})

local AimBind = AimToggle:AddKeybind({
    Name = "Aimbot Key",
    Default = Enum.KeyCode.E,
    Mode = "Hold", -- "Hold" or "Toggle"
    Flag = "AimbotKey",
    Callback = function(newKey)
        print("new keys:", newKey)
    end
})

local FovSlider = LeftSection:AddSlider({
    Name = "FOV Radius",
    Min = 10,
    Max = 360,
    Default = 90,
    Round = 0,
    Type = "px",
    Size = 150,
    Flag = "FovRadius",
    Callback = function(value)
        print("FOV:", value)
    end
})

local TargetPart = LeftSection:AddDropdown({
    Name = "Target Part",
    Values = { "Head", "HumanoidRootPart", "Torso" },
    Default = "Head",
    Search = true,
    Flag = "TargetPart",
    Callback = function(selected)
        print("Выбрано:", selected)
    end
})

local FlagsDropdown = LeftSection:AddMultiDropdown({
    Name = "ESP Elements",
    Values = { "Box", "Name", "Health", "Distance" },
    Default = { "Box", "Name" },
    Flag = "EspElements",
    Callback = function(selectedMap)
        print("Box enabled:", selectedMap["Box"])
    end
})

local SpeedInput = LeftSection:AddTextbox({
    Name = "WalkSpeed",
    Default = "16",
    Placeholder = "Введите число...",
    Numeric = true,
    Flag = "WalkSpeedInput",
    Callback = function(value)
        print("Введено:", value)
    end
})

local PanicBind = LeftSection:AddKeybind({
    Name = "Panic Key",
    Default = Enum.KeyCode.End,
    Mode = "Toggle", -- "Hold", "Toggle" or nil
    Flag = "PanicKey",
    Callback = function(key)
        print("key:", key)
    end
})

local BoxColor = LeftSection:AddColorPicker({
    Name = "Box Color",
    Default = Color3.fromRGB(255, 80, 80),
    Flag = "BoxColor",
    Callback = function(color)
        print("color:", color)
    end
})

LeftSection:AddButton({
    Name = "Teleport",
    Icon = "map-pin",
    Callback = function()
        print("Кнопка нажата!")
    end
})

local StatusLabel = LeftSection:AddLabel("Status: Ready")
StatusLabel:SetValue("Status: Active") -- изменить текст

local InfoParagraph = LeftSection:AddParagraph("Инструкция", "Нажмите RightControl для скрытия меню.")
InfoParagraph:SetValue("Обновлено", "Новый текст параграфа.")

LeftSection:AddDivider()

local Watermark = NeverZen:CreateWatermark({
    Name = "avernus",
    ShowPing = true,
    ShowFPS = true,
    ShowClock = true,
})

NeverZen._backend.Flags.WatermarkItems:SetValue({
    Avernus = true, Username = true, Game = true,
    Date = false, Players = true, Ping = true, FPS = true, Clock = true
})

NeverZen._backend:Notification().new({
    Title = "Успех",
    Content = "Конфиг успешно загружен!",
    Duration = 3,
    Type = "success" -- "info" | "success" | "warning" | "error"
})

local Preview = Window:CreateESPPreview({
    Open = true,
    Position = "Right", -- "Right", "Left", "Top", "Bottom"
    Flags = {
        Box = "EspBoxFlag",
        Name = "EspNameFlag",
        Health = "EspHealthFlag",
        Skeleton = "EspSkeletonFlag",
        Distance = "EspDistanceFlag",
        Chams = "ChamsFlag",
        ChamsColor = "ChamsColorFlag",
        ChamsTransparency = "ChamsTranspFlag"
    },
    OnChanged = function(key, value)
        print("В превью изменили", key, "на", value)
    end
})

local val = Window:GetConfigValue("Aimbot") -- по Name элемента
-- или через Flag:
local val2 = NeverZen._backend.Flags["AimbotEnabled"]:GetValue()

Window:Open()
Window:Close()
Window:SetVisible(false)
Window:SetSize(750, 520)
Window:SetTransparency(0.15)
Window:SetKeybindList(true)
Window:SetKeystrokes(true)
Window:Destroy() -- полностью удалить UI

Window:SetAccentColor(Color3.fromRGB(100, 180, 255))
-- или выбрать встроенную тему через флаг:
NeverZen._backend.Flags.UITheme:SetValue("Midnight") -- Dark, Graphite, Slate, Midnight, Ocean, Forest, Plum, Ember, Rose, Nord, Light

local NeverZen = require(script.NeverZen) -- или loadstring(...)()
