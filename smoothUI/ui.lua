local NeverZen = (function()
local Sealz = {};
Sealz.cloneref = cloneref or function(f) return f end;
Sealz.get_service = function(name: string): ServiceProvider
	return game:GetService(name) or game:FindFirstChild(name);
end;
type Signal<Parameters...> = {
	Connect: typeof(
		function(signal: Signal<Parameters...>, callback: (Parameters...) -> ()): Connection end
	),
	Once: typeof(
		function(signal: Signal<Parameters...>, callback: (Parameters...) -> ()): Connection end
	),
	Wait: typeof(
		function(signal: Signal<Parameters...>): Parameters... end
	),
	Fire: typeof(
		function(signal: Signal<Parameters...>, ...: Parameters...) end
	),
	Get: typeof(
		function(signal: Signal<Parameters...>): any end
	),
	DisconnectAll: typeof(
		function(signal: Signal<Parameters...>) end
	),
	Destroy: typeof(
		function(signal: Signal<Parameters...>) end
	)
}
type Connection = {
	Signal: Signal,
	Connected: boolean,
	Disconnect: typeof(
		function(connection: Connection) end
	)
}
type CreateSignal = typeof(
	function(): Signal end
)
local SignalLibrary = function()
	local spawnThread = task.spawn;
	local threads = {}
	local function reusableThreadCall(callback, thread, ...)
		callback(...)
		table.insert(threads, thread)
	end
	local function reusableThread()
		while true do
			reusableThreadCall(coroutine.yield())
		end
	end
	local function disconnect(connection)
		if not connection.Connected then return end
		connection.Connected = nil
		local signal = connection.Signal
		local previous = connection.Previous
		local next = connection.Next
		if previous then
			previous.Next = next
		else
			signal.Tail = next
		end
		if next then
			next.Previous = previous
		else
			signal.Head = previous
		end
	end
	local Signal = {}
	Signal.__index = Signal
	Signal.Connect = function(signal, callback)
		local head = signal.Head
		local connection = {
			Signal = signal,
			Previous = head,
			Callback = callback,
			Connected = true,
			Disconnect = disconnect
		}
		if head then
			head.Next = connection
		else
			signal.Tail = connection
		end
		signal.Head = connection
		return connection
	end
	Signal.Once = function(signal, callback)
		local head = signal.Head
		local connection
		connection = {
			Signal = signal,
			Previous = head,
			Callback = function(...)
				if not connection.Connected then return end
				connection.Connected = false
				local previous = connection.Previous
				local next = connection.Next
				if previous then
					previous.Next = next
				else
					signal.Tail = next
				end
				if next then
					next.Previous = previous
				else
					signal.Head = previous
				end
				callback(...)
			end,
			Connected = true,
			Disconnect = disconnect
		}
		if head then
			head.Next = connection
		else
			signal.Tail = connection
		end
		signal.Head = connection
		return connection
	end
	Signal.Wait = function(signal)
		local thread = coroutine.running()
		local head = signal.Head
		local connection
		connection = {
			Previous = head,
			Callback = function(...)
				connection.Connected = false
				local previous = connection.Previous
				local next = connection.Next
				if previous then
					previous.Next = next
				else
					signal.Tail = next
				end
				if next then
					next.Previous = previous
				else
					signal.Head = previous
				end
				if coroutine.status(thread) == "suspended" then
					task.spawn(thread, ...)
				end
			end
		}
		if head then
			head.Next = connection
		else
			signal.Tail = connection
		end
		signal.Head = connection
		return coroutine.yield()
	end
	Signal.Fire = function(signal, ...)
		signal.Default = ...;
		local connection = signal.Tail
		while connection do
			local length = #threads
			if length == 0 then
				local thread = coroutine.create(reusableThread)
				coroutine.resume(thread)
				spawnThread(thread, connection.Callback, thread, ...)
			else
				local thread = threads[length]
				threads[length] = nil
				spawnThread(thread, connection.Callback, thread, ...)
			end
			connection = connection.Next
		end
	end;
	Signal.Get = function(signal)
		return signal.Default
	end;
	Signal.DisconnectAll = function(signal)
		local connection = signal.Tail
		while connection do
			local nextConnection = connection.Next
			connection.Connected = nil
			connection.Next = nil
			connection.Previous = nil
			connection = nextConnection
		end
		signal.Tail = nil
		signal.Head = nil
	end
	Signal.Destroy = function(signal)
		local connection = signal.Tail
		while connection do
			local nextConnection = connection.Next
			connection.Connected = nil
			connection.Next = nil
			connection.Previous = nil
			connection = nextConnection
		end
		signal.Tail = nil
		signal.Head = nil
		setmetatable(signal, nil)
	end
	return function(default)
		local meta = setmetatable({}, Signal)
		meta.Default = default;
		return meta;
	end :: CreateSignal
end;
getgenv = getgenv or getfenv;
if game:GetService('RunService'):IsStudio() then
	local BaseWorkspace = Instance.new('Folder',game:GetService("ReplicatedFirst"));
	BaseWorkspace.Name = tostring(string.char(math.random(50,120)))..tostring(string.char(math.random(50,120)))..tostring(string.char(math.random(50,120)))..tostring(string.char(math.random(50,120)))..tostring(string.char(math.random(50,120)))..tostring(string.char(math.random(50,120)));
	local __get_path_c = function(path)
		return (string.find(path,'/',1,true) and string.split(path,'/')) or (string.find(path,'\\',1,true) and string.split(path,'\\')) or {path};
	end;
	local __get_path = function(path)
		local main = __get_path_c(path);
		local block = BaseWorkspace;
		for i,v in next , main do
			block = block[v];
		end;
		return block;
	end;
	getgenv().readfile = function(path)
		local path : StringValue = __get_path(path);
		return path.Value;
	end;
	getgenv().isfile = function(path)
		local success , message = pcall(function()
			return __get_path(path);
		end);
		if success and not message:IsA("Folder") then
			return true;
		end;
		return false;
	end;
	getgenv().isfolder = function(path)
		local success , message = pcall(function()
			return __get_path(path);
		end);
		if success and message:IsA("Folder") then
			return true;
		end;
		return false;
	end;
	getgenv().writefile = function(path,content)
		local main = __get_path_c(path);
		local block = BaseWorkspace;
		for i,v in next , main do
			local item = block:FindFirstChild(v);
			if not item then
				local c = Instance.new('StringValue',block);
				c.Name = tostring(v);
				c.Value = content;
			else
				if item:IsA('StringValue') and tostring(item) == v then
					item.Name = tostring(v);
					item.Value = content;
				end;
				block = item;
			end;
		end;
	end;
	getgenv().listfiles = function(path)
		local fold = __get_path(path);
		local pa = {};
		for i,v in next , fold:GetChildren() do
			if v:IsA('StringValue') then
				table.insert(pa,path..'/'..tostring(v));
			end;
		end;
		return pa;
	end;
	getgenv().makefolder = function(path)
		local main = __get_path_c(path);
		local block = BaseWorkspace;
		for i,v in next , main do
			local item = block:FindFirstChild(v);
			if not item then
				local c = Instance.new('Folder',block);
				c.Name = tostring(v);
			else
				block = item;
			end;
		end;
	end;
	getgenv().delfile = function(path)
		local main = __get_path_c(path);
		local block = BaseWorkspace;
		for i,v in next , main do
			local item = block:FindFirstChild(v);
			if item and item:IsA('StringValue') then
				item:Destroy();
			else
				block = item;
			end;
		end;
	end;
end;
local Players: Players = Sealz.cloneref(Sealz.get_service("Players"));
local LocalPlayer: Player = Players.LocalPlayer;
local Mouse: Mouse = LocalPlayer:GetMouse();
local UserInputService: UserInputService = Sealz.cloneref(Sealz.get_service("UserInputService"));
local Lighting: Lighting = Sealz.cloneref(Sealz.get_service("Lighting"));
local RunService: RunService = Sealz.cloneref(Sealz.get_service("RunService"));
local HttpService: HttpService = Sealz.cloneref(Sealz.get_service("HttpService"));
local TweenService: TweenService = Sealz.cloneref(Sealz.get_service("TweenService"));
local TextService: TextService = Sealz.cloneref(Sealz.get_service("TextService"));
local CoreGui: PlayerGui = (gethui and gethui()) or (Sealz.get_service("CoreGui") and Sealz.cloneref(Sealz.get_service("CoreGui"))) or LocalPlayer.PlayerGui;
local ProtectGui = protect_gui or protectgui or (syn and syn.protect_gui) or function(s) return s; end;
local CurrentCamera: Camera = Sealz.cloneref(workspace.CurrentCamera);
local CreateSignal = SignalLibrary();
local Twnf = TweenInfo.new(0.45,Enum.EasingStyle.Quint);
local TabSlide = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local PageSlide = TweenInfo.new(0.46, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
for _, existing in ipairs(CoreGui:GetChildren()) do
    if existing:IsA("ScreenGui") and existing:GetAttribute("SealzLibraryInstance") == true then
        existing:Destroy()
    end
end
local SealzUI = Instance.new("ScreenGui")
SealzUI:SetAttribute("SealzLibraryInstance", true)
SealzUI.Name = utf8.char(1);
SealzUI.Parent = CoreGui;
SealzUI.ResetOnSpawn = false;
SealzUI.ZIndexBehavior = Enum.ZIndexBehavior.Global;
SealzUI.IgnoreGuiInset = true;
Sealz.MediumFont = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium);
Sealz.BoldFont = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium);
Sealz.IconFont = Font.new("rbxasset://LuaPackages/Packages/_Index/BuilderIcons/BuilderIcons/BuilderIcons.json",Enum.FontWeight.Bold,Enum.FontStyle.Normal);
Sealz.Size = {
	Default = UDim2.new(0, 625, 0, 465),
	Small = UDim2.new(0, 550, 0, 350),
	Large = UDim2.new(0, 800, 0, 625),
};
Sealz.BlurringHandle = CurrentCamera;
Sealz.ScreenGui = SealzUI;
Sealz.AccentColor = Color3.fromRGB(115, 155, 208);
Sealz.Flags = {};
Sealz.Watermarks = {};
Sealz.WatermarkTransparency = 0;
Sealz.WatermarkEnabled = true;
Sealz.WatermarkShimmerLight = Color3.new(1, 1, 1);
Sealz.WatermarkShimmerDark = Color3.new(0, 0, 0);
Sealz.WatermarkPosition = "Middle";
Sealz.WatermarkDefaultSequence = {"Avernus", "Username", "Game", "Date", "Players", "Ping", "FPS", "Clock"};
Sealz.WatermarkSequence = table.clone(Sealz.WatermarkDefaultSequence);
Sealz.WatermarkShimmerSpeed = 1;
Sealz.StatusNotifications = true;
Sealz.StatusNotificationDuration = 3;
Sealz.NotificationPosition = "Top right";
function Sealz:WatermarkDate() return os.date("%d.%m.%Y") end
function Sealz:WatermarkTime() return os.date("%H:%M") end
Sealz.WatermarkItems = {Avernus = true, Username = false, Game = false, Date = false, Players = false, Ping = true, FPS = true, Clock = true};
Sealz.Theme = {
	AccentColor = Color3.fromRGB(255, 255, 255),
	Background = Color3.fromRGB(25, 25, 25),
	Stroke = Color3.fromRGB(47, 47, 47),
	ItemBackground = Color3.fromRGB(15, 15, 15),
	ItemBackground2 = Color3.fromRGB(48, 48, 48),
	Highlight = Color3.fromRGB(158, 158, 158),
	White = Color3.fromRGB(255 , 255 , 255),
	Black = Color3.fromRGB(0, 0, 0)
}
function Sealz:SetFont(font)
	if typeof(font) == 'EnumItem' then
		font = Font.fromEnum(font)
	end
	Sealz.MediumFont = font;
	Sealz.BoldFont = font;
end
function Sealz:SetIcon(font)
	if typeof(font) == 'EnumItem' then
		font = Font.fromEnum(font)
	end
	Sealz.IconFont = font;
end
Sealz.Regisitry = {
	AccentColor = {},
	Background = {},
	Stroke = {},
	ItemBackground = {},
	ItemBackground2 = {},
	Highlight = {},
	White = {},
	MediumFont = {},
	BoldFont = {}
};
Sealz.RandomString = function()
	return string.char(math.random(32,120));
end;
function Sealz.Theme:Forest()
	Sealz.Theme = {
		AccentColor = Color3.fromRGB(196, 255, 210),
		Background = Color3.fromRGB(19, 25, 20),
		Stroke = Color3.fromRGB(44, 47, 44),
		ItemBackground = Color3.fromRGB(8, 15, 7),
		ItemBackground2 = Color3.fromRGB(40, 48, 42),
		Highlight = Color3.fromRGB(148, 158, 147),
		White = Color3.fromRGB(238, 255, 235),
		Black = Color3.fromRGB(0, 0, 0)
	};
end;
function Sealz.Theme:ElectricBlue()
	Sealz.Theme = {
		AccentColor = Color3.fromRGB(126, 238, 255),
		Background = Color3.fromRGB(17, 25, 25),
		Stroke = Color3.fromRGB(32, 45, 47),
		ItemBackground = Color3.fromRGB(11, 15, 15),
		ItemBackground2 = Color3.fromRGB(33, 48, 48),
		Highlight = Color3.fromRGB(112, 154, 158),
		White = Color3.fromRGB(192, 255, 245),
		Black = Color3.fromRGB(0, 0, 0)
	}
end;
function Sealz.Theme:Blood()
	Sealz.Theme = {
		AccentColor = Color3.fromRGB(255, 219, 220),
		Background = Color3.fromRGB(25, 20, 20),
		Stroke = Color3.fromRGB(47, 37, 38),
		ItemBackground = Color3.fromRGB(15, 11, 11),
		ItemBackground2 = Color3.fromRGB(48, 38, 38),
		Highlight = Color3.fromRGB(158, 128, 129),
		White = Color3.fromRGB(255, 201, 202),
		Black = Color3.fromRGB(0, 0, 0)
	}
end;
function Sealz.Theme:Retro()
	Sealz.Theme = {
		AccentColor = Color3.fromRGB(255, 97, 168),
		Background = Color3.fromRGB(25, 18, 24),
		Stroke = Color3.fromRGB(47, 34, 45),
		ItemBackground = Color3.fromRGB(15, 12, 14),
		ItemBackground2 = Color3.fromRGB(48, 34, 46),
		Highlight = Color3.fromRGB(158, 120, 151),
		White = Color3.fromRGB(255, 206, 248),
		Black = Color3.fromRGB(0, 0, 0)
	}
end;
function Sealz.Theme:Light()
	Sealz.Theme = {
		AccentColor = Color3.fromRGB(0, 0, 0),
		Background = Color3.fromRGB(217, 217, 217),
		Stroke = Color3.fromRGB(190, 190, 190),
		ItemBackground = Color3.fromRGB(241, 241, 241),
		ItemBackground2 = Color3.fromRGB(185, 185, 185),
		Highlight = Color3.fromRGB(95, 95, 95),
		White = Color3.fromRGB(66, 66, 66),
		Black = Color3.fromRGB(255, 255, 255)
	}
end;
Sealz.Base64 = {} do
	local b='ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
	Sealz.Base64.Encode = function(data)
		return ((data:gsub('.', function(x)
			local r,b='',x:byte()
			for i=8,1,-1 do r=r..(b%2^i-b%2^(i-1)>0 and '1' or '0') end
			return r;
		end)..'0000'):gsub('%d%d%d?%d?%d?%d?', function(x)
			if (#x < 6) then return '' end
			local c=0
			for i=1,6 do c=c+(x:sub(i,i)=='1' and 2^(6-i) or 0) end
			return b:sub(c+1,c+1)
		end)..({ '', '==', '=' })[#data%3+1])
	end;
	Sealz.Base64.Decode = function(data)
		data = string.gsub(data, '[^'..b..'=]', '')
		return (data:gsub('.', function(x)
			if (x == '=') then return '' end
			local r,f='',(b:find(x)-1)
			for i=6,1,-1 do r=r..(f%2^i-f%2^(i-1)>0 and '1' or '0') end
			return r;
		end):gsub('%d%d%d?%d?%d?%d?%d?%d?', function(x)
			if (#x ~= 8) then return '' end
			local c=0
			for i=1,8 do c=c+(x:sub(i,i)=='1' and 2^(8-i) or 0) end
			return string.char(c)
		end))
	end;
end;
function Sealz:IsMouseOverFrame(UI: Frame)
	if not UI then
		return;
	end;
	local AbsPos: Vector2, AbsSize: Vector2 = UI.AbsolutePosition, UI.AbsoluteSize;
	if Mouse.X >= AbsPos.X and Mouse.X <= AbsPos.X + AbsSize.X and Mouse.Y >= AbsPos.Y and Mouse.Y <= AbsPos.Y + AbsSize.Y then
		return true;
	end;
end;
function Sealz:IsPress(Input: InputObject , Target: Enum.KeyCode)
	if Input.KeyCode == Target or Input.KeyCode.Name == Target or Input.UserInputType == Target or Input.UserInputType.Name == Target or Input.UserInputType == Sealz.InputResolve[Target] or Input.KeyCode == Sealz.InputResolve[Target] then
		return true;
	end;
end;
function Sealz:AddInput(UI: Frame , Callback: ()->any)
	local Button = Instance.new('ImageButton',UI);
	Button.ZIndex = UI.ZIndex + 10;
	Button.Size = UDim2.fromScale(1,1);
	Button.BackgroundTransparency = 1;
	Button.ImageTransparency = 1;
	Button.Image = "";
	if Callback then
        local Signal = Button.MouseButton1Click:Connect(function(...)
            if not Sealz.WatermarkItemDragging then Callback(...) end
        end);
		return Button , Signal;
	end;
	return Button;
end;
local BaseTween = TweenInfo.new(0.25);
local function NeverZenIsColorPickerObject(object)
    if object.Name == "ColorFrame" or object:FindFirstAncestor("ColorFrame") then return true end
    if object.Name == "FloatColorFrame" then return false end
    local popup = object:FindFirstAncestor("FloatColorFrame")
    if not popup then return false end
    if object.Parent == popup and object:IsA("UIStroke") then return false end
    if object.Name == "HexFrame" or object:FindFirstAncestor("HexFrame") then return false end
    return true
end
local NeverZenColorTweens = {}
Sealz.InterfaceAnimations = true
Sealz.InterfaceAnimationSpeed = 1
local function NeverZenAnimationTime(duration)
    return Sealz.InterfaceAnimations and (duration / math.max(0.1, Sealz.InterfaceAnimationSpeed)) or 0.001
end
function Sealz:Tween(UI: Frame , Info: TweenInfo , Property: {[string]:any})
    local source = Info or BaseTween
    local info = source
    if UI.Name ~= "NeverZenNotifyProgress" and source.Time > 0 then
        info = TweenInfo.new(math.max(0.001, NeverZenAnimationTime(source.Time)), source.EasingStyle,
            source.EasingDirection, source.RepeatCount, source.Reverses,
            source.DelayTime > 0 and NeverZenAnimationTime(source.DelayTime) or 0)
    end
	local Tween = TweenService:Create(UI, info, Property)
    local hasColor = false
    for _, value in pairs(Property) do
        if typeof(value) == "Color3" then hasColor = true; break end
    end
    if hasColor then
        local targets = {}
        for key, value in pairs(Property) do targets[key] = value end
        NeverZenColorTweens[Tween] = {object = UI, targets = targets, info = info, started = os.clock()}
        Tween.Completed:Connect(function() NeverZenColorTweens[Tween] = nil end)
    end
	Tween:Play()
	return Tween
end;
function Sealz:FinishColorTweens()
    local active = {}
    for tween, record in pairs(NeverZenColorTweens) do table.insert(active, {tween, record}) end
    for _, entry in ipairs(active) do
        local tween, record = entry[1], entry[2]
        if not NeverZenIsColorPickerObject(record.object) then
            NeverZenColorTweens[tween] = nil
            tween:Cancel()
            local remaining, other = math.max(0, record.info.Time - (os.clock() - record.started)), {}
            for property, value in pairs(record.targets) do
                if typeof(value) == "Color3" then
                    pcall(function() record.object[property] = value end)
                else
                    other[property] = value
                end
            end
            if next(other) then
                pcall(function()
                    if remaining > 0.01 then
                        TweenService:Create(record.object, TweenInfo.new(remaining, record.info.EasingStyle, record.info.EasingDirection), other):Play()
                    else
                        for property, value in pairs(other) do record.object[property] = value end
                    end
                end)
            end
        end
    end
end
function Sealz:AddDrag(InputFrame: Frame, MoveFrame: Frame, Speed : number,dragable: Signal, canStart)
	local dragToggle: boolean = false;
	local dragStart: Vector3 = nil;
	local startPos: UDim2 = nil;
	local Tween = TweenInfo.new(Speed);
	local updateInput = function(input)
		if dragable and not dragable:Get() then return end;
		local delta = input.Position - dragStart;
		local position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
			startPos.Y.Scale, startPos.Y.Offset + delta.Y);
		Sealz:Tween(MoveFrame,Tween,{
			Position = position
		});
	end;
	InputFrame.InputBegan:Connect(function(input)
        if dragable and not dragable:Get() then return end
        if canStart and not canStart(input) then return end
		if (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragToggle = true;
			dragStart = input.Position;
			startPos = MoveFrame.Position;
			local input_end;
			input_end = input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragToggle = false;
					input_end:Disconnect();
				end
			end)
		end
	end);
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if dragToggle then
				updateInput(input)
			end
		end
	end);
end;
function Sealz:Rounding(num: number, numDecimalPlaces: number)
	local mult = 10 ^ (numDecimalPlaces or 0);
	return math.floor(num * mult + 0.5) / mult;
end;
function Sealz:Format(Params,Fixed)
	Params = Params or {};
	local k = Params or {};
	for i,v in next , Fixed do
		k[i] = Params[i] or v;
	end;
	table.clear(Fixed);
	return k;
end;
function Sealz:GetCalculatePosition(planePos, planeNormal, rayOrigin, rayDirection)
	local n = planeNormal;
	local d = rayDirection;
	local v = rayOrigin - planePos;
	local num = (n.x * v.x) + (n.y * v.y) + (n.z * v.z);
	local den = (n.x * d.x) + (n.y * d.y) + (n.z * d.z);
	local a = -num / den;
	return rayOrigin + (a * rayDirection);
end;
function Sealz:AddShadow(Frame: Frame)
	local shadow = Instance.new('UIShadow',Frame);
	shadow.BlurRadius = UDim.new(0,15);
	shadow.Transparency = 0.5
	return function(value)
		if value then
			Sealz:Tween(shadow,TweenInfo.new(0.2),{
				Transparency = 0.5
			})
		else
			Sealz:Tween(shadow,TweenInfo.new(0.2),{
				Transparency = 1
			})
		end;
	end
end;
function Sealz:AddBlurring(Frame , Signal)
	local Part = Instance.new('Part',Sealz.BlurringHandle);
	local DepthOfField = Instance.new('DepthOfFieldEffect',Sealz.cloneref(game:GetService('Lighting')));
	local BlockMesh = Instance.new("BlockMesh");
	BlockMesh.Parent = Part;
	Part.Material = Enum.Material.SmoothPlastic;
	Part.Transparency = 1;
	Part.Reflectance = 0;
	Part.CastShadow = false;
	Part.Anchored = true;
	Part.CanCollide = false;
	Part.CanQuery = false;
	Part.CollisionGroup = Sealz.RandomString();
	Part.Size = Vector3.new(1, 1, 1) * 0.01;
	Part.Color = Color3.fromRGB(0,0,0);
	DepthOfField.Enabled = true;
	DepthOfField.FarIntensity = 0;
	DepthOfField.FocusDistance = 0;
	DepthOfField.InFocusRadius = 1000;
	DepthOfField.NearIntensity = 1;
	DepthOfField.Name = Sealz.RandomString();
	Part.Name = Sealz.RandomString();
	local disconnect;
	local set_index = function()
		Part.Parent = Sealz.BlurringHandle;
	end;
	local UpdateFunction = function()
		local IsWindowActive = Signal:Get();
		if IsWindowActive then
			Sealz:Tween(DepthOfField,TweenInfo.new(0.1),{
				NearIntensity = 1
			})
			Sealz:Tween(Part,TweenInfo.new(0.1),{
				Transparency = 1,
				Size = Vector3.new(1, 1, 1) * 0.01;
			})
			local status = pcall(set_index);
			if not status then
				Part = Part:Clone();
			end;
		else
			Sealz:Tween(DepthOfField,TweenInfo.new(0.1),{
				NearIntensity = 0
			})
			Sealz:Tween(Part,TweenInfo.new(0.1),{
				Size = Vector3.zero,
				Transparency = 1,
			})
			Part.Parent = nil;
			return;
		end;
		if IsWindowActive then
			local corner0 = Frame.AbsolutePosition;
			local corner1 = corner0 + Frame.AbsoluteSize;
			local ray0 = CurrentCamera.ScreenPointToRay(CurrentCamera,corner0.X, corner0.Y, 1);
			local ray1 = CurrentCamera.ScreenPointToRay(CurrentCamera,corner1.X, corner1.Y, 1);
			local planeOrigin = CurrentCamera.CFrame.Position + CurrentCamera.CFrame.LookVector * (0.05 - CurrentCamera.NearPlaneZ);
			local planeNormal = CurrentCamera.CFrame.LookVector;
			local pos0 = Sealz:GetCalculatePosition(planeOrigin, planeNormal, ray0.Origin, ray0.Direction);
			local pos1 = Sealz:GetCalculatePosition(planeOrigin, planeNormal, ray1.Origin, ray1.Direction);
			pos0 = CurrentCamera.CFrame:PointToObjectSpace(pos0);
			pos1 = CurrentCamera.CFrame:PointToObjectSpace(pos1);
			local size   = pos1 - pos0;
			local center = (pos0 + pos1) / 2;
			BlockMesh.Offset = center
			BlockMesh.Scale  = size / 0.0101;
			Part.CFrame = CurrentCamera.CFrame;
		end;
	end;
	local rbxsignal = CurrentCamera:GetPropertyChangedSignal('CFrame'):Connect(UpdateFunction)
	local loopThread = UserInputService.InputChanged:Connect(function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.MouseMovement or Input.UserInputType == Enum.UserInputType.Touch then
			pcall(UpdateFunction);
		end;
	end);
	local THREAD = task.spawn(function()
		while true do task.wait(0.1)
			pcall(UpdateFunction);
		end;
	end);
	disconnect = function()
		rbxsignal:Disconnect();
		loopThread:Disconnect();
		task.cancel(THREAD);
		Part:Destroy();
		DepthOfField:Destroy();
	end;
	Frame.Destroying:Connect(disconnect);
	return rbxsignal;
end;
function Sealz:OnKeyInputCallback(Key: Enum.KeyCode, Callback: () -> ())
	return UserInputService.InputBegan:Once(function(input,process)
		if not process and input.KeyCode == Key then
			Callback();
		end;
	end)
end
function Sealz:GetTextSize(text: TextLabel)
	return TextService:GetTextSize(text.Text:gsub("<.->", ""),text.TextSize , (text.Font ~= Enum.Font.Unknown and text.Font or Enum.Font.GothamMedium) , Vector2.new(math.huge,math.huge));
end;
function Sealz:OnShow(Frame: Frame,Follow: Frame)
	local Parent = Frame.Parent;
	if Follow.ClassName == "Frame" then
		local UPDATE = function()
			Frame.Visible = Follow.BackgroundTransparency <= 0.8;
			if Frame.Visible then
				Frame.Parent = Parent;
			else
				Frame.Parent = nil;
			end;
		end;
		Follow:GetPropertyChangedSignal("BackgroundTransparency"):Connect(UPDATE);
		UPDATE();
	end;
end;
Sealz.ThemeFloatRoots = setmetatable({}, {__mode = "k"})
local function NeverZenShieldPopup(frame)
    local shield = Instance.new("ImageButton")
    shield.Name = "NeverZenPopupInputShield"
    shield.BackgroundTransparency = 1
    shield.ImageTransparency = 1
    shield.AutoButtonColor = false
    shield.Selectable = false
    shield.Active = true
    shield.ZIndex = frame.ZIndex
    shield.Parent = Sealz.ScreenGui
    local function update()
        if not shield.Parent then return end
        local pos, size = frame.AbsolutePosition, frame.AbsoluteSize
        shield.Position = UDim2.fromOffset(pos.X, pos.Y)
        shield.Size = UDim2.fromOffset(size.X, size.Y)
        shield.ZIndex = frame.ZIndex
        shield.Visible = frame.Parent ~= nil and frame.Visible
    end
    for _, property in ipairs({"AbsolutePosition", "AbsoluteSize", "Visible", "Parent", "ZIndex"}) do
        frame:GetPropertyChangedSignal(property):Connect(update)
    end
    frame.Destroying:Connect(function() shield:Destroy() end)
    update()
end
local popupGui = Instance.new("ScreenGui")
popupGui.Name = "NeverZenPopupLayer"
popupGui.IgnoreGuiInset = SealzUI.IgnoreGuiInset
popupGui.ResetOnSpawn = false
popupGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
popupGui.DisplayOrder = SealzUI.DisplayOrder + 1
popupGui:SetAttribute("SealzLibraryInstance", true)
popupGui.Parent = SealzUI.Parent
SealzUI.Destroying:Connect(function() popupGui:Destroy() end)
local dimPopups = {}
local dimHosts = {}
local dimGeneration = 0
local function NeverZenSetPopupDim(root, visible)
    if (dimPopups[root] == true) == visible then return end
    dimPopups[root] = visible and true or nil
    dimGeneration += 1
    local generation = dimGeneration
    local shown = next(dimPopups) ~= nil
    local duration = NeverZenAnimationTime(0.16)
    for dim, state in pairs(dimHosts) do
        if state.tween then state.tween:Cancel() end
        if shown then dim.Visible = true end
        state.tween = TweenService:Create(dim, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = shown and 0.55 or 1,
        })
        state.tween:Play()
    end
    if not shown then
        task.delay(NeverZenAnimationTime(0.28), function()
            if generation ~= dimGeneration or next(dimPopups) then return end
            for dim in pairs(dimHosts) do dim.Visible = false end
        end)
    end
end
local function NeverZenRegisterDimHost(host)
    local dim = Instance.new("Frame")
    dim.Name = "NeverZenPopupDim"
    dim.BackgroundColor3 = Color3.new(0, 0, 0)
    dim.BackgroundTransparency = next(dimPopups) and 0.55 or 1
    dim.Visible = next(dimPopups) ~= nil
    dim.BorderSizePixel = 0
    dim.Size = UDim2.fromScale(1, 1)
    dim.ZIndex = 10000
    dim.Active = false
    dim.Parent = host
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 10)
    corner.Parent = dim
    dimHosts[dim] = {}
    dim.Destroying:Connect(function()
        local state = dimHosts[dim]
        if state and state.tween then state.tween:Cancel() end
        dimHosts[dim] = nil
    end)
end
local function NeverZenPopupMotion(root, closeDuration, slideOnly)
    root.Parent = popupGui
    local scale = Instance.new("UIScale")
    scale.Scale = slideOnly and 1 or 0.97
    scale.Parent = root
    local progress = Instance.new("NumberValue")
    progress.Value = 0
    progress.Parent = root
    local targetPosition = root.Position
    local opened = false
    local generation = 0
    local tween
    root.Visible = false
    local function render()
        local value = progress.Value
        scale.Scale = slideOnly and 1 or (0.97 + 0.03 * value)
        root.Position = targetPosition + UDim2.fromOffset(0, -(slideOnly and 12 or 6) * (1 - value))
    end
    progress.Changed:Connect(render)
    local motion = {}
    function motion:GetScale()
        return scale.Scale
    end
    function motion:SetPosition(position)
        targetPosition = position
        render()
    end
    function motion:SetVisible(value)
        value = value == true
        if opened == value then return end
        opened = value
        if slideOnly then NeverZenSetPopupDim(root, value) end
        generation += 1
        local current = generation
        if tween then tween:Cancel(); tween = nil end
        local target = value and 1 or 0
        if slideOnly then
            if value and not root.Visible then progress.Value = 0 end
            target = value and 1 or (progress.Value - 8 / 12)
        end
        if value then root.Visible = true end
        if not Sealz.InterfaceAnimations then
            progress.Value = value and 1 or 0
            root.Visible = value
            return
        end
        local duration = NeverZenAnimationTime(slideOnly and 0.25 or (value and 0.28 or (closeDuration or 0.22)))
        tween = TweenService:Create(progress, TweenInfo.new(duration, slideOnly and Enum.EasingStyle.Quart or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Value = target})
        tween:Play()
        if not value then
            task.delay(duration + (slideOnly and NeverZenAnimationTime(0.03) or 0), function()
                if current == generation and root.Parent and not opened then root.Visible = false end
            end)
        end
    end
    root.Destroying:Connect(function()
        if slideOnly then NeverZenSetPopupDim(root, false) end
        generation += 1
        if tween then tween:Cancel() end
    end)
    return motion
end
function Sealz:CreateFloatWindow(zindex,custom,smooth,animatePopup)
	local FloatFrame = Instance.new("Frame")
    Sealz.ThemeFloatRoots[FloatFrame] = true
	local UIStroke = Instance.new("UIStroke")
	local UIShadow = Instance.new("UIShadow")
	local UICorner = Instance.new("UICorner")
	local UIListLayout = Instance.new("UIListLayout")
	FloatFrame.Name = "FloatFrame"
	FloatFrame.Parent = Sealz.ScreenGui
	FloatFrame.BackgroundColor3 = Sealz.Theme.Background
	FloatFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	FloatFrame.BorderSizePixel = 0
	FloatFrame.ClipsDescendants = true
	FloatFrame.Position = UDim2.new(1,1,1,1)
	FloatFrame.Size = UDim2.new(0,0,0,0)
	FloatFrame.ZIndex = (zindex and zindex + 700) or math.random(525,1250);
	FloatFrame.BackgroundTransparency = 1;
    local popupMotion
    if animatePopup then
        popupMotion = NeverZenPopupMotion(FloatFrame, Twnf.Time)
    elseif smooth then
        FloatFrame.Visible = false
    else
        Sealz:OnShow(FloatFrame, FloatFrame)
    end
	UIStroke.Color = Sealz.Theme.Stroke
	UIStroke.Parent = FloatFrame
	UIShadow.BlurRadius = UDim.new(0, 20)
	UIShadow.Transparency = 0.500
	UIShadow.Parent = FloatFrame
	UICorner.Parent = FloatFrame
	UIListLayout.Parent = FloatFrame
	UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	local Signal = CreateSignal(false);
    if smooth and not animatePopup then
        local visibilityGeneration = 0
        Signal:Connect(function(visible)
            if visible ~= Signal:Get() then return end
            visibilityGeneration += 1
            local generation = visibilityGeneration
            if visible then
                FloatFrame.Visible = true
            else
                task.delay(NeverZenAnimationTime(Twnf.Time), function()
                    if visibilityGeneration == generation and FloatFrame.Parent and not Signal:Get() then
                        FloatFrame.Visible = false
                    end
                end)
            end
        end)
    end

	local Regsisiter = Sealz:CreateBlockHandler(FloatFrame,Signal);
	Regsisiter.Signal = Signal;
	Regsisiter.BaseX = 200;
	Regsisiter.Root = FloatFrame;
    Regsisiter.BackgroundTransparency = 0
    Regsisiter.VerticalPadding = 5
    local function contentSize()
        local whole = math.floor(Regsisiter.VerticalPadding)
        local fraction = Regsisiter.VerticalPadding - whole
        local camera = workspace.CurrentCamera
        local viewportHeight = camera and camera.ViewportSize.Y or 1080
        return UDim2.new(0, Regsisiter.BaseX, fraction / math.max(1, viewportHeight), UIListLayout.AbsoluteContentSize.Y / (popupMotion and popupMotion:GetScale() or 1) + whole)
    end
	if custom then
		UIListLayout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
            if Regsisiter.ImmediateLayout then
                FloatFrame.Size = contentSize()
            else
                Sealz:Tween(FloatFrame,Twnf,{Size = contentSize()})
            end
		end)
	end;
	Signal:Connect(function(value)
        if value ~= Signal:Get() then return end
		if value then
			FloatFrame.Size = contentSize()
		end;
		Sealz:Tween(FloatFrame,Twnf,{
			BackgroundTransparency = value and (0.075 + 0.925 * Regsisiter.BackgroundTransparency) or 1;
		})
		Sealz:Tween(UIStroke,Twnf,{
			Transparency = value and Regsisiter.BackgroundTransparency or 1;
		})
		Sealz:Tween(UIShadow,Twnf,{
			Transparency = value and not Regsisiter.DisableShadow and (0.5 + 0.5 * Regsisiter.BackgroundTransparency) or 1;
		})
	end);
    function Regsisiter:SetKeybindListPadding()
        self.VerticalPadding = 0.6
        self.DisableShadow = true
        UIShadow.Transparency = 1
        UICorner.TopLeftRadius = UDim.new(0, 12)
        UICorner.TopRightRadius = UDim.new(0, 12)
        UICorner.BottomLeftRadius = UDim.new(0, 12)
        UICorner.BottomRightRadius = UDim.new(0, 12)
        local padding = FloatFrame:FindFirstChild("KeybindListPadding")
        if not padding then
            padding = Instance.new("UIPadding")
            padding.Name = "KeybindListPadding"
            padding.Parent = FloatFrame
        end
        local function updatePadding()
            local scale = 0.3 / math.max(1, FloatFrame.AbsoluteSize.Y)
            if math.abs(padding.PaddingTop.Scale - scale) > 0.000001 then
                padding.PaddingTop = UDim.new(scale, 0)
                padding.PaddingBottom = UDim.new(scale, 0)
            end
        end
        FloatFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(updatePadding)
        updatePadding()
        if custom then
            Sealz:Tween(FloatFrame, Twnf, {Size = contentSize()})
        end
    end
    function Regsisiter:SetBackgroundTransparency(value)
        self.BackgroundTransparency = math.clamp(tonumber(value) or 0, 0, 0.75)
        if Signal:Get() then
            Sealz:Tween(FloatFrame, Twnf, {BackgroundTransparency = 0.075 + 0.925 * self.BackgroundTransparency})
            Sealz:Tween(UIStroke, Twnf, {Transparency = self.BackgroundTransparency})
            Sealz:Tween(UIShadow, Twnf, {Transparency = self.DisableShadow and 1 or (0.5 + 0.5 * self.BackgroundTransparency)})
        end
    end
	function Regsisiter:SetWindow(value)
		if Signal:Get() == value then
			return
		end
        if popupMotion then popupMotion:SetVisible(value) end
		Signal:Fire(value);
	end;
	function Regsisiter:SetPosition(d)
        if popupMotion then popupMotion:SetPosition(d) else FloatFrame.Position = d end
	end;
	function Regsisiter:GetPosition()
		return FloatFrame.Position
	end
	function Regsisiter:GetValue()
		return FloatFrame.Position
	end
	function Regsisiter:SetValue(d)
		FloatFrame.Position = d;
	end
	function Regsisiter:SetSize(d)
		FloatFrame.Size = d;
	end;
	return Regsisiter;
end;
function Sealz:Line(frame: Frame)
end;
local BlankFn = function() end;
local NeverZenIconAtlas = {["align-vertical-distribute-center"]="1,175,0",["chevron-down"]="1,650,0",["list-restart"]="1,850,250",["table-cells-split"]="2,150,0",["gavel"]="1,250,700",["dna-off"]="1,600,225",["refresh-ccw-dot"]="1,575,800",["venus"]="2,225,225",["bean"]="1,50,350",["circle-question-mark"]="1,675,25",["folder-code"]="1,500,425",["bolt"]="1,50,400",["heater"]="1,75,925",["feather"]="1,825,50",["align-horizontal-distribute-center"]="1,50,75",["grip-vertical"]="1,175,800",["pill-bottle"]="1,375,925",["person-standing"]="1,850,450",["badge-swiss-franc"]="1,325,50",["between-horizontal-end"]="1,100,325",["file-braces-corner"]="1,650,225",["rotate-cw"]="1,950,475",["house-plus"]="1,725,300",["bus-front"]="1,425,125",["shield-ellipsis"]="1,650,850",["between-vertical-end"]="1,50,375",["globe-lock"]="1,550,425",["tags"]="2,50,125",["concierge-bell"]="1,25,725",["bookmark-minus"]="1,300,200",["plant-pot"]="1,825,500",["file-down"]="1,300,575",["picture-in-picture"]="1,500,800",["messages-square"]="1,950,225",["scissors"]="1,525,925",["file-check-corner"]="1,500,375",["phone-call"]="1,775,525",["anchor"]="1,100,100",["hand-helping"]="1,900,100",["text-wrap"]="2,200,50",["birdhouse"]="1,325,125",["wifi-off"]="2,100,400",["cloud-alert"]="1,175,550",["message-square"]="1,175,975",["cloud-download"]="1,75,650",["folder-plus"]="1,100,825",["cctv-off"]="1,225,375",["notebook-dot"]="1,525,700",["mirror-round"]="1,500,675",["user-round"]="2,225,200",["pointer"]="1,500,825",["between-horizontal-start"]="1,75,350",["chevrons-up-down"]="1,325,325",["brush"]="1,50,475",["message-circle-more"]="1,775,375",["parentheses"]="1,600,675",["book-up-2"]="1,450,50",["flame"]="1,900,25",["chevrons-up"]="1,300,350",["square-dashed"]="1,775,900",["square-mouse-pointer"]="1,775,925",["superscript"]="2,50,50",["signal"]="1,750,800",["wifi-cog"]="2,175,325",["hexagon"]="1,25,975",["navigation-2-off"]="1,750,475",["eye-off"]="1,250,600",["arrows-up-from-line"]="1,250,75",["file-code-corner"]="1,425,450",["square-centerline-dashed-horizontal"]="1,925,725",["panels-right-bottom"]="1,725,550",["scaling"]="1,875,575",["hash"]="1,650,350",["arrow-left-from-line"]="1,100,175",["ship"]="1,800,725",["ticket-percent"]="2,250,25",["calendar-clock"]="1,100,450",["x"]="2,225,300",["non-binary"]="1,550,675",["voicemail"]="2,0,450",["presentation"]="1,350,975",["tree-palm"]="2,25,300",["badge"]="1,250,125",["captions-off"]="1,50,525",["align-vertical-justify-center"]="1,100,75",["download"]="1,275,550",["mouse-right"]="1,525,675",["lens-convex"]="1,775,300",["shrimp-off"]="1,550,975",["focus"]="1,700,225",["diamond-percent"]="1,150,650",["arrow-big-up"]="1,150,100",["volume-x"]="2,375,100",["mouse-pointer-click"]="1,575,625",["face-slightly-smiling-plus"]="1,75,775",["hard-drive"]="1,700,300",["grid-2x2-x"]="1,300,675",["package-minus"]="1,775,475",["cloud"]="1,475,275",["pipette"]="1,950,375",["corner-left-down"]="1,350,425",["badge-cent"]="1,250,100",["cloud-lightning"]="1,750,0",["user-round-pen"]="2,325,100",["arrow-left-to-line"]="1,50,225",["book-open-text"]="1,75,400",["monitor-cloud"]="1,450,725",["parking-meter"]="1,550,725",["cat"]="1,250,350",["heart-handshake"]="1,250,750",["dam"]="1,575,225",["trees"]="2,350,0",["ham"]="1,75,900",["circle-pause"]="1,125,550",["chess-king"]="1,100,525",["bean-off"]="1,75,325",["clef-alto"]="1,350,350",["separator-horizontal"]="1,650,825",["ambulance"]="1,200,0",["globe-code"]="1,575,400",["citrus"]="1,400,300",["phone-missed"]="1,700,600",["calendar-off"]="1,525,50",["chart-column"]="1,550,75",["battery-medium"]="1,200,200",["square-minus"]="1,800,900",["star-check"]="1,950,875",["decimals-arrow-left"]="1,300,500",["folder-output"]="1,150,775",["menu"]="1,950,200",["bangladeshi-taka"]="1,100,275",["image-down"]="1,525,500",["terminal"]="2,0,200",["building-complex-plus"]="1,500,50",["circle-dot-dashed"]="1,425,250",["medal"]="1,200,925",["cake-slice"]="1,325,225",["git-graph"]="1,875,100",["armchair"]="1,75,150",["tickets"]="2,100,175",["qr-code"]="1,775,575",["copy"]="1,475,300",["goal"]="1,450,525",["book-bookmark"]="1,375,100",["trending-down"]="2,325,25",["creative-commons"]="1,175,600",["layers-arrow-down"]="1,300,750",["ev-charger"]="1,375,475",["user-star"]="2,150,275",["road"]="1,750,650",["nfc"]="1,575,650",["align-center-horizontal"]="1,0,100",["car"]="1,550,50",["notebook-tabs"]="1,475,750",["ear"]="1,850,0",["videotape"]="2,100,350",["sun-moon"]="2,50,25",["chart-scatter"]="1,300,325",["podium"]="1,550,775",["toolbox"]="2,200,100",["calendar"]="1,325,250",["calendar-cog"]="1,75,475",["gallery-horizontal"]="1,500,450",["clipboard-x"]="1,25,675",["list-sort-ascending"]="1,825,275",["book-open"]="1,50,425",["circle-pile"]="1,75,600",["rectangle-ellipsis"]="1,775,600",["badge-plus"]="1,25,325",["badge-info"]="1,125,225",["file-headphone"]="1,250,625",["bow-arrow"]="1,50,450",["clipboard-pen-line"]="1,125,575",["user-round-key"]="2,375,50",["folder-search"]="1,25,900",["utensils-crossed"]="2,25,400",["arrow-up"]="1,275,50",["arrow-up-from-dot"]="1,125,175",["align-vertical-justify-start"]="1,50,125",["layers-minus"]="1,250,800",["pause"]="1,500,775",["shrub"]="1,925,625",["flag"]="1,0,900",["biceps-flexed"]="1,0,425",["align-horizontal-distribute-end"]="1,25,100",["donut"]="1,450,375",["calendar-plus-2"]="1,500,75",["move-vertical"]="1,900,325",["file-pen-line"]="1,0,875",["badge-russian-ruble"]="1,350,25",["radius"]="1,525,825",["pilcrow"]="1,400,900",["corner-left-up"]="1,325,450",["georgian-lari"]="1,200,750",["cable"]="1,350,200",["book-user"]="1,400,100",["square-arrow-down"]="1,950,675",["circle-plus"]="1,25,650",["view"]="2,75,375",["cctv"]="1,200,400",["circle-arrow-left"]="1,150,500",["square-off"]="1,750,950",["octagon-alert"]="1,300,925",["panel-bottom-dashed"]="1,450,800",["book-a"]="1,450,25",["align-end-vertical"]="1,75,50",["thumbs-up"]="2,50,200",["globe"]="1,475,500",["rabbit"]="1,725,625",["layers-plus"]="1,225,825",["door-stairwell"]="1,325,500",["banknote-arrow-down"]="1,75,300",["message-square-off"]="1,375,775",["dice-4"]="1,0,800",["message-circle-x"]="1,625,525",["folder-x"]="1,875,75",["message-circle-warning"]="1,650,500",["map"]="1,350,775",["move"]="1,875,350",["arrow-up-left"]="1,75,225",["award"]="1,25,300",["arrow-down-wide-narrow"]="1,175,100",["unfold-horizontal"]="2,50,325",["lens-concave"]="1,800,275",["zoom-out"]="2,250,300",["motorbike"]="1,775,425",["music-4"]="1,800,425",["zoom-in"]="2,275,275",["shield-x"]="1,900,625",["file-volume"]="1,400,500",["disc-3"]="1,700,125",["file-signal"]="1,700,200",["columns-4"]="1,175,575",["archive-x"]="1,125,100",["zodiac-virgo"]="2,300,250",["square-dashed-kanban"]="1,950,725",["mouse-pointer-2"]="1,625,575",["clock-arrow-up"]="1,325,400",["clock-fading"]="1,275,450",["pencil-sparkles"]="1,950,350",["library-big"]="1,725,350",["vegan"]="2,300,150",["star-plus"]="1,850,975",["file-check"]="1,475,400",["clef-bass"]="1,325,375",["message-circle-plus"]="1,725,425",["user-key"]="2,150,250",["credit-card-plus"]="1,100,675",["zodiac-pisces"]="2,400,150",["fast-forward"]="1,875,0",["user-pen"]="2,75,325",["chess-knight"]="1,75,550",["wifi-pen"]="2,75,425",["files"]="1,300,600",["send-to-back"]="1,700,775",["alarm-clock"]="1,50,50",["microscope"]="1,750,425",["zodiac-libra"]="2,450,100",["zodiac-leo"]="2,475,75",["zodiac-gemini"]="2,50,475",["shopping-basket"]="1,725,800",["send"]="1,675,800",["smartphone"]="1,825,750",["square-dashed-bottom"]="1,975,700",["zodiac-aries"]="2,125,400",["zodiac-aquarius"]="2,150,375",["land-plot"]="1,575,475",["wind-arrow-down"]="2,450,75",["germ-off"]="1,175,775",["brush-cleaning"]="1,75,450",["skip-back"]="1,625,925",["x-line-top"]="2,250,275",["book-audio"]="1,400,75",["octagon-minus"]="1,275,950",["file-scan"]="1,775,125",["cupcake"]="1,650,150",["midi-port"]="1,700,475",["message-square-dashed"]="1,525,625",["shield-check"]="1,725,775",["worm"]="2,325,200",["chevrons-left"]="1,400,250",["workflow"]="2,350,175",["umbrella"]="2,175,200",["skip-forward"]="1,600,950",["clipboard-copy"]="1,225,475",["map-pin-off"]="1,600,525",["arrow-up-from-line"]="1,100,200",["circle-chevron-up"]="1,550,125",["wine-off"]="2,400,125",["wine"]="2,375,150",["circle-small"]="1,600,100",["align-vertical-space-between"]="1,0,175",["lamp-desk"]="1,700,350",["circle-arrow-up"]="1,0,650",["zap"]="2,175,350",["beaker"]="1,100,300",["timeline"]="2,75,200",["panel-left-right-dashed"]="1,300,950",["wifi-sync"]="2,50,450",["paintbrush"]="1,550,700",["sliders-vertical"]="1,900,675",["broccoli"]="1,150,375",["wifi-high"]="2,150,350",["wifi"]="2,475,50",["chevron-up"]="1,525,125",["triangles-centerline-dashed-horizontal"]="2,150,200",["whistle"]="2,225,275",["pen-tool"]="1,375,900",["database-check"]="1,475,325",["wheat-off"]="2,275,225",["form"]="1,750,200",["pencil-ruler"]="1,975,325",["dna"]="1,575,250",["arrow-big-down-dash"]="1,50,175",["chart-area"]="1,175,425",["bug-off"]="1,0,525",["wheat"]="2,250,250",["weight-tilde"]="2,325,175",["card-sim"]="1,500,100",["weight"]="2,300,200",["server-crash"]="1,575,900",["map-pin-search"]="1,500,625",["flask-round"]="1,775,150",["eye-dashed"]="1,275,575",["webcam-off"]="2,425,75",["ellipse"]="1,650,200",["spell-check"]="1,875,725",["webcam"]="2,400,100",["waypoints"]="2,450,50",["popcorn"]="1,475,850",["blocks"]="1,200,250",["waves-vertical"]="2,475,25",["layer-arrow-up"]="1,350,700",["microchip"]="1,775,400",["waves-ladder"]="2,0,475",["badge-minus"]="1,75,275",["cloud-sun"]="1,550,200",["circle"]="1,450,250",["shield-alert"]="1,775,725",["waves-horizontal"]="2,25,450",["phone-incoming"]="1,725,575",["map-minus"]="1,750,375",["waves-arrow-down"]="2,75,400",["watch"]="2,100,375",["separator-vertical"]="1,625,850",["washing-machine"]="2,125,350",["heart-minus"]="1,225,775",["scan-square"]="1,650,800",["ampersands"]="1,150,50",["wand-sparkles"]="2,200,275",["user-search"]="2,200,225",["magnet"]="1,250,850",["fence"]="1,800,75",["wallpaper"]="2,225,250",["square-user-round"]="1,875,900",["wallet-minimal"]="2,275,200",["wallet-cards"]="2,300,175",["sunrise"]="2,100,0",["strikethrough"]="2,0,25",["calendar-days"]="1,50,500",["folder-bookmark"]="1,600,325",["wallet"]="2,250,225",["banknote-arrow-up"]="1,50,325",["layout-arrow-right"]="1,150,900",["vote"]="2,325,150",["dollar-sign"]="1,500,325",["message-square-quote"]="1,325,825",["volume-off"]="2,400,75",["ruler-dimension-line"]="1,750,675",["volume-1"]="2,450,25",["list-minus"]="1,950,150",["cloud-hail"]="1,0,725",["volume"]="2,350,125",["eye-closed"]="1,300,550",["app-window-mac"]="1,225,0",["volleyball"]="2,475,0",["ellipsis"]="1,600,250",["copy-check"]="1,600,175",["clock-arrow-right"]="1,350,375",["satellite"]="1,575,850",["bookmark-plus"]="1,250,250",["virus"]="2,25,425",["folder-key"]="1,275,650",["coffee"]="1,325,425",["circle-power"]="1,700,0",["ligature"]="1,650,425",["hourglass"]="1,825,200",["tickets-plane"]="2,125,150",["folder-git"]="1,375,550",["video"]="2,125,325",["bomb"]="1,25,425",["layers-2"]="1,325,725",["battery-full"]="1,250,150",["sparkle"]="1,600,975",["line-dot-bottom-vertical"]="1,550,525",["chart-gantt"]="1,525,100",["folder-tree"]="1,925,25",["command"]="1,125,625",["badge-dollar-sign"]="1,200,150",["align-start-vertical"]="1,0,150",["briefcase-conveyor-belt"]="1,275,250",["message-circle-question-mark"]="1,700,450",["vibrate"]="2,175,275",["bluetooth-off"]="1,150,300",["venus-and-mars"]="2,250,200",["square-square"]="1,800,950",["cannabis"]="1,75,500",["equal-approximately-not"]="1,550,300",["book"]="1,350,150",["grip-horizontal"]="1,200,775",["circle-minus"]="1,225,450",["audio-waveform"]="1,50,275",["moon-star"]="1,900,300",["arrow-down-narrow-wide"]="1,0,250",["ghost"]="1,125,825",["database-backup"]="1,500,300",["wand"]="2,175,300",["receipt-turkish-lira"]="1,850,525",["vector-polygon"]="2,350,100",["calendar-minus-2"]="1,575,0",["copy-minus"]="1,575,200",["vault"]="2,375,75",["folder-input"]="1,325,600",["book-image"]="1,200,275",["badge-x"]="1,275,100",["mouse-left"]="1,700,500",["tag-plus"]="2,125,50",["shirt"]="1,775,750",["van"]="2,425,25",["server-off"]="1,550,925",["move-up"]="1,925,300",["message-circle-dashed"]="1,825,325",["utensils"]="2,0,425",["plug-2"]="1,675,650",["users-round"]="2,75,350",["chess-rook"]="1,0,625",["brackets"]="1,500,25",["calendar-heart"]="1,0,550",["list-ordered"]="1,900,200",["users"]="2,50,375",["star-x"]="1,975,875",["mic-off"]="1,875,300",["user-x"]="2,125,300",["arrow-big-left"]="1,250,0",["square-split-horizontal"]="1,850,900",["triangle-alert"]="2,250,100",["user-round-x"]="2,250,175",["clover"]="1,425,325",["sun-snow"]="2,25,50",["sofa"]="1,725,850",["user-round-search"]="2,275,150",["handbag"]="1,800,200",["funnel-x"]="1,600,350",["map-pin"]="1,425,700",["clock-2"]="1,625,100",["calendar-fold"]="1,25,525",["fish-off"]="1,200,700",["baby"]="1,325,25",["database-x"]="1,375,425",["fold-vertical"]="1,650,275",["user-round-group"]="2,400,25",["hop"]="1,925,100",["face-angry"]="1,200,650",["user-round-cog"]="2,425,0",["cigarette"]="1,225,425",["calendar-chevrons-right"]="1,125,425",["user-round-check"]="2,0,400",["user-round-arrow-left"]="2,25,375",["diamond-plus"]="1,125,675",["refrigerator"]="1,475,900",["file-chart-column"]="1,575,300",["triangle-dashed"]="2,225,125",["git-pull-request-closed"]="1,775,200",["badge-check"]="1,225,125",["user-minus"]="2,100,300",["user-lock"]="2,125,275",["layers-arrow-up"]="1,275,775",["plug-zap"]="1,650,675",["heading-4"]="1,450,550",["chess-queen"]="1,25,600",["graduation-cap"]="1,400,575",["grid-3x2"]="1,250,725",["zodiac-sagittarius"]="2,375,175",["square-dashed-x-corner"]="1,825,850",["square-dashed-bottom-code"]="1,675,975",["clock-7"]="1,500,225",["ethernet-port"]="1,425,425",["scan-text"]="1,625,825",["user-group"]="2,175,225",["shower-head"]="1,600,925",["equal-not"]="1,500,350",["user-cog"]="2,200,200",["move-down"]="1,300,900",["clock-arrow-down"]="1,400,325",["ticket-slash"]="2,200,75",["ruler"]="1,725,700",["settings-2"]="1,975,525",["user"]="2,100,325",["circle-user-round"]="1,525,175",["usb-c-port"]="2,275,125",["layers"]="1,200,850",["list-filter"]="1,125,950",["map-pin-check"]="1,700,425",["egg-off"]="1,725,125",["upload"]="2,300,100",["cog"]="1,300,450",["dog"]="1,525,300",["unplug"]="2,325,75",["swords"]="2,75,50",["spotlight"]="1,725,875",["panel-right-dashed"]="1,950,325",["signal-zero"]="1,775,775",["paper-bag"]="1,675,600",["truck-electric"]="2,75,275",["unlink"]="2,350,50",["check-line"]="1,225,400",["university"]="2,400,0",["bubbles"]="1,25,500",["bot"]="1,100,400",["chart-bar-increasing"]="1,100,500",["ungroup"]="2,0,375",["playing-card"]="1,750,575",["air-vent"]="1,75,0",["unfold-vertical"]="2,25,350",["dot"]="1,300,525",["ice-cream-cone"]="1,600,425",["mouth"]="1,450,750",["file-symlink"]="1,600,300",["clipboard-paste"]="1,150,550",["chevron-last"]="1,600,50",["book-heart"]="1,225,250",["undo-2"]="2,125,250",["circle-parking"]="1,150,525",["globe-check"]="1,600,375",["cloud-check"]="1,125,600",["panel-left"]="1,275,975",["circle-chevron-right"]="1,575,100",["undo"]="2,75,300",["underline"]="2,150,225",["squares-unite"]="1,900,900",["arrow-down-up"]="1,200,75",["git-fork"]="1,900,75",["forward"]="1,725,225",["brain-circuit"]="1,475,50",["between-vertical-start"]="1,25,400",["database"]="1,325,475",["panel-right"]="1,900,375",["umbrella-off"]="2,200,175",["type-outline"]="2,250,125",["flower"]="1,725,200",["log-out"]="1,350,750",["git-branch-plus"]="1,50,900",["clipboard-minus"]="1,175,525",["file-text"]="1,550,350",["trending-up"]="2,275,75",["fire-extinguisher"]="1,225,675",["fan"]="1,0,850",["table-rows-split"]="2,50,100",["milk-off"]="1,650,525",["tv-minimal"]="2,300,75",["cloud-upload"]="1,500,250",["banknote"]="1,400,0",["turntable"]="2,375,0",["message-circle-dashed-check"]="1,850,300",["drumstick"]="1,50,775",["turkish-lira"]="2,0,350",["calendar-search"]="1,425,150",["tube-lotion"]="2,25,325",["line-dot-top-vertical"]="1,475,600",["bell-ring"]="1,150,275",["circle-chevron-left"]="1,600,75",["truck"]="2,50,300",["arrow-down"]="1,125,150",["arrow-up-down"]="1,150,150",["folder-dot"]="1,450,475",["trophy"]="2,100,250",["case-lower"]="1,400,200",["whole-word"]="2,200,300",["monitor"]="1,925,275",["disc-2"]="1,725,100",["trending-up-down"]="2,300,50",["folder-cog"]="1,475,450",["user-shield"]="2,175,250",["triangle"]="2,175,175",["tv-minimal-play"]="2,325,50",["circle-stop"]="1,550,150",["align-vertical-space-around"]="1,25,150",["switch-camera"]="2,125,0",["tree-deciduous"]="2,50,275",["square-chart-gantt"]="1,875,775",["arrow-big-down"]="1,25,200",["circle-parking-off"]="1,175,500",["calendar-x-2"]="1,375,200",["user-plus"]="2,50,350",["move-diagonal-2"]="1,400,800",["bandage"]="1,125,250",["gallery-horizontal-end"]="1,525,425",["panel-top-dashed"]="1,825,450",["transgender"]="2,125,200",["chess-bishop"]="1,125,500",["tram-front"]="2,150,175",["train-front-tunnel"]="2,225,100",["train-front"]="2,200,125",["refresh-cw-off"]="1,525,850",["audio-lines"]="1,75,250",["traffic-cone"]="2,275,50",["tractor"]="2,300,25",["toothbrush"]="2,150,150",["tower-control"]="2,0,300",["rocket"]="1,675,725",["fish"]="1,150,750",["ear-off"]="1,0,825",["touchpad-off"]="2,75,225",["save-check"]="1,500,925",["touchpad"]="2,50,250",["torus"]="2,100,200",["printer"]="1,900,450",["megaphone-off"]="1,175,950",["tornado"]="2,125,175",["arrow-big-right"]="1,200,50",["section"]="1,750,725",["file-clock"]="1,450,425",["toothbrush-sparkles"]="2,175,125",["toy-brick"]="2,325,0",["square-chevron-down"]="1,800,850",["dice-1"]="1,75,725",["drill"]="1,200,625",["app-window"]="1,200,25",["robot-vacuum"]="1,700,700",["hand-metal"]="1,875,125",["tool-case"]="2,225,75",["spell-check-2"]="1,900,700",["toilet"]="2,250,50",["squirrel"]="1,825,975",["list-plus"]="1,875,225",["toggle-left"]="2,300,0",["rotate-ccw-key"]="1,525,875",["timer-reset"]="2,25,250",["chart-pie"]="1,325,300",["paw-print"]="1,475,800",["timer"]="2,0,275",["copy-slash"]="1,525,250",["wind"]="2,425,100",["ticket-x"]="2,175,100",["layout-panel-left"]="1,950,125",["moon"]="1,875,325",["circle-percent"]="1,100,575",["ticket-minus"]="2,275,0",["circle-arrow-out-down-right"]="1,100,550",["square-x"]="1,825,950",["italic"]="1,150,875",["chart-column-increasing"]="1,600,25",["layout-freeform"]="1,100,950",["step-forward"]="1,900,950",["message-square-diff"]="1,500,650",["a-arrow-down"]="1,0,0",["broom-sparkles"]="1,125,400",["sticker"]="1,975,900",["tic-tac-toe"]="2,25,225",["move-left"]="1,250,950",["thermometer-sun"]="2,125,125",["thermometer-snowflake"]="2,150,100",["thermometer"]="2,100,150",["theater"]="2,175,75",["import"]="1,300,725",["badge-turkish-lira"]="1,300,75",["square-terminal"]="1,925,850",["file-music"]="1,50,825",["logs"]="1,325,775",["beef"]="1,375,50",["faucet"]="1,850,25",["file-user"]="1,450,450",["text-quote"]="2,250,0",["square-radical"]="1,750,975",["lightbulb"]="1,600,475",["image-upscale"]="1,375,650",["book-type"]="1,475,25",["text-cursor-input"]="2,50,175",["signpost-big"]="1,700,850",["text-cursor"]="2,25,200",["cloudy"]="1,450,300",["helicopter"]="1,50,950",["square-percent"]="1,900,825",["text-align-justify"]="2,100,125",["navigation-off"]="1,700,525",["arrow-left"]="1,25,250",["car-taxi-front"]="1,575,25",["text-align-end"]="2,125,100",["mouth-off"]="1,475,725",["chevrons-right-left"]="1,375,275",["text-align-center"]="2,150,75",["test-tubes"]="2,175,50",["test-tube-diagonal"]="2,225,0",["brick-wall-fire"]="1,400,125",["square-stack"]="1,775,975",["tent"]="2,25,175",["square-dimensions"]="1,750,925",["face-slightly-smiling"]="1,50,800",["align-end-horizontal"]="1,100,25",["layer-arrow-down"]="1,375,675",["equal"]="1,475,375",["megaphone"]="1,150,975",["calendar-x"]="1,350,225",["telescope"]="2,75,125",["ice-cream-bowl"]="1,625,400",["egg"]="1,700,150",["tangent"]="2,125,75",["save-off"]="1,475,950",["ship-cargo"]="1,850,675",["circle-pound-sterling"]="1,0,675",["video-off"]="2,150,300",["japanese-yen"]="1,50,975",["tally-3"]="2,200,0",["tag"]="2,75,100",["tally-1"]="2,25,150",["library"]="1,700,375",["file-terminal"]="1,575,325",["circle-chevron-down"]="1,625,50",["accessibility"]="1,50,0",["route"]="1,900,525",["square-library"]="1,875,825",["amphora"]="1,125,75",["hourglass-cog"]="1,850,175",["tally-2"]="2,0,175",["tablets"]="2,150,25",["tablet-smartphone"]="2,0,150",["building-complex"]="1,475,75",["remove-formatting"]="1,425,950",["sheet"]="1,850,650",["circle-check-big"]="1,675,0",["table-properties"]="2,75,75",["table-of-contents"]="2,100,50",["map-pinned"]="1,400,725",["corner-down-left"]="1,400,375",["circuit-board"]="1,425,275",["table-columns-split"]="2,125,25",["table-cells-merge"]="2,0,125",["table-2"]="2,25,100",["table"]="2,25,125",["folder-open-dot"]="1,200,725",["book-dashed"]="1,300,175",["syringe"]="2,50,75",["lasso"]="1,400,650",["bluetooth"]="1,100,350",["tree-pine"]="2,0,325",["receipt-indian-rupee"]="1,375,975",["swiss-franc"]="2,0,100",["shield-plus"]="1,975,550",["sunset"]="2,75,25",["sun-medium"]="2,75,0",["sun-dim"]="2,0,50",["can-soda"]="1,225,350",["flask-conical"]="1,800,125",["power"]="1,375,950",["funnel"]="1,575,375",["square-star"]="1,975,800",["folder-sync"]="1,950,0",["monitor-pc"]="1,300,875",["zodiac-ophiuchus"]="2,425,125",["subscript"]="2,50,0",["stretch-vertical"]="2,25,0",["arrow-up-narrow-wide"]="1,50,250",["fishing-hook"]="1,125,775",["stretch-horizontal"]="2,0,0",["maximize-2"]="1,250,875",["stone"]="1,950,975",["frame"]="1,700,250",["calendar-arrow-down"]="1,225,325",["clock-12"]="1,650,75",["star-minus"]="1,900,925",["heart"]="1,100,900",["sticky-note-x"]="1,950,950",["images"]="1,325,700",["lollipop"]="1,300,800",["book-text"]="1,500,0",["chart-no-axes-column-increasing"]="1,425,200",["lamp-floor"]="1,675,375",["file-plus-corner"]="1,850,50",["image"]="1,350,675",["equal-approximately"]="1,525,325",["badge-euro"]="1,175,175",["bike"]="1,450,0",["angle"]="1,75,125",["gap-vertical"]="1,300,650",["sticky-note-check"]="1,950,925",["sticky-note"]="1,925,975",["stethoscope"]="1,875,975",["step-back"]="1,925,925",["star-off"]="1,875,950",["option"]="1,900,350",["banknote-check"]="1,25,350",["scroll-text"]="1,950,525",["server-plus"]="1,525,950",["repeat"]="1,925,475",["star"]="1,950,900",["stamp"]="1,975,850",["toggle-right"]="2,275,25",["file-x"]="1,350,550",["ferris-wheel"]="1,775,100",["camera-off"]="1,275,300",["squircle"]="1,850,950",["search-slash"]="1,825,650",["repeat-off"]="1,950,450",["squares-exclude"]="1,975,825",["square-user"]="1,850,925",["group"]="1,125,850",["square-text"]="1,900,875",["battery"]="1,125,275",["mic-audio-lines"]="1,900,275",["tent-tree"]="2,50,150",["square-split-vertical"]="1,825,925",["rectangle-horizontal"]="1,725,650",["spade"]="1,625,950",["square-slash"]="1,900,850",["screen-share-off"]="1,475,975",["bitcoin"]="1,300,150",["square-scissors"]="1,950,800",["battery-plus"]="1,175,225",["database-search"]="1,400,400",["square-round-corner"]="1,975,775",["file-diff"]="1,350,525",["joystick"]="1,975,75",["square-plus"]="1,800,925",["square-play"]="1,825,900",["spline-pointer"]="1,850,750",["square-pilcrow"]="1,850,875",["axis-3d"]="1,350,0",["square-pi"]="1,875,850",["message-square-share"]="1,275,875",["binoculars"]="1,400,50",["square-pause"]="1,950,775",["calendar-range"]="1,450,125",["square-parking"]="1,975,750",["rose"]="1,600,800",["euro"]="1,400,450",["mail-minus"]="1,150,950",["square-m"]="1,850,850",["square-kanban"]="1,900,800",["square-function"]="1,925,775",["pyramid"]="1,800,550",["clipboard-pen"]="1,100,600",["bottle-wine"]="1,75,425",["alarm-clock-off"]="1,100,0",["square-equal"]="1,975,725",["list"]="1,650,450",["square-dot"]="1,700,975",["square-arrow-right"]="1,750,875",["dome"]="1,475,350",["badge-pound-sterling"]="1,0,350",["bookmark-check"]="1,325,175",["square-divide"]="1,725,950",["wrench-off"]="2,300,225",["shopping-bag"]="1,750,775",["a-arrow-up"]="1,25,0",["clock-check"]="1,300,425",["shrink"]="1,950,600",["chevrons-down"]="1,475,175",["vibrate-off"]="2,200,250",["face-grinning"]="1,150,700",["zodiac-cancer"]="2,100,425",["square-code"]="1,700,950",["file-code"]="1,400,475",["square-chevron-up"]="1,725,925",["carton-off"]="1,450,150",["credit-card-reader"]="1,75,700",["paintbrush-vertical"]="1,575,675",["cassette-tape"]="1,325,275",["battery-low"]="1,225,175",["square-chevron-left"]="1,775,875",["receipt-japanese-yen"]="1,975,400",["signpost"]="1,675,875",["snail"]="1,800,775",["calendar-arrow-up"]="1,200,350",["landmark"]="1,550,500",["fish-symbol"]="1,175,725",["trash-off"]="2,100,225",["loader"]="1,575,525",["bold"]="1,75,375",["dice-2"]="1,50,750",["file-type"]="1,500,400",["clipboard-clock"]="1,250,450",["beer"]="1,325,100",["lectern"]="1,825,250",["square-centerline-dashed-vertical"]="1,900,750",["square-bottom-dashed-scissors"]="1,950,700",["square-bookmark"]="1,975,675",["binary"]="1,425,25",["move-diagonal"]="1,375,825",["square-asterisk"]="1,650,975",["door-closed"]="1,375,450",["square-arrow-up-right"]="1,700,925",["layout-template"]="1,900,175",["rows-4"]="1,800,625",["piano"]="1,575,725",["square-arrow-right-exit"]="1,775,850",["bookmark-off"]="1,275,225",["hand-heart"]="1,925,75",["square-arrow-right-enter"]="1,800,825",["scan-qr-code"]="1,700,750",["message-square-check"]="1,575,575",["square-arrow-out-up-right"]="1,825,800",["square-arrow-out-up-left"]="1,850,775",["monitor-play"]="1,275,900",["brain"]="1,425,100",["square-arrow-out-down-left"]="1,900,725",["server-cog"]="1,600,875",["square-arrow-down-right"]="1,975,650",["key"]="1,850,200",["clock-11"]="1,675,50",["gap-horizontal"]="1,325,625",["ticket-plus"]="2,225,50",["arrow-up-0-1"]="1,225,75",["bell-electric"]="1,250,175",["square"]="1,800,975",["heading"]="1,375,625",["book-open-check"]="1,100,375",["panel-top-close"]="1,850,425",["lasso-select"]="1,425,625",["sprout"]="1,675,925",["spray-can"]="1,700,900",["sport-shoe"]="1,750,850",["shield-off"]="1,525,975",["bus"]="1,400,150",["search-alert"]="1,900,575",["audio-lines-x"]="1,100,225",["chart-no-axes-gantt"]="1,350,275",["file-spreadsheet"]="1,650,250",["percent"]="1,875,425",["clipboard-list"]="1,200,500",["speech"]="1,925,675",["contact-round"]="1,750,25",["speaker"]="1,950,650",["keyboard-off"]="1,800,250",["sparkles"]="1,975,625",["file-badge"]="1,700,175",["battery-warning"]="1,150,250",["mail-question-mark"]="1,925,200",["arrow-down-from-line"]="1,50,200",["briefcase"]="1,200,325",["biohazard"]="1,375,75",["rectangle-circle"]="1,800,575",["braces"]="1,525,0",["scale-3d"]="1,925,525",["panel-top-bottom-dashed"]="1,875,400",["mail-x"]="1,850,275",["square-dashed-mouse-pointer"]="1,925,750",["square-sparkles"]="1,875,875",["lock-open"]="1,425,675",["file-play"]="1,875,25",["pizza"]="1,925,400",["list-indent-decrease"]="1,100,975",["arrow-up-wide-narrow"]="1,325,0",["soup"]="1,675,900",["clock-5"]="1,550,175",["solar-panel"]="1,700,875",["rotate-ccw"]="1,475,925",["align-horizontal-justify-center"]="1,150,0",["soap-dispenser-droplet"]="1,750,825",["antenna"]="1,50,150",["memory-stick"]="1,975,175",["scan-eye"]="1,800,650",["snowflake"]="1,775,800",["square-check"]="1,825,825",["heart-plus"]="1,175,825",["smartphone-nfc"]="1,850,725",["map-pin-minus-inside"]="1,650,475",["git-merge"]="1,825,150",["gallery-vertical-end"]="1,450,500",["square-dashed-plus"]="1,900,775",["hand-coins"]="1,0,975",["zodiac-capricorn"]="2,75,450",["wifi-low"]="2,125,375",["sliders-horizontal"]="1,925,650",["clock"]="1,225,500",["file-pen"]="1,900,0",["git-compare-arrows"]="1,950,25",["cloud-sun-rain"]="1,575,175",["align-horizontal-justify-start"]="1,100,50",["power-off"]="1,400,925",["mail-badge"]="1,225,875",["skull"]="1,575,975",["calendar-plus"]="1,475,100",["siren"]="1,650,900",["arrow-down-z-a"]="1,150,125",["bath"]="1,300,100",["signature"]="1,725,825",["unlink-2"]="2,375,25",["signal-medium"]="1,800,750",["shopping-cart-minus"]="1,700,825",["folder-check"]="1,575,350",["signal-low"]="1,825,725",["book-key"]="1,175,300",["ribbon"]="1,775,625",["microwave"]="1,725,450",["calculator"]="1,275,275",["gallery-vertical"]="1,425,525",["sigma"]="1,875,675",["shuffle"]="1,900,650",["square-dashed-text"]="1,875,800",["map-pin-pen"]="1,575,550",["move-up-left"]="1,975,250",["shrimp"]="1,975,575",["folder-heart"]="1,350,575",["hard-drive-upload"]="1,725,275",["monitor-speaker"]="1,225,950",["shopping-cart-plus"]="1,675,850",["arrow-up-a-z"]="1,175,125",["package"]="1,650,600",["square-dashed-top-solid"]="1,850,825",["ship-wheel"]="1,825,700",["shield-user"]="1,925,600",["shield-question-mark"]="1,950,575",["swatch-book"]="2,25,75",["receipt-cent"]="1,425,925",["spool"]="1,775,825",["folder-archive"]="1,625,300",["folder-symlink"]="1,0,925",["can"]="1,200,375",["ban"]="1,175,200",["message-square-x"]="1,200,950",["paint-roller"]="1,600,650",["git-pull-request-draft"]="1,700,275",["archive"]="1,100,125",["shield-lock"]="1,575,925",["shield-keyhole"]="1,600,900",["shield-half"]="1,625,875",["circle-slash-2"]="1,650,50",["shield-cog-corner"]="1,700,800",["cake"]="1,300,250",["cloud-rain"]="1,625,125",["chart-bar"]="1,50,550",["shield-cog"]="1,675,825",["wrench"]="2,275,250",["shield-ban"]="1,750,750",["shield"]="1,875,650",["shelving-unit"]="1,800,700",["flag-triangle-right"]="1,25,875",["shell"]="1,825,675",["gamepad-directional"]="1,375,575",["bell"]="1,125,300",["share"]="1,875,625",["shapes"]="1,925,575",["music-3"]="1,825,400",["chart-bar-big"]="1,150,450",["user-check"]="2,225,175",["proportions"]="1,850,500",["settings"]="1,950,550",["plane"]="1,850,475",["webhook-off"]="2,375,125",["carrot"]="1,475,125",["square-arrow-left"]="1,925,700",["file-cog"]="1,375,500",["circle-dashed"]="1,500,175",["server"]="1,500,975",["send-horizontal"]="1,725,750",["search-x"]="1,800,675",["germ"]="1,150,800",["squares-subtract"]="1,925,875",["search-code"]="1,850,625",["dices"]="1,775,50",["split"]="1,800,800",["list-sort-descending"]="1,800,300",["search"]="1,775,700",["forklift"]="1,775,175",["scroll"]="1,925,550",["alarm-clock-minus"]="1,0,75",["heart-x"]="1,125,875",["eraser"]="1,450,400",["square-sigma"]="1,925,825",["screen-share"]="1,975,500",["bluetooth-connected"]="1,175,275",["rotate-ccw-square"]="1,500,900",["chart-no-axes-column"]="1,400,225",["cannabis-off"]="1,100,475",["folder-kanban"]="1,300,625",["lighthouse"]="1,575,500",["mars-stroke"]="1,325,800",["roller-coaster"]="1,625,775",["school"]="1,575,875",["scan-search"]="1,675,775",["file-box"]="1,675,200",["pickaxe"]="1,550,750",["paint-bucket"]="1,625,625",["glass-water"]="1,650,325",["mic"]="1,800,375",["glasses"]="1,625,350",["piggy-bank"]="1,475,825",["scan-face"]="1,775,675",["cuboid"]="1,700,100",["cloud-off"]="1,675,75",["check-check"]="1,250,375",["activity"]="1,25,25",["axe"]="1,0,325",["plane-takeoff"]="1,875,450",["scan-box"]="1,825,625",["cloud-rain-wind"]="1,650,100",["scan-barcode"]="1,850,600",["scan"]="1,600,850",["copy-x"]="1,500,275",["file-axis-3d"]="1,725,150",["radical"]="1,650,700",["chart-column-decreasing"]="1,625,0",["play-off"]="1,800,525",["bug-play"]="1,550,0",["align-vertical-distribute-start"]="1,125,50",["save-plus"]="1,975,475",["waves-arrow-up"]="2,50,425",["tally-5"]="2,150,50",["headset"]="1,300,700",["save"]="1,950,500",["saudi-riyal"]="1,550,875",["circle-divide"]="1,475,200",["satellite-dish"]="1,600,825",["sandwich"]="1,625,800",["salad"]="1,650,775",["life-buoy"]="1,675,400",["sailboat"]="1,675,750",["external-link"]="1,325,525",["volume-2"]="2,425,50",["battery-charging"]="1,275,125",["russian-ruble"]="1,700,725",["square-arrow-up-left"]="1,725,900",["brick-wall-shield"]="1,375,150",["footprints"]="1,800,150",["rows-3"]="1,825,600",["building"]="1,450,100",["rows-2"]="1,850,575",["router"]="1,875,550",["route-off"]="1,925,500",["tag-x"]="2,100,75",["book-alert"]="1,425,50",["link-2"]="1,375,700",["astroid"]="1,200,125",["bell-minus"]="1,225,200",["image-up"]="1,400,625",["closed-caption"]="1,200,525",["drum"]="1,75,750",["arrow-up-z-a"]="1,300,25",["sun"]="2,0,75",["rotate-cw-fading-clock"]="1,425,975",["rotate-cw-clock"]="1,450,950",["file-key"]="1,150,725",["rotate-ccw-clock"]="1,550,850",["rotate-3d"]="1,575,825",["scissors-line-dashed"]="1,550,900",["house-wifi"]="1,700,325",["robot-arm"]="1,725,675",["rewind"]="1,800,600",["ticket-check"]="2,0,250",["combine"]="1,150,600",["reply"]="1,825,575",["replace-all"]="1,900,500",["mountain"]="1,725,475",["mars"]="1,300,825",["picture-in-picture-2"]="1,525,775",["radio-off"]="1,625,725",["flower-2"]="1,750,175",["replace"]="1,875,525",["squares-intersect"]="1,950,850",["repeat-2"]="1,975,425",["repeat-1"]="1,400,975",["keyboard-music"]="1,825,225",["star-half"]="1,925,900",["playing-cards-fan"]="1,725,600",["code-xml"]="1,375,375",["pencil-line"]="1,325,950",["mails"]="1,775,350",["brain-cog"]="1,450,75",["tablet"]="2,175,0",["regex"]="1,450,925",["pi"]="1,600,700",["trash"]="2,75,250",["book-down"]="1,275,200",["hdmi-port"]="1,550,450",["trailer"]="2,250,75",["case-upper"]="1,350,250",["circle-fading-arrow-up"]="1,300,375",["refresh-cw"]="1,500,875",["croissant"]="1,0,775",["phone"]="1,625,675",["computer"]="1,50,700",["barcode"]="1,375,25",["pin"]="1,975,350",["redo"]="1,600,775",["bed"]="1,425,0",["circle-arrow-right"]="1,25,625",["divide"]="1,625,200",["grape"]="1,375,600",["rectangle-vertical"]="1,700,675",["party-popper"]="1,525,750",["file-chart-pie"]="1,525,350",["rectangle-goggles"]="1,750,625",["file-x-corner"]="1,375,525",["dice-6"]="1,800,25",["receipt-swiss-franc"]="1,900,475",["blender"]="1,250,200",["receipt-russian-ruble"]="1,925,450",["zap-off"]="2,200,325",["square-check-big"]="1,850,800",["receipt-euro"]="1,400,950",["receipt"]="1,825,550",["ratio"]="1,450,900",["laptop-minimal"]="1,475,575",["rat"]="1,475,875",["rainbow"]="1,500,850",["map-pin-minus"]="1,625,500",["omega"]="1,925,325",["chart-spline"]="1,275,350",["message-square-more"]="1,400,750",["radio-receiver"]="1,600,750",["chart-candlestick"]="1,25,575",["radio"]="1,550,800",["arrow-down-a-z"]="1,75,175",["radiation"]="1,675,675",["radar"]="1,700,650",["move-horizontal"]="1,275,925",["file-sliders"]="1,675,225",["quote"]="1,750,600",["square-exclamation-point"]="1,950,750",["cup-soda"]="1,675,125",["puzzle"]="1,825,525",["projector"]="1,875,475",["sword"]="2,100,25",["printer-check"]="1,950,400",["map-pin-x"]="1,450,675",["earth"]="1,800,50",["slice"]="1,950,625",["dice-3"]="1,25,775",["milk"]="1,625,550",["mouse-pointer-ban"]="1,600,600",["crown"]="1,725,75",["circle-slash"]="1,625,75",["circle-star"]="1,575,125",["rotate-cw-square"]="1,975,450",["atom"]="1,150,175",["package-x"]="1,675,575",["bed-double"]="1,25,375",["pound-sterling"]="1,425,900",["circle-dot"]="1,400,275",["file-exclamation-point"]="1,275,600",["hand-fist"]="1,975,25",["message-circle-code"]="1,875,275",["folder-git-2"]="1,400,525",["message-square-code"]="1,550,600",["popsicle"]="1,450,875",["towel-rack"]="2,25,275",["layout-grid"]="1,75,975",["arrow-big-left-dash"]="1,0,225",["plus"]="1,600,725",["dumbbell"]="1,25,800",["plug"]="1,625,700",["playing-cards"]="1,700,625",["houses"]="1,650,375",["scale"]="1,900,550",["play"]="1,775,550",["flashlight"]="1,850,75",["panel-top-open"]="1,800,475",["plane-landing"]="1,900,425",["pin-off"]="1,325,975",["notebook"]="1,425,800",["redo-2"]="1,650,725",["pill"]="1,350,950",["square-menu"]="1,825,875",["pilcrow-left"]="1,450,850",["monitor-smartphone"]="1,250,925",["laptop"]="1,450,600",["scan-line"]="1,725,725",["clock-4"]="1,575,150",["square-arrow-up"]="1,675,950",["book-minus"]="1,125,350",["file-question-mark"]="1,800,100",["chevrons-left-right"]="1,425,225",["phone-off"]="1,675,625",["save-pen"]="1,450,975",["arrow-down-to-line"]="1,225,50",["phone-forwarded"]="1,750,550",["refresh-ccw"]="1,550,825",["venetian-mask"]="2,275,175",["calendar-check-2"]="1,175,375",["phi"]="1,825,475",["spline"]="1,825,775",["banknote-x"]="1,0,375",["git-pull-request-create-arrow"]="1,750,225",["pentagon"]="1,900,400",["circle-check"]="1,650,25",["pencil-off"]="1,300,975",["caravan"]="1,525,75",["pen-off"]="1,400,875",["pen-line"]="1,425,850",["hand-platter"]="1,850,150",["pc-case"]="1,450,825",["timer-off"]="2,50,225",["arrow-big-right-dash"]="1,225,25",["bed-single"]="1,0,400",["parasol"]="1,625,650",["paperclip"]="1,650,625",["backpack"]="1,300,50",["calendar-minus"]="1,550,25",["panels-left-bottom"]="1,750,525",["panel-top"]="1,775,500",["panel-right-open"]="1,925,350",["mic-signal"]="1,850,325",["arrow-down-right"]="1,275,0",["panel-right-close"]="1,975,300",["letters"]="1,750,325",["wifi-zero"]="2,25,475",["panel-left-open"]="1,325,925",["panel-left-dashed"]="1,350,900",["map-pin-plus"]="1,525,600",["hard-drive-download"]="1,750,250",["image-off"]="1,475,550",["panel-bottom-close"]="1,475,775",["panel-bottom"]="1,400,850",["panda"]="1,500,750",["engine"]="1,575,275",["square-chevron-right"]="1,750,900",["mail-search"]="1,900,225",["package-search"]="1,700,550",["bone-fracture"]="1,0,450",["package-plus"]="1,725,525",["package-open"]="1,750,500",["crop"]="1,800,0",["package-2"]="1,825,425",["lambda"]="1,750,300",["ampersand"]="1,175,25",["ad"]="1,0,50",["shopping-cart"]="1,650,875",["align-vertical-justify-end"]="1,75,100",["origami"]="1,850,400",["alarm-smoke"]="1,25,75",["orbit"]="1,875,375",["file-input"]="1,175,700",["clock-8"]="1,475,250",["hand-grab"]="1,950,50",["cloud-cog"]="1,100,625",["blend"]="1,275,175",["hd"]="1,575,425",["radio-tower"]="1,575,775",["list-tree"]="1,725,375",["droplet"]="1,125,700",["line-squiggle"]="1,450,625",["eye"]="1,225,625",["octagon-pause"]="1,250,975",["square-dashed-x"]="1,800,875",["banana"]="1,150,225",["gpu"]="1,425,550",["message-square-heart"]="1,450,700",["nut-off"]="1,350,875",["circle-equal"]="1,350,325",["face-slightly-frowning"]="1,100,750",["nut"]="1,325,900",["notepad-text-dashed"]="1,400,825",["notepad-text"]="1,375,850",["text-initial"]="2,0,225",["arrow-up-right"]="1,25,275",["maximize"]="1,225,900",["leafy-green"]="1,850,225",["message-square-dot"]="1,475,675",["file-chart-line"]="1,550,325",["columns-3-cog"]="1,225,525",["newspaper"]="1,600,625",["network"]="1,625,600",["minimize-2"]="1,600,575",["nepali-rupee"]="1,650,575",["navigation-2"]="1,725,500",["cone"]="1,0,750",["navigation"]="1,675,550",["file-image"]="1,200,675",["music-2"]="1,850,375",["palette"]="1,525,725",["barrel"]="1,350,50",["gallery-thumbnails"]="1,475,475",["move-up-right"]="1,950,275",["cpu"]="1,200,575",["move-right"]="1,225,975",["thumbs-down"]="2,75,175",["merge"]="1,925,225",["hamburger"]="1,50,925",["move-down-right"]="1,325,875",["hat-glasses"]="1,625,375",["code"]="1,350,400",["move-down-left"]="1,350,850",["move-3d"]="1,425,775",["mail-check"]="1,200,900",["mouse-pointer"]="1,550,650",["carton"]="1,425,175",["mouse-off"]="1,675,525",["kanban"]="1,950,100",["bone"]="1,475,0",["apple"]="1,175,50",["rocking-chair"]="1,650,750",["bot-off"]="1,125,375",["circle-arrow-out-down-left"]="1,125,525",["database-arrow-down"]="1,550,250",["folder"]="1,850,100",["circle-arrow-out-up-left"]="1,75,575",["mop"]="1,825,375",["cable-car"]="1,375,175",["arrow-down-left"]="1,25,225",["square-activity"]="1,650,950",["message-square-text"]="1,250,900",["cigarette-off"]="1,250,400",["monitor-up"]="1,975,225",["message-circle"]="1,600,550",["circle-arrow-out-up-right"]="1,50,600",["car-battery"]="1,0,575",["monitor-stop"]="1,200,975",["fold-horizontal"]="1,675,250",["shovel"]="1,625,900",["calendar-1"]="1,250,300",["cloud-moon"]="1,700,50",["square-arrow-out-down-right"]="1,875,750",["monitor-pause"]="1,325,850",["clock-plus"]="1,250,475",["circle-euro"]="1,325,350",["cloud-snow"]="1,600,150",["anvil"]="1,25,175",["arrow-big-up-dash"]="1,175,75",["monitor-off"]="1,350,825",["log-in"]="1,375,725",["monitor-dot"]="1,400,775",["monitor-cog"]="1,425,750",["monitor-check"]="1,475,700",["list-checks"]="1,300,775",["chevrons-down-up"]="1,500,150",["clipboard-plus"]="1,75,625",["circle-x"]="1,475,225",["list-end"]="1,175,900",["minus"]="1,550,625",["list-collapse"]="1,200,875",["chevrons-right"]="1,350,300",["audio-lines-off"]="1,125,200",["message-square-reply"]="1,300,850",["corner-down-right"]="1,375,400",["milestone"]="1,675,500",["summary"]="2,25,25",["lamp-wall-down"]="1,650,400",["mic-vocal"]="1,825,350",["layout-arrow-down"]="1,175,875",["ellipsis-vertical"]="1,625,225",["globe-off"]="1,525,450",["square-stop"]="1,950,825",["arrow-up-1-0"]="1,200,100",["align-horizontal-justify-end"]="1,125,25",["scan-heart"]="1,750,700",["align-vertical-distribute-end"]="1,150,25",["heart-crack"]="1,275,725",["airplay"]="1,50,25",["case-sensitive"]="1,375,225",["messages-circle"]="1,975,200",["message-square-warning"]="1,225,925",["monitor-x"]="1,950,250",["bell-check"]="1,300,125",["database-minus"]="1,450,350",["square-pen"]="1,925,800",["message-square-plus"]="1,350,800",["message-square-lock"]="1,425,725",["dice-5"]="1,825,0",["octagon"]="1,950,300",["ticket"]="2,150,125",["folder-lock"]="1,250,675",["message-circle-off"]="1,750,400",["briefcase-plus"]="1,225,300",["bookmark"]="1,200,300",["message-circle-heart"]="1,800,350",["utility-pole"]="2,450,0",["message-circle-check"]="1,900,250",["chart-bar-decreasing"]="1,125,475",["database-plus"]="1,425,375",["calendar-sync"]="1,400,175",["funnel-plus"]="1,625,325",["store"]="1,975,975",["circle-arrow-down"]="1,175,475",["notebook-pen"]="1,500,725",["egg-fried"]="1,750,100",["compass"]="1,100,650",["keyboard"]="1,775,275",["corner-right-up"]="1,275,500",["map-pin-x-inside"]="1,475,650",["printer-3d"]="1,975,375",["user-round-plus"]="2,300,125",["panel-left-close"]="1,375,875",["crosshair"]="1,750,50",["pilcrow-right"]="1,425,875",["user-round-minus"]="2,350,75",["mailbox"]="1,800,325",["indian-rupee"]="1,250,775",["mail-plus"]="1,950,175",["mail-pen"]="1,975,150",["bell-off"]="1,200,225",["mail-clock"]="1,175,925",["mouse-pointer-2-off"]="1,650,550",["drone"]="1,175,650",["slash"]="1,975,600",["credit-card-x"]="1,50,725",["aperture"]="1,0,200",["arrow-right-left"]="1,300,0",["mail"]="1,825,300",["vector-square"]="2,325,125",["circle-gauge"]="1,250,425",["circle-alert"]="1,200,450",["check"]="1,200,425",["text-search"]="2,225,25",["arrow-down-to-dot"]="1,250,25",["monitor-down"]="1,375,800",["lock-keyhole-open"]="1,475,625",["chef-hat"]="1,175,450",["lock-keyhole"]="1,450,650",["lock"]="1,400,700",["file-archive"]="1,750,125",["signal-high"]="1,850,700",["inbox"]="1,275,750",["locate-fixed"]="1,550,550",["locate"]="1,500,600",["image-play"]="1,450,575",["align-horizontal-space-between"]="1,50,100",["loader-pinwheel"]="1,600,500",["calendar-check"]="1,150,400",["database-zap"]="1,350,450",["droplets"]="1,100,725",["loader-circle"]="1,625,475",["broom"]="1,100,425",["corner-right-down"]="1,300,475",["layout-list"]="1,975,100",["file-search"]="1,725,175",["list-video"]="1,700,400",["alarm-clock-plus"]="1,75,25",["circle-dollar-sign"]="1,450,225",["usb"]="2,250,150",["house"]="1,675,350",["receipt-pound-sterling"]="1,950,425",["list-music"]="1,925,175",["list-indent-increase"]="1,975,125",["id-card"]="1,550,475",["mouse"]="1,500,700",["minimize"]="1,575,600",["list-clock"]="1,225,850",["list-chevrons-up-down"]="1,250,825",["galaxy"]="1,550,400",["list-chevrons-down-up"]="1,275,800",["book-x"]="1,375,125",["mirror-rectangular"]="1,525,650",["list-check"]="1,325,750",["link-2-off"]="1,400,675",["link"]="1,350,725",["headphone-off"]="1,350,650",["asterisk"]="1,225,100",["line-style"]="1,425,650",["octagon-x"]="1,975,275",["languages"]="1,525,525",["line-dot-right-horizontal"]="1,500,575",["alarm-clock-check"]="1,25,50",["guitar"]="1,100,875",["dock"]="1,550,275",["beer-off"]="1,350,75",["scooter"]="1,500,950",["square-parking-off"]="1,725,975",["notebook-text"]="1,450,775",["arrow-right-to-line"]="1,275,25",["clef-treble"]="1,300,400",["tally-4"]="2,175,25",["zodiac-taurus"]="2,325,225",["leaf"]="1,875,200",["door-open"]="1,350,475",["flag-triangle-left"]="1,50,850",["grid-3x3"]="1,225,750",["file"]="1,325,575",["layout-panel-top"]="1,925,150",["pocket-knife"]="1,575,750",["book-copy"]="1,325,150",["castle"]="1,275,325",["car-front"]="1,600,0",["clock-alert"]="1,425,300",["reply-all"]="1,850,550",["cloud-moon-rain"]="1,725,25",["clipboard-type"]="1,50,650",["layout-dashboard"]="1,125,925",["list-todo"]="1,750,350",["printer-x"]="1,925,425",["bird"]="1,350,100",["list-start"]="1,775,325",["lamp-wall-up"]="1,625,425",["a-large-small"]="1,0,25",["lamp-ceiling"]="1,725,325",["lamp"]="1,600,450",["map-plus"]="1,375,750",["key-square"]="1,875,175",["file-chart-column-increasing"]="1,600,275",["kayak"]="1,925,125",["database-arrow-up"]="1,525,275",["arrow-right-from-line"]="1,0,275",["flame-kindling"]="1,925,0",["square-power"]="1,775,950",["iv-bag"]="1,75,950",["bring-to-front"]="1,175,350",["iteration-cw"]="1,100,925",["iteration-ccw"]="1,125,900",["bell-plus"]="1,175,250",["inspection-panel"]="1,175,850",["info"]="1,200,825",["infinity"]="1,225,800",["folders"]="1,825,125",["mail-warning"]="1,875,250",["image-plus"]="1,425,600",["image-minus"]="1,500,525",["id-card-lanyard"]="1,575,450",["bridge"]="1,325,200",["chart-line"]="1,500,125",["file-lock"]="1,125,750",["cast"]="1,300,300",["circle-fading-plus"]="1,275,400",["clock-10"]="1,700,25",["undo-dot"]="2,100,275",["target"]="2,100,100",["list-filter-plus"]="1,150,925",["house-plug"]="1,750,275",["drama"]="1,225,600",["house-heart"]="1,775,250",["baseline"]="1,325,75",["martini"]="1,275,850",["contrast"]="1,675,100",["hotel"]="1,875,150",["candy-off"]="1,150,425",["hospital"]="1,900,125",["book-check"]="1,350,125",["heart-off"]="1,200,800",["book-lock"]="1,150,325",["highlighter"]="1,975,50",["briefcase-medical"]="1,250,275",["calendars"]="1,300,275",["text-align-start"]="2,75,150",["heart-pulse"]="1,150,850",["hop-off"]="1,950,75",["warehouse"]="2,150,325",["sticky-notes"]="1,975,950",["drafting-compass"]="1,250,575",["save-all"]="1,525,900",["file-braces"]="1,625,250",["heading-6"]="1,400,600",["heading-5"]="1,425,575",["heading-3"]="1,475,525",["heading-2"]="1,500,500",["fishing-rod"]="1,100,800",["book-headphones"]="1,250,225",["credit-card"]="1,25,750",["heading-1"]="1,525,475",["haze"]="1,600,400",["hard-hat"]="1,675,325",["shredder"]="1,575,950",["panel-bottom-open"]="1,425,825",["door-closed-package"]="1,400,425",["eject"]="1,675,175",["credit-card-check"]="1,150,625",["balloon"]="1,200,175",["map-pin-plus-inside"]="1,550,575",["bookmark-x"]="1,225,275",["badge-question-mark"]="1,375,0",["pen"]="1,350,925",["hand"]="1,825,175",["candy-cane"]="1,175,400",["hammer"]="1,25,950",["grip"]="1,150,825",["gamepad-2"]="1,400,550",["file-type-corner"]="1,525,375",["grid-2x2-check"]="1,350,625",["grid-2x2"]="1,275,700",["globe-x"]="1,500,475",["shield-minus"]="1,550,950",["circle-off"]="1,200,475",["dessert"]="1,225,575",["eclipse"]="1,775,75",["church"]="1,275,375",["git-pull-request-create"]="1,725,250",["cylinder"]="1,600,200",["badge-japanese-yen"]="1,100,250",["columns-3"]="1,200,550",["receipt-text"]="1,875,500",["git-merge-conflict"]="1,850,125",["git-compare"]="1,925,50",["git-commit-vertical"]="1,975,0",["git-commit-horizontal"]="1,0,950",["file-output"]="1,25,850",["disc-album"]="1,675,150",["circle-ellipsis"]="1,375,300",["arrow-down-0-1"]="1,125,125",["captions"]="1,25,550",["git-branch"]="1,25,925",["gift"]="1,100,850",["philippine-peso"]="1,800,500",["badge-alert"]="1,275,75",["gem"]="1,225,725",["folder-pen"]="1,125,800",["cross"]="1,775,25",["gauge"]="1,275,675",["chevron-right"]="1,550,100",["sticky-note-minus"]="1,925,950",["square-arrow-down-left"]="1,625,975",["share-2"]="1,900,600",["gamepad"]="1,350,600",["fullscreen"]="1,650,300",["fuel"]="1,675,275",["folder-up"]="1,900,50",["folder-search-2"]="1,50,875",["folder-root"]="1,75,850",["chess-pawn"]="1,50,575",["folder-open"]="1,175,750",["briefcase-business"]="1,300,225",["folder-minus"]="1,225,700",["message-circle-reply"]="1,675,475",["cloud-sync"]="1,525,225",["triangle-right"]="2,200,150",["folder-clock"]="1,550,375",["folder-closed"]="1,525,400",["mop-sparkles"]="1,850,350",["type"]="2,225,150",["webhook"]="2,350,150",["flask-conical-off"]="1,825,100",["align-horizontal-distribute-start"]="1,0,125",["flashlight-off"]="1,875,50",["flag-off"]="1,75,825",["pointer-off"]="1,525,800",["turtle"]="2,350,25",["camera"]="1,250,325",["fingerprint-pattern"]="1,250,650",["film"]="1,275,625",["git-pull-request"]="1,675,300",["bluetooth-searching"]="1,125,325",["arrow-up-to-line"]="1,0,300",["squircle-dashed"]="1,875,925",["clock-3"]="1,600,125",["badge-percent"]="1,50,300",["face-expressionless"]="1,175,675",["file-video-camera"]="1,425,475",["file-up"]="1,475,425",["grid-2x2-plus"]="1,325,650",["file-stack"]="1,625,275",["box"]="1,25,475",["file-search-corner"]="1,750,150",["clock-1"]="1,725,0",["file-heart"]="1,225,650",["house-cog"]="1,800,225",["space"]="1,650,925",["file-minus-corner"]="1,100,775",["file-minus"]="1,75,800",["file-digit"]="1,325,550",["corner-up-left"]="1,250,525",["clock-6"]="1,525,200",["zodiac-scorpio"]="2,350,200",["key-round"]="1,900,150",["headphones"]="1,325,675",["tv"]="2,275,100",["factory"]="1,25,825",["face-neutral"]="1,125,725",["rss"]="1,775,650",["expand"]="1,350,500",["at-sign"]="1,175,150",["map-pin-check-inside"]="1,725,400",["sticky-note-off"]="1,900,975",["music"]="1,775,450",["handshake"]="1,775,225",["earth-lock"]="1,825,25",["circle-user"]="1,500,200",["copy-plus"]="1,550,225",["droplet-off"]="1,150,675",["virus-off"]="2,50,400",["line-dot-left-horizontal"]="1,525,550",["disc"]="1,650,175",["diff"]="1,750,75",["search-check"]="1,875,600",["clipboard-check"]="1,275,425",["columns-2"]="1,250,500",["diamond-minus"]="1,175,625",["clipboard"]="1,0,700",["align-center-vertical"]="1,125,0",["diameter"]="1,200,600",["delete"]="1,250,550",["club"]="1,400,350",["cloud-fog"]="1,25,700",["mosque"]="1,800,400",["currency"]="1,625,175",["map-pin-house"]="1,675,450",["package-check"]="1,800,450",["chevron-first"]="1,625,25",["pencil"]="1,925,375",["boxes"]="1,0,500",["list-x"]="1,675,425",["copyright"]="1,425,350",["copyleft"]="1,450,325",["corner-up-right"]="1,225,550",["cookie"]="1,650,125",["clock-arrow-left"]="1,375,350",["container"]="1,700,75",["contact"]="1,725,50",["badge-indian-rupee"]="1,150,200",["construction"]="1,775,0",["redo-dot"]="1,625,750",["component"]="1,75,675",["align-start-horizontal"]="1,25,125",["chart-column-stacked"]="1,575,50",["file-plus"]="1,825,75",["git-pull-request-arrow"]="1,800,175",["coins"]="1,275,475",["decimals-arrow-right"]="1,275,525",["bell-dot"]="1,275,150",["folder-down"]="1,425,500",["cloud-drizzle"]="1,50,675",["cloud-backup"]="1,150,575",["align-horizontal-space-around"]="1,75,75",["door-closed-locked"]="1,425,400",["clock-9"]="1,450,275",["diamond"]="1,100,700",["blinds"]="1,225,225",["clapperboard"]="1,375,325",["circle-play"]="1,50,625",["book-search"]="1,0,475",["git-branch-minus"]="1,75,875",["circle-dashed-check"]="1,525,150",["recycle"]="1,675,700",["mountain-snow"]="1,750,450",["luggage"]="1,275,825",["chevrons-left-right-ellipsis"]="1,450,200",["bot-message-square"]="1,150,350",["phone-outgoing"]="1,650,650",["smartphone-charging"]="1,875,700",["chevron-left"]="1,575,75",["train-track"]="2,175,150",["cherry"]="1,150,475",["chart-bar-stacked"]="1,75,525",["sticky-note-plus"]="1,975,925",["chart-no-axes-column-decreasing"]="1,450,175",["chart-network"]="1,475,150",["chart-column-big"]="1,0,600",["chart-no-axes-combined"]="1,375,250",["metronome"]="1,925,250",["triangles-centerline-dashed-vertical"]="2,125,225",["arrow-down-1-0"]="1,100,150",["credit-card-minus"]="1,125,650",["candy"]="1,125,450",["arrow-left-right"]="1,75,200",["lightbulb-off"]="1,625,450",["panels-top-left"]="1,700,575",["beef-off"]="1,400,25",["locate-off"]="1,525,575",["bug"]="1,525,25",["test-tube"]="2,200,25",["brick-wall"]="1,350,175",["cooking-pot"]="1,625,150",["boom-box"]="1,175,325",["book-up"]="1,425,75",["book-plus"]="1,25,450",["laptop-minimal-check"]="1,500,550",["mail-open"]="1,125,975",["park"]="1,575,700",["baggage-claim"]="1,225,150",["variable"]="2,400,50",["arrow-right"]="1,250,50",["archive-restore"]="1,150,75"}
local NeverZenIconAliases = {crosshairs = "focus", home = "house", gear = "settings", ["person-running"] = "footprints", ["person-walking"] = "footprints", ["wand-2"] = "wand-sparkles", ["trash-2"] = "trash"}
local NeverZenIconSheets = {"rbxassetid://104502745253902", "rbxassetid://89421818506275"}
local function setNeverZenIcon(image, icon)
    if icon == nil or icon == false or icon == "" then return false end
    local name = tostring(icon):gsub("^lucide%-", "")
    if name:match("^%d+$") then name = "rbxassetid://" .. name end
    if name:match("^rbxassetid://") then
        image.Image = name
        image.ImageRectOffset = Vector2.zero
        image.ImageRectSize = Vector2.zero
        return true
    end
    local data = NeverZenIconAtlas[name] or NeverZenIconAtlas[NeverZenIconAliases[name] or ""]
    if not data then return false end
    local sheet, x, y = data:match("^(%d+),(%d+),(%d+)$")
    image:SetAttribute("NeverZenThemeIcon", true)
    image.Image = NeverZenIconSheets[tonumber(sheet)]
    image.ImageRectOffset = Vector2.new(tonumber(x), tonumber(y))
    image.ImageRectSize = Vector2.new(24, 24)
    return true
end
local NeverZenOptionChildren = setmetatable({}, {__mode = "k"})
local NeverZenHovered = setmetatable({}, {__mode = "k"})
local function NeverZenTrackHover(frame)
    frame.MouseEnter:Connect(function() NeverZenHovered[frame] = true end)
    frame.MouseLeave:Connect(function() NeverZenHovered[frame] = false end)
    frame.Destroying:Connect(function() NeverZenHovered[frame] = nil end)
end
local NeverZenHoverProfiles = {
    toggle = {scale = 1.08, time = 0.22, easing = Enum.EasingStyle.Back},
    keybind = {scale = 1.04, rotation = -3, time = 0.18, easing = Enum.EasingStyle.Quad},
    slider = {scale = 1.06, time = 0.30, easing = Enum.EasingStyle.Sine},
    dropdown = {scale = 1.035, rotation = 1.5, time = 0.23, easing = Enum.EasingStyle.Quint},
    color = {scale = 1.13, rotation = 5, time = 0.28, easing = Enum.EasingStyle.Back},
    option = {scale = 1.10, rotation = 25, time = 0.30, easing = Enum.EasingStyle.Quint},
    input = {scale = 1.025, time = 0.25, easing = Enum.EasingStyle.Sine},
    button = {scale = 1.02, time = 0.20, easing = Enum.EasingStyle.Quint},
    tab = {scale = 1.09, time = 0.24, easing = Enum.EasingStyle.Back},
    subtab = {scale = 1.06, rotation = -2, time = 0.22, easing = Enum.EasingStyle.Quint},
    tabicon = {scale = 1.08, rotation = 10, time = 0.26, easing = Enum.EasingStyle.Back},
    subicon = {scale = 1.10, rotation = -10, time = 0.24, easing = Enum.EasingStyle.Quint},
    search = {scale = 1.15, rotation = -12, time = 0.25, easing = Enum.EasingStyle.Back},
    theme = {scale = 1.025, time = 0.34, easing = Enum.EasingStyle.Sine},
    selector = {scale = 1.025, time = 0.22, easing = Enum.EasingStyle.Quint},
}
local NeverZenIconHoverProfiles = {
    {scale = 1.11, rotation = -12, time = 0.25, easing = Enum.EasingStyle.Back},
    {scale = 1.16, rotation = 0, time = 0.22, easing = Enum.EasingStyle.Quint},
    {scale = 1.06, rotation = 16, time = 0.32, easing = Enum.EasingStyle.Sine},
    {scale = 1.10, rotation = -22, time = 0.30, easing = Enum.EasingStyle.Quint},
    {scale = 1.14, rotation = 8, time = 0.34, easing = Enum.EasingStyle.Back},
    {scale = 1.04, rotation = 20, time = 0.22, easing = Enum.EasingStyle.Quad},
    {scale = 1.12, rotation = -6, time = 0.32, easing = Enum.EasingStyle.Sine},
    {scale = 1.07, rotation = 13, time = 0.20, easing = Enum.EasingStyle.Back},
}
local function NeverZenIconHoverProfile(index, offset)
    return NeverZenIconHoverProfiles[((index - 1 + (offset or 0)) % #NeverZenIconHoverProfiles) + 1]
end
local function NeverZenHoverMotion(hit, target, style, isSelected)
    return function() end
end
local function NeverZenPointerOver(frame, input)
    if not frame or not frame.Parent then return false end
    local pos, size = frame.AbsolutePosition, frame.AbsoluteSize
    if size.X <= 0 or size.Y <= 0 then return false end
    local function inside(x, y)
        return x >= pos.X and x <= pos.X + size.X and y >= pos.Y and y <= pos.Y + size.Y
    end
    local point
    if input and input.UserInputType == Enum.UserInputType.Touch then
        point = Vector2.new(input.Position.X, input.Position.Y)
    else
        if NeverZenHovered[frame] then return true end
        point = Vector2.new(Mouse.X, Mouse.Y)
    end
    return inside(point.X, point.Y)
end
function Sealz:CreateInputHandler(Frame: Frame, Signal: Signal, OwnerWindow)
	local Item = {};
	local ZIndex = Frame.ZIndex;
	Item.Zindex = ZIndex;
	function Item:AddToggle(arg: {Default: boolean , Callback: (any) -> any , Flag: string})
		arg = Sealz:Format(arg,{
			Default = false,
			Callback = BlankFn;
		});
		local Toggle = {NeverZenConfigKind = "toggle"};
		local ToggleFrame = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local Box = Instance.new("Frame")
		local UICorner_2 = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		ToggleFrame.Name = "ToggleFrame"
		ToggleFrame.Parent = Frame
        NeverZenHoverMotion(ToggleFrame, ToggleFrame, "toggle")
		ToggleFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
		ToggleFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		ToggleFrame.BorderSizePixel = 0
		ToggleFrame.Size = UDim2.new(0, 44, 0, 22)
		ToggleFrame.ZIndex = ZIndex + 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = ToggleFrame
		UICorner.TopLeftRadius = UDim.new(1, 0)
		UICorner.TopRightRadius = UDim.new(1, 0)
		UICorner.BottomLeftRadius = UDim.new(1, 0)
		UICorner.BottomRightRadius = UDim.new(1, 0)
		UICorner.Parent = ToggleFrame
		Box.Name = "Box"
		Box.Parent = ToggleFrame
		Box.AnchorPoint = Vector2.new(0.5, 0.5)
		Box.BackgroundColor3 = Sealz.Theme.AccentColor
		Box.BackgroundTransparency = 0.100
		Box.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Box.BorderSizePixel = 0
		Box.Position = UDim2.new(0.75, 0, 0.5, 0)
		Box.Size = UDim2.new(0, 17, 0, 17)
		Box.ZIndex = ZIndex + 18
		UICorner_2.TopLeftRadius = UDim.new(1, 0)
		UICorner_2.TopRightRadius = UDim.new(1, 0)
		UICorner_2.BottomLeftRadius = UDim.new(1, 0)
		UICorner_2.BottomRightRadius = UDim.new(1, 0)
		UICorner_2.Parent = Box
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = ToggleFrame
		local OnLoad = function(value)
			Sealz:Tween(ToggleFrame,Twnf,{
				BackgroundTransparency = value and 0 or 1
			})
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = value and (OwnerWindow and 0.62 or 0) or 1
			})
			Sealz:Tween(Box,Twnf,{
				BackgroundTransparency = value and 0.1 or 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = value and (OwnerWindow and 0.88 or 0.5) or 1
			})
		end;
		OnLoad(Signal:Get());
		Signal:Connect(OnLoad);
		local Switch = function(value)
            Box:SetAttribute("NeverZenToggleActive", value and true or false)
			Sealz:Tween(Box,Twnf,{
				Position = UDim2.new(value and 0.75 or 0.25, 0, 0.5, 0),
				BackgroundColor3 = value and Sealz.Theme.AccentColor or Sealz.Theme.ItemBackground2
			})
		end;
        Box.BackgroundColor3 = arg.Default and Sealz.Theme.AccentColor or Sealz.Theme.ItemBackground2
		Switch(arg.Default);
		Sealz:AddInput(ToggleFrame,function()
			arg.Default = not arg.Default;
			Switch(arg.Default);
			arg.Callback(arg.Default);
		end);
		function Toggle:SetCallback(fn)
			arg.Callback = fn;
		end;
		function Toggle:SetValue(f, asyncCallback, configFlag)
            assert(type(f) == "boolean", "Toggle value must be boolean")
			arg.Default = f;
			Switch(arg.Default);
            if asyncCallback then
                task.spawn(function()
                    local ok, err = pcall(arg.Callback, f)
                    if not ok then
                        pcall(function()
                            Sealz:Notification().new({Title = "Configuration", Content = "Callback failed: " .. tostring(configFlag or arg.Flag or arg.Id) .. " — " .. tostring(err), Duration = 8})
                        end)
                    end
                end)
            else
                arg.Callback(arg.Default)
            end
		end;
		function Toggle:GetValue()
			return arg.Default;
		end;
		if arg.Flag or arg.Id then
			Sealz.Flags[arg.Flag or arg.Id] = Toggle;
		end;
        Item.LinkedToggle = Toggle;
		return Toggle;
	end;
	function Item:AddKeybind(arg: {Default: Enum.KeyCode | string, Mode: string, Blacklist: {Enum.KeyCode | Enum.UserInputType | string} , Callback: (any) -> any , Flag: string})
		arg = Sealz:Format(arg,{
			Default = nil,
			Mode = nil,
			Blacklist = {},
			Callback = BlankFn,
		});
        if arg.Mode == "Always-On" then arg.Mode = "Toggle" end
		local KeybindFN = {NeverZenConfigKind = "keybind"};
        KeybindFN.ShowInList = true
        KeybindFN.DisableWhileMenuOpen = false
        local bindHeld = false
		local KeybindFrame = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local Icon = Instance.new("TextLabel")
		local UIGradient = Instance.new("UIGradient")
		local TextLabel = Instance.new("TextLabel")
		KeybindFrame.Name = "KeybindFrame"
        if Item.LinkedToggle then KeybindFrame.LayoutOrder = -2 end
		KeybindFrame.Parent = Frame
        NeverZenHoverMotion(KeybindFrame, KeybindFrame, "keybind")
		KeybindFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
		KeybindFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		KeybindFrame.BorderSizePixel = 0
		KeybindFrame.Size = UDim2.new(0, 30, 0, 20)
		KeybindFrame.ZIndex = ZIndex + 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = KeybindFrame
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = KeybindFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = KeybindFrame
		Icon.Name = "Icon"
		Icon.Parent = KeybindFrame
		Icon.AnchorPoint = Vector2.new(0, 0.5)
		Icon.BackgroundColor3 = Sealz.Theme.AccentColor
		Icon.BackgroundTransparency = 1.000
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.BorderSizePixel = 0
		Icon.Position = UDim2.new(0, 0, 0.5, 0)
		Icon.Size = UDim2.new(0, 18, 0, 18)
		Icon.ZIndex = ZIndex + 18
		Icon.FontFace = Sealz.IconFont
		Icon.Text = "keyboard"
		Icon.TextColor3 = Sealz.Theme.White
		Icon.TextSize = 12.000
		Icon.TextWrapped = true
		UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
		UIGradient.Rotation = 90
		UIGradient.Parent = Icon
		TextLabel.Parent = KeybindFrame
		TextLabel.AnchorPoint = Vector2.new(0, 0.5)
		TextLabel.BackgroundColor3 = Sealz.Theme.AccentColor
		TextLabel.BackgroundTransparency = 1.000
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.BorderSizePixel = 0
		TextLabel.Position = UDim2.new(0, 20, 0.5, 0)
		TextLabel.Size = UDim2.new(1, -25, 0, 15)
		TextLabel.ZIndex = ZIndex + 18
		TextLabel.FontFace = Sealz.BoldFont
		TextLabel.Text = Sealz:KeyToString(arg.Default);
		TextLabel.TextColor3 = Sealz.Theme.White
		TextLabel.TextSize = 13.000
		TextLabel.TextTransparency = 0.250
		TextLabel.TextXAlignment = Enum.TextXAlignment.Left
        local keycap, keycapStroke
        if Item.LinkedToggle and arg.Mode then
            Icon.Visible = false
            UICorner.TopLeftRadius = UDim.new(0, 6)
            UICorner.TopRightRadius = UDim.new(0, 6)
            UICorner.BottomLeftRadius = UDim.new(0, 6)
            UICorner.BottomRightRadius = UDim.new(0, 6)
            keycap = Instance.new("Frame")
            keycap.Name = "Keycap"
            keycap.AnchorPoint = Vector2.new(0, 0.5)
            keycap.Position = UDim2.new(0, 3, 0.5, 0)
            keycap.Size = UDim2.fromOffset(20, 16)
            keycap.BackgroundColor3 = Sealz.Theme.ItemBackground2
            keycap.BackgroundTransparency = 0.45
            keycap.BorderSizePixel = 0
            keycap.ZIndex = ZIndex + 18
            keycap.Parent = KeybindFrame
            local keyCorner = Instance.new("UICorner")
            keyCorner.CornerRadius = UDim.new(0, 4)
            keyCorner.Parent = keycap
            keycapStroke = Instance.new("UIStroke")
            keycapStroke.Color = Sealz.Theme.Stroke
            keycapStroke.Transparency = 0.35
            keycapStroke.Parent = keycap
            TextLabel.Parent = keycap
            TextLabel.AnchorPoint = Vector2.zero
            TextLabel.Position = UDim2.fromOffset(0, 0)
            TextLabel.Size = UDim2.fromScale(1, 1)
            TextLabel.TextSize = 12
            TextLabel.TextXAlignment = Enum.TextXAlignment.Center
            TextLabel.ZIndex = ZIndex + 19
        end
		local OnLoad = function(value)
			Sealz:Tween(KeybindFrame,Twnf,{
				BackgroundTransparency = value and 0 or 1
			})
            if keycap then
                Sealz:Tween(keycap, Twnf, {BackgroundTransparency = value and 0.45 or 1})
                Sealz:Tween(keycapStroke, Twnf, {Transparency = value and 0.35 or 1})
            end
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = value and (OwnerWindow and 0.62 or 0) or 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = value and (OwnerWindow and 0.88 or 0.5) or 1
			})
			Sealz:Tween(TextLabel,Twnf,{
				TextTransparency = value and 0.250 or 1
			})
			Sealz:Tween(Icon,Twnf,{
				TextTransparency = value and 0 or 1
			})
		end;
		local Update = function()
			local size = Sealz:GetTextSize(TextLabel);
            local keyWidth = math.max(20, math.ceil(size.X) + 10)
            if keycap then keycap.Size = UDim2.fromOffset(keyWidth, 16) end
			Sealz:Tween(KeybindFrame,Twnf,{
				Size = UDim2.new(0, keycap and (keyWidth + 31) or (size.X + 35), 0, 20)
			})
		end;
		Update()
		OnLoad(Signal:Get());
		Signal:Connect(OnLoad);
		local IsBinding = false;
		KeybindFN.Root = KeybindFrame;
		local data = Sealz:AddInput(KeybindFrame,function()
			if IsBinding then
				return;
			end;
			IsBinding = true;
            Sealz.BindingKey = true;
			TextLabel.Text = "...";
			Update();
			local Key = Sealz:WaitForInput(arg.Blacklist);
			local Text = Sealz:KeyToString(Key);
			TextLabel.Text = Text;
			arg.Default = Text;
			Update();
			task.spawn(arg.Callback,Text)
            task.defer(function()
                IsBinding = false
                Sealz.BindingKey = false
            end)
		end);
		local select_win;
        local modeButton;
		if arg.Mode then
			local IsPressing = false;
			local Window = Sealz:CreateDropdownFloatWindow(ZIndex + (Item.LinkedToggle and 800 or 0));
        NeverZenTrackHover(Window.Root)
        local ancestor = Frame
        while ancestor do
            local children = NeverZenOptionChildren[ancestor]
            if children then
                table.insert(children, Window)
                break
            end
            ancestor = ancestor.Parent
        end
        Signal:Connect(function(visible)
            if not visible then Window:SetWindow(false) end
        end)
            modeButton = Instance.new("TextButton")
            modeButton.Name = "KeybindMode"
            if Item.LinkedToggle then modeButton.LayoutOrder = -1 end
            modeButton.Parent = Frame
            modeButton.Size = UDim2.fromOffset(74, 20)
            modeButton.BackgroundColor3 = Sealz.Theme.ItemBackground
            modeButton.BorderSizePixel = 0
            modeButton.AutoButtonColor = true
            modeButton.ZIndex = ZIndex + 17
            modeButton.FontFace = Sealz.BoldFont
            modeButton.TextSize = 10
            modeButton.TextColor3 = Sealz.Theme.White
            modeButton.Text = arg.Mode
            local modePadding = Instance.new("UIPadding")
            modePadding.PaddingLeft = UDim.new(0, 18)
            modePadding.Parent = modeButton
            local modeIcon = Instance.new("TextLabel")
            modeIcon.Name = "Icon"
            modeIcon.BackgroundTransparency = 1
            modeIcon.AnchorPoint = Vector2.new(0, 0.5)
            modeIcon.Position = UDim2.new(0, -18, 0.5, 0)
            modeIcon.Size = UDim2.fromOffset(18, 18)
            modeIcon.ZIndex = ZIndex + 18
            modeIcon.FontFace = Sealz.IconFont
            modeIcon.Text = "list-bulleted"
            modeIcon.TextColor3 = Sealz.Theme.White
            modeIcon.TextSize = 12
            modeIcon.Parent = modeButton
            local modeCorner = Instance.new("UICorner")
            modeCorner.CornerRadius = UDim.new(0, 4)
            modeCorner.Parent = modeButton
            local modeStroke = Instance.new("UIStroke")
            modeStroke.Color = Sealz.Theme.Stroke
            modeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            modeStroke.Parent = modeButton
            local bindOptions
            if Item.LinkedToggle then
                bindOptions = Item:AddOption(280, function() return Signal:Get() end, "settings")
                bindOptions.ImmediateLayout = true
                local gear = bindOptions.Icon
                gear.Parent = KeybindFrame
                gear.AnchorPoint = Vector2.new(1, 0.5)
                gear.Position = UDim2.new(1, -2, 0.5, 0)
                gear.ZIndex = KeybindFrame.ZIndex + 12
                local gearImage = gear:FindFirstChild("SettingsIcon")
                if gearImage then gearImage.ZIndex = gear.ZIndex + 1 end
                local gearButton = gear:FindFirstChildOfClass("ImageButton")
                if gearButton then gearButton.ZIndex = gear.ZIndex + 2 end
                data.Size = UDim2.new(1, -23, 1, 0)
                local divider = Instance.new("Frame")
                divider.Name = "KeybindDivider"
                divider.AnchorPoint = Vector2.new(1, 0.5)
                divider.Position = UDim2.new(1, -22, 0.5, 0)
                divider.Size = UDim2.fromOffset(1, 12)
                divider.BackgroundColor3 = Sealz.Theme.Stroke
                divider.BorderSizePixel = 0
                divider.BackgroundTransparency = Signal:Get() and 0.15 or 1
                divider.ZIndex = KeybindFrame.ZIndex + 1
                divider.Parent = KeybindFrame
                Signal:Connect(function(visible)
                    Sealz:Tween(divider, Twnf, {BackgroundTransparency = visible and 0.15 or 1})
                end)
                local modeRow = bindOptions:AddLabel("Mode")
                local modeContainer = modeRow.Root:FindFirstChild("ListFrame")
                if modeContainer then
                    modeButton.Parent = modeContainer
                    modeButton.LayoutOrder = 0
                    modeButton.ZIndex = modeContainer.ZIndex + 17
                    modeIcon.ZIndex = modeButton.ZIndex + 1
                end
                table.insert(NeverZenOptionChildren[bindOptions.Root], Window)
                local baseFlag = arg.Flag or arg.Id
                local function settingFlag(suffix)
                    return baseFlag and (tostring(baseFlag) .. suffix) or nil
                end
                bindOptions:AddLabel("Show in Keybind List"):AddToggle({
                    Flag = settingFlag("_ShowInKeybindList"), Default = true,
                    Callback = function(value) KeybindFN.ShowInList = value == true end,
                })
                bindOptions:AddLabel("Disable While Menu Open"):AddToggle({
                    Flag = settingFlag("_DisableWhileMenuOpen"), Default = false,
                    Callback = function(value) KeybindFN.DisableWhileMenuOpen = value == true end,
                })
                modeButton.BackgroundTransparency = 1
                modeButton.TextTransparency = 1
                modeIcon.TextTransparency = 1
                modeStroke.Transparency = 1
                bindOptions.Signal:Connect(function(visible)
                    Sealz:Tween(modeButton, Twnf, {BackgroundTransparency = visible and 0 or 1, TextTransparency = visible and 0 or 1})
                    Sealz:Tween(modeIcon, Twnf, {TextTransparency = visible and 0 or 1})
                    Sealz:Tween(modeStroke, Twnf, {Transparency = visible and 0 or 1})
                    if not visible then Window:SetWindow(false) end
                end)
            end
            local function showMode(visible)
                modeButton.Visible = visible
            end
            showMode(Signal:Get())
            Signal:Connect(showMode)
			do
				Window.Default = arg.Mode;
				Window.Values = {"Hold","Toggle"};
				Window.Callback = function(data)
                    arg.Mode = data;
                    modeButton.Text = data;
					Update()
				end;
				select_win = Window;
				Window:Update();
				Window:SetWindow(false);
				local OnDisable;
				local open = function()
					if OnDisable then
						OnDisable:Disconnect();
						OnDisable = nil;
					end;
					Window:SetWindow(true);
					local Positon = (Item.LinkedToggle and modeButton or KeybindFrame).AbsolutePosition;
					Window:SetPosition(Sealz:ResolvePosition(UDim2.fromOffset(Positon.X + 25,Positon.Y)))
					OnDisable = UserInputService.InputBegan:Connect(function(Input)
						if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
							if not NeverZenPointerOver(KeybindFrame, Input) and not NeverZenPointerOver(modeButton, Input) and not NeverZenPointerOver(Window.Root, Input) then
								Window:SetWindow(false);
								if OnDisable then
									OnDisable:Disconnect();
									OnDisable = nil;
								end;
							end;
						end;
					end)
				end;
                modeButton.MouseButton1Click:Connect(open)
				data.MouseButton2Click:Connect(function()
                    if not Item.LinkedToggle then open() end
				end);
			end
			KeybindFN.InputBEG = UserInputService.InputBegan:Connect(function(Input)
                if Sealz:IsBindingInput(Input) then return end
				if arg.Mode == "Hold" then
					if Sealz:IsPress(Input , arg.Default) then
						IsPressing = true;
					end;
				elseif arg.Mode == "Toggle" then
					if Sealz:IsPress(Input , arg.Default) then
						IsPressing = not IsPressing;
					end;
				end;
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                    if Window.Signal:Get() and not NeverZenPointerOver(Window.Root, Input) and not NeverZenPointerOver(modeButton, Input) then
                        Window:SetWindow(false)
                    end
				end
			end);
			KeybindFN.InputOUT = UserInputService.InputEnded:Connect(function(Input)
				if arg.Mode == "Hold" then
					if Sealz:IsPress(Input , arg.Default) then
						IsPressing = false;
					end;
				end;
			end);
			function KeybindFN:IsActive()
                if Item.LinkedToggle then return Item.LinkedToggle:GetValue() end
				return IsPressing;
			end;
		else
			function KeybindFN:IsActive()
                if Item.LinkedToggle then return Item.LinkedToggle:GetValue() end
                if Sealz.BindingKey then return false end
				local Current = UserInputService:GetKeysPressed();
				if Current and Current[1] then
                    return not Sealz:IsBindingInput(Current[1]) and Sealz:IsPress(Current[1],arg.Default);
				end;
			end;
		end;
        local linkBegan = UserInputService.InputBegan:Connect(function(input, processed)
            if KeybindFN.DisableWhileMenuOpen and OwnerWindow and OwnerWindow.Signal:Get() then return end
            if processed or IsBinding or Sealz:IsBindingInput(input) or UserInputService:GetFocusedTextBox() then return end
            if not Frame.Parent or not Item.LinkedToggle then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 and Sealz:IsMouseOverFrame(Frame) then return end
            if not Sealz:IsPress(input, arg.Default) or bindHeld then return end
            bindHeld = true
            if arg.Mode == "Hold" then
                if not Item.LinkedToggle:GetValue() then Item.LinkedToggle:SetValue(true) end
            elseif arg.Mode == "Toggle" then
                Item.LinkedToggle:SetValue(not Item.LinkedToggle:GetValue())
            end
        end)
        local linkEnded = UserInputService.InputEnded:Connect(function(input)
            if not Sealz:IsPress(input, arg.Default) then return end
            if bindHeld and arg.Mode == "Hold" and Item.LinkedToggle and Item.LinkedToggle:GetValue() then
                Item.LinkedToggle:SetValue(false)
            end
            bindHeld = false
        end)
        KeybindFrame.Destroying:Connect(function()
            linkBegan:Disconnect()
            linkEnded:Disconnect()
            if KeybindFN.InputBEG then KeybindFN.InputBEG:Disconnect() end
            if KeybindFN.InputOUT then KeybindFN.InputOUT:Disconnect() end
        end)
		function KeybindFN:SetValue(val , mode)
            assert(val == nil or typeof(val) == "EnumItem" or type(val) == "string", "Invalid keybind value")
            assert(mode == nil or type(mode) == "string", "Invalid keybind mode")
			arg.Default = val;
            TextLabel.Text = Sealz:KeyToString(val);
			Update();
			if mode then
                if mode == "Always-On" then mode = "Toggle" end
				arg.Mode = mode;
                if modeButton then modeButton.Text = mode end
				if select_win then
                    select_win.Default = arg.Mode;
					select_win:Update();
				end;
			end;
			arg.Callback(val)
		end;
		function KeybindFN:GetValue(val)
			return arg.Default , arg.Mode;
		end
		if arg.Flag or arg.Id then
			Sealz.Flags[arg.Flag or arg.Id] = KeybindFN;
		end;
        if OwnerWindow and arg.List ~= false then
            OwnerWindow:RegisterKeybind(KeybindFN, arg.ListName or Item.LabelName or arg.Flag or "Keybind", arg.ListIcon)
        end
		return KeybindFN;
	end;
	function Item:AddSlider(arg)
		arg = Sealz:Format(arg,{
			Min = 0,
			Max = 10,
			Rounding = 0,
			Type = "",
			Default = 5,
			Callback = BlankFn,
			Size = 150
		});
		local SliderFN = {NeverZenConfigKind = "slider"};
		local SliderFrame = Instance.new("Frame")
		local SliderFZ = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local FilledFrame = Instance.new("Frame")
		local UICorner_2 = Instance.new("UICorner")
		local UIGradient = Instance.new("UIGradient")
		local InputFZ = Instance.new("Frame")
		local UIStroke_2 = Instance.new("UIStroke")
		local UICorner_3 = Instance.new("UICorner")
		local UIShadow_2 = Instance.new("UIShadow")
		local TextBox = Instance.new("TextBox")
		SliderFrame.Name = "SliderFrame"
        SliderFrame:SetAttribute("DesiredWidth", arg.Size or 150)
		SliderFrame.Parent = Frame
		SliderFrame.BackgroundColor3 = Sealz.Theme.AccentColor
		SliderFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		SliderFrame.BorderSizePixel = 0
		SliderFrame.Size = UDim2.new(0, arg.Size or 150, 0, 22)
		SliderFrame.BackgroundTransparency = 1;
		SliderFrame.ZIndex = ZIndex + 5
		SliderFrame.Active = true;
		SliderFZ.Name = "SliderFZ"
		SliderFZ.Parent = SliderFrame
        NeverZenHoverMotion(SliderFZ, SliderFZ, "slider")
		SliderFZ.BackgroundColor3 = Sealz.Theme.ItemBackground
		SliderFZ.BorderColor3 = Color3.fromRGB(0, 0, 0)
		SliderFZ.BorderSizePixel = 0
		SliderFZ.ClipsDescendants = true
		SliderFZ.Position = UDim2.new(0, 0, 0, 5)
		SliderFZ.Size = UDim2.new(1, -25, 0, 12)
		SliderFZ.ZIndex = ZIndex + 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = SliderFZ
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = SliderFZ
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = SliderFZ
		FilledFrame.Name = "FilledFrame"
		FilledFrame.Parent = SliderFZ
		FilledFrame.BackgroundColor3 = Sealz.Theme.AccentColor
		FilledFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		FilledFrame.BorderSizePixel = 0
		FilledFrame.Size = UDim2.new(0.5, 0, 1, 0)
		FilledFrame.ZIndex = ZIndex + 18
		UICorner_2.TopLeftRadius = UDim.new(1, 0)
		UICorner_2.TopRightRadius = UDim.new(1, 0)
		UICorner_2.BottomLeftRadius = UDim.new(1, 0)
		UICorner_2.BottomRightRadius = UDim.new(1, 0)
		UICorner_2.Parent = FilledFrame
		UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
		UIGradient.Rotation = 90
		UIGradient.Parent = FilledFrame
		InputFZ.Name = "InputFZ"
		InputFZ.Parent = SliderFrame
		InputFZ.AnchorPoint = Vector2.new(1, 0)
		InputFZ.BackgroundColor3 = Sealz.Theme.ItemBackground
		InputFZ.BorderColor3 = Color3.fromRGB(0, 0, 0)
		InputFZ.BorderSizePixel = 0
		InputFZ.Position = UDim2.new(1, 0, 0, 0)
		InputFZ.Size = UDim2.new(0, 24, 0, 22)
		InputFZ.ZIndex = ZIndex + 17
		UIStroke_2.Color = Sealz.Theme.Stroke
		UIStroke_2.Parent = InputFZ
		UICorner_3.TopLeftRadius = UDim.new(0, 4)
		UICorner_3.TopRightRadius = UDim.new(0, 4)
		UICorner_3.BottomLeftRadius = UDim.new(0, 4)
		UICorner_3.BottomRightRadius = UDim.new(0, 4)
		UICorner_3.Parent = InputFZ
		UIShadow_2.BlurRadius = UDim.new(0, 20)
		UIShadow_2.Transparency = 0.500
		UIShadow_2.Parent = InputFZ
		TextBox.Parent = InputFZ
		TextBox.BackgroundColor3 = Sealz.Theme.AccentColor
		TextBox.BackgroundTransparency = 1.000
		TextBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextBox.BorderSizePixel = 0
		TextBox.Size = UDim2.new(1, 0, 1, 0)
		TextBox.ZIndex = ZIndex + 18
		TextBox.ClearTextOnFocus = false
		TextBox.FontFace = Sealz.BoldFont;
		TextBox.Text = "1%"
		TextBox.TextColor3 = Sealz.Theme.White
		TextBox.TextSize = 13.000
		TextBox.TextTransparency = 0.25
		SliderFN.Root = SliderFrame;
		local Update = function()
			local MaxSize = TextService:GetTextSize(string.rep("X" , arg.Rounding + 1) .. arg.Type,13,Enum.Font.Code,Vector2.new(math.huge,math.huge));
			TextBox.Text = tostring(arg.Default)..tostring(arg.Type);
			local extend = MaxSize.X + 15;
			Sealz:Tween(InputFZ,Twnf,{
				Size = UDim2.new(0, extend, 0, 22)
			});
			SliderFZ.Size = UDim2.new(1, -(extend + 5), 0, 12)
			Sealz:Tween(FilledFrame,Twnf,{
				Size = UDim2.new(
					(arg.Default - arg.Min) / (arg.Max - arg.Min)
					, 0, 1, 0)
			});
			arg.Callback(arg.Default);
		end;
		TextBox.FocusLost:Connect(function()
			local data = Sealz:ParseNumber(TextBox.Text);
			if data then
				arg.Default = Sealz:Rounding(math.clamp(data , arg.Min , arg.Max) , arg.Rounding);
			end
			Update();
		end)
		Update();
		local UpdateInput = function(Input)
			local SizeScale = math.clamp((((Input.Position.X) - SliderFZ.AbsolutePosition.X) / SliderFZ.AbsoluteSize.X), 0, 1);
			local Main = ((arg.Max - arg.Min) * SizeScale) + arg.Min;
			local Value = Sealz:Rounding(Main,arg.Rounding);
			arg.Default = Value;
			Update();
		end;
		Signal:Connect(function(value)
			Sealz:Tween(SliderFZ,Twnf,{
				BackgroundTransparency = value and 0 or 1
			})
			Sealz:Tween(InputFZ,Twnf,{
				BackgroundTransparency = value and 0 or 1
			})
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = value and (OwnerWindow and 0.62 or 0) or 1
			})
			Sealz:Tween(UIStroke_2,Twnf,{
				Transparency = value and (OwnerWindow and 0.62 or 0) or 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = value and (OwnerWindow and 0.88 or 0.5) or 1
			})
			Sealz:Tween(UIShadow_2,Twnf,{
				Transparency = value and 0.5 or 1
			})
			Sealz:Tween(FilledFrame,Twnf,{
				BackgroundTransparency = value and 0 or 1
			})
			Sealz:Tween(TextBox,Twnf,{
				TextTransparency = value and 0.25 or 1
			})
		end);
		do
			local IsHold = false;
			SliderFZ.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
					IsHold = true
					UpdateInput(Input)
				end
			end)
			SliderFZ.InputEnded:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
					if UserInputService.TouchEnabled then
						if not Sealz:IsMouseOverFrame(SliderFZ) then
							IsHold = false
						end;
					else
						IsHold = false
					end;
				end
			end)
			UserInputService.InputChanged:Connect(function(Input)
				if IsHold then
					if (Input.UserInputType == Enum.UserInputType.MouseMovement or Input.UserInputType == Enum.UserInputType.Touch)  then
						if UserInputService.TouchEnabled then
							if not Sealz:IsMouseOverFrame(SliderFZ) then
								IsHold = false
							else
								UpdateInput(Input)
							end;
						else
							UpdateInput(Input)
						end;
					end;
				end;
			end);
		end;
		function SliderFN:GetValue()
			return arg.Default;
		end;
		function SliderFN:SetValue(c)
            assert(type(c) == "number" and c == c and c ~= math.huge and c ~= -math.huge, "Slider value must be a finite number")
			arg.Default = Sealz:Rounding(math.clamp(c, arg.Min, arg.Max), arg.Rounding);
			Update()
		end;
		if arg.Flag or arg.Id then
			Sealz.Flags[arg.Flag or arg.Id] = SliderFN;
		end;
		return SliderFN;
	end;
	function Item:AddDropdown(arg)
		arg = Sealz:Format(arg,{
			Default = nil,
			Values = {"Item 1","Item 2","Item 3"},
			Multi = false,
			SearchBar = false,
			Callback = BlankFn;
		});
		if arg.Multi then
			arg.Default = arg.Default or {};
		end
		local DropdownFrame = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local TextLabel = Instance.new("TextLabel")
		local Icon = Instance.new("TextLabel")
		local UIGradient = Instance.new("UIGradient")
		DropdownFrame.Name = "DropdownFrame"
		DropdownFrame.Parent = Frame
        NeverZenHoverMotion(DropdownFrame, DropdownFrame, "dropdown")
		DropdownFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
		DropdownFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		DropdownFrame.BorderSizePixel = 0
		DropdownFrame.Size = UDim2.new(0, 55, 0, 22)
		DropdownFrame.ZIndex = ZIndex + 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = DropdownFrame
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = DropdownFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = DropdownFrame
		TextLabel.Parent = DropdownFrame
		TextLabel.AnchorPoint = Vector2.new(0, 0.5)
		TextLabel.BackgroundColor3 = Sealz.Theme.AccentColor
		TextLabel.BackgroundTransparency = 1.000
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.BorderSizePixel = 0
		TextLabel.Position = UDim2.new(0, 20, 0.5, 0)
		TextLabel.Size = UDim2.new(1, -25, 0, 15)
		TextLabel.ZIndex = ZIndex + 18
		TextLabel.FontFace = Sealz.BoldFont;
		TextLabel.Text = "Item"
		TextLabel.TextColor3 = Sealz.Theme.White
		TextLabel.TextSize = 13.000
		TextLabel.TextTransparency = 0.25
		TextLabel.TextXAlignment = Enum.TextXAlignment.Left
		TextLabel.TextTruncate = Enum.TextTruncate.AtEnd;
		Icon.Name = "Icon"
		Icon.Parent = DropdownFrame
		Icon.AnchorPoint = Vector2.new(0, 0.5)
		Icon.BackgroundColor3 = Sealz.Theme.AccentColor
		Icon.BackgroundTransparency = 1.000
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.BorderSizePixel = 0
		Icon.Position = UDim2.new(0, 0, 0.5, 0)
		Icon.Size = UDim2.new(0, 18, 0, 18)
		Icon.ZIndex = ZIndex + 18
		Icon.FontFace = Sealz.IconFont
		Icon.Text = "list-bulleted"
		Icon.TextColor3 = Sealz.Theme.White
		Icon.TextSize = 12.000
		Icon.TextWrapped = true
		UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
		UIGradient.Rotation = 90
		UIGradient.Parent = Icon
		-- [FIX] The old code sized the button from the CURRENT value only and animated
		-- that width with a 0.45s tween. The label is scale-sized (1, -25), so while the
		-- frame was growing it got clipped and a long option briefly showed as
		-- "Closest to..." before the animation finished. The control also jumped left/right
		-- on every change. Measure all options once, keep a stable width and apply it
		-- immediately (no tween -> no ellipsis flash, no jumping).
		local MaxDropdownWidth = 200;
		local function textWidth(value)
			local str = tostring(value):gsub("<.->", "");
			local font = (TextLabel.Font ~= Enum.Font.Unknown and TextLabel.Font) or Enum.Font.GothamMedium;
			return TextService:GetTextSize(str, TextLabel.TextSize, font, Vector2.new(math.huge, math.huge)).X;
		end;
		local function measuredWidth()
			local longest = textWidth(Sealz:FormatTable(arg.Default));
			for _, value in next, arg.Values do
				longest = math.max(longest, textWidth(value));
			end;
			-- 25 = icon + padding, 8 = safety margin for bold / custom FontFace
			return math.clamp(math.ceil(longest + 25 + 8), 55, MaxDropdownWidth);
		end;
		local function applyWidth()
			local width = measuredWidth();
			DropdownFrame.Size = UDim2.new(0, width, 0, 22);
			DropdownFrame:SetAttribute("DesiredWidth", width);
		end;
		local Update = function()
			TextLabel.Text = Sealz:FormatTable(arg.Default);
			applyWidth();
			arg.Callback(arg.Default);
		end;
		Signal:Connect(function(value)
			Sealz:Tween(DropdownFrame,Twnf,{
				BackgroundTransparency = value and 0 or 1;
			})
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = value and (OwnerWindow and 0.62 or 0) or 1;
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = value and (OwnerWindow and 0.88 or 0.5) or 1;
			})
			Sealz:Tween(TextLabel,Twnf,{
				TextTransparency = value and 0.25 or 1;
			})
			Sealz:Tween(Icon,Twnf,{
				TextTransparency = value and 0 or 1;
			})
		end);
		Update();
		local Window = Sealz:CreateDropdownFloatWindow(ZIndex);
        NeverZenTrackHover(DropdownFrame)
        NeverZenTrackHover(Window.Root)
        local ancestor = Frame
        while ancestor do
            local children = NeverZenOptionChildren[ancestor]
            if children then
                table.insert(children, Window)
                break
            end
            ancestor = ancestor.Parent
        end
        Signal:Connect(function(visible)
            if not visible then Window:SetWindow(false) end
        end)
		Window.Multi = arg.Multi;
		Window.Default = arg.Default;
		Window.Values = arg.Values;
		Window.SearchBar = arg.SearchBar;
		Window.Callback = function(data)
			arg.Default = data;
			Window.Default = data;
			Update()
		end;
		Window:Update();
		Window:SetWindow(false);
		local OnDisable;
		local DropdownFN = {NeverZenConfigKind = "dropdown"};
		Sealz:AddInput(DropdownFrame,function()
			if OnDisable then
				OnDisable:Disconnect();
				OnDisable = nil;
			end;
            if Window.Signal:Get() then Window:SetWindow(false); return end
            local Positon = DropdownFrame.AbsolutePosition
            local controlSize = DropdownFrame.AbsoluteSize
            Window.MinimumWidth = controlSize.X
            Window.HightestX = math.max(Window.HightestX, controlSize.X)
            local camera = workspace.CurrentCamera
            local height = math.min(#Window.Values * 20 + (Window.SearchBar and 40 or 10), 255)
            local y = Positon.Y + controlSize.Y + 4
            if camera and y + height > camera.ViewportSize.Y - 8 then y = math.max(8, Positon.Y - height - 4) end
            Window:SetPosition(Sealz:ResolvePosition(UDim2.fromOffset(Positon.X,y)))
            Window:SetWindow(true);
			OnDisable = UserInputService.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
					if not NeverZenPointerOver(DropdownFrame, Input) and not NeverZenPointerOver(Window.Root, Input) then
						Window:SetWindow(false);
						if OnDisable then
							OnDisable:Disconnect();
							OnDisable = nil;
						end;
					end;
				end;
			end)
		end);
		function DropdownFN:GetValue()
			return arg.Default
		end
		function DropdownFN:SetValue(a)
            if arg.Multi then
                assert(type(a) == "table", "Multi dropdown value must be a table")
                local normalized = {}
                for key, value in pairs(a) do
                    if type(key) == "number" then normalized[value] = true elseif value then normalized[key] = true end
                end
                a = normalized
            else
                assert(a == nil or type(a) == "string" or type(a) == "number", "Dropdown value must be a string, number or nil")
            end
			arg.Default = a;
			Window.Default = arg.Default;
			Window:Update();
			Update()
		end;
		function DropdownFN:SetValues(d)
			arg.Values = d;
			Window.Values = arg.Values;
			Window:Update();
			applyWidth(); -- new options may be longer than the old ones
		end;
		if arg.Flag or arg.Id then
			Sealz.Flags[arg.Flag or arg.Id] = DropdownFN;
		end;
		return DropdownFN;
	end;
	function Item:AddColorPicker(arg)
		arg = Sealz:Format(arg,{
			Default = Color3.new(1,1,1),
			Callback = BlankFn,
		});
		local ColorFrame = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local ColorFN = {NeverZenConfigKind = "color", Root = ColorFrame};
		ColorFrame.Name = "ColorFrame"
		ColorFrame.Parent = Frame
        NeverZenHoverMotion(ColorFrame, ColorFrame, "color")
		ColorFrame.BackgroundColor3 = arg.Default
		ColorFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		ColorFrame.BorderSizePixel = 0
		ColorFrame.Size = UDim2.new(0, 20, 0, 20)
		ColorFrame.ZIndex = ZIndex + 17
		UIStroke.Color = Color3.fromRGB(47, 47, 47)
		UIStroke.Parent = ColorFrame
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = ColorFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = ColorFrame
		local Window = Sealz:CreateColorPickerFloatWindow(ZIndex);
        NeverZenTrackHover(Window.Root)
        local ancestor = Frame
        while ancestor do
            local children = NeverZenOptionChildren[ancestor]
            if children then
                table.insert(children, Window)
                break
            end
            ancestor = ancestor.Parent
        end
        Signal:Connect(function(visible)
            if not visible then Window:SetWindow(false) end
        end)
		Window:Set(arg.Default:ToHSV());
        local settingColor = false
		Window.Callback = function(val)
            if settingColor then return end
			ColorFrame.BackgroundColor3 = val;
			arg.Default = val;
            if arg.FastTheme then arg.Callback(val, true) else arg.Callback(val) end
		end;
		Signal:Connect(function(val)
			Sealz:Tween(ColorFrame,Twnf,{
				BackgroundTransparency = val and 0 or 1
			})
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = val and (OwnerWindow and 0.62 or 0) or 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = val and (OwnerWindow and 0.88 or 0.5) or 1
			})
		end);
		local OnDisable;
		Sealz:AddInput(ColorFrame,function()
			if OnDisable then
				OnDisable:Disconnect();
				OnDisable = nil;
			end;
            if Window.Signal:Get() then Window:SetWindow(false); return end
            local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920,1080)
            local x = math.clamp(ColorFrame.AbsolutePosition.X + 15, 8, math.max(8, viewport.X - 368))
            local y = math.clamp(ColorFrame.AbsolutePosition.Y + 15, 8, math.max(8, viewport.Y - 258))
            Window:SetPosition(Sealz:ResolvePosition(UDim2.fromOffset(x,y)));
			Window:SetWindow(true);
			OnDisable = UserInputService.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
					if not NeverZenPointerOver(ColorFrame, Input) and not NeverZenPointerOver(Window.Root, Input) then
						Window:SetWindow(false);
						if OnDisable then
							OnDisable:Disconnect();
							OnDisable = nil;
						end;
					end;
				end;
			end)
		end);
		function ColorFN:GetValue()
			return arg.Default
		end
		function ColorFN:SetValue(a)
            if typeof(a) ~= "Color3" then return end
            settingColor = true
            Window:Set(a:ToHSV())
            settingColor = false
            arg.Default = a
            ColorFrame.BackgroundColor3 = a
            arg.Callback(a)
		end;
		if arg.Flag or arg.Id then
			Sealz.Flags[arg.Flag or arg.Id] = ColorFN;
		end;
		return ColorFN;
	end;
	function Item:AddOption(BaseX, canOpen, iconName)
		local Icon = Instance.new("TextLabel")
		local UIGradient = Instance.new("UIGradient")
		Icon.Name = "Icon"
		Icon.Parent = Frame
        NeverZenHoverMotion(Icon, Icon, "option")
		Icon.AnchorPoint = Vector2.new(0, 0.5)
		Icon.BackgroundColor3 = Sealz.Theme.AccentColor
		Icon.BackgroundTransparency = 1.000
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.BorderSizePixel = 0
		Icon.Position = UDim2.new(0, 0, 0.5, 0)
		Icon.Size = UDim2.new(0, 18, 0, 18)
		Icon.ZIndex = ZIndex + 18
		Icon.FontFace = Sealz.IconFont
		Icon.Text = "two-sliders-horizontal"
		Icon.TextColor3 = Sealz.Theme.White
		Icon.TextSize = 17.000
		Icon.TextTransparency = 0.500
		Icon.TextWrapped = true
        local optionImage
        if iconName then
            Icon.Text = ""
            optionImage = Instance.new("ImageLabel")
            optionImage.Name = "SettingsIcon"
            optionImage.AnchorPoint = Vector2.new(0.5, 0.5)
            optionImage.Position = UDim2.fromScale(0.5, 0.5)
            optionImage.Size = UDim2.fromOffset(16, 16)
            optionImage.BackgroundTransparency = 1
            optionImage.ImageColor3 = Sealz.Theme.White
            optionImage.ImageTransparency = Signal:Get() and 0.25 or 1
            optionImage.ZIndex = Icon.ZIndex + 1
            setNeverZenIcon(optionImage, iconName)
            optionImage.Parent = Icon
        end
		UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
		UIGradient.Rotation = 90
		UIGradient.Parent = Icon
		Signal:Connect(function(val)
			Sealz:Tween(Icon,Twnf,{
				TextTransparency = val and 0.500 or 1
			});
            if optionImage then Sealz:Tween(optionImage, Twnf, {ImageTransparency = val and 0.25 or 1}) end
		end)
		local optf = Sealz:CreateFloatWindow(ZIndex, canOpen ~= nil, true, true);
        NeverZenOptionChildren[optf.Root] = {}
        optf.Icon = Icon
        if optionImage and iconName == "settings" then
            local hovered = false
            local gearTween
            local function animateGear()
                if gearTween then gearTween:Cancel() end
                local angle = optf.Signal:Get() and 45 or (hovered and 12 or 0)
                gearTween = Sealz:Tween(optionImage, TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Rotation = angle})
            end
            Icon.MouseEnter:Connect(function() hovered = true; animateGear() end)
            Icon.MouseLeave:Connect(function() hovered = false; animateGear() end)
            optf.Signal:Connect(animateGear)
            Icon.Destroying:Connect(function() if gearTween then gearTween:Cancel() end end)
        end
        NeverZenShieldPopup(optf.Root)
        NeverZenTrackHover(optf.Root)
        NeverZenTrackHover(Icon)
        optf.Root.Destroying:Connect(function() NeverZenOptionChildren[optf.Root] = nil end)
        Signal:Connect(function(visible)
            if not visible then optf:SetWindow(false) end
        end)
		local OnDisable;
		optf.BaseX = BaseX or 150;
		Sealz:AddInput(Icon,function()
            if canOpen and not canOpen() then return end
            if optf.Signal:Get() then optf:SetWindow(false); return end
			if OnDisable then
				OnDisable:Disconnect();
				OnDisable = nil;
			end;
            local x, y = Icon.AbsolutePosition.X, Icon.AbsolutePosition.Y
            if canOpen then
                local camera = workspace.CurrentCamera
                local viewport = camera and camera.ViewportSize
                if viewport then
                    local layout = optf.Root:FindFirstChildOfClass("UIListLayout")
                    local contentHeight = layout and (layout.AbsoluteContentSize.Y + (optf.VerticalPadding or 5)) or optf.Root.AbsoluteSize.Y
                    x = math.clamp(x, 8, math.max(8, viewport.X - optf.BaseX - 8))
                    y = math.clamp(y, 8, math.max(8, viewport.Y - math.max(0, contentHeight) - 8))
                end
            end
			optf:SetPosition(Sealz:ResolvePosition(UDim2.fromOffset(x, y)));
			optf:SetWindow(true);
			OnDisable = UserInputService.InputBegan:Connect(function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                    local overChild = false
                    for _, child in ipairs(NeverZenOptionChildren[optf.Root] or {}) do
                        if child.Signal:Get() and NeverZenPointerOver(child.Root, Input) then
                            overChild = true
                            break
                        end
                    end
					if not overChild and not NeverZenPointerOver(Icon, Input) and not NeverZenPointerOver(optf.Root, Input) then
						optf:SetWindow(false);
						if OnDisable then
							OnDisable:Disconnect();
							OnDisable = nil;
						end;
					end;
				end;
			end)
		end)
		return optf;
	end;
	function Item:AddInput(arg)
		arg = Sealz:Format(arg,{
			Default = "",
			Placeholder = "",
			Numeric = false,
			Callback = function() end,
		});
		local InputFrame = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local TextBox = Instance.new("TextBox")
		InputFrame.Name = "InputFrame"
		InputFrame.Parent = Frame
        NeverZenHoverMotion(InputFrame, InputFrame, "input")
		InputFrame.AnchorPoint = Vector2.new(1, 0)
		InputFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
		InputFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		InputFrame.BorderSizePixel = 0
		InputFrame.Position = UDim2.new(1, 0, 0, 0)
		InputFrame.Size = UDim2.new(0, 20, 0, 22)
		InputFrame.ZIndex = ZIndex + 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = InputFrame
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = InputFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = InputFrame
		TextBox.Parent = InputFrame
		TextBox.BackgroundColor3 = Sealz.Theme.AccentColor
		TextBox.BackgroundTransparency = 1.000
		TextBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextBox.BorderSizePixel = 0
		TextBox.Size = UDim2.new(1, 0, 1, 0)
		TextBox.ZIndex = ZIndex + 18
		TextBox.ClearTextOnFocus = false
		TextBox.FontFace = Sealz.BoldFont
		TextBox.Text = tostring(arg.Default)
		TextBox.PlaceholderText = tostring(arg.Placeholder);
		TextBox.TextColor3 = Sealz.Theme.White
		TextBox.TextSize = 13.000
		TextBox.TextTransparency = 0.25
		local Update = function()
			local sea = Sealz:GetTextSize(TextBox);
			local min = TextService:GetTextSize(TextBox.PlaceholderText,13,Enum.Font.Code,Vector2.new(math.huge,math.huge));
			Sealz:Tween(InputFrame,Twnf,{
				Size = UDim2.new(0, math.min(tonumber(arg.MaxWidth) or math.huge, math.max(sea.X + 5,min.X + 5)), 0, 22)
			})
		end
		Signal:Connect(function(val)
			Sealz:Tween(InputFrame,Twnf,{
				BackgroundTransparency = if val then 0 else 1
			})
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = if val then 0 else 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = if val then 0.5 else 1
			})
			Sealz:Tween(TextBox,Twnf,{
				TextTransparency = if val then 0.25 else 1
			})
		end);
		Update();
		TextBox:GetPropertyChangedSignal('Text'):Connect(function()
			local txt = (arg.Numeric and Sealz:ParseNumber(TextBox.Text) or false) or (not arg.Numeric and TextBox.Text);
			if txt then
                local changed = arg.Default ~= txt
				arg.Default = txt;
                if changed then task.spawn(arg.Callback,txt) end
				Update();
			else
				TextBox.Text = string.gsub(TextBox.Text, '[^0-9.]', '');
				arg.Default = arg.Numeric and tonumber(TextBox.Text) or TextBox.Text;
			end
		end);
		local InputFN = {NeverZenConfigKind = "input"};
		function InputFN:GetValue()
			return arg.Default
		end
		function InputFN:SetValue(a)
            assert(type(a) == "string" or type(a) == "number", "Input value must be text or number")
			arg.Default = a;
			TextBox.Text = tostring(a);
			Update();
			arg.Callback(a);
		end;
		if arg.Flag or arg.Id then
			Sealz.Flags[arg.Flag or arg.Id] = InputFN;
		end;
		return InputFN;
	end;
	function Item:AddButton(Content: string, IconStr: string , Callback: ()-> ())
		local ButtonFrame = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local TextLabel = Instance.new("TextLabel")
		local Icon = Instance.new("TextLabel")
		ButtonFrame.Name = "ButtonFrame"
		ButtonFrame.Parent = Frame
        NeverZenHoverMotion(ButtonFrame, ButtonFrame, "button")
		ButtonFrame.BackgroundColor3 = Sealz.Theme.Background
		ButtonFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		ButtonFrame.BorderSizePixel = 0
        local buttonWidth = (Content == "Import" or Content == "Export") and 68 or (Content == "Copy" and 60 or 55)
		ButtonFrame.Size = UDim2.new(0, buttonWidth, 0, 20)
		ButtonFrame.ZIndex =  ZIndex + 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = ButtonFrame
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = ButtonFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = ButtonFrame
		TextLabel.Parent = ButtonFrame
		TextLabel.AnchorPoint = Vector2.new(0, 0.5)
		TextLabel.BackgroundColor3 = Sealz.Theme.AccentColor
		TextLabel.BackgroundTransparency = 1.000
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.BorderSizePixel = 0
		TextLabel.Position = UDim2.new(0, 20, 0.5, 0)
		TextLabel.Size = UDim2.new(1, -25, 0, 15)
		TextLabel.ZIndex = ZIndex + 18
		TextLabel.FontFace = Sealz.BoldFont
		TextLabel.Text = Content
		TextLabel.TextColor3 = Sealz.Theme.White
		TextLabel.TextSize = 13.000
		TextLabel.TextTransparency = 0.500
		TextLabel.TextXAlignment = Enum.TextXAlignment.Left
		Icon.Name = "Icon"
		Icon.Parent = ButtonFrame
		Icon.AnchorPoint = Vector2.new(0, 0.5)
		Icon.BackgroundColor3 = Sealz.Theme.AccentColor
		Icon.BackgroundTransparency = 1.000
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.BorderSizePixel = 0
		Icon.Position = UDim2.new(0, 0, 0.5, 0)
		Icon.Size = UDim2.new(0, 18, 0, 18)
		Icon.ZIndex = ZIndex + 18
		Icon.FontFace = Sealz.IconFont
		Icon.Text = IconStr or "mouse-button-left"
		Icon.TextColor3 = Sealz.Theme.White
		Icon.TextSize = 12.000
		Icon.TextWrapped = true
        local trashIcon
        if IconStr == "trash" or (type(IconStr) == "string" and NeverZenIconAtlas[NeverZenIconAliases[IconStr] or IconStr]) then
            Icon.Text = ""
            trashIcon = Instance.new("ImageLabel")
            trashIcon.Name = "TrashIcon"
            trashIcon.BackgroundTransparency = 1
            trashIcon.AnchorPoint = Vector2.new(0.5, 0.5)
            trashIcon.Position = UDim2.fromScale(0.5, 0.5)
            trashIcon.Size = UDim2.fromOffset(12, 12)
            trashIcon.ZIndex = ZIndex + 19
            if IconStr == "trash" then
                trashIcon.Image = "rbxassetid://10747362241"
            else
                setNeverZenIcon(trashIcon, IconStr)
            end
            trashIcon.ImageColor3 = Sealz.Theme.White
            trashIcon.ImageTransparency = Signal:Get() and 0 or 1
            trashIcon.Parent = Icon
        end
		Signal:Connect(function(val)
            if trashIcon then
                Sealz:Tween(trashIcon, Twnf, {ImageTransparency = val and 0 or 1})
            end
			Sealz:Tween(ButtonFrame,Twnf,{
				BackgroundTransparency = val and 0 or 1
			})
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = val and (OwnerWindow and 0.62 or 0) or 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = val and (OwnerWindow and 0.88 or 0.5) or 1
			})
			Sealz:Tween(TextLabel,Twnf,{
				TextTransparency = val and 0.5 or 1
			})
			Sealz:Tween(Icon,Twnf,{
				TextTransparency = val and 0 or 1
			})
		end);
		local bth = Sealz:AddInput(ButtonFrame,function()
			Callback();
		end)
	end;
	return Item;
end;
function Sealz:CreateColorPickerFloatWindow(ZIndex)
    local Twnf = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local FloatColorFrame = Instance.new("Frame")
    Sealz.ThemeFloatRoots[FloatColorFrame] = true
	local UIStroke = Instance.new("UIStroke")
	local UIShadow = Instance.new("UIShadow")
	local UICorner = Instance.new("UICorner")
	local PickerFrame = Instance.new("Frame")
	local MainColorFrame = Instance.new("Frame")
	local UIGradient = Instance.new("UIGradient")
	local UICorner_2 = Instance.new("UICorner")
	local WhiteColorFrame = Instance.new("Frame")
	local UIGradient_2 = Instance.new("UIGradient")
	local UICorner_3 = Instance.new("UICorner")
	local BlackColorFrame = Instance.new("Frame")
	local UIGradient_3 = Instance.new("UIGradient")
	local UICorner_4 = Instance.new("UICorner")
	local UIShadow_2 = Instance.new("UIShadow")
	local UIStroke_2 = Instance.new("UIStroke")
	local UICorner_5 = Instance.new("UICorner")
	local PickerCircle = Instance.new("Frame")
	local UIStroke_3 = Instance.new("UIStroke")
	local UICorner_6 = Instance.new("UICorner")
	local ColorZonepicker = Instance.new("Frame")
	local UIGradient_4 = Instance.new("UIGradient")
	local UICorner_7 = Instance.new("UICorner")
	local ColorSlider = Instance.new("Frame")
	local UIStroke_4 = Instance.new("UIStroke")
	local UICorner_8 = Instance.new("UICorner")
	local HexFrame = Instance.new("Frame")
	local UIStroke_5 = Instance.new("UIStroke")
	local UICorner_9 = Instance.new("UICorner")
	local UIShadow_3 = Instance.new("UIShadow")
	local TextBox = Instance.new("TextBox")
	FloatColorFrame.Name = "FloatColorFrame"
	FloatColorFrame.Parent = Sealz.ScreenGui
	FloatColorFrame.BackgroundColor3 = Sealz.Theme.Background
	FloatColorFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	FloatColorFrame.BorderSizePixel = 0
	FloatColorFrame.ClipsDescendants = true
	FloatColorFrame.Position = UDim2.new(255,0,255,0)
	FloatColorFrame.Size = UDim2.new(0, 360, 0, 250)
	FloatColorFrame.ZIndex = ZIndex + 525
    NeverZenShieldPopup(FloatColorFrame)
	local popupMotion = NeverZenPopupMotion(FloatColorFrame, nil, true)
	UIStroke.Color = Sealz.Theme.Stroke
	UIStroke.Parent = FloatColorFrame
	UIShadow.BlurRadius = UDim.new(0, 20)
	UIShadow.Transparency = 0.500
	UIShadow.Parent = FloatColorFrame
	UICorner.Parent = FloatColorFrame
	PickerFrame.Name = "PickerFrame"
	PickerFrame.Parent = FloatColorFrame
	PickerFrame.BackgroundColor3 = Color3.new(1,1,1)
	PickerFrame.BackgroundTransparency = 1.000
	PickerFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	PickerFrame.BorderSizePixel = 0
	PickerFrame.Position = UDim2.new(0, 15, 0, 15)
	PickerFrame.Size = UDim2.new(0, 190, 0, 190)
	PickerFrame.ZIndex = ZIndex + 526
	MainColorFrame.Name = "MainColorFrame"
	MainColorFrame.Parent = PickerFrame
	MainColorFrame.BackgroundColor3 = Color3.fromRGB(255, 0, 4)
	MainColorFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	MainColorFrame.BorderSizePixel = 0
	MainColorFrame.Size = UDim2.new(1, 0, 1, 0)
	MainColorFrame.ZIndex = ZIndex + 526
	UIGradient.Transparency = NumberSequence.new{NumberSequenceKeypoint.new(0.00, 1.00), NumberSequenceKeypoint.new(1.00, 0.00)}
	UIGradient.Parent = MainColorFrame
	UICorner_2.Parent = MainColorFrame
	WhiteColorFrame.Name = "WhiteColorFrame"
	WhiteColorFrame.Parent = PickerFrame
	WhiteColorFrame.BackgroundColor3 = Color3.new(1,1,1)
	WhiteColorFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	WhiteColorFrame.BorderSizePixel = 0
	WhiteColorFrame.Size = UDim2.new(1, 0, 1, 0)
	WhiteColorFrame.ZIndex = ZIndex + 526
	UIGradient_2.Rotation = -180
	UIGradient_2.Transparency = NumberSequence.new{NumberSequenceKeypoint.new(0.00, 1.00), NumberSequenceKeypoint.new(1.00, 0.00)}
	UIGradient_2.Parent = WhiteColorFrame
	UICorner_3.Parent = WhiteColorFrame
	BlackColorFrame.Name = "BlackColorFrame"
	BlackColorFrame.Parent = PickerFrame
	BlackColorFrame.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	BlackColorFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	BlackColorFrame.BorderSizePixel = 0
	BlackColorFrame.Size = UDim2.new(1, 0, 1, 0)
	BlackColorFrame.ZIndex = ZIndex + 527
	UIGradient_3.Rotation = 90
	UIGradient_3.Transparency = NumberSequence.new{NumberSequenceKeypoint.new(0.00, 1.00), NumberSequenceKeypoint.new(1.00, 0.00)}
	UIGradient_3.Parent = BlackColorFrame
	UICorner_4.Parent = BlackColorFrame
	UIShadow_2.BlurRadius = UDim.new(0, 20)
	UIShadow_2.Transparency = 0.500
	UIShadow_2.Parent = PickerFrame
	UIStroke_2.Color = Color3.fromRGB(47, 47, 47)
	UIStroke_2.Parent = PickerFrame
	UICorner_5.Parent = PickerFrame
	PickerCircle.Name = "PickerCircle"
	PickerCircle.Parent = PickerFrame
	PickerCircle.AnchorPoint = Vector2.new(0.5, 0.5)
	PickerCircle.BackgroundColor3 = Color3.new(1,1,1)
	PickerCircle.BackgroundTransparency = 1.000
	PickerCircle.BorderColor3 = Color3.fromRGB(0, 0, 0)
	PickerCircle.BorderSizePixel = 0
	PickerCircle.Position = UDim2.new(0.5, 0, 0.5, 0)
	PickerCircle.Size = UDim2.new(0, 10, 0, 10)
	PickerCircle.ZIndex = ZIndex + 529
	UIStroke_3.Color = Color3.new(1, 1, 1)
	UIStroke_3.Parent = PickerCircle
	UICorner_6.TopLeftRadius = UDim.new(1, 0)
	UICorner_6.TopRightRadius = UDim.new(1, 0)
	UICorner_6.BottomLeftRadius = UDim.new(1, 0)
	UICorner_6.BottomRightRadius = UDim.new(1, 0)
	UICorner_6.Parent = PickerCircle
	ColorZonepicker.Name = "ColorZonepicker"
	ColorZonepicker.Parent = FloatColorFrame
	ColorZonepicker.AnchorPoint = Vector2.new(1, 0)
	ColorZonepicker.BackgroundColor3 = Color3.new(1,1,1)
	ColorZonepicker.BorderColor3 = Color3.fromRGB(0, 0, 0)
	ColorZonepicker.BorderSizePixel = 0
	ColorZonepicker.Position = UDim2.new(0, 235, 0, 15)
	ColorZonepicker.Size = UDim2.new(0, 20, 0, 190)
	ColorZonepicker.ZIndex = ZIndex + 526
	UIGradient_4.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)), ColorSequenceKeypoint.new(0.10, Color3.fromRGB(255, 153, 0)), ColorSequenceKeypoint.new(0.20, Color3.fromRGB(203, 255, 0)), ColorSequenceKeypoint.new(0.30, Color3.fromRGB(50, 255, 0)), ColorSequenceKeypoint.new(0.40, Color3.fromRGB(0, 255, 102)), ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)), ColorSequenceKeypoint.new(0.60, Color3.fromRGB(0, 101, 255)), ColorSequenceKeypoint.new(0.70, Color3.fromRGB(50, 0, 255)), ColorSequenceKeypoint.new(0.80, Color3.fromRGB(204, 0, 255)), ColorSequenceKeypoint.new(0.90, Color3.fromRGB(255, 0, 153)), ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0))}
	UIGradient_4.Rotation = 90
	UIGradient_4.Parent = ColorZonepicker
	UICorner_7.TopLeftRadius = UDim.new(0, 4)
	UICorner_7.TopRightRadius = UDim.new(0, 4)
	UICorner_7.BottomLeftRadius = UDim.new(0, 4)
	UICorner_7.BottomRightRadius = UDim.new(0, 4)
	UICorner_7.Parent = ColorZonepicker
	ColorSlider.Name = "ColorSlider"
	ColorSlider.Parent = ColorZonepicker
	ColorSlider.AnchorPoint = Vector2.new(0.5, 0)
	ColorSlider.BackgroundColor3 = Color3.new(1,1,1)
	ColorSlider.BackgroundTransparency = 1.000
	ColorSlider.BorderColor3 = Color3.fromRGB(0, 0, 0)
	ColorSlider.BorderSizePixel = 0
	ColorSlider.Position = UDim2.new(0.5, 0, 0, 0)
	ColorSlider.Size = UDim2.new(1, 5, 0, 5)
	ColorSlider.ZIndex = ZIndex + 527
	UIStroke_4.Thickness = 2.000
	UIStroke_4.Parent = ColorSlider
	UICorner_8.TopLeftRadius = UDim.new(0, 4)
	UICorner_8.TopRightRadius = UDim.new(0, 4)
	UICorner_8.BottomLeftRadius = UDim.new(0, 4)
	UICorner_8.BottomRightRadius = UDim.new(0, 4)
	UICorner_8.Parent = ColorSlider
	HexFrame.Name = "HexFrame"
	HexFrame.Parent = FloatColorFrame
	HexFrame.AnchorPoint = Vector2.new(0, 1)
	HexFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
	HexFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	HexFrame.BorderSizePixel = 0
	HexFrame.ClipsDescendants = true
	HexFrame.Position = UDim2.new(0, 15, 1, -15)
	HexFrame.Size = UDim2.new(0, 220, 0, 20)
	HexFrame.ZIndex = ZIndex + 526
	UIStroke_5.Color = Sealz.Theme.Stroke
	UIStroke_5.Parent = HexFrame
	UICorner_9.TopLeftRadius = UDim.new(0, 4)
	UICorner_9.TopRightRadius = UDim.new(0, 4)
	UICorner_9.BottomLeftRadius = UDim.new(0, 4)
	UICorner_9.BottomRightRadius = UDim.new(0, 4)
	UICorner_9.Parent = HexFrame
	UIShadow_3.BlurRadius = UDim.new(0, 20)
	UIShadow_3.Transparency = 0.500
	UIShadow_3.Parent = HexFrame
	TextBox.Parent = HexFrame
	TextBox.AnchorPoint = Vector2.new(0.5, 0.5)
	TextBox.BackgroundColor3 = Color3.new(1, 1, 1)
	TextBox.BackgroundTransparency = 1.000
	TextBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
	TextBox.BorderSizePixel = 0
	TextBox.Position = UDim2.new(0.5, 0, 0.5, 0)
	TextBox.Size = UDim2.new(1, 0, 1, 0)
	TextBox.ZIndex =  ZIndex + 527
	TextBox.ClearTextOnFocus = false
	TextBox.FontFace = Sealz.BoldFont
	TextBox.Text = "#ffffff"
	TextBox.TextColor3 = Sealz.Theme.White
	TextBox.TextSize = 12.000
	local Onrender = function(value)
		Sealz:Tween(FloatColorFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1
		});
		Sealz:Tween(UIStroke,Twnf,{
			Transparency = value and 0 or 1
		});
		Sealz:Tween(UIShadow,Twnf,{
			Transparency = value and 0.5 or 1
		});
		Sealz:Tween(MainColorFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1
		});
		Sealz:Tween(WhiteColorFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1
		});
		Sealz:Tween(BlackColorFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1
		});
		Sealz:Tween(UIShadow_2,Twnf,{
			Transparency = value and 0.5 or 1
		});
		Sealz:Tween(UIStroke_2,Twnf,{
			Transparency = value and 0 or 1
		});
		Sealz:Tween(UIStroke_4,Twnf,{
			Transparency = value and 0 or 1
		});
		Sealz:Tween(UIStroke_5,Twnf,{
			Transparency = value and 0 or 1
		});
		Sealz:Tween(HexFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1
		});
		Sealz:Tween(TextBox,Twnf,{
			TextTransparency = value and 0 or 1
		});
		Sealz:Tween(UIStroke_3,Twnf,{
			Transparency = value and 0 or 1
		});
		Sealz:Tween(ColorZonepicker,Twnf,{
			BackgroundTransparency = value and 0 or 1
		});
		Sealz:Tween(ColorZonepicker,Twnf,{
			BackgroundTransparency = value and 0 or 1
		});
	end;
	Onrender(false);
	local Color = {};
    Color.Signal = CreateSignal(false)
	Color.H = 1;
	Color.S = 1;
	Color.V = 1;
    local rgbInputs = {}
    for i, channel in ipairs({"R", "G", "B"}) do
        local label = Instance.new("TextLabel")
        label.Name = "RGBLabel"; label.BackgroundTransparency = 1; label.Position = UDim2.fromOffset(253, 30 + (i-1)*48)
        label.Size = UDim2.fromOffset(20,28); label.Text = channel; label.FontFace = Sealz.BoldFont
        label.TextSize = 13; label.TextColor3 = Sealz.Theme.White; label.ZIndex = ZIndex + 527; label.Parent = FloatColorFrame
        local field = Instance.new("TextBox")
        field.Name = "RGBInput"; field.Position = UDim2.fromOffset(277,30+(i-1)*48); field.Size=UDim2.fromOffset(70,28)
        field.BackgroundColor3=Sealz.Theme.ItemBackground; field.BorderSizePixel=0; field.TextColor3=Sealz.Theme.White
        field.FontFace=Sealz.BoldFont; field.TextSize=13; field.ClearTextOnFocus=false; field.ZIndex=ZIndex+527; field.Parent=FloatColorFrame
        local corner=Instance.new("UICorner"); corner.CornerRadius=UDim.new(0,5); corner.Parent=field
        rgbInputs[i]=field
        Color.Signal:Connect(function(visible)
            field.TextEditable=visible
            Sealz:Tween(field,Twnf,{BackgroundTransparency=visible and 0 or 1,TextTransparency=visible and 0 or 1})
            Sealz:Tween(label,Twnf,{TextTransparency=visible and 0 or 1})
        end)
        field.BackgroundTransparency=1; field.TextTransparency=1; label.TextTransparency=1
        field.FocusLost:Connect(function()
            local r,g,b = Color3.fromHSV(Color.H,Color.S,Color.V).R, Color3.fromHSV(Color.H,Color.S,Color.V).G, Color3.fromHSV(Color.H,Color.S,Color.V).B
            local value=math.clamp(tonumber(field.Text) or math.round(({r,g,b})[i]*255),0,255)/255
            if i==1 then r=value elseif i==2 then g=value else b=value end
            Color:Set(Color3.new(r,g,b):ToHSV())
        end)
    end
	TextBox.FocusLost:Connect(function()
		local hex = TextBox.Text:gsub("#","");
		local m,d = pcall(Color3.fromHex , hex);
		if m then
			Color:Set(d:ToHSV());
		end;
	end)
	function Color:SetWindow(value)
        value = value == true
        if Color.Signal:Get() == value then return end
        popupMotion:SetVisible(value)
        Color.Signal:Fire(value)
		Onrender(value);
	end;
	function Color:SetPosition(value)
        popupMotion:SetPosition(value)
	end;
    function Color:Update()
        local full = Color3.fromHSV(Color.H, Color.S, Color.V)
        MainColorFrame.BackgroundColor3 = Color3.fromHSV(Color.H, 1, 1)
        local hex = "#" .. full:ToHex()
        if TextBox.Text ~= hex then TextBox.Text = hex end
        for i, component in ipairs({full.R,full.G,full.B}) do
            if not rgbInputs[i]:IsFocused() then rgbInputs[i].Text=tostring(math.round(component*255)) end
        end
        PickerCircle.Position = UDim2.fromScale(Color.S, 1 - Color.V)
        ColorSlider.Position = UDim2.new(0.5, 0, Color.H, 0)
        if Color.Callback then Color.Callback(full) end
    end
    function Color:Set(h, saturation, value)
        Color.H, Color.S, Color.V = h, saturation, value
        Color:Update()
    end
    Color.Root = FloatColorFrame
    local dragging, touch
    local function applyPoint(point)
        if not dragging then return end
        if dragging == "hue" then
            local pos, size = ColorZonepicker.AbsolutePosition, ColorZonepicker.AbsoluteSize
            if size.Y <= 0 then return end
            Color.H = math.clamp((point.Y - pos.Y) / size.Y, 0, 1)
        else
            local pos, size = PickerFrame.AbsolutePosition, PickerFrame.AbsoluteSize
            if size.X <= 0 or size.Y <= 0 then return end
            Color.S = math.clamp((point.X - pos.X) / size.X, 0, 1)
            Color.V = 1 - math.clamp((point.Y - pos.Y) / size.Y, 0, 1)
        end
        Color:Update()
    end
    local function startDrag(kind, input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        dragging = kind
        touch = input.UserInputType == Enum.UserInputType.Touch and input or nil
        local point = touch and Vector2.new(input.Position.X, input.Position.Y) or Vector2.new(Mouse.X, Mouse.Y)
        applyPoint(point)
    end
    ColorZonepicker.InputBegan:Connect(function(input) startDrag("hue", input) end)
    PickerFrame.InputBegan:Connect(function(input) startDrag("square", input) end)
    local moveConnection = UserInputService.InputChanged:Connect(function(input)
        if not dragging then return end
        if touch then
            if input ~= touch then return end
            applyPoint(Vector2.new(input.Position.X, input.Position.Y))
        elseif input.UserInputType == Enum.UserInputType.MouseMovement then
            applyPoint(Vector2.new(Mouse.X, Mouse.Y))
        end
    end)
    local endConnection = UserInputService.InputEnded:Connect(function(input)
        if (touch and input == touch) or (not touch and input.UserInputType == Enum.UserInputType.MouseButton1) then dragging, touch = nil, nil end
    end)
    local focusConnection = UserInputService.WindowFocusReleased:Connect(function() dragging, touch = nil, nil end)
    Color.Signal:Connect(function(visible) if not visible then dragging, touch = nil, nil end end)
    FloatColorFrame.Destroying:Connect(function()
        dragging, touch = nil, nil
        moveConnection:Disconnect(); endConnection:Disconnect(); focusConnection:Disconnect()
    end)

	Color:Update()
	return Color;
end;
function Sealz:CreateDropdownFloatWindow(ZIndex)
    local Twnf = TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
	local DropdownFloatFrame = Instance.new("Frame")
    Sealz.ThemeFloatRoots[DropdownFloatFrame] = true
	local UIStroke = Instance.new("UIStroke")
	local UIShadow = Instance.new("UIShadow")
	local UICorner = Instance.new("UICorner")
	local SearchFrame = Instance.new("Frame")
	local UIStroke_2 = Instance.new("UIStroke")
	local UICorner_2 = Instance.new("UICorner")
	local UIShadow_2 = Instance.new("UIShadow")
	local TextBox = Instance.new("TextBox")
	local ScrollingFrame = Instance.new("ScrollingFrame")
	local UIListLayout = Instance.new("UIListLayout")
	DropdownFloatFrame.Name = "DropdownFloatFrame"
	DropdownFloatFrame.Parent = Sealz.ScreenGui
	DropdownFloatFrame.BackgroundColor3 = Sealz.Theme.Background
	DropdownFloatFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	DropdownFloatFrame.BorderSizePixel = 0
	DropdownFloatFrame.ClipsDescendants = true
	DropdownFloatFrame.Position = UDim2.new(255,0,255,0)
	DropdownFloatFrame.Size = UDim2.new(0, 193, 0, 135)
	DropdownFloatFrame.ZIndex = ZIndex + 525
	DropdownFloatFrame.Visible = false;
    NeverZenShieldPopup(DropdownFloatFrame)
    local popupMotion = NeverZenPopupMotion(DropdownFloatFrame, nil, true)

	UIStroke.Color = Sealz.Theme.Stroke
	UIStroke.Parent = DropdownFloatFrame
	UIShadow.BlurRadius = UDim.new(0, 20)
	UIShadow.Transparency = 0.500
	UIShadow.Parent = DropdownFloatFrame
	UICorner.Parent = DropdownFloatFrame
	SearchFrame.Name = "SearchFrame"
	SearchFrame.Parent = DropdownFloatFrame
	SearchFrame.AnchorPoint = Vector2.new(0.5, 0)
	SearchFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
	SearchFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	SearchFrame.BorderSizePixel = 0
	SearchFrame.ClipsDescendants = true
	SearchFrame.Position = UDim2.new(0.5, 0, 0, 10)
	SearchFrame.Size = UDim2.new(1, -25, 0, 20)
	SearchFrame.ZIndex = ZIndex + 526
	UIStroke_2.Color = Sealz.Theme.Stroke
	UIStroke_2.Parent = SearchFrame
	UICorner_2.TopLeftRadius = UDim.new(0, 4)
	UICorner_2.TopRightRadius = UDim.new(0, 4)
	UICorner_2.BottomLeftRadius = UDim.new(0, 4)
	UICorner_2.BottomRightRadius = UDim.new(0, 4)
	UICorner_2.Parent = SearchFrame
	UIShadow_2.BlurRadius = UDim.new(0, 20)
	UIShadow_2.Transparency = 0.500
	UIShadow_2.Parent = SearchFrame
	TextBox.Parent = SearchFrame
	TextBox.AnchorPoint = Vector2.new(0.5, 0.5)
	TextBox.BackgroundColor3 = Sealz.Theme.AccentColor
	TextBox.BackgroundTransparency = 1.000
	TextBox.BorderColor3 = Color3.fromRGB(0, 0, 0)
	TextBox.BorderSizePixel = 0
	TextBox.Position = UDim2.new(0.5, 0, 0.5, 0)
	TextBox.Size = UDim2.new(1, 0, 1, 0)
	TextBox.ZIndex =ZIndex + 527
	TextBox.FontFace = Sealz.BoldFont
	TextBox.PlaceholderText = "Search"
	TextBox.Text = ""
	TextBox.TextColor3 = Sealz.Theme.White
	TextBox.TextSize = 12.000
	ScrollingFrame.Parent = DropdownFloatFrame
	ScrollingFrame.Active = true
	ScrollingFrame.AnchorPoint = Vector2.new(0.5, 0)
	ScrollingFrame.BackgroundColor3 = Sealz.Theme.AccentColor
	ScrollingFrame.BackgroundTransparency = 1.000
	ScrollingFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	ScrollingFrame.BorderSizePixel = 0
	ScrollingFrame.Position = UDim2.new(0.5, 0, 0, 35)
	ScrollingFrame.Size = UDim2.new(1, -25, 1, -40)
	ScrollingFrame.ZIndex =ZIndex + 528
	ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
	ScrollingFrame.ScrollBarThickness = 0
    ScrollingFrame.ScrollBarImageTransparency = 1
    ScrollingFrame.TopImage = ""
    ScrollingFrame.MidImage = ""
    ScrollingFrame.BottomImage = ""
    ScrollingFrame.ScrollingDirection = Enum.ScrollingDirection.Y
    ScrollingFrame.VerticalScrollBarInset = Enum.ScrollBarInset.None
    ScrollingFrame.HorizontalScrollBarInset = Enum.ScrollBarInset.None
	ScrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y;
	UIListLayout.Parent = ScrollingFrame
	UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	local signal = CreateSignal(false);
	local Data = {};
	Data.Signal = signal;
	Data.SearchBar = false;
	Data.Root = DropdownFloatFrame;
	Data.HightestX = 200;
	signal:Connect(function(value)
        if value ~= signal:Get() then return end
		if not Data.SearchBar then
			SearchFrame.Size = UDim2.new(1, -25, 0, 20)
			SearchFrame.Visible = false;
			ScrollingFrame.Position = UDim2.new(0.5, 0, 0, 5)
			ScrollingFrame.Size = UDim2.new(1, -25, 1, -10)
            local height = math.min(UIListLayout.AbsoluteContentSize.Y / popupMotion:GetScale() + 10,255)
            if value then DropdownFloatFrame.Size = UDim2.fromOffset(Data.HightestX, height) end
		else
			ScrollingFrame.Position = UDim2.new(0.5, 0, 0, 35)
			SearchFrame.Size = UDim2.new(1, -25, 0, 20)
			SearchFrame.Visible = true;
			ScrollingFrame.Size = UDim2.new(1, -25, 1, -40)
            local height = math.min(UIListLayout.AbsoluteContentSize.Y / popupMotion:GetScale() + 40,255)
            if value then DropdownFloatFrame.Size = UDim2.fromOffset(Data.HightestX, height) end
		end;
		Sealz:Tween(DropdownFloatFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1,
		});
		Sealz:Tween(UIStroke,Twnf,{
			Transparency = value and 0 or 1,
		});
		Sealz:Tween(UIShadow,Twnf,{
			Transparency = value and 0.5 or 1,
		});
		Sealz:Tween(SearchFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1,
		});
		Sealz:Tween(UIStroke_2,Twnf,{
			Transparency = value and 0 or 1,
		});
		Sealz:Tween(UIShadow_2,Twnf,{
			Transparency = value and 0.5 or 1,
		});
		Sealz:Tween(TextBox,Twnf,{
			TextTransparency = value and 0 or 1,
		});
	end);
	signal:Fire(false);
    function Data:SetWindow(value)
        value = value == true
        if signal:Get() == value then return end
        popupMotion:SetVisible(value)
        signal:Fire(value)
        if not value then TextBox.Text = "" end
    end;
	TextBox:GetPropertyChangedSignal('Text'):Connect(function()
		if SearchFrame.Visible then
			local byte = TextBox.Text;
			for i,v in next , ScrollingFrame:GetChildren() do
				if v:IsA('Frame') then
					if v:GetAttribute("txt") and byte:byte() then
						local match = string.lower(v:GetAttribute("txt"));
						if string.find(match , TextBox.Text:lower() , 1 , true) then
							v.Visible = true;
						else
							v.Visible = false;
						end
					else
						v.Visible = true;
					end
				end;
			end
		end;
	end);
	function Data:SetPosition(value)
		popupMotion:SetPosition(value)
	end;
	Data.Values = {};
	Data.Multi = false;
	Data.Default = {};
	local cache = {};
	local funcs = {};
	function Data:Update()
		for i,v in next , ScrollingFrame:GetChildren() do
			if v:IsA('Frame') then
				v:Destroy();
			end;
		end;
		for i,v in next , cache do
			v:Disconnect();
		end;
		table.clear(cache);
		table.clear(funcs);
		local x = 0;
		for i,v in next , Data.Values do
			local Frame = Instance.new("Frame")
			local Icon = Instance.new("TextLabel")
			local UIGradient = Instance.new("UIGradient")
			local Label = Instance.new("TextLabel")
			local UIGradient_2 = Instance.new("UIGradient")
			Frame:SetAttribute("txt",tostring(v));
			local size = TextService:GetTextSize(tostring(v),12,Enum.Font.Code,Vector2.new(math.huge,math.huge));
			if size.X > x then
				x = size.X
			end;
			Frame.Parent = ScrollingFrame
			Frame.BackgroundColor3 = Sealz.Theme.AccentColor
			Frame.BackgroundTransparency = 1.000
			Frame.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Frame.BorderSizePixel = 0
			Frame.ClipsDescendants = true
			Frame.Size = UDim2.new(1, 0, 0, 20)
			Frame.ZIndex =ZIndex + 528
			Icon.Name = "Icon"
			Icon.Parent = Frame
			Icon.AnchorPoint = Vector2.new(0, 0.5)
			Icon.BackgroundColor3 = Sealz.Theme.AccentColor
			Icon.BackgroundTransparency = 1.000
			Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Icon.BorderSizePixel = 0
			Icon.Position = UDim2.new(0, 0, 0.5, 0)
			Icon.Size = UDim2.new(0, 17, 0, 25)
			Icon.ZIndex = ZIndex + 529
			Icon.FontFace = Sealz.IconFont;
			Icon.Text = "check"
			Icon.TextColor3 = Sealz.Theme.White
			Icon.TextSize = 16.000
			Icon.TextTransparency = 1.000
			Icon.TextWrapped = true
			UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
			UIGradient.Rotation = 90
			UIGradient.Parent = Icon
			Label.Name = "Label"
			Label.Parent = Frame
			Label.AnchorPoint = Vector2.new(0, 0.5)
			Label.BackgroundColor3 = Sealz.Theme.AccentColor
			Label.BackgroundTransparency = 1.000
			Label.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Label.BorderSizePixel = 0
			Label.Position = UDim2.new(0, 1, 0.5, 0)
			Label.Size = UDim2.new(1, -25, 0, 15)
			Label.ZIndex = ZIndex + 529
			Label.FontFace = Sealz.BoldFont
			Label.Text = tostring(v)
			Label.TextColor3 = Sealz.Theme.White
			Label.TextSize = 12.000
			Label.TextTransparency = 0.500
			Label.TextXAlignment = Enum.TextXAlignment.Left
			UIGradient_2.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
			UIGradient_2.Rotation = 90
			UIGradient_2.Parent = Label
			local visual = function()
				local value = (
					v == Data.Default or
						(
							typeof(Data.Default) == "table" and
							(Data.Default[v] or table.find(Data.Default,v))
						)
				);
				Sealz:Tween(Label,Twnf,{
					TextTransparency = value and 0.25 or 0.5;
					Position = value and UDim2.new(0, 25, 0.5, 0) or UDim2.new(0, 1, 0.5, 0)
				});
				Sealz:Tween(Icon,Twnf,{
					TextTransparency = value and 0 or 1;
				});
			end;
			local load = function(value)
				if value then
					visual()
				else
					Sealz:Tween(Label,Twnf,{
						TextTransparency = 1;
					});
					Sealz:Tween(Icon,Twnf,{
						TextTransparency = 1;
					});
				end;
			end;
			table.insert(funcs,visual);
			if signal:Get() then
				visual()
			else
				load(false);
			end;
			if Data.Multi then
				local _,input = Sealz:AddInput(Frame,function()
					Data.Default[v] = not Data.Default[v];
					for i,v in next , funcs do
						v();
					end;
					if Data.Callback then
						Data.Callback(Data.Default)
					end
				end);
				table.insert(cache,input);
			else
				local _,input = Sealz:AddInput(Frame,function()
					Data.Default = v;
                    Data:SetWindow(false)
					for i,v in next , funcs do
						v();
					end;
					if Data.Callback then
						Data.Callback(Data.Default)
					end
				end);
				table.insert(cache,input);
			end;
			table.insert(cache,signal:Connect(load));
		end
		Data.HightestX = math.max(x + 55, Data.MinimumWidth or 0);
	end;
	return Data;
end;
function Sealz:FormatTable(value)
	if not value then return 'None'; end;
	local Out;
	if typeof(value) == 'table' then
		if #value > 0 then
			local x = {};
			for i,v in next , value do
				table.insert(x , tostring(v))
			end;
			Out = table.concat(x,' , ');
			if #x <= 0 then
				Out = "None"
			end
		else
			local x = {};
			for i,v in next , value do
				if v == true then
					table.insert(x , tostring(i));
				end
			end;
			Out = table.concat(x,' , ');
			if #x <= 0 then
				Out = "None"
			end
		end;
	else
		Out = tostring(value);
	end;
	return Out;
end
function Sealz:ParseNumber(str)
	local out = string.gsub(tostring(str), '[^0-9.]', '')
	if tonumber(out) then
		return tonumber(out);
	end;
	return nil;
end
function Sealz:ResolvePosition(pos: UDim2)
	return UDim2.new(pos.X.Scale,pos.X.Offset,pos.Y.Scale,pos.Y.Offset + math.abs(Sealz.ScreenGui.AbsolutePosition.Y))
end;
function Sealz:KeyToString(key)
	if not key then
		return "None"
	end;
	if typeof(key) == "string" then
		return key
	end;
	return Sealz.InputRender[key] or key.Name
end;
local MouseInfo = {
	[Enum.UserInputType.MouseButton1] = true,
	[Enum.UserInputType.MouseButton2] = true,
	[Enum.UserInputType.MouseButton3] = true,
};
Sealz.InputRender = {
	[Enum.UserInputType.MouseButton1] = "M1",
	[Enum.UserInputType.MouseButton2] = "M2",
	[Enum.UserInputType.MouseButton3] = "M3",
	[Enum.KeyCode.LeftAlt] = "LAlt",
	[Enum.KeyCode.RightAlt] = "RAlt",
	[Enum.KeyCode.LeftControl] = "LCtrl",
	[Enum.KeyCode.RightControl] = "RCtrl",
	[Enum.KeyCode.LeftSuper] = "SUPER",
	[Enum.KeyCode.RightSuper] = "SUPER",
	[Enum.KeyCode.LeftShift] = "LShift",
	[Enum.KeyCode.RightShift] = "Rshift",
};
local reback = {};
for i,v in next , Sealz.InputRender do
	reback[v] = i;
end;
Sealz.InputResolve = reback;
Sealz.CapturedBindingInputs = setmetatable({}, {__mode = "k"})
Sealz.CapturedBindingKeys = {}
function Sealz:IsBindingInput(input)
    return self.BindingKey or self.CapturedBindingInputs[input] or self.CapturedBindingKeys[input.KeyCode] or self.CapturedBindingKeys[input.UserInputType]
end
function Sealz:WaitForInput(blacklist)
	local input = nil;
	while not input do
		local Await = UserInputService.InputBegan:Wait();
		if Await.KeyCode ~= Enum.KeyCode.Unknown then
			if not blacklist[Await.KeyCode] and not table.find(blacklist , Await.KeyCode) then
				input = Await.KeyCode;
			end;
		elseif MouseInfo[Await.UserInputType] then
			if not blacklist[Await.UserInputType] and not table.find(blacklist , Await.UserInputType) then
				input = Await.UserInputType;
			end;
		end;
        if input then
            self.CapturedBindingInputs[Await] = true
            self.CapturedBindingKeys[input] = true
            local releaseConnection
            releaseConnection = UserInputService.InputEnded:Connect(function(released)
                if released.KeyCode == input or released.UserInputType == input then
                    self.CapturedBindingKeys[input] = nil
                    releaseConnection:Disconnect()
                end
            end)
        end
	end;
	return input;
end;
function Sealz:CreateBlockHandler(Frame: Frame, Signal: Signal, OwnerWindow)
	local Block = {}
	local Zindex = Frame.ZIndex;
	function Block:AddParagraph(content: string)
		local paragraph = {};
		local Paragraph = Instance.new("Frame")
        if OwnerWindow then Paragraph:SetAttribute("NeverZenAnimatedRow", true) end
		local TextLabel = Instance.new("TextLabel")
		Paragraph.Name = "Paragraph"
		Paragraph.Parent = Frame
		Paragraph.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		Paragraph.BackgroundTransparency = 1.000
		Paragraph.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Paragraph.BorderSizePixel = 0
		Paragraph.Size = UDim2.new(1, 0, 0, 30)
		Paragraph.ZIndex = Zindex + 15
		TextLabel.Parent = Paragraph
		TextLabel.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		TextLabel.BackgroundTransparency = 1.000
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.BorderSizePixel = 0
		TextLabel.Position = UDim2.new(0, 10, 0, 10)
		TextLabel.Size = UDim2.new(1, -25, 1, -10)
		TextLabel.ZIndex = Zindex + 16
		TextLabel.FontFace = Sealz.BoldFont
		TextLabel.TextColor3 = Sealz.Theme.White
		TextLabel.TextSize = 14.000
		TextLabel.TextTransparency = 0.25
		TextLabel.TextXAlignment = Enum.TextXAlignment.Left
		TextLabel.TextYAlignment = Enum.TextYAlignment.Top
        TextLabel.TextWrapped = true
		if content then
			TextLabel.Text = content
		end
		paragraph.Signal = Signal:Connect(function(value)
			Sealz:Tween(TextLabel,Twnf,{
				TextTransparency = value and 0.25 or 1;
			})
		end)
		function paragraph:SetText(text: string)
			TextLabel.Text = text;
			paragraph:Update()
		end;
		function paragraph:Update()
			local size = TextService:GetTextSize(TextLabel.Text,TextLabel.TextSize,Enum.Font.Code,Vector2.new(math.max(1, Frame.AbsoluteSize.X - 25),math.huge));
			Sealz:Tween(Paragraph,Twnf,{
				Size = UDim2.new(1, 0, 0, size.Y + 15)
			})
		end
		paragraph:Update()
        local paragraphWidth = Frame.AbsoluteSize.X
        local resizeConnection
        resizeConnection = Frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            if not Paragraph.Parent then resizeConnection:Disconnect(); return end
            local width = Frame.AbsoluteSize.X
            if width ~= paragraphWidth and width > 0 then paragraphWidth = width; paragraph:Update() end
        end)
        Paragraph.Destroying:Connect(function() resizeConnection:Disconnect() end)
        if OwnerWindow then
            table.insert(OwnerWindow.SearchRows, {frame = Paragraph, label = TextLabel})
            if OwnerWindow.SearchText ~= "" then task.defer(function() OwnerWindow:SetSearch(OwnerWindow.SearchText) end) end
        end
		return paragraph
	end;
	function Block:AddLabel(name: string)
		local LabelBlock = {};
		local LabelFrame = Instance.new("Frame")
        if OwnerWindow then LabelFrame:SetAttribute("NeverZenAnimatedRow", true) end
		local TextLabel = Instance.new("TextLabel")
		local ListFrame = Instance.new("Frame")
		local UIListLayout = Instance.new("UIListLayout")
		LabelFrame.Name = "LabelFrame"
		LabelFrame.Parent = Frame
		LabelFrame.BackgroundColor3 = Sealz.Theme.AccentColor
		LabelFrame.BackgroundTransparency = 1.000
		LabelFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		LabelFrame.BorderSizePixel = 0
		LabelFrame.Size = UDim2.new(1, 0, 0, 32)
		LabelFrame.ZIndex = Zindex + 15
		TextLabel.Parent = LabelFrame
		TextLabel.BackgroundColor3 = Sealz.Theme.AccentColor
		TextLabel.BackgroundTransparency = 1.000
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.BorderSizePixel = 0
		TextLabel.Position = UDim2.new(0, 12, 0.5, 0)
		TextLabel.Size = UDim2.new(1, -28, 0, 25)
		TextLabel.ZIndex = Zindex + 16
		TextLabel.FontFace = Sealz.BoldFont
		TextLabel.AnchorPoint = Vector2.new(0,0.5)
		TextLabel.TextColor3 = Sealz.Theme.White
		TextLabel.TextSize = 14.000
		TextLabel.TextTransparency = 0.25
		TextLabel.Text = name;
		TextLabel.RichText = true;
		TextLabel.TextXAlignment = Enum.TextXAlignment.Left
		ListFrame.Name = "ListFrame"
		ListFrame.Parent = LabelFrame
		ListFrame.AnchorPoint = Vector2.new(1, 0.5)
		ListFrame.BackgroundColor3 = Sealz.Theme.AccentColor
		ListFrame.BackgroundTransparency = 1.000
		ListFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		ListFrame.BorderSizePixel = 0
		ListFrame.Position = UDim2.new(1, -12, 0.5, 0)
		ListFrame.Size = UDim2.new(0, 100, 0, 26)
		ListFrame.ZIndex = Zindex + 17
		UIListLayout.Parent = ListFrame
		UIListLayout.FillDirection = Enum.FillDirection.Horizontal
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		UIListLayout.Padding = UDim.new(0, 6)
        local layoutPending = false
        local function updateDropdownFit()
            layoutPending = false
            local scale = 1
            local root = OwnerWindow and OwnerWindow.Root
            local viewportScale = root and root:FindFirstChild("NeverZenViewportScale")
            if viewportScale and viewportScale.Scale > 0 then scale = viewportScale.Scale end
            local width = LabelFrame.AbsoluteSize.X / scale
            if width <= 0 then return end
            local controls, flexible = {}, {}
            for _, child in ipairs(ListFrame:GetChildren()) do
                if child:IsA("GuiObject") and child.Visible then
                    table.insert(controls, child)
                    if child.Name == "DropdownFrame" or child.Name == "SliderFrame" then table.insert(flexible, child) end
                end
            end
            local left = TextLabel.Position.X.Offset
            local labelWidth = Sealz:GetTextSize(TextLabel).X
            local spacing = math.max(0, #controls - 1) * 6
            local fixed = spacing
            local tooltipReserve = LabelFrame:FindFirstChild("TooltipInfo") and 19 or 0
            for _, child in ipairs(controls) do
                if child.Name ~= "DropdownFrame" and child.Name ~= "SliderFrame" then fixed += child.AbsoluteSize.X / scale end
            end
            TextLabel.TextTruncate = Enum.TextTruncate.AtEnd
            TextLabel.ClipsDescendants = true
            if #flexible == 0 then
                local available = math.max(0, width - left - 12 - 8 - fixed - tooltipReserve)
                TextLabel.Size = UDim2.fromOffset(available, 25)
                return
            end
            local labelReserve = math.min(labelWidth, math.max(40, width * 0.4))
            local remaining = math.max(0, width - left - 12 - 8 - fixed - tooltipReserve - labelReserve)
            local unresolved, allocated = {}, {}
            for _, object in ipairs(flexible) do table.insert(unresolved, object) end
            while #unresolved > 0 do
                local share = remaining / #unresolved
                local settled = false
                for index = #unresolved, 1, -1 do
                    local object = unresolved[index]
                    local desired = object:GetAttribute("DesiredWidth") or (object.Name == "SliderFrame" and 150 or 55)
                    if desired <= share then
                        allocated[object] = desired
                        remaining -= desired
                        table.remove(unresolved, index)
                        settled = true
                    end
                end
                if not settled then
                    for _, object in ipairs(unresolved) do allocated[object] = math.max(0, share) end
                    break
                end
            end
            local used = fixed
            for _, object in ipairs(flexible) do
                local cap = math.max(0, allocated[object] or 0)
                local constraint = object:FindFirstChild("AvailableWidth")
                if not constraint then
                    constraint = Instance.new("UISizeConstraint")
                    constraint.Name = "AvailableWidth"
                    constraint.MinSize = Vector2.new(0, 0)
                    constraint.Parent = object
                end
                if math.abs(constraint.MaxSize.X - cap) > 0.5 then constraint.MaxSize = Vector2.new(cap, 10000) end
                used += math.min(cap, object:GetAttribute("DesiredWidth") or (object.Name == "SliderFrame" and 150 or 55))
            end
            local textSpace = math.max(0, width - left - 12 - 8 - used - tooltipReserve)
            TextLabel.Size = UDim2.fromOffset(textSpace, 25)
        end
        local function scheduleDropdownFit()
            if layoutPending then return end
            layoutPending = true
            task.defer(updateDropdownFit)
        end
        local function observeControl(child)
            if not child:IsA("GuiObject") then return end
            child:GetPropertyChangedSignal("Size"):Connect(scheduleDropdownFit)
            child:GetPropertyChangedSignal("AbsoluteSize"):Connect(scheduleDropdownFit)
            child:GetPropertyChangedSignal("Visible"):Connect(scheduleDropdownFit)
            child:GetAttributeChangedSignal("DesiredWidth"):Connect(scheduleDropdownFit)
            scheduleDropdownFit()
        end
        ListFrame.ChildAdded:Connect(observeControl)
        ListFrame.ChildRemoved:Connect(scheduleDropdownFit)
        LabelFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(scheduleDropdownFit)
        TextLabel:GetPropertyChangedSignal("Text"):Connect(scheduleDropdownFit)
        TextLabel:GetPropertyChangedSignal("FontFace"):Connect(scheduleDropdownFit)
        TextLabel:GetPropertyChangedSignal("Position"):Connect(scheduleDropdownFit)
        for _, child in ipairs(ListFrame:GetChildren()) do observeControl(child) end
		local Handler = Sealz:CreateInputHandler(ListFrame,Signal,OwnerWindow);
        Handler.LabelName = name;
        if OwnerWindow then
            local entry = {frame = LabelFrame, label = TextLabel}
            table.insert(OwnerWindow.SearchRows, entry)
            if OwnerWindow.SearchText ~= "" then
                task.defer(function() if OwnerWindow.SearchText ~= "" then OwnerWindow:SetSearch(OwnerWindow.SearchText) end end)
            end
        end
		LabelBlock.Root = LabelFrame;
        Handler.Root = LabelFrame;
		LabelBlock.Signal = Signal:Connect(function(value)
			if value and not Handler.Visible then
				return
			end;
			Sealz:Tween(TextLabel,Twnf,{
				TextTransparency = value and 0.25 or 1;
			})
		end);
		function Handler:ToolTip(txt: string)
            txt = tostring(txt or "")
            if Handler.TooltipLabel then Handler.TooltipLabel.Text = txt; return Handler end
            local info = Instance.new("Frame")
            info.Name = "TooltipInfo"
            info.AnchorPoint = Vector2.new(1, 0.5)
            info.Size = UDim2.fromOffset(14, 14)
            info.BackgroundColor3 = Sealz.Theme.ItemBackground2
            info.BackgroundTransparency = 0.2
            info.BorderSizePixel = 0
            info.ZIndex = Zindex + 20
            info.Parent = LabelFrame
            scheduleDropdownFit()
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(1, 0)
            corner.Parent = info
            local infoStroke = Instance.new("UIStroke")
            infoStroke.Color = Sealz.Theme.Stroke
            infoStroke.Transparency = 0.8
            infoStroke.Parent = info
            local infoText = Instance.new("TextLabel")
            infoText.BackgroundTransparency = 1
            infoText.Size = UDim2.fromScale(1, 1)
            infoText.FontFace = Sealz.BoldFont
            infoText.Text = "i"
            infoText.TextSize = 10
            infoText.TextColor3 = Sealz.Theme.White
            infoText.ZIndex = Zindex + 21
            infoText.Parent = info
            local function placeInfo()
                local left = ListFrame.AbsolutePosition.X + ListFrame.AbsoluteSize.X
                for _, child in ipairs(ListFrame:GetChildren()) do
                    if child:IsA("GuiObject") and child.Visible and child.AbsoluteSize.X > 0 then
                        left = math.min(left, child.AbsolutePosition.X)
                    end
                end
                local offset = left - LabelFrame.AbsolutePosition.X - 5
                info.Position = UDim2.new(0, math.clamp(offset, 16, math.max(16, LabelFrame.AbsoluteSize.X - 5)), 0.5, 0)
            end
            local function watchControl(child)
                if child:IsA("GuiObject") then
                    child:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeInfo)
                    child:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeInfo)
                    child:GetPropertyChangedSignal("Visible"):Connect(placeInfo)
                end
                task.defer(placeInfo)
            end
            ListFrame.ChildAdded:Connect(watchControl)
            ListFrame.ChildRemoved:Connect(function() task.defer(placeInfo) end)
            for _, child in ipairs(ListFrame:GetChildren()) do watchControl(child) end
            ListFrame:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeInfo)
            ListFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeInfo)
            LabelFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeInfo)
            placeInfo()
            local tip = Instance.new("Frame")
            tip.Name = "ToolTipFrame"
            tip.BackgroundColor3 = Sealz.Theme.Background
            tip.BackgroundTransparency = 1
            tip.BorderSizePixel = 0
            tip.Size = UDim2.fromOffset(220, 0)
            tip.ClipsDescendants = true
            tip.Visible = false
            tip.ZIndex = 1900
            tip.Parent = Sealz.ScreenGui
            local tipCorner = Instance.new("UICorner")
            tipCorner.CornerRadius = UDim.new(0, 6)
            tipCorner.Parent = tip
            local tipStroke = Instance.new("UIStroke")
            tipStroke.Color = Sealz.Theme.Stroke
            tipStroke.Transparency = 1
            tipStroke.Parent = tip
            local label = Instance.new("TextLabel")
            Handler.TooltipLabel = label
            label.BackgroundTransparency = 1
            label.Position = UDim2.fromOffset(10, 8)
            label.Size = UDim2.new(1, -20, 1, -16)
            label.FontFace = Sealz.MediumFont
            label.Text = txt
            label.TextColor3 = Sealz.Theme.White
            label.TextSize = 12
            label.TextTransparency = 1
            label.TextWrapped = true
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.TextYAlignment = Enum.TextYAlignment.Top
            label.ZIndex = 1901
            label.Parent = tip
            local token = 0
            local openTween = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            local closeTween = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            local tipTarget
            local function hide()
                token += 1
                local current = token
                if tipTarget then
                    Sealz:Tween(tip, closeTween, {Position = tipTarget + UDim2.fromOffset(0, 5), BackgroundTransparency = 1})
                end
                Sealz:Tween(tipStroke, closeTween, {Transparency = 1})
                Sealz:Tween(label, closeTween, {TextTransparency = 1})
                Sealz:Tween(info, closeTween, {BackgroundColor3 = Sealz.Theme.ItemBackground2, BackgroundTransparency = 0.2})
                Sealz:Tween(infoText, closeTween, {TextColor3 = Sealz.Theme.White})
                task.delay(NeverZenAnimationTime(0.17), function() if tip.Parent and current == token then tip.Visible = false end end)
            end
            local hover = Sealz:AddInput(info)
            hover.MouseEnter:Connect(function()
                token += 1
                local current = token
                Sealz:Tween(info, closeTween, {BackgroundColor3 = Sealz.Theme.AccentColor, BackgroundTransparency = 0.1})
                Sealz:Tween(infoText, closeTween, {TextColor3 = Sealz.Theme.ItemBackground})
                task.delay(0.22, function()
                    if current ~= token or not info.Parent or not Signal:Get() or (OwnerWindow and not OwnerWindow.Signal:Get()) then return end
                    local height = TextService:GetTextSize(label.Text, 12, Enum.Font.GothamMedium, Vector2.new(200, math.huge)).Y + 16
                    local viewport = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1920, 1080)
                    local x = math.clamp(info.AbsolutePosition.X - 103, 8, math.max(8, viewport.X - 228))
                    local y = info.AbsolutePosition.Y - height - 8
                    if y < 8 then y = info.AbsolutePosition.Y + info.AbsoluteSize.Y + 8 end
                    tipTarget = UDim2.fromOffset(x, math.max(8, y))
                    tip.Size = UDim2.fromOffset(220, height)
                    if not tip.Visible then
                        tip.Position = tipTarget + UDim2.fromOffset(0, 6)
                        tip.BackgroundTransparency = 1
                        tipStroke.Transparency = 1
                        label.TextTransparency = 1
                    end
                    tip.Visible = true
                    Sealz:Tween(tip, openTween, {Position = tipTarget, BackgroundTransparency = 0.05})
                    Sealz:Tween(tipStroke, openTween, {Transparency = 0.82})
                    Sealz:Tween(label, openTween, {TextTransparency = 0})
                end)
            end)
            hover.MouseLeave:Connect(hide)
            Signal:Connect(function(visible)
                info.Visible = visible
                if not visible then hide() end
            end)
            if OwnerWindow then OwnerWindow.Signal:Connect(function(visible) if not visible then hide() end end) end
            LabelFrame.Destroying:Connect(function() token += 1; tip:Destroy() end)
            info.Visible = Signal:Get()
            return Handler
        end;
		function Handler:Center()
			TextLabel.TextXAlignment = Enum.TextXAlignment.Center
			return Handler
		end;
		function Handler:SetColor(dbd)
			TextLabel.TextColor3 = dbd;
			if Handler.GlobalIcon then
				Handler.GlobalIcon.TextColor3 = dbd;
			end
			return Handler
		end;
		function Handler:Destroy()
			LabelFrame:Destroy();
			LabelBlock.Signal:Disconnect();
			if Handler.IconSignal then
				Handler.IconSignal:Disconnect();
			end;
			table.clear(Handler);
			Handler = nil;
		end;
		function Handler:Icon(name)
			if Handler.GlobalIcon then
				Handler.GlobalIcon.Text = name;
				return
			end;
			local Icon = Instance.new("TextLabel")
			Icon.Name = "Icon"
			Icon.Parent = LabelFrame
			Icon.AnchorPoint = Vector2.new(0, 0.5)
			Icon.BackgroundColor3 = Sealz.Theme.AccentColor
			Icon.BackgroundTransparency = 1.000
			Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Icon.BorderSizePixel = 0
			Icon.Position = UDim2.new(0, 5, 0.5, 0)
			Icon.Size = UDim2.new(0, 25, 0, 25)
			Icon.ZIndex =  Zindex + 18
			Icon.FontFace = Sealz.IconFont
			Icon.Text = name or "chart-four-vertical-bars"
			Icon.TextColor3 = TextLabel.TextColor3 or Sealz.Theme.White
			Icon.TextSize = 16.000
			Icon.RichText = true;
			Icon.TextWrapped = true
			Handler.GlobalIcon = Icon;
			Handler.IconSignal = Signal:Connect(function(value)
				if value and not 	Handler.Visible then
					return
				end;
				Sealz:Tween(Icon,Twnf,{
					TextTransparency = value and 0 or 1;
				})
			end)
			TextLabel.Position = UDim2.new(0, 35, 0.5, 0)
			return Handler
		end;
		function Handler:SetText(label)
			TextLabel.Text = label;
			return Handler
		end;
		function Handler:Context(func)
			return func(Handler);
		end;
		Handler.Visible = true;
		function Handler:SetVisible(value)
			if Handler.Visible ~= value then
				Sealz:Tween(LabelFrame,Twnf,{
					Size = value and UDim2.new(1, 0, 0, 34) or UDim2.new(1, 0, 0, 0);
				});
			end;
			Handler.Visible = value;
			if value and not Signal:Get() then
				return
			end;
			Sealz:Tween(TextLabel,Twnf,{
				TextTransparency = value and 0.25 or 1;
			});
			if Handler.GlobalIcon then
				Sealz:Tween(Handler.GlobalIcon,Twnf,{
					TextTransparency = value and 0 or 1;
				})
			end;
			return Handler;
		end;
		return Handler;
	end;
	function Block:AddButton(Content: string, IconStr: string , Callback: ()-> ())
		local ButtonFrame = Instance.new("Frame")
        if OwnerWindow then ButtonFrame:SetAttribute("NeverZenAnimatedRow", true) end
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local TextLabel = Instance.new("TextLabel")
		local Icon = Instance.new("ImageLabel")
		local Height = Instance.new("Frame")
		local Height2 = Instance.new("Frame")
		Height2.BackgroundTransparency = 1;
		Height2.Size = UDim2.fromOffset(0,5);
		Height2.Parent = Frame;
		ButtonFrame.Name = "ButtonFrame"
		ButtonFrame.Parent = Frame
        NeverZenHoverMotion(ButtonFrame, ButtonFrame, "button")
		ButtonFrame.BackgroundColor3 = Sealz.Theme.Background
		ButtonFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		ButtonFrame.BorderSizePixel = 0
		ButtonFrame.Size = UDim2.new(1, -10, 0, 28)
		ButtonFrame.ZIndex = Zindex + 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = ButtonFrame
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = ButtonFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = ButtonFrame
		TextLabel.Parent = ButtonFrame
		TextLabel.AnchorPoint = Vector2.new(0, 0.5)
		TextLabel.BackgroundColor3 = Sealz.Theme.AccentColor
		TextLabel.BackgroundTransparency = 1.000
		TextLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextLabel.BorderSizePixel = 0
        local hasIcon = IconStr ~= nil and IconStr ~= false and IconStr ~= ""
        TextLabel.Position = UDim2.new(0, hasIcon and 30 or 10, 0.5, 0)
        TextLabel.Size = UDim2.new(1, hasIcon and -35 or -20, 0, 15)
        if not hasIcon then TextLabel.TextXAlignment = Enum.TextXAlignment.Center end
		TextLabel.ZIndex = Zindex + 18
		TextLabel.FontFace = Sealz.BoldFont
		TextLabel.Text = Content
		TextLabel.TextColor3 = Sealz.Theme.White
		TextLabel.TextSize = 13.000
		TextLabel.TextTransparency = 0.500
		TextLabel.TextXAlignment = hasIcon and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
		Icon.Name = "Icon"
		Icon.Parent = ButtonFrame
		Icon.AnchorPoint = Vector2.new(0, 0.5)
		Icon.BackgroundColor3 = Sealz.Theme.AccentColor
		Icon.BackgroundTransparency = 1.000
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.BorderSizePixel = 0
		Icon.Position = UDim2.new(0, 5, 0.5, 0)
		Icon.Size = UDim2.new(0, 18, 0, 18)
		Icon.ZIndex = Zindex + 18
        Icon.ImageColor3 = Sealz.Theme.White
        Icon.Visible = hasIcon and setNeverZenIcon(Icon, IconStr) or false
		Signal:Connect(function(val)
			Sealz:Tween(ButtonFrame,Twnf,{
				BackgroundTransparency = val and 0 or 1
			})
			Sealz:Tween(UIStroke,Twnf,{
				Transparency = val and (OwnerWindow and 0.62 or 0) or 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = val and (OwnerWindow and 0.88 or 0.5) or 1
			})
			Sealz:Tween(TextLabel,Twnf,{
				TextTransparency = val and 0.5 or 1
			})
            Sealz:Tween(Icon,Twnf,{
                ImageTransparency = val and 0 or 1
            })
		end);
		local bth = Sealz:AddInput(ButtonFrame,function()
			Callback();
		end)
		Height.BackgroundTransparency = 1;
		Height.Size = UDim2.fromOffset(0,5);
		Height.Parent = Frame;
        if OwnerWindow then
            table.insert(OwnerWindow.SearchRows, {frame = ButtonFrame, label = TextLabel})
            if OwnerWindow.SearchText ~= "" then task.defer(function() OwnerWindow:SetSearch(OwnerWindow.SearchText) end) end
        end
        return {SetVisible = function(_, visible)
            ButtonFrame.Visible = visible
            Height.Visible = visible
            Height2.Visible = visible
        end}
	end;
	function Block:Separator(order)
		local Line = Instance.new("Frame")
		local Height = Instance.new("Frame")
		local Height2 = Instance.new("Frame")
        if order ~= nil then
            Height2.LayoutOrder = order
            Line.LayoutOrder = order
            Height.LayoutOrder = order
        end
		Height2.BackgroundTransparency = 1;
		Height2.Size = UDim2.fromOffset(0,2);
		Height2.Parent = Frame;
		Line.Name = "Line"
		Line.Parent = Frame
		Line.BackgroundColor3 = Sealz.Theme.Stroke
		Line.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Line.BorderSizePixel = 0
		Line.Size = UDim2.new(1, -10, 0, 1)
		Line.ZIndex = Frame.ZIndex + 1;
        Line.BackgroundTransparency = Signal:Get() and 0.1 or 1
        Signal:Connect(function(visible)
            Sealz:Tween(Line, Twnf, {BackgroundTransparency = visible and 0.1 or 1})
        end)
		Height.BackgroundTransparency = 1;
		Height.Size = UDim2.fromOffset(0,2);
		Height.Parent = Frame;
	end
	return Block;
end;
local function NeverZenNotificationCenter(header, quickTheme, window)
    local history = {}
    local function make(class, parent, props)
        local obj = Instance.new(class)
        for key, value in pairs(props) do obj[key] = value end
        obj.Parent = parent
        return obj
    end
    local button = make("TextButton", header, {Name="NotificationCenterButton", AnchorPoint=Vector2.new(1,0.5), Size=UDim2.fromOffset(26,24), BackgroundColor3=Sealz.Theme.ItemBackground, BackgroundTransparency=0.2, BorderSizePixel=0, Text="", AutoButtonColor=false, ZIndex=1100})
    make("UICorner", button, {CornerRadius=UDim.new(0,6)})
    make("UIStroke", button, {Color=Sealz.Theme.Stroke})
    local icon = make("ImageLabel", button, {AnchorPoint=Vector2.new(0.5,0.5),Position=UDim2.fromScale(0.5,0.5),Size=UDim2.fromOffset(15,15),BackgroundTransparency=1,ImageColor3=Sealz.Theme.White,ZIndex=1101})
    setNeverZenIcon(icon,"bell")
    local function position() button.Position = quickTheme.Position - UDim2.fromOffset(32,0) end
    quickTheme:GetPropertyChangedSignal("Position"):Connect(position); position()
    local panel = make("Frame", header.Parent, {Name="NotificationCenter",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-9,0,42),Size=UDim2.fromOffset(310,260),BackgroundColor3=Sealz.Theme.Background,BorderSizePixel=0,ClipsDescendants=true,Visible=false,ZIndex=1300})
    make("UICorner", panel, {CornerRadius=UDim.new(0,9)})
    make("UIStroke", panel, {Color=Sealz.Theme.Stroke})
    local title = make("TextLabel", panel, {Position=UDim2.fromOffset(14,4),Size=UDim2.new(1,-58,0,36),BackgroundTransparency=1,FontFace=Sealz.BoldFont,Text="Notifications (0)",TextSize=15,TextColor3=Sealz.Theme.White,TextXAlignment=Enum.TextXAlignment.Left,ZIndex=1301})
    local close = make("TextButton", panel, {Position=UDim2.new(1,-36,0,7),Size=UDim2.fromOffset(26,26),BackgroundTransparency=1,Text="×",FontFace=Sealz.BoldFont,TextSize=21,TextColor3=Sealz.Theme.White,ZIndex=1302})
    local list = make("ScrollingFrame", panel, {Position=UDim2.fromOffset(8,42),Size=UDim2.new(1,-16,1,-50),BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ZIndex=1301})
    make("UIListLayout", list, {Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder})
    local icons = {success="circle-check",info="info",warning="triangle-alert",error="circle-x"}
    local function refresh()
        for _, child in ipairs(list:GetChildren()) do if child:IsA("GuiObject") then child:Destroy() end end
        title.Text = "Notifications (" .. #history .. ")"
        for i, item in ipairs(history) do
            local row = make("Frame",list,{Size=UDim2.new(1,-4,0,54),BackgroundColor3=Sealz.Theme.ItemBackground,BorderSizePixel=0,LayoutOrder=i,ZIndex=1302})
            make("UICorner",row,{CornerRadius=UDim.new(0,6)})
            local image=make("ImageLabel",row,{Position=UDim2.fromOffset(10,17),Size=UDim2.fromOffset(20,20),BackgroundTransparency=1,ImageColor3=Sealz.Theme.White,ZIndex=1303})
            setNeverZenIcon(image, icons[item.kind] or "info")
            make("TextLabel",row,{Position=UDim2.fromOffset(40,4),Size=UDim2.new(1,-105,0,20),BackgroundTransparency=1,FontFace=Sealz.BoldFont,Text=item.title,TextSize=13,TextColor3=Sealz.Theme.White,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=1303})
            make("TextLabel",row,{Position=UDim2.fromOffset(40,25),Size=UDim2.new(1,-48,0,24),BackgroundTransparency=1,FontFace=Sealz.MediumFont,Text=item.content,TextSize=11,TextColor3=Sealz.Theme.Highlight,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=1303})
            local seconds=math.max(0,math.floor(os.clock()-item.time))
            make("TextLabel",row,{Position=UDim2.new(1,-70,0,4),Size=UDim2.fromOffset(62,20),BackgroundTransparency=1,FontFace=Sealz.MediumFont,Text=seconds<5 and "Just now" or (seconds<60 and seconds.."s ago" or math.floor(seconds/60).."m ago"),TextSize=10,TextColor3=Sealz.Theme.Highlight,TextXAlignment=Enum.TextXAlignment.Right,ZIndex=1303})
        end
    end
    Sealz.AddNotificationHistory = function(data)
        table.insert(history,1,{title=tostring(data.Title or "Notification"),content=tostring(data.Content or ""),kind=string.lower(tostring(data.Type or data.Style or "info")),time=os.clock()})
        if #history>100 then table.remove(history) end
        if panel.Visible then refresh() else title.Text="Notifications ("..#history..")" end
    end
    local centerOpen, centerGeneration = false, 0
    local function setCenterOpen(open, instant)
        centerOpen = open
        centerGeneration += 1
        local generation = centerGeneration
        if open then
            refresh()
            panel.Visible = true
            panel.Size = UDim2.fromOffset(310, 0)
            panel.BackgroundTransparency = 0.25
        end
        local duration = instant and 0 or NeverZenAnimationTime(0.22)
        Sealz:Tween(panel, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.fromOffset(310, open and 260 or 0),
            BackgroundTransparency = open and 0 or 0.25,
        })
        if not open then
            task.delay(duration, function()
                if panel.Parent and centerGeneration == generation and not centerOpen then panel.Visible = false end
            end)
        end
    end
    button.Activated:Connect(function() if window.Signal:Get() then setCenterOpen(not centerOpen) end end)
    close.Activated:Connect(function() setCenterOpen(false) end)
    window.Signal:Connect(function(visible) button.Visible=visible; if not visible then setCenterOpen(false, true) end end)
    panel.Destroying:Connect(function() Sealz.AddNotificationHistory=nil end)
end
function Sealz.new(arg)
	arg = Sealz:Format(arg,{
		Title = "Avernus",
		Description = "Lua Scripts",
		Keybind = "Insert",
		Size = UserInputService.TouchEnabled and Sealz.Size.Small or Sealz.Size.Default
	});
	if arg.Blur == nil then
		arg.Blur = true
	end
	local Window = {
		Signal = CreateSignal(true),
		Keybind = arg.Keybind,
		Size = arg.Size,
		Blur = arg.Blur
	};
	local OutlineFrame = Instance.new("Frame")
	local MainFrame = Instance.new("Frame")
	local UICorner = Instance.new("UICorner")
	local UIShadow = Instance.new("UIShadow")
	local HeaderFrame = Instance.new("Frame")
	local UICorner_2 = Instance.new("UICorner")
	local UIShadow_2 = Instance.new("UIShadow")
	local LineFrame = Instance.new("Frame")
	local WindowLabel = Instance.new("TextLabel")
	local WindowSecondLabel = Instance.new("TextLabel")
	local TabButtonContainer = Instance.new("Frame")
	local UICorner_3 = Instance.new("UICorner")
	local UIShadow_3 = Instance.new("UIShadow")
	local UIGradient = Instance.new("UIGradient")
	local SelectionFrame = Instance.new("Frame")
	local UICorner_4 = Instance.new("UICorner")
	local TabButtonListFrame = Instance.new("ScrollingFrame")
	local UIListLayout = Instance.new("UIListLayout")
	local UIStroke = Instance.new("UIStroke")
	OutlineFrame.Active = true
	local Shadow = Sealz:AddShadow(MainFrame);
	local baseTransparency = arg.Blur and 0.075 or 0;
    local Bast = baseTransparency;
    Window.WindowTransparency = 0;
    Window.TabPanelTransparency = 0.75;
    function Window:GetEffectiveTabPanelTransparency()
        local value = self.TabPanelTransparency
        local theme = self.CurrentTheme
        local light = theme and theme.Background and theme.Background.R > 0.5
        if light and value < 1 then return math.min(value, 0.18) end
        return value
    end
    Window.TabPanelPosition = "Left";
    Window.SubTabPanelPosition = "Top";
    Window.SubTabPanels = {};
    Window.SectionFrames = {};
    Window.TabFrames = {};
    Window.KeybindEntries = {};
    Window.CodeEffectEnabled = true
    Window.CodeEffectRadius = 95
    Window.CodeEffectBrightness = 0.84
    Window.CodeEffectSpeed = 12
    Window.FontRoots = {};
    Window.SearchRows = {};
    Window.SearchText = "";
    Window.AccentColor = Sealz.Theme.AccentColor;
	Window.Signal:Connect(function(value)
		Shadow(value);
        if value and OutlineFrame.Size ~= Window.Size then
            OutlineFrame.Size = Window.Size
        end
		Sealz:Tween(MainFrame,Twnf,{
			BackgroundTransparency = value and Bast or 1;
		});
        HeaderFrame.BackgroundTransparency = 1
        UIShadow_2.Transparency = 1
        UIShadow_3.Transparency = 1
		Sealz:Tween(LineFrame,Twnf,{
			BackgroundTransparency = value and 0 or 1;
		});
		Sealz:Tween(WindowLabel,Twnf,{
			TextTransparency = value and 0 or 1;
		});
		Sealz:Tween(WindowSecondLabel,Twnf,{
			TextTransparency = value and 0.2 or 1;
		});
        Sealz:Tween(TabButtonContainer, Twnf, {BackgroundTransparency = value and Window:GetEffectiveTabPanelTransparency() or 1})
        Sealz:Tween(SelectionFrame, Twnf, {BackgroundTransparency = value and (0.45 + 0.55 * baseTransparency) or 1})
		Sealz:Tween(UIStroke,Twnf,{
			Transparency = value and math.max(Window.WindowTransparency, 0) or 1;
		});
	end)
	OutlineFrame.Name = "OutlineFrame"
	OutlineFrame.Parent = Sealz.ScreenGui
	OutlineFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	OutlineFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
	OutlineFrame.BackgroundTransparency = 1.000
	OutlineFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	OutlineFrame.BorderSizePixel = 0
	OutlineFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
	OutlineFrame.Size = Window.Size
    local visibilityGeneration = 0
    local visibilityTween, restingPosition
    local visibilityMotion = TweenInfo.new(0.42, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    Window.Signal:Connect(function(visible)
        visibilityGeneration += 1
        local generation = visibilityGeneration
        local inTransition = visibilityTween and visibilityTween.PlaybackState == Enum.PlaybackState.Playing
        if not inTransition and (not restingPosition or OutlineFrame.Visible) then restingPosition = OutlineFrame.Position end
        if visibilityTween then visibilityTween:Cancel() end
        if visible then
            OutlineFrame.Visible = true
            visibilityTween = Sealz:Tween(OutlineFrame, visibilityMotion, {Position = restingPosition or OutlineFrame.Position})
        else
            local base = restingPosition or OutlineFrame.Position
            visibilityTween = Sealz:Tween(OutlineFrame, visibilityMotion, {Position = base + UDim2.fromOffset(0, 10)})
            task.delay(NeverZenAnimationTime(Twnf.Time), function()
                if visibilityGeneration == generation and not Window.Signal:Get() and OutlineFrame.Parent then
                    OutlineFrame.Visible = false
                end
            end)
        end
    end)
    Sealz:AddDrag(HeaderFrame, OutlineFrame, 0.2, Window.Signal);
	MainFrame.Name = "MainFrame"
	MainFrame.Parent = OutlineFrame
    NeverZenRegisterDimHost(MainFrame)
	MainFrame.AnchorPoint = Vector2.new(1, 0.5)
	MainFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
	MainFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	MainFrame.BorderSizePixel = 0
	MainFrame.BackgroundTransparency = Bast
	MainFrame.ClipsDescendants = true
	MainFrame.Position = UDim2.new(1, 0, 0.5, 0)
	MainFrame.Size = UDim2.new(1, 0, 1, 0)
	MainFrame.ZIndex = 3
    local BackgroundImage = Instance.new("ImageLabel")
    BackgroundImage.Name = "CustomBackground"
    BackgroundImage.BackgroundTransparency = 1
    BackgroundImage.BorderSizePixel = 0
    BackgroundImage.Position = UDim2.fromOffset(0, 40)
    BackgroundImage.Size = UDim2.new(1, 0, 1, -40)
    BackgroundImage.ScaleType = Enum.ScaleType.Crop
    BackgroundImage.Image = ""
    BackgroundImage.ImageTransparency = 0
    BackgroundImage.ZIndex = 4
    BackgroundImage.Parent = MainFrame
    -- Subtle code is revealed only around the pointer, without intercepting input.
    do
        local codeField = Instance.new("Frame")
        codeField.Name = "CursorCodeEffect"
        codeField.BackgroundTransparency = 1
        codeField.BorderSizePixel = 0
        codeField.Position = UDim2.fromOffset(0, 40)
        codeField.Size = UDim2.new(1, 0, 1, -40)
        codeField.ClipsDescendants = true
        codeField.Active = false
        codeField.ZIndex = 30
        codeField.Parent = MainFrame
        -- Decorative, randomly assembled pseudocode; none of this is executed.
        local random = Random.new()
        local names = {"signal", "orbit", "vector", "pulse", "matrix", "delta", "sample", "buffer", "phase", "node", "stream", "radius"}
        local actions = {"blend", "trace", "shift", "filter", "sample", "resolve", "rotate", "combine", "update", "normalize"}
        local function pick(values) return values[random:NextInteger(1, #values)] end
        local function randomLine()
            local a, b, fn = pick(names), pick(names), pick(actions)
            local n = random:NextInteger(1, 99)
            local variants = {
                "local " .. a .. " = " .. fn .. "(" .. b .. ")",
                "if " .. a .. " > " .. n .. " then",
                "    " .. a .. " = " .. b .. " * 0." .. n,
                "function " .. fn .. "(" .. a .. ")",
                "    return " .. a .. " + " .. b,
                "for i = 1, " .. n .. " do",
                "    " .. fn .. "(" .. a .. ", " .. b .. ")",
                "local " .. a .. " = { x = " .. n .. " }",
                "    " .. a .. ".value = " .. b,
                "end -- " .. a,
            }
            return pick(variants)
        end
        local pieces = {}
        local lastColumns, lastRows = 0, 0
        local function rebuildCode()
            local size = codeField.AbsoluteSize
            if size.X <= 0 or size.Y <= 0 then return end
            local columns = math.clamp(math.ceil(size.X / 175), 1, 16)
            local rows = math.clamp(math.ceil(size.Y / 18) + 1, 1, 61)
            if columns == lastColumns and rows == lastRows then return end
            lastColumns, lastRows = columns, rows
            for _, piece in ipairs(pieces) do piece.label:Destroy() end
            table.clear(pieces)
            for column = 0, columns - 1 do
                for lineIndex = 1, rows do
                    -- Fill each tile evenly, including the area above the pointer.
                    local line = randomLine()
                    while #line < 28 do line = line .. " " .. randomLine() end
                    line = line:sub(1, 27)
                    local x = column * 175 + 4
                    local y = -7 + (lineIndex - 1) * 18
                    for startIndex, word in line:gmatch("()([^%s]+)") do
                        local wordX = x + (startIndex - 1) * 6
                        -- Keep words in their own tile so adjacent columns do not overlap.
                        if wordX + #word * 6 <= (column + 1) * 175 then
                            local label = Instance.new("TextLabel")
                            label.Name = "CodeWord"
                            label.BackgroundTransparency = 1
                            label.BorderSizePixel = 0
                            label.Position = UDim2.fromOffset(wordX, y)
                            label.Size = UDim2.fromOffset(#word * 6, 15)
                            label.Font = Enum.Font.Code
                            label.Text = word
                            label.TextSize = 11
                            label.TextColor3 = Color3.fromRGB(177, 192, 255)
                            label.TextTransparency = 1
                            label.TextXAlignment = Enum.TextXAlignment.Left
                            label.Active = false
                            label.ZIndex = 30
                            label.Parent = codeField
                            table.insert(pieces, {label = label, x = wordX + #word * 3, xScale = 0, y = y + 7, alpha = 1})
                        end
                    end
                end
            end
        end
        local sizeConnection = codeField:GetPropertyChangedSignal("AbsoluteSize"):Connect(rebuildCode)
        rebuildCode()
        local elapsed, scanElapsed = 0, 1
        local obstacles = {}
        local connection = RunService.Heartbeat:Connect(function(dt)
            if not codeField.Parent then return end
            local effectEnabled = Window.Signal:Get() and Window.CodeEffectEnabled
            codeField.Visible = true
            elapsed += dt
            if elapsed < 1 / 30 then return end
            local step = math.min(elapsed, 0.2)
            elapsed = 0
            -- Use the same GUI-space coordinates as the rest of NeverZen.
            -- GetMouseLocation includes the Roblox top-bar inset and shifts the effect down.
            local mouse = Vector2.new(Mouse.X, Mouse.Y)
            local origin, size = codeField.AbsolutePosition, codeField.AbsoluteSize
            local px, py = mouse.X - origin.X, mouse.Y - origin.Y
            local inside = px >= 0 and py >= 0 and px <= size.X and py <= size.Y
            local light = Sealz.Theme.Background.R > 0.5
            local color = light and Color3.fromRGB(45, 55, 100) or Color3.fromRGB(177, 192, 255)
            local smoothing = 1 - math.exp(-Window.CodeEffectSpeed * step)
            -- Code stays out of sections, tab panels, controls, text and icons.
            scanElapsed += step
            if scanElapsed >= 0.2 then
                scanElapsed = 0
                table.clear(obstacles)
                for _, object in ipairs(MainFrame:GetDescendants()) do
                    if object:IsA("GuiObject") and not object:IsDescendantOf(codeField)
                        and object.Name ~= "CustomBackground" then
                        local name = object.Name
                        local panel = name == "SectionFrame" or name == "TabButtonContainer" or name == "TabHeadFrame"
                        local control = object:IsA("GuiButton") or object:IsA("TextBox")
                        local text = object:IsA("TextLabel") and object.Text ~= ""
                        local image = object:IsA("ImageLabel") and object.Image ~= ""
                        if panel or control or text or image then table.insert(obstacles, object) end
                    end
                end
            end
            local sectionRects = {}
            local pointerOverSection = false
            for _, section in ipairs(obstacles) do
                if section.Parent then
                    local pos, extent = section.AbsolutePosition, section.AbsoluteSize
                    local left, top, right, bottom = pos.X - 3, pos.Y - 3, pos.X + extent.X + 3, pos.Y + extent.Y + 3
                    local current, visible = section, true
                    while current and current ~= MainFrame do
                        if current:IsA("GuiObject") then
                            if not current.Visible then visible = false; break end
                            if current.ClipsDescendants and current ~= section then
                                local p, sz = current.AbsolutePosition, current.AbsoluteSize
                                left, top = math.max(left, p.X), math.max(top, p.Y)
                                right, bottom = math.min(right, p.X + sz.X), math.min(bottom, p.Y + sz.Y)
                            end
                        end
                        current = current.Parent
                    end
                    if current ~= MainFrame then visible = false end
                    if visible and right > left and bottom > top then
                        table.insert(sectionRects, {left, top, right, bottom})
                        if section.Name == "SectionFrame" and mouse.X >= left and mouse.X <= right and mouse.Y >= top and mouse.Y <= bottom then
                            pointerOverSection = true
                        end
                    end
                end
            end
            for _, piece in ipairs(pieces) do
                local wordLeft = origin.X + piece.x + piece.xScale * size.X - piece.label.Size.X.Offset / 2
                local wordTop = origin.Y + piece.y - 7
                local wordRight, wordBottom = wordLeft + piece.label.Size.X.Offset, wordTop + 15
                local covered = false
                for _, rect in ipairs(sectionRects) do
                    if wordRight > rect[1] and wordLeft < rect[3] and wordBottom > rect[2] and wordTop < rect[4] then
                        covered = true
                        break
                    end
                end
                local dx, dy = px - (piece.x + piece.xScale * size.X), py - piece.y
                local strength = effectEnabled and inside and not covered and not pointerOverSection and math.clamp(1 - math.sqrt(dx * dx + dy * dy) / math.max(1, Window.CodeEffectRadius), 0, 1) or 0
                local target = 1 - Window.CodeEffectBrightness * strength * strength
                local alpha = covered and 1 or (piece.alpha + (target - piece.alpha) * smoothing)
                piece.alpha = alpha
                if math.abs(piece.label.TextTransparency - alpha) > 0.005 then
                    piece.label.TextTransparency = alpha
                end
                if piece.label.TextColor3 ~= color then piece.label.TextColor3 = color end
            end
        end)
        codeField.Destroying:Connect(function() connection:Disconnect(); sizeConnection:Disconnect() end)
    end
    Window.BackgroundImageTransparency = 0
    Window.Signal:Connect(function(visible)
        Sealz:Tween(BackgroundImage, Twnf, {
            ImageTransparency = visible and Window.BackgroundImageTransparency or 1
        })
    end)
	if arg.Blur then
		Sealz:AddBlurring(MainFrame,Window.Signal)
	end
	UICorner.Parent = MainFrame
	HeaderFrame.Name = "HeaderFrame"
	HeaderFrame.Parent = MainFrame
    HeaderFrame.Active = true
	HeaderFrame.BackgroundColor3 = Sealz.Theme.Background
    HeaderFrame.BackgroundTransparency = 1
	HeaderFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	HeaderFrame.BorderSizePixel = 0
	HeaderFrame.Size = UDim2.new(1, 0, 0, 40)
	HeaderFrame.ZIndex = 4
	UICorner_2.BottomLeftRadius = UDim.new(0, 0)
	UICorner_2.BottomRightRadius = UDim.new(0, 0)
	UICorner_2.Parent = HeaderFrame
	UIShadow_2.BlurRadius = UDim.new(0, 20)
	UIShadow_2.Transparency = 1
	UIShadow_2.Parent = HeaderFrame;
	LineFrame.Name = "LineFrame"
	LineFrame.Parent = HeaderFrame
	LineFrame.BackgroundColor3 = Sealz.Theme.Stroke
	LineFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	LineFrame.BorderSizePixel = 0
	LineFrame.Position = UDim2.new(0, 0, 1, 0)
	LineFrame.Size = UDim2.new(1, 0, 0, 1)
	LineFrame.ZIndex = 5
	WindowLabel.Name = "WindowLabel"
	WindowLabel.Parent = HeaderFrame
	WindowLabel.BackgroundColor3 = Sealz.Theme.AccentColor
	WindowLabel.BackgroundTransparency = 1.000
	WindowLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
	WindowLabel.BorderSizePixel = 0
	WindowLabel.Position = UDim2.new(0, 10, 0, 7)
	WindowLabel.Size = UDim2.new(0, 200, 0, 15)
	WindowLabel.ZIndex = 5
    local titleFontOk, titleFont = pcall(function()
        local bodoni = Font.fromEnum(Enum.Font.Bodoni)
        return Font.new(bodoni.Family, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
    end)
    WindowLabel.FontFace = titleFontOk and titleFont or Font.fromEnum(Enum.Font.Bodoni)
	WindowLabel.Text = arg.Title
	WindowLabel.RichText = true;
	WindowLabel.TextColor3 = Sealz.Theme.White
	WindowLabel.TextSize = 19.000
	WindowLabel.TextXAlignment = Enum.TextXAlignment.Left
	WindowSecondLabel.Name = "WindowSecondLabel"
	WindowSecondLabel.Parent = HeaderFrame
	WindowSecondLabel.AnchorPoint = Vector2.new(0, 1)
	WindowSecondLabel.BackgroundColor3 = Sealz.Theme.AccentColor
	WindowSecondLabel.BackgroundTransparency = 1.000
	WindowSecondLabel.BorderColor3 = Color3.fromRGB(0, 0, 0)
	WindowSecondLabel.BorderSizePixel = 0
	WindowSecondLabel.Position = UDim2.new(0, 10, 1, -7)
	WindowSecondLabel.Size = UDim2.new(0, 200, 0, 11)
	WindowSecondLabel.ZIndex = 5
	WindowSecondLabel.FontFace = Sealz.MediumFont
	WindowSecondLabel.Text = arg.Description
	WindowSecondLabel.TextColor3 = Sealz.Theme.White
	WindowSecondLabel.TextSize = 11.000
	WindowSecondLabel.RichText = true;
	WindowSecondLabel.TextTransparency = 0.200
	WindowSecondLabel.TextXAlignment = Enum.TextXAlignment.Left
    local logoId = arg.Logo
    if type(logoId) == "number" then logoId = tostring(logoId) end
    if type(logoId) == "string" and logoId:match("^%d+$") then
        logoId = "rbxassetid://" .. logoId
    end
    local hasLogo = type(logoId) == "string" and logoId ~= ""
    local titleX = hasLogo and 61 or 10
    local hasDescription = type(arg.Description) == "string" and arg.Description ~= ""
    WindowLabel.Position = UDim2.new(0, titleX, hasDescription and 0 or 0.5, hasDescription and 7 or 0)
    WindowLabel.AnchorPoint = Vector2.new(0, hasDescription and 0 or 0.5)
    WindowLabel.Size = UDim2.new(0, 180, 0, 22)
    WindowSecondLabel.Position = UDim2.new(0, titleX, 1, -7)
    WindowSecondLabel.Visible = hasDescription
    if hasLogo then
        local logo = Instance.new("ImageLabel")
        logo.Name = "WindowLogo"
        logo.BackgroundTransparency = 1
        logo.AnchorPoint = Vector2.new(0, 0.5)
        logo.Position = UDim2.new(0, 8, 0.5, 0)
        logo.Size = UDim2.fromOffset(46, 46)
        logo.ScaleType = Enum.ScaleType.Fit
        logo.Image = logoId
        logo.ImageColor3 = Color3.new(1, 1, 1)
        logo.ZIndex = 5
        logo.Parent = HeaderFrame
        Window.Signal:Connect(function(visible)
            Sealz:Tween(logo, Twnf, {ImageTransparency = visible and 0 or 1})
        end)
    end
	TabButtonContainer.Name = "TabButtonContainer"
	TabButtonContainer.Parent = OutlineFrame
    NeverZenRegisterDimHost(TabButtonContainer)
	TabButtonContainer.AnchorPoint = Vector2.new(0.5, 0.5)
	TabButtonContainer.BackgroundColor3 = Sealz.Theme.ItemBackground
    TabButtonContainer.BackgroundTransparency = 0.75
	TabButtonContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
	TabButtonContainer.BorderSizePixel = 0
	TabButtonContainer.ClipsDescendants = true
	TabButtonContainer.Position = UDim2.new(0, -52, 0.5, 0)
	TabButtonContainer.Size = UDim2.fromOffset(88, 84)
	TabButtonContainer.ZIndex = 6
	UICorner_3.TopLeftRadius = UDim.new(0, 12)
	UICorner_3.TopRightRadius = UDim.new(0, 12)
	UICorner_3.BottomLeftRadius = UDim.new(0, 12)
	UICorner_3.BottomRightRadius = UDim.new(0, 12)
	UICorner_3.Parent = TabButtonContainer
	UIShadow_3.BlurRadius = UDim.new(0, 20)
	UIShadow_3.Transparency = 1
	UIShadow_3.Parent = TabButtonContainer;
	UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 255, 255)), ColorSequenceKeypoint.new(1.00, Color3.fromRGB(165, 165, 165))}
	UIGradient.Rotation = 90
	UIGradient.Parent = TabButtonContainer
	SelectionFrame.Name = "SelectionFrame"
	SelectionFrame.Parent = TabButtonContainer
	SelectionFrame.BackgroundColor3 = Sealz.Theme.ItemBackground2
	SelectionFrame.BackgroundTransparency = Window.Signal:Get() and (0.45 + 0.55 * baseTransparency) or 1
	SelectionFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	SelectionFrame.BorderSizePixel = 0
	SelectionFrame.Size = UDim2.new(0, 100, 0, 25)
	SelectionFrame.ZIndex = 9
	SelectionFrame.AnchorPoint = Vector2.new(0.5,0.5)
	UICorner_4.TopLeftRadius = UDim.new(0, 12)
	UICorner_4.TopRightRadius = UDim.new(0, 12)
	UICorner_4.BottomLeftRadius = UDim.new(0, 12)
	UICorner_4.BottomRightRadius = UDim.new(0, 12)
	UICorner_4.Parent = SelectionFrame
    SelectionFrame.Visible = false
    local selectionGradient = Instance.new("UIGradient")
    selectionGradient.Rotation = 90
    selectionGradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(115, 115, 115))
    selectionGradient.Parent = SelectionFrame
    local selectionOutline = Instance.new("UIStroke")
    selectionOutline.Color = Color3.new(1, 1, 1)
    selectionOutline.Transparency = 0.83
    selectionOutline.Thickness = 1
    selectionOutline.Parent = SelectionFrame
    Window.Signal:Connect(function(visible)
        Sealz:Tween(selectionOutline, Twnf, {Transparency = visible and 0.83 or 1})
    end)
    local selectionMarker = Instance.new("Frame")
    selectionMarker.Name = "SelectionMarker"
    selectionMarker.AnchorPoint = Vector2.new(0.5, 1)
    selectionMarker.Position = UDim2.new(0.5, 0, 1, 0)
    selectionMarker.Size = UDim2.fromOffset(18, 2)
    selectionMarker.BackgroundColor3 = Sealz.Theme.AccentColor
    selectionMarker.BackgroundTransparency = Window.Signal:Get() and 0 or 1
    selectionMarker.BorderSizePixel = 0
    selectionMarker.ZIndex = 11
    selectionMarker.Parent = SelectionFrame
    local markerCorner = Instance.new("UICorner")
    markerCorner.CornerRadius = UDim.new(1, 0)
    markerCorner.Parent = selectionMarker
    Window.Signal:Connect(function(visible)
        Sealz:Tween(selectionMarker, Twnf, {BackgroundTransparency = visible and 0 or 1})
    end)
	TabButtonListFrame.Name = "TabButtonListFrame"
	TabButtonListFrame.Parent = TabButtonContainer
	TabButtonListFrame.BackgroundColor3 = Sealz.Theme.AccentColor
	TabButtonListFrame.BackgroundTransparency = 1.000
	TabButtonListFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
	TabButtonListFrame.BorderSizePixel = 0
	TabButtonListFrame.Size = UDim2.new(1, 0, 1, 0)
    TabButtonListFrame.Position = UDim2.fromOffset(0, 12)
    TabButtonListFrame.Size = UDim2.new(1, 0, 1, -12)
    TabButtonListFrame.ScrollingDirection = Enum.ScrollingDirection.Y
    TabButtonListFrame.ScrollBarThickness = 0
    TabButtonListFrame.CanvasSize = UDim2.fromOffset(0, 0)
    TabButtonListFrame.ScrollingEnabled = true
    TabButtonListFrame.ClipsDescendants = true
    WindowLabel.TextTruncate = Enum.TextTruncate.AtEnd
    WindowLabel.ClipsDescendants = true
    WindowSecondLabel.TextTruncate = Enum.TextTruncate.AtEnd
    WindowSecondLabel.ClipsDescendants = true
	UIListLayout.Parent = TabButtonListFrame
	UIListLayout.FillDirection = Enum.FillDirection.Vertical
	UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    UIListLayout.Padding = UDim.new(0, 0)
    local sidebarPadding = Instance.new("UIPadding")
    sidebarPadding.PaddingTop = UDim.new(0, 0)
    sidebarPadding.PaddingBottom = UDim.new(0, 0)
    sidebarPadding.Parent = TabButtonListFrame
	UIStroke.Color = Sealz.Theme.Stroke
	UIStroke.Parent = MainFrame
	Window.CurrentTab = nil;
	Window.Tabs = {};
	local TabFrameContainer = Instance.new("Frame")
	TabFrameContainer.Name = "TabFrameContainer"
	TabFrameContainer.Parent = MainFrame
	TabFrameContainer.AnchorPoint = Vector2.new(0.5, 0)
	TabFrameContainer.BackgroundColor3 = Sealz.Theme.AccentColor
	TabFrameContainer.BackgroundTransparency = 1.000
	TabFrameContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
	TabFrameContainer.BorderSizePixel = 0
	TabFrameContainer.ClipsDescendants = true
	TabFrameContainer.Position = UDim2.new(0.5, 0, 0, 47)
	TabFrameContainer.Size = UDim2.new(1, -10, 1, -53)
	TabFrameContainer.ZIndex = 6
    local dragHandle = Instance.new("Frame")
    dragHandle.Name = "TabPanelDragHandle"
    dragHandle.AnchorPoint = Vector2.new(0.5, 0)
    dragHandle.Position = UDim2.new(0.5, 0, 0, 0)
    dragHandle.Size = UDim2.new(1, 0, 0, 12)
    dragHandle.BackgroundTransparency = 1
    dragHandle.Active = true
    dragHandle.ZIndex = 20
    dragHandle.Parent = TabButtonContainer
    local handleMark = Instance.new("Frame")
    handleMark.AnchorPoint = Vector2.new(0.5, 0.5)
    handleMark.Position = UDim2.fromScale(0.5, 0.5)
    handleMark.Size = UDim2.fromOffset(26, 2)
    handleMark.BackgroundColor3 = Sealz.Theme.AccentColor
    handleMark.BackgroundTransparency = Window.Signal:Get() and 0.55 or 1
    handleMark.BorderSizePixel = 0
    handleMark.ZIndex = 21
    handleMark.Parent = dragHandle
    local handleCorner = Instance.new("UICorner")
    handleCorner.CornerRadius = UDim.new(1, 0)
    handleCorner.Parent = handleMark
    Window.Signal:Connect(function(visible)
        Sealz:Tween(handleMark, Twnf, {BackgroundTransparency = visible and 0.55 or 1})
    end)
    local dropPreview = Instance.new("Frame")
    dropPreview.Name = "TabPanelDropPreview"
    dropPreview.BackgroundColor3 = Color3.new(1, 1, 1)
    dropPreview.BackgroundTransparency = 0.92
    dropPreview.BorderSizePixel = 0
    dropPreview.Visible = false
    dropPreview.ZIndex = 1800
    dropPreview.AnchorPoint = Vector2.new(0.5, 0.5)
    dropPreview.Parent = OutlineFrame
    local previewCorner = Instance.new("UICorner")
    previewCorner.CornerRadius = UDim.new(0, 14)
    previewCorner.Parent = dropPreview
    local previewStroke = Instance.new("UIStroke")
    previewStroke.Color = Color3.new(1, 1, 1)
    previewStroke.Transparency = 0.45
    previewStroke.Thickness = 1
    previewStroke.Parent = dropPreview
    local function panelGeometry(edge)
        local horizontal = edge == "Top" or edge == "Bottom"
        local count = math.max(1, #Window.Tabs)
        local limit = horizontal and OutlineFrame.AbsoluteSize.X or (OutlineFrame.AbsoluteSize.Y - 12)
        local span = math.min(count * (horizontal and 80 or 72), math.max(72, limit))
        local size = horizontal and UDim2.fromOffset(span, 84) or UDim2.fromOffset(88, span + 12)
        local position
        if edge == "Left" then position = UDim2.new(0, -8 - size.X.Offset / 2, 0.5, 0)
        elseif edge == "Right" then position = UDim2.new(1, 8 + size.X.Offset / 2, 0.5, 0)
        elseif edge == "Top" then position = UDim2.new(0.5, 0, 0, -8 - size.Y.Offset / 2)
        else position = UDim2.new(0.5, 0, 1, 8 + size.Y.Offset / 2) end
        return size, position
    end
    local panelDragging, dragInput, candidate = false, nil, nil
    local panelMotion = TweenInfo.new(0.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local panelSelectionMotion = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local previewMotion = TweenInfo.new(0.20, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local previewEdge = nil
    function Window:SetTabPanelPosition(value)
        if value ~= "Left" and value ~= "Right" and value ~= "Top" and value ~= "Bottom" then return false end
        local previous = self.TabPanelPosition
        if self.SubTabPanelPosition == value and previous ~= value then
            self.SubTabPanelPosition = previous
        end
        self.TabPanelPosition = value
        if self.UpdateSubTabLayouts then self:UpdateSubTabLayouts() end
        if self.ESPPreviewLayoutChanged then self.ESPPreviewLayoutChanged() end
        local horizontal = value == "Top" or value == "Bottom"
        UIListLayout.FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
        TabButtonListFrame.ScrollingDirection = horizontal and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y
        TabButtonListFrame.CanvasPosition = Vector2.zero
        return true
    end
    local panelPositionControl = {}
    function panelPositionControl:GetValue() return Window.TabPanelPosition end
    function panelPositionControl:SetValue(value) Window:SetTabPanelPosition(value) end
    Sealz.Flags.TabPanelPosition = panelPositionControl
    local function nearestEdge(point)
        local p, sz = OutlineFrame.AbsolutePosition, OutlineFrame.AbsoluteSize
        local function distance(x, y)
            return (point - Vector2.new(x, y)).Magnitude
        end
        local px = math.clamp(point.X, p.X, p.X + sz.X)
        local py = math.clamp(point.Y, p.Y, p.Y + sz.Y)
        local scores = {
            Left = distance(p.X, py), Right = distance(p.X + sz.X, py),
            Top = distance(px, p.Y), Bottom = distance(px, p.Y + sz.Y),
        }
        local edge, best = "Left", math.huge
        for name, dist in pairs(scores) do if dist < best then edge, best = name, dist end end
        return edge
    end
    local function showDropPreview(edge)
        local previewSize, position = panelGeometry(edge)
        if not dropPreview.Visible then
            dropPreview.Position, dropPreview.Size = position, previewSize
            dropPreview.BackgroundTransparency = 1
            previewStroke.Transparency = 1
            dropPreview.Visible = true
            Sealz:Tween(dropPreview, previewMotion, {BackgroundTransparency = 0.92})
            Sealz:Tween(previewStroke, previewMotion, {Transparency = 0.45})
        elseif previewEdge ~= edge then
            Sealz:Tween(dropPreview, previewMotion, {Position = position, Size = previewSize})
        end
        previewEdge = edge
    end
    dragHandle.InputBegan:Connect(function(input)
        if not Window.Signal:Get() then return end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        panelDragging = true
        dragInput = input.UserInputType == Enum.UserInputType.Touch and input or nil
        candidate = nearestEdge(Vector2.new(input.Position.X, input.Position.Y))
        showDropPreview(candidate)
    end)
    local panelMoveConnection = UserInputService.InputChanged:Connect(function(input)
        if not panelDragging then return end
        if (dragInput and input ~= dragInput) or (not dragInput and input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
        candidate = nearestEdge(Vector2.new(input.Position.X, input.Position.Y))
        showDropPreview(candidate)
    end)
    local panelEndConnection = UserInputService.InputEnded:Connect(function(input)
        if not panelDragging then return end
        if (dragInput and input ~= dragInput) or (not dragInput and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
        panelDragging, dragInput = false, nil
        dropPreview.Visible = false
        previewEdge = nil
        if candidate then Window:SetTabPanelPosition(candidate) end
        candidate = nil
    end)
    Window.Signal:Connect(function(visible)
        if not visible then panelDragging, dragInput, candidate, previewEdge = false, nil, nil, nil; dropPreview.Visible = false end
    end)
    dropPreview.Destroying:Connect(function() panelMoveConnection:Disconnect(); panelEndConnection:Disconnect() end)
    Window.Loop = task.defer(function()
        local lastSelected, lastPosition, lastSize, lastOrientation
        local lastPanelEdge, lastPanelSize, panelTween
        local indicatorTween, indicatorTab, indicatorOrientation
        while MainFrame.Parent do
            task.wait(0.03)
            local horizontal = Window.TabPanelPosition == "Top" or Window.TabPanelPosition == "Bottom"
            local content = UIListLayout.AbsoluteContentSize
            local axisSize = horizontal and content.X or content.Y
            local limit = horizontal and OutlineFrame.AbsoluteSize.X or (OutlineFrame.AbsoluteSize.Y - 12)
            local span = math.min(math.max(1, axisSize), math.max(72, limit))
            local wanted, position = panelGeometry(Window.TabPanelPosition)
            span = horizontal and wanted.X.Offset or wanted.Y.Offset - 12
            if wanted ~= lastPanelSize or Window.TabPanelPosition ~= lastPanelEdge then
                local edge = Window.TabPanelPosition
                if panelTween then panelTween:Cancel() end
                if not lastPanelEdge or not Window.Signal:Get() then
                    TabButtonContainer.Size, TabButtonContainer.Position = wanted, position
                else
                    panelTween = Sealz:Tween(TabButtonContainer, panelMotion, {Size = wanted, Position = position})
                end
                lastPanelSize, lastPanelEdge = wanted, edge
            end
            local axisContent = math.max(axisSize, span)
            TabButtonListFrame.CanvasSize = horizontal and UDim2.fromOffset(axisContent, 0) or UDim2.fromOffset(0, axisContent)
            local titleWidth = math.max(0, HeaderFrame.AbsoluteSize.X - titleX - 114)
            WindowLabel.Size = UDim2.fromOffset(titleWidth, 15)
            WindowSecondLabel.Size = UDim2.fromOffset(titleWidth, 11)
            local tab = Window.CurrentTab and Window.Tabs[Window.CurrentTab]
            SelectionFrame.Visible = tab ~= nil and tab.Root ~= nil
            if tab and tab.Root then
                local rootpos, rootsize = tab.Root.AbsolutePosition, tab.Root.AbsoluteSize
                if lastSelected ~= Window.CurrentTab or lastOrientation ~= horizontal then
                    lastSelected, lastOrientation = Window.CurrentTab, horizontal
                    local top = horizontal and (rootpos.X - TabButtonListFrame.AbsolutePosition.X + TabButtonListFrame.CanvasPosition.X) or (rootpos.Y - TabButtonListFrame.AbsolutePosition.Y + TabButtonListFrame.CanvasPosition.Y)
                    local current = horizontal and TabButtonListFrame.CanvasPosition.X or TabButtonListFrame.CanvasPosition.Y
                    local view = horizontal and TabButtonListFrame.AbsoluteSize.X or TabButtonListFrame.AbsoluteSize.Y
                    local itemSize = horizontal and rootsize.X or rootsize.Y
                    local target = current
                    if top < current then target = top elseif top + itemSize > current + view then target = top + itemSize - view end
                    target = math.clamp(target, 0, math.max(0, axisContent - view))
                    TabButtonListFrame.CanvasPosition = horizontal and Vector2.new(target, 0) or Vector2.new(0, target)
                    rootpos = tab.Root.AbsolutePosition
                end
                local center = rootpos - TabButtonContainer.AbsolutePosition + rootsize / 2
                local position = Vector2.new(math.floor(center.X), math.floor(center.Y) - 5)
                local itemSize = rootsize - Vector2.new(8, 6)
                local tabChanged = indicatorTab ~= Window.CurrentTab
                local orientationChanged = indicatorOrientation ~= horizontal
                local panelMoving = panelTween and panelTween.PlaybackState == Enum.PlaybackState.Playing
                if position ~= lastPosition or itemSize ~= lastSize or tabChanged or orientationChanged then
                    lastPosition, lastSize = position, itemSize
                    local targetPosition = UDim2.fromOffset(position.X, position.Y)
                    local targetSize = UDim2.fromOffset(itemSize.X, itemSize.Y)
                    if indicatorTween then indicatorTween:Cancel(); indicatorTween = nil end
                    if tabChanged and indicatorTab ~= nil and not orientationChanged and not panelMoving then
                        indicatorTween = Sealz:Tween(SelectionFrame, panelSelectionMotion, {Position = targetPosition, Size = targetSize})
                    else
                        SelectionFrame.Position = targetPosition
                        SelectionFrame.Size = targetSize
                    end
                end
                indicatorTab, indicatorOrientation = Window.CurrentTab, horizontal
            end
        end
    end)
	function Window:AddWindow(args)
		args = Sealz:Format(args,{
			ZIndex = 600,
		});
		local window = Sealz:CreateFloatWindow(args.ZIndex,true,args.Smooth);
		Sealz:AddDrag(window.Root,window.Root,0.1,Window.Signal);
		window:SetPosition(UDim2.fromOffset(100,100 + math.random(50,150)))
		Window.Signal:Connect(function(v)
			window.Root.Active = v;
		end)
		if args.Flag or args.Id then
			Sealz.Flags[args.Flag or args.Id] = window;
		end;
		return window;
	end;
    local function keybindCorner(parent, radius)
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, radius)
        corner.Parent = parent
    end
    local function keybindImage(parent, iconName, size, zindex)
        local icon = Instance.new("ImageLabel")
        icon.Name = "KeybindListIcon"
        icon.BackgroundTransparency = 1
        icon.AnchorPoint = Vector2.new(0, 0.5)
        icon.Position = UDim2.new(0, 10, 0.5, 0)
        icon.Size = UDim2.fromOffset(size, size)
        icon.ImageColor3 = Sealz.Theme.White
        icon.ImageTransparency = 1
        icon.ZIndex = zindex
        setNeverZenIcon(icon, iconName)
        icon.Parent = parent
        return icon
    end
    local function attachKeybindRow(list, entry)
        entry.label = list:AddLabel(entry.name)
        local row = entry.label.Root
        row.Name = "KeybindListRow"
        row.Visible = entry.bind.ShowInList ~= false
        row.BackgroundColor3 = Sealz.Theme.ItemBackground2
        row.BackgroundTransparency = 1
        keybindCorner(row, 7)
        local title = row:FindFirstChildOfClass("TextLabel")
        title.Position = UDim2.new(0, 12, 0.5, 0)
        title.TextSize = 13
        title.RichText = false
        local glow = Instance.new("UIStroke")
        glow.Name = "KeybindActiveGlow"
        glow.Color = Sealz.Theme.AccentColor
        glow.Thickness = 1.5
        glow.Transparency = 1
        glow.Parent = row
        local controls = row:FindFirstChild("ListFrame")
        local badge = Instance.new("Frame")
        badge.Name = "KeybindKeyBadge"
        badge.Size = UDim2.fromOffset(65, 24)
        badge.BackgroundColor3 = Sealz.Theme.Background
        badge.BackgroundTransparency = 1
        badge.BorderSizePixel = 0
        badge.ZIndex = row.ZIndex + 17
        badge.Parent = controls
        keybindCorner(badge, 6)
        local border = Instance.new("UIStroke")
        border.Color = Sealz.Theme.Stroke
        border.Transparency = 1
        border.Parent = badge
        local keyText = Instance.new("TextLabel")
        keyText.Name = "KeybindKeyText"
        keyText.BackgroundTransparency = 1
        keyText.Size = UDim2.fromScale(1, 1)
        keyText.FontFace = Sealz.BoldFont
        keyText.Text = ""
        keyText.TextSize = 12
        keyText.TextColor3 = Sealz.Theme.White
        keyText.TextTransparency = 1
        keyText.TextTruncate = Enum.TextTruncate.AtEnd
        keyText.ZIndex = badge.ZIndex + 1
        keyText.Parent = badge
        entry.row, entry.badge, entry.badgeStroke, entry.keyText = row, badge, border, keyText
        local function updateVisibility(visible)
            local on = visible == true
            local active = on and entry.active
            Sealz:Tween(row, Twnf, {BackgroundColor3 = active and Sealz.Theme.AccentColor or Sealz.Theme.ItemBackground2, BackgroundTransparency = on and (active and 0.78 or 0.75) or 1})
            Sealz:Tween(glow, Twnf, {Color = Sealz.Theme.AccentColor, Transparency = active and 0.2 or 1})
            Sealz:Tween(badge, Twnf, {BackgroundTransparency = on and 0.12 or 1})
            Sealz:Tween(border, Twnf, {Transparency = on and 0.35 or 1})
            Sealz:Tween(keyText, Twnf, {TextTransparency = on and 0 or 1})
        end
        entry.updateVisibility = updateVisibility
        list.Signal:Connect(updateVisibility)
        updateVisibility(list.Signal:Get())
    end
    function Window:CreateKeybindList(options)
        if self.KeybindList then return self.KeybindList end
        options = options or {}
        local list = self:AddWindow({ ZIndex = options.ZIndex or 700, Id = options.Id or "KeybindListPosition" })
        list.BaseX = options.Width or 260
        list.VerticalPadding = 12
        list.DisableShadow = true
        local rootCorner = list.Root:FindFirstChildOfClass("UICorner")
        if rootCorner then rootCorner.CornerRadius = UDim.new(0, 12) end
        local layout = list.Root:FindFirstChildOfClass("UIListLayout")
        if layout then layout.Padding = UDim.new(0, 3) end
        local padding = Instance.new("UIPadding")
        padding.PaddingTop = UDim.new(0, 6)
        padding.PaddingBottom = UDim.new(0, 6)
        padding.PaddingLeft = UDim.new(0, 8)
        padding.PaddingRight = UDim.new(0, 8)
        padding.Parent = list.Root
        local header = list:AddLabel(options.Title or "Keybinds")
        local headerRow = header.Root
        headerRow.Name = "KeybindListHeader"
        local headerLabel = headerRow:FindFirstChildOfClass("TextLabel")
        headerLabel.Position = UDim2.new(0, 38, 0.5, 0)
        headerLabel.TextSize = 15
        headerLabel.RichText = false
        local headerIcon = keybindImage(headerRow, "keyboard", 18, headerRow.ZIndex + 18)
        local close = Instance.new("TextButton")
        close.Name = "KeybindListClose"
        close.Size = UDim2.fromOffset(26, 26)
        close.BackgroundColor3 = Sealz.Theme.ItemBackground2
        close.BackgroundTransparency = 1
        close.BorderSizePixel = 0
        close.Text = ""
        close.AutoButtonColor = false
        close.ZIndex = headerRow.ZIndex + 17
        close.Parent = headerRow:FindFirstChild("ListFrame")
        keybindCorner(close, 6)
        local closeIcon = keybindImage(close, "x", 14, close.ZIndex + 1)
        closeIcon.AnchorPoint = Vector2.new(0.5, 0.5)
        closeIcon.Position = UDim2.fromScale(0.5, 0.5)
        NeverZenHoverMotion(close, closeIcon, "search")
        close.Activated:Connect(function()
            if Window.KeybindListToggle and Window.KeybindListToggle.SetValue then
                Window.KeybindListToggle:SetValue(false)
            else
                list:SetWindow(false)
            end
        end)
        list.Signal:Connect(function(visible)
            Sealz:Tween(headerIcon, Twnf, {ImageTransparency = visible and 0 or 1})
            Sealz:Tween(close, Twnf, {BackgroundTransparency = visible and 0.2 or 1})
            Sealz:Tween(closeIcon, Twnf, {ImageTransparency = visible and 0.1 or 1})
            close.Active = visible
        end)
        close.Active = list.Signal:Get()
        self.KeybindList = list
        table.insert(self.FontRoots, list.Root)
        for _, entry in ipairs(self.KeybindEntries) do attachKeybindRow(list, entry) end
        local listDestroyed = false
        list.Root.Destroying:Connect(function() listDestroyed = true end)
        task.spawn(function()
            while not listDestroyed and Sealz.ScreenGui.Parent do
                for _, entry in ipairs(self.KeybindEntries) do
                    if entry.label and entry.bind.Root.Parent then
                        local rowVisible = entry.bind.ShowInList ~= false
                        if entry.row.Visible ~= rowVisible then entry.row.Visible = rowVisible end
                        local key = entry.bind:GetValue()
                        local active = entry.bind:IsActive() == true
                        if entry.active ~= active then
                            entry.active = active
                            if entry.updateVisibility then entry.updateVisibility(list.Signal:Get()) end
                        end
                        local showKey = self.KeybindShowKey ~= false
                        local showStatus = self.KeybindShowStatus == true
                        entry.badge.Visible = showKey or showStatus
                        local text = showKey and Sealz:KeyToString(key) or ""
                        if showStatus then text = text .. (showKey and " · " or "") .. (active and "ON" or "OFF") end
                        if entry.keyText.Text ~= text then entry.keyText.Text = text end
                    end
                end
                task.wait(0.15)
            end
        end)
        return list
    end
    function Window:RegisterKeybind(bind, name, icon)
        local entry = { bind = bind, name = name, icon = icon }
        table.insert(self.KeybindEntries, entry)
        if self.KeybindList then
            attachKeybindRow(self.KeybindList, entry)
        end
        bind.Root.Destroying:Connect(function()
            if entry.label then entry.label:Destroy() end
            local index = table.find(self.KeybindEntries, entry)
            if index then table.remove(self.KeybindEntries, index) end
        end)
    end
    local rowAnimationGeneration = 0
    local rowRevealOverlays = {}
    local rowRevealTween = TweenInfo.new(0.48, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local function finishReveal(overlay, record)
        rowRevealOverlays[overlay] = nil
        if record then
            if record.fade then record.fade:Cancel() end
            for _, move in ipairs(record.moves) do
                if move.tween then move.tween:Cancel() end
                if move.object.Parent then move.object.Position = move.home end
            end
        end
        if overlay.Parent then overlay:Destroy() end
    end
    function Window:CancelRowReveal()
        rowAnimationGeneration += 1
        for overlay, record in pairs(rowRevealOverlays) do finishReveal(overlay, record) end
    end
    function Window:RevealRows(page)
        if not page or not page.Parent then return end
        self:CancelRowReveal()
        if not Sealz.InterfaceAnimations then return end
        local generation = rowAnimationGeneration
        local sections, bySection = {}, {}
        for _, row in ipairs(page:GetDescendants()) do
            if row:IsA("Frame") and row:GetAttribute("NeverZenAnimatedRow") and row.Visible and row.AbsoluteSize.Y > 0 then
                local section = row:FindFirstAncestor("SectionFrame") or row.Parent
                if not bySection[section] then
                    bySection[section] = {}
                    table.insert(sections, section)
                end
                table.insert(bySection[section], row)
            end
        end
        table.sort(sections, function(a, b)
            if math.abs(a.AbsolutePosition.Y - b.AbsolutePosition.Y) > 4 then return a.AbsolutePosition.Y < b.AbsolutePosition.Y end
            return a.AbsolutePosition.X < b.AbsolutePosition.X
        end)
        for sectionIndex, section in ipairs(sections) do
            local rows = bySection[section]
            table.sort(rows, function(a, b) return a.AbsolutePosition.Y < b.AbsolutePosition.Y end)
            for rowIndex, row in ipairs(rows) do
                local highestZ = row.ZIndex
                for _, child in ipairs(row:GetDescendants()) do
                    if child:IsA("GuiObject") then highestZ = math.max(highestZ, child.ZIndex) end
                end
                local overlay = Instance.new("Frame")
                overlay.Name = "RowRevealOverlay"
                overlay.Size = UDim2.fromScale(1, 1)
                overlay.BackgroundColor3 = section.BackgroundColor3
                overlay.BackgroundTransparency = 0
                overlay.BorderSizePixel = 0
                overlay.ZIndex = highestZ + 1
                overlay.Active = false
                overlay.Parent = row
                local record = {moves = {}}
                rowRevealOverlays[overlay] = record
                -- UIListLayout owns the row position, so slide its direct visual children instead.
                for _, child in ipairs(row:GetChildren()) do
                    if child ~= overlay and child:IsA("GuiObject") and child.Visible then
                        local home = child.Position
                        table.insert(record.moves, {object = child, home = home})
                        child.Position = home + UDim2.fromOffset(18, 0)
                    end
                end
                local delayTime = math.min(0.95, (sectionIndex - 1) * 0.10 + (rowIndex - 1) * 0.07)
                task.delay(NeverZenAnimationTime(delayTime), function()
                    if generation ~= rowAnimationGeneration or not overlay.Parent or not Window.Signal:Get() then return end
                    for _, move in ipairs(record.moves) do
                        if move.object.Parent then move.tween = Sealz:Tween(move.object, rowRevealTween, {Position = move.home}) end
                    end
                    record.fade = Sealz:Tween(overlay, rowRevealTween, {BackgroundTransparency = 1})
                    record.fade.Completed:Connect(function()
                        if rowRevealOverlays[overlay] == record then finishReveal(overlay, record) end
                    end)
                end)
            end
        end
    end
    local pageTransitionGeneration = 0
    local activePageTween
    function Window:CancelPageTransition()
        pageTransitionGeneration += 1
        if activePageTween then activePageTween:Cancel(); activePageTween = nil end
    end
    function Window:PlayPageTransition(page, x, y)
        self:CancelPageTransition()
        if not page or not page.Parent or not self.Signal:Get() then return end
        local generation = pageTransitionGeneration
        page.Visible = true
        page.Position = UDim2.new(0.5, x or 0, 0.5, y or 0)
        activePageTween = Sealz:Tween(page, PageSlide, {Position = UDim2.new(0.5, 0, 0.5, 0)})
        task.defer(function()
            if generation ~= pageTransitionGeneration or not page.Parent or not page.Visible or not self.Signal:Get() then return end
            self:RevealRows(page)
        end)
    end
    local revealInputConnection = UserInputService.InputBegan:Connect(function(input)
        if next(rowRevealOverlays) and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            Window:CancelRowReveal()
        end
    end)
    Sealz.ScreenGui.Destroying:Connect(function()
        revealInputConnection:Disconnect()
        Window:CancelRowReveal()
        Window:CancelPageTransition()
    end)
    Window.Signal:Connect(function(visible)
        if not visible then Window:CancelRowReveal(); Window:CancelPageTransition() end
    end)
    local function subPanelSide(value)
        if type(value) ~= "string" then return nil, false end
        local inside = value:sub(1, 6) == "Inside"
        local edge = inside and value:sub(7) or value
        if edge ~= "Left" and edge ~= "Right" and edge ~= "Top" and edge ~= "Bottom" then return nil, inside end
        return edge, inside
    end
    local function subPanelIsHorizontal(value)
        local edge = subPanelSide(value)
        return edge == "Top" or edge == "Bottom"
    end
    function Window:UpdateSubTabLayouts()
        local horizontal = subPanelIsHorizontal(self.SubTabPanelPosition)
        for _, panel in ipairs(self.SubTabPanels) do
            if panel.applyLayout then panel.applyLayout(horizontal) end
        end
    end
    function Window:SetSubTabPanelPosition(value)
        local edge, inside = subPanelSide(value)
        if not edge or (not inside and edge == self.TabPanelPosition) then return false end
        self.SubTabPanelPosition = value
        self:UpdateSubTabLayouts()
        if self.ESPPreviewLayoutChanged then self.ESPPreviewLayoutChanged() end
        return true
    end
    local subPanelFlag = {}
    function subPanelFlag:GetValue() return Window.SubTabPanelPosition end
    function subPanelFlag:SetValue(value) Window:SetSubTabPanelPosition(value) end
    Sealz.Flags.SubTabPanelPosition = subPanelFlag
    local subPanelAnimation = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local function subPanelGeometry(value, count)
        local edge, inside = subPanelSide(value)
        local horizontal = edge == "Top" or edge == "Bottom"
        local w, fullHeight = OutlineFrame.AbsoluteSize.X, OutlineFrame.AbsoluteSize.Y
        local h = inside and math.max(0, fullHeight - 94) or fullHeight
        local span = horizontal and math.min(math.max(100, count * 100), math.max(100, w - 12))
            or math.min(math.max(72, count * 72), math.max(72, h - 12))
        local size = horizontal and UDim2.fromOffset(span, 36) or UDim2.fromOffset(72, span + 12)
        local pos
        if inside then
            if edge == "Top" then pos = UDim2.new(0.5, 0, 0, 51 + size.Y.Offset / 2)
            elseif edge == "Bottom" then pos = UDim2.new(0.5, 0, 1, -4 - size.Y.Offset / 2)
            elseif edge == "Left" then pos = UDim2.new(0, 4 + size.X.Offset / 2, 0.5, 0)
            else pos = UDim2.new(1, -4 - size.X.Offset / 2, 0.5, 0) end
        else
            if edge == "Top" then pos = UDim2.new(0.5, 0, 0, -8 - size.Y.Offset / 2)
            elseif edge == "Bottom" then pos = UDim2.new(0.5, 0, 1, 8 + size.Y.Offset / 2)
            elseif edge == "Left" then pos = UDim2.new(0, -8 - size.X.Offset / 2, 0.5, 0)
            else pos = UDim2.new(1, 8 + size.X.Offset / 2, 0.5, 0) end
        end
        return size, pos
    end
    local function nearestSubPanelEdge(point)
        local p, z = OutlineFrame.AbsolutePosition, OutlineFrame.AbsoluteSize
        local top, bottom, left, right = p.Y, p.Y + z.Y, p.X, p.X + z.X
        local x, y = math.clamp(point.X, left, right), math.clamp(point.Y, top, bottom)
        local scores = {Left = (point - Vector2.new(left, y)).Magnitude,
            Right = (point - Vector2.new(right, y)).Magnitude,
            Top = (point - Vector2.new(x, top)).Magnitude,
            Bottom = (point - Vector2.new(x, bottom)).Magnitude}
        local edge, best = "Top", math.huge
        for candidate, dist in pairs(scores) do if dist < best then edge, best = candidate, dist end end
        local inside = point.X >= left and point.X <= right and point.Y >= top and point.Y <= bottom
        return inside and ("Inside" .. edge) or edge
    end
    local subPreview = Instance.new("Frame")
    subPreview.Name = "SubTabPanelDropPreview"
    subPreview.AnchorPoint = Vector2.new(0.5, 0.5)
    subPreview.BackgroundColor3 = Color3.new(1, 1, 1)
    subPreview.BackgroundTransparency = 0.92
    subPreview.BorderSizePixel = 0
    subPreview.ZIndex = 1900
    subPreview.Visible = false
    subPreview.Parent = OutlineFrame
    local subPreviewCorner = Instance.new("UICorner")
    subPreviewCorner.CornerRadius = UDim.new(0, 12)
    subPreviewCorner.Parent = subPreview
    local subPreviewStroke = Instance.new("UIStroke")
    subPreviewStroke.Color = Color3.new(1, 1, 1)
    subPreviewStroke.Transparency = 0.45
    subPreviewStroke.Parent = subPreview
    local dragSubInput, draggingSub, subCandidate, dragSubTab = nil, false, nil, nil
    local function updateSubPreview(point)
        local edge = nearestSubPanelEdge(point)
        local side, inside = subPanelSide(edge)
        local blocked = not inside and side == Window.TabPanelPosition
        subPreview.BackgroundColor3 = blocked and Color3.fromRGB(255, 90, 90) or Color3.new(1, 1, 1)
        subPreviewStroke.Color = blocked and Color3.fromRGB(255, 90, 90) or Color3.new(1, 1, 1)
        if edge ~= subCandidate or not subPreview.Visible then
            local size, pos = subPanelGeometry(edge, #dragSubTab.InnerItems)
            if subPreview.Visible then Sealz:Tween(subPreview, subPanelAnimation, {Size = size, Position = pos})
            else subPreview.Size, subPreview.Position, subPreview.Visible = size, pos, true end
        end
        subCandidate = edge
    end
    local subMove = UserInputService.InputChanged:Connect(function(input)
        if not draggingSub then return end
        if (dragSubInput and input ~= dragSubInput) or (not dragSubInput and input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
        updateSubPreview(Vector2.new(input.Position.X, input.Position.Y))
    end)
    local subEnd = UserInputService.InputEnded:Connect(function(input)
        if not draggingSub then return end
        if (dragSubInput and input ~= dragSubInput) or (not dragSubInput and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
        draggingSub, dragSubInput = false, nil
        subPreview.Visible = false
        if subCandidate then Window:SetSubTabPanelPosition(subCandidate) end
        subCandidate, dragSubTab = nil, nil
    end)
    Window.Signal:Connect(function(visible)
        if not visible then draggingSub, dragSubInput, dragSubTab, subCandidate = false, nil, nil, nil; subPreview.Visible = false end
    end)
    subPreview.Destroying:Connect(function() subMove:Disconnect(); subEnd:Disconnect() end)
    task.defer(function()
        local oldPosition, oldSize, contentTween
        while MainFrame.Parent do
            task.wait(0.03)
            local tab = Window.CurrentTab and Window.Tabs[Window.CurrentTab]
            local hasPanel = tab and tab.InnerItems and #tab.InnerItems > 0
            local edge, inside = subPanelSide(Window.SubTabPanelPosition)
            local left = hasPanel and inside and edge == "Left" and 84 or 0
            local right = hasPanel and inside and edge == "Right" and 84 or 0
            local top = 47 + (hasPanel and inside and edge == "Top" and 48 or 0)
            local bottom = 6 + (hasPanel and inside and edge == "Bottom" and 48 or 0)
            local position = UDim2.new(0.5, (left - right) / 2, 0, top)
            local size = UDim2.new(1, -10 - left - right, 1, -top - bottom)
            if position ~= oldPosition or size ~= oldSize then
                if contentTween then contentTween:Cancel() end
                if oldPosition and Window.Signal:Get() then
                    contentTween = Sealz:Tween(TabFrameContainer, subPanelAnimation, {Position = position, Size = size})
                else TabFrameContainer.Position, TabFrameContainer.Size = position, size end
                oldPosition, oldSize = position, size
            end
        end
    end)
    function Window:MainTabTransitionOffset(distance)
        local direction = (self.TabDirection or 1) > 0 and 1 or -1
        local horizontal = self.TabPanelPosition == "Top" or self.TabPanelPosition == "Bottom"
        if horizontal then return distance * direction, 0 end
        return 0, -distance * direction
    end
    function Window:SelectTab(tabId)
        if self.CurrentTab == tabId or not self.Tabs[tabId] then return end
        self:CancelRowReveal()
        self:CancelPageTransition()
        self.PreviousTab = self.CurrentTab
        local oldTab, newTab = self.Tabs[self.PreviousTab], self.Tabs[tabId]
        local oldOrder = oldTab and oldTab.Root and oldTab.Root.LayoutOrder or 0
        local newOrder = newTab.Root and newTab.Root.LayoutOrder or 0
        self.TabDirection = oldOrder ~= newOrder and (newOrder > oldOrder and 1 or -1)
            or (tabId > (self.PreviousTab or tabId) and 1 or -1)
        self.CurrentTab = tabId
        for _, tab in ipairs(self.Tabs) do
            if tab.RefreshHover then tab.RefreshHover() end
            if tab.TabId ~= tabId then
                if tab.ContentFrame then tab.ContentFrame.Visible = false end
                if tab.HeadFrame then tab.HeadFrame.Visible = false end
                if tab.InnerItems then
                    for _, sub in ipairs(tab.InnerItems) do
                        if sub.ContentFrame then sub.ContentFrame.Visible = false end
                    end
                end
            end
            if tab.Button then
                Sealz:Tween(tab.Button, TabSlide, {
                    TextColor3 = Sealz.Theme.White
                })
            end
            local selected = tab.TabId == tabId
            if tab.Signal:Get() ~= selected then tab.Signal:Fire(selected) end
        end
        local page = newTab.ContentFrame
        if newTab.InnerItems then
            local selectedSubTab = newTab.InnerCurrectSelected and newTab.InnerItems[newTab.InnerCurrectSelected]
            page = selectedSubTab and selectedSubTab.ContentFrame or nil
        end
        if page then
            local x, y = self:MainTabTransitionOffset(36)
            self:PlayPageTransition(page, x, y)
        end
    end
	function Window:AddExtendTab(args, icon)
        args = args or "MENU";
        if not icon then
            local icons = { Legit = "crosshairs", Visuals = "eye", Movement = "person-walking", Main = "house", Exploits = "terminal", Shaders = "palette", ["UI Settings"] = "gear", Misc = "sparkles" }
            icon = icons[tostring(args)] or "layout-grid"
        end
		local Tab = {};
		local TabId = #Window.Tabs + 1;
		Tab.TabId = TabId;
		Tab.Signal = CreateSignal(not Window.CurrentTab);
		local Frame = Instance.new("Frame")
		local TextButton = Instance.new("TextButton")
		Tab.Root = Frame;
		Frame.Parent = TabButtonListFrame;
        Frame.BackgroundColor3 = Sealz.Theme.ItemBackground
        Frame.BackgroundTransparency = 1
        local tabCorner = Instance.new("UICorner")
        tabCorner.CornerRadius = UDim.new(0, 8)
        tabCorner.Parent = Frame
		Frame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Frame.BorderSizePixel = 0
		Frame.Size = UDim2.new(0, 100, 0, 25)
		Frame.ZIndex = 8
        Tab.Button = TextButton
		TextButton.Parent = Frame
        Tab.RefreshHover = NeverZenHoverMotion(TextButton, TextButton, "tab", function() return Window.CurrentTab == TabId end)
		TextButton.BackgroundColor3 = Sealz.Theme.AccentColor
		TextButton.BackgroundTransparency = 1.000
		TextButton.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextButton.BorderSizePixel = 0
		TextButton.Size = UDim2.new(1, 0, 1, 0)
		TextButton.ZIndex = 11
		TextButton.FontFace = Sealz.BoldFont;
		TextButton.Text = args
		TextButton.TextColor3 = Sealz.Theme.White
		TextButton.TextSize = 14.000
		TextButton.RichText = true;
        TextButton.TextTruncate = Enum.TextTruncate.AtEnd
        TextButton.TextXAlignment = Enum.TextXAlignment.Center
        TextButton.TextYAlignment = Enum.TextYAlignment.Bottom
        TextButton.TextSize = 12
        if icon and tostring(icon) ~= "" then
            local iconLabel = Instance.new("ImageLabel")
            iconLabel.Name = "TabIcon"
            iconLabel.BackgroundTransparency = 1
            iconLabel.AnchorPoint = Vector2.new(0.5, 0)
            iconLabel.Position = UDim2.new(0.5, 0, 0, 13)
            iconLabel.Size = UDim2.fromOffset(18, 18)
            iconLabel.ZIndex = 12
            iconLabel.ImageColor3 = TextButton.TextColor3
            iconLabel.Visible = setNeverZenIcon(iconLabel, icon)
            iconLabel.Parent = TextButton
            local refreshTabIcon = NeverZenHoverMotion(TextButton, iconLabel, NeverZenIconHoverProfile(TabId), function() return Window.CurrentTab == TabId end)
            local refreshTabHover = Tab.RefreshHover
            Tab.RefreshHover = function() refreshTabHover(); refreshTabIcon() end
            TextButton:GetPropertyChangedSignal("TextColor3"):Connect(function() iconLabel.ImageColor3 = TextButton.TextColor3 end)
            TextButton:GetPropertyChangedSignal("TextTransparency"):Connect(function() iconLabel.ImageTransparency = TextButton.TextTransparency end)
            local padding = Instance.new("UIPadding")
            padding.PaddingBottom = UDim.new(0, 13)
            padding.Parent = TextButton
        end
		local TabHeadFrame = Instance.new("Frame")
        Tab.HeadFrame = TabHeadFrame
        table.insert(Window.FontRoots, TabHeadFrame)
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local ButtonContainer = Instance.new("Frame")
		local UICorner_2 = Instance.new("UICorner")
		local UIShadow_2 = Instance.new("UIShadow")
		local UIGradient = Instance.new("UIGradient")
		local SelectionFrame = Instance.new("Frame")
		local UICorner_3 = Instance.new("UICorner")
		local TabButtonListFrame = Instance.new("ScrollingFrame")
		local UIListLayout = Instance.new("UIListLayout")
		local UIStroke = Instance.new("UIStroke")
		local head_Frame_ = 1000;
        local headVisibilityGeneration = 0
        local function updateHeadVisibility()
            headVisibilityGeneration += 1
            local generation = headVisibilityGeneration
            if Tab.Signal:Get() and Window.Signal:Get() then
                TabHeadFrame.Visible = true
            elseif not Window.Signal:Get() and TabHeadFrame.Visible then
                task.delay(NeverZenAnimationTime(Twnf.Time), function()
                    if generation == headVisibilityGeneration and not Window.Signal:Get() then TabHeadFrame.Visible = false end
                end)
            else
                TabHeadFrame.Visible = false
            end
        end
        Tab.Signal:Connect(updateHeadVisibility)
        Window.Signal:Connect(updateHeadVisibility)
		TabHeadFrame.Name = "TabHeadFrame"
		TabHeadFrame.Parent = OutlineFrame
		TabHeadFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		TabHeadFrame.BackgroundColor3 = Sealz.Theme.Background
        TabHeadFrame.BackgroundTransparency = 1
		TabHeadFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TabHeadFrame.BorderSizePixel = 0
		TabHeadFrame.Position = UDim2.new(0.5, 0, 0, 69)
		TabHeadFrame.Size = UDim2.fromOffset(100, 36)
		TabHeadFrame.ZIndex = head_Frame_ + 9
		TabHeadFrame.Visible  = Tab.Signal:Get()
		UICorner.TopLeftRadius = UDim.new(0, 6)
		UICorner.TopRightRadius = UDim.new(0, 6)
		UICorner.BottomLeftRadius = UDim.new(0, 6)
		UICorner.BottomRightRadius = UDim.new(0, 6)
		UICorner.Parent = TabHeadFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 1
		UIShadow.Parent = TabHeadFrame
		ButtonContainer.Name = "ButtonContainer"
		ButtonContainer.Parent = TabHeadFrame
    NeverZenRegisterDimHost(ButtonContainer)
		ButtonContainer.AnchorPoint = Vector2.new(0.5, 0.5)
		ButtonContainer.BackgroundColor3 = Sealz.Theme.ItemBackground
        ButtonContainer.BackgroundTransparency = Window:GetEffectiveTabPanelTransparency()
        local subPanelEntry = {frame = ButtonContainer, signal = Tab.Signal}
        table.insert(Window.SubTabPanels, subPanelEntry)
		ButtonContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
		ButtonContainer.BorderSizePixel = 0
		ButtonContainer.ClipsDescendants = true
		ButtonContainer.Position = UDim2.new(0.5, 0, 0.5, 0)
		ButtonContainer.Size = UDim2.fromScale(1, 1)
		ButtonContainer.ZIndex = head_Frame_ + 11
		UICorner_2.TopLeftRadius = UDim.new(0, 8)
		UICorner_2.TopRightRadius = UDim.new(0, 8)
		UICorner_2.BottomLeftRadius = UDim.new(0, 8)
		UICorner_2.BottomRightRadius = UDim.new(0, 8)
		UICorner_2.Parent = ButtonContainer
		UIShadow_2.BlurRadius = UDim.new(0, 20)
		UIShadow_2.Transparency = 1
		UIShadow_2.Parent = ButtonContainer
		UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 255, 255)), ColorSequenceKeypoint.new(1.00, Color3.fromRGB(165, 165, 165))}
		UIGradient.Rotation = 90
		UIGradient.Parent = ButtonContainer
		SelectionFrame.Name = "SelectionFrame"
		SelectionFrame.Visible = false
		SelectionFrame.BackgroundColor3 = Sealz.Theme.ItemBackground2
		SelectionFrame.BackgroundTransparency = Window.Signal:Get() and Tab.Signal:Get() and 0.58 or 1
		SelectionFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		SelectionFrame.BorderSizePixel = 0
		SelectionFrame.Position = UDim2.fromScale(0.5, 0.5)
		SelectionFrame.Size = UDim2.new(1, -12, 1, -2)
		SelectionFrame.ZIndex = head_Frame_ + 11
		SelectionFrame.AnchorPoint = Vector2.new(0.5,0.5);
		UICorner_3.TopLeftRadius = UDim.new(0, 7)
		UICorner_3.TopRightRadius = UDim.new(0, 7)
		UICorner_3.BottomLeftRadius = UDim.new(0, 7)
		UICorner_3.BottomRightRadius = UDim.new(0, 7)
		UICorner_3.Parent = SelectionFrame
        local selectedLine = Instance.new("Frame")
        selectedLine.Name = "SubTabSelectedLine"
        selectedLine.AnchorPoint = Vector2.new(0.5, 1)
        selectedLine.Position = UDim2.new(0.5, 0, 1, -2)
        selectedLine.Size = UDim2.fromOffset(24, 2)
        selectedLine.BackgroundColor3 = Sealz.Theme.AccentColor
        selectedLine.BackgroundTransparency = Window.Signal:Get() and Tab.Signal:Get() and 0 or 1
        selectedLine.BorderSizePixel = 0
        selectedLine.ZIndex = head_Frame_ + 16
        selectedLine.Parent = SelectionFrame
        local selectedCorner = Instance.new("UICorner")
        selectedCorner.CornerRadius = UDim.new(1, 0)
        selectedCorner.Parent = selectedLine
        local selectedGradient = Instance.new("UIGradient")
        selectedGradient.Rotation = 90
        selectedGradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
        selectedGradient.Parent = SelectionFrame
        local selectedOutline = Instance.new("UIStroke")
        selectedOutline.Color = Color3.new(1, 1, 1)
        selectedOutline.Transparency = 0.76
        selectedOutline.Thickness = 1
        selectedOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        selectedOutline.Parent = SelectionFrame
        local highlightTween
        local highlightCenter = UDim2.fromScale(0.5, 0.5)
        local function highlightSubTab(root)
            if highlightTween then
                highlightTween:Cancel()
                highlightTween = nil
            end
            local size = root.AbsoluteSize
            local start = highlightCenter
            if SelectionFrame.Parent and TabHeadFrame.Visible and Window.Signal:Get() and size.X > 0 and size.Y > 0 then
                local previousCenter = SelectionFrame.AbsolutePosition + SelectionFrame.AbsoluteSize / 2
                local delta = previousCenter - root.AbsolutePosition
                start = UDim2.fromScale(delta.X / size.X, delta.Y / size.Y)
            end
            SelectionFrame.Parent = root
            SelectionFrame.Position = start
            SelectionFrame.Visible = true
            if start ~= highlightCenter then
                highlightTween = Sealz:Tween(SelectionFrame, panelSelectionMotion, {Position = highlightCenter})
            end
        end
        local grip = Instance.new("Frame")
        grip.Name = "SubTabPanelDragHandle"
        grip.Size = UDim2.new(1, 0, 0, 4)
        grip.BackgroundTransparency = 1
        grip.Active = true
        grip.ZIndex = head_Frame_ + 30
        grip.Parent = ButtonContainer
        local gripMark = Instance.new("Frame")
        gripMark.AnchorPoint = Vector2.new(0.5, 0.5)
        gripMark.Position = UDim2.fromScale(0.5, 0.5)
        gripMark.Size = UDim2.fromOffset(26, 2)
        gripMark.BackgroundColor3 = Sealz.Theme.AccentColor
        gripMark.BackgroundTransparency = 0.55
        gripMark.BorderSizePixel = 0
        gripMark.ZIndex = head_Frame_ + 31
        gripMark.Parent = grip
        local gripCorner = Instance.new("UICorner")
        gripCorner.CornerRadius = UDim.new(1, 0)
        gripCorner.Parent = gripMark
        grip.InputBegan:Connect(function(input)
            if not Window.Signal:Get() or not Tab.Signal:Get() then return end
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
            draggingSub, dragSubTab = true, Tab
            dragSubInput = input.UserInputType == Enum.UserInputType.Touch and input or nil
            updateSubPreview(Vector2.new(input.Position.X, input.Position.Y))
        end)
		TabButtonListFrame.Name = "TabButtonListFrame"
		TabButtonListFrame.Parent = ButtonContainer
		TabButtonListFrame.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		TabButtonListFrame.BackgroundTransparency = 1.000
		TabButtonListFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TabButtonListFrame.BorderSizePixel = 0
		TabButtonListFrame.Position = UDim2.fromOffset(0, 4)
		TabButtonListFrame.Size = UDim2.new(1, 0, 1, -8)
		TabButtonListFrame.ZIndex = head_Frame_ + 11
        TabButtonListFrame.ScrollingDirection = Enum.ScrollingDirection.X
        TabButtonListFrame.ScrollBarThickness = 0
        TabButtonListFrame.CanvasSize = UDim2.fromOffset(0, 0)
        TabButtonListFrame.ClipsDescendants = true
        TabButtonListFrame.InputChanged:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseWheel then
                local maxX = math.max(0, TabButtonListFrame.AbsoluteCanvasSize.X - TabButtonListFrame.AbsoluteSize.X)
                if maxX > 0 then
                    local x = TabButtonListFrame.CanvasPosition.X - input.Position.Z * 60
                    TabButtonListFrame.CanvasPosition = Vector2.new(math.clamp(x, 0, maxX), 0)
                end
            end
        end)
		UIListLayout.Parent = TabButtonListFrame
		UIListLayout.FillDirection = Enum.FillDirection.Horizontal
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        function subPanelEntry.applyLayout(horizontal)
            if highlightTween then highlightTween:Cancel(); highlightTween = nil end
            SelectionFrame.Position = highlightCenter
            UIListLayout.FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
            UIListLayout.HorizontalAlignment = horizontal and Enum.HorizontalAlignment.Left or Enum.HorizontalAlignment.Center
            UIListLayout.VerticalAlignment = horizontal and Enum.VerticalAlignment.Center or Enum.VerticalAlignment.Top
            TabButtonListFrame.ScrollingDirection = horizontal and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y
            local inset = horizontal and 4 or 6
            grip.Size = UDim2.new(1, 0, 0, inset)
            TabButtonListFrame.Position = UDim2.fromOffset(0, inset)
            TabButtonListFrame.Size = UDim2.new(1, 0, 1, -2 * inset)
            for _, item in ipairs(Tab.InnerItems or {}) do
                if item.ApplyLayout then item.ApplyLayout(horizontal) end
            end
        end
        subPanelEntry.applyLayout(subPanelIsHorizontal(Window.SubTabPanelPosition))
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Transparency = 1
		UIStroke.Parent = TabHeadFrame
		local size = Sealz:GetTextSize(TextButton);
		Frame.Size = UDim2.fromOffset(80, 72);
		local OnVisible = function(value)
			Sealz:Tween(TextButton,Twnf,{
				TextTransparency = value and 0 or 1
			});
			TabHeadFrame.BackgroundTransparency = 1
			UIShadow.Transparency = 1
			Sealz:Tween(ButtonContainer,Twnf,{
                BackgroundTransparency = value and Window:GetEffectiveTabPanelTransparency() or 1
            });
			UIShadow_2.Transparency = 1
			Sealz:Tween(SelectionFrame, Twnf, {BackgroundTransparency = value and 0.58 or 1})
            Sealz:Tween(selectedOutline, Twnf, {Transparency = value and 0.76 or 1})
            Sealz:Tween(gripMark, Twnf, {BackgroundTransparency = value and 0.55 or 1})
            Sealz:Tween(selectedLine, Twnf, {BackgroundTransparency = value and 0 or 1})
			UIStroke.Transparency = 1
		end
		Window.Signal:Connect(function(value)
            if value ~= Window.Signal:Get() then return end
            local selected = value and Window.CurrentTab == TabId
            if Tab.Signal:Get() ~= selected then Tab.Signal:Fire(selected) end
			OnVisible(value)
		end);
        local headTransitionStarted = false
		local OnReload = function(value)
            if value ~= Tab.Signal:Get() then return end
			Sealz:Tween(TextButton,Twnf,{
				TextColor3 = Sealz.Theme.White
			})
			TabHeadFrame.BackgroundTransparency = 1
			UIShadow.Transparency = 1
			Sealz:Tween(ButtonContainer,Twnf,{
                BackgroundTransparency = value and Window:GetEffectiveTabPanelTransparency() or 1
            });
			UIShadow_2.Transparency = 1
			Sealz:Tween(SelectionFrame, Twnf, {BackgroundTransparency = value and 0.58 or 1})
            Sealz:Tween(selectedOutline, Twnf, {Transparency = value and 0.76 or 1})
            Sealz:Tween(gripMark, Twnf, {BackgroundTransparency = value and 0.55 or 1})
            Sealz:Tween(selectedLine, Twnf, {BackgroundTransparency = value and 0 or 1})
			UIStroke.Transparency = 1
		end;
        Tab.Loop = task.defer(function()
            local lastEdge, lastPanelSize, lastPanelPosition, panelTween
            local lastSelected
            while Frame.Parent do
                task.wait(0.03)
                local edge = Window.SubTabPanelPosition
                local horizontal = subPanelIsHorizontal(edge)
                local count = #Tab.InnerItems
                local wanted, pos = subPanelGeometry(edge, count)
                local orientationChanged = subPanelIsHorizontal(lastEdge) ~= horizontal
                if edge ~= lastEdge or wanted ~= lastPanelSize or pos ~= lastPanelPosition then
                    subPanelEntry.applyLayout(horizontal)
                    if orientationChanged then TabButtonListFrame.CanvasPosition = Vector2.zero end
                    if panelTween then panelTween:Cancel() end
                    if lastEdge and Tab.Signal:Get() and Window.Signal:Get() then
                        panelTween = Sealz:Tween(TabHeadFrame, subPanelAnimation, {Position = pos, Size = wanted})
                    else TabHeadFrame.Position, TabHeadFrame.Size = pos, wanted end
                    lastEdge, lastPanelSize, lastPanelPosition = edge, wanted, pos
                end
                local total = count * (horizontal and 100 or 72)
                TabButtonListFrame.CanvasSize = horizontal and UDim2.fromOffset(total, 0) or UDim2.fromOffset(0, total)
                local selected = Tab.InnerCurrectSelected and Tab.InnerItems[Tab.InnerCurrectSelected]
                if selected and selected.Root then
                    local rootpos, rootsize = selected.Root.AbsolutePosition, selected.Root.AbsoluteSize
                    local changed = lastSelected ~= Tab.InnerCurrectSelected
                    if changed or orientationChanged then
                        local start = horizontal and (rootpos.X - TabButtonListFrame.AbsolutePosition.X + TabButtonListFrame.CanvasPosition.X) or (rootpos.Y - TabButtonListFrame.AbsolutePosition.Y + TabButtonListFrame.CanvasPosition.Y)
                        local current = horizontal and TabButtonListFrame.CanvasPosition.X or TabButtonListFrame.CanvasPosition.Y
                        local view = horizontal and TabButtonListFrame.AbsoluteSize.X or TabButtonListFrame.AbsoluteSize.Y
                        local item = horizontal and rootsize.X or rootsize.Y
                        local target = current
                        if start < current then target = start elseif start + item > current + view then target = start + item - view end
                        target = math.clamp(target, 0, math.max(0, total - view))
                        TabButtonListFrame.CanvasPosition = horizontal and Vector2.new(target, 0) or Vector2.new(0, target)
                    end
                    lastSelected = Tab.InnerCurrectSelected
                end
            end
        end)
		Tab.InnerCurrectSelected = nil;
		Tab.InnerItems = {};
		function Tab:Add(name: string, icon)
			local TabMain = {};
			local TabId2 = #Tab.InnerItems + 1;
			TabMain.TabId = TabId2;
			TabMain.Signal = CreateSignal(not Tab.InnerCurrectSelected);
			local Frame = Instance.new("Frame")
			local TextButton = Instance.new("TextButton")
			TabMain.Root = Frame;
            Frame.LayoutOrder = TabId2
			Frame.Parent = TabButtonListFrame;
			Frame.BackgroundColor3 = Sealz.Theme.AccentColor
			Frame.BackgroundTransparency = 1.000
			Frame.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Frame.BorderSizePixel = 0
			Frame.Size = UDim2.new(0, 100, 0, 25)
			Frame.ZIndex = head_Frame_ + 18
            TabMain.Button = TextButton
			TextButton.Parent = Frame
            TabMain.RefreshHover = NeverZenHoverMotion(TextButton, TextButton, "subtab", function() return Tab.InnerCurrectSelected == TabId2 end)
			TextButton.BackgroundColor3 = Sealz.Theme.AccentColor
			TextButton.BackgroundTransparency = 1.000
			TextButton.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TextButton.BorderSizePixel = 0
			TextButton.Size = UDim2.new(1, 0, 1, 0)
			TextButton.ZIndex = head_Frame_ + 19
			TextButton.FontFace = Sealz.BoldFont;
			TextButton.Text = tostring(name)
			TextButton.TextColor3 = Sealz.Theme.White;
			TextButton.TextSize = 12
            TextButton.TextXAlignment = Enum.TextXAlignment.Center
            TextButton.TextYAlignment = Enum.TextYAlignment.Center
            TextButton.TextTruncate = Enum.TextTruncate.AtEnd
			TextButton.RichText = true;
            icon = icon and tostring(icon) ~= "" and icon or "layout-grid"
            local subIcon
            local subPad = Instance.new("UIPadding")
            subPad.Parent = TextButton
            if icon then
                local img = Instance.new("ImageLabel")
                img.Name = "SubTabIcon"
                img.BackgroundTransparency = 1
                img.AnchorPoint = Vector2.new(0, 0.5)
                img.Position = UDim2.new(0, 0, 0.5, 0)
                img.Size = UDim2.fromOffset(14, 14)
                img.ZIndex = head_Frame_ + 20
                img.ImageColor3 = TextButton.TextColor3
                img.Visible = setNeverZenIcon(img, icon)
                img.Parent = TextButton
                subIcon = img
                local refreshSubIcon = NeverZenHoverMotion(TextButton, img, NeverZenIconHoverProfile(TabId2, TabId), function() return Tab.InnerCurrectSelected == TabId2 end)
                local refreshSubHover = TabMain.RefreshHover
                TabMain.RefreshHover = function() refreshSubHover(); refreshSubIcon() end
                TextButton:GetPropertyChangedSignal("TextColor3"):Connect(function() img.ImageColor3 = TextButton.TextColor3 end)
                TextButton:GetPropertyChangedSignal("TextTransparency"):Connect(function() img.ImageTransparency = TextButton.TextTransparency end)
            end
            -- Иконка и подпись центрируются как единая группа.
            -- Текст центрируется в области, сдвинутой на ширину иконки+зазора, а иконка
            -- ставится вплотную слева от реальной ширины текста (TextBounds).
            TabMain.ApplyLayout = function(horizontal)
                local hasIcon = subIcon ~= nil and subIcon.Visible
                if horizontal then
                    local iconSize, gap, side, width = 14, 7, 8, 100
                    local lead = hasIcon and (iconSize + gap) or 0
                    local areaWidth = width - side * 2 - lead
                    Frame.Size = UDim2.fromOffset(width, 28)
                    TextButton.TextSize = 12
                    TextButton.TextYAlignment = Enum.TextYAlignment.Center
                    subPad.PaddingLeft = UDim.new(0, side + lead)
                    subPad.PaddingRight = UDim.new(0, side)
                    subPad.PaddingTop = UDim.new(0, 0)
                    subPad.PaddingBottom = UDim.new(0, 2) -- поднимает группу над полоской выбора
                    if hasIcon then
                        local measured = TextButton.TextBounds.X
                        if measured <= 0 then measured = Sealz:GetTextSize(TextButton).X end
                        local textWidth = math.min(measured, areaWidth)
                        subIcon.AnchorPoint = Vector2.new(0, 0.5)
                        subIcon.Size = UDim2.fromOffset(iconSize, iconSize)
                        subIcon.Position = UDim2.new(0, math.floor(areaWidth / 2 - textWidth / 2 - gap - iconSize + 0.5), 0.5, 0)
                    end
                else
                    local iconSize, gap, height = 20, 6, 72
                    Frame.Size = UDim2.fromOffset(64, height)
                    TextButton.TextSize = 11
                    TextButton.TextYAlignment = Enum.TextYAlignment.Bottom
                    local textHeight = TextButton.TextBounds.Y
                    if textHeight < 8 then textHeight = 13 end
                    local group = (hasIcon and (iconSize + gap) or 0) + textHeight
                    local top = math.max(6, math.floor((height - group) / 2 - 1))
                    subPad.PaddingLeft = UDim.new(0, 4)
                    subPad.PaddingRight = UDim.new(0, 4)
                    subPad.PaddingTop = UDim.new(0, 0)
                    subPad.PaddingBottom = UDim.new(0, math.max(4, math.floor(height - top - group + 0.5)))
                    if hasIcon then
                        subIcon.AnchorPoint = Vector2.new(0.5, 0)
                        subIcon.Size = UDim2.fromOffset(iconSize, iconSize)
                        subIcon.Position = UDim2.new(0.5, 0, 0, top)
                    end
                end
            end
            local layoutQueued = false
            local function queueLayout()
                if layoutQueued then return end
                layoutQueued = true
                task.defer(function()
                    layoutQueued = false
                    if TextButton.Parent then
                        TabMain.ApplyLayout(subPanelIsHorizontal(Window.SubTabPanelPosition))
                    end
                end)
            end
            TextButton:GetPropertyChangedSignal("TextBounds"):Connect(queueLayout)
            TextButton:GetPropertyChangedSignal("Text"):Connect(queueLayout)
            TextButton:GetPropertyChangedSignal("FontFace"):Connect(queueLayout)
            Tab.Signal:Connect(queueLayout)
            Window.Signal:Connect(queueLayout)
			local TabContainer = Instance.new("Frame")
            TabMain.ContentFrame = TabContainer
        table.insert(Window.FontRoots, TabContainer)
			local UIListLayout = Instance.new("UIListLayout")
            local subVisibilityGeneration = 0
            local function UpdateParent()
                subVisibilityGeneration += 1
                local generation = subVisibilityGeneration
                if TabMain.Signal:Get() and Tab.Signal:Get() and Window.Signal:Get() then
                    TabContainer.Visible = true
                elseif not Window.Signal:Get() and TabContainer.Visible then
                    task.delay(NeverZenAnimationTime(Twnf.Time), function()
                        if generation == subVisibilityGeneration and not Window.Signal:Get() then TabContainer.Visible = false end
                    end)
                else
                    TabContainer.Visible = false
                end
            end
			TabContainer.Name = "TabContainer"
			TabContainer.Parent = TabFrameContainer
			TabContainer.AnchorPoint = Vector2.new(0.5, 0.5)
			TabContainer.BackgroundColor3 = Sealz.Theme.Background
			TabContainer.BackgroundTransparency = 1.000
			TabContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TabContainer.BorderSizePixel = 0
			TabContainer.Position = UDim2.new(0.5, 0, 0.5, 0)
			TabContainer.Size = UDim2.new(1, -5, 1, -5)
			TabContainer.ZIndex = 19
			TabContainer.Visible = TabMain.Signal:Get() and Tab.Signal:Get()
            TabMain.Signal:Connect(UpdateParent)
            Tab.Signal:Connect(UpdateParent)
            Window.Signal:Connect(UpdateParent)
            task.defer(UpdateParent)
			UIListLayout.Parent = TabContainer
			UIListLayout.FillDirection = Enum.FillDirection.Horizontal
			UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout.Padding = UDim.new(0, 10)
			UIListLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill;
            Frame.Size = UDim2.fromOffset(100, 28)
			local OnVisible = function(value)
				local alpha = 1
				if Tab.Signal:Get() then alpha = TabMain.Signal:Get() and 0 or 0.45 end
				Sealz:Tween(TextButton, Twnf, {TextTransparency = alpha})
			end;
			Tab.Signal:Connect(function(value)
                if value ~= Tab.Signal:Get() then return end
				if not value then
                    if TabMain.Signal:Get() then TabMain.Signal:Fire(false) end
				elseif Tab.InnerCurrectSelected == TabId2 and Window.CurrentTab == TabId then
                    if not TabMain.Signal:Get() then TabMain.Signal:Fire(true) end
					do end
					UpdateParent(true)
				end;
				OnVisible(value)
			end);
			OnVisible(Tab.Signal:Get());
			TabMain.Signal:Connect(function() OnVisible(Tab.Signal:Get()) end)
            local OnReload = function(value)
                if value ~= TabMain.Signal:Get() then return end
                Sealz:Tween(TextButton, TabSlide, {TextColor3 = Sealz.Theme.White})
            end
            function TabMain:Select()
                if Tab.InnerCurrectSelected == TabId2 then return end
                Window:CancelRowReveal()
                Window:CancelPageTransition()
                Tab.PreviousSubTab = Tab.InnerCurrectSelected
                Window.PreviousTab = TabId
                Tab.InnerCurrectSelected = TabId2
                highlightSubTab(Frame)
                for _, item in ipairs(Tab.InnerItems) do
                    if item.RefreshHover then item.RefreshHover() end
                    local selected = item.TabId == TabId2
                    if not selected and item.ContentFrame then item.ContentFrame.Visible = false end
                    if item.Signal:Get() ~= selected then item.Signal:Fire(selected) end
                end
                if Window.CurrentTab == TabId and Window.Signal:Get() then
                    local direction = (Tab.PreviousSubTab or TabId2) < TabId2 and 1 or -1
                    local horizontal = subPanelIsHorizontal(Window.SubTabPanelPosition)
                    local x, y = horizontal and 38 * direction or 0, horizontal and 0 or -38 * direction
                    Window:PlayPageTransition(TabContainer, x, y)
                end
            end
            TextButton.Activated:Connect(function() TabMain:Select() end)
			OnReload(TabMain.Signal:Get());
			TabMain.Signal:Connect(OnReload);
			function TabMain:AddMenu(Increase)
				local Menu = {}
				local ScrollingFrame = Instance.new("ScrollingFrame")
				local UIListLayout = Instance.new("UIListLayout")
				ScrollingFrame.Parent = TabContainer
				ScrollingFrame.Active = true
				ScrollingFrame.BackgroundColor3 = Sealz.Theme.AccentColor
				ScrollingFrame.BackgroundTransparency = 1.000
				ScrollingFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
				ScrollingFrame.BorderSizePixel = 0
				ScrollingFrame.ClipsDescendants = false
				if Increase == nil or typeof(Increase) == "number" then
					ScrollingFrame.Size = UDim2.new(0, 0 + (Increase or 0), 1, 0)
				elseif Increase == true then
					UIListLayout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
						ScrollingFrame.Size = UDim2.new(0, UIListLayout.AbsoluteContentSize.X, 1, 0)
					end)
				end
				ScrollingFrame.ZIndex = 10
				ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
				ScrollingFrame.ScrollBarThickness = 0
				ScrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y;
				UIListLayout.Parent = ScrollingFrame
				UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
				UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
				UIListLayout.Padding = UDim.new(0, 10)
				Window.Signal:Connect(function(value)
                    if value ~= Window.Signal:Get() then return end
                    local selected = value and Window.CurrentTab == TabId
                    if Tab.Signal:Get() ~= selected then Tab.Signal:Fire(selected) end
				end);
				local Menu2 = Sealz:CreateSectionHandler(ScrollingFrame,TabMain.Signal,Window);
                Menu2.Root = ScrollingFrame
				Menu2.Tbl = Menu;
				function Menu2:SetSize(Size)
					Sealz:Tween(ScrollingFrame,Twnf,{
						Size = UDim2.new(0, 0 + (Size or 0), 1, 0)
					})
				end;
				function Menu2:Context(f)
					return f(Menu2)
				end;
				return Menu2;
			end;
			if TabMain.Signal:Get() then
				Tab.InnerCurrectSelected = TabId2;
                highlightSubTab(Frame)
			else
				TabContainer.Visible = false;
			end;
			table.insert(Tab.InnerItems,TabMain);
            subPanelEntry.applyLayout(subPanelIsHorizontal(Window.SubTabPanelPosition))
			return TabMain
		end;
		TextButton.Activated:Connect(function()
            Window:SelectTab(TabId)
        end);
		if Tab.Signal:Get() then
			Window.CurrentTab = TabId;
		else
			TabHeadFrame.Visible = false;
		end;
		OnReload(Tab.Signal:Get());
		Tab.Signal:Connect(OnReload);
		table.insert(Window.Tabs,Tab);
		return Tab;
	end;
	function Window:AddTab(args, icon)
        args = args or "MENU";
        if not icon then
            local icons = { Legit = "crosshairs", Visuals = "eye", Movement = "person-walking", Main = "house", Exploits = "terminal", Shaders = "palette", ["UI Settings"] = "gear", Misc = "sparkles" }
            icon = icons[tostring(args)] or "layout-grid"
        end
		local Tab = {};
		local TabId = #Window.Tabs + 1;
		Tab.TabId = TabId;
		Tab.Signal = CreateSignal(not Window.CurrentTab);
		local Frame = Instance.new("Frame")
		local TextButton = Instance.new("TextButton")
		Tab.Root = Frame;
		Frame.Parent = TabButtonListFrame;
        Frame.BackgroundColor3 = Sealz.Theme.ItemBackground
        Frame.BackgroundTransparency = 1
        local tabCorner = Instance.new("UICorner")
        tabCorner.CornerRadius = UDim.new(0, 8)
        tabCorner.Parent = Frame
		Frame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Frame.BorderSizePixel = 0
		Frame.Size = UDim2.new(0, 100, 0, 25)
		Frame.ZIndex = 8
        Tab.Button = TextButton
		TextButton.Parent = Frame
        Tab.RefreshHover = NeverZenHoverMotion(TextButton, TextButton, "tab", function() return Window.CurrentTab == TabId end)
		TextButton.BackgroundColor3 = Sealz.Theme.AccentColor
		TextButton.BackgroundTransparency = 1.000
		TextButton.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TextButton.BorderSizePixel = 0
		TextButton.Size = UDim2.new(1, 0, 1, 0)
		TextButton.ZIndex = 11
		TextButton.FontFace = Sealz.BoldFont;
		TextButton.Text = args
		TextButton.TextColor3 = Sealz.Theme.White
		TextButton.TextSize = 14.000
		TextButton.RichText = true;
        TextButton.TextTruncate = Enum.TextTruncate.AtEnd
        TextButton.TextXAlignment = Enum.TextXAlignment.Center
        TextButton.TextYAlignment = Enum.TextYAlignment.Bottom
        TextButton.TextSize = 12
        if icon and tostring(icon) ~= "" then
            local iconLabel = Instance.new("ImageLabel")
            iconLabel.Name = "TabIcon"
            iconLabel.BackgroundTransparency = 1
            iconLabel.AnchorPoint = Vector2.new(0.5, 0)
            iconLabel.Position = UDim2.new(0.5, 0, 0, 13)
            iconLabel.Size = UDim2.fromOffset(18, 18)
            iconLabel.ZIndex = 12
            iconLabel.ImageColor3 = TextButton.TextColor3
            iconLabel.Visible = setNeverZenIcon(iconLabel, icon)
            iconLabel.Parent = TextButton
            local refreshTabIcon = NeverZenHoverMotion(TextButton, iconLabel, NeverZenIconHoverProfile(TabId), function() return Window.CurrentTab == TabId end)
            local refreshTabHover = Tab.RefreshHover
            Tab.RefreshHover = function() refreshTabHover(); refreshTabIcon() end
            TextButton:GetPropertyChangedSignal("TextColor3"):Connect(function() iconLabel.ImageColor3 = TextButton.TextColor3 end)
            TextButton:GetPropertyChangedSignal("TextTransparency"):Connect(function() iconLabel.ImageTransparency = TextButton.TextTransparency end)
            local padding = Instance.new("UIPadding")
            padding.PaddingBottom = UDim.new(0, 13)
            padding.Parent = TextButton
        end
		local TabContainer = Instance.new("Frame")
        Tab.ContentFrame = TabContainer
        table.insert(Window.FontRoots, TabContainer)
		local UIListLayout = Instance.new("UIListLayout")
        local tabVisibilityGeneration = 0
        local function updateTabVisibility()
            tabVisibilityGeneration += 1
            local generation = tabVisibilityGeneration
            if Tab.Signal:Get() and Window.Signal:Get() then
                TabContainer.Visible = true
            elseif not Window.Signal:Get() and TabContainer.Visible then
                task.delay(NeverZenAnimationTime(Twnf.Time), function()
                    if generation == tabVisibilityGeneration and not Window.Signal:Get() then TabContainer.Visible = false end
                end)
            else
                TabContainer.Visible = false
            end
        end
        Tab.Signal:Connect(updateTabVisibility)
        Window.Signal:Connect(updateTabVisibility)
		TabContainer.Name = "TabContainer"
		TabContainer.Parent = TabFrameContainer
		TabContainer.AnchorPoint = Vector2.new(0.5, 0.5)
		TabContainer.BackgroundColor3 = Sealz.Theme.Background
		TabContainer.BackgroundTransparency = 1.000
		TabContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
		TabContainer.BorderSizePixel = 0
		TabContainer.Position = UDim2.new(0.5, 0, 0.5, 0)
		TabContainer.Size = UDim2.new(1, -5, 1, -5)
		TabContainer.ZIndex = 9
		UIListLayout.Parent = TabContainer
		UIListLayout.FillDirection = Enum.FillDirection.Horizontal
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
		UIListLayout.Padding = UDim.new(0, 10)
		UIListLayout.HorizontalFlex = Enum.UIFlexAlignment.Fill;
		local size = Sealz:GetTextSize(TextButton);
		Frame.Size = UDim2.fromOffset(80, 72);
		Window.Signal:Connect(function(value)
			Sealz:Tween(TextButton,Twnf,{
				TextTransparency = value and 0 or 1
			});
		end);
        local OnReload = function(value)
            if value ~= Tab.Signal:Get() then return end
            Sealz:Tween(TextButton, TabSlide, {TextColor3 = Sealz.Theme.White})
        end
		TextButton.Activated:Connect(function()
            Window:SelectTab(TabId)
        end);
		if Tab.Signal:Get() then
			Window.CurrentTab = TabId;
		else
			TabContainer.Visible = false;
		end;
		function Tab:AddMenu(Increase)
			local Menu = {}
			local ScrollingFrame = Instance.new("ScrollingFrame")
			local UIListLayout = Instance.new("UIListLayout")
			ScrollingFrame.Parent = TabContainer
			ScrollingFrame.Active = true
			ScrollingFrame.BackgroundColor3 = Sealz.Theme.AccentColor
			ScrollingFrame.BackgroundTransparency = 1.000
			ScrollingFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
			ScrollingFrame.BorderSizePixel = 0
			ScrollingFrame.ClipsDescendants = false
			if Increase == nil or typeof(Increase) == "number" then
				ScrollingFrame.Size = UDim2.new(0, 0 + (Increase or 0), 1, 0)
			elseif Increase == true then
				UIListLayout:GetPropertyChangedSignal('AbsoluteContentSize'):Connect(function()
					ScrollingFrame.Size = UDim2.new(0, UIListLayout.AbsoluteContentSize.X, 1, 0)
				end)
			end
			ScrollingFrame.ZIndex = 10
			ScrollingFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
			ScrollingFrame.ScrollBarThickness = 0
			ScrollingFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y;
			UIListLayout.Parent = ScrollingFrame
			UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
			UIListLayout.Padding = UDim.new(0, 10)
			Window.Signal:Connect(function(value)
                if value ~= Window.Signal:Get() then return end
                local selected = value and Window.CurrentTab == TabId
                if Tab.Signal:Get() ~= selected then Tab.Signal:Fire(selected) end
			end);
			local Menu2 = Sealz:CreateSectionHandler(ScrollingFrame,Tab.Signal,Window);
			Menu2.Tbl = Menu;
			function Menu2:SetSize(Size)
				Sealz:Tween(ScrollingFrame,Twnf,{
					Size = UDim2.new(0, 0 + (Size or 0), 1, 0)
				})
			end;
			function Menu2:Context(f)
				return f(Menu2)
			end;
			return Menu2;
		end;
		OnReload(Tab.Signal:Get());
		Tab.Signal:Connect(OnReload);
		table.insert(Window.Tabs,Tab);
        if Window.AutoSettingsFirst and Tab ~= Window.SettingsTab then
            Window.AutoSettingsFirst = false
            Window.CurrentTab = TabId
            for _, candidate in ipairs(Window.Tabs) do
                candidate.Signal:Fire(candidate == Tab)
            end
        end
		return Tab;
	end;
	function Window:SetKeybind(k)
		Window.Keybind = k;
	end;
    Window.Root = OutlineFrame
    -- Scale down only when the viewport cannot fit the window and its outside tabs.
    local viewportScale = Instance.new("UIScale")
    viewportScale.Name = "NeverZenViewportScale"
    viewportScale.Parent = OutlineFrame
    local cameraConnection
    local function fitViewport(recenter)
        local camera = workspace.CurrentCamera
        if not camera then return end
        local view = camera.ViewportSize
        local width = Window.Size.X.Scale * view.X + Window.Size.X.Offset
        local height = Window.Size.Y.Scale * view.Y + Window.Size.Y.Offset
        if width <= 0 or height <= 0 or view.X <= 0 or view.Y <= 0 then return end
        local scale = math.clamp(math.min(1, math.max(1, view.X - 120) / width, math.max(1, view.Y - 100) / height), 0.15, 1)
        viewportScale.Scale = scale
        if recenter and scale < 1 then OutlineFrame.Position = UDim2.fromScale(0.5, 0.5) end
    end
    local function bindCamera()
        if cameraConnection then cameraConnection:Disconnect(); cameraConnection = nil end
        local camera = workspace.CurrentCamera
        if camera then cameraConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function() fitViewport(true) end) end
        fitViewport(true)
    end
    local cameraChanged = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
    bindCamera()
    OutlineFrame.Destroying:Connect(function() cameraChanged:Disconnect(); if cameraConnection then cameraConnection:Disconnect() end end)
    local resizeSync = false
    local windowSizeTween
    function Window:SetSize(k, immediate)
        if typeof(k) ~= "UDim2" then return end
        self.Size = k
        fitViewport(false)
        if windowSizeTween then windowSizeTween:Cancel(); windowSizeTween = nil end
        if immediate then OutlineFrame.Size = k else
            windowSizeTween = Sealz:Tween(OutlineFrame, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {Size = k})
        end
        if k.X.Scale == 0 and k.Y.Scale == 0 and not resizeSync then
            resizeSync = true
            if self.WidthControl and self.WidthControl:GetValue() ~= k.X.Offset then self.WidthControl:SetValue(k.X.Offset) end
            if self.HeightControl and self.HeightControl:GetValue() ~= k.Y.Offset then self.HeightControl:SetValue(k.Y.Offset) end
            resizeSync = false
        end
    end
    function Window:SetPixelSize(width, height, immediate)
        width = math.clamp(math.floor((tonumber(width) or OutlineFrame.AbsoluteSize.X) + 0.5), 550, 1200)
        height = math.clamp(math.floor((tonumber(height) or OutlineFrame.AbsoluteSize.Y) + 0.5), 350, 900)
        self:SetSize(UDim2.fromOffset(width, height), immediate)
    end
    local resizeHandle = Instance.new("TextButton")
    resizeHandle.Name = "WindowResizeHandle"
    resizeHandle.AnchorPoint = Vector2.new(1, 1)
    resizeHandle.Position = UDim2.new(1, -3, 1, -3)
    resizeHandle.Size = UDim2.fromOffset(24, 24)
    resizeHandle.BackgroundTransparency = 1
    resizeHandle.Text = "◢"
    resizeHandle.TextSize = 13
    resizeHandle.Font = Enum.Font.Gotham
    resizeHandle.TextColor3 = Sealz.Theme.White
    resizeHandle.TextTransparency = 0.48
    resizeHandle.AutoButtonColor = false
    resizeHandle.ZIndex = 150
    resizeHandle.Parent = MainFrame
    local resizing, resizeStart, startSize, resizeTouch = false, nil, nil, nil
    resizeHandle.InputBegan:Connect(function(input)
        if Window.Signal:Get() and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
            resizing, resizeStart = true, input.Position
            startSize = Vector2.new(Window.Size.X.Offset, Window.Size.Y.Offset)
            if Window.Size.X.Scale ~= 0 or Window.Size.Y.Scale ~= 0 then startSize = OutlineFrame.AbsoluteSize / math.max(0.15, viewportScale.Scale) end
            resizeTouch = input.UserInputType == Enum.UserInputType.Touch and input or nil
        end
    end)
    local resizeMove = UserInputService.InputChanged:Connect(function(input)
        if not resizing or not Window.Signal:Get() then return end
        if (resizeTouch and input ~= resizeTouch) or (not resizeTouch and input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
        local delta = input.Position - resizeStart
        Window:SetPixelSize(startSize.X + delta.X * 2 / viewportScale.Scale, startSize.Y + delta.Y * 2 / viewportScale.Scale, true)
    end)
    local resizeEnd = UserInputService.InputEnded:Connect(function(input)
        if (resizeTouch and input == resizeTouch) or (not resizeTouch and input.UserInputType == Enum.UserInputType.MouseButton1) then resizing = false; resizeTouch = nil end
    end)
    Window.Signal:Connect(function(visible) resizeHandle.Visible = visible; if not visible then resizing = false end end)
    OutlineFrame.Destroying:Connect(function() resizeMove:Disconnect(); resizeEnd:Disconnect() end)
    Window.CurrentTheme = {
        Accent = Sealz.Theme.AccentColor, Text = Sealz.Theme.AccentColor,
        Background = Sealz.Theme.Background, Controls = Sealz.Theme.ItemBackground,
        Border = Sealz.Theme.Stroke, Secondary = Sealz.Theme.ItemBackground2,
        Highlight = Sealz.Theme.Highlight, White = Sealz.Theme.White,
        Glow = Sealz.Theme.AccentColor, GlowStrength = 0,
        Sections = Sealz.Theme.Background, DimText = Sealz.Theme.Highlight,
    }
    local function sameColor(a, b)
        return typeof(a) == "Color3" and typeof(b) == "Color3" and math.abs(a.R - b.R) < 0.003 and math.abs(a.G - b.G) < 0.003 and math.abs(a.B - b.B) < 0.003
    end
    local themeRoles = setmetatable({}, {__mode = "k"})
    local function themeColor(role, theme)
        if role == "MutedAccent" then return theme.Accent:Lerp(theme.Background, 0.25) end
        if role == "SoftAccent" then return theme.Accent:Lerp(theme.Background, 0.39) end
        return theme[role]
    end
    local function matchingRole(value, old, isText, icon)
        if isText then
            if sameColor(value, old.Accent:Lerp(old.Background, 0.25)) then return "MutedAccent" end
            if icon and sameColor(value, old.Accent) then return "Text" end
            if sameColor(value, old.Text) or sameColor(value, old.White) then return "Text" end
            if sameColor(value, old.Accent) then return "Text" end
            if sameColor(value, old.Highlight) then return "Highlight" end
        else
            if sameColor(value, old.Background) then return "Background" end
            if sameColor(value, old.Controls) then return "Controls" end
            if sameColor(value, old.Secondary) then return "Secondary" end
            if sameColor(value, old.Border) then return "Border" end
            if sameColor(value, old.Accent) then return "Accent" end
            if sameColor(value, old.Highlight) then return "Highlight" end
            if sameColor(value, old.Accent:Lerp(old.Background, 0.39)) then return "SoftAccent" end
            if sameColor(value, old.Text) or sameColor(value, old.White) then return "Text" end
        end
    end
    local function recolor(object, property, old, theme, isText, icon)
        local value = object[property]
        local roles = themeRoles[object]
        if not roles then roles = {}; themeRoles[object] = roles end
        local role = roles[property] or matchingRole(value, old, isText, icon)
        if isText and role == "Accent" then role = "Text" end
        local target = role and themeColor(role, theme)
        if target then roles[property] = role; object[property] = target end
    end
    local function applyThemeTo(object, old, theme)
        if object.Name == "NeverZenPopupDim" then return end
        if object.Name == "CursorCodeEffect" or object:FindFirstAncestor("CursorCodeEffect") then return end
        if NeverZenIsColorPickerObject(object) then return end
        if object.Name == "ThemePresetRow" or object:FindFirstAncestor("ThemePresetRow") then return end
        if object:IsA("UIGradient") and object.Parent and (object.Parent.Name == "TabButtonContainer" or object.Parent.Name == "ButtonContainer" or object.Parent.Name == "SelectionFrame") then return end
        if object:IsA("GuiObject") then
            local colorPickerPart = object:FindFirstAncestor("FloatColorFrame") and
                (object.Name == "PickerFrame" or object.Name == "MainColorFrame" or object.Name == "WhiteColorFrame" or object.Name == "BlackColorFrame" or object.Name == "ColorZonepicker" or object.Name == "ColorSlider" or object.Name == "PickerCircle")
            if object.Name == "SectionFrame" then
                object.BackgroundColor3 = theme.Sections
            elseif object.Name == "MainFrame" then
                object.BackgroundColor3 = theme.Background
            elseif object.Name == "Box" and object.Parent and object.Parent.Name == "ToggleFrame" then
                local active = object:GetAttribute("NeverZenToggleActive") == true
                local color = active and theme.Accent or theme.Secondary
                object.BackgroundColor3 = color
            elseif object.Name == "WatermarkBadge" or object.Name == "WatermarkStats" then
                object.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
            elseif object.Name ~= "ColorFrame" and object.Name ~= "CustomBackground" and not colorPickerPart then
                recolor(object, "BackgroundColor3", old, theme, false, false)
            end
            if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                if not object:FindFirstChild("AvernusShimmer") then
                    if object:IsA("TextLabel") and object.Parent and object.Parent.Name == "LabelFrame" and object.Name == "TextLabel" then
                        object.TextColor3 = theme.DimText
                    else
                        recolor(object, "TextColor3", old, theme, true, object.FontFace == Sealz.IconFont)
                    end
                    if object:IsA("TextBox") then recolor(object, "PlaceholderColor3", old, theme, true, false) end
                end
            elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
                if object.Name == "WindowLogo" then
                    object.ImageColor3 = Color3.new(1, 1, 1)
                elseif object:GetAttribute("NeverZenThemeIcon") then
                    object.ImageColor3 = theme.Text
                elseif object.Image == "rbxassetid://104502745253902" or object.Image == "rbxassetid://89421818506275" then
                    recolor(object, "ImageColor3", old, theme, true, true)
                end
            end
        elseif object:IsA("UIStroke") then
            if object.Name ~= "ThemeSelectorStroke" then
                recolor(object, "Color", old, theme, false, false)
            end
        elseif object:IsA("UIGradient") and object.Name ~= "AvernusShimmer" and object.Name ~= "WatermarkGlassGradient" and object.Name ~= "ThemeSelectorGradient" and not object:FindFirstAncestor("FloatColorFrame") then
            local points, changed = {}, false
            local roles = themeRoles[object] or {}
            themeRoles[object] = roles
            for index, key in ipairs(object.Color.Keypoints) do
                local role = matchingRole(key.Value, old, false, false) or roles[index]
                local value = role and themeColor(role, theme) or key.Value
                if role then roles[index] = role; changed = true end
                table.insert(points, ColorSequenceKeypoint.new(key.Time, value))
            end
            if changed then object.Color = ColorSequence.new(points) end
        end
    end
    local themeTransitionGeneration = 0
    local themeTransitionTweens = {}
    function Window:SetTheme(values, interactive)
        if type(values) ~= "table" then return false end
        if not interactive and self.CancelPendingThemeColor then self.CancelPendingThemeColor() end
        themeTransitionGeneration += 1
        local generation = themeTransitionGeneration
        for _, transition in ipairs(themeTransitionTweens) do
            if transition.tween then transition.tween:Cancel() end
            if transition.object.Parent then
                for property, color in pairs(transition.targets) do
                    transition.object[property] = color
                end
            end
        end
        table.clear(themeTransitionTweens)
        Sealz:FinishColorTweens()
        local before = {}
        if Sealz.InterfaceAnimations and not interactive then
            local seen, visibility = {}, {}
            local function visible(object)
                if not object then return true end
                if visibility[object] ~= nil then return visibility[object] end
                local value = (not object:IsA("GuiObject") or object.Visible) and visible(object.Parent)
                visibility[object] = value
                return value
            end
            local function capture(root)
                if not root then return end
                local objects = root:GetDescendants()
                table.insert(objects, root)
                for _, object in ipairs(objects) do
                    if not seen[object] and visible(object) and object.Name ~= "NeverZenPopupDim" and not NeverZenIsColorPickerObject(object) and object.Name ~= "ThemePresetRow" and not object:FindFirstAncestor("ThemePresetRow") then
                        seen[object] = true
                        local colors = {}
                        if object:IsA("GuiObject") and object.BackgroundTransparency < 1 then colors.BackgroundColor3 = object.BackgroundColor3 end
                        if (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) and object.TextTransparency < 1 then
                            colors.TextColor3 = object.TextColor3
                            if object:IsA("TextBox") then colors.PlaceholderColor3 = object.PlaceholderColor3 end
                        elseif (object:IsA("ImageLabel") or object:IsA("ImageButton")) and object.ImageTransparency < 1 then
                            colors.ImageColor3 = object.ImageColor3
                        elseif object:IsA("UIStroke") and object.Transparency < 1 then colors.Color = object.Color end
                        if next(colors) then before[object] = colors end
                    end
                end
            end
            capture(Sealz.ScreenGui)
            for _, root in ipairs(self.FontRoots) do if root.Parent and not root:IsDescendantOf(Sealz.ScreenGui) then capture(root) end end
            for root in pairs(Sealz.ThemeFloatRoots) do if root.Parent and not root:IsDescendantOf(Sealz.ScreenGui) then capture(root) end end
        end
        local old, theme = self.CurrentTheme, {}
        for _, key in ipairs({"Accent", "Text", "Background", "Controls", "Border"}) do
            local value = values[key] or old[key]
            if typeof(value) ~= "Color3" then return false end
            theme[key] = value
        end
        theme.Secondary = values.Secondary or old.Secondary or theme.Controls:Lerp(theme.Border, 0.5)
        theme.Highlight = values.Highlight or old.Highlight or theme.Text:Lerp(theme.Background, 0.42)
        theme.Sections = values.Sections or ((values.Background and values.Controls and values.Text) and values.Background) or old.Sections or theme.Background
        theme.DimText = values.DimText or (values.Highlight and values.Highlight) or old.DimText or theme.Highlight
        if typeof(theme.Secondary) ~= "Color3" or typeof(theme.Highlight) ~= "Color3" or typeof(theme.Sections) ~= "Color3" or typeof(theme.DimText) ~= "Color3" then return false end
        theme.White = theme.Text
        theme.Glow = values.Glow or old.Glow or theme.Accent
        theme.GlowStrength = values.GlowStrength == nil and (old.GlowStrength or 0) or values.GlowStrength
        if typeof(theme.Glow) ~= "Color3" or type(theme.GlowStrength) ~= "number" or theme.GlowStrength ~= theme.GlowStrength or theme.GlowStrength < 0 or theme.GlowStrength > 1 then return false end
        local seen = {}
        local function update(root)
            if not root then return end
            if not seen[root] then seen[root] = true; applyThemeTo(root, old, theme) end
            for _, object in ipairs(root:GetDescendants()) do
                if not seen[object] then seen[object] = true; applyThemeTo(object, old, theme) end
            end
        end
        update(Sealz.ScreenGui)
        for _, root in ipairs(self.FontRoots) do if root.Parent and not root:IsDescendantOf(Sealz.ScreenGui) then update(root) end end
        for root in pairs(Sealz.ThemeFloatRoots) do if root.Parent and not root:IsDescendantOf(Sealz.ScreenGui) then update(root) end end
        self.CurrentTheme = theme
        self.AccentColor = theme.Accent
        Sealz.Theme.AccentColor = theme.Accent
        Sealz.Theme.Background = theme.Background
        Sealz.Theme.ItemBackground = theme.Controls
        Sealz.Theme.ItemBackground2 = theme.Secondary
        Sealz.Theme.Stroke = theme.Border
        Sealz.Theme.Highlight = theme.Highlight
        Sealz.Theme.White = theme.White
        for _, tab in ipairs(self.Tabs) do
            if tab.Button and tab.Button.Parent then
                tab.Button.TextColor3 = theme.Text
            end
            for _, sub in ipairs(tab.InnerItems or {}) do
                if sub.Button and sub.Button.Parent then
                    sub.Button.TextColor3 = theme.Text
                end
                if sub.Separator and sub.Separator.Parent then sub.Separator.BackgroundColor3 = theme.Accent end
            end
            if tab.HeadFrame then
                local line = tab.HeadFrame:FindFirstChild("SubTabSelectedLine", true)
                if line then line.BackgroundColor3 = theme.Accent end
            end
        end
        if self.RefreshQuickTheme then self:RefreshQuickTheme() end
        local light = theme.Background.R > 0.5
        local function updatePanelGradient(panel)
            if not panel or not panel.Parent then return end
            local gradient = panel:FindFirstChildOfClass("UIGradient")
            if gradient then gradient.Color = light and ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(240, 241, 243)) or ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(165, 165, 165)) end
            local selection = panel:FindFirstChild("SelectionFrame", true)
            local selectionGradient = selection and selection:FindFirstChildOfClass("UIGradient")
            if selectionGradient then selectionGradient.Color = light and ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(235, 237, 240)) or ColorSequence.new(Color3.new(1, 1, 1), panel.Name == "ButtonContainer" and Color3.fromRGB(190, 190, 190) or Color3.fromRGB(115, 115, 115)) end
        end
        updatePanelGradient(TabButtonContainer)
        for _, panel in ipairs(self.SubTabPanels) do updatePanelGradient(panel.frame) end
        if self.SetTabPanelTransparency then self:SetTabPanelTransparency(self.TabPanelTransparency) end
        if next(before) then
            local changes = {}
            for object, previous in pairs(before) do
                if object.Parent then
                    local targets = {}
                    for property, color in pairs(previous) do
                        local current = object[property]
                        if not sameColor(current, color) then targets[property] = current; object[property] = color end
                    end
                    if next(targets) then
                        local transition = {object = object, from = previous, targets = targets}
                        changes[object] = transition
                        table.insert(themeTransitionTweens, transition)
                    end
                end
            end
            task.defer(function()
                if generation ~= themeTransitionGeneration then return end
                for object, change in pairs(changes) do
                    if object.Parent then
                        for property in pairs(change.targets) do object[property] = change.from[property] end
                        local tween = TweenService:Create(object, TweenInfo.new(NeverZenAnimationTime(0.55), Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), change.targets)
                        change.tween = tween
                        tween:Play()
                    end
                end
            end)
        end
        if not interactive and self.SyncCustomColors then self.SyncCustomColors() end
        return true
    end
    function Window:SetAccentColor(color)
        if typeof(color) == "Color3" then self:SetTheme({Accent = color}) end
    end
    local themeAddedConnection = Sealz.ScreenGui.DescendantAdded:Connect(function(object)
        task.defer(function()
            if object.Parent and Sealz.ScreenGui.Parent then
                applyThemeTo(object, Window.CurrentTheme, Window.CurrentTheme)
            end
        end)
    end)
    Sealz.ScreenGui.Destroying:Connect(function() themeAddedConnection:Disconnect() end)
    local searchResults = Instance.new("Frame")
    searchResults.Name = "SearchResults"
    searchResults.AnchorPoint = Vector2.new(1, 0)
    searchResults.Position = UDim2.new(1, -9, 0, 42)
    searchResults.Size = UDim2.new(0, 300, 1, -50)
    searchResults.BackgroundColor3 = Sealz.Theme.Background
    searchResults.BorderSizePixel = 0
    searchResults.ClipsDescendants = true
    searchResults.ZIndex = 1150
    searchResults.Visible = false
    searchResults.Parent = MainFrame
    local function positionSearchResults()
        local search = HeaderFrame:FindFirstChild("SearchBox")
        if not search then return end
        local mainPos, mainSize = MainFrame.AbsolutePosition, MainFrame.AbsoluteSize
        local searchPos, searchSize = search.AbsolutePosition, search.AbsoluteSize
        local width = math.max(1, math.min(300, mainSize.X - 16))
        local height = math.max(1, math.min(300, mainSize.Y - 16))
        local x = math.clamp(searchPos.X - mainPos.X + searchSize.X - width, 8, math.max(8, mainSize.X - width - 8))
        local below = searchPos.Y - mainPos.Y + searchSize.Y + 5
        local y = below + height <= mainSize.Y - 8 and below or math.max(8, searchPos.Y - mainPos.Y - height - 5)
        searchResults.AnchorPoint = Vector2.zero
        searchResults.Position = UDim2.fromOffset(x, y)
        searchResults.Size = UDim2.fromOffset(width, height)
    end
    HeaderFrame:GetPropertyChangedSignal("AbsolutePosition"):Connect(positionSearchResults)
    HeaderFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(positionSearchResults)
    MainFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(positionSearchResults)
    task.defer(positionSearchResults)
    local resultsCorner = Instance.new("UICorner")
    resultsCorner.CornerRadius = UDim.new(0, 8)
    resultsCorner.Parent = searchResults
    local resultsStroke = Instance.new("UIStroke")
    resultsStroke.Color = Sealz.Theme.Stroke
    resultsStroke.Parent = searchResults
    NeverZenShieldPopup(searchResults)
    local resultsList = Instance.new("ScrollingFrame")
    resultsList.BackgroundTransparency = 1
    resultsList.BorderSizePixel = 0
    resultsList.Position = UDim2.fromOffset(6, 6)
    resultsList.Size = UDim2.new(1, -12, 1, -12)
    resultsList.AutomaticCanvasSize = Enum.AutomaticSize.Y
    resultsList.CanvasSize = UDim2.fromOffset(0, 0)
    resultsList.ScrollBarThickness = 3
    resultsList.ZIndex = 1151
    resultsList.Parent = searchResults
    local resultsLayout = Instance.new("UIListLayout")
    resultsLayout.Padding = UDim.new(0, 4)
    resultsLayout.SortOrder = Enum.SortOrder.LayoutOrder
    resultsLayout.Parent = resultsList
    local function searchLocation(row)
        for _, tab in ipairs(Window.Tabs) do
            if tab.ContentFrame and row:IsDescendantOf(tab.ContentFrame) then return tab end
            for _, sub in ipairs(tab.InnerItems or {}) do
                if sub.ContentFrame and row:IsDescendantOf(sub.ContentFrame) then return tab, sub end
            end
        end
    end
    local function cleanText(text)
        return tostring(text or ""):gsub("<.->", "")
    end
    function Window:SetSearch(query)
        self.SearchText = string.lower(tostring(query or "")):match("^%s*(.-)%s*$")
        for _, child in ipairs(resultsList:GetChildren()) do
            if child:IsA("GuiObject") then child:Destroy() end
        end
        resultsList.CanvasPosition = Vector2.new(0, 0)
        searchResults.Visible = self.SearchText ~= "" and self.Signal:Get()
        if self.SearchText == "" then return end
        local count = 0
        for _, entry in ipairs(self.SearchRows) do
            local row, label = entry.frame, entry.label
            if row.Parent and label.Parent and row.Visible then
                local tab, sub = searchLocation(row)
                if tab then
                    local section = row:FindFirstAncestor("SectionFrame")
                    local head = section and section:FindFirstChild("HeadFrame")
                    local sectionLabel = head and head:FindFirstChild("Label")
                    local tabName = cleanText(tab.Button and tab.Button.Text)
                    local subName = sub and cleanText(sub.Button and sub.Button.Text) or ""
                    local sectionName = sectionLabel and cleanText(sectionLabel.Text) or ""
                    local title = cleanText(label.Text)
                    local path = tabName .. (subName ~= "" and " / " .. subName or "") .. (sectionName ~= "" and " / " .. sectionName or "")
                    if string.find(string.lower(title .. " " .. path), self.SearchText, 1, true) then
                        count += 1
                        local result = Instance.new("TextButton")
                        result.Name = "SearchResult"
                        result.LayoutOrder = count
                        result.Size = UDim2.new(1, -4, 0, 43)
                        result.BackgroundColor3 = Sealz.Theme.ItemBackground
                        result.BorderSizePixel = 0
                        result.AutoButtonColor = true
                        result.Text = ""
                        result.ZIndex = 1152
                        result.Parent = resultsList
                        local corner = Instance.new("UICorner")
                        corner.CornerRadius = UDim.new(0, 5)
                        corner.Parent = result
                        local nameLabel = Instance.new("TextLabel")
                        nameLabel.BackgroundTransparency = 1
                        nameLabel.Position = UDim2.fromOffset(9, 3)
                        nameLabel.Size = UDim2.new(1, -18, 0, 18)
                        nameLabel.FontFace = Sealz.MediumFont
                        nameLabel.Text = title
                        nameLabel.TextColor3 = Sealz.Theme.White
                        nameLabel.TextSize = 13
                        nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
                        nameLabel.TextXAlignment = Enum.TextXAlignment.Left
                        nameLabel.ZIndex = 1153
                        nameLabel.Parent = result
                        local pathLabel = Instance.new("TextLabel")
                        pathLabel.BackgroundTransparency = 1
                        pathLabel.Position = UDim2.fromOffset(9, 22)
                        pathLabel.Size = UDim2.new(1, -18, 0, 16)
                        pathLabel.FontFace = Sealz.MediumFont
                        pathLabel.Text = path
                        pathLabel.TextColor3 = Sealz.Theme.Highlight
                        pathLabel.TextSize = 10
                        pathLabel.TextTruncate = Enum.TextTruncate.AtEnd
                        pathLabel.TextXAlignment = Enum.TextXAlignment.Left
                        pathLabel.ZIndex = 1153
                        pathLabel.Parent = result
                        result.Activated:Connect(function()
                            if not row.Parent then return end
                            self:SelectTab(tab.TabId)
                            if sub then sub:Select() end
                            if self.SearchBox then self.SearchBox.Text = "" end
                            searchResults.Visible = false
                            task.delay(0.25, function()
                                if not row.Parent then return end
                                local scroll = row:FindFirstAncestorWhichIsA("ScrollingFrame")
                                if scroll then
                                    local y = scroll.CanvasPosition.Y + row.AbsolutePosition.Y - scroll.AbsolutePosition.Y - 20
                                    local maxY = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteSize.Y)
                                    scroll.CanvasPosition = Vector2.new(scroll.CanvasPosition.X, math.clamp(y, 0, maxY))
                                end
                            end)
                        end)
                    end
                end
            end
        end
        if count == 0 then
            local empty = Instance.new("TextLabel")
            empty.BackgroundTransparency = 1
            empty.Size = UDim2.new(1, 0, 0, 36)
            empty.FontFace = Sealz.MediumFont
            empty.Text = "No results"
            empty.TextColor3 = Sealz.Theme.Highlight
            empty.TextSize = 12
            empty.ZIndex = 1152
            empty.Parent = resultsList
        end
    end
    local searchFrame = Instance.new("Frame")
    searchFrame.Name = "SearchBox"
    searchFrame.AnchorPoint = Vector2.new(1, 0.5)
    searchFrame.Position = UDim2.new(1, -9, 0.5, 0)
    searchFrame.Size = UDim2.fromOffset(26, 24)
    searchFrame.ClipsDescendants = true
    searchFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
    searchFrame.BackgroundTransparency = 0.2
    searchFrame.BorderSizePixel = 0
    searchFrame.ZIndex = 1100
    searchFrame.Parent = HeaderFrame
    local searchCorner = Instance.new("UICorner")
    searchCorner.CornerRadius = UDim.new(0, 6)
    searchCorner.Parent = searchFrame
    local searchStroke = Instance.new("UIStroke")
    searchStroke.Color = Sealz.Theme.Stroke
    searchStroke.Parent = searchFrame
    local searchIcon = Instance.new("ImageLabel")
    searchIcon.BackgroundTransparency = 1
    searchIcon.Position = UDim2.new(0, 6, 0.5, -7)
    searchIcon.Size = UDim2.fromOffset(14, 14)
    searchIcon.ZIndex = 1101
    searchIcon.ImageColor3 = Sealz.Theme.White
    setNeverZenIcon(searchIcon, "search")
    searchIcon.Parent = searchFrame
    local searchBox = Instance.new("TextBox")
    searchBox.Name = "SearchInput"
    searchBox.BackgroundTransparency = 1
    searchBox.Position = UDim2.new(0, 24, 0, 0)
    searchBox.Size = UDim2.new(1, -29, 1, 0)
    searchBox.ZIndex = 1102
    searchBox.FontFace = Sealz.MediumFont
    searchBox.Text = ""
    searchBox.PlaceholderText = ""
    searchBox.ClearTextOnFocus = false
    searchBox.TextColor3 = Sealz.Theme.White
    searchBox.PlaceholderColor3 = Sealz.Theme.Highlight
    searchBox.TextSize = 12
    searchBox.TextXAlignment = Enum.TextXAlignment.Left
    searchBox.Parent = searchFrame
    searchBox.Visible = false
    local quickPalettes = {
        Light = {Accent = Color3.fromRGB(30, 32, 36), Text = Color3.fromRGB(30, 32, 36), Background = Color3.fromRGB(242, 243, 246), Controls = Color3.fromRGB(255, 255, 255), Border = Color3.fromRGB(205, 209, 217), Secondary = Color3.fromRGB(218, 222, 229), Highlight = Color3.fromRGB(91, 98, 110)},
        Dark = {Accent = Color3.fromRGB(255, 255, 255), Text = Color3.fromRGB(255, 255, 255), Background = Color3.fromRGB(25, 25, 25), Controls = Color3.fromRGB(15, 15, 15), Border = Color3.fromRGB(47, 47, 47), Secondary = Color3.fromRGB(48, 48, 48), Highlight = Color3.fromRGB(158, 158, 158)},
    }
    local quickTheme = Instance.new("TextButton")
    quickTheme.Name = "QuickThemeButton"
    quickTheme.AnchorPoint = Vector2.new(1, 0.5)
    quickTheme.Position = UDim2.new(1, -39, 0.5, 0)
    quickTheme.Size = UDim2.fromOffset(26, 24)
    quickTheme.BackgroundColor3 = Sealz.Theme.ItemBackground
    quickTheme.BackgroundTransparency = 0.2
    quickTheme.BorderSizePixel = 0
    quickTheme.Text = ""
    quickTheme.AutoButtonColor = false
    quickTheme.ZIndex = 1100
    quickTheme.Parent = HeaderFrame
    local function positionQuickTheme()
        quickTheme.Position = UDim2.new(1, -15 - searchFrame.AbsoluteSize.X, 0.5, 0)
    end
    searchFrame:GetPropertyChangedSignal("AbsoluteSize"):Connect(positionQuickTheme)
    positionQuickTheme()
    NeverZenNotificationCenter(HeaderFrame, quickTheme, Window)
    local quickCorner = Instance.new("UICorner")
    quickCorner.CornerRadius = UDim.new(0, 6)
    quickCorner.Parent = quickTheme
    local quickStroke = Instance.new("UIStroke")
    quickStroke.Color = Sealz.Theme.Stroke
    quickStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    quickStroke.Parent = quickTheme
    local quickIcon = Instance.new("ImageLabel")
    quickIcon.Name = "QuickThemeIcon"
    quickIcon.BackgroundTransparency = 1
    quickIcon.AnchorPoint = Vector2.new(0.5, 0.5)
    quickIcon.Position = UDim2.fromScale(0.5, 0.5)
    quickIcon.Size = UDim2.fromOffset(14, 14)
    quickIcon.ZIndex = 1101
    quickIcon.ImageColor3 = Sealz.Theme.White
    quickIcon.Parent = quickTheme
    function Window:RefreshQuickTheme()
        local background = self.CurrentTheme.Background
        local light = 0.2126 * background.R + 0.7152 * background.G + 0.0722 * background.B > 0.5
        setNeverZenIcon(quickIcon, light and "moon" or "sun")
        quickIcon.ImageColor3 = self.CurrentTheme.Text
        quickTheme.BackgroundColor3 = self.CurrentTheme.Controls
        quickStroke.Color = self.CurrentTheme.Border
    end
    Window:RefreshQuickTheme()
    local quickScale = Instance.new("UIScale")
    quickScale.Scale = 1
    quickScale.Parent = quickTheme
    local quickIconScale = Instance.new("UIScale")
    quickIconScale.Parent = quickIcon
    local iconScaleTween, iconRotationTween
    local function animateQuickIcon(scale, rotation, duration)
        if iconScaleTween then iconScaleTween:Cancel() end
        if iconRotationTween then iconRotationTween:Cancel() end
        if not Sealz.InterfaceAnimations then quickIconScale.Scale = 1; quickIcon.Rotation = 0; return end
        local info = TweenInfo.new(NeverZenAnimationTime(duration or 0.24), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        iconScaleTween = TweenService:Create(quickIconScale, info, {Scale = scale})
        iconRotationTween = TweenService:Create(quickIcon, info, {Rotation = rotation})
        iconScaleTween:Play()
        iconRotationTween:Play()
    end
    local quickMotion = TweenInfo.new(0.20, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
    local function quickHover(scale)
        TweenService:Create(quickScale, quickMotion, {Scale = scale}):Play()
    end
    quickTheme.Activated:Connect(function()
        if not Window.Signal:Get() then return end
        quickScale.Scale = 0.94
        quickHover(1)
        if Sealz.InterfaceAnimations then
            if iconScaleTween then iconScaleTween:Cancel() end
            if iconRotationTween then iconRotationTween:Cancel() end
            quickIconScale.Scale = 0.72
            quickIcon.Rotation = -65
            animateQuickIcon(1, 0, 0.42)
        end
        local background = Window.CurrentTheme.Background
        local light = 0.2126 * background.R + 0.7152 * background.G + 0.0722 * background.B > 0.5
        local target = light and "Dark" or "Light"
        local control = Window.QuickThemeControl
        if control then
            control:SetValue(target)
        else
            Window:SetTheme(quickPalettes[target])
        end
    end)
    local searchOpen = false
    local searchTrigger = Instance.new("TextButton")
    searchTrigger.Name = "SearchTrigger"
    searchTrigger.BackgroundTransparency = 1
    searchTrigger.Text = ""
    searchTrigger.Size = UDim2.fromOffset(26, 24)
    searchTrigger.ZIndex = 1103
    searchTrigger.Parent = searchFrame
    NeverZenHoverMotion(searchTrigger, searchIcon, "search")
    local function setSearchOpen(open)
        searchOpen = open
        if open then searchBox.Visible = true end
        Sealz:Tween(searchFrame, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.fromOffset(open and 118 or 26, 24)})
        if not open then
            task.delay(NeverZenAnimationTime(0.2), function() if not searchOpen and searchBox.Parent then searchBox.Visible = false end end)
        end
    end
    searchTrigger.MouseButton1Click:Connect(function()
        if not Window.Signal:Get() then return end
        setSearchOpen(true)
        searchBox:CaptureFocus()
    end)
    searchBox.FocusLost:Connect(function()
        if searchBox.Text == "" then setSearchOpen(false) end
    end)
    searchBox:GetPropertyChangedSignal("Text"):Connect(function()
        Window:SetSearch(searchBox.Text)
        if searchBox.Text == "" and not searchBox:IsFocused() then setSearchOpen(false) end
    end)
    Window.SearchBox = searchBox
    Window.Signal:Connect(function(visible)
        if not visible then searchBox:ReleaseFocus() end
        searchResults.Visible = visible and Window.SearchText ~= ""
        searchTrigger.Active = visible
        quickTheme.Active = visible
        Sealz:Tween(quickTheme, Twnf, {BackgroundTransparency = visible and (0.2 + 0.8 * Window.WindowTransparency) or 1})
        Sealz:Tween(quickStroke, Twnf, {Transparency = visible and Window.WindowTransparency or 1})
        Sealz:Tween(quickIcon, Twnf, {ImageTransparency = visible and 0 or 1})
        Sealz:Tween(searchFrame, Twnf, {BackgroundTransparency = visible and (0.2 + 0.8 * Window.WindowTransparency) or 1})
        Sealz:Tween(searchStroke, Twnf, {Transparency = visible and Window.WindowTransparency or 1})
        Sealz:Tween(searchIcon, Twnf, {ImageTransparency = visible and 0 or 1})
        Sealz:Tween(searchBox, Twnf, {TextTransparency = visible and 0 or 1})
        searchBox.TextEditable = visible
    end)
    function Window:SetFont(font)
        if typeof(font) == "EnumItem" then font = Font.fromEnum(font) end
        if typeof(font) ~= "Font" then return false end
        local oldMedium, oldBold = Sealz.MediumFont, Sealz.BoldFont
        local seen = {}
        local function update(root)
            for _, object in ipairs(root:GetDescendants()) do
                if not seen[object] and (object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")) then
                    seen[object] = true
                    if object ~= WindowLabel and not object:FindFirstChild("AvernusShimmer") and (object.FontFace == oldMedium or object.FontFace == oldBold) then
                        object.FontFace = font
                    end
                end
            end
        end
        update(Sealz.ScreenGui)
        for _, root in ipairs(self.FontRoots) do update(root) end
        Sealz.MediumFont = font
        Sealz.BoldFont = font
        return true
    end
    function Window:SetBackgroundImage(value)
        local text = tostring(value or "")
        local id = text:match("^%s*(%d+)%s*$") or text:match("^%s*rbxassetid://(%d+)%s*$") or text:match("^%s*rbxassetid/(%d+)%s*$")
        if text:match("^%s*$") then
            BackgroundImage.Image = ""
            return true
        end
        if not id then return false end
        BackgroundImage.Image = "rbxassetid://" .. id
        return true
    end
    function Window:SetBackgroundImageTransparency(value)
        self.BackgroundImageTransparency = math.clamp(tonumber(value) or 0, 0, 1)
        if self.Signal:Get() then
            Sealz:Tween(BackgroundImage, Twnf, { ImageTransparency = self.BackgroundImageTransparency })
        end
    end
    function Window:SetTabPanelTransparency(value)
        self.TabPanelTransparency = math.clamp(tonumber(value) or 0, 0, 1)
        if self.Signal:Get() then
            Sealz:Tween(TabButtonContainer, Twnf, {BackgroundTransparency = self:GetEffectiveTabPanelTransparency()})
            for _, panel in ipairs(self.SubTabPanels) do
                if panel.frame.Parent and panel.signal:Get() then
                    Sealz:Tween(panel.frame, Twnf, {BackgroundTransparency = self:GetEffectiveTabPanelTransparency()})
                end
            end
        end
    end
    function Window:GetSectionTransparency()
        return math.clamp(0.08 + 0.92 * self.WindowTransparency, 0, 1)
    end
    function Window:GetSectionBorderTransparency()
        return math.max(0.68, self.WindowTransparency)
    end
    function Window:SetTransparency(value)
        value = math.clamp(tonumber(value) or 0, 0, 0.75)
        self.WindowTransparency = value
        Bast = math.min(0.75, baseTransparency + (1 - baseTransparency) * value)
        if self.Signal:Get() then
            Sealz:Tween(MainFrame, Twnf, { BackgroundTransparency = Bast })
            HeaderFrame.BackgroundTransparency = 1
            Sealz:Tween(searchFrame, Twnf, {BackgroundTransparency = 0.2 + 0.8 * value})
            Sealz:Tween(searchStroke, Twnf, {Transparency = value})
            for _, subTabPanel in ipairs(self.SubTabPanels) do
                if subTabPanel.frame.Parent and subTabPanel.signal:Get() then
                    Sealz:Tween(subTabPanel.frame, Twnf, {BackgroundTransparency = self:GetEffectiveTabPanelTransparency()})
                end
            end
            Sealz:Tween(UIStroke, Twnf, { Transparency = math.max(value, 0) })
            for _, section in ipairs(self.SectionFrames) do
                if section.Parent and section:IsDescendantOf(MainFrame) then
                    Sealz:Tween(section, Twnf, { BackgroundTransparency = self:GetSectionTransparency() })
                    local sectionStroke = section:FindFirstChildOfClass("UIStroke")
                    if sectionStroke then Sealz:Tween(sectionStroke, Twnf, {Transparency = self:GetSectionBorderTransparency()}) end
                end
            end
        end
    end
	function Window:Toggle()
		Window.Signal:Fire(not Window.Signal:Get());
	end;
	function Window:ForceCenter()
		Sealz:Tween(OutlineFrame,Twnf,{
			Position = UDim2.fromScale(0.5,0.5)
		});
	end
	if UserInputService.TouchEnabled then
		local MobileFrame = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UICorner = Instance.new("UICorner")
		local UIShadow = Instance.new("UIShadow")
		local Icon = Instance.new("TextLabel")
		local UIGradient = Instance.new("UIGradient")
		MobileFrame.Name = "MobileFrame"
		MobileFrame.Parent = Sealz.ScreenGui
		MobileFrame.BackgroundColor3 = Sealz.Theme.ItemBackground
		MobileFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		MobileFrame.BorderSizePixel = 0
		MobileFrame.Position = UDim2.new(0, 15, 0, 65)
		MobileFrame.Size = UDim2.new(0, 30, 0, 30)
		MobileFrame.ZIndex = 17
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = MobileFrame
		UICorner.TopLeftRadius = UDim.new(0, 4)
		UICorner.TopRightRadius = UDim.new(0, 4)
		UICorner.BottomLeftRadius = UDim.new(0, 4)
		UICorner.BottomRightRadius = UDim.new(0, 4)
		UICorner.Parent = MobileFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = MobileFrame
		Icon.Name = "Icon"
		Icon.Parent = MobileFrame
		Icon.BackgroundColor3 = Sealz.Theme.AccentColor
		Icon.BackgroundTransparency = 1.000
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.BorderSizePixel = 0
		Icon.Size = UDim2.new(1, 0, 1, 0)
		Icon.ZIndex = 18
		Icon.FontFace = Sealz.IconFont
		Icon.Text = "square-code"
		Icon.TextColor3 = Sealz.Theme.White
		Icon.TextSize = 16.000
		Icon.TextWrapped = true
		UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
		UIGradient.Rotation = 90
		UIGradient.Parent = Icon
		Sealz:AddInput(MobileFrame,function()
			Window:Toggle()
		end);
	end
	Window.InputSignal = UserInputService.InputBegan:Connect(function(Input,ProcessEvent)
		if not Sealz:IsBindingInput(Input) and not UserInputService:GetFocusedTextBox() and Sealz:IsPress(Input , Window.Keybind) and not ProcessEvent then
			Window.Signal:Fire(not Window.Signal:Get());
		end;
	end);
    function Window:CreateKeystrokes(options)
        if self.Keystrokes then return self.Keystrokes end
        options = options or {}
        local root = Instance.new("Frame")
        root.Name = "NeverZenKeystrokes"
        root.Size = UDim2.fromOffset(260, 130)
        root.AnchorPoint = Vector2.new(0, 1)
        root.Position = UDim2.new(0, 12, 1, -12)
        root.BackgroundColor3 = Sealz.Theme.Background
        root.BackgroundTransparency = 1
        root.BorderSizePixel = 0
        root.Active = true
        root.Visible = false
        root.ZIndex = 1600
        root.Parent = Sealz.ScreenGui
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 6)
        corner.Parent = root
        local border = Instance.new("UIStroke")
        border.Color = Sealz.Theme.Stroke
        border.Transparency = 1
        border.Parent = root
        local dragging, dragInput, dragStart, startPosition = false, nil, nil, nil
        local dragBegin = root.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
            dragging, dragInput, dragStart, startPosition = true, input, input.Position, root.Position
        end)
        local dragMove = UserInputService.InputChanged:Connect(function(input)
            if not dragging then return end
            if input.UserInputType == Enum.UserInputType.MouseMovement or (input.UserInputType == Enum.UserInputType.Touch and input == dragInput) then
                local delta = input.Position - dragStart
                root.Position = UDim2.new(startPosition.X.Scale, startPosition.X.Offset + delta.X, startPosition.Y.Scale, startPosition.Y.Offset + delta.Y)
            end
        end)
        local dragEnd = UserInputService.InputEnded:Connect(function(input)
            if input == dragInput or input.UserInputType == Enum.UserInputType.MouseButton1 then dragging = false; dragInput = nil end
        end)
        local textureData = {
            key = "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",
            key_active = "iVBORw0KGgoAAAANSUhEUgAAAGQAAABQCAYAAADvCdDvAAAFhUlEQVR42u2dXW9UVRSGnzVt0VaIBPyAiYoaUPErKERRvPNXeO9P8ed46YU3XoNEvQCNQW46lQKtlCpGPixzthdnbebMzDk9+6vR4NrJpB3S2YfsZ9Z613rnrAzYsmWre0npDZ1zshf7Po5nLyJjO4b/U4Q45xaAF4AvgAPA2KJl+oj0sR84r+dUiYgrCsQ5NxCRyjl3HPgGeB7Ypxc3IBMYAlTADrAInBaRS/780H8ssQZ6odPAS8B3wNfAknGYykYPNTo+A34H1huwKAnEb3hOf14BftKLV8bi0Zv2LnAKeAY4LyJbzegoCaRyzg2Ak6obN4CngGUDMhUhY+AV/f3HmexSBkhDP4bAm8AWcAtY0P+AMxaPgAhwRJ9f7gqjUpXaCb3YOrCtQAzG5IwqYAUY6vlc9Nllr4C8r/ttAH8X2vtxArIDPKtv2pGmdWbftCUOrdLu/BN9vmrn37rGwHMaJb+IyD1N9+WAOOdEK4T9wFvAH8A1K3c7K1GvHxe7zn9QIBQBXtXceEuhmH7MZBHgCeCYRsr3bemqBBD/+g81Sta01h4YkDlBP6AR8htwda+A+A3PNvSjMruktUM/rI9VYLOR7osCqZxzS8DrWlndtOqqU9CPUPt734rITtc5JR9eo0I4ph36hmrIkqWruSwiwMv6/NKM/haLEL/ha8BBravvmKC3AnlSS94dao+PrjMqAeSs/n5dc6Xpx/QZjRuCPmoIelUayFg/kPpILzoyGJ0d+hA4BPwsIrfbGsIsIFohOOBpag9rWyPE9KO9BxkqnMt9554aIf51J4GjwCbwp+lHq34s6BlBh8NbAohPTR9rKTcC7lnJ29oQ9jq8JYD4Dc/oz5Gdf6d+9Dq8WUB8h+mcW9GG8K6mrAVj0NoQ9jq8uRHi09VxFfTr1hDuqiG9Dm8uEP+aN5T8BvAXZii2pfUghzcXyOwdJr9ihmKXoAc5vLlAKufcPuADakNxZNVVK5BghzcZSEOQDlObZVsq6KYf7YIe5PDmRIhPS6e0erhp+tGZ1oMd3hJAzulrV4H7lrJagQQ7vDlAfP57VzdfMxitb9oohzcJSKMhPKQl7x0mdyjamu/Qgx3e1Ajxf3tCc+M1FfUl7P7dtkwS7PCmAvH68Y5C2FT9sP5jXj+iHN5UID7c/B2KI2wgp6shjHJ4o4Gofoydc8vAe1rqrpl+dOpHlMObEiE+CobUM4RbwG3qcQbrP+YbwiiHNwWI/7szWjmsa5TYJ4TtqT3K4U0BMmsormpomn7MV1fRDm8KkNmRtXXTj05Bj3Z4o4A08t9RpkfWTD/mgSQ5vLERYiNrcYIe7fCmArGRtX6dTXJ4Y4HYyFo4kCSHNxiIjaxF6UeywxsTITayFtehJzm8MUBsZC2uB0lyeGOA2MhauH4kO7wxQGxkLbwhTHZ4g4DYyFq0fiQ7vKERYiNrcQ1hssMbC8RG1sI0JNnhDQViI2vh1VWWw9sLxEbWogU9y+ENiRAbWQsHku3whgCxkbU4Qc9yeEOA2MhauJhnO7y7ArGRtWgg2Q5vX4TYyFq4fhRxePuA2MhaXIee7fD2AbGRtbgeJNvh7QNiI2vh+lHE4e0EYiNr0Q1hEYd3twixkbU4/Sji8IYAsZG1sIawiMO7GxAbWYvTkCIObysQG1mLrq6KObzNtTgDZ8xkZO0qk5E1G8yZTusPKejwdgHxB/62Qrihtol9B8h8VnkAvKjV6A9kOrxdQJoNYaVAllW0DMg0EEf91U6LwAUR2dEP88ZFgDRG1laoLfcHwKf6sFTVLugDfVyZyTD5QETE6fzHfeBL4HMmE1K22oEsUX8j3Vd673ORL4lspeqcO2iNYL9tIiLbe3+lmratf+m8xKBkHmBmZ27rP77+AX1mhyozkmFOAAAAAElFTkSuQmCC",
            mouse = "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",
            left = "iVBORw0KGgoAAAANSUhEUgAAAFwAAAB4CAYAAAB/0pV4AAACXElEQVR42u3ZQU4UURCH8a+GAQeNRqNGY4wJakAWRj2bZ/EKJiauTNx4Edy4kYUXMBEUulzM69hxB7zXQw/fb0/P8O/q6jdVIEmSdBlFqwtnZpNrR0R623QpKnwBzICs/H2PIqKbauDz2m0kIjIz7wFvS0BZ6cYmcA14B3zLzNkUg583eGISeAY8AH5WrPIEtoGNKbeUef1OkgG8Bv4AJyVwKgV+UrlFTTfwQTvZBnaA3yXsqPwETdqsQRhPgdvA6ToEdJkD7+2VJ8fzcsvAI6LLzDnworQTtQo8M/vrPAQeD/q3GreUPWDTdtI+8D7gfaAz1oaBD46DN4EnpZ14OmlY4TGo7jvlx4mBj9DDd0f4vt2VDry0ky4zN0vgx42qu39HXJ/66eeiP+37YdUj4C7L+UntwE+BRbnuZ+CwzGvyKgbee8NydFrzhdkHegs4BD5ExNept5SLBt5PB5+X6q7ZQrbKzfsCfIqIo6nOwKsE3v/zmXm/8q/LZDnz/gF8jIiD4ed5SllOB29UPkFsAe8j4iAz5/3L+aofC4fLhtphJDArM5punTb1s3MmHSWEBf+WDdWPg+tS1TUq3GXDinq4y4YxAnfZMGLgLhtW11JcNowUuMuGsQJ32TB+hbtsWFEP3zW6xoGPuGww8P/aSb9ssJ2cw3nGs6/KcfC40fk71/moeZbAMzM3gJfl7xaNAu8aXnvlztQSSuA7I7SSGfA9In4NJpNS4wovVT7Ko76Os3BJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiSts78r/s1Mp0ZzOAAAAABJRU5ErkJggg==",
            right = "iVBORw0KGgoAAAANSUhEUgAAAFwAAAB4CAYAAAB/0pV4AAACmUlEQVR42u3bzU4TURjG8f9bSCFFTcSvCFG+TFDi9XkLegFu3BrX3oNeAIlegzsSd0osbV8XHEzDAuj0DNjh/0tIumFCH9555syZDEiSJP2PYtG/QGa29h0iIh0RJ/zGp3u1fI9sYcKPax9zeVGDLqf7CvAGGACTigM0AQaZ+TEiDjOzFxGTWxv4uTN0DbgDjCoHfhc4AA5v/YSfMy5hjysGnsAxsJWZSxExrvXH9jpyHar90yv/xMfAeqmxnoG3a1KuDXs1D2rgl1fL66nPBt5yVQ2BZ5nZj4iscZNl4BcHPgYeli6vct9i4Jf3eB/Yt8OvN/SDWj1u4Ffr8Y3MHNTocQO/Wo/fBzZr9HivI6d8m9uoWe7Iq6zHuxD4AFgqwbdlBLwqdZK3LvCpLh0Cn4E/nG5gtTHt/9bjwL15e3xhJzwiMiLGEfEVeAt8L6H3Kk97lOOtAVvz9vjCV0rZqz6KiPfAJ+CkhFNz0rPU1tw9vvCBR8QkM6M8lPgCvAO+lQtdzdCHpceX5nkY0YllYamXLGEcAR+A32Uqa4TeK2fOE+DB2ZnlOhwm5YLWb2HVcrZdu+ONz7lpb3ld/sLAr88JsJ2Zy0173MBny2oIbABPm/a4gc++POzPszw08Gah7019NvA2r8mlVrYzc7XJbb6Bzx74CHgEPG9ym2/gzSql8XatgTczBvaabNcaePMe3wRm7nEDbxb42WO33Vl73MDn6/GXs/7icsdDaWtfJUutbM26Hu9y4Cucvh0xauFMzlIju5m5HhE/p14SuLSPujfap3scO9TbD7+okn9ExK+rBq4buOLS4SlvP8BK7/5IkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRJkiRp0f0FEoHNx3x40gQAAAAASUVORK5CYII=",
            middle = "iVBORw0KGgoAAAANSUhEUgAAAFwAAAB4CAYAAAB/0pV4AAABk0lEQVR42u3aT0oCYRiA8eedtH8ERScoF+0jOk5t6wadozMUXaCLtK6gA9SiRRlE+rbwEyaRKDUY8/nBgOgsZh4/P8FXkCRJkiRJkiRJkiRJWggxbxecmV+uOSLSt/GPQmdmNeb5atzzrvApYw9XcmauAMtAAhkRr6PnGHwGsTNzGzgGDurBgTvgMiJu5yF6ND12ebgFnAO7wMvIaavAO3AWETeZWUVEv6n31PS9ryor9gjoAI/Ax8jxDCwBJ5nZKqseg0+2lfQycw04LCu7XT6V9aMNdMsb0inbT2XwybVqe/Z3loD1pt/MPATPX2wTfYPL4AY3uAxucBnc4DK4wQ0ugxtc/zj4T38tTPy1cHK1QUKXwdxyFeiNObXPYAjxCDyUsVwafIrwwAWDueVGCVw/2sAmcFUm+I0eJM/T1H4fOAV2GEx3htvIU4l97dR+9tED2APWyupO4D4i3vw6nn30apLXXOGzD5/+v1CSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJEmSJGmxfALa0ZZdIumFFAAAAABJRU5ErkJggg==",
        }
        local images = {}
        local loader = getcustomasset or getsynasset
        if type(loader) == "function" and type(writefile) == "function" then
            for name, encoded in pairs(textureData) do
                local ok, result = pcall(function()
                    local path = "NeverZen_keystroke_" .. name .. ".png"
                    writefile(path, Sealz.Base64.Decode(encoded))
                    return loader(path)
                end)
                if ok and type(result) == "string" and result ~= "" then images[name] = result end
            end
        end
        textureData = nil
        local function layer(parent, image, x, y, width, height, z)
            local object = Instance.new("ImageLabel")
            object.BackgroundTransparency = 1
            object.Position = UDim2.fromOffset(x, y)
            object.Size = UDim2.fromOffset(width, height)
            object.Image = image or ""
            object.ZIndex = z
            object.Parent = parent
            return object
        end
        local function fallbackShape(parent, x, y, width, height, z, radius)
            local shape = Instance.new("Frame")
            shape.Position = UDim2.fromOffset(x, y)
            shape.Size = UDim2.fromOffset(width, height)
            shape.BackgroundColor3 = Color3.new(1, 1, 1)
            shape.BackgroundTransparency = 1
            shape.BorderSizePixel = 0
            shape.ZIndex = z
            shape.Parent = parent
            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(0, radius or 4)
            c.Parent = shape
            local line = Instance.new("UIStroke")
            line.Color = Color3.new(1, 1, 1)
            line.Thickness = 1.5
            line.Transparency = 0.12
            line.Parent = shape
            return shape
        end
        local keyStates = {}
        local keystrokesTransparency = 0
        local visibilityAlpha = 1
        local function createKey(label, x, y, w, h, keys)
            local active
            if images.key and images.key_active then
                layer(root, images.key, x, y, w, h, 1602)
                active = layer(root, images.key_active, x, y, w, h, 1603)
                active.ImageTransparency = 1
            else
                active = fallbackShape(root, x + 2, y + 2, w - 4, h - 4, 1602, 4)
            end
            local text = Instance.new("TextLabel")
            text.Name = label
            text.BackgroundTransparency = 1
            text.Position = UDim2.fromOffset(x + 4, y + 2)
            text.Size = UDim2.fromOffset(w - 8, h - 4)
            text.FontFace = Sealz.BoldFont
            text.Text = label
            text.TextColor3 = Color3.new(1, 1, 1)
            text.TextSize = #label > 3 and 10 or 14
            text.TextScaled = false
            text.TextTruncate = Enum.TextTruncate.AtEnd
            text.ZIndex = 1604
            text.Parent = root
            table.insert(keyStates, {object = active, isImage = active:IsA("ImageLabel"), keys = keys, active = false})
        end
        if images.mouse then
            layer(root, images.mouse, 6, 5, 83, 116, 1602)
        else
            fallbackShape(root, 14, 10, 68, 108, 1602, 20)
        end
        local mouseStates = {}
        local mouseTypes = {left = Enum.UserInputType.MouseButton1, right = Enum.UserInputType.MouseButton2, middle = Enum.UserInputType.MouseButton3}
        for _, name in ipairs({"left", "right", "middle"}) do
            local image = images[name] and layer(root, images[name], 6, 5, 83, 116, 1603) or nil
            if not image then
                local x = name == "left" and 16 or name == "right" and 48 or 40
                local width = name == "middle" and 9 or 30
                image = fallbackShape(root, x, 12, width, name == "middle" and 25 or 33, 1603, 4)
            else
                image.ImageTransparency = 1
            end
            mouseStates[mouseTypes[name]] = {object = image, isImage = image:IsA("ImageLabel"), active = false}
        end
        createKey("Q", 132, 7, 38, 34, {Enum.KeyCode.Q})
        createKey("W", 172, 7, 38, 34, {Enum.KeyCode.W})
        createKey("E", 212, 7, 38, 34, {Enum.KeyCode.E})
        createKey("SHIFT", 92, 45, 38, 34, {Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift})
        createKey("A", 132, 45, 38, 34, {Enum.KeyCode.A})
        createKey("S", 172, 45, 38, 34, {Enum.KeyCode.S})
        createKey("D", 212, 45, 38, 34, {Enum.KeyCode.D})
        createKey("CTRL", 92, 83, 38, 34, {Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl})
        createKey("SPACE", 132, 83, 118, 34, {Enum.KeyCode.Space})
        local pressed = {}
        local mousePressed = {}
        local wheelGeneration = 0
        local function setPressed(entry, value)
            if entry.active == value then return end
            entry.active = value
            if entry.isImage then
                Sealz:Tween(entry.object, TabSlide, {ImageTransparency = value and (keystrokesTransparency + (1 - keystrokesTransparency) * visibilityAlpha) or 1})
            else
                Sealz:Tween(entry.object, TabSlide, {BackgroundTransparency = value and (1 - 0.45 * (1 - keystrokesTransparency) * (1 - visibilityAlpha)) or 1})
            end
        end
        local function updateKeys()
            for _, entry in ipairs(keyStates) do
                local value = false
                for _, key in ipairs(entry.keys) do if pressed[key] then value = true; break end end
                setPressed(entry, value)
            end
        end
        local began = UserInputService.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Keyboard then
                if not UserInputService:GetFocusedTextBox() then pressed[input.KeyCode] = true; updateKeys() end
            elseif mouseStates[input.UserInputType] then
                mousePressed[input.UserInputType] = true
                setPressed(mouseStates[input.UserInputType], true)
            end
        end)
        local ended = UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.Keyboard then
                pressed[input.KeyCode] = nil
                updateKeys()
            elseif mouseStates[input.UserInputType] then
                mousePressed[input.UserInputType] = nil
                setPressed(mouseStates[input.UserInputType], false)
            end
        end)
        local wheel = UserInputService.InputChanged:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseWheel or input.Position.Z == 0 then return end
            wheelGeneration += 1
            local generation = wheelGeneration
            local middle = mouseStates[Enum.UserInputType.MouseButton3]
            setPressed(middle, true)
            task.delay(0.18, function()
                if generation == wheelGeneration and root.Parent then
                    setPressed(middle, mousePressed[Enum.UserInputType.MouseButton3] == true)
                end
            end)
        end)
        local focus = UserInputService.WindowFocusReleased:Connect(function()
            dragging = false
            dragInput = nil
            table.clear(pressed)
            table.clear(mousePressed)
            wheelGeneration += 1
            updateKeys()
            for _, entry in pairs(mouseStates) do setPressed(entry, false) end
        end)
        root.Destroying:Connect(function()
            began:Disconnect(); ended:Disconnect(); wheel:Disconnect(); focus:Disconnect()
            dragBegin:Disconnect(); dragMove:Disconnect(); dragEnd:Disconnect()
        end)
        local baseVisuals = {}
        for _, descendant in ipairs(root:GetDescendants()) do
            if descendant:IsA("ImageLabel") then
                baseVisuals[descendant] = {property = "ImageTransparency", value = descendant.ImageTransparency}
            elseif descendant:IsA("TextLabel") then
                baseVisuals[descendant] = {property = "TextTransparency", value = descendant.TextTransparency}
            elseif descendant:IsA("UIStroke") and descendant ~= border then
                baseVisuals[descendant] = {property = "Transparency", value = descendant.Transparency}
            end
        end
        local fade = Instance.new("NumberValue")
        fade.Value = 1
        fade.Parent = root
        local object = {Root = root, IsVisible = false}
        local fadeTween, generation = nil, 0
        local function applyVisuals()
            visibilityAlpha = fade.Value
            local opacity = (1 - keystrokesTransparency) * (1 - visibilityAlpha)
            for visual, original in pairs(baseVisuals) do
                if visual.Parent then
                    local alpha = original.value
                    visual[original.property] = 1 - (1 - alpha) * opacity
                end
            end
            local function refresh(entry)
                if entry.isImage then
                    entry.object.ImageTransparency = entry.active and (1 - opacity) or 1
                else
                    entry.object.BackgroundTransparency = entry.active and (1 - 0.45 * opacity) or 1
                end
            end
            for _, entry in ipairs(keyStates) do refresh(entry) end
            for _, entry in pairs(mouseStates) do refresh(entry) end
        end
        fade:GetPropertyChangedSignal("Value"):Connect(applyVisuals)
        function object:SetTransparency(value)
            keystrokesTransparency = math.clamp(tonumber(value) or 0, 0, 0.75)
            applyVisuals()
        end
        function object:SetWindow(value)
            value = value == true
            if self.IsVisible == value then return end
            self.IsVisible = value
            generation += 1
            local current = generation
            if fadeTween then fadeTween:Cancel() end
            if value then root.Visible = true end
            fadeTween = Sealz:Tween(fade, Twnf, {Value = value and 0 or 1})
            if not value then
                task.delay(NeverZenAnimationTime(Twnf.Time), function()
                    if generation == current and root.Parent and not self.IsVisible then root.Visible = false end
                end)
            end
        end
        function object:SetVisible(value) self:SetWindow(value) end
        function object:SetPosition(value) root.Position = value end
        function object:Destroy() root:Destroy(); Window.Keystrokes = nil end
        self.Keystrokes = object
        return object
    end
    if arg.Settings ~= false then
        local settingsTab = Window:AddExtendTab("UI Settings")
        settingsTab.Root.LayoutOrder = 1000000
        Window.SettingsTab = settingsTab
        local settingsPage = settingsTab:Add("Settings", "sliders-horizontal")
        local themesPage = settingsTab:Add("Themes", "palette")
        local configPage = settingsTab:Add("Configs", "folder")
        local configMenu = configPage:AddMenu()
        local togglesMenu = settingsPage:AddMenu()
        local interfaceMenu = settingsPage:AddMenu()
        local configReady = pcall(function() configMenu:AddConfig(arg.ConfigFolder or "Sealz") end)
        if not configReady then
            local unavailable = configMenu:AddSection({Title = "Configuration", Icon = "folder"})
            unavailable:AddParagraph("File storage is unavailable in this environment.")
        end
        local toggles = togglesMenu:AddSection({ Title = "Toggles", Icon = "toggle-right" })
        local interface = interfaceMenu:AddSection({ Title = "Interface", Icon = "rectangle-list" })
        toggles.SectionFrame.LayoutOrder = 1
        interface.SectionFrame.LayoutOrder = 2
        Window.SettingsInterface = interface
        Window.SettingsInterfaceFrame = interface.SectionFrame
        local settingsOrder = 0
        local settingsSection = toggles
        local function settingsLabel(name)
            settingsOrder += 1
            local row = settingsSection:AddLabel(name)
            row.Root.LayoutOrder = settingsOrder
            return row
        end
        local keybindList = Window:CreateKeybindList()
        Window.KeybindShowKey = true
        Window.KeybindShowStatus = false
        keybindList.Root.AnchorPoint = Vector2.new(1, 0)
        keybindList:SetPosition(UDim2.new(1, -15, 0.5, 0))
        local keybindRow = settingsLabel("Keybind list")
        local keybindOptions = keybindRow:AddOption(300, function() return keybindList.Signal:Get() end, "sliders-horizontal")
        Window.KeybindListToggle = keybindRow:AddToggle({
            Flag = "KeybindListVisible", Default = false,
            Callback = function(value) keybindList:SetWindow(value) end,
        })
        local keystrokes = Window:CreateKeystrokes()
        local keystrokesRow = settingsLabel("Keystrokes")
        local keystrokesOptions = keystrokesRow:AddOption(300, function() return keystrokes.Root.Visible end, "sliders-horizontal")
        keystrokesRow:AddToggle({
            Flag = "KeystrokesVisible", Default = false,
            Callback = function(value) keystrokes:SetWindow(value) end,
        })
        local watermarkRow = settingsLabel("Watermark")
        local watermarkOptions = watermarkRow:AddOption(300, function() return Sealz.WatermarkEnabled end, "sliders-horizontal")
        local syncingWatermark = false
        local watermarkToggle = watermarkRow:AddToggle({
            Flag = "Watermark", Default = Sealz.WatermarkEnabled,
            Callback = function(value)
                if syncingWatermark then return end
                Sealz.WatermarkEnabled = value == true
                syncingWatermark = true
                for _, watermark in ipairs(Sealz.Watermarks) do
                    watermark:SetVisible(value == true)
                end
                syncingWatermark = false
                if not Sealz.WatermarkEnabled then watermarkOptions:SetWindow(false) end
            end,
        })
        watermarkOptions:AddLabel("Position"):AddDropdown({
            Flag = "WatermarkPosition", Values = {"Left", "Middle", "Right"}, Default = Sealz.WatermarkPosition,
            Callback = function(value)
                Sealz.WatermarkPosition = value
                for _, watermark in ipairs(Sealz.Watermarks) do watermark:SetPosition(value) end
            end,
        })
        local itemsRow = watermarkOptions:AddLabel("Items")
        local itemsOptions = itemsRow:AddOption(260, function() return Sealz.WatermarkEnabled end, "sliders-horizontal")
        table.insert(NeverZenOptionChildren[watermarkOptions.Root], itemsOptions)
        itemsOptions:AddLabel("Visible Items"):AddDropdown({
            Flag = "WatermarkItems", Multi = true, Values = {"Avernus", "Username", "Game", "Date", "Players", "Ping", "FPS", "Clock"}, Default = table.clone(Sealz.WatermarkItems),
            Callback = function(value)
                Sealz.WatermarkItems = table.clone(value)
                for _, watermark in ipairs(Sealz.Watermarks) do watermark:SetItems(Sealz.WatermarkItems) end
            end,
        })
        local itemOrder = {"Avernus", "Username", "Game", "Date", "Players", "Ping", "FPS", "Clock"}
        local orderRows, orderControl = {}, {}
        function orderControl:GetValue() return table.clone(itemOrder) end
        function orderControl:SetValue(value)
            if type(value) ~= "table" then return end
            local normalized, seen = {}, {}
            for _, name in ipairs(value) do
                if type(name) == "string" and table.find(Sealz.WatermarkDefaultSequence, name) and not seen[name] then
                    table.insert(normalized, name); seen[name] = true
                end
            end
            for _, name in ipairs(Sealz.WatermarkDefaultSequence) do
                if not seen[name] then table.insert(normalized, name) end
            end
            itemOrder = normalized
            Sealz.WatermarkSequence = table.clone(normalized)
            for index, name in ipairs(itemOrder) do
                if orderRows[name] then orderRows[name].Root.LayoutOrder = index + 1 end
            end
            for _, watermark in ipairs(Sealz.Watermarks) do watermark:SetOrder(itemOrder) end
        end
        Sealz.Flags.WatermarkItemSequence = orderControl
        local orderDrag, orderTouch, orderShield
        local shieldGeneration = 0
        local function endOrderDrag()
            orderDrag, orderTouch = nil, nil
            shieldGeneration += 1
            local generation = shieldGeneration
            -- Keep input captured through release; never let it activate a control underneath.
            task.delay(0.15, function()
                if generation ~= shieldGeneration then return end
                Sealz.WatermarkItemDragging = false
                if orderShield then orderShield:Destroy(); orderShield = nil end
            end)
        end
        local function beginOrderDrag()
            shieldGeneration += 1
            Sealz.WatermarkItemDragging = true
            if not orderShield then
                orderShield = Instance.new("TextButton")
                orderShield.Name = "WatermarkOrderInputCapture"
                orderShield.BackgroundTransparency = 1
                orderShield.Text = ""
                orderShield.AutoButtonColor = false
                orderShield.Selectable = false
                orderShield.Active = true
                orderShield.Size = UDim2.fromScale(1, 1)
                orderShield.ZIndex = 5000
                orderShield.Parent = Sealz.ScreenGui
            end
        end
        for _, name in ipairs(itemOrder) do
            local row = itemsOptions:AddLabel(name)
            orderRows[name] = row
            row.Root.LayoutOrder = table.find(itemOrder, name) + 1
            local text = row.Root:FindFirstChildOfClass("TextLabel")
            if text then text.Position = UDim2.new(0, 34, 0.5, 0) end
            local handle = Instance.new("TextButton")
            handle.Name = "ItemOrderDragHandle"
            handle.BackgroundTransparency = 1
            handle.Position = UDim2.new(0, 5, 0.5, -12)
            handle.Size = UDim2.fromOffset(24, 24)
            handle.Text = "⋮⋮"
            handle.Font = Enum.Font.GothamBold
            handle.TextSize = 16
            handle.TextColor3 = Sealz.Theme.White
            handle.TextTransparency = 1
            handle.AutoButtonColor = false
            handle.ZIndex = row.Root.ZIndex + 20
            handle.Parent = row.Root
            itemsOptions.Signal:Connect(function(visible)
                handle.Active = visible
                Sealz:Tween(handle, Twnf, {TextTransparency = visible and 0.3 or 1})
                if not visible and orderDrag then endOrderDrag() end
            end)
            handle.InputBegan:Connect(function(input)
                if not itemsOptions.Signal:Get() then return end
                if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                    orderDrag = name
                    orderTouch = input.UserInputType == Enum.UserInputType.Touch and input or nil
                    beginOrderDrag()
                end
            end)
        end
        -- FLIP animation: the layout keeps ownership of rows while their visuals ease into place.
        local orderMotionGeneration = 0
        local movingParts = {}
        local function stopOrderMotion()
            for object, info in pairs(movingParts) do
                if info.tween then info.tween:Cancel() end
                if object.Parent then object.Position = info.home end
                movingParts[object] = nil
            end
        end
        local function animateOrder(nextOrder)
            orderMotionGeneration += 1
            local generation = orderMotionGeneration
            local before = {}
            for _, row in pairs(orderRows) do
                for _, child in ipairs(row.Root:GetChildren()) do
                    if child:IsA("GuiObject") then
                        local info = movingParts[child]
                        before[child] = {absolute = child.AbsolutePosition, home = info and info.home or child.Position}
                    end
                end
            end
            stopOrderMotion()
            orderControl:SetValue(nextOrder)
            task.spawn(function()
                RunService.Heartbeat:Wait()
                if generation ~= orderMotionGeneration or not itemsOptions.Root.Parent or not itemsOptions.Signal:Get() then return end
                for object, old in pairs(before) do
                    if object.Parent then
                        local diff = old.absolute - object.AbsolutePosition
                        if diff.Magnitude > 1 then
                            object.Position = old.home + UDim2.fromOffset(diff.X, diff.Y)
                            local tween = Sealz:Tween(object, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position = old.home})
                            local info = {home = old.home, tween = tween}
                            movingParts[object] = info
                            tween.Completed:Connect(function()
                                if movingParts[object] == info then movingParts[object] = nil end
                            end)
                        end
                    end
                end
            end)
        end
        itemsOptions.Signal:Connect(function(visible)
            if not visible then orderMotionGeneration += 1; stopOrderMotion() end
        end)
        local orderMove = UserInputService.InputChanged:Connect(function(input)
            if not orderDrag or not itemsOptions.Signal:Get() then return end
            if (orderTouch and input ~= orderTouch) or (not orderTouch and input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
            local current = table.find(itemOrder, orderDrag)
            local target = 1
            for index, name in ipairs(itemOrder) do
                local row = orderRows[name].Root
                if input.Position.Y >= row.AbsolutePosition.Y + row.AbsoluteSize.Y / 2 then target = index end
            end
            if current and target and current ~= target then
                local nextOrder = table.clone(itemOrder)
                table.remove(nextOrder, current)
                table.insert(nextOrder, target, orderDrag)
                animateOrder(nextOrder)
            end
        end)
        local orderEnd = UserInputService.InputEnded:Connect(function(input)
            if not orderDrag then return end
            if (orderTouch and input == orderTouch) or (not orderTouch and input.UserInputType == Enum.UserInputType.MouseButton1) then endOrderDrag() end
        end)
        itemsOptions.Root.Destroying:Connect(function()
            orderMotionGeneration += 1; stopOrderMotion(); orderMove:Disconnect(); orderEnd:Disconnect()
            shieldGeneration += 1
            Sealz.WatermarkItemDragging = false
            if orderShield then orderShield:Destroy(); orderShield = nil end
        end)
        orderControl:SetValue(Sealz.WatermarkSequence)
        watermarkOptions:AddLabel("Shimmer Speed"):AddSlider({
            Flag = "WatermarkShimmerSpeed", Min = 0, Max = 200, Default = 100, Rounding = 0, Type = "%", Size = 100,
            Callback = function(value) Sealz.WatermarkShimmerSpeed = value / 100 end,
        })
        watermarkOptions:AddLabel("Transparency"):AddSlider({
            Flag = "WatermarkTransparency", Min = 0, Max = 75, Default = 0,
            Rounding = 0, Type = "%", Size = 100,
            Callback = function(value)
                Sealz.WatermarkTransparency = value / 100
                for _, watermark in ipairs(Sealz.Watermarks) do
                    watermark:SetTransparency(Sealz.WatermarkTransparency)
                end
            end,
        })
        watermarkOptions:AddLabel("Shimmer Color 1"):AddColorPicker({
            Flag = "WatermarkShimmerLight", Default = Sealz.WatermarkShimmerLight,
            Callback = function(value) Sealz.WatermarkShimmerLight = value end,
        })
        watermarkOptions:AddLabel("Shimmer Color 2"):AddColorPicker({
            Flag = "WatermarkShimmerDark", Default = Sealz.WatermarkShimmerDark,
            Callback = function(value) Sealz.WatermarkShimmerDark = value end,
        })
        Sealz.UpdateWatermarkSettings = function()
            if syncingWatermark or #Sealz.Watermarks == 0 then return end
            local anyVisible = false
            for _, watermark in ipairs(Sealz.Watermarks) do
                if watermark.IsVisible then anyVisible = true; break end
            end
            Sealz.WatermarkEnabled = anyVisible
            if not anyVisible then watermarkOptions:SetWindow(false) end
            if watermarkToggle:GetValue() ~= anyVisible then
                syncingWatermark = true
                watermarkToggle:SetValue(anyVisible)
                syncingWatermark = false
            end
        end
        local codeRow = settingsLabel("Code Effect")
        local codeOptions = codeRow:AddOption(300, function() return Window.CodeEffectEnabled end, "sliders-horizontal")
        codeRow:AddToggle({Flag = "CodeEffectEnabled", Default = true, Callback = function(value)
            Window.CodeEffectEnabled = value == true
            if not value then codeOptions:SetWindow(false) end
        end})
        codeOptions:AddLabel("Radius"):AddSlider({Flag = "CodeEffectRadius", Min = 30, Max = 250, Default = 95, Rounding = 0, Type = "px", Size = 100, Callback = function(value) Window.CodeEffectRadius = value end})
        codeOptions:AddLabel("Brightness"):AddSlider({Flag = "CodeEffectBrightness", Min = 0, Max = 100, Default = 84, Rounding = 0, Type = "%", Size = 100, Callback = function(value) Window.CodeEffectBrightness = value / 100 end})
        codeOptions:AddLabel("Fade Speed"):AddSlider({Flag = "CodeEffectSpeed", Min = 2, Max = 30, Default = 12, Rounding = 0, Type = "", Size = 100, Callback = function(value) Window.CodeEffectSpeed = value end})
        local notificationRow = settingsLabel("Notifications")
        local notificationOptions = notificationRow:AddOption(300, function() return Sealz.StatusNotifications end, "sliders-horizontal")
        notificationRow:AddToggle({
            Flag = "StatusNotifications", Default = true,
            Callback = function(value)
                Sealz.StatusNotifications = value == true
                if not value then notificationOptions:SetWindow(false) end
            end,
        })
        notificationOptions:AddLabel("Duration"):AddSlider({
            Flag = "StatusNotificationDuration", Min = 1, Max = 10, Default = 3, Rounding = 0, Type = "s", Size = 100,
            Callback = function(value) Sealz.StatusNotificationDuration = value end,
        })
        notificationOptions:AddLabel("Position"):AddDropdown({
            Flag = "NotificationPosition", Values = {"Top right", "Bottom right"}, Default = "Top right",
            Callback = function(value)
                Sealz.NotificationPosition = value
                if Sealz.UpdateNotificationPosition then Sealz.UpdateNotificationPosition() end
            end,
        })
        notificationOptions:AddLabel("Preview"):AddButton("Test", "bell", function()
            Sealz:NotifyStatus("Notification", "This is a test notification.")
        end)
        local animationRow = settingsLabel("Interface Animations")
        local animationOptions = animationRow:AddOption(300, function() return Sealz.InterfaceAnimations end, "sliders-horizontal")
        animationRow:AddToggle({
            Flag = "InterfaceAnimations", Default = true,
            Callback = function(value)
                Sealz.InterfaceAnimations = value == true
                if not Sealz.InterfaceAnimations then animationOptions:SetWindow(false) end
            end,
        })
        animationOptions:AddLabel("Animation Speed"):AddSlider({
            Flag = "InterfaceAnimationSpeed", Min = 50, Max = 200, Default = 100,
            Rounding = 0, Type = "%", Size = 100,
            Callback = function(value) Sealz.InterfaceAnimationSpeed = math.clamp(value / 100, 0.5, 2) end,
        })
        settingsSection = interface
        settingsOrder = 0
        settingsLabel("Toggle Menu"):AddKeybind({
            Flag = "MenuKeybind", Default = Window.Keybind, List = false,
            Callback = function(key) Window:SetKeybind(key) end,
        })
        keybindOptions:AddLabel("Position"):AddDropdown({
            Flag = "KeybindListPlacement", Values = {"Custom", "Left", "Right", "Center"}, Default = "Right",
            Callback = function(value)
                if value == "Custom" then return end
                local x = value == "Left" and 15 or value == "Right" and -15 or 0
                local scale = value == "Left" and 0 or value == "Right" and 1 or 0.5
                keybindList.Root.AnchorPoint = Vector2.new(scale, 0)
                keybindList:SetPosition(UDim2.new(scale, x, 0.5, 0))
            end,
        })
        keybindOptions:AddLabel("Display"):AddDropdown({
            Flag = "KeybindListDisplay", Multi = true, Values = {"Key", "Status"}, Default = {Key = true, Status = false},
            Callback = function(value)
                Window.KeybindShowKey = value.Key == true
                Window.KeybindShowStatus = value.Status == true
            end,
        })
        local keybindTransparencyRow = keybindOptions:AddLabel("Keybind List Transparency")
        keybindList.Signal:Connect(function(value) if not value then keybindOptions:SetWindow(false) end end)
        keybindTransparencyRow:AddSlider({
            Flag = "KeybindListTransparency", Min = 0, Max = 75, Default = 0,
            Rounding = 0, Type = "%", Size = 100,
            Callback = function(value) keybindList:SetBackgroundTransparency(value / 100) end,
        })
        local keystrokesTransparencyRow = keystrokesOptions:AddLabel("Keystrokes Transparency")
        keystrokes.Root:GetPropertyChangedSignal("Visible"):Connect(function()
            if not keystrokes.Root.Visible then keystrokesOptions:SetWindow(false) end
        end)
        keystrokesTransparencyRow:AddSlider({
            Flag = "KeystrokesTransparency", Min = 0, Max = 75, Default = 0,
            Rounding = 0, Type = "%", Size = 100,
            Callback = function(value) keystrokes:SetTransparency(value / 100) end,
        })
        settingsOrder += 1
        interface:Separator(settingsOrder)
        local fontEntries = {
            {"Builder Sans", "BuilderSans"},
            {"Roboto Mono", "RobotoMono"}, {"Roboto", "Roboto"},
            {"Roboto Condensed", "RobotoCondensed"}, {"Gotham", "Gotham"},
            {"Gotham Medium", "GothamMedium"}, {"Gotham Bold", "GothamBold"},
            {"Source Sans", "SourceSans"}, {"Source Sans Bold", "SourceSansBold"},
            {"Source Sans Light", "SourceSansLight"}, {"Code", "Code"},
            {"Arial", "Arial"}, {"Arial Bold", "ArialBold"},
            {"Ubuntu", "Ubuntu"}, {"Nunito", "Nunito"},
            {"Oswald", "Oswald"}, {"Merriweather", "Merriweather"},
            {"Garamond", "Garamond"}, {"Bodoni", "Bodoni"},
            {"Bangers", "Bangers"}, {"Fredoka One", "FredokaOne"},
            {"Josefin Sans", "JosefinSans"}, {"Kalam", "Kalam"},
            {"Patrick Hand", "PatrickHand"}, {"Permanent Marker", "PermanentMarker"},
            {"Special Elite", "SpecialElite"}, {"Denk One", "DenkOne"},
            {"Titillium Web", "TitilliumWeb"}, {"Sarpanch", "Sarpanch"},
            {"Arcade", "Arcade"}, {"Cartoon", "Cartoon"},
            {"Fantasy", "Fantasy"}, {"Sci-Fi", "SciFi"},
            {"Highway", "Highway"}, {"Creepster", "Creepster"},
        }
        local fontChoices, fontNames = {}, {}
        for _, entry in ipairs(fontEntries) do
            local ok, font = pcall(function() return Enum.Font[entry[2]] end)
            if entry[2] == "RobotoMono" or entry[2] == "BuilderSans" or (ok and font) then
                fontChoices[entry[1]] = entry[2]
                table.insert(fontNames, entry[1])
            end
        end
        settingsLabel("Font"):AddDropdown({
            Flag = "InterfaceFont", Default = "Builder Sans", Values = fontNames,
            SearchBar = true,
            Callback = function(value)
                local name = fontChoices[value]
                if not name then return end
                if name == "BuilderSans" then
                    Window:SetFont(Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium))
                elseif name == "RobotoMono" then
                    Window:SetFont(Font.new("rbxasset://fonts/families/RobotoMono.json", Enum.FontWeight.Medium))
                else
                    local ok, font = pcall(function() return Enum.Font[name] end)
                    if ok and font then Window:SetFont(font) end
                end
            end,
        })
        settingsOrder += 1
        interface:Separator(settingsOrder)
        settingsLabel("Background ID"):AddInput({
            Flag = "BackgroundImageId", Placeholder = "rbxassetid://...",
            Callback = function(value) Window:SetBackgroundImage(value) end,
        })
        settingsLabel("Image Fit"):AddDropdown({
            Flag = "BackgroundImageFit", Values = {"Crop", "Fit", "Stretch", "Tile"}, Default = "Crop",
            Callback = function(value)
                local modes = {Crop = Enum.ScaleType.Crop, Fit = Enum.ScaleType.Fit, Stretch = Enum.ScaleType.Stretch, Tile = Enum.ScaleType.Tile}
                BackgroundImage.ScaleType = modes[value] or Enum.ScaleType.Crop
                if value == "Tile" then BackgroundImage.TileSize = UDim2.fromOffset(128, 128) end
            end,
        })
        settingsLabel("Image Transparency"):AddSlider({
            Flag = "BackgroundImageTransparency", Min = 0, Max = 100,
            Default = 0, Rounding = 0, Type = "%", Size = 100,
            Callback = function(value) Window:SetBackgroundImageTransparency(value / 100) end,
        })
        local initialWidth = math.clamp(Window.Size.X.Offset > 0 and Window.Size.X.Offset or 625, 550, 1200)
        local initialHeight = math.clamp(Window.Size.Y.Offset > 0 and Window.Size.Y.Offset or 465, 350, 900)
        -- Size remains configurable by dragging; these hidden controls retain config compatibility.
        Window.WidthControl = {NeverZenConfigKind = "slider"}
        function Window.WidthControl:GetValue()
            return Window.Size.X.Offset > 0 and Window.Size.X.Offset or initialWidth
        end
        function Window.WidthControl:SetValue(value)
            assert(type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge, "Width must be a finite number")
            if not resizeSync then Window:SetPixelSize(value, Window.HeightControl:GetValue()) end
        end
        Window.HeightControl = {NeverZenConfigKind = "slider"}
        function Window.HeightControl:GetValue()
            return Window.Size.Y.Offset > 0 and Window.Size.Y.Offset or initialHeight
        end
        function Window.HeightControl:SetValue(value)
            assert(type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge, "Height must be a finite number")
            if not resizeSync then Window:SetPixelSize(Window.WidthControl:GetValue(), value) end
        end
        Sealz.Flags.UIWindowWidth = Window.WidthControl
        Sealz.Flags.UIWindowHeight = Window.HeightControl
        local resetTheme
        settingsOrder += 1
        interface:Separator(settingsOrder)
        local reset = settingsLabel("Reset UI Settings")
        reset:ToolTip("Resets interface settings without changing your feature configurations.")
        local resetDeadline = 0
        reset:AddButton("Reset", "refresh-ccw", function()
            if os.clock() > resetDeadline then
                resetDeadline = os.clock() + 5
                pcall(function() Sealz:Notification().new({Title = "Reset UI Settings", Content = "Press Reset again within 5 seconds to confirm.", Duration = 4}) end)
                return
            end
            resetDeadline = 0
            if Window.SearchBox then Window.SearchBox.Text = "" end
            if resetTheme then resetTheme() end
            local defaults = {InterfaceFont = "Builder Sans", TabPanelPosition = "Left", SubTabPanelPosition = "Top", BackgroundImageId = "",
                BackgroundImageTransparency = 0, WindowTransparency = 0, TabPanelTransparency = 75, UIWindowWidth = initialWidth, UIWindowHeight = initialHeight,
                CodeEffectEnabled = true, CodeEffectRadius = 95, CodeEffectBrightness = 84, CodeEffectSpeed = 12, WatermarkItemSequence = table.clone(Sealz.WatermarkDefaultSequence),
                KeybindListVisible = false, KeystrokesVisible = false, 
                MenuKeybind = arg.Keybind, KeybindListTransparency = 0, KeystrokesTransparency = 0,
                WatermarkTransparency = 0, Watermark = true,
                WatermarkShimmerLight = Color3.new(1, 1, 1), WatermarkShimmerDark = Color3.new(0, 0, 0),
                InterfaceAnimations = true, InterfaceAnimationSpeed = 100, 
                StatusNotifications = true, StatusNotificationDuration = 3, NotificationPosition = "Top right",
                WatermarkShimmerSpeed = 100,
                KeybindListPlacement = "Right", KeybindListDisplay = {Key = true, Status = false}, BackgroundImageFit = "Crop",
                WatermarkPosition = "Middle", WatermarkItems = {Avernus = true, Username = false, Game = false, Date = false, Players = false, Ping = true, FPS = true, Clock = true}}
            for _, flag in ipairs({"CodeEffectEnabled", "CodeEffectRadius", "CodeEffectBrightness", "CodeEffectSpeed", "UIWindowWidth", "UIWindowHeight", "InterfaceFont", "TabPanelPosition", "SubTabPanelPosition", "BackgroundImageId", "BackgroundImageTransparency", "WindowTransparency", "TabPanelTransparency", "KeybindListVisible", "KeystrokesVisible", "MenuKeybind", "KeybindListTransparency", "KeystrokesTransparency", "WatermarkTransparency", "Watermark", "WatermarkShimmerLight", "WatermarkShimmerDark", "WatermarkPosition", "WatermarkItems", "WatermarkItemSequence", "InterfaceAnimations", "InterfaceAnimationSpeed", "StatusNotifications", "StatusNotificationDuration", "NotificationPosition", "WatermarkShimmerSpeed", "KeybindListPlacement", "KeybindListDisplay", "BackgroundImageFit"}) do
                local control = Sealz.Flags[flag]
                if control then pcall(function() control:SetValue(defaults[flag]) end) end
            end
        end)
        settingsOrder += 1
        interface:Separator(settingsOrder)
        settingsLabel("Window Transparency"):AddSlider({
            Flag = "WindowTransparency", Min = 0, Max = 75, Default = 0,
            Rounding = 0, Type = "%", Size = 100,
            Callback = function(value) Window:SetTransparency(value / 100) end,
        })
        settingsLabel("Tab Panel Transparency"):AddSlider({
            Flag = "TabPanelTransparency", Min = 0, Max = 100, Default = 75,
            Rounding = 0, Type = "%", Size = 100,
            Callback = function(value) Window:SetTabPanelTransparency(value / 100) end,
        })
        local themeMenu = themesPage:AddMenu()
        local themeSection = themeMenu:AddSection({Title = "Theme", Icon = "palette"})
        local customMenu = themesPage:AddMenu()
        local customSection = customMenu:AddSection({Title = "Theme Colors", Icon = "palette"})
        local customPickers, syncingCustomColors = {}, false
        do
        local pendingColors, colorGeneration = {}, 0
        local function flushThemeColors()
            if not next(pendingColors) then return end
            local colors = pendingColors
            pendingColors = {}
            Window:SetTheme(colors, true)
        end
        function Window:CancelPendingThemeColor()
            colorGeneration += 1
            Window.ThemeColorQueued = false
            table.clear(pendingColors)
        end
        function Window:QueueThemeColor(role, color)
            pendingColors[role] = color
            if Window.ThemeColorQueued then return end
            Window.ThemeColorQueued = true
            local generation = colorGeneration
            task.delay(0.08, function()
                if generation ~= colorGeneration then return end
                Window.ThemeColorQueued = false
                if Sealz.ScreenGui.Parent then flushThemeColors() end
            end)
        end
        local colorRelease = UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                flushThemeColors()
            end
        end)
        customSection.SectionFrame.Destroying:Connect(function() colorRelease:Disconnect(); Window:CancelPendingThemeColor() end)
        end
        local specs = {
            {{"Background", "Background"}, {"Sections", "Sections"}},
            {{"Elements", "Controls"}, {"Boxes", "Secondary"}},
            {{"Text", "Text"}, {"Dim text", "DimText"}},
            {{"Accent", "Accent"}},
        }
        for index, pair in ipairs(specs) do
            local line = Instance.new("Frame")
            line.Name = "ThemeColorPair"
            line.BackgroundTransparency = 1
            line.BorderSizePixel = 0
            line.Size = UDim2.new(1, 0, 0, 32)
            line.LayoutOrder = index
            line.ZIndex = customSection.SectionFrame.ZIndex + 1
            line.Parent = customSection.SectionFrame
            for column, spec in ipairs(pair) do
                local label, role = spec[1], spec[2]
                local row = customSection:AddLabel(label)
                row.Root.Parent = line
                row.Root.Position = UDim2.new((column - 1) * 0.5, 0, 0, 0)
                row.Root.Size = UDim2.new(0.5, 0, 1, 0)
                local picker = row:AddColorPicker({
                    Flag = "UICustomColor_" .. role, Default = Window.CurrentTheme[role], FastTheme = true,
                    Callback = function(color, interactive)
                        if not syncingCustomColors then
                            if interactive then Window:QueueThemeColor(role, color) else Window:SetTheme({[role] = color}) end
                        end
                    end,
                })
                local dot = picker.Root
                if dot then
                    dot.Size = UDim2.fromOffset(18, 18)
                    local corner = dot:FindFirstChildOfClass("UICorner")
                    if corner then corner.CornerRadius = UDim.new(1, 0) end
                    local stroke = dot:FindFirstChildOfClass("UIStroke")
                    if stroke then stroke.Thickness = 0 end
                end
                customPickers[role] = picker
            end
        end
        -- Preserve the old Border config flag without showing an extra picker.
        local borderControl = {NeverZenConfigKind = "color"}
        function borderControl:GetValue() return Window.CurrentTheme.Border end
        function borderControl:SetValue(value) if typeof(value) == "Color3" then Window:SetTheme({Border = value}) end end
        Sealz.Flags.UICustomColor_Border = borderControl
        local function syncCustomColors()
            syncingCustomColors = true
            for role, picker in pairs(customPickers) do picker:SetValue(Window.CurrentTheme[role]) end
            syncingCustomColors = false
        end
        Window.SyncCustomColors = syncCustomColors
        local function themeMessage(message)
            pcall(function() Sealz:Notification().new({Title = "Custom Theme", Content = tostring(message), Duration = 4}) end)
        end
        local function encodeTheme()
            local payload = {version = 1, colors = {}}
            for _, role in ipairs({"Background", "Sections", "Controls", "Secondary", "Text", "DimText", "Accent", "Border", "Highlight"}) do
                local color = Window.CurrentTheme[role]
                payload.colors[role] = {color.R, color.G, color.B}
            end
            return Sealz.Base64.Encode(HttpService:JSONEncode(payload))
        end
        local function decodeTheme(code)
            assert(type(code) == "string" and #code > 0 and #code <= 16000, "Invalid theme code")
            local data = HttpService:JSONDecode(Sealz.Base64.Decode(code))
            assert(type(data) == "table" and data.version == 1 and type(data.colors) == "table", "Invalid theme format")
            local result = {}
            for _, role in ipairs({"Background", "Controls", "Secondary", "Text", "Accent", "Border", "Highlight"}) do
                local v = data.colors[role]
                assert(type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" and type(v[3]) == "number", "Missing color: " .. role)
                for i = 1, 3 do assert(v[i] == v[i] and v[i] >= 0 and v[i] <= 1, "Invalid color: " .. role) end
                result[role] = Color3.new(v[1], v[2], v[3])
            end
            for _, role in ipairs({"Sections", "DimText"}) do
                local v = data.colors[role]
                if v ~= nil then
                    assert(type(v) == "table" and type(v[1]) == "number" and type(v[2]) == "number" and type(v[3]) == "number", "Invalid color: " .. role)
                    for i = 1, 3 do assert(v[i] == v[i] and v[i] >= 0 and v[i] <= 1, "Invalid color: " .. role) end
                    result[role] = Color3.new(v[1], v[2], v[3])
                end
            end
            return result
        end
        local themeTools = customMenu:AddSection({Title = "Theme Tools", Icon = "settings"})
        local themeCode = themeTools:AddLabel("Theme Code"):AddInput({Placeholder = "Paste theme code", MaxWidth = 170})
        local themeTransfer = themeTools:AddLabel("Share Theme")
        themeTransfer:AddButton("Copy", "copy", function()
            local clipboard = setclipboard or toclipboard or (getgenv and (getgenv().setclipboard or getgenv().toclipboard))
            if type(clipboard) ~= "function" then themeMessage("Clipboard unavailable"); return end
            local ok = pcall(clipboard, encodeTheme())
            themeMessage(ok and "Theme copied" or "Could not copy theme")
        end)
        themeTransfer:AddButton("Import", "download", function()
            local ok, value = pcall(decodeTheme, tostring(themeCode:GetValue() or ""))
            if not ok then themeMessage("Invalid theme code"); return end
            Window:SetTheme(value)
            themeMessage("Theme imported")
        end)
        local customName = themeTools:AddLabel("Theme Name"):AddInput({Placeholder = "Name", MaxWidth = 120})
        local customActions = themeTools:AddLabel("Saved Theme")
        local function customPath()
            local name = tostring(customName:GetValue() or "")
            assert(#name > 0 and #name <= 40 and name:match("^[%w_%-]+$"), "Use letters, numbers, - or _")
            local folder = (arg.ConfigFolder or "NeverZen") .. "/Themes"
            assert(type(getgenv().isfolder) == "function" and type(getgenv().makefolder) == "function", "File storage unavailable")
            if not getgenv().isfolder(arg.ConfigFolder or "NeverZen") then getgenv().makefolder(arg.ConfigFolder or "NeverZen") end
            if not getgenv().isfolder(folder) then getgenv().makefolder(folder) end
            return folder .. "/" .. name .. ".theme"
        end
        customActions:AddButton("Save", "save", function()
            local ok, err = pcall(function() assert(type(getgenv().writefile) == "function", "File storage unavailable"); getgenv().writefile(customPath(), encodeTheme()) end)
            themeMessage(ok and "Preset saved" or ("Save failed: " .. tostring(err)))
        end)
        customActions:AddButton("Load", "folder-open", function()
            local ok, result = pcall(function() assert(type(getgenv().readfile) == "function", "File storage unavailable"); return decodeTheme(getgenv().readfile(customPath())) end)
            if ok then Window:SetTheme(result); themeMessage("Preset loaded") else themeMessage("Load failed: " .. tostring(result)) end
        end)
        local resetCustomDeadline = 0
        themeTools:AddLabel("Reset Colors"):AddButton("Reset", "refresh-ccw", function()
            if os.clock() > resetCustomDeadline then resetCustomDeadline = os.clock() + 5; themeMessage("Press Reset again to confirm"); return end
            resetCustomDeadline = 0
            if Sealz.Flags.UITheme then Sealz.Flags.UITheme:SetValue("Dark") end
            themeMessage("Colors reset")
        end)
        local c = Color3.fromRGB
        local palettes = {
            Dark = {Accent = c(255,255,255), Text = c(255,255,255), Background = c(25,25,25), Controls = c(15,15,15), Border = c(47,47,47), Secondary = c(48,48,48), Highlight = c(158,158,158)},
            Graphite = {Accent = c(242,242,245), Text = c(242,242,245), Background = c(49,50,54), Controls = c(37,38,42), Border = c(78,80,86), Secondary = c(67,69,74), Highlight = c(174,176,184)},
            Slate = {
                Background = c(9,11,15), Sections = c(14,15,19), Controls = c(25,26,31),
                Border = c(38,40,47), Secondary = c(37,38,42), Accent = c(54,116,254),
                Text = c(244,244,246), DimText = c(221,222,226), Highlight = c(165,167,176),
            },
            Midnight = {Accent = c(224,233,255), Text = c(230,237,255), Background = c(16,21,34), Controls = c(10,15,27), Border = c(38,48,70), Secondary = c(29,37,56), Highlight = c(131,153,190)},
            Ocean = {Accent = c(177,226,244), Text = c(229,244,250), Background = c(18,32,39), Controls = c(12,24,31), Border = c(44,72,82), Secondary = c(31,52,61), Highlight = c(133,175,189)},
            Forest = {Accent = c(184,228,196), Text = c(235,246,236), Background = c(21,33,26), Controls = c(14,25,19), Border = c(48,73,54), Secondary = c(34,54,40), Highlight = c(142,177,151)},
            Plum = {Accent = c(225,199,241), Text = c(245,236,250), Background = c(32,23,38), Controls = c(23,15,29), Border = c(72,50,82), Secondary = c(50,36,59), Highlight = c(179,153,192)},
            Ember = {Accent = c(246,203,171), Text = c(250,239,227), Background = c(39,28,23), Controls = c(29,19,15), Border = c(82,57,45), Secondary = c(59,40,31), Highlight = c(190,157,137)},
            Rose = {Accent = c(245,199,210), Text = c(251,236,240), Background = c(39,23,30), Controls = c(29,15,21), Border = c(82,48,59), Secondary = c(59,33,42), Highlight = c(192,150,165)},
            Nord = {Accent = c(212,227,242), Text = c(235,242,249), Background = c(35,44,55), Controls = c(24,32,43), Border = c(65,82,98), Secondary = c(49,62,75), Highlight = c(156,179,197)},
        }
        palettes.Light = quickPalettes.Light
        local themeNames = {"Dark", "Graphite", "Slate", "Midnight", "Ocean", "Forest", "Plum", "Ember", "Rose", "Nord"}
        local themeRowHeight = 90
        local themeColumns = 3
        local themeRow = Instance.new("Frame")
        themeRow.Name = "ThemePresetRow"
        themeRow.LayoutOrder = 2
        themeRow.BackgroundTransparency = 1
        themeRow.BorderSizePixel = 0
        themeRow.Size = UDim2.new(1, -20, 0, math.ceil(#themeNames / themeColumns) * themeRowHeight)
        themeRow.ZIndex = math.max(32, themeSection.SectionFrame.ZIndex + 1)
        themeRow.Parent = themeSection.SectionFrame
        local themeButtons = {}
        local themeVisible = true
        local chosenTheme = "Dark"
        local themeControl = {}
        local function paintTheme(instant)
            for _, entry in ipairs(themeButtons) do
                local selected = entry.name == chosenTheme
                local shown = themeVisible
                local background = shown and (selected and 0.05 or (entry.hovered and 0.12 or 0.16)) or 1
                local border = shown and (selected and 0.12 or (entry.hovered and 0.55 or 0.82)) or 1
                local color = selected and palettes[entry.name].Secondary or palettes[entry.name].Controls
                local function apply(object, values)
                    if instant then
                        for key, value in pairs(values) do object[key] = value end
                    else
                        Sealz:Tween(object, Twnf, values)
                    end
                end
                apply(entry.button, {BackgroundColor3 = color, BackgroundTransparency = background})
                apply(entry.stroke, {Color = selected and palettes[entry.name].Accent or Color3.fromRGB(165, 165, 165), Transparency = border})
                apply(entry.label, {TextTransparency = shown and (selected and 0 or 0.16) or 1})
                apply(entry.swatch, {BackgroundTransparency = shown and 0 or 1})
                apply(entry.swatchStroke, {Transparency = shown and 0.65 or 1})
                apply(entry.miniPanel, {BackgroundTransparency = shown and 0 or 1})
                apply(entry.miniBar, {BackgroundTransparency = shown and 0.12 or 1})
                apply(entry.miniAccent, {BackgroundTransparency = shown and 0 or 1})
                apply(entry.marker, {BackgroundTransparency = shown and selected and 0 or 1})
            end
        end
        function themeControl:GetValue() return chosenTheme end
        function themeControl:SetValue(value)
            if not palettes[value] then value = "Dark" end
            chosenTheme = value
            Window:SetTheme(palettes[value])
            if themeVisible then paintTheme(false) end
        end
        function themeControl:SetVisible(visible, instant)
            themeVisible = visible == true
            for _, entry in ipairs(themeButtons) do
                entry.button.Active = themeVisible
                if not themeVisible then entry.hovered = false end
            end
            paintTheme(instant)
        end
        for index, name in ipairs(themeNames) do
            local palette = palettes[name]
            local button = Instance.new("TextButton")
            button.Name = "ThemePresetButton"
            button.BackgroundColor3 = palette.Controls
            button.BackgroundTransparency = 1
            button.BorderSizePixel = 0
            button.AutoButtonColor = false
            button.Text = ""
            button.Position = UDim2.new(((index - 1) % themeColumns) / themeColumns, 4, 0, math.floor((index - 1) / themeColumns) * themeRowHeight + 4)
            button.Size = UDim2.new(1 / themeColumns, -8, 0, themeRowHeight - 8)
            button.ZIndex = themeRow.ZIndex + 1
            button.Parent = themeRow
            NeverZenHoverMotion(button, button, "theme")
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(0, 7)
            corner.Parent = button
            local stroke = Instance.new("UIStroke")
            stroke.Name = "ThemeSelectorStroke"
            stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            stroke.Color = palette.Accent
            stroke.Transparency = 1
            stroke.Parent = button
            local swatch = Instance.new("Frame")
            swatch.Name = "PalettePreview"
            swatch.Position = UDim2.fromOffset(7, 7)
            swatch.Size = UDim2.new(1, -14, 1, -35)
            swatch.BackgroundColor3 = palette.Background
            swatch.BackgroundTransparency = 1
            swatch.BorderSizePixel = 0
            swatch.ZIndex = button.ZIndex + 1
            swatch.Parent = button
            local swatchCorner = Instance.new("UICorner")
            swatchCorner.CornerRadius = UDim.new(0, 4)
            swatchCorner.Parent = swatch
            local swatchStroke = Instance.new("UIStroke")
            swatchStroke.Color = palette.Accent
            swatchStroke.Transparency = 1
            swatchStroke.Parent = swatch
            local miniPanel = Instance.new("Frame")
            miniPanel.Position = UDim2.fromOffset(4, 4)
            miniPanel.Size = UDim2.new(0.25, -4, 1, -8)
            miniPanel.BorderSizePixel = 0
            miniPanel.BackgroundColor3 = palette.Secondary
            miniPanel.BackgroundTransparency = 1
            miniPanel.ZIndex = swatch.ZIndex + 1
            miniPanel.Parent = swatch
            local miniBar = Instance.new("Frame")
            miniBar.Position = UDim2.new(0.25, 5, 0, 8)
            miniBar.Size = UDim2.new(0.50, -5, 0, 3)
            miniBar.BorderSizePixel = 0
            miniBar.BackgroundColor3 = palette.Highlight
            miniBar.BackgroundTransparency = 1
            miniBar.ZIndex = swatch.ZIndex + 1
            miniBar.Parent = swatch
            local miniAccent = Instance.new("Frame")
            miniAccent.Position = UDim2.new(0.25, 5, 0, 17)
            miniAccent.Size = UDim2.new(0.32, 0, 0, 3)
            miniAccent.BorderSizePixel = 0
            miniAccent.BackgroundColor3 = palette.Accent
            miniAccent.BackgroundTransparency = 1
            miniAccent.ZIndex = swatch.ZIndex + 1
            miniAccent.Parent = swatch
            local label = Instance.new("TextLabel")
            label.Name = "ThemePresetLabel"
            label.BackgroundTransparency = 1
            label.Position = UDim2.new(0, 9, 1, -27)
            label.Size = UDim2.new(1, -27, 0, 24)
            label.FontFace = Sealz.BoldFont
            label.Text = name
            label.TextSize = 13
            label.TextColor3 = Color3.fromRGB(242, 242, 242)
            label.TextTransparency = 1
            label.TextXAlignment = Enum.TextXAlignment.Left
            label.TextTruncate = Enum.TextTruncate.AtEnd
            label.ZIndex = button.ZIndex + 1
            label.Parent = button
            local marker = Instance.new("Frame")
            marker.Name = "SelectedMarker"
            marker.AnchorPoint = Vector2.new(1, 0.5)
            marker.Position = UDim2.new(1, -10, 1, -15)
            marker.Size = UDim2.fromOffset(5, 5)
            marker.BorderSizePixel = 0
            marker.BackgroundColor3 = palette.Accent
            marker.BackgroundTransparency = 1
            marker.ZIndex = button.ZIndex + 1
            marker.Parent = button
            local markerCorner = Instance.new("UICorner")
            markerCorner.CornerRadius = UDim.new(1, 0)
            markerCorner.Parent = marker
            local entry = {name = name, button = button, stroke = stroke, swatch = swatch, swatchStroke = swatchStroke, miniPanel = miniPanel, miniBar = miniBar, miniAccent = miniAccent, label = label, marker = marker, hovered = false}
            table.insert(themeButtons, entry)
            button.Activated:Connect(function() if themeVisible then themeControl:SetValue(name) end end)
        end
        local function updateThemeVisibility()
            themeControl:SetVisible(themesPage.Signal:Get() and Window.Signal:Get())
        end
        themeControl:SetVisible(themesPage.Signal:Get() and Window.Signal:Get(), true)
        themesPage.Signal:Connect(updateThemeVisibility)
        Window.Signal:Connect(updateThemeVisibility)
        Sealz.Flags.UITheme = themeControl
        Window.QuickThemeControl = themeControl
        resetTheme = function() themeControl:SetValue("Dark") end
        Window.AutoSettingsFirst = true
    end
    SealzUI.Destroying:Connect(function()
        if Window.InputSignal then Window.InputSignal:Disconnect() end
        if Window.Loop then pcall(task.cancel, Window.Loop) end
    end)
	return Window;
end;
function Sealz:NotifyStatus(title, content)
    if not self.StatusNotifications then return end
    pcall(function()
        self:Notification().new({Title = tostring(title), Content = tostring(content), Duration = self.StatusNotificationDuration})
    end)
end
function Sealz:CreateSectionHandler(Frame , Signal, OwnerWindow)
	local Menu = {};
	function Menu:AddConfig(path: string)
		if not getgenv().isfolder(path) then
			getgenv().makefolder(path);
		end;
		local Config_directory = path..'/Configs';
		local autoloadFile = path..'/autoload';
        local function validConfigName(name)
            return type(name) == 'string' and name ~= '' and name ~= '.' and name ~= '..' and not name:find('[\\/:]') and not name:find('%c')
        end;
		if not getgenv().isfolder(Config_directory) then
			getgenv().makefolder(Config_directory);
		end;
		local Section = Menu:AddSection({
			Title = "Configuration",
			Icon = "gear"
		});
		local ListConfig = function()
			local d = {};
			for i,v in next , getgenv().listfiles(Config_directory) do
				local name = v:match("([^\\/]+)$");
				table.insert(d,name)
			end;
			return d;
		end;
        local Current = ListConfig();
        table.sort(Current)
		local SelectedConfig , NameConfig = Current[1] or "", "";
		local GetCurrentValue = function()
			local d = {};
			for i,v in next , Sealz.Flags do
				local data,extra = v:GetValue();
				if typeof(data) == "Color3" then
					d[i] = {
						_t = "Color3",
						_v = {
							r = data.R,
							g = data.G,
							b = data.B
						}
					};
				elseif typeof(data) == "EnumItem" then
					local EnumItem = tostring(data.EnumType);
					local EnumValue = tostring(data.Name);
					d[i] = {
						_t = "Enum",
                        _ez = extra,
						_v = {
							i = EnumItem,
							v = EnumValue
						}
					};
				elseif typeof(data) == "UDim2" then
					d[i] = {
						_t = "UDim2",
						_v = {
							xs = data.X.Scale,
							xo = data.X.Offset,
							ys = data.Y.Scale,
							yo = data.Y.Offset
						}
					};
				else
					d[i] = {
						_t = typeof(data),
						_v = data,
						_ez = extra
					}
				end;
			end;
			return d;
		end;
		local format_todata = function(data)
			if data._t == "Color3" then
				return Color3.new(data._v.r,data._v.g,data._v.b);
			elseif data._t == "Enum" then
                assert(type(data._v) == "table" and type(data._v.i) == "string" and type(data._v.v) == "string", "Invalid enum")
                local enumName = data._v.i:match("^Enum%.(.+)$") or data._v.i
                local enumType = Enum[enumName]
                assert(enumType, "Unknown enum type: " .. enumName)
                local item = enumType[data._v.v]
                assert(item, "Unknown enum value: " .. data._v.v)
                return item, data._ez;
			elseif data._t == "UDim2" then
				return UDim2.new(data._v.xs,data._v.xo,data._v.ys,data._v.yo);
			else
				return data._v , data._ez;
			end;
		end
		local list = Section:AddLabel("Config List"):AddDropdown({
			Default = Current[1] or "Default",
			Values = Current,
			Callback = function(v: string)
				SelectedConfig = v;
			end,
		});
        task.spawn(function()
            local previous = table.concat(Current, "\0")
            while Sealz.ScreenGui.Parent do
                task.wait(5)
                local ok, data = pcall(ListConfig)
                if ok then
                    table.sort(data)
                    local signature = table.concat(data, "\0")
                    if signature ~= previous then
                        previous = signature
                        list:SetValues(data)
                    end
                end
            end
        end)
        local load_from_data = function(content)
            local decoded = HttpService:JSONDecode(Sealz.Base64.Decode(content))
            assert(type(decoded) == "table", "Invalid config data")
            local tasks, missing = {}, 0
            local priority = {UITheme = 1, TabPanelPosition = 3, SubTabPanelPosition = 4, ESPPreviewPosition = 5}
            for flag, entry in pairs(decoded) do
                if flag ~= "__info" then
                    local control = Sealz.Flags[flag]
                    if control then
                        local kind = control.NeverZenConfigKind
                        local order = priority[flag] or (kind == "keybind" and 20 or (kind == "toggle" and 40 or 30))
                        table.insert(tasks, {flag = flag, entry = entry, control = control, order = order})
                    else
                        missing += 1
                    end
                end
            end
            table.sort(tasks, function(a, b)
                if a.order ~= b.order then return a.order < b.order end
                return tostring(a.flag) < tostring(b.flag)
            end)
            local failed, applied, firstError = 0, 0, nil
            for _, item in ipairs(tasks) do
                local previousAnimations = Sealz.InterfaceAnimations
                if item.flag == "UITheme" then Sealz.InterfaceAnimations = false end
                local ok, err = pcall(function()
                    assert(type(item.entry) == "table" and type(item.entry._t) == "string", "Invalid entry")
                    local value, extra = format_todata(item.entry)
                    local kind = item.control.NeverZenConfigKind
                    if kind == "toggle" then assert(type(value) == "boolean", "Expected boolean") end
                    if kind == "slider" then assert(type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge, "Expected finite number") end
                    if kind == "color" then assert(typeof(value) == "Color3", "Expected color") end
                    if kind == "input" then assert(type(value) == "string" or type(value) == "number", "Expected text or number") end
                    if kind == "toggle" then
                        item.control:SetValue(value, true, item.flag)
                    else
                        item.control:SetValue(value, extra)
                    end
                end)
                if item.flag == "UITheme" then Sealz.InterfaceAnimations = previousAnimations end
                if ok then applied += 1 else
                    failed += 1
                    if not firstError then firstError = tostring(item.flag) .. ": " .. tostring(err) end
                end
            end
            if failed > 0 then error("Could not apply " .. tostring(failed) .. " value(s). " .. tostring(firstError)) end
            if applied == 0 then error("No matching settings found in this config") end
            return applied, missing
        end;
        local function showStatus(text)
            pcall(function()
                Sealz:Notification().new({
                    Title = "Configuration",
                    Content = tostring(text),
                    Duration = Sealz.StatusNotificationDuration,
                })
            end)
        end
        local function readAutoload()
            if getgenv().isfile(autoloadFile) then
                local name = getgenv().readfile(autoloadFile)
                if validConfigName(name) then return name end
            end
            return nil
        end
        local autoStatus = Section:AddLabel("Auto load: off")
        local function updateAutoStatus()
            local name = readAutoload()
            autoStatus:SetText(name and ("Auto load: " .. name) or "Auto load: off")
        end
        local function selectedPath()
            if validConfigName(SelectedConfig) then
                local file = Config_directory .. '/' .. SelectedConfig
                if getgenv().isfile(file) then return file end
            end
            showStatus("Select a config first")
            return nil
        end
        local actions = Section:AddLabel("Actions")
        actions:AddButton("Load", "folder-open", function()
            local file = selectedPath()
            if not file then return end
            local ok, applied, missing = pcall(function() return load_from_data(getgenv().readfile(file)) end)
            if ok then
                showStatus("Loaded: " .. SelectedConfig .. " (" .. tostring(applied) .. " settings" .. (missing > 0 and ", " .. tostring(missing) .. " not found" or "") .. ")")
            else showStatus("Load failed: " .. tostring(applied)) end
        end)
        actions:AddButton("Save", "save", function()
            local file = selectedPath()
            if not file then return end
            local ok, err = pcall(function()
                local current = GetCurrentValue()
                current.__info = { timestamp = tick(), name = SelectedConfig, overwrite = true }
                getgenv().writefile(file, Sealz.Base64.Encode(HttpService:JSONEncode(current)))
            end)
            if ok then showStatus("Saved: " .. SelectedConfig)
            else showStatus("Save failed"); do end end
        end)
        local transferInput = Section:AddLabel("Import code"):AddInput({Placeholder = "Paste config code", MaxWidth = 180})
        local transfer = Section:AddLabel("Transfer")
        transfer:AddButton("Copy", "copy", function()
            local file = selectedPath()
            if not file then return end
            local clipboard = setclipboard or toclipboard or (getgenv and (getgenv().setclipboard or getgenv().toclipboard))
            if type(clipboard) ~= "function" then showStatus("Clipboard unavailable"); return end
            local ok = pcall(function() clipboard(getgenv().readfile(file)) end)
            showStatus(ok and "Config copied" or "Copy failed")
        end)
        transfer:AddButton("Import", "download", function()
            local transferText = tostring(transferInput:GetValue() or "")
            local ok = pcall(function()
                local data = HttpService:JSONDecode(Sealz.Base64.Decode(transferText))
                assert(type(data) == "table")
                for key, entry in pairs(data) do
                    if key ~= "__info" then
                        assert(type(entry) == "table" and type(entry._t) == "string" and (entry._v ~= nil or entry._t == "nil"))
                        format_todata(entry)
                    end
                end
                load_from_data(transferText)
            end)
            showStatus(ok and "Imported to current settings" or "Invalid config code")
        end)
        local autoloadActions = Section:AddLabel("Auto load")
        autoloadActions:AddButton("Set", "check", function()
            if not selectedPath() then return end
            getgenv().writefile(autoloadFile, SelectedConfig)
            updateAutoStatus()
            showStatus("Auto load enabled")
        end)
        autoloadActions:AddButton("Off", "x", function()
            getgenv().writefile(autoloadFile, "")
            updateAutoStatus()
            showStatus("Auto load disabled")
        end)
        updateAutoStatus()
        local deleteName, deleteDeadline
        local deleteActions = Section:AddLabel("Delete")
        deleteActions:AddButton("Delete", "trash", function()
            local file = selectedPath()
            if not file then return end
            if deleteName ~= SelectedConfig or not deleteDeadline or os.clock() > deleteDeadline then
                deleteName, deleteDeadline = SelectedConfig, os.clock() + 5
                showStatus("Press Delete again to confirm")
                return
            end
            deleteName, deleteDeadline = nil, nil
            local deleteFile = getgenv().delfile or delfile
            if type(deleteFile) ~= "function" then
                showStatus("Delete unavailable")
                do end
                return
            end
            local deletedName = SelectedConfig
            local ok, err = pcall(deleteFile, file)
            if not ok or getgenv().isfile(file) then
                showStatus("Delete failed")
                do end
                return
            end
            if readAutoload() == deletedName then getgenv().writefile(autoloadFile, "") end
            local values = ListConfig()
            list:SetValues(values)
            SelectedConfig = values[1] or ""
            list:SetValue(SelectedConfig ~= "" and SelectedConfig or "Default")
            if #values == 0 then SelectedConfig = "" end
            updateAutoStatus()
            showStatus("Deleted: " .. deletedName)
        end)
        Section:Separator()
        Section:AddLabel("New config"):AddInput({
            Placeholder = "Config name ...",
            Callback = function(value) NameConfig = value end,
        })
        Section:AddButton("Create config", "folder", function()
            if not validConfigName(NameConfig) then
                showStatus("Enter a valid name")
                return
            end
            local file = Config_directory .. '/' .. NameConfig
            if getgenv().isfile(file) then
                showStatus("Name already exists")
                return
            end
            local ok, err = pcall(function()
                local current = GetCurrentValue()
                current.__info = { timestamp = tick(), name = NameConfig }
                getgenv().writefile(file, Sealz.Base64.Encode(HttpService:JSONEncode(current)))
            end)
            if not ok then showStatus("Create failed"); do end; return end
            SelectedConfig = NameConfig
            list:SetValues(ListConfig())
            list:SetValue(NameConfig)
            showStatus("Created: " .. NameConfig)
        end)
        task.delay(2.5, function()
            local ok, err = pcall(function()
                local name = readAutoload()
                if not name then return end
                local configPath = Config_directory .. '/' .. name
                if not getgenv().isfile(configPath) then
                    do end
                    return
                end
                load_from_data(getgenv().readfile(configPath))
                list:SetValues(ListConfig())
                list:SetValue(name)
                SelectedConfig = name
            end)
            if not ok then do end end
        end)
	end;
	function Menu:AddSection(arg: {Title: string, Icon: string})
		arg = Sealz:Format(arg,{
			Title = "Section",
			Icon = ""
		});
		local Sect = {};
		local SectionFrame = Instance.new("Frame")
		local HeadFrame = Instance.new("Frame")
		local Label = Instance.new("TextLabel")
		local UIGradient = Instance.new("UIGradient")
		local Icon = Instance.new("TextLabel")
		local UIGradient_2 = Instance.new("UIGradient")
		local Line = Instance.new("Frame")
		local UIStroke = Instance.new("UIStroke")
		local UIShadow = Instance.new("UIShadow")
		local UICorner = Instance.new("UICorner")
		local UIListLayout = Instance.new("UIListLayout")
		SectionFrame.Name = "SectionFrame"
		SectionFrame.Parent = Frame
		SectionFrame.BackgroundColor3 = Sealz.Theme.Background
		SectionFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		SectionFrame.BorderSizePixel = 0
		SectionFrame.ClipsDescendants = true
		SectionFrame.Size = UDim2.new(1, 0, 0, 0)
		SectionFrame.ZIndex = Frame.ZIndex + 8
		SectionFrame.BackgroundTransparency = 0.05
        if OwnerWindow then table.insert(OwnerWindow.SectionFrames, SectionFrame) end
		HeadFrame.Name = "HeadFrame"
		HeadFrame.Parent = SectionFrame
		HeadFrame.BackgroundColor3 = Sealz.Theme.AccentColor
		HeadFrame.BackgroundTransparency = 1.000
		HeadFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
		HeadFrame.BorderSizePixel = 0
		HeadFrame.Size = UDim2.new(1, 0, 0, 30)
		HeadFrame.ZIndex = Frame.ZIndex + 15
		Label.RichText = true;
		Label.Name = "Label"
		Label.Parent = HeadFrame
		Label.AnchorPoint = Vector2.new(0, 0.5)
		Label.BackgroundColor3 = Sealz.Theme.AccentColor
		Label.BackgroundTransparency = 1.000
		Label.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Label.BorderSizePixel = 0
		Label.Position = UDim2.new(0, 12, 0.5, 0)
		Label.Size = UDim2.new(1, -48, 0, 25)
        Label.TextTruncate = Enum.TextTruncate.AtEnd
		Label.ZIndex = math.max(Frame.ZIndex + 16, 32)
		Label.FontFace = Sealz.BoldFont
		Label.Text = arg.Title
        if OwnerWindow then
            table.insert(OwnerWindow.SearchRows, {frame = SectionFrame, label = Label})
            if OwnerWindow.SearchText ~= "" then task.defer(function() OwnerWindow:SetSearch(OwnerWindow.SearchText) end) end
        end
		Label.TextColor3 = Sealz.Theme.White
		Label.TextSize = 14.000
		Label.TextXAlignment = Enum.TextXAlignment.Left
		UIGradient.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
		UIGradient.Rotation = 90
		UIGradient.Parent = Label
        UIGradient.Enabled = false
		Icon.Name = "Icon"
		Icon.Parent = HeadFrame
		Icon.AnchorPoint = Vector2.new(1, 0.5)
		Icon.BackgroundColor3 = Sealz.Theme.AccentColor
		Icon.BackgroundTransparency = 1.000
		Icon.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Icon.BorderSizePixel = 0
		Icon.Position = UDim2.new(1, -10, 0.5, 0)
		Icon.Size = UDim2.new(0, 25, 0, 25)
		Icon.ZIndex = math.max(Frame.ZIndex + 16, 32)
		Icon.FontFace = Sealz.IconFont
		Icon.Text = arg.Icon
		Icon.TextColor3 = Sealz.Theme.White
		Icon.TextSize = 14.000
		Icon.RichText = true;
		Icon.TextWrapped = true
        if arg.Icon == "palette" then
            Icon.Text = ""
            local paletteIcon = Instance.new("ImageLabel")
            paletteIcon.Name = "PaletteIcon"
            paletteIcon.BackgroundTransparency = 1
            paletteIcon.AnchorPoint = Vector2.new(0.5, 0.5)
            paletteIcon.Position = UDim2.fromScale(0.5, 0.5)
            paletteIcon.Size = UDim2.fromOffset(16, 16)
            paletteIcon.ZIndex = Icon.ZIndex
            paletteIcon.Image = "rbxassetid://10734910430"
            paletteIcon.ImageColor3 = Sealz.Theme.White
            paletteIcon.ImageTransparency = Icon.TextTransparency
            paletteIcon.Parent = Icon
            Icon:GetPropertyChangedSignal("TextTransparency"):Connect(function()
                paletteIcon.ImageTransparency = Icon.TextTransparency
            end)
        elseif type(arg.Icon) == "string" and NeverZenIconAtlas[NeverZenIconAliases[arg.Icon] or arg.Icon] then
            Icon.Text = ""
            local sectionIcon = Instance.new("ImageLabel")
            sectionIcon.Name = "SectionIconImage"
            sectionIcon.BackgroundTransparency = 1
            sectionIcon.AnchorPoint = Vector2.new(0.5, 0.5)
            sectionIcon.Position = UDim2.fromScale(0.5, 0.5)
            sectionIcon.Size = UDim2.fromOffset(14, 14)
            sectionIcon.ZIndex = Icon.ZIndex
            sectionIcon.ImageColor3 = Sealz.Theme.White
            sectionIcon.ImageTransparency = Icon.TextTransparency
            setNeverZenIcon(sectionIcon, arg.Icon)
            sectionIcon.Parent = Icon
            Icon:GetPropertyChangedSignal("TextTransparency"):Connect(function()
                sectionIcon.ImageTransparency = Icon.TextTransparency
            end)
        end
		UIGradient_2.Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Sealz.Theme.AccentColor), ColorSequenceKeypoint.new(1.00, Sealz.Theme.Highlight)}
		UIGradient_2.Rotation = 90
		UIGradient_2.Parent = Icon
        UIGradient_2.Enabled = false
		Line.Name = "Line"
		Line.Parent = SectionFrame
		Line.BackgroundColor3 = Sealz.Theme.Stroke
		Line.BorderColor3 = Color3.fromRGB(0, 0, 0)
		Line.BorderSizePixel = 0
		Line.Size = UDim2.new(1, -24, 0, 1)
		Line.ZIndex = Frame.ZIndex + 9
		UIStroke.Color = Sealz.Theme.Stroke
		UIStroke.Parent = SectionFrame
		UIShadow.BlurRadius = UDim.new(0, 20)
		UIShadow.Transparency = 0.500
		UIShadow.Parent = SectionFrame
		UICorner.Parent = SectionFrame
		UIListLayout.Parent = SectionFrame
		UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
        UIListLayout.Padding = UDim.new(0, 2)
		UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			Sealz:Tween(SectionFrame,Twnf,{
				Size = UDim2.new(1, 0, 0, UIListLayout.AbsoluteContentSize.Y + 8)
			})
		end);
		local Onload = function(value)
			Sealz:Tween(SectionFrame,Twnf,{
				BackgroundTransparency = value and (OwnerWindow and OwnerWindow.GetSectionTransparency and OwnerWindow:GetSectionTransparency() or 0.05) or 1
			})
			Sealz:Tween(Label,Twnf,{
				TextTransparency = value and 0 or 1
			})
			Sealz:Tween(Icon,Twnf,{
				TextTransparency = value and 0 or 1
			})
			Sealz:Tween(Line,Twnf,{
				BackgroundTransparency = value and 0.72 or 1
			})
			Sealz:Tween(UIStroke,Twnf,{
                Transparency = value and (OwnerWindow and OwnerWindow.GetSectionBorderTransparency and OwnerWindow:GetSectionBorderTransparency() or 0) or 1
			})
			Sealz:Tween(UIShadow,Twnf,{
				Transparency = value and 0.9 or 1
			})
		end;
		Signal:Connect(Onload);
		Onload(Signal:Get());
		local BlockHandle = Sealz:CreateBlockHandler(SectionFrame , Signal, OwnerWindow);
		BlockHandle.root = Sect;
        BlockHandle.SectionFrame = SectionFrame
		return BlockHandle;
	end;
	return Menu;
end
function Sealz:Watermark()
    local Watermark = {IsVisible = true}
    local watermarkTransparency = 0
    local signal = CreateSignal(true)
    local items = {}
    local root = Instance.new("Frame")
    root.Name = "WatermarkFrame"
    root.Visible = not Sealz.StartupLoading
    Watermark.Root = root
    root.Active = true
    root.Parent = Sealz.ScreenGui
    root.AnchorPoint = Vector2.new(0.5, 0)
    root.Position = UDim2.new(0.5, 0, 0, 15)
    root.Size = UDim2.fromOffset(0, 30)
    root.BackgroundTransparency = 1
    root.BorderSizePixel = 0
    root.ZIndex = 525
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0, 6)
    layout.Parent = root
    local stats = Instance.new("Frame")
    stats.Name = "WatermarkStats"
    stats.LayoutOrder = 1
    stats.Size = UDim2.fromOffset(0, 30)
    stats.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    stats.BackgroundTransparency = 1
    stats.BorderSizePixel = 0
    stats.ClipsDescendants = true
    stats.Visible = false
    stats.ZIndex = 525
    stats.Parent = root
    local statsCorner = Instance.new("UICorner")
    statsCorner.CornerRadius = UDim.new(1, 0)
    statsCorner.Parent = stats
    local statsGradient = Instance.new("UIGradient")
    statsGradient.Name = "WatermarkGlassGradient"
    statsGradient.Rotation = 90
    statsGradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185))
    statsGradient.Parent = stats
    local statsShadow = Instance.new("UIShadow")
    statsShadow.BlurRadius = UDim.new(0, 20)
    statsShadow.Transparency = 0.85
    statsShadow.Parent = stats
    local statsContent = Instance.new("Frame")
    statsContent.Name = "WatermarkStatsContent"
    statsContent.BackgroundTransparency = 1
    statsContent.Size = UDim2.fromScale(1, 1)
    statsContent.ZIndex = 526
    statsContent.Parent = stats
    local statsLayout = Instance.new("UIListLayout")
    statsLayout.FillDirection = Enum.FillDirection.Horizontal
    statsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    statsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    statsLayout.SortOrder = Enum.SortOrder.LayoutOrder
    statsLayout.Parent = statsContent
    -- Separate groups on either side keep the Avernus badge outside the stats pill.
    local statsAfter = stats:Clone()
    statsAfter.Name = "WatermarkStatsAfter"
    statsAfter.LayoutOrder = 2
    statsAfter.Parent = root
    local afterContent = statsAfter:FindFirstChild("WatermarkStatsContent")
    local afterLayout = afterContent:FindFirstChildOfClass("UIListLayout")
    local afterShadow = statsAfter:FindFirstChildOfClass("UIShadow")
    local badge, badgeShadow
    local decorations = {}
    local hovered = {}
    local updateContainers
    local function decorateGlass(frame)
        local outline = Instance.new("UIStroke")
        outline.Name = "GlassOutline"
        outline.Color = Color3.fromRGB(8, 8, 8)
        outline.Thickness = 0.75
        outline.Transparency = 1
        outline.Parent = frame
        local inner = Instance.new("Frame")
        inner.Name = "GlassInnerBorder"
        inner.BackgroundTransparency = 1
        inner.BorderSizePixel = 0
        inner.Position = UDim2.fromOffset(1, 1)
        inner.Size = UDim2.new(1, -2, 1, -2)
        inner.ZIndex = frame.ZIndex + 1
        inner.Parent = frame
        local innerCorner = Instance.new("UICorner")
        innerCorner.CornerRadius = UDim.new(1, 0)
        innerCorner.Parent = inner
        local innerOutline = Instance.new("UIStroke")
        innerOutline.Name = "GlassInnerOutline"
        innerOutline.Color = Color3.fromRGB(220, 220, 220)
        innerOutline.Thickness = 0.75
        innerOutline.Transparency = 1
        innerOutline.Parent = inner
        decorations[frame] = {outline = outline, innerOutline = innerOutline}
    end
    decorateGlass(stats)
    decorateGlass(statsAfter)
    local addWatermarkGlass
    do
        local Lighting = game:GetService("Lighting")
        local WHITE = Color3.new(1, 1, 1)
        local Library = {Gui = Sealz.ScreenGui, Settings = {Blur = true}, Unloaded = false}
        local Blur = {}
        local cleanup, tracked = {}, {}
        local Util = {}
        function Util.track(connection) table.insert(tracked, connection); return connection end
        function Util.onCleanup(callback) table.insert(cleanup, callback) end
        function Util.hash(value) return value end
        local function new(class, props)
            local object = Instance.new(class)
            local parent = props.Parent
            for key, value in pairs(props) do
                if key ~= "Parent" then object[key] = value end
            end
            object.Parent = parent
            return object
        end
local camera = workspace.CurrentCamera
local blurFolder, dof
local NEAR_LIMIT = 1.6
local INTERIOR_DEPTH = 1.15
local RINGS = {
	{ frac = 0.45, min = 6, max = 16, depth = 1.05 },
	{ frac = 0.2, min = 4.5, max = 7, depth = 0.95 },
}
local TILT_X, TILT_Y = math.rad(31), math.rad(40)
local SPOT_MARGIN = math.rad(24)
local THIN = 0.001
local INSET = 0.5
local GLASS_T = 0.995
local BLEED_FRAC = 0.014
local ROT90 = CFrame.Angles(0, math.rad(90), 0)
Blur.regions = {}
local tiltX, tiltY = 0, 0
function Blur.attach()
	camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if not blurFolder then
		blurFolder = new("Folder", { Name = "LiquidGlassBlur" })
	end
	blurFolder.Parent = camera
	if not dof or not dof.Parent then
		dof = new("DepthOfFieldEffect", {
			Name = "LiquidGlassDOF",
			FarIntensity = 0,
			FocusDistance = 51.6,
			InFocusRadius = 50,
			NearIntensity = 1,
			Enabled = false,
		})
	end
	dof.Parent = camera
end
Blur.attach()
Util.track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(Blur.attach))
local function glassPart(shape)
	return new("Part", {
		Name = "Glass",
		Shape = shape,
		Material = Enum.Material.Glass,
		Transparency = 1,
		Color = WHITE,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Size = Vector3.new(THIN, THIN, THIN),
		Parent = blurFolder,
	})
end
local function shown(o)
	local gui = Library.Gui
	if not gui or not gui.Enabled then
		return false
	end
	while o and o ~= gui do
		if o:IsA("GuiObject") and not o.Visible then
			return false
		end
		o = o.Parent
	end
	return o == gui
end
local function cornerInset(py, h, r)
	local dy = 0
	if py < r then
		dy = r - py
	elseif py > h - r then
		dy = py - (h - r)
	end
	if dy <= 0 then
		return 0
	end
	return r - math.sqrt(math.max(r * r - dy * dy, 0))
end
local function bleed(depth, maxBleed)
	return maxBleed * math.clamp((NEAR_LIMIT - depth) / NEAR_LIMIT, 0, 1)
end
local function buildPrims(x0, y0, w0, h0, r0, interiorDepth, tilted, maxBleed, amount)
	local prims = {}
	local function rect(ax, ay, bx, by, depth)
		if bx - ax > 0.05 and by - ay > 0.05 then
			table.insert(prims, { "rect", (ax + bx) / 2, (ay + by) / 2, bx - ax, by - ay, 0, depth })
		end
	end
	local function shrink(e)
		e = math.min(e, math.min(w0, h0) / 2 - 1)
		return x0 + e, y0 + e, w0 - 2 * e, h0 - 2 * e, math.max(r0 - e, 0)
	end
	local function depthOf(d)
		return NEAR_LIMIT - (NEAR_LIMIT - d) * amount
	end
	local di = depthOf(interiorDepth)
	local x, y, w, h, r = shrink(bleed(di, maxBleed))
	if not tilted then
		rect(x, y + r, x + w, y + h - r, di)
		rect(x + r, y, x + w - r, y + h, di)
		if r > 0.5 then
			for _, c in ipairs({ { x + r, y + r }, { x + w - r, y + r }, { x + r, y + h - r }, { x + w - r, y + h - r } }) do
				table.insert(prims, { "cyl", c[1], c[2], 2 * r, 2 * r, 0, di })
			end
		end
	else
		local yy = 0
		while yy < h - 0.01 do
			local step = math.min((yy < r or yy >= h - r) and 3 or 24, h - yy)
			local ins = math.max(cornerInset(yy, h, r), cornerInset(yy + step, h, r))
			rect(x + ins, y + yy - 0.6, x + w - ins, y + yy + step + 0.6, di)
			yy += step
		end
	end
	for _, ring in ipairs(RINGS) do
		local d = depthOf(ring.depth)
		x, y, w, h, r = shrink(bleed(d, maxBleed))
		local t = math.min(math.clamp(r0 * ring.frac, ring.min, ring.max), math.min(w, h) / 2)
		rect(x + r, y, x + w - r, y + t, d)
		rect(x + r, y + h - t, x + w - r, y + h, d)
		rect(x, y + r, x + t, y + h - r, d)
		rect(x + w - t, y + r, x + w, y + h - r, d)
		if r > 0.5 then
			local ro, ri = r, math.max(r - t, 0)
			local n = math.clamp(math.ceil(r / 6), 3, 7)
			local da = (math.pi / 2) / n
			local hd = da / 2
			local outer = ro * (1 + math.cos(hd)) / 2
			local inner = ri * math.cos(hd)
			local radial = outer - inner
			local tangential = 2 * ro * math.sin(hd) + 0.8
			local mid = (outer + inner) / 2
			for _, c in ipairs({
				{ x + r, y + r, math.pi },
				{ x + w - r, y + r, math.pi * 1.5 },
				{ x + w - r, y + h - r, 0 },
				{ x + r, y + h - r, math.pi * 0.5 },
			}) do
				for j = 0, n - 1 do
					local am = c[3] + da * (j + 0.5)
					table.insert(prims, { "rect", c[1] + math.cos(am) * mid, c[2] + math.sin(am) * mid, tangential, radial, am + math.pi / 2, d })
				end
			end
		end
	end
	return prims
end
local function primToLocal(p, K, hx, hy)
	local kind, cx, cy, w, h, rot, depth = p[1], p[2], p[3], p[4], p[5], p[6], p[7]
	local P = Vector3.new((cx - hx) * K * depth, (hy - cy) * K * depth, -depth)
	if kind == "cyl" then
		return CFrame.new(P) * ROT90, Vector3.new(THIN, h * K * depth, h * K * depth)
	end
	local axisX = rot ~= 0 or w >= h
	local angle = axisX and tiltX or tiltY
	if angle == 0 then
		return CFrame.new(P) * CFrame.Angles(0, 0, -rot), Vector3.new(w * K * depth, h * K * depth, THIN)
	end
	local n = axisX and Vector3.new(0, -math.sin(angle), math.cos(angle)) or Vector3.new(math.sin(angle), 0, math.cos(angle))
	local nP = n:Dot(P)
	local c, s = math.cos(rot), math.sin(rot)
	local function onPlane(u, v)
		local sx = cx + u * w * c - v * h * s
		local sy = cy + u * w * s + v * h * c
		local d = Vector3.new((sx - hx) * K, (hy - sy) * K, -1)
		return d * (nP / n:Dot(d))
	end
	local l, rr, t, b = onPlane(-0.5, 0), onPlane(0.5, 0), onPlane(0, -0.5), onPlane(0, 0.5)
	local U, V = rr - l, b - t
	local X = U.Unit
	local Vp = V - X * V:Dot(X)
	return CFrame.fromMatrix((l + rr + t + b) / 4, X, -Vp.Unit), Vector3.new(U.Magnitude, Vp.Magnitude, THIN)
end
local function spotAngle(n, s, tanH, tanV)
	local v = s - n * (2 * s:Dot(n))
	if v.Z > -0.02 then
		return math.pi
	end
	local px, py = v.X / -v.Z, v.Y / -v.Z
	local d = Vector3.new(math.clamp(px, -tanH, tanH), math.clamp(py, -tanV, tanV), -1).Unit
	return math.acos(math.clamp(v.Unit:Dot(d), -1, 1))
end
local function chooseTilt(current, axisX, maxAngle, lights, tanH, tanV)
	local function worst(a)
		local n = axisX and Vector3.new(0, -math.sin(a), math.cos(a)) or Vector3.new(math.sin(a), 0, math.cos(a))
		local m = math.pi
		for _, s in ipairs(lights) do
			m = math.min(m, spotAngle(n, s, tanH, tanV))
		end
		return m
	end
	if worst(0) > SPOT_MARGIN + (current ~= 0 and math.rad(6) or 0) then
		return 0
	end
	if current ~= 0 and worst(current) > SPOT_MARGIN then
		return current
	end
	return worst(maxAngle) >= worst(-maxAngle) and maxAngle or -maxAngle
end
local function setVisible(rg, on)
	if rg.visible == on then
		return
	end
	rg.visible = on
	for _, part in ipairs(rg.used) do
		part.Transparency = on and GLASS_T or 1
	end
end
local function rebuild(rg, x, y, w, h, r, K, hx, hy, tilted, maxBleed)
	local prims = buildPrims(x + INSET, y + INSET, w - 2 * INSET, h - 2 * INSET, math.max(r - INSET, 0), rg.depth, tilted, maxBleed, rg.amount)
	local nb, nc = 0, 0
	local used, locals = {}, {}
	for i, p in ipairs(prims) do
		local part
		if p[1] == "cyl" then
			nc += 1
			part = rg.cyls[nc] or glassPart(Enum.PartType.Cylinder)
			rg.cyls[nc] = part
		else
			nb += 1
			part = rg.blocks[nb] or glassPart(Enum.PartType.Block)
			rg.blocks[nb] = part
		end
		local lcf, size = primToLocal(p, K, hx, hy)
		part.Size = size
		used[i], locals[i] = part, lcf
	end
	for j = nb + 1, #rg.blocks do
		rg.blocks[j].Transparency = 1
	end
	for j = nc + 1, #rg.cyls do
		rg.cyls[j].Transparency = 1
	end
	for _, part in ipairs(used) do
		part.Transparency = rg.visible and GLASS_T or 1
	end
	rg.used, rg.locals = used, locals
end
local Region = {}
Region.__index = Region
function Region:SetTarget(t, speed)
	self.target = t
	self.speed = speed or self.speed
end
function Region:Remove()
	if self.removed then
		return
	end
	self.removed = true
	local i = table.find(Blur.regions, self)
	if i then
		table.remove(Blur.regions, i)
	end
	for _, p in ipairs(self.blocks) do
		p:Destroy()
	end
	for _, p in ipairs(self.cyls) do
		p:Destroy()
	end
end
function Blur.add(frame, radius, o)
	o = o or {}
	local rg = setmetatable({
		frame = frame,
		radius = radius,
		depth = o.Depth or INTERIOR_DEPTH,
		amount = o.Instant == false and 0 or (o.Start or 1),
		target = 1,
		speed = o.Speed or 12,
		blocks = {},
		cyls = {},
		used = {},
		locals = {},
		visible = false,
	}, Region)
	table.insert(Blur.regions, rg)
	frame.Destroying:Connect(function()
		rg:Remove()
	end)
	return rg
end
local bulkParts, bulkCFrames = {}, {}
Blur.stats = { parts = 0 }
local function updateBlur(dt)
	if not camera or not camera.Parent then
		Blur.attach()
		if not camera then
			return
		end
	end
	local cf = camera.CFrame
	local vs = camera.ViewportSize
	local fov = math.rad(camera.FieldOfView)
	local tanV = math.tan(fov / 2)
	local tanH = tanV * vs.X / vs.Y
	local K = 2 * tanV / vs.Y
	local hx, hy = vs.X / 2, vs.Y / 2
	local lights = {}
	for _, dir in ipairs({ Lighting:GetSunDirection(), Lighting:GetMoonDirection() }) do
		if dir.Y > -0.15 then
			table.insert(lights, cf:VectorToObjectSpace(dir))
		end
	end
	tiltX = chooseTilt(tiltX, true, TILT_X, lights, tanH, tanV)
	tiltY = chooseTilt(tiltY, false, TILT_Y, lights, tanH, tanV)
	local tilted = tiltX ~= 0 or tiltY ~= 0
	local maxBleed = vs.Y * BLEED_FRAC
	table.clear(bulkParts)
	table.clear(bulkCFrames)
	local enabled = Library.Settings.Blur and not Library.Unloaded
	local origin = Library.Gui and Library.Gui.AbsolutePosition or Vector2.zero
	for _, rg in ipairs(Blur.regions) do
		if rg.amount ~= rg.target then
			rg.amount += (rg.target - rg.amount) * (1 - math.exp(-dt * rg.speed))
			if math.abs(rg.target - rg.amount) < 0.01 then
				rg.amount = rg.target
			end
		end
		if not enabled or not signal:Get() or (rg.frame == badge and (not items[1] or not items[1].IVisible)) or rg.frame.BackgroundTransparency >= 0.98 or rg.amount < 0.02 or not shown(rg.frame) then
			setVisible(rg, false)
			continue
		end
		local pos, size = rg.frame.AbsolutePosition - origin, rg.frame.AbsoluteSize
		if size.X < 2 or size.Y < 2 then
			setVisible(rg, false)
			continue
		end
		local base = rg.frame.Size.Y.Offset
		local scale = base > 0 and size.Y / base or 1
		local radius = type(rg.radius) == "function" and rg.radius() or rg.radius * scale
		local r = math.min(radius, size.X / 2, size.Y / 2)
		local key = string.format("%.2f|%.2f|%.2f|%.2f|%.2f|%.4f|%.4f|%.4f|%d|%d|%.2f", pos.X, pos.Y, size.X, size.Y, r, tiltX, tiltY, fov, vs.X, vs.Y, rg.amount)
		if key ~= rg.key then
			rg.key = key
			rebuild(rg, pos.X, pos.Y, size.X, size.Y, r, K, hx, hy, tilted, maxBleed)
		end
		setVisible(rg, true)
		for i, part in ipairs(rg.used) do
			bulkParts[#bulkParts + 1] = part
			bulkCFrames[#bulkCFrames + 1] = cf * rg.locals[i]
		end
	end
	Blur.stats.parts = #bulkParts
	if dof then
		dof.Enabled = #bulkParts > 0
	end
	if #bulkParts > 0 then
		workspace:BulkMoveTo(bulkParts, bulkCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end
local BIND_NAME = "LiquidGlassBlur_" .. Util.hash(tostring(os.clock()) .. tostring(math.random()))
local lastBlur = os.clock()
RunService:BindToRenderStep(BIND_NAME, Enum.RenderPriority.Camera.Value + 1, function()
	local now = os.clock()
	local dt = math.min(now - lastBlur, 0.1)
	lastBlur = now
	local ok, err = pcall(updateBlur, dt)
	if not ok then
	end
end)
Util.onCleanup(function()
	RunService:UnbindFromRenderStep(BIND_NAME)
	for _, rg in ipairs(table.clone(Blur.regions)) do
		rg:Remove()
	end
	if blurFolder then
		blurFolder:Destroy()
	end
	if dof then
		dof:Destroy()
	end
end)
        addWatermarkGlass = function(frame)
            return Blur.add(frame, function() return math.min(frame.AbsoluteSize.Y / 2, frame.AbsoluteSize.X / 2) end)
        end
        root.Destroying:Connect(function()
            Library.Unloaded = true
            for _, connection in ipairs(tracked) do connection:Disconnect() end
            for _, callback in ipairs(cleanup) do pcall(callback) end
        end)
    end
    addWatermarkGlass(stats)
    addWatermarkGlass(statsAfter)
    local function backgroundValue(frame)
        local base = 0.62
        return base + (1 - base) * watermarkTransparency
    end
    updateContainers = function()
        local visible = signal:Get()
        local badgeVisible = visible and items[1] and items[1].IVisible
        if badge and badge.Parent then
            Sealz:Tween(badge, Twnf, {BackgroundTransparency = badgeVisible and backgroundValue(badge) or 1})
            Sealz:Tween(badgeShadow, Twnf, {Transparency = badgeVisible and 0.70 or 1})
        end
        Sealz:Tween(stats, Twnf, {BackgroundTransparency = visible and backgroundValue(stats) or 1})
        Sealz:Tween(statsShadow, Twnf, {Transparency = visible and 0.70 or 1})
        Sealz:Tween(statsAfter, Twnf, {BackgroundTransparency = visible and backgroundValue(statsAfter) or 1})
        if afterShadow then Sealz:Tween(afterShadow, Twnf, {Transparency = visible and 0.70 or 1}) end
        for frame, detail in pairs(decorations) do
            local show = visible and (frame ~= badge or badgeVisible)
            local opacity = 1 - watermarkTransparency
            Sealz:Tween(detail.outline, Twnf, {Transparency = show and (1 - 0.55 * opacity) or 1})
            Sealz:Tween(detail.innerOutline, Twnf, {Transparency = show and (1 - 0.22 * opacity) or 1})
        end
    end
    local function updateStatsSize()
        for _, group in ipairs({{frame = stats, layout = statsLayout}, {frame = statsAfter, layout = afterLayout}}) do
            local width = group.layout.AbsoluteContentSize.X
            group.frame.Visible = width > 0
            local target = width > 0 and math.ceil(width) + 12 or 0
            if group.frame.Size.X.Offset ~= target then group.frame.Size = UDim2.fromOffset(target, 30) end
        end
    end
    local function updateRootSize()
        local width = layout.AbsoluteContentSize.X
        if root.Size.X.Offset ~= width then root.Size = UDim2.fromOffset(width, 30) end
    end
    statsLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateStatsSize)
    afterLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateStatsSize)
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateRootSize)
    signal:Connect(updateContainers)
    function Watermark:SetTransparency(value)
        watermarkTransparency = math.clamp(tonumber(value) or 0, 0, 0.75)
        updateContainers()
        return watermarkTransparency
    end
    function Watermark:SetVisible(value)
        value = value == true
        self.IsVisible = value
        if signal:Get() ~= value then signal:Fire(value) end
        if Sealz.UpdateWatermarkSettings then Sealz.UpdateWatermarkSettings() end
    end
    local watermarkDragTween
    function Watermark:SetPosition(pos)
        pos = tostring(pos or "middle"):lower()
        local anchor, position
        if pos == "left" then
            anchor, position = Vector2.new(0, 0), UDim2.new(0, 15, 0, 15)
        elseif pos == "right" then
            anchor, position = Vector2.new(1, 0), UDim2.new(1, -15, 0, 15)
        else
            anchor, position = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 15)
        end
        if watermarkDragTween then watermarkDragTween:Cancel() end
        watermarkDragTween = Sealz:Tween(root, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {AnchorPoint = anchor, Position = position})
    end
    local watermarkPreview = Instance.new("Frame")
    watermarkPreview.Name = "WatermarkDropPreview"
    watermarkPreview.AnchorPoint = Vector2.new(0.5, 0)
    watermarkPreview.BackgroundColor3 = Color3.new(1, 1, 1)
    watermarkPreview.BackgroundTransparency = 0.92
    watermarkPreview.BorderSizePixel = 0
    watermarkPreview.Visible = false
    watermarkPreview.ZIndex = 1900
    watermarkPreview.Parent = Sealz.ScreenGui
    local previewCorner = Instance.new("UICorner")
    previewCorner.CornerRadius = UDim.new(1, 0)
    previewCorner.Parent = watermarkPreview
    local previewStroke = Instance.new("UIStroke")
    previewStroke.Color = Color3.new(1, 1, 1)
    previewStroke.Transparency = 0.45
    previewStroke.Parent = watermarkPreview
    local watermarkDragging, watermarkTouch, watermarkStart, watermarkOrigin, watermarkCandidate = false, nil, nil, nil, nil
    local previewTween
    local function updateWatermarkPreview(point)
        local camera = workspace.CurrentCamera
        local viewport = camera and camera.ViewportSize or Vector2.new(1920, 1080)
        local width = root.AbsoluteSize.X
        local center = watermarkOrigin.X + (point.X - watermarkStart.X) + width / 2
        local left, middle, right = 15 + width / 2, viewport.X / 2, viewport.X - 15 - width / 2
        local choice, distance = "Left", math.abs(center - left)
        if math.abs(center - middle) < distance then choice, distance = "Middle", math.abs(center - middle) end
        if math.abs(center - right) < distance then choice = "Right" end
        local logicalWidth = root.Size.X.Offset
        local position = choice == "Left" and UDim2.new(0, 15 + logicalWidth / 2, 0, 15)
            or choice == "Right" and UDim2.new(1, -15 - logicalWidth / 2, 0, 15)
            or UDim2.new(0.5, 0, 0, 15)
        local size = UDim2.fromOffset(logicalWidth, root.Size.Y.Offset)
        if not watermarkPreview.Visible then
            watermarkPreview.Position, watermarkPreview.Size = position, size
            watermarkPreview.BackgroundTransparency, previewStroke.Transparency = 1, 1
            watermarkPreview.Visible = true
            Sealz:Tween(watermarkPreview, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {BackgroundTransparency = 0.92})
            Sealz:Tween(previewStroke, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Transparency = 0.45})
        elseif choice ~= watermarkCandidate or watermarkPreview.Size ~= size then
            if previewTween then previewTween:Cancel() end
            previewTween = Sealz:Tween(watermarkPreview, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Position = position, Size = size})
        end
        watermarkCandidate = choice
    end
    root.InputBegan:Connect(function(input)
        if not signal:Get() then return end
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        if watermarkDragTween then watermarkDragTween:Cancel(); watermarkDragTween = nil end
        watermarkDragging = true
        watermarkTouch = input.UserInputType == Enum.UserInputType.Touch and input or nil
        watermarkStart = Vector2.new(input.Position.X, input.Position.Y)
        watermarkOrigin = root.AbsolutePosition
        updateWatermarkPreview(watermarkStart)
    end)
    local watermarkMove = UserInputService.InputChanged:Connect(function(input)
        if not watermarkDragging or not signal:Get() then return end
        if (watermarkTouch and input ~= watermarkTouch) or (not watermarkTouch and input.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
        updateWatermarkPreview(Vector2.new(input.Position.X, input.Position.Y))
    end)
    local watermarkEnd = UserInputService.InputEnded:Connect(function(input)
        if not watermarkDragging then return end
        if (watermarkTouch and input ~= watermarkTouch) or (not watermarkTouch and input.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
        watermarkDragging, watermarkTouch = false, nil
        if previewTween then previewTween:Cancel(); previewTween = nil end
        watermarkPreview.Visible = false
        local choice = watermarkCandidate
        watermarkCandidate = nil
        if not choice then return end
        local control = Sealz.Flags.WatermarkPosition
        if control and control.SetValue then
            control:SetValue(choice)
        else
            Sealz.WatermarkPosition = choice
            Watermark:SetPosition(choice)
        end
    end)
    signal:Connect(function(visible)
        if not visible then
            watermarkDragging, watermarkTouch, watermarkCandidate = false, nil, nil
            watermarkPreview.Visible = false
        end
    end)
    root.Destroying:Connect(function()
        watermarkMove:Disconnect()
        watermarkEnd:Disconnect()
        watermarkPreview:Destroy()
    end)
    local watermarkOrderGeneration = 0
    local watermarkOrderMoves = {}
    local lastWatermarkOrder
    local function stopWatermarkOrderMoves()
        for object, info in pairs(watermarkOrderMoves) do
            if info.tween then info.tween:Cancel() end
            if object.Parent then object.Position = info.home end
            watermarkOrderMoves[object] = nil
        end
    end
    function Watermark:SetOrder(order)
        if type(order) ~= "table" then return end
        local signature = table.concat(order, "\0")
        local animate = lastWatermarkOrder ~= nil and lastWatermarkOrder ~= signature and signal:Get() and Sealz.InterfaceAnimations
        lastWatermarkOrder = signature
        watermarkOrderGeneration += 1
        local generation = watermarkOrderGeneration
        local before = {}
        if animate then
            for _, entry in ipairs(items) do
                for _, object in ipairs(entry.ItemFrame:GetChildren()) do
                    if object:IsA("GuiObject") and object.Visible then
                        local active = watermarkOrderMoves[object]
                        before[object] = {position = object.AbsolutePosition, home = active and active.home or object.Position}
                    end
                end
            end
        end
        stopWatermarkOrderMoves()
        local badgePosition = table.find(order, "Avernus") or 1
        stats.LayoutOrder = 0
        statsAfter.LayoutOrder = 2
        for _, entry in ipairs(items) do
            local index = table.find(order, entry.ItemKey) or (100 + entry.ItemIndex)
            if entry.ItemIndex == 1 then
                entry.ItemFrame.Parent = root
                entry.ItemFrame.LayoutOrder = 1
            else
                entry.ItemFrame.Parent = index < badgePosition and statsContent or afterContent
                entry.ItemFrame.LayoutOrder = index
            end
        end
        if animate then
            task.spawn(function()
                RunService.Heartbeat:Wait()
                if generation ~= watermarkOrderGeneration or not root.Parent then return end
                for object, previous in pairs(before) do
                    if object.Parent then
                        local delta = previous.position - object.AbsolutePosition
                        if delta.Magnitude > 1 then
                            object.Position = previous.home + UDim2.fromOffset(delta.X, delta.Y)
                            local tween = Sealz:Tween(object, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {Position = previous.home})
                            local info = {home = previous.home, tween = tween}
                            watermarkOrderMoves[object] = info
                            tween.Completed:Connect(function() if watermarkOrderMoves[object] == info then watermarkOrderMoves[object] = nil end end)
                        end
                    end
                end
            end)
        end
    end
    root.Destroying:Connect(function() watermarkOrderGeneration += 1; stopWatermarkOrderMoves() end)
    function Watermark:SetItems(selection)
        if type(selection) ~= "table" then return end
        for _, entry in ipairs(items) do
            if entry.ItemKey then entry:SetVisible(selection[entry.ItemKey] == true) end
        end
    end
    function Watermark.new(icon, content)
        local index = #items + 1
        local item = Instance.new("Frame")
        item.Name = index == 1 and "WatermarkBadge" or "WatermarkItemFrame"
        item.LayoutOrder = index == 1 and 0 or index
        item.Parent = index == 1 and root or statsContent
        item.Size = UDim2.new(0, 0, 1, 0)
        item.BackgroundColor3 = index == 1 and Color3.fromRGB(20, 20, 20) or Sealz.Theme.AccentColor
        item.BackgroundTransparency = 1
        item.BorderSizePixel = 0
        item.ClipsDescendants = true
        item.ZIndex = 526
        if index == 1 then
            badge = item
            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(1, 0)
            c.Parent = badge
            decorateGlass(badge)
            addWatermarkGlass(badge)
            local badgeGradient = Instance.new("UIGradient")
            badgeGradient.Name = "WatermarkGlassGradient"
            badgeGradient.Rotation = 90
            badgeGradient.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(185, 185, 185))
            badgeGradient.Parent = badge
            badgeShadow = Instance.new("UIShadow")
            badgeShadow.BlurRadius = UDim.new(0, 20)
            badgeShadow.Transparency = 0.85
            badgeShadow.Parent = badge
        end
        local hasIcon = icon ~= nil and icon ~= false and tostring(icon) ~= ""
        local textOffset = hasIcon and 28 or 10
        local label = Instance.new("TextLabel")
        label.Name = "Label"
        label.AnchorPoint = Vector2.new(0, 0.5)
        label.Position = UDim2.new(0, textOffset, 0.5, 0)
        label.Size = UDim2.new(1, -textOffset - (hasIcon and 0 or 10), 0, 22)
        label.BackgroundTransparency = 1
        label.FontFace = Sealz.BoldFont
        label.Text = tostring(content or "")
        label.TextColor3 = Sealz.Theme.White
        label.TextSize = 15
        if index == 1 and not hasIcon then
            local ok, font = pcall(function()
                local bodoni = Font.fromEnum(Enum.Font.Bodoni)
                return Font.new(bodoni.Family, Enum.FontWeight.Regular, Enum.FontStyle.Italic)
            end)
            if ok then label.FontFace = font end
            local loader = getcustomasset or getsynasset
            if type(loader) == "function" and type(writefile) == "function" then
                local fontOk, customFont = pcall(function()
                    local path = "NeverZen_CormorantGaramond_Italic.ttf"
                    writefile(path, Sealz.Base64.Decode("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AHsAewABAH0AfQADAH8AfwACAIAAgAADAIcAiAABAIoAigAGAJEAkQACAAAAAQAAAAoAxgFMAANERkxUABRjeXJsABRsYXRuABgALAAAACgABkFaRSAAOENSVCAASktBWiAAXE5MRCAAblRBVCAAgFRSSyAAkgAA//8ABQAAAAEAAgADAAoAAP//AAYAAAABAAIAAwAEAAoAAP//AAYAAAABAAIAAwAFAAoAAP//AAYAAAABAAIAAwAGAAoAAP//AAYAAAABAAIAAwAHAAoAAP//AAYAAAABAAIAAwAIAAoAAP//AAYAAAABAAIAAwAJAAoAC2NhbHQARGRub20ASmZyYWMAUGxpZ2EAVmxvY2wAXGxvY2wAYmxvY2wAaGxvY2wAbmxvY2wAdGxvY2wAem51bXIAgAAAAAEACQAAAAEABwAAAAEACAAAAAEACwAAAAEAAAAAAAEAAQAAAAEAAgAAAAEABQAAAAEAAwAAAAEABAAAAAEABgAMABoAGgAaABoAGgAuAFAAXgB2AOYBsgHGAAEAAAABAAgAAQAGAAEAAQABACgAAQAAAAEACAACAA4ABAAZABoAOwA8AAEABAAIAAkAKAAqAAEAAAABAAgAAQAUABQAAQAAAAEACAABAAYACgACAAEATwBYAAAABAAAAAEACAABAFwABAAOAC4ARABQAAMACAAQABgAcAADAH0AVwBuAAMAfQBTAG0AAwB9AFEAAgAGAA4AcQADAH0AVwBvAAMAfQBTAAEABAByAAMAfQBXAAEABABzAAMAfQBXAAEABABQAFIAVABWAAYAAAAHABQALgBIAGIAfACUALIAAwAAAAEAxgABABIAAQAAAAoAAQACABMANQADAAAAAQCsAAEAEgABAAAACgABAAIAGwAgAAMAAAABAJIAAQASAAEAAAAKAAEAAgAEACQAAwAAAAEAeAABABIAAQAAAAoAAQACAA4ALwADAAAAAQBeAAEAEgABAAAACgABAAEAFwADAAAAAQBGAAEAEgABAAAACgABAAQAFAAVADYANwADAAAAAQAoAAEAEgABAAAACgABAAIAHAAyAAEAAAABAAgAAQAGAA0AAQABABAABAAAAAEACAABAMIAAwAMAB4AsAACAAYADAAeAAIAEgAfAAIAJwAQACIAKgAyADoAQgBKAFIAWgBiAGgAbgB0AHoAgACGAIwAPgADACUAIQA/AAMAJQAlAEAAAwAlACcATQADACUAKABBAAMAJQAqAEIAAwAlACsATgADACUALABDAAMAJQA0AEgAAgAoAEkAAgAsAD0AAgAhAEwAAgAlAEQAAgAnAEUAAgAqAEYAAgArAEcAAgA0AAIABgAMAEoAAgAmAEsAAgA5AAEAAwASACUAJgAAAAEAAQAIAAIAAAAUAAIAAAAkAAJ3Z2h0AQsAAGl0YWwBAwABAAQAFAADAAAAAgENAZAAAAK8AAAAAQABAAABAwABAAA="))
                    local fontAsset = loader(path)
                    local familyPath = "NeverZen_CormorantGaramond.family.json"
                    local familyJson = game:GetService("HttpService"):JSONEncode({
                        name = "Cormorant Garamond",
                        faces = {{name = "Regular Italic", weight = 400, style = "Italic", assetId = fontAsset}},
                    })
                    writefile(familyPath, familyJson)
                    return Font.new(loader(familyPath), Enum.FontWeight.Regular, Enum.FontStyle.Italic)
                end)
                if fontOk and customFont then label.FontFace = customFont end
            end
            label.TextSize = 19
            label.TextXAlignment = Enum.TextXAlignment.Center
        end
        label.RichText = true
        label.TextTransparency = 1
        label.TextXAlignment = index == 1 and not hasIcon and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
        label.ZIndex = 529
        label.Parent = item
        if index == 1 and not hasIcon then
            label.TextColor3 = Color3.new(1, 1, 1)
            local gradient = Instance.new("UIGradient")
            gradient.Name = "AvernusShimmer"
            gradient.Rotation = 45
            gradient.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(175, 175, 175)),
                ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
            })
            gradient.Parent = label
            local elapsed, lastUpdate = 0, 0
            local rainbowConnection
            rainbowConnection = RunService.Heartbeat:Connect(function(dt)
                if not root.Parent then rainbowConnection:Disconnect(); return end
                if not signal:Get() or not item.Visible then return end
                elapsed += dt * Sealz.WatermarkShimmerSpeed
                lastUpdate += dt
                if lastUpdate < 1 / 30 then return end
                lastUpdate = 0
                local phase = elapsed * (2 * math.pi / 3)
                local points = {}
                for i = 0, 4 do
                    local position = i / 4
                    local brightness = 0.68 + 0.32 * (0.5 + 0.5 * math.cos(2 * math.pi * position + phase))
                    points[i + 1] = ColorSequenceKeypoint.new(position, Sealz.WatermarkShimmerDark:Lerp(Sealz.WatermarkShimmerLight, brightness))
                end
                gradient.Color = ColorSequence.new(points)
            end)
            root.Destroying:Connect(function() rainbowConnection:Disconnect() end)
        end
        local iconLabel = Instance.new("TextLabel")
        iconLabel.Name = "Icon"
        iconLabel.AnchorPoint = Vector2.new(0, 0.5)
        iconLabel.Position = UDim2.new(0, 5, 0.5, 0)
        iconLabel.Size = UDim2.fromOffset(16, 16)
        iconLabel.BackgroundTransparency = 1
        iconLabel.FontFace = Sealz.IconFont
        iconLabel.Text = hasIcon and tostring(icon) or ""
        iconLabel.Visible = hasIcon
        iconLabel.TextColor3 = Sealz.Theme.White
        iconLabel.TextSize = 14
        iconLabel.TextWrapped = true
        iconLabel.ZIndex = 529
        iconLabel.Parent = item
        local iconImage
        local avatarId = type(icon) == "string" and icon:match("^avatar:(%d+)$") or nil
        local gameIconId = type(icon) == "string" and icon:match("^gameicon:(%d+)$") or nil
        if avatarId or gameIconId or (type(icon) == "string" and NeverZenIconAtlas[NeverZenIconAliases[icon] or icon]) then
            iconImage = Instance.new("ImageLabel")
            iconImage.Name = "IconImage"
            iconImage.BackgroundTransparency = 1
            iconImage.AnchorPoint = Vector2.new(0, 0.5)
            iconImage.Position = UDim2.new(0, 5, 0.5, 0)
            iconImage.Size = UDim2.fromOffset(16, 16)
            iconImage.ZIndex = 529
            iconImage.ImageTransparency = 1
            if avatarId or gameIconId then
                iconImage.Image = avatarId and ("rbxthumb://type=AvatarHeadShot&id=" .. avatarId .. "&w=150&h=150")
                    or ("rbxthumb://type=GameIcon&id=" .. gameIconId .. "&w=150&h=150")
                local corner = Instance.new("UICorner")
                corner.CornerRadius = UDim.new(1, 0)
                corner.Parent = iconImage
            else
                setNeverZenIcon(iconImage, icon)
                iconImage.ImageColor3 = Sealz.Theme.White
            end
            iconImage.Parent = item
            iconLabel.Visible = false
        end
        local itemKey
        if index == 1 and not hasIcon then itemKey = "Avernus"
        elseif avatarId or icon == "person" then itemKey = "Username"
        elseif gameIconId then itemKey = "Game"
        elseif icon == "calendar" then itemKey = "Date"
        elseif icon == "users" then itemKey = "Players"
        elseif icon == "wifi" then itemKey = "Ping"
        elseif icon == "gauge" then itemKey = "FPS"
        elseif icon == "clock" then itemKey = "Clock" end
        iconLabel.TextColor3 = Color3.fromRGB(230, 230, 230)
        if iconImage and not avatarId and not gameIconId then iconImage.ImageColor3 = Color3.fromRGB(230, 230, 230) end
        if index > 1 then label.TextColor3 = Color3.fromRGB(242, 242, 242) end
        label.TextStrokeColor3 = Color3.fromRGB(3, 3, 3)
        label.TextStrokeTransparency = 1
        local data = {IVisible = true, ItemKey = itemKey, ItemFrame = item, ItemIndex = index}
        table.insert(items, data)
        Watermark:SetOrder(Sealz.WatermarkSequence)
        local lastWidth, measurementGeneration = nil, 0
        local function setWidth(desired)
            desired = math.ceil(desired)
            if desired ~= lastWidth then
                lastWidth = desired
                Sealz:Tween(item, Twnf, {Size = UDim2.new(0, desired, 1, 0)})
            end
        end
        local function updateWidth()
            measurementGeneration += 1
            local generation = measurementGeneration
            if not signal:Get() or not data.IVisible then
                setWidth(0)
                return
            end
            local text = label.Text:gsub("<.->", "")
            local font, size = label.FontFace, label.TextSize
            local padding = hasIcon and 38 or 32
            local fallback = TextService:GetTextSize(text, size,
                Enum.Font.GothamMedium,
                Vector2.new(10000, 10000)).X
            setWidth(fallback + padding)
            task.spawn(function()
                local ok, bounds = pcall(function()
                    local params = Instance.new("GetTextBoundsParams")
                    params.Text = text
                    params.Font = font
                    params.Size = size
                    params.Width = 10000
                    return TextService:GetTextBoundsAsync(params)
                end)
                if ok and generation == measurementGeneration and item.Parent and signal:Get() and data.IVisible then
                    setWidth(bounds.X + padding)
                end
            end)
        end
        label:GetPropertyChangedSignal("FontFace"):Connect(updateWidth)
        label:GetPropertyChangedSignal("TextSize"):Connect(updateWidth)
        local function updateVisible()
            lastWidth = nil
            local visible = signal:Get() and data.IVisible
            if visible then
                item.Visible = true
            else
                task.delay(NeverZenAnimationTime(Twnf.Time), function()
                    if item.Parent and not (signal:Get() and data.IVisible) then item.Visible = false end
                end)
            end
            Sealz:Tween(label, Twnf, {TextTransparency = visible and (index == 1 and 0 or 0.05) or 1, TextStrokeTransparency = visible and 0.68 or 1})
            Sealz:Tween(iconLabel, Twnf, {TextTransparency = visible and 0.16 or 1})
            if iconImage then Sealz:Tween(iconImage, Twnf, {ImageTransparency = visible and 0.16 or 1}) end
            updateWidth()
            if index == 1 then updateContainers() end
        end
        function data:SetText(text)
            text = tostring(text or "")
            if label.Text ~= text then label.Text = text; updateWidth() end
        end
        function data:Input(callback) return Sealz:AddInput(item, callback) end
        function data:SetVisible(value)
            value = value == true
            if self.IVisible ~= value then self.IVisible = value; updateVisible() end
        end
        signal:Connect(updateVisible)
        if itemKey then data.IVisible = Sealz.WatermarkItems[itemKey] == true end
        updateWidth()
        updateVisible()
        return data
    end
    table.insert(Sealz.Watermarks, Watermark)
    Watermark:SetVisible(Sealz.WatermarkEnabled)
    if Sealz.UpdateWatermarkSettings then Sealz.UpdateWatermarkSettings() end
    Watermark:SetTransparency(Sealz.WatermarkTransparency)
    Watermark:SetPosition(Sealz.WatermarkPosition)
    return Watermark
end
function Sealz:RichText(text)
	local still = {};
	still.text = text;
	still.build = {};
	function still.color(color)
		local r,g,b = math.floor(color.R*255),math.floor(color.G*255),math.floor(color.B*255)
		table.insert(still.build,`color="rgb({r}, {g}, {b})"`);
		return still
	end;
	function still.red()
		local color = Color3.fromRGB(255, 116, 118)
		local r,g,b = math.floor(color.R*255),math.floor(color.G*255),math.floor(color.B*255)
		table.insert(still.build,`color="rgb({r}, {g}, {b})"`);
		return still
	end;
	function still.green()
		local color = Color3.fromRGB(119, 255, 128)
		local r,g,b = math.floor(color.R*255),math.floor(color.G*255),math.floor(color.B*255)
		table.insert(still.build,`color="rgb({r}, {g}, {b})"`);
		return still
	end;
	function still.white()
		local color = Sealz.Theme.AccentColor
		local r,g,b = math.floor(color.R*255),math.floor(color.G*255),math.floor(color.B*255)
		table.insert(still.build,`color="rgb({r}, {g}, {b})"`);
		return still
	end;
	function still.size(size)
		table.insert(still.build,`size="{size}"`);
		return still
	end;
	function still.face(v)
		table.insert(still.build,`face="{v}"`);
		return still
	end;
	function still.transparency(v)
		table.insert(still.build,`transparency="{v}"`);
		return still
	end;
	function still.output(c)
		local d = table.concat(still.build,' ');
		return `<font {d}>{c or still.text}</font>`
	end;
	return still;
end;
function Sealz:Notification() : {new: (args: {Title: string, Content: string, Duration: number}) -> any}
	if Sealz.NOTIFY_CACHE then
		return Sealz.NOTIFY_CACHE;
	end;
	local NotifyContainer = Instance.new("Frame")
	local UIListLayout = Instance.new("UIListLayout")
	NotifyContainer.Parent = Sealz.ScreenGui
	NotifyContainer.AnchorPoint = Vector2.new(1, 0)
	NotifyContainer.BackgroundColor3 = Sealz.Theme.AccentColor
	NotifyContainer.BackgroundTransparency = 1.000
	NotifyContainer.BorderColor3 = Color3.fromRGB(0, 0, 0)
	NotifyContainer.BorderSizePixel = 0
	NotifyContainer.Position = UDim2.new(1, -10, 0, 55)
	NotifyContainer.Size = UDim2.new(0, 100, 0, 100)
	UIListLayout.Parent = NotifyContainer
	UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	UIListLayout.SortOrder = Enum.SortOrder.LayoutOrder
	UIListLayout.Padding = UDim.new(0, 3)
    Sealz.UpdateNotificationPosition = function()
        local bottom = Sealz.NotificationPosition == "Bottom right"
        NotifyContainer.AnchorPoint = Vector2.new(1, bottom and 1 or 0)
        NotifyContainer.Position = bottom and UDim2.new(1, -10, 1, -55) or UDim2.new(1, -10, 0, 55)
        UIListLayout.VerticalAlignment = bottom and Enum.VerticalAlignment.Bottom or Enum.VerticalAlignment.Top
    end
    Sealz.UpdateNotificationPosition()
	local LayoutREF = 0;
	Sealz.NOTIFY_CACHE = {
		new = function(Notify)
			Notify = Sealz:Format(Notify, {
				Title = "Notification",
				Content = "Content",
				Duration = 3,
			});
            if Sealz.AddNotificationHistory then Sealz.AddNotificationHistory(Notify) end
            local notifyKind = string.lower(tostring(Notify.Type or Notify.Style or "info"))
            local notifyIcons = {success="circle-check", info="info", warning="triangle-alert", error="circle-x"}
            local notifyIcon = notifyIcons[notifyKind] or notifyIcons.info
			LayoutREF -= 5;
			local BlockFrame = Instance.new("Frame")
			local NotifyFrame = Instance.new("Frame")
			local UICorner = Instance.new("UICorner")
			local Header = Instance.new("TextLabel")
			local Body = Instance.new("TextLabel")
			local TimeLeftFrame = Instance.new("Frame")
			local UICorner_2 = Instance.new("UICorner")
			local TimeLeft = Instance.new("Frame")
            TimeLeft.Name = "NeverZenNotifyProgress"
			local UICorner_3 = Instance.new("UICorner")
			local Shadow = Sealz:AddShadow(NotifyFrame);
			BlockFrame.Parent = NotifyContainer
			BlockFrame.AnchorPoint = Vector2.new(1, 0)
			BlockFrame.BackgroundColor3 = Sealz.Theme.Background
			BlockFrame.BackgroundTransparency = 1.000
			BlockFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
			BlockFrame.BorderSizePixel = 0
			BlockFrame.ClipsDescendants = false
			BlockFrame.Size = UDim2.new(0, 200, 0, 0)
			BlockFrame.LayoutOrder = LayoutREF;
            NotifyFrame.Name = "NeverZenNotifySurface"
			NotifyFrame.Parent = BlockFrame
			NotifyFrame.BackgroundColor3 = Sealz.Theme.Background
			NotifyFrame.BackgroundTransparency = 0.100
			NotifyFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
			NotifyFrame.BorderSizePixel = 0
			NotifyFrame.ClipsDescendants = false
			NotifyFrame.Size = UDim2.new(1, 0, 1, -5)
			NotifyFrame.ZIndex = 2
			NotifyFrame.Position = UDim2.new(1,200,0,0)
			UICorner.CornerRadius = UDim.new(0, 9)
			UICorner.Parent = NotifyFrame
            local border = Instance.new("UIStroke")
            border.Color = Sealz.Theme.Stroke; border.Transparency = 0.25; border.Parent = NotifyFrame
            local symbol = Instance.new("ImageLabel")
            symbol.BackgroundTransparency = 1; symbol.Position = UDim2.new(0,12,0.5,-11)
            symbol.Size = UDim2.fromOffset(22,22); symbol.ZIndex = 3
            symbol.ImageColor3 = Sealz.Theme.White; symbol.Parent = NotifyFrame
            setNeverZenIcon(symbol, notifyIcon)
			Header.Parent = NotifyFrame
			Header.BackgroundColor3 = Sealz.Theme.AccentColor
			Header.BackgroundTransparency = 1.000
			Header.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Header.BorderSizePixel = 0
			Header.Position = UDim2.new(0, 44, 0, 10)
			Header.Size = UDim2.new(1, -50, 0, 15)
			Header.ZIndex = 3
			Header.FontFace = Sealz.BoldFont
			Header.Text = Notify.Title
			Header.RichText = true
			Header.TextColor3 = Sealz.Theme.White
			Header.TextSize = 14.000
			Header.TextXAlignment = Enum.TextXAlignment.Left
			Body.Parent = NotifyFrame
			Body.BackgroundColor3 = Sealz.Theme.AccentColor
			Body.BackgroundTransparency = 1.000
			Body.BorderColor3 = Color3.fromRGB(0, 0, 0)
			Body.BorderSizePixel = 0
			Body.Position = UDim2.new(0, 44, 0, 32)
			Body.Size = UDim2.new(1, -54, 0, 30)
			Body.ZIndex = 3
			Body.FontFace = Sealz.BoldFont
			Body.Text = Notify.Content
			Body.TextColor3 = Sealz.Theme.White
			Body.TextSize = 12.000
			Body.RichText = true;
			Body.TextTransparency = 0.500
			Body.TextXAlignment = Enum.TextXAlignment.Left
			Body.TextYAlignment = Enum.TextYAlignment.Top
			TimeLeftFrame.Parent = NotifyFrame
			TimeLeftFrame.AnchorPoint = Vector2.new(0, 1)
			TimeLeftFrame.BackgroundColor3 = Sealz.Theme.AccentColor
			TimeLeftFrame.BackgroundTransparency = 1.000
			TimeLeftFrame.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TimeLeftFrame.BorderSizePixel = 0
			TimeLeftFrame.Position = UDim2.new(0, 0, 1, 1)
			TimeLeftFrame.Size = UDim2.new(1, 0, 0, 5)
			TimeLeftFrame.ZIndex = 5
			UICorner_2.CornerRadius = UDim.new(0, 4)
			UICorner_2.Parent = TimeLeftFrame
			TimeLeft.Parent = TimeLeftFrame
			TimeLeft.BackgroundColor3 = Sealz.Theme.White
			TimeLeft.BorderColor3 = Color3.fromRGB(0, 0, 0)
			TimeLeft.BorderSizePixel = 0
			TimeLeft.Size = UDim2.new(0, 0, 1, 0)
			TimeLeft.ZIndex = 5
			UICorner_3.CornerRadius = UDim.new(0, 1)
			UICorner_3.Parent = TimeLeft
			local UpdateText = function()
				local TitleScale = Sealz:GetTextSize(Header);
				local BodyScale = Sealz:GetTextSize(Body);
				local MainX = (TitleScale.X >= BodyScale.X and TitleScale.X) or BodyScale.X;
				local MainY = TitleScale.Y + ((Body.Text:byte() and BodyScale.Y) or 1);
				if BlockFrame:GetAttribute('Already') then
					Sealz:Tween(BlockFrame,Twnf,{
						Size = UDim2.new(0,MainX + 75,0,MainY + 35)
					});
				else
					BlockFrame:SetAttribute('Already',true)
					BlockFrame.Size = UDim2.new(0, MainX + 75, 0, 0);
					Sealz:Tween(BlockFrame,Twnf,{
						Size = UDim2.new(0,MainX + 75,0,MainY + 35)
					});
				end;
			end;
			UpdateText();
			local Close = function()
				Sealz:Tween(NotifyFrame,TweenInfo.new(0.65,Enum.EasingStyle.Quint),{
					Position = UDim2.new(1,200,0,0)
				});
				task.wait(NeverZenAnimationTime(0.3));
				Sealz:Tween(BlockFrame,TweenInfo.new(0.3),{
					Size = UDim2.new(1,0,0,0)
				});
				task.wait(NeverZenAnimationTime(0.35))
				BlockFrame:Destroy();
			end;
			local Show = function()
				Sealz:Tween(NotifyFrame,TweenInfo.new(0.5,Enum.EasingStyle.Quint),{
					Position = UDim2.new(0,0,0,0)
				});
			end;
			if typeof(Notify.Duration) == 'number' and Notify.Duration ~= math.huge then
				Sealz:Tween(TimeLeft,TweenInfo.new(Notify.Duration + 0.2,Enum.EasingStyle.Linear),{
					Size = UDim2.new(1, 0, 1, 0)
				});
				return task.delay(0.25,function()
					Show();
					task.delay(Notify.Duration + 0.2,Close)
				end);
			end;
			Show();
			return {
				Title = function(self , new)
					Header.Text = new;
					UpdateText();
				end,
				Content = function(self , new)
					Body.Text = new;
					UpdateText();
				end,
				SetProgress = function(self , new , Time)
					if Time and Time <= 0 then
						TimeLeft.Size = UDim2.new(new, 0, 1, 0);
						UpdateText();
						return;
					end;
					if new > 1 then
						new = (new / 100);
					end;
					Sealz:Tween(TimeLeft,TweenInfo.new(Time or 0.85,(Time and Enum.EasingStyle.Linear) or Enum.EasingStyle.Quint),{
						Size = UDim2.new(new, 0, 1, 0)
					});
					UpdateText();
				end,
				Close = Close,
			}
		end,
	};
	return Sealz.NOTIFY_CACHE;
end;
local NeverZen = {}
local function withVisible(control, row)
    function control:Visible(value) row:SetVisible(value == true) end
    function control:Tooltip(text) row:ToolTip(tostring(text or "")); return self end
    return control
end
-- Reusable, opt-in ESP preview inspired by the Imba interface.
local function NeverZenCreateESPPreview(window, params)
    params = params or {}
    local backend = window.Backend
    local root = backend.Root
    local input = game:GetService("UserInputService")
    local players = game:GetService("Players")
    local player = players.LocalPlayer
    local tween = game:GetService("TweenService")
    local width = math.clamp(tonumber(params.Width) or 300, 260, 380)
    local flags = params.Flags or {}
    local defaults = {Box = true, Name = true, Health = true, Skeleton = false, Distance = true}
    local labels = {{"Box", "Box"}, {"Name", "Name"}, {"Health", "Health bar"}, {"Skeleton", "Skeleton"}, {"Distance", "Distance"}}
    local preview = {Open = params.Open ~= false, Flags = flags}
    local connections = {}
    local function connect(signal, fn)
        local c = signal:Connect(fn); table.insert(connections, c); return c
    end
    local function make(class, parent, props)
        local obj = Instance.new(class)
        for key, val in pairs(props or {}) do obj[key] = val end
        obj.Parent = parent
        return obj
    end
    local panel = make("Frame", root, {Name = "ESPPreview", Size = UDim2.new(0, width, 1, 0), Position = UDim2.new(1, 20, 0, 0), BackgroundColor3 = Color3.fromRGB(22,22,26), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 40})
    make("UICorner", panel, {CornerRadius = UDim.new(0, 9)})
    local edge = make("UIStroke", panel, {Color = Color3.fromRGB(62,62,68), Transparency = 0.3})
    local head = make("TextLabel", panel, {Size = UDim2.new(1,-65,0,46), Position = UDim2.fromOffset(15,0), BackgroundTransparency = 1, Text = "ESP Preview", TextColor3 = Color3.new(1,1,1), TextSize = 15, Font = Enum.Font.GothamSemibold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 41})
    local refresh = make("TextButton", panel, {Size = UDim2.fromOffset(34,34), Position = UDim2.new(1,-42,0,6), BackgroundTransparency = 1, Text = "", ZIndex = 43})
    local refreshIcon = make("ImageLabel", refresh, {AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.5), Size = UDim2.fromOffset(16,16), BackgroundTransparency = 1, ImageColor3 = Color3.fromRGB(190,190,196), ZIndex = 44})
    setNeverZenIcon(refreshIcon, "refresh-cw")
    local stage = make("Frame", panel, {Position = UDim2.fromOffset(10,48), Size = UDim2.new(1,-20,0.66,-48), BackgroundColor3 = Color3.fromRGB(15,15,18), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 41})
    make("UICorner", stage, {CornerRadius = UDim.new(0,7)})
    local viewport = make("ViewportFrame", stage, {Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Ambient = Color3.fromRGB(190,190,190), LightColor = Color3.new(1,1,1), LightDirection = Vector3.new(-1,-1,-1), ZIndex = 42})
    local world = make("WorldModel", viewport)
    local camera = make("Camera", viewport, {FieldOfView = 40})
    viewport.CurrentCamera = camera
    local empty = make("TextLabel", stage, {Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Text = "Character unavailable\nPress ↻ to refresh", TextColor3 = Color3.fromRGB(150,150,155), TextSize = 12, Font = Enum.Font.Gotham, ZIndex = 45})
    local box = make("Frame", stage, {BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 45})
    make("UIStroke", box, {Color = Color3.new(1,1,1), Thickness = 1})
    local name = make("TextLabel", stage, {BackgroundTransparency = 1, Text = player.DisplayName, TextColor3 = Color3.new(1,1,1), TextStrokeTransparency = 0.25, Font = Enum.Font.Gotham, TextSize = 12, ZIndex = 46})
    local dist = make("TextLabel", stage, {BackgroundTransparency = 1, Text = "12m", TextColor3 = Color3.new(1,1,1), TextStrokeTransparency = 0.25, Font = Enum.Font.Gotham, TextSize = 11, ZIndex = 46})
    local health = make("Frame", stage, {BackgroundColor3 = Color3.fromRGB(16,16,16), BorderSizePixel = 0, ZIndex = 45})
    make("Frame", health, {Position = UDim2.fromOffset(1,1), Size = UDim2.new(1,-2,0.8,-2), AnchorPoint = Vector2.new(0,1), BackgroundColor3 = Color3.fromRGB(105,230,125), BorderSizePixel = 0, ZIndex = 46}).Position = UDim2.new(0,1,1,-1)
    local grab = make("TextButton", stage, {Size = UDim2.fromScale(1,1), BackgroundTransparency = 1, Text = "", ZIndex = 47})
    local tab = make("TextButton", root, {Name = "ESPPreviewTab", Size = UDim2.fromOffset(23,52), AnchorPoint = Vector2.new(0,0.5), Position = UDim2.new(1,-3,0.5,0), BackgroundColor3 = Color3.fromRGB(34,34,40), BorderSizePixel = 0, Text = "›", TextSize = 20, TextColor3 = Color3.new(1,1,1), Font = Enum.Font.Gotham, ZIndex = 1})
    make("UICorner", tab, {CornerRadius = UDim.new(0,6)})
    local tabIcon = make("ImageLabel", tab, {AnchorPoint = Vector2.new(0.5,0.5), Position = UDim2.fromScale(0.5,0.5), Size = UDim2.fromOffset(14,14), BackgroundTransparency = 1, ImageColor3 = Color3.new(1,1,1), ZIndex = 2})
    tab.Text = ""
    local sidebar = make("Frame", panel, {Name="PreviewSidebar", Size=UDim2.new(0,40,1,0), BackgroundColor3=Color3.fromRGB(15,15,17), BorderSizePixel=0, ZIndex=41})
    local divider = make("Frame", sidebar, {Position=UDim2.new(1,-1,0,0), Size=UDim2.new(0,1,1,0), BackgroundColor3=Color3.fromRGB(48,48,50), BorderSizePixel=0, ZIndex=42})
    local logoId = window.Config.Logo == nil and "rbxassetid://113673727213113" or tostring(window.Config.Logo)
    if logoId:match("^%d+$") then logoId = "rbxassetid://" .. logoId end
    local logo = make("ImageLabel", sidebar, {AnchorPoint=Vector2.new(0.5,1), Position=UDim2.new(0.5,0,1,-12), Size=UDim2.fromOffset(24,24), BackgroundTransparency=1, ScaleType=Enum.ScaleType.Fit, Image=logoId, ZIndex=43})
    local sections, selectedPage = {}, "ESP"
    local function makePageButton(key, icon, index)
        local b = make("TextButton", sidebar, {Name=key, Size=UDim2.fromOffset(32,32), Position=UDim2.new(0.5,-16,0,12+(index-1)*40), BackgroundColor3=Color3.fromRGB(48,48,52), BackgroundTransparency=key==selectedPage and 0 or 1, BorderSizePixel=0, Text="", AutoButtonColor=false, ZIndex=43})
        make("UICorner", b, {CornerRadius=UDim.new(0,7)})
        local image = make("ImageLabel", b, {AnchorPoint=Vector2.new(0.5,0.5), Position=UDim2.fromScale(0.5,0.5), Size=UDim2.fromOffset(17,17), BackgroundTransparency=1, ImageColor3=Color3.fromRGB(225,225,230), ZIndex=44})
        setNeverZenIcon(image, icon); sections[key] = b
        return b
    end
    local espPageButton = makePageButton("ESP", "eye", 1)
    local chamsPageButton = makePageButton("Chams", "layers", 2)
    local values = {Box=true, Name=true, Health=true, Skeleton=false, Distance=true, Chams=false, ChamsColor=Color3.fromRGB(120,160,255), ChamsTransparency=55}
    local ownControls = {}
    for key, value in pairs(flags) do
        if values[key] ~= nil and typeof(value) == typeof(values[key]) then values[key] = value end
    end
    local function readSetting(key)
        local ref = flags[key]
        if type(ref) == "string" then
            local control = Sealz.Flags[ref]
            if control and type(control.GetValue) == "function" then
                local ok, result = pcall(function() return control:GetValue() end)
                if ok and result ~= nil then return result end
            end
            if window.ConfigValues[ref] ~= nil then return window.ConfigValues[ref] end
        elseif type(ref) == "function" then
            local ok, result = pcall(ref)
            if ok and result ~= nil then return result end
        end
        return values[key]
    end
    local function writeSetting(key, value)
        local ref = flags[key]
        if type(ref) == "string" then
            local control = Sealz.Flags[ref]
            if control and type(control.SetValue) == "function" then
                local ok, err = pcall(function() control:SetValue(value) end)
                if not ok then warn("[NeverZen ESP Preview] " .. tostring(err)); return false end
            elseif window.ConfigValues[ref] ~= nil then
                warn("[NeverZen ESP Preview] No writable control for " .. ref); return false
            else values[key] = value end
        elseif type(ref) == "function" then
            if type(params.OnChanged) ~= "function" then return false end
            local ok, err = pcall(params.OnChanged, key, value)
            if not ok then warn("[NeverZen ESP Preview] " .. tostring(err)); return false end
        else values[key] = value end
        if type(params.OnChanged) == "function" and type(ref) ~= "function" then pcall(params.OnChanged, key, value) end
        if preview.Update then preview:Update() end
        return true
    end
    for key in pairs(values) do
        if flags[key] == nil then
            local captured = key
            local control = {}
            function control:GetValue() return values[captured] end
            function control:SetValue(value)
                if typeof(value) ~= typeof(values[captured]) then return end
                values[captured] = value
                if preview.Update then preview:Update() end
            end
            local flag = "ESPPreview_" .. key
            Sealz.Flags[flag] = control; ownControls[flag] = control
        end
    end
    function preview:SetValue(key, value) if values[key] == nil or typeof(value) ~= typeof(values[key]) then return false end; return writeSetting(key,value) end
    function preview:GetValue(key) return readSetting(key) end
    local rows, rowFrames, rowToggles = {}, {}, {}
    local icons = {Box="box", Name="user-round", Health="heart", Skeleton="accessibility", Distance="map-pin"}
    for i, entry in ipairs(labels) do
        local row = make("Frame", panel, {Position=UDim2.new(0,50,0.66,(i-1)*25), Size=UDim2.new(1,-60,0,23), BackgroundColor3=Color3.fromRGB(25,25,28), BorderSizePixel=0, ZIndex=42})
        make("UICorner", row, {CornerRadius=UDim.new(1,0)})
        local icon = make("ImageLabel", row, {Position=UDim2.fromOffset(8,4), Size=UDim2.fromOffset(15,15), BackgroundTransparency=1, ImageColor3=Color3.fromRGB(215,215,218), ZIndex=43})
        setNeverZenIcon(icon, icons[entry[1]])
        make("TextLabel", row, {Position=UDim2.fromOffset(30,0), Size=UDim2.new(1,-75,1,0), BackgroundTransparency=1, Text=entry[2], TextColor3=Color3.fromRGB(225,225,230), TextSize=12, TextXAlignment=Enum.TextXAlignment.Left, Font=Enum.Font.Gotham, ZIndex=43})
        local sw = make("Frame", row, {AnchorPoint=Vector2.new(1,0.5), Position=UDim2.new(1,-6,0.5,0), Size=UDim2.fromOffset(31,16), BackgroundColor3=Color3.fromRGB(62,62,67), BorderSizePixel=0, ZIndex=43})
        make("UICorner", sw, {CornerRadius=UDim.new(1,0)})
        local dot = make("Frame", sw, {AnchorPoint=Vector2.new(0,0.5), Position=UDim2.new(0,2,0.5,0), Size=UDim2.fromOffset(12,12), BackgroundColor3=Color3.new(1,1,1), BorderSizePixel=0, ZIndex=44})
        make("UICorner", dot, {CornerRadius=UDim.new(1,0)})
        local hit = make("TextButton", row, {Size=UDim2.fromScale(1,1), BackgroundTransparency=1, Text="", ZIndex=45})
        local key = entry[1]
        connect(hit.MouseButton1Click, function() writeSetting(key, not (readSetting(key) == true)) end)
        rowFrames[i], rowToggles[key], rows[key] = row, {switch=sw, dot=dot}, hit
    end
    local chamsPane = make("Frame", panel, {Name="ChamsSettings", Position=UDim2.new(0,50,0.66,0), Size=UDim2.new(1,-60,0,125), BackgroundTransparency=1, Visible=false, ZIndex=42})
    local chamsToggle = make("TextButton", chamsPane, {Size=UDim2.new(1,0,0,25), BackgroundColor3=Color3.fromRGB(25,25,28), BorderSizePixel=0, Text="  Chams", TextColor3=Color3.fromRGB(230,230,235), TextSize=12, TextXAlignment=Enum.TextXAlignment.Left, Font=Enum.Font.Gotham, ZIndex=43})
    make("UICorner", chamsToggle, {CornerRadius=UDim.new(0,10)})
    local chamsState = make("TextLabel", chamsToggle, {AnchorPoint=Vector2.new(1,0.5),Position=UDim2.new(1,-10,0.5,0),Size=UDim2.fromOffset(45,20),BackgroundTransparency=1,Text="Off",TextColor3=Color3.new(1,1,1),TextSize=12,TextXAlignment=Enum.TextXAlignment.Right,Font=Enum.Font.Gotham,ZIndex=44})
    connect(chamsToggle.MouseButton1Click, function() writeSetting("Chams", not (readSetting("Chams") == true)) end)
    make("TextLabel", chamsPane, {Position=UDim2.fromOffset(2,31),Size=UDim2.new(1,-4,0,17),BackgroundTransparency=1,Text="Fill color",TextColor3=Color3.fromRGB(185,185,190),TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Font=Enum.Font.Gotham,ZIndex=43})
    local colorChoices = {Color3.fromRGB(255,255,255),Color3.fromRGB(120,160,255),Color3.fromRGB(255,100,110),Color3.fromRGB(120,230,160),Color3.fromRGB(200,140,255)}
    local swatches = {}
    for i, c in ipairs(colorChoices) do
        local swatch = make("TextButton", chamsPane, {Position=UDim2.fromOffset(2+(i-1)*25,51),Size=UDim2.fromOffset(19,19),BackgroundColor3=c,BorderSizePixel=0,Text="",ZIndex=43})
        make("UICorner", swatch, {CornerRadius=UDim.new(1,0)})
        local outline=make("UIStroke", swatch, {Color=Color3.new(1,1,1),Thickness=1,Transparency=1})
        table.insert(swatches,{color=c,stroke=outline})
        connect(swatch.MouseButton1Click,function() writeSetting("ChamsColor",c) end)
    end
    local opacityLabel = make("TextLabel", chamsPane, {Position=UDim2.fromOffset(2,76),Size=UDim2.new(1,-4,0,18),BackgroundTransparency=1,Text="Transparency",TextColor3=Color3.fromRGB(185,185,190),TextSize=11,TextXAlignment=Enum.TextXAlignment.Left,Font=Enum.Font.Gotham,ZIndex=43})
    local opacityBar = make("TextButton", chamsPane, {Position=UDim2.fromOffset(2,100),Size=UDim2.new(1,-4,0,10),BackgroundColor3=Color3.fromRGB(60,60,64),BorderSizePixel=0,Text="",AutoButtonColor=false,ZIndex=43})
    make("UICorner", opacityBar, {CornerRadius=UDim.new(1,0)})
    local opacityFill = make("Frame", opacityBar, {Size=UDim2.fromScale(0.55,1),BackgroundColor3=Color3.fromRGB(215,215,220),BorderSizePixel=0,ZIndex=44})
    make("UICorner", opacityFill, {CornerRadius=UDim.new(1,0)})
    local sliderInput, sliderDragging, sliderPending, sliderLast = nil, false, nil, 0
    local function changeOpacity(i, final)
        if opacityBar.AbsoluteSize.X <= 0 then return end
        local fraction=math.clamp((i.Position.X-opacityBar.AbsolutePosition.X)/opacityBar.AbsoluteSize.X,0,1)
        sliderPending = math.floor(fraction*100+0.5)
        opacityFill.Size = UDim2.fromScale(fraction,1)
        opacityLabel.Text = "Transparency  " .. sliderPending .. "%"
        if final or os.clock()-sliderLast >= 0.08 then
            sliderLast = os.clock(); writeSetting("ChamsTransparency",sliderPending); sliderPending=nil
        end
    end
    connect(opacityBar.InputBegan,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then sliderDragging=true; sliderInput=i.UserInputType==Enum.UserInputType.Touch and i or nil; changeOpacity(i) end end)
    connect(input.InputChanged,function(i) if sliderDragging and ((sliderInput and i==sliderInput) or (not sliderInput and i.UserInputType==Enum.UserInputType.MouseMovement)) then changeOpacity(i) end end)
    connect(input.InputEnded,function(i) if sliderDragging and ((sliderInput and i==sliderInput) or (not sliderInput and i.UserInputType==Enum.UserInputType.MouseButton1)) then
        if sliderPending ~= nil then writeSetting("ChamsTransparency",sliderPending); sliderPending=nil end
        sliderDragging=false; sliderInput=nil
    end end)
    local pageCover = make("Frame", panel, {Name="PreviewPageTransition", Position=UDim2.new(0,50,0.66,0), Size=UDim2.new(1,-60,0,125), BackgroundColor3=panel.BackgroundColor3, BackgroundTransparency=1, BorderSizePixel=0, Active=false, ZIndex=70})
    local pageTween
    local pageButtonTweens = {}
    local function setPage(page)
        if page == selectedPage then return end
        if pageTween then pageTween:Cancel() end
        selectedPage=page; chamsPane.Visible=page=="Chams"
        for _, row in ipairs(rowFrames) do row.Visible=page=="ESP" end
        for key, button in pairs(sections) do
            if pageButtonTweens[key] then pageButtonTweens[key]:Cancel() end
            local target=key==page and 0 or 1
            if not Sealz.InterfaceAnimations then button.BackgroundTransparency=target
            else
                pageButtonTweens[key]=tween:Create(button,TweenInfo.new(NeverZenAnimationTime(0.22),Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{BackgroundTransparency=target})
                pageButtonTweens[key]:Play()
            end
        end
        if not Sealz.InterfaceAnimations then pageCover.BackgroundTransparency=1; return end
        pageCover.BackgroundColor3=panel.BackgroundColor3
        pageCover.BackgroundTransparency=0
        pageTween=tween:Create(pageCover,TweenInfo.new(NeverZenAnimationTime(0.3),Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{BackgroundTransparency=1})
        pageTween:Play()
    end
    connect(espPageButton.MouseButton1Click,function() setPage("ESP") end)
    connect(chamsPageButton.MouseButton1Click,function() setPage("Chams") end)
    local veil = make("Frame", panel, {Name = "TransitionVeil", Size = UDim2.fromScale(1,1), BackgroundColor3 = panel.BackgroundColor3, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 90})
    local bones, model, yaw, zoom, baseDistance = {}, nil, 0, 1, nil
    local bodyParts = {Head=true, UpperTorso=true, LowerTorso=true, Torso=true,
        LeftUpperArm=true, LeftLowerArm=true, LeftHand=true, RightUpperArm=true, RightLowerArm=true, RightHand=true,
        LeftUpperLeg=true, LeftLowerLeg=true, LeftFoot=true, RightUpperLeg=true, RightLowerLeg=true, RightFoot=true,
        ["Left Arm"]=true, ["Right Arm"]=true, ["Left Leg"]=true, ["Right Leg"]=true}
    local pairsR15 = {{"Head","UpperTorso"},{"UpperTorso","LowerTorso"},{"UpperTorso","LeftUpperArm"},{"LeftUpperArm","LeftLowerArm"},{"LeftLowerArm","LeftHand"},{"UpperTorso","RightUpperArm"},{"RightUpperArm","RightLowerArm"},{"RightLowerArm","RightHand"},{"LowerTorso","LeftUpperLeg"},{"LeftUpperLeg","LeftLowerLeg"},{"LeftLowerLeg","LeftFoot"},{"LowerTorso","RightUpperLeg"},{"RightUpperLeg","RightLowerLeg"},{"RightLowerLeg","RightFoot"}}
    local pairsR6 = {{"Head","Torso"},{"Torso","Left Arm"},{"Torso","Right Arm"},{"Torso","Left Leg"},{"Torso","Right Leg"}}
    for i = 1, 14 do bones[i] = make("Frame", stage, {AnchorPoint = Vector2.new(0.5,0.5), BorderSizePixel = 0, BackgroundColor3 = Color3.new(1,1,1), ZIndex = 46, Visible = false}) end
    local function wanted(key) return readSetting(key) == true end
    local appearanceParts, lastChams, lastChamsColor, lastChamsTransparency = {}, nil, nil, nil
    local function applyChams()
        local enabled = wanted("Chams")
        local color = readSetting("ChamsColor")
        if typeof(color) ~= "Color3" then color = Color3.fromRGB(120,160,255) end
        local opacity = math.clamp(tonumber(readSetting("ChamsTransparency")) or 55,0,100)
        if enabled == lastChams and color == lastChamsColor and opacity == lastChamsTransparency then return end
        lastChams, lastChamsColor, lastChamsTransparency = enabled, color, opacity
        for _, record in ipairs(appearanceParts) do
            local part = record.part
            if part.Parent then
                part.Color = enabled and record.color:Lerp(color, 1-opacity/100) or record.color
                part.Material = enabled and Enum.Material.Neon or record.material
                if record.texture ~= nil then pcall(function() part.TextureID = enabled and "" or record.texture end) end
            end
        end
    end
    local function project(point)
        local p = camera.CFrame:PointToObjectSpace(point)
        local depth = -p.Z
        local size = stage.AbsoluteSize
        if depth <= 0.1 or size.X <= 0 or size.Y <= 0 then return nil end
        local f = size.Y / (2 * math.tan(math.rad(camera.FieldOfView/2)))
        return Vector2.new(size.X/2 + p.X*f/depth, size.Y/2 - p.Y*f/depth)
    end
    local function layout(refit)
        if not model or not model.Parent then return end
        local viewSize = stage.AbsoluteSize
        if viewSize.X < 2 or viewSize.Y < 2 then return end
        model:PivotTo(CFrame.Angles(0,yaw,0))
        local low, high
        for _, part in ipairs(model:GetChildren()) do
            if part:IsA("BasePart") and bodyParts[part.Name] then
                for x = -1,1,2 do for y = -1,1,2 do for z = -1,1,2 do
                    local p = (part.CFrame * CFrame.new(part.Size.X*x/2,part.Size.Y*y/2,part.Size.Z*z/2)).Position
                    low = low and Vector3.new(math.min(low.X,p.X),math.min(low.Y,p.Y),math.min(low.Z,p.Z)) or p
                    high = high and Vector3.new(math.max(high.X,p.X),math.max(high.Y,p.Y),math.max(high.Z,p.Z)) or p
                end end end
            end
        end
        if not low then return end
        local center = (low + high) / 2
        local span = high - low
        local reach = math.tan(math.rad(camera.FieldOfView/2))
        local distance = baseDistance or math.max(span.Y/2/reach/0.8, span.X/2/reach/(viewSize.X/viewSize.Y)/0.78, 1)
        local lo, hi
        for pass = 1, ((refit or not baseDistance) and 4 or 1) do
            -- Roblox characters face -Z: the camera must look from the front.
            local target = (refit or not baseDistance) and center or Vector3.new(0,center.Y,0)
            camera.CFrame = CFrame.lookAt(target + Vector3.new(0,0,-distance/zoom), target)
            lo, hi = nil, nil
            for x = 0,1 do for y = 0,1 do for z = 0,1 do
                local p = project(Vector3.new(x == 0 and low.X or high.X, y == 0 and low.Y or high.Y, z == 0 and low.Z or high.Z))
                if p then lo = lo and Vector2.new(math.min(lo.X,p.X),math.min(lo.Y,p.Y)) or p; hi = hi and Vector2.new(math.max(hi.X,p.X),math.max(hi.Y,p.Y)) or p end
            end end end
            if not lo then return end
            if (refit or not baseDistance) and pass < 4 then
                local fit = math.min(viewSize.Y*0.78/math.max(hi.Y-lo.Y,1), viewSize.X*0.76/math.max(hi.X-lo.X,1))
                distance = distance / math.max(fit, 0.01)
            end
        end
        if refit or not baseDistance then baseDistance = distance end
        box.Position = UDim2.fromOffset(lo.X,lo.Y); box.Size = UDim2.fromOffset(hi.X-lo.X,hi.Y-lo.Y)
        name.Position = UDim2.fromOffset(lo.X-30,lo.Y-18); name.Size = UDim2.fromOffset(hi.X-lo.X+60,16)
        dist.Position = UDim2.fromOffset(lo.X-30,hi.Y+2); dist.Size = UDim2.fromOffset(hi.X-lo.X+60,16)
        health.Position = UDim2.fromOffset(lo.X-7,lo.Y); health.Size = UDim2.fromOffset(4,hi.Y-lo.Y)
        local links = model:FindFirstChild("UpperTorso") and pairsR15 or pairsR6
        for i, line in ipairs(bones) do
            local pair = links[i]; local a = pair and model:FindFirstChild(pair[1]); local b = pair and model:FindFirstChild(pair[2])
            local p = a and a:IsA("BasePart") and project(a.Position); local q = b and b:IsA("BasePart") and project(b.Position)
            line.Visible = wanted("Skeleton") and p ~= nil and q ~= nil
            if p and q then line.Position = UDim2.fromOffset((p.X+q.X)/2,(p.Y+q.Y)/2); line.Size = UDim2.fromOffset((p-q).Magnitude,1); line.Rotation = math.deg(math.atan2(q.Y-p.Y,q.X-p.X)) end
        end
    end
    function preview:Refresh()
        if model then model:Destroy(); model = nil end
        table.clear(appearanceParts); lastChams = nil
        local character = player.Character
        if character then
            local original = character.Archivable
            character.Archivable = true
            local ok, clone = pcall(function() return character:Clone() end)
            character.Archivable = original
            if ok and clone then
                for _, item in ipairs(clone:GetDescendants()) do
                    if item:IsA("LuaSourceContainer") or item:IsA("Tool") or item:IsA("Sound") then item:Destroy()
                    elseif item:IsA("BasePart") then item.Anchored = true; item.CanCollide = false end
                end
                clone:PivotTo(CFrame.new())
                -- Match Imba's neutralisation of arms extended sideways.
                local torso = clone:FindFirstChild("UpperTorso") or clone:FindFirstChild("Torso")
                local function poseArm(names)
                    if not torso then return end
                    local top, tip = clone:FindFirstChild(names[1]), clone:FindFirstChild(names[#names])
                    if not top or not tip or not top:IsA("BasePart") or not tip:IsA("BasePart") then return end
                    local up = top.CFrame.UpVector * (top.Size.Y/2)
                    local a, b = top.Position + up, top.Position - up
                    local pivot = (a-torso.Position).Magnitude < (b-torso.Position).Magnitude and a or b
                    local outward = tip.Position - pivot
                    if math.abs(outward.X) <= math.abs(outward.Y) then return end
                    local rotation = CFrame.new(pivot) * CFrame.Angles(0,0,math.rad(78)*(outward.X > 0 and -1 or 1)) * CFrame.new(-pivot)
                    for _, partName in ipairs(names) do
                        local part = clone:FindFirstChild(partName)
                        if part and part:IsA("BasePart") then part.CFrame = rotation * part.CFrame end
                    end
                end
                poseArm({"LeftUpperArm", "LeftLowerArm", "LeftHand"}); poseArm({"RightUpperArm", "RightLowerArm", "RightHand"})
                poseArm({"Left Arm"}); poseArm({"Right Arm"})
                clone.Parent = world; model = clone
                for _, part in ipairs(clone:GetChildren()) do
                    if part:IsA("BasePart") and bodyParts[part.Name] then
                        local ok, texture = pcall(function() return part.TextureID end)
                        table.insert(appearanceParts, {part=part,color=part.Color,material=part.Material,texture=ok and texture or nil})
                    end
                end
                applyChams()
                yaw, zoom, baseDistance = 0, 1, nil
                layout(true)
            end
        end
        empty.Visible = model == nil
        self:Update()
    end
    local menuFadeOriginal
    function preview:Update()
        local has = model ~= nil
        box.Visible = has and wanted("Box"); name.Visible = has and wanted("Name"); health.Visible = has and wanted("Health"); dist.Visible = has and wanted("Distance")
        for _, entry in ipairs(labels) do
            local active = wanted(entry[1]); local toggle = rowToggles[entry[1]]
            if toggle.last ~= active then
                local color = active and Color3.fromRGB(108,108,112) or Color3.fromRGB(55,55,60)
                local position = UDim2.new(0,active and 17 or 2,0.5,0)
                if toggle.colorTween then toggle.colorTween:Cancel() end
                if toggle.dotTween then toggle.dotTween:Cancel() end
                if toggle.last == nil or not Sealz.InterfaceAnimations then
                    toggle.switch.BackgroundColor3=color; toggle.dot.Position=position
                else
                    local info=TweenInfo.new(NeverZenAnimationTime(0.24),Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
                    toggle.colorTween=tween:Create(toggle.switch,info,{BackgroundColor3=color})
                    toggle.dotTween=tween:Create(toggle.dot,info,{Position=position})
                    toggle.colorTween:Play(); toggle.dotTween:Play()
                end
                toggle.last=active
            end
        end
        chamsState.Text = wanted("Chams") and "On" or "Off"
        local selectedColor = readSetting("ChamsColor")
        if backend.Signal:Get() and not menuFadeOriginal then
            for _, swatch in ipairs(swatches) do swatch.stroke.Transparency = selectedColor == swatch.color and 0 or 1 end
        end
        local transparency = math.clamp(tonumber(readSetting("ChamsTransparency")) or 55,0,100)
        opacityLabel.Text = "Transparency  " .. math.floor(transparency+0.5) .. "%"
        opacityFill.Size = UDim2.fromScale(transparency/100,1)
        if has then applyChams(); layout() else for _, line in ipairs(bones) do line.Visible = false end end
        local theme = backend.CurrentTheme or Sealz.Theme
        panel.BackgroundColor3 = theme.Background; veil.BackgroundColor3 = theme.Background; pageCover.BackgroundColor3 = theme.Background; tab.BackgroundColor3 = theme.Controls or theme.Background
        head.TextColor3 = theme.Text; edge.Color = theme.Secondary or theme.Text
    end
    local sides = {Right=true, Left=true, Top=true, Bottom=true}
    local positions = {"Right", "Left", "Top", "Bottom"}
    preview.Position = sides[params.Position] and params.Position or "Right"
    local slideTween, coverTween, transitionToken = nil, nil, 0
    local dragPanelTween, dragTabTween, markerTween
    local function stopDragTweens()
        if dragPanelTween then dragPanelTween:Cancel(); dragPanelTween = nil end
        if dragTabTween then dragTabTween:Cancel(); dragTabTween = nil end
        if markerTween then markerTween:Cancel(); markerTween = nil end
    end
    local function blocked(side)
        local sub = backend.SubTabPanelPosition
        return side == backend.TabPanelPosition or (type(sub) == "string" and sub:sub(1,6) ~= "Inside" and side == sub)
    end
    local horizontalHeight = math.clamp(tonumber(params.HorizontalHeight) or 220, 180, 320)
    local function panelSizeFor(side)
        if side == "Top" or side == "Bottom" then return UDim2.new(1,0,0,horizontalHeight) end
        return UDim2.new(0,width,1,0)
    end
    local function applyPanelLayout(side)
        local horizontal = side == "Top" or side == "Bottom"
        head.Position = UDim2.fromOffset(52,0)
        head.Size = UDim2.new(1,-105,0,46)
        stage.Position = UDim2.fromOffset(50,48)
        stage.Size = horizontal and UDim2.new(0.47,-25,1,-58) or UDim2.new(1,-60,0.66,-48)
        for i, row in ipairs(rowFrames) do
            row.Position = horizontal and UDim2.new(0.49,8,0,54+(i-1)*26) or UDim2.new(0,50,0.66,(i-1)*25)
            row.Size = horizontal and UDim2.new(0.51,-18,0,23) or UDim2.new(1,-60,0,23)
        end
        chamsPane.Position = horizontal and UDim2.new(0.49,8,0,54) or UDim2.new(0,50,0.66,0)
        chamsPane.Size = horizontal and UDim2.new(0.51,-18,0,125) or UDim2.new(1,-60,0,125)
        pageCover.Position, pageCover.Size = chamsPane.Position, chamsPane.Size
    end
    local function panelGeometry(side, shown)
        local gap = shown and 20 or -10
        if side == "Right" then return Vector2.new(0,0), UDim2.new(1,gap,0,0)
        elseif side == "Left" then return Vector2.new(1,0), UDim2.new(0,-gap,0,0)
        elseif side == "Top" then return Vector2.new(0.5,1), UDim2.new(0.5,0,0,-gap)
        else return Vector2.new(0.5,0), UDim2.new(0.5,0,1,gap) end
    end
    local function tabGeometry(side)
        if side == "Right" then return Vector2.new(0,0.5), UDim2.new(1,-3,0.5,0), UDim2.fromOffset(23,52)
        elseif side == "Left" then return Vector2.new(1,0.5), UDim2.new(0,3,0.5,0), UDim2.fromOffset(23,52)
        elseif side == "Top" then return Vector2.new(0.5,1), UDim2.new(0.5,0,0,3), UDim2.fromOffset(52,23)
        else return Vector2.new(0.5,0), UDim2.new(0.5,0,1,-3), UDim2.fromOffset(52,23) end
    end
    local function updateTab()
        local side = preview.Position
        local openIcon = {Right="chevron-left", Left="chevron-right", Top="chevron-down", Bottom="chevron-up"}
        local closedIcon = {Right="chevron-right", Left="chevron-left", Top="chevron-up", Bottom="chevron-down"}
        setNeverZenIcon(tabIcon, (preview.Open and openIcon or closedIcon)[side])
        tab.AnchorPoint, tab.Position, tab.Size = tabGeometry(side)
    end
    local function applyDock()
        stopDragTweens()
        transitionToken += 1
        if slideTween then slideTween:Cancel(); slideTween = nil end
        if coverTween then coverTween:Cancel(); coverTween = nil end
        panel.AnchorPoint, panel.Position = panelGeometry(preview.Position, preview.Open)
        panel.Size = panelSizeFor(preview.Position)
        applyPanelLayout(preview.Position)
        panel.Visible = preview.Open
        veil.BackgroundTransparency = preview.Open and 1 or 0
        updateTab()
    end
    local settleDock
    function preview:SetPosition(side)
        if not sides[side] or blocked(side) then return false end
        if self.Position ~= side then
            if settleDock then settleDock(side) else self.Position = side; applyDock() end
        end
        return true
    end
    function preview:ResolvePosition()
        if not blocked(self.Position) then return end
        for _, side in ipairs(positions) do
            if not blocked(side) then self:SetPosition(side); return end
        end
    end
    backend.ESPPreviewLayoutChanged = function() if panel.Parent then preview:ResolvePosition() end end
    local positionControl = {}
    function positionControl:GetValue() return preview.Position end
    function positionControl:SetValue(value) preview:SetPosition(value); preview:ResolvePosition() end
    Sealz.Flags.ESPPreviewPosition = positionControl
    local marker = make("Frame", root, {Name="ESPPreviewDropPreview", AnchorPoint=Vector2.new(0.5,0.5), Size=UDim2.fromOffset(120,80), BackgroundColor3=Color3.new(1,1,1), BackgroundTransparency=0.9, BorderSizePixel=0, Visible=false, ZIndex=1950})
    make("UICorner", marker, {CornerRadius=UDim.new(0,10)})
    local markerStroke = make("UIStroke", marker, {Color=Color3.new(1,1,1), Transparency=0.45})
    local function nearestEdge(point)
        local p, size = root.AbsolutePosition, root.AbsoluteSize
        local x, y = math.clamp(point.X,p.X,p.X+size.X), math.clamp(point.Y,p.Y,p.Y+size.Y)
        local scores = {Left=(point-Vector2.new(p.X,y)).Magnitude, Right=(point-Vector2.new(p.X+size.X,y)).Magnitude,
            Top=(point-Vector2.new(x,p.Y)).Magnitude, Bottom=(point-Vector2.new(x,p.Y+size.Y)).Magnitude}
        local best, distance = "Right", math.huge
        for _, side in ipairs(positions) do if scores[side] < distance then best, distance = side, scores[side] end end
        return best
    end
    local function showMarker(side)
        -- Same centred drop preview and Quint transition as the subtab panel.
        local pos
        if side == "Right" then pos = UDim2.new(1,20+width/2,0.5,0)
        elseif side == "Left" then pos = UDim2.new(0,-20-width/2,0.5,0)
        elseif side == "Top" then pos = UDim2.new(0.5,0,0,-20-horizontalHeight/2)
        else pos = UDim2.new(0.5,0,1,20+horizontalHeight/2) end
        local size = panelSizeFor(side)
        local color = blocked(side) and Color3.fromRGB(255,90,90) or Color3.new(1,1,1)
        marker.BackgroundColor3, markerStroke.Color = color, color
        if marker.Visible then
            if markerTween then markerTween:Cancel() end
            markerTween = tween:Create(marker, TweenInfo.new(0.32,Enum.EasingStyle.Quint,Enum.EasingDirection.Out), {Position=pos, Size=size})
            markerTween:Play()
        else
            marker.AnchorPoint, marker.Position, marker.Size = Vector2.new(0.5,0.5), pos, size
            marker.Visible = true
        end
    end
    local dockDragging, dockStart, dockTouch, dockCandidate, dockMoved, dockFromTab = false, nil, nil, nil, false, false
    local function viewportScale()
        local scaleObject = root:FindFirstChild("NeverZenViewportScale")
        return math.max(scaleObject and scaleObject.Scale or 1, 0.01)
    end
    settleDock = function(side)
        stopDragTweens()
        transitionToken += 1
        local token = transitionToken
        if slideTween then slideTween:Cancel(); slideTween = nil end
        if coverTween then coverTween:Cancel(); coverTween = nil end
        if side and sides[side] and not blocked(side) then preview.Position = side end
        if blocked(preview.Position) then
            for _, candidate in ipairs(positions) do if not blocked(candidate) then preview.Position = candidate; break end end
        end
        local scale = viewportScale()
        local rootPos = root.AbsolutePosition
        local panelPos, panelSize = panel.AbsolutePosition, panel.AbsoluteSize
        local tabPos, tabSize = tab.AbsolutePosition, tab.AbsoluteSize
        local panelAnchor, panelTarget = panelGeometry(preview.Position, preview.Open)
        local targetPanelSize = panelSizeFor(preview.Position)
        local tabAnchor, tabTarget, tabTargetSize = tabGeometry(preview.Position)
        panel.AnchorPoint = panelAnchor
        panel.Position = UDim2.fromOffset((panelPos.X-rootPos.X+panelSize.X*panelAnchor.X)/scale, (panelPos.Y-rootPos.Y+panelSize.Y*panelAnchor.Y)/scale)
        applyPanelLayout(preview.Position)
        updateTab()
        tab.AnchorPoint = tabAnchor
        tab.Position = UDim2.fromOffset((tabPos.X-rootPos.X+tabSize.X*tabAnchor.X)/scale, (tabPos.Y-rootPos.Y+tabSize.Y*tabAnchor.Y)/scale)
        local motion = TweenInfo.new(0.32,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
        dragPanelTween = tween:Create(panel, motion, {Position=panelTarget, Size=targetPanelSize})
        dragTabTween = tween:Create(tab, motion, {Position=tabTarget, Size=tabTargetSize})
        dragPanelTween:Play(); dragTabTween:Play()
        coverTween = tween:Create(veil, TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.Out), {BackgroundTransparency=preview.Open and 1 or 0})
        coverTween:Play()
        if not preview.Open then task.delay(0.32,function() if panel.Parent and token == transitionToken and not preview.Open then panel.Visible = false end end) end
    end
    local function beginDock(i, fromTab)
        if not backend.Signal:Get() then return end
        if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
        dockDragging, dockMoved, dockFromTab = true, false, fromTab
        dockTouch = i.UserInputType == Enum.UserInputType.Touch and i or nil
        dockStart = Vector2.new(i.Position.X,i.Position.Y)
        dockCandidate = nil
    end
    tab.Active = true; head.Active = true
    connect(tab.InputBegan, function(i) beginDock(i,true) end)
    connect(head.InputBegan, function(i) beginDock(i,false) end)
    connect(input.InputChanged, function(i)
        if not dockDragging or (dockTouch and i ~= dockTouch) or (not dockTouch and i.UserInputType ~= Enum.UserInputType.MouseMovement) then return end
        local point = Vector2.new(i.Position.X,i.Position.Y)
        if not dockMoved and (point-dockStart).Magnitude < 7 then return end
        dockMoved = true
        local candidate = nearestEdge(point)
        if dockCandidate ~= candidate or not marker.Visible then
            dockCandidate = candidate
            showMarker(candidate)
        end
    end)
    connect(input.InputEnded, function(i)
        if not dockDragging or (dockTouch and i ~= dockTouch) or (not dockTouch and i.UserInputType ~= Enum.UserInputType.MouseButton1) then return end
        dockDragging = false; dockTouch = nil; marker.Visible = false
        if dockMoved then
            if dockCandidate and not blocked(dockCandidate) and dockCandidate ~= preview.Position then preview:SetPosition(dockCandidate) end
        elseif dockFromTab then preview:SetOpen(not preview.Open) end
        dockCandidate = nil
    end)
    local menuFadeTweens = {}
    local menuFadeGeneration = 0
    local function captureMenuFade()
        local saved = {}
        local objects = panel:GetDescendants()
        table.insert(objects,panel); table.insert(objects,tab); table.insert(objects,tabIcon)
        for _, object in ipairs(objects) do
            if object ~= veil and object ~= pageCover then
                local properties = {}
                if object:IsA("GuiObject") then properties.BackgroundTransparency = object.BackgroundTransparency end
                if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                    properties.TextTransparency = object.TextTransparency
                    properties.TextStrokeTransparency = object.TextStrokeTransparency
                end
                if object:IsA("ImageLabel") or object:IsA("ImageButton") or object:IsA("ViewportFrame") then properties.ImageTransparency = object.ImageTransparency end
                if object:IsA("UIStroke") then properties.Transparency = object.Transparency end
                if next(properties) then saved[object] = properties end
            end
        end
        return saved
    end
    local function fadeWithMenu(visible)
        menuFadeGeneration += 1
        local generation = menuFadeGeneration
        for _, animation in ipairs(menuFadeTweens) do animation:Cancel() end
        table.clear(menuFadeTweens)
        if not visible then
            if pageTween then pageTween:Cancel(); pageTween=nil end
            if coverTween then coverTween:Cancel(); coverTween=nil end
            pageCover.BackgroundTransparency=1; veil.BackgroundTransparency=1
            if not preview.Open then panel.Visible=false end
        end
        if not menuFadeOriginal then menuFadeOriginal = captureMenuFade() end
        local duration = NeverZenAnimationTime(Twnf.Time)
        local immediate = not Sealz.InterfaceAnimations
        local info = TweenInfo.new(duration,Twnf.EasingStyle,Twnf.EasingDirection)
        for object, original in pairs(menuFadeOriginal) do
            if object.Parent then
                local target = {}
                for property, value in pairs(original) do target[property] = visible and value or 1 end
                if immediate then
                    for property, value in pairs(target) do object[property]=value end
                else
                    local animation=tween:Create(object,info,target)
                    table.insert(menuFadeTweens,animation); animation:Play()
                end
            end
        end
        if visible then
            task.delay(immediate and 0 or duration,function()
                if panel.Parent and generation == menuFadeGeneration and backend.Signal:Get() then
                    menuFadeOriginal=nil
                    table.clear(menuFadeTweens)
                    preview:Update()
                end
            end)
        end
    end
    backend.Signal:Connect(function(visible)
        if not panel.Parent then return end
        if not visible and marker.Parent then
            dockDragging, dockTouch, dockCandidate = false, nil, nil
            marker.Visible = false
        end
        fadeWithMenu(visible)
    end)
    if not backend.Signal:Get() then fadeWithMenu(false) end
    function preview:SetOpen(value)
        value = value == true
        if self.Open == value then return end
        stopDragTweens()
        panel.Size = panelSizeFor(self.Position)
        applyPanelLayout(self.Position)
        self.Open = value
        transitionToken += 1
        local token = transitionToken
        if slideTween then slideTween:Cancel() end
        if coverTween then coverTween:Cancel() end
        updateTab()
        local slide = value and TweenInfo.new(0.38,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
            or TweenInfo.new(0.22,Enum.EasingStyle.Quad,Enum.EasingDirection.In)
        local cover = value and TweenInfo.new(0.3,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
            or TweenInfo.new(0.2,Enum.EasingStyle.Quad,Enum.EasingDirection.In)
        if value then
            if not panel.Visible then panel.AnchorPoint, panel.Position = panelGeometry(self.Position, false); veil.BackgroundTransparency = 0 end
            panel.Visible = true
            self:Update()
        end
        local _, destination = panelGeometry(self.Position, value)
        slideTween = tween:Create(panel, slide, {Position = destination})
        coverTween = tween:Create(veil, cover, {BackgroundTransparency = value and 1 or 0})
        slideTween:Play(); coverTween:Play()
        if not value then task.delay(0.24,function() if panel.Parent and token == transitionToken and not self.Open then panel.Visible = false end end) end
    end
    function preview:SetView(newYaw, newZoom) yaw = tonumber(newYaw) or yaw; zoom = math.clamp(tonumber(newZoom) or zoom,0.6,2.6); layout() end
    function preview:Destroy()
        for _, c in ipairs(connections) do c:Disconnect() end
        table.clear(connections)
        menuFadeGeneration += 1
        for _, animation in ipairs(menuFadeTweens) do animation:Cancel() end
        table.clear(menuFadeTweens); menuFadeOriginal=nil
        if pageTween then pageTween:Cancel() end
        for _, animation in pairs(pageButtonTweens) do animation:Cancel() end
        stopDragTweens()
        if slideTween then slideTween:Cancel() end
        if coverTween then coverTween:Cancel() end
        backend.ESPPreviewLayoutChanged = nil
        if Sealz.Flags.ESPPreviewPosition == positionControl then Sealz.Flags.ESPPreviewPosition = nil end
        for flag, control in pairs(ownControls) do if Sealz.Flags[flag] == control then Sealz.Flags[flag] = nil end end
        marker:Destroy(); panel:Destroy(); tab:Destroy()
        if window.ESPPreview == self then window.ESPPreview = nil end
    end
    local drag, lastX, touch, lastClick = false, 0, nil, 0
    connect(grab.InputBegan, function(i)
        if not backend.Signal:Get() then return end
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            drag = true; touch = i.UserInputType == Enum.UserInputType.Touch and i or nil; lastX = i.Position.X
            if os.clock()-lastClick < 0.3 then yaw,zoom = 0,1; layout() end; lastClick = os.clock()
        end
    end)
    connect(input.InputChanged, function(i)
        if drag and ((touch and i == touch) or (not touch and i.UserInputType == Enum.UserInputType.MouseMovement)) then yaw += math.rad(i.Position.X-lastX)*0.8; lastX = i.Position.X; layout()
        elseif i.UserInputType == Enum.UserInputType.MouseWheel and preview.Open then
            local p = input:GetMouseLocation(); local a,s = stage.AbsolutePosition,stage.AbsoluteSize
            if p.X >= a.X and p.X <= a.X+s.X and p.Y >= a.Y and p.Y <= a.Y+s.Y then zoom = math.clamp(zoom*(1+i.Position.Z*0.1),0.6,2.6); layout() end
        end
    end)
    connect(input.InputEnded, function(i) if i == touch or (not touch and i.UserInputType == Enum.UserInputType.MouseButton1) then drag = false; touch = nil end end)
    local refreshTween
    connect(refresh.MouseButton1Click, function()
        if refreshTween then refreshTween:Cancel() end
        refreshIcon.Rotation=0
        if Sealz.InterfaceAnimations then
            refreshTween=tween:Create(refreshIcon,TweenInfo.new(NeverZenAnimationTime(0.45),Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{Rotation=360})
            refreshTween:Play()
        end
        preview:Refresh()
    end)
    connect(player.CharacterAdded, function() task.delay(1.2,function() if panel.Parent then preview:Refresh() end end) end)
    local refitQueued = false
    connect(stage:GetPropertyChangedSignal("AbsoluteSize"), function()
        if refitQueued then return end
        refitQueued = true
        task.delay(0.08, function()
            refitQueued = false
            if stage.Parent and model then baseDistance = nil; layout(true) end
        end)
    end)
    connect(root.Destroying, function() preview:Destroy() end)
    preview:ResolvePosition()
    applyDock()
    preview:Refresh()
    task.spawn(function() while panel.Parent do task.wait(0.2); if panel.Parent and preview.Open and root.Visible then preview:Update() end end end)
    return preview
end

function NeverZen.new(config)
    config = config or {}
    local backend = Sealz.new({
        Title = config.Name or "Avernus",
        Description = config.Description or "",
        Logo = config.Logo == nil and "rbxassetid://113673727213113" or config.Logo,
        Keybind = config.Keybind or Enum.KeyCode.RightControl,
        Size = config.Scale or Sealz.Size.Default,
        Blur = config.Acrylic == true,
        ConfigFolder = config.ConfigFolder or "NeverZen",
    })
    if config.LoadingScreen ~= false then
        Sealz.StartupLoading = true
        local function revealSmoothly(root)
            if not root or not root.Parent then return end
            local objects = root:GetDescendants()
            table.insert(objects, root)
            local motion = TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
            for _, object in ipairs(objects) do
                local parent, shown = object, true
                while parent and parent ~= root do
                    if parent:IsA("GuiObject") and not parent.Visible then shown = false; break end
                    parent = parent.Parent
                end
                if shown then
                    local goals = {}
                    local function fadeProperty(property)
                        local value = object[property]
                        if value < 1 then goals[property] = value; object[property] = 1 end
                    end
                    if object:IsA("GuiObject") then
                        fadeProperty("BackgroundTransparency")
                        if object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
                            fadeProperty("TextTransparency")
                            fadeProperty("TextStrokeTransparency")
                        elseif object:IsA("ImageLabel") or object:IsA("ImageButton") then
                            fadeProperty("ImageTransparency")
                        end
                        if object:IsA("ScrollingFrame") then fadeProperty("ScrollBarImageTransparency") end
                    elseif object:IsA("UIStroke") or object:IsA("UIShadow") then
                        fadeProperty("Transparency")
                    end
                    if next(goals) then TweenService:Create(object, motion, goals):Play() end
                end
            end
            root.Visible = true
        end
        for _, watermark in ipairs(Sealz.Watermarks) do
            if watermark.Root and watermark.Root.Parent then watermark.Root.Visible = false end
        end
        -- Startup animation adapted from the supplied Compkiller loader.
        local cover = Instance.new("Frame")
        cover.Name = "NeverZenStartup"
        cover.AnchorPoint = Vector2.new(0.5, 0.5)
        cover.Position = UDim2.fromScale(0.5, 0.5)
        cover.Size = UDim2.fromScale(1, 1)
        cover.BackgroundColor3 = Color3.new(0, 0, 0)
        cover.BackgroundTransparency = 1
        cover.BorderSizePixel = 0
        cover.Active = true
        cover.ZIndex = 4000
        cover.Parent = Sealz.ScreenGui
        local icon = Instance.new("ImageLabel")
        icon.Name = "LoadingIcon"
        icon.AnchorPoint = Vector2.new(0.5, 0.5)
        icon.BackgroundTransparency = 1
        icon.BorderSizePixel = 0
        icon.Position = UDim2.fromScale(0.5, 0.5)
        icon.Size = UDim2.fromOffset(750, 750)
        icon.ZIndex = 4002
        local iconId = config.LoadingIcon or config.Logo or "rbxassetid://113673727213113"
        icon.Image = tostring(iconId)
        icon.ImageTransparency = 1
        icon.Parent = cover
        local vignette = Instance.new("ImageLabel")
        vignette.Name = "LoadingVignette"
        vignette.AnchorPoint = Vector2.new(0.5, 0.5)
        vignette.Position = UDim2.fromScale(0.5, 0.5)
        vignette.Size = UDim2.fromScale(1, 1)
        vignette.BackgroundTransparency = 1
        vignette.BorderSizePixel = 0
        vignette.Image = "rbxassetid://18720640102"
        vignette.ImageColor3 = Sealz.Theme.Highlight
        vignette.ImageTransparency = 1
        vignette.ZIndex = 4001
        vignette.Parent = cover
        local duration = tonumber(config.LoadingDuration) or 2.5
        if duration ~= duration or duration == math.huge or duration == -math.huge then duration = 2.5 end
        duration = math.clamp(duration, 0, 30)
        backend.Root.Visible = false
        TweenService:Create(cover, TweenInfo.new(0.55, Enum.EasingStyle.Quint), {BackgroundTransparency = 0.5}):Play()
        task.delay(0.5, function()
            if not cover.Parent then return end
            TweenService:Create(icon, TweenInfo.new(0.75, Enum.EasingStyle.Quint), {
                ImageTransparency = 0.01, Size = UDim2.fromOffset(200, 200),
            }):Play()
            task.delay(0.25, function()
                if not cover.Parent then return end
                TweenService:Create(vignette, TweenInfo.new(5), {ImageTransparency = 0.2}):Play()
                task.delay(duration, function()
                    if not cover.Parent then return end
                    TweenService:Create(vignette, TweenInfo.new(3, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {Size = UDim2.fromScale(2, 2)}):Play()
                    TweenService:Create(icon, TweenInfo.new(0.75, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {ImageTransparency = 1}):Play()
                    TweenService:Create(cover, TweenInfo.new(1.5, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {BackgroundTransparency = 1}):Play()
                    task.delay(0.1, function()
                        if vignette.Parent then TweenService:Create(vignette, TweenInfo.new(1, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut), {ImageTransparency = 1}):Play() end
                    end)
                    task.delay(0.6, function()
                        if backend.Root.Parent and backend.Signal:Get() then revealSmoothly(backend.Root) end
                        Sealz.StartupLoading = false
                        for _, watermark in ipairs(Sealz.Watermarks) do
                            if watermark.Root and watermark.Root.Parent then
                                if watermark.IsVisible then revealSmoothly(watermark.Root) else watermark.Root.Visible = true end
                            end
                        end
                        if cover.Parent then cover.Active = false end
                    end)
                    task.delay(3.1, function() if cover.Parent then cover:Destroy() end end)
                end)
            end)
        end)
    end
    local window = { Config = config, ConfigValues = {}, Tabs = {}, Backend = backend }
    local autoFlagCounts = {}
    local function controlFlag(cfg)
        if cfg.Flag ~= nil then return cfg.Flag end
        local base = cfg.Name
        local count = (autoFlagCounts[base] or 0) + 1
        local flag = count == 1 and base or (base .. "__" .. count)
        while Sealz.Flags[flag] do
            count += 1
            flag = base .. "__" .. count
        end
        autoFlagCounts[base] = count
        return flag
    end
    local function reportCallbackError(name, err)
        local message = tostring(name) .. ": " .. tostring(err)
        warn("[NeverZen] " .. message)
        pcall(function() Sealz:Notification().new({Title = "Callback Error", Content = message, Duration = 8}) end)
    end
    local function track(cfg, value)
        window.ConfigValues[cfg.Name] = value
        if type(cfg.Callback) == "function" then
            local ok, err = pcall(cfg.Callback, value, cfg)
            if not ok then reportCallbackError(cfg.Name, err); error(err, 0) end
        end
    end
    local function options(cfg, defaultName)
        cfg = cfg or {}
        local out = {}
        for k, v in pairs(cfg) do out[k] = v end
        out.Name = tostring(out.Name or defaultName)
        return out
    end
    local function buildSection(menu, cfg)
        cfg = options(cfg, "Section")
        local native = menu:AddSection({ Title = cfg.Name, Icon = cfg.Icon or "" })
        local section = {}
        function section:AddToggle(c)
            c = options(c, "Toggle")
            local row = native:AddLabel(c.Name)
            if c.Tooltip or c.Description then row:ToolTip(tostring(c.Tooltip or c.Description)) end
            local obj = row:AddToggle({ Flag = controlFlag(c), Default = c.Default == true, Callback = function(v) track(c, v) end })
            window.ConfigValues[c.Name] = c.Default == true
            function obj:AddKeybind(bindConfig)
                bindConfig = options(bindConfig, c.Name .. " Key")
                local bind = row:AddKeybind({
                    Flag = controlFlag(bindConfig),
                    Default = bindConfig.Default,
                    Mode = bindConfig.Mode or "Toggle",
                    Blacklist = bindConfig.Blacklist or {},
                    ListName = bindConfig.Name,
                    ListIcon = bindConfig.Icon or c.Icon,
                    Callback = function(key) track(bindConfig, key) end,
                })
                window.ConfigValues[bindConfig.Name] = bindConfig.Default
                return bind
            end
            return withVisible(obj, row)
        end
        function section:AddSlider(c)
            c = options(c, "Slider")
            local row = native:AddLabel(c.Name)
            if c.Tooltip or c.Description then row:ToolTip(tostring(c.Tooltip or c.Description)) end
            local min, max = tonumber(c.Min) or 0, tonumber(c.Max) or 100
            if max <= min then max = min + 1 end
            local obj = row:AddSlider({ Flag = controlFlag(c), Min = min, Max = max,
                Default = c.Default == nil and min or c.Default, Rounding = c.Round or 0,
                Type = c.Type or "", Size = c.Size or 150, Callback = function(v) track(c, v) end })
            return withVisible(obj, row)
        end
        function section:AddDropdown(c)
            c = options(c, "Dropdown")
            local row = native:AddLabel(c.Name)
            if c.Tooltip or c.Description then row:ToolTip(tostring(c.Tooltip or c.Description)) end
            local default = c.Default
            if c.Multi then
                local map = {}
                if type(default) == "table" then
                    for k, v in pairs(default) do
                        if type(k) == "number" then map[v] = true elseif v then map[k] = true end
                    end
                elseif default ~= nil then map[default] = true end
                default = map
            end
            local obj = row:AddDropdown({ Flag = controlFlag(c), Values = c.Values or {},
                Default = default, Multi = c.Multi == true, SearchBar = c.Search == true,
                Callback = function(v) track(c, v) end })
            return withVisible(obj, row)
        end
        function section:AddMultiDropdown(c)
            c = options(c, "Dropdown")
            c.Multi = true
            return self:AddDropdown(c)
        end
        function section:AddTextbox(c)
            c = options(c, "Textbox")
            local row = native:AddLabel(c.Name)
            if c.Tooltip or c.Description then row:ToolTip(tostring(c.Tooltip or c.Description)) end
            local obj = row:AddInput({ Flag = controlFlag(c), Default = c.Default or "",
                Placeholder = c.Placeholder or c.PlaceholderText or "Type here...",
                Numeric = c.Numeric == true, Callback = function(v) track(c, v) end })
            window.ConfigValues[c.Name] = c.Default or ""
            return withVisible(obj, row)
        end
        function section:AddKeybind(c)
            c = options(c, "Keybind")
            local row = native:AddLabel(c.Name)
            if c.Tooltip or c.Description then row:ToolTip(tostring(c.Tooltip or c.Description)) end
            local obj = row:AddKeybind({ Flag = controlFlag(c), Default = c.Default,
                Mode = c.Mode, Blacklist = c.Blacklist or {}, ListName = c.Name, ListIcon = c.Icon,
                Callback = function(v) track(c, v) end })
            window.ConfigValues[c.Name] = c.Default
            return withVisible(obj, row)
        end
        function section:AddColorPicker(c)
            c = options(c, "Color Picker")
            local row = native:AddLabel(c.Name)
            if c.Tooltip or c.Description then row:ToolTip(tostring(c.Tooltip or c.Description)) end
            local obj = row:AddColorPicker({ Flag = controlFlag(c),
                Default = c.Default or Color3.new(1, 1, 1), Callback = function(v) track(c, v) end })
            window.ConfigValues[c.Name] = c.Default or Color3.new(1, 1, 1)
            return withVisible(obj, row)
        end
        function section:AddLabel(text)
            local row = native:AddLabel(tostring(text or ""))
            return { SetValue = function(_, value) row:SetText(tostring(value)) end,
                Visible = function(_, value) row:SetVisible(value == true) end }
        end
        function section:AddParagraph(title, text)
            local label = native:AddParagraph(tostring(title or "") .. "\n" .. tostring(text or ""))
            return { SetValue = function(_, t, body) label:SetText(tostring(t or "") .. "\n" .. tostring(body or "")) end }
        end
        function section:AddDivider() native:Separator() end
        function section:AddButton(c)
            c = options(c, "Button")
            native:AddButton(c.Name, c.Icon or "", function()
                if type(c.Callback) == "function" then
                    local ok, err = pcall(c.Callback)
                    if not ok then reportCallbackError(c.Name, err) end
                end
            end)
        end
        return section
    end
    function window:AddTab(c)
        c = options(c, "Example")
        local order = #self.Tabs + 1
        local facade = { Name = c.Name }
        local nativeTab, kind, left, right
        local function activate(tab)
            backend.PreviousTab = backend.CurrentTab
            backend.CurrentTab = tab.TabId
            for _, candidate in ipairs(backend.Tabs) do
                candidate.Signal:Fire(candidate == tab)
            end
        end
        local function ensureTab(withSubtabs)
            if nativeTab then
                if withSubtabs and kind ~= "extended" then
                    error("Create subtabs before adding sections directly to the same tab", 2)
                end
                return nativeTab
            end
            kind = withSubtabs and "extended" or "standard"
            nativeTab = withSubtabs and backend:AddExtendTab(c.Name, c.Icon) or backend:AddTab(c.Name, c.Icon)
            nativeTab.Root.LayoutOrder = order
            facade.Backend = nativeTab
            if backend.AutoSettingsFirst then
                backend.AutoSettingsFirst = false
                activate(nativeTab)
            end
            if order == 1 and not window.FirstUserTabSelected then
                window.FirstUserTabSelected = true
                activate(nativeTab)
            end
            return nativeTab
        end
        function facade:AddSection(sc)
            sc = sc or {}
            local tab = ensureTab(false)
            if not left then
                local container = kind == "extended" and tab:Add("Main") or tab
                left, right = container:AddMenu(), container:AddMenu()
            end
            return buildSection(string.lower(tostring(sc.Position or "left")) == "right" and right or left, sc)
        end
        function facade:AddSubTab(sub)
            sub = options(sub, "SubTab")
            local tab = ensureTab(true)
            local native = tab:Add(sub.Name, sub.Icon)
            local l, r = native:AddMenu(), native:AddMenu()
            local result = { Name = sub.Name, Backend = native }
            function result:AddSection(sc)
                sc = sc or {}
                return buildSection(string.lower(tostring(sc.Position or "left")) == "right" and r or l, sc)
            end
            return result
        end
        facade.AddSubtub = facade.AddSubTab
        table.insert(self.Tabs, facade)
        return facade
    end
    function window:GetTab(name)
        for _, tab in ipairs(self.Tabs) do if tab.Name == name then return tab end end
    end
    function window:CreateESPPreview(params)
        if self.ESPPreview then self.ESPPreview:Destroy() end
        self.ESPPreview = NeverZenCreateESPPreview(self, params)
        return self.ESPPreview
    end
    window.Preview = window.CreateESPPreview
    function window:SetVisible(value)
        if backend.Signal:Get() ~= (value == true) then backend:Toggle() end
    end
    function window:Open() self:SetVisible(true) end
    function window:Close() self:SetVisible(false) end
    function window:SetTransparency(value) backend:SetTransparency(value) end
    function window:SetSize(width, height) backend:SetPixelSize(width, height) end
    function window:SetAccentColor(value) backend:SetAccentColor(value) end
    function window:SetTheme(value) return backend:SetTheme(value) end
    function window:SetSearch(value) backend:SetSearch(value) end
    function window:SetTabPanelTransparency(value) backend:SetTabPanelTransparency(value) end
    function window:SetKeybindList(value) backend:CreateKeybindList():SetWindow(value == true) end
    function window:SetKeystrokes(value) backend:CreateKeystrokes():SetWindow(value == true) end
    function window:GetConfigValue(name) return self.ConfigValues[name] end
    function window:Destroy() Sealz.ScreenGui:Destroy() end
    if config.Transparency ~= nil then backend:SetTransparency(config.Transparency) end
    if config.KeybindList then window:SetKeybindList(true) end
    return window
end
function NeverZen:CreateWatermark(config)
    config = config or {}
    local visibility = table.clone(Sealz.WatermarkItems)
    local changed = false
    for field, key in pairs({ShowUser = "Username", ShowGame = "Game", ShowDate = "Date", ShowPlayers = "Players", ShowPing = "Ping", ShowFPS = "FPS", ShowClock = "Clock"}) do
        if config[field] == false and visibility[key] ~= false then
            visibility[key] = false
            changed = true
        end
    end
    if changed then
        local itemsControl = Sealz.Flags.WatermarkItems
        if itemsControl then itemsControl:SetValue(visibility) else Sealz.WatermarkItems = visibility end
    end
    local water = Sealz:Watermark()
    water.new("", tostring(config.Name or "avernus"))
    do
        local player = game:GetService("Players").LocalPlayer
        water.new(player and ("avatar:" .. tostring(player.UserId)) or "person", player and player.Name or "")
    end
    local players = game:GetService("Players")
    local gameItem = water.new("gameicon:" .. tostring(game.GameId), "Place " .. tostring(game.PlaceId))
    local dateItem = water.new("calendar", os.date("%d.%m.%Y"))
    local playersItem = water.new("users", tostring(#players:GetPlayers()) .. " players")
    if gameItem then
        task.spawn(function()
            local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
            if ok and info and type(info.Name) == "string" and info.Name ~= "" and Sealz.ScreenGui.Parent then
                gameItem:SetText(info.Name)
            end
        end)
    end
    if dateItem or playersItem then
        task.spawn(function()
            while Sealz.ScreenGui.Parent do
                if dateItem then dateItem:SetText(Sealz:WatermarkDate()) end
                if playersItem then playersItem:SetText(tostring(#players:GetPlayers()) .. " players") end
                task.wait(1)
            end
        end)
    end
    do
        local pingItem = water.new("wifi", "-- ms")
        task.spawn(function()
            while Sealz.ScreenGui.Parent do
                local player = players.LocalPlayer
                local ok, ping = pcall(function()
                    return player and player:GetNetworkPing()
                end)
                if ok and type(ping) == "number" and ping == ping and ping >= 0 and ping < math.huge then
                    pingItem:SetText(tostring(math.floor(ping * 1000 + 0.5)) .. " ms")
                else
                    pingItem:SetText("-- ms")
                end
                task.wait(1)
            end
        end)
    end
    do
        local fps = water.new("gauge", "FPS")
        local elapsed, frames = 0, 0
        local connection
        connection = game:GetService("RunService").Heartbeat:Connect(function(dt)
            if not Sealz.ScreenGui.Parent then connection:Disconnect(); return end
            elapsed += dt
            frames += 1
            if elapsed >= 1 then
                fps:SetText(tostring(math.floor(frames / elapsed + 0.5)) .. " FPS")
                elapsed, frames = 0, 0
            end
        end)
    end
    do
        local clock = water.new("clock", os.date("%H:%M"))
        task.spawn(function()
            while Sealz.ScreenGui.Parent do
                clock:SetText(Sealz:WatermarkTime())
                task.wait(1)
            end
        end)
    end
    return water
end
NeverZen._backend = Sealz
return NeverZen
end)()

-- Library only: no demo/showcase code below.
-- Use as a ModuleScript (require) or via loadstring(...)() -- returns the library table.
return NeverZen
