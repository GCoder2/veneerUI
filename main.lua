--!nonstrict
--[[
	VENEER v1.1 · tek dosya executor-safe UI kit
	Lisans: MIT · Yazar: sen

	Hızlı başlangıç:
	  local Lib = loadstring(game:HttpGet("RAW_LINK"))()
	  local UI  = Lib:Init({ Title = "Script" })
	  local t   = UI:Tab({ Name = "Ana" })
	  local s   = t:Section({ Name = "Genel" })
	  s:Toggle({ Text = "ESP", Flag = "ESP", Callback = fn })
	  s:Slider({ Text = "Hız", Min = 16, Max = 200, Default = 50, Flag = "Speed" })
	  s:Button({ Text = "Uygula", Description = "açıklama", Callback = fn })
	  print(Lib.Flags.Speed)
]]

local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local SoundService     = game:GetService("SoundService")
local Lighting         = game:GetService("Lighting")
local RunService       = game:GetService("RunService")
local LocalPlayer      = Players.LocalPlayer

local Lib = {}
Lib.Name, Lib.Version = "Veneer", "1.1.0"
Lib.Flags, Lib.Options, Lib.Registry, Lib.Log = {}, {}, {}, {}
Lib._deps, Lib._conns, Lib._windows, Lib._sources = {}, {}, {}, {}

--=====================================================================
-- §0  KALICI DEPO
--=====================================================================
local genv = (typeof(getgenv) == "function" and getgenv()) or _G
local Store = genv.__VENEER
if type(Store) ~= "table" then
	Store = { probe = nil, sources = {}, flags = Lib.Flags, options = Lib.Options, themes = {}, profile = "default" }
	genv.__VENEER = Store
end
Lib._store = Store
Lib.Sources = Store.sources

--=====================================================================
-- §1  UTIL
--=====================================================================
local Util = {}
Lib._util = Util
Util.Speed = 1

function Util.log(level, fmt, ...)
	local line = ("[VNR/%s] "):format(level) .. (select("#", ...) > 0 and fmt:format(...) or fmt)
	table.insert(Lib.Log, line)
	if #Lib.Log > 300 then table.remove(Lib.Log, 1) end
	if level == "err" then warn(line) end
end

function Util.safe(fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then Util.log("err", "%s", tostring(err)) end
	return ok, err
end

function Util.track(conn)
	table.insert(Lib._conns, conn)
	return conn
end

function Util.create(class, props, children)
	local inst = Instance.new(class)
	local parent
	if props then
		for k, v in props do
			if k == "Parent" then parent = v
			elseif k == "Events" then
				for evt, fn in v do Util.track(inst[evt]:Connect(fn)) end
			else inst[k] = v end
		end
	end
	if children then for _, c in children do c.Parent = inst end end
	inst.Parent = parent
	return inst
end

function Util.tween(inst, props, duration, style, dir)
	local d = Lib.Style.ReducedMotion and 0 or (duration or 0.16) / math.max(Lib.Style.AnimSpeed, 0.05)
	local t = TweenService:Create(inst, TweenInfo.new(d, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

function Util.corner(inst, r)
	if Lib.Style.Plain then return end
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r or Lib.Style.Rounded); c.Parent = inst
	return c
end

function Util.stroke(inst, color, thick, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or Lib.Theme:Get("Border"); s.Thickness = thick or 1
	s.Transparency = transparency or 0; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function Util.pad(inst, t, r, b, l)
	local p = Instance.new("UIPadding")
	p.PaddingTop, p.PaddingRight, p.PaddingBottom, p.PaddingLeft =
		UDim.new(0, t or 0), UDim.new(0, r or 0), UDim.new(0, b or 0), UDim.new(0, l or 0)
	p.Parent = inst
	return p
end

function Util.list(inst, dir, padding, halign, valign)
	local l = Instance.new("UIListLayout")
	l.FillDirection = dir or Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, padding or 6)
	if halign then l.HorizontalAlignment = halign end
	if valign then l.VerticalAlignment = valign end
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = inst
	return l
end

function Util.clampToViewport(frame)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	local a, sz = frame.AbsolutePosition, frame.AbsoluteSize
	frame.Position = UDim2.fromOffset(
		math.clamp(a.X, 0, math.max(0, vp.X - sz.X)),
		math.clamp(a.Y, 0, math.max(0, vp.Y - sz.Y))
	)
end

function Util.ripple(btn)
	if Lib.Style.Plain or Lib.Style.ReducedMotion then return end
	local r = Instance.new("Frame")
	r.BackgroundColor3 = Lib.Theme:Get("Text"); r.BackgroundTransparency = 0.72
	r.AnchorPoint = Vector2.new(0.5, 0.5); r.Size = UDim2.fromOffset(0, 0)
	r.Position = UDim2.fromScale(0.5, 0.5); r.BorderSizePixel = 0; r.ZIndex = btn.ZIndex + 1
	Instance.new("UICorner", r).CornerRadius = UDim.new(1, 0)
	r.Parent = btn
	Util.tween(r, { Size = UDim2.fromOffset(btn.AbsoluteSize.X * 1.8, btn.AbsoluteSize.X * 1.8), BackgroundTransparency = 1 }, 0.5)
	task.delay(0.55, function() if r.Parent then r:Destroy() end end)
end

Lib.Sound = { Enabled = true, Volume = 0.25, Click = "rbxassetid://6895079853", Toggle = "rbxassetid://6895079853" }
function Lib._play(kind)
	if not Lib.Sound.Enabled or Lib.Style.ReducedMotion then return end
	local id = Lib.Sound[kind or "Click"]
	Util.safe(function()
		local s = Instance.new("Sound")
		s.SoundId = id; s.Volume = Lib.Sound.Volume; s.Parent = SoundService
		s:Play(); task.delay(2, function() s:Destroy() end)
	end)
end

--=====================================================================
-- §2  TEMA
--=====================================================================
local Theme = {}
Lib.Theme = Theme
Theme.Current = "Dark"
Theme._binds = {}

Theme.Fonts = { Regular = Enum.Font.Gotham, Medium = Enum.Font.GothamMedium, Bold = Enum.Font.GothamBold, Mono = Enum.Font.Code }
Theme.FontMap = { "Gotham", "GothamMedium", "GothamBold", "Code", "Arial", "Roboto", "RobotoMono" }
Theme.Radius = { Small = 6, Medium = 10, Large = 16, Pill = 999 }

Theme.Palette = {
	Dark = {
		Window = Color3.fromHex("#0E0E13"), Surface = Color3.fromHex("#16161E"), SurfaceAlt = Color3.fromHex("#1F1F2A"),
		Hover = Color3.fromHex("#272736"), Border = Color3.fromHex("#2D2D3E"), Accent = Color3.fromHex("#7C5CFF"),
		Accent2 = Color3.fromHex("#5CF0C0"), Text = Color3.fromHex("#F4F4F9"), SubText = Color3.fromHex("#9C9CB4"),
		Muted = Color3.fromHex("#6B6B84"), Success = Color3.fromHex("#4ADE80"), Warn = Color3.fromHex("#FBBF24"),
		Danger = Color3.fromHex("#F87171"), Shadow = Color3.fromHex("#000000"),
	},
	Light = {
		Window = Color3.fromHex("#F8F8FC"), Surface = Color3.fromHex("#FFFFFF"), SurfaceAlt = Color3.fromHex("#EFEFF6"),
		Hover = Color3.fromHex("#E3E3EF"), Border = Color3.fromHex("#D7D7E5"), Accent = Color3.fromHex("#5B3DF5"),
		Accent2 = Color3.fromHex("#0EA5A0"), Text = Color3.fromHex("#15151D"), SubText = Color3.fromHex("#5B5B72"),
		Muted = Color3.fromHex("#8A8AA1"), Success = Color3.fromHex("#16A34A"), Warn = Color3.fromHex("#B45309"),
		Danger = Color3.fromHex("#DC2626"), Shadow = Color3.fromHex("#000000"),
	},
	Midnight = {
		Window = Color3.fromHex("#070B14"), Surface = Color3.fromHex("#0D1424"), SurfaceAlt = Color3.fromHex("#152036"),
		Hover = Color3.fromHex("#1D2B47"), Border = Color3.fromHex("#243350"), Accent = Color3.fromHex("#38BDF8"),
		Accent2 = Color3.fromHex("#A78BFA"), Text = Color3.fromHex("#EAF2FF"), SubText = Color3.fromHex("#8FA6C8"),
		Muted = Color3.fromHex("#5F7699"), Success = Color3.fromHex("#34D399"), Warn = Color3.fromHex("#FCD34D"),
		Danger = Color3.fromHex("#FB7185"), Shadow = Color3.fromHex("#000000"),
	},
	Rose = {
		Window = Color3.fromHex("#150E13"), Surface = Color3.fromHex("#1F131C"), SurfaceAlt = Color3.fromHex("#2B1A27"),
		Hover = Color3.fromHex("#382334"), Border = Color3.fromHex("#41293D"), Accent = Color3.fromHex("#F472B6"),
		Accent2 = Color3.fromHex("#FDBA74"), Text = Color3.fromHex("#FDF2F8"), SubText = Color3.fromHex("#C7A3BA"),
		Muted = Color3.fromHex("#96748A"), Success = Color3.fromHex("#4ADE80"), Warn = Color3.fromHex("#FBBF24"),
		Danger = Color3.fromHex("#FB7185"), Shadow = Color3.fromHex("#000000"),
	},
}

Theme.Custom = Store.themes
Theme.Names = { "Dark", "Light", "Midnight", "Rose" }

function Theme:Get(key)
	local p = Theme.Palette[Theme.Current] or Theme.Palette.Dark
	return p[key] or Color3.new(1, 1, 1)
end
function Theme:Hex(key) return "#" .. self:Get(key):ToHex() end

function Theme:Bind(key, inst, prop)
	table.insert(self._binds, { key = key, inst = inst, prop = prop })
	inst[prop] = self:Get(key)
end

function Theme:Set(name)
	if not Theme.Palette[name] and not Theme.Custom[name] then return end
	Theme.Current = name
	for _, b in Theme._binds do
		if b.inst.Parent then Util.safe(function() b.inst[b.prop] = Theme:Get(b.key) end) end
	end
end

function Theme:SaveCustom(name)
	if type(name) ~= "string" or name == "" then return end
	Theme.Custom[name] = table.clone(Theme.Palette[Theme.Current])
	if not table.find(Theme.Names, name) then table.insert(Theme.Names, name) end
end

function Theme:GetAll()
	local out = {}
	for _, n in Theme.Names do table.insert(out, n) end
	for n in Theme.Custom do if not table.find(out, n) then table.insert(out, n) end end
	return out
end

--=====================================================================
-- §3  i18n
--=====================================================================
local I18n = {}
Lib.I18n = I18n
I18n.Locale = "tr"
I18n.Dict = {
	tr = {
		close = "Kapat", minimize = "Küçült", lock = "Kilitle", search = "Ara...",
		command_palette = "Komut Paleti", notifications = "Bildirimler", settings = "Ayarlar",
		theme_editor = "Tema Editörü", keybinds = "Kısayollar",
		save = "Kaydet", load = "Yükle", reset = "Sıfırla", export = "Dışa Aktar", import = "İçe Aktar",
		undo = "Geri Al", redo = "Yinele", none = "Yok", empty = "Kayıt yok",
		profile = "Profil", auto_save = "Otomatik Kaydet",
	},
	en = {
		close = "Close", minimize = "Minimize", lock = "Lock", search = "Search...",
		command_palette = "Command Palette", notifications = "Notifications", settings = "Settings",
		theme_editor = "Theme Editor", keybinds = "Keybinds",
		save = "Save", load = "Load", reset = "Reset", export = "Export", import = "Import",
		undo = "Undo", redo = "Redo", none = "None", empty = "Nothing here",
		profile = "Profile", auto_save = "Auto Save",
	},
}
function I18n:t(key) return (I18n.Dict[I18n.Locale] and I18n.Dict[I18n.Locale][key]) or key end
function I18n:Set(loc) if I18n.Dict[loc] then I18n.Locale = loc end end

--=====================================================================
-- §4  ORTAM SONDASI  (UI'dan ÖNCE)
--=====================================================================
local Env = {}
Lib.Env = Env
Env.Report, Env.Degraded, Env.Score, Env.Done = {}, {}, 0, false
Env.THRESHOLD = 70

local WEIGHTS = { guiParent = 40, fsWrite = 10, fsRead = 10, clipboard = 6, net = 12, loadstring = 12, protect = 8, identity = 4 }

local function probeFrame()
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(2, 2); f.Visible = false; f.Name = "VNR_PROBE"
	return f
end

local CHAINS = {
	guiParent = {
		{ name = "gethui", run = function()
			if typeof(gethui) ~= "function" then return false, "yok" end
			local ok, hui = pcall(gethui)
			if not ok or typeof(hui) ~= "Instance" then return false, "geçersiz" end
			local f = probeFrame()
			local ok2 = pcall(function() f.Parent = hui end)
			local good = ok2 and f.Parent == hui
			f:Destroy(); return good, good and hui or "yazılamadı"
		end },
		{ name = "protect+CoreGui", run = function()
			local f = probeFrame()
			local fn = (syn and syn.protect_gui) or protectgui
			if typeof(fn) == "function" then pcall(fn, f) end
			local ok = pcall(function() f.Parent = game:GetService("CoreGui") end)
			local good = ok and f.Parent ~= nil
			f:Destroy(); return good, good and game:GetService("CoreGui") or "reddedildi"
		end },
		{ name = "CoreGui", run = function()
			local f = probeFrame()
			local ok = pcall(function() f.Parent = game:GetService("CoreGui") end)
			local good = ok and f.Parent ~= nil
			f:Destroy(); return good, good and game:GetService("CoreGui") or "reddedildi"
		end },
		{ name = "PlayerGui", run = function()
			local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
			if not pg then return false, "PlayerGui yok" end
			local f = probeFrame()
			local ok = pcall(function() f.Parent = pg end)
			local good = ok and f.Parent == pg
			f:Destroy(); return good, good and pg or "yazılamadı"
		end },
		{ name = "Camera", run = function()
			local cam = workspace.CurrentCamera
			if not cam then return false, "kamera yok" end
			local f = probeFrame()
			local ok = pcall(function() f.Parent = cam end)
			local good = ok and f.Parent == cam
			f:Destroy(); return good, good and cam or "yazılamadı"
		end },
	},
	fsWrite = { { name = "writefile", run = function()
		if typeof(writefile) ~= "function" then return false, "yok" end
		local ok = pcall(writefile, "VNR_probe.tmp", "1")
		if ok and typeof(delfile) == "function" then pcall(delfile, "VNR_probe.tmp") end
		return ok, ok or "yazamadı"
	end } },
	fsRead = { { name = "readfile", run = function()
		if typeof(readfile) ~= "function" then return false, "yok" end
		local ok, v = pcall(readfile, "VNR_probe.tmp")
		return ok and v ~= nil, ok or "okuyamadı"
	end } },
	clipboard = {
		{ name = "setclipboard", run = function() return typeof(setclipboard) == "function", "setclipboard" end },
		{ name = "toclipboard", run = function() return typeof(toclipboard) == "function", "toclipboard" end },
	},
	net = {
		{ name = "HttpGet", run = function()
			local ok, res = pcall(function() return game:HttpGet("https://api.github.com/zen", true) end)
			return ok and type(res) == "string" and #res > 0, "HttpGet"
		end },
		{ name = "request", run = function()
			local fn = (typeof(request) == "function" and request) or (syn and syn.request) or http_request
			if typeof(fn) ~= "function" then return false, "yok" end
			local ok = pcall(fn, { Url = "https://api.github.com/zen", Method = "GET" })
			return ok, "request"
		end },
	},
	loadstring = { { name = "global", run = function()
		if typeof(loadstring) ~= "function" then return false, "yok" end
		local ok, fn = pcall(loadstring, "return 1")
		return ok and typeof(fn) == "function", "global"
	end } },
	protect = {
		{ name = "syn.protect_gui", run = function() return syn and typeof(syn.protect_gui) == "function", "syn" end },
		{ name = "protectgui", run = function() return typeof(protectgui) == "function", "protectgui" end },
	},
	identity = { { name = "getidentity", run = function()
		if typeof(getidentity) ~= "function" then return false, "yok" end
		local ok, id = pcall(getidentity)
		return ok and type(id) == "number", "getidentity"
	end } },
}
Env.Chains = CHAINS

function Env:Resolve(cap)
	for _, step in CHAINS[cap] or {} do
		local ok, res = pcall(step.run)
		if ok and res then
			Env.Report[cap] = { ok = true, strategy = step.name, handle = res }
			Env.Score += (WEIGHTS[cap] or 0)
			return true
		end
	end
	Env.Report[cap] = { ok = false }
	table.insert(Env.Degraded, cap)
	return false
end

function Env:Handle(cap) local r = Env.Report[cap] return r and r.handle end
function Env:Ok(cap) local r = Env.Report[cap] return r and r.ok == true end

function Env:Probe(force)
	if Env.Done and not force then return Env.Report end
	for cap in WEIGHTS do Env:Resolve(cap) end
	Env.Done = true
	Util.log("info", "sonda tamam, skor %d, düşen: %s", Env.Score, table.concat(Env.Degraded, ","))
	return Env.Report
end
Env:Probe()

--=====================================================================
-- §5  STİL + BACKEND KAYDI + RESOLVER
--=====================================================================
Lib.Style = {
	Blur = 14, Transparency = 0.12, Glow = true, Gradient = true, Rounded = 14,
	AnimSpeed = 1, ReducedMotion = false, Plain = false,
	Scale = UserInputService.TouchEnabled and 0.9 or 1,
}
local Style = Lib.Style

Lib.Backends = {}
function Lib.registerBackend(a)
	table.insert(Lib.Backends, a)
	table.sort(Lib.Backends, function(x, y) return (x.priority or 0) > (y.priority or 0) end)
end

local Resolver = {}
Lib._resolver = Resolver

function Resolver.pick()
	if Env:Ok("guiParent") and Env.Score >= Env.THRESHOLD then return "native" end
	for _, a in Lib.Backends do
		if a.name == "native" or a.name == "raw" then continue end
		local ok, present = pcall(a.detect or function() return false end)
		if ok and present then return a.name end
	end
	return Env:Ok("guiParent") and "raw" or "native"
end

local function findBackend(name)
	for _, a in Lib.Backends do if a.name == name then return a end end
end

function Resolver.mount(opts)
	local adapter = findBackend(Resolver.pick())
	if adapter and adapter.load then
		local ok, res = pcall(adapter.load)
		if not ok or res == false then adapter = nil end
	end
	if not adapter then adapter = findBackend("raw") or findBackend("native") end
	Env.Backend = adapter
	Util.log("info", "backend seçildi: %s", adapter.name)
	return adapter.mount(opts)
end

--=====================================================================
-- §6  NATIVE RENDERER
--=====================================================================
local Native = { name = "native", priority = 100, caps = {} }
Native.detect = function() return true end

local function parentForGui()
	return Env:Handle("guiParent") or LocalPlayer:FindFirstChildOfClass("PlayerGui")
end

local function applyStyle(over)
	local saved = {}
	for k, v in (over or {}) do saved[k] = Style[k]; Style[k] = v end
	return saved
end
local function restoreStyle(saved) for k, v in saved do Style[k] = v end end

Native.mount = function(opts)
	opts = opts or {}
	local saved = applyStyle(opts.style)

	local gui = Instance.new("ScreenGui")
	gui.Name = "VNR_" .. HttpService:GenerateGUID(false)
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 99999
	pcall(function() gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets end)
	gui.Parent = parentForGui()
	local protect = Env:Handle("protect")
	if protect and typeof(protect) == "function" then pcall(protect, gui) end

	local blur
	if Style.Blur > 0 and not Style.Plain then
		blur = Instance.new("BlurEffect")
		blur.Name = "VNR_Blur"; blur.Size = Style.Blur; blur.Parent = Lighting
	end

	local main = Util.create("Frame", {
		Name = "Main", Size = UDim2.fromOffset(opts.Width or 580, opts.Height or 400),
		Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme:Get("Window"),
		BackgroundTransparency = Style.Plain and 0 or Style.Transparency,
		BorderSizePixel = 0, Parent = gui,
	})
	Util.corner(main, Style.Plain and 0 or Style.Rounded)
	local edge = Util.stroke(main, Theme:Get("Border"), 1, Style.Plain and 0 or 0.35)
	if Style.Glow and not Style.Plain then
		local glow = Util.stroke(main, Theme:Get("Accent"), 3, 0.84)
		table.insert(Theme._binds, { key = "Accent", inst = glow, prop = "Color" })
	end
	if Style.Gradient and not Style.Plain then
		local g = Instance.new("UIGradient")
		g.Rotation = 118
		g.Color = ColorSequence.new(Theme:Get("Window"), Theme:Get("SurfaceAlt"))
		g.Parent = main
	end

	local scale = Instance.new("UIScale")
	scale.Parent = main
	local function rescale()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		scale.Scale = math.clamp(math.min(vp.X / 1280, vp.Y / 720) * Style.Scale, 0.55, 1.1)
	end
	rescale()
	local cam = workspace.CurrentCamera
	if cam then Util.track(cam:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)) end

	local header = Util.create("Frame", { Name = "Header", Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = main })
	local titleLbl = Util.create("TextLabel", {
		Name = "Title", Text = opts.Title or Lib.Name, Font = Theme.Fonts.Bold, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Text"),
		BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -180, 1, 0), Parent = header,
	})
	table.insert(Theme._binds, { key = "Text", inst = titleLbl, prop = "TextColor3" })
	local subLbl = Util.create("TextLabel", {
		Text = opts.Subtitle or "", Font = Theme.Fonts.Regular, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Muted"),
		BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 26), Size = UDim2.new(1, -180, 0, 14), Parent = header,
	})
	table.insert(Theme._binds, { key = "Muted", inst = subLbl, prop = "TextColor3" })

	local controls = Util.create("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(150, 28), BackgroundTransparency = 1, Parent = header,
	})
	Util.list(controls, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

	local function ctrl(text, tip, onClick)
		local b = Util.create("TextButton", {
			Text = text, Size = UDim2.fromOffset(26, 26), BackgroundColor3 = Theme:Get("SurfaceAlt"),
			BackgroundTransparency = 0.35, TextColor3 = Theme:Get("SubText"), Font = Theme.Fonts.Bold,
			TextSize = 13, AutoButtonColor = false, Parent = controls,
		})
		Util.corner(b, 7)
		Util.track(b.MouseEnter:Connect(function() Util.tween(b, { BackgroundColor3 = Theme:Get("Hover"), BackgroundTransparency = 0, TextColor3 = Theme:Get("Text") }, 0.12) end))
		Util.track(b.MouseLeave:Connect(function() Util.tween(b, { BackgroundColor3 = Theme:Get("SurfaceAlt"), BackgroundTransparency = 0.35, TextColor3 = Theme:Get("SubText") }, 0.12) end))
		Util.track(b.Activated:Connect(function() Lib._play("Click"); Util.safe(onClick) end))
		if tip then Lib._tip(b, tip) end
		return b
	end

	local body = Util.create("Frame", { Name = "Body", Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 1, -46), BackgroundTransparency = 1, Parent = main })
	local sidebar = Util.create("ScrollingFrame", {
		Name = "Sidebar", Size = UDim2.fromOffset(178, 0), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 2, CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = body,
	})
	Util.list(sidebar, Enum.FillDirection.Vertical, 4)
	Util.pad(sidebar, 6, 8, 6, 8)
	local content = Util.create("Frame", {
		Name = "Content", Position = UDim2.fromOffset(186, 0), Size = UDim2.new(1, -194, 1, -10),
		BackgroundTransparency = 1, Parent = body,
	})

	local locked, minimized, prevSize = false, false, nil
	local dragStart, startPos
	Util.track(header.InputBegan:Connect(function(i)
		if locked or (i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch) then return end
		dragStart, startPos = i.Position, main.Position
	end))
	Util.track(UserInputService.InputChanged:Connect(function(i)
		if not dragStart then return end
		if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
			local d = i.Position - dragStart
			main.Position = UDim2.fromOffset(startPos.X.Offset + d.X, startPos.Y.Offset + d.Y)
		end
	end))
	Util.track(UserInputService.InputEnded:Connect(function(i)
		if dragStart and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then
			dragStart = nil; Util.clampToViewport(main)
		end
	end))

	local resizer = Util.create("TextButton", {
		Text = "", Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = main,
	})
	local resizing, rStart, rSize
	Util.track(resizer.InputBegan:Connect(function(i)
		if locked then return end
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			resizing, rStart, rSize = true, i.Position, main.AbsoluteSize / scale.Scale
		end
	end))
	Util.track(UserInputService.InputChanged:Connect(function(i)
		if not resizing then return end
		local d = (i.Position - rStart) / scale.Scale
		main.Size = UDim2.fromOffset(math.max(460, rSize.X + d.X), math.max(300, rSize.Y + d.Y))
	end))
	Util.track(UserInputService.InputEnded:Connect(function() resizing = nil end))

	local function setMini(on)
		if on == minimized then return end
		prevSize = prevSize or main.Size
		minimized = on
		Util.tween(main, { Size = on and UDim2.fromOffset(190, 46) or prevSize }, 0.24)
		body.Visible = not on
		if opts.OnMini then opts.OnMini(on) end
	end

	local handle = {
		instance = main, gui = gui, header = header, body = body, sidebar = sidebar,
		content = content, scale = scale, titleLabel = titleLbl,
		setLocked = function(v) locked = v; resizer.Visible = not v end,
		isLocked = function() return locked end,
		setMini = setMini, isMini = function() return minimized end,
		setTitle = function(t) titleLbl.Text = t end,
		setSubtitle = function(t) subLbl.Text = t end,
		setSidebarWidth = function(w)
			sidebar.Size = UDim2.fromOffset(w, 0)
			content.Position = UDim2.fromOffset(w + 8, 0)
			content.Size = UDim2.new(1, -(w + 16), 1, -10)
		end,
		destroy = function()
			if blur then blur:Destroy() end
			gui:Destroy()
			restoreStyle(saved)
			if opts.OnClose then opts.OnClose() end
		end,
	}

	ctrl("—", "Küçült", function() setMini(true) end)
	ctrl("⛶", "Kilitle", function() locked = not locked; resizer.Visible = not locked end)
	ctrl("☰", "Menü", function() if opts.OnMenu then opts.OnMenu() end end)
	ctrl("✕", "Kapat", function() handle.destroy() end)

	return handle
end

Native.tab = function(root, desc)
	local btn = Util.create("TextButton", {
		Text = "  " .. (desc.Name or "Tab"), Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = Theme:Get("SurfaceAlt"), BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.Fonts.Medium, TextSize = 13,
		TextColor3 = Theme:Get("SubText"), AutoButtonColor = false, Parent = root.sidebar,
	})
	Util.corner(btn, 8)
	local page = Util.create("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false, Parent = root.content,
	})
	Util.list(page, Enum.FillDirection.Vertical, 8)
	Util.pad(page, 0, 6, 10, 0)
	local badge = Util.create("TextLabel", {
		Text = "", Size = UDim2.fromOffset(18, 16), AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0), BackgroundColor3 = Theme:Get("Danger"),
		TextColor3 = Color3.new(1, 1, 1), Font = Theme.Fonts.Bold, TextSize = 10,
		Visible = false, Parent = btn,
	})
	Util.corner(badge, 8)

	local h = { instance = btn, page = page, desc = desc }
	function h.select()
		for _, s in root.content:GetChildren() do if s:IsA("ScrollingFrame") then s.Visible = false end end
		for _, s in root.sidebar:GetChildren() do
			if s:IsA("TextButton") then Util.tween(s, { BackgroundTransparency = 1, TextColor3 = Theme:Get("SubText") }, 0.14) end
		end
		page.Visible = true
		Util.tween(btn, { BackgroundTransparency = 0.12, TextColor3 = Theme:Get("Text") }, 0.14)
	end
	function h.setBadge(v) badge.Visible = v ~= nil and v ~= ""; badge.Text = tostring(v or "") end
	Util.track(btn.Activated:Connect(function() Lib._play("Click") h.select() end))
	return h
end

Native.section = function(tab, desc)
	local wrap = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = tab.page })
	local head = Util.create("TextButton", {
		Text = "  " .. (desc.Name or "Section"), Size = UDim2.new(1, 0, 0, 26),
		TextXAlignment = Enum.TextXAlignment.Left, Font = Theme.Fonts.Bold, TextSize = 12,
		TextColor3 = Theme:Get("Muted"), BackgroundTransparency = 1, AutoButtonColor = false, Parent = wrap,
	})
	local box = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = wrap })
	Util.list(box, Enum.FillDirection.Vertical, 6)
	local h = { instance = wrap, container = box }
	function h.setOpen(v) box.Visible = v end
	Util.track(head.Activated:Connect(function() if desc.Collapsible then h.setOpen(not box.Visible) end end))
	return h
end

--=====================================================================
-- §7  NATIVE BİLEŞENLER
--=====================================================================
local function row(desc, height)
	local r = Util.create("Frame", {
		Size = UDim2.new(1, 0, 0, height or 36), BackgroundColor3 = Theme:Get("Surface"),
		BackgroundTransparency = 0.35,
	})
	Util.corner(r, 8)
	Util.stroke(r, Theme:Get("Border"), 1, 0.6)
	return r
end

local function label(desc, x, w)
	local l = Util.create("TextLabel", {
		Text = desc.Text or "", Font = Theme.Fonts.Medium, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Text"),
		BackgroundTransparency = 1, Position = UDim2.fromOffset(x, 0),
		Size = UDim2.new(1, w, desc.Description and 0.55 or 1, 0),
	})
	table.insert(Theme._binds, { key = "Text", inst = l, prop = "TextColor3" })
	return l
end

local function subLabel(desc, x, w)
	local l = Util.create("TextLabel", {
		Text = desc.Description or "", Font = Theme.Fonts.Regular, TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Muted"),
		TextWrapped = true, BackgroundTransparency = 1,
		Position = UDim2.fromOffset(x, 18), Size = UDim2.new(1, w, 0, 14),
	})
	table.insert(Theme._binds, { key = "Muted", inst = l, prop = "TextColor3" })
	return l
end

Native.build = function(kind, parent, desc)
	local h = { value = desc.Default, enabled = true }

	if kind == "label" then
		local l = Util.create("TextLabel", {
			Text = desc.Text or "", Font = Theme.Fonts.Medium, TextSize = 13, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Text"),
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
			Parent = parent,
		})
		table.insert(Theme._binds, { key = "Text", inst = l, prop = "TextColor3" })
		h.instance = l
		h.set = function(v) l.Text = tostring(v) end
		h.get = function() return l.Text end
		h.setEnabled = function(v) l.TextTransparency = v and 0 or 0.45 end
		h.destroy = function() l:Destroy() end
		return h
	end

	if kind == "paragraph" then
		local box = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = parent })
		Util.create("TextLabel", {
			Text = desc.Title or "", Font = Theme.Fonts.Bold, TextSize = 13, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Text"),
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = box,
		})
		local body = Util.create("TextLabel", {
			Text = desc.Content or "", Font = Theme.Fonts.Regular, TextSize = 12, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("SubText"),
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = box,
		})
		h.instance, h.set = box, function(v) body.Text = tostring(v) end
		h.get = function() return body.Text end
		h.setEnabled = function(v) box.Visible = v end
		h.destroy = function() box:Destroy() end
		return h
	end

	if kind == "code" then
		local box = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme:Get("Window"), Parent = parent })
		Util.corner(box, 8); Util.stroke(box, Theme:Get("Border"), 1, 0.5); Util.pad(box, 8, 10, 8, 10)
		local l = Util.create("TextLabel", {
			Text = desc.Code or "", Font = Theme.Fonts.Mono, TextSize = 12, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Accent2"),
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = box,
		})
		h.instance, h.set = box, function(v) l.Text = tostring(v) end
		h.get = function() return l.Text end
		h.setEnabled = function(v) box.Visible = v end
		h.destroy = function() box:Destroy() end
		return h
	end

	if kind == "divider" then
		local d = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = Theme:Get("Border"), BackgroundTransparency = 0.4, Parent = parent })
		h.instance, h.set, h.get, h.setEnabled = d, function() end, function() end, function(v) d.Visible = v end
		h.destroy = function() d:Destroy() end
		return h
	end

	if kind == "button" then
		local r = row(desc, desc.Description and 46 or 34)
		r.Parent = parent
		r.BackgroundColor3 = Theme:Get("SurfaceAlt")
		local l = label(desc, 12, -60); l.Parent = r
		if desc.Description then subLabel(desc, 12, -60).Parent = r end
		local btn = Util.create("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = r })
		Util.track(btn.MouseEnter:Connect(function() Util.tween(r, { BackgroundColor3 = Theme:Get("Hover"), BackgroundTransparency = 0.1 }, 0.12) end))
		Util.track(btn.MouseLeave:Connect(function() Util.tween(r, { BackgroundColor3 = Theme:Get("SurfaceAlt"), BackgroundTransparency = 0.35 }, 0.12) end))
		Util.track(btn.Activated:Connect(function() Util.ripple(r); Lib._play("Click"); Util.safe(desc.Callback) end))
		h.instance = r
		h.set = function(v) l.Text = tostring(v) end
		h.get = function() return l.Text end
		h.setEnabled = function(v) btn.Active = v; r.BackgroundTransparency = v and 0.35 or 0.6 end
		h.destroy = function() r:Destroy() end
		return h
	end

	if kind == "toggle" then
		local r = row(desc, desc.Description and 46 or 34); r.Parent = parent
		local l = label(desc, 12, -60); l.Parent = r
		if desc.Description then subLabel(desc, 12, -60).Parent = r end
		local track = Util.create("Frame", {
			Size = UDim2.fromOffset(38, 20), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
			BackgroundColor3 = Theme:Get("Border"), Parent = r,
		})
		Util.corner(track, 10)
		local knob = Util.create("Frame", {
			Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0),
			BackgroundColor3 = Theme:Get("Text"), Parent = track,
		})
		Util.corner(knob, 8)
		local btn = Util.create("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = r })

		local function render(on, animate)
			local target = on and UDim2.new(1, -18, 0.5, 0) or UDim2.new(0, 2, 0.5, 0)
			if animate then
				Util.tween(knob, { Position = target }, 0.16, Enum.EasingStyle.Back)
				Util.tween(track, { BackgroundColor3 = on and Theme:Get("Accent") or Theme:Get("Border") }, 0.16)
			else
				knob.Position = target
				track.BackgroundColor3 = on and Theme:Get("Accent") or Theme:Get("Border")
			end
		end
		render(desc.Default == true, false)

		Util.track(btn.Activated:Connect(function()
			h.value = not h.value
			render(h.value, true); Lib._play("Toggle")
			if desc.Callback then Util.safe(desc.Callback, h.value) end
			Lib._setFlag(desc.Flag, h.value)
		end))
		h.instance = r
		h.set = function(v) h.value = v; render(v, true); Lib._setFlag(desc.Flag, v) end
		h.get = function() return h.value end
		h.setEnabled = function(v) btn.Active = v; r.BackgroundTransparency = v and 0.35 or 0.6 end
		h.destroy = function() r:Destroy() end
		return h
	end

	if kind == "slider" or kind == "range" then
		local r = row(desc, 58); r.Parent = parent
		local l = label(desc, 12, -70); l.Parent = r
		local valLbl = Util.create("TextLabel", {
			Text = "", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0), Size = UDim2.fromOffset(56, 16),
			Font = Theme.Fonts.Mono, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Theme:Get("Accent"), BackgroundTransparency = 1, Parent = r,
		})
		local min, max = desc.Min or 0, desc.Max or 100
		local step = desc.Step or 1
		local isRange = kind == "range"
		h.value = isRange and { desc.Default and desc.Default[1] or min, desc.Default and desc.Default[2] or max } or (desc.Default or min)

		local bar = Util.create("Frame", { Size = UDim2.new(1, -24, 0, 5), Position = UDim2.fromOffset(12, 40), BackgroundColor3 = Theme:Get("Border"), Parent = r })
		Util.corner(bar, 3)
		local fill = Util.create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme:Get("Accent"), Parent = bar })
		Util.corner(fill, 3)
		local knob = Util.create("Frame", { Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5), BackgroundColor3 = Theme:Get("Text"), Parent = bar })
		Util.corner(knob, 6)

		local function fmt(v) return tostring(step < 1 and ("%.2f"):format(v) or math.floor(v)) .. (desc.Suffix or "") end
		local function render()
			if isRange then
				fill.Position = UDim2.fromScale((h.value[1] - min) / (max - min), 0)
				fill.Size = UDim2.fromScale((h.value[2] - h.value[1]) / (max - min), 1)
				knob.Position = UDim2.fromScale((h.value[2] - min) / (max - min), 0.5)
				valLbl.Text = fmt(h.value[1]) .. " – " .. fmt(h.value[2])
			else
				fill.Size = UDim2.fromScale((h.value - min) / (max - min), 1)
				knob.Position = UDim2.fromScale((h.value - min) / (max - min), 0.5)
				valLbl.Text = fmt(h.value)
			end
		end
		render()

		local dragging
		local function apply(x)
			local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
			local v = min + rel * (max - min)
			v = math.floor(v / step + 0.5) * step
			if isRange then
				if math.abs(v - h.value[1]) < math.abs(v - h.value[2]) then h.value[1] = math.min(v, h.value[2])
				else h.value[2] = math.max(v, h.value[1]) end
				if desc.Callback then Util.safe(desc.Callback, h.value[1], h.value[2]) end
				Lib._setFlag(desc.Flag, { h.value[1], h.value[2] })
			else
				h.value = v
				if desc.Callback then Util.safe(desc.Callback, v) end
				Lib._setFlag(desc.Flag, v)
			end
			render()
		end
		local btn = Util.create("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = r })
		Util.track(btn.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true; apply(i.Position.X)
			end
		end))
		Util.track(UserInputService.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				apply(i.Position.X)
			end
		end))
		Util.track(UserInputService.InputEnded:Connect(function() dragging = nil end))

		h.instance = r
		h.set = function(v) h.value = v; render(); Lib._setFlag(desc.Flag, v) end
		h.get = function() return h.value end
		h.setEnabled = function(v) btn.Active = v; r.BackgroundTransparency = v and 0.35 or 0.6 end
		h.destroy = function() r:Destroy() end
		return h
	end

	if kind == "textbox" then
		local r = row(desc, 36); r.Parent = parent
		local box = Util.create("TextBox", {
			Text = desc.Default or "", PlaceholderText = desc.Placeholder or "", Font = Theme.Fonts.Regular, TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Text"),
			PlaceholderColor3 = Theme:Get("Muted"), BackgroundTransparency = 1,
			ClearTextOnFocus = false, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, 0), Parent = r,
		})
		if desc.MaxLength then box.MaxVisibleGraphemes = desc.MaxLength end
		Util.track(box.Focused:Connect(function() Util.tween(r, { BackgroundTransparency = 0.1 }, 0.12) end))
		Util.track(box.FocusLost:Connect(function()
			Util.tween(r, { BackgroundTransparency = 0.35 }, 0.12)
			if desc.Validate then
				local ok = Util.safe(desc.Validate, box.Text)
				r.BackgroundColor3 = ok and Theme:Get("Surface") or Theme:Get("Danger")
			end
			h.value = box.Text
			if desc.Callback then Util.safe(desc.Callback, box.Text) end
			Lib._setFlag(desc.Flag, box.Text)
		end))
		h.instance = r
		h.set = function(v) box.Text = tostring(v); h.value = v; Lib._setFlag(desc.Flag, v) end
		h.get = function() return box.Text end
		h.setEnabled = function(v) box.TextEditable = v; r.BackgroundTransparency = v and 0.35 or 0.6 end
		h.destroy = function() r:Destroy() end
		return h
	end

	if kind == "dropdown" or kind == "multi" then
		local multi = kind == "multi"
		local r = row(desc, 36); r.Parent = parent
		local l = label(desc, 12, -40); l.Parent = r
		local arrow = Util.create("TextLabel", { Text = "▾", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(20, 20), Font = Theme.Fonts.Bold, TextSize = 12, TextColor3 = Theme:Get("SubText"), BackgroundTransparency = 1, Parent = r })
		local list = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme:Get("Surface"), Visible = false, Parent = parent })
		Util.corner(list, 8); Util.pad(list, 4, 4, 4, 4); Util.list(list, Enum.FillDirection.Vertical, 2)
		local search = Util.create("TextBox", {
			Text = "", PlaceholderText = I18n:t("search"), Font = Theme.Fonts.Regular, TextSize = 12,
			TextColor3 = Theme:Get("Text"), BackgroundColor3 = Theme:Get("SurfaceAlt"),
			ClearTextOnFocus = false, Size = UDim2.new(1, 0, 0, 26), Parent = list,
		})
		Util.corner(search, 6)
		h.value = multi and (desc.Default or {}) or desc.Default
		local selected = multi and h.value or { h.value }

		local function renderLabel()
			if multi then
				l.Text = desc.Text .. (#h.value > 0 and (" (" .. #h.value .. ")") or "")
			else l.Text = tostring(h.value or desc.Text) end
		end
		renderLabel()

		local function rebuild(filter)
			for _, c in list:GetChildren() do
				if c:IsA("TextButton") then c:Destroy() end
			end
			for _, opt in desc.Options do
				if filter and filter ~= "" and not tostring(opt):lower():find(filter:lower(), 1, true) then continue end
				local isSel = table.find(selected, opt) ~= nil
				local o = Util.create("TextButton", {
					Text = (isSel and "✓ " or "") .. tostring(opt), Size = UDim2.new(1, 0, 0, 24),
					BackgroundColor3 = isSel and Theme:Get("Accent") or Theme:Get("SurfaceAlt"),
					BackgroundTransparency = isSel and 0.7 or 1, TextXAlignment = Enum.TextXAlignment.Left,
					Font = Theme.Fonts.Regular, TextSize = 12, TextColor3 = Theme:Get("Text"), Parent = list,
				})
				Util.corner(o, 5)
				Util.track(o.Activated:Connect(function()
					if multi then
						local i = table.find(selected, opt)
						if i then table.remove(selected, i) else table.insert(selected, opt) end
						h.value = selected
					else
						selected = { opt }; h.value = opt; list.Visible = false
					end
					renderLabel(); rebuild(search.Text)
					if desc.Callback then Util.safe(desc.Callback, h.value) end
					Lib._setFlag(desc.Flag, h.value)
				end))
			end
		end
		rebuild()

		local head = Util.create("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = r })
		Util.track(head.Activated:Connect(function()
			list.Visible = not list.Visible
			Util.tween(arrow, { Rotation = list.Visible and 180 or 0 }, 0.15)
		end))
		Util.track(search:GetPropertyChangedSignal("Text"):Connect(function() rebuild(search.Text) end))

		h.instance = r
		h.set = function(v) h.value = v; selected = multi and v or { v }; renderLabel(); Lib._setFlag(desc.Flag, v) end
		h.get = function() return h.value end
		h.setEnabled = function(v) head.Active = v; r.BackgroundTransparency = v and 0.35 or 0.6 end
		h.destroy = function() r:Destroy(); list:Destroy() end
		return h
	end

	if kind == "keybind" then
		local r = row(desc, 36); r.Parent = parent
		local l = label(desc, 12, -110); l.Parent = r
		local keyBtn = Util.create("TextButton", {
			Text = desc.Default and tostring(desc.Default) or I18n:t("none"), Size = UDim2.fromOffset(90, 22),
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0),
			BackgroundColor3 = Theme:Get("SurfaceAlt"), TextColor3 = Theme:Get("SubText"),
			Font = Theme.Fonts.Mono, TextSize = 11, AutoButtonColor = false, Parent = r,
		})
		Util.corner(keyBtn, 6)
		local listening = false
		h.value = desc.Default
		Util.track(keyBtn.Activated:Connect(function()
			listening = true; keyBtn.Text = "..."
		end))
		Util.track(UserInputService.InputBegan:Connect(function(i, gp)
			if gp then return end
			if listening and i.UserInputType == Enum.UserInputType.Keyboard then
				listening = false
				h.value = i.KeyCode
				keyBtn.Text = i.KeyCode.Name
				if desc.Callback then Util.safe(desc.Callback, i.KeyCode) end
				Lib._setFlag(desc.Flag, i.KeyCode)
			elseif h.enabled ~= false and h.value and i.KeyCode == h.value then
				if desc.Callback then Util.safe(desc.Callback, i.KeyCode) end
			end
		end))
		h.instance = r
		h.set = function(v) h.value = v; keyBtn.Text = v and tostring(v) or I18n:t("none"); Lib._setFlag(desc.Flag, v) end
		h.get = function() return h.value end
		h.setEnabled = function(v) h.enabled = v; r.BackgroundTransparency = v and 0.35 or 0.6 end
		h.destroy = function() r:Destroy() end
		return h
	end

	if kind == "colorpicker" then
		local r = row(desc, 36); r.Parent = parent
		local l = label(desc, 12, -60); l.Parent = r
		local swatch = Util.create("Frame", { Size = UDim2.fromOffset(30, 18), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), BackgroundColor3 = desc.Default or Color3.new(1, 1, 1), Parent = r })
		Util.corner(swatch, 5)
		local panel = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = Theme:Get("Surface"), Visible = false, Parent = parent })
		Util.corner(panel, 8); Util.pad(panel, 8, 8, 8, 8)
		local sat = Util.create("Frame", { Size = UDim2.new(1, -40, 0, 70), BackgroundColor3 = desc.Default or Color3.new(1, 1, 1), Parent = panel })
		Util.corner(sat, 6)
		local hueBar = Util.create("Frame", { Size = UDim2.new(1, -40, 0, 10), Position = UDim2.fromOffset(0, 78), Parent = panel })
		Util.corner(hueBar, 5)
		local grad = Instance.new("UIGradient")
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
			ColorSequenceKeypoint.new(0.17, Color3.fromHSV(0.17, 1, 1)),
			ColorSequenceKeypoint.new(0.33, Color3.fromHSV(0.33, 1, 1)),
			ColorSequenceKeypoint.new(0.5, Color3.fromHSV(0.5, 1, 1)),
			ColorSequenceKeypoint.new(0.66, Color3.fromHSV(0.66, 1, 1)),
			ColorSequenceKeypoint.new(0.83, Color3.fromHSV(0.83, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
		})
		grad.Parent = hueBar
		local hex = Util.create("TextBox", { Text = "", PlaceholderText = "#FFFFFF", Font = Theme.Fonts.Mono, TextSize = 11, BackgroundColor3 = Theme:Get("SurfaceAlt"), TextColor3 = Theme:Get("Text"), Size = UDim2.new(0.5, 0, 0, 20), Position = UDim2.fromOffset(0, 94), Parent = panel })
		Util.corner(hex, 5)
		local hue, satV, valV = (desc.Default or Color3.new(1, 1, 1)):ToHSV()
		h.value = desc.Default or Color3.new(1, 1, 1)

		local function apply()
			local c = Color3.fromHSV(hue, satV, valV)
			h.value = c; swatch.BackgroundColor3 = c; sat.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			hex.Text = "#" .. c:ToHex()
			if desc.Callback then Util.safe(desc.Callback, c) end
			Lib._setFlag(desc.Flag, c)
		end
		local function hsvFrom(x, y, size)
			satV = math.clamp((x - sat.AbsolutePosition.X) / size.X, 0, 1)
			valV = 1 - math.clamp((y - sat.AbsolutePosition.Y) / size.Y, 0, 1)
			apply()
		end
		local dragging
		Util.track(sat.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true; hsvFrom(i.Position.X, i.Position.Y, sat.AbsoluteSize) end end))
		Util.track(UserInputService.InputChanged:Connect(function(i) if dragging then hsvFrom(i.Position.X, i.Position.Y, sat.AbsoluteSize) end end))
		Util.track(UserInputService.InputEnded:Connect(function() dragging = nil end))
		Util.track(hueBar.InputBegan:Connect(function(i)
			hue = math.clamp((i.Position.X - hueBar.AbsolutePosition.X) / hueBar.AbsoluteSize.X, 0, 1); apply()
		end))
		Util.track(hex.FocusLost:Connect(function()
			local ok, c = pcall(Color3.fromHex, hex.Text)
			if ok then hue, satV, valV = c:ToHSV(); apply() end
		end))
		local head = Util.create("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = r })
		Util.track(head.Activated:Connect(function() panel.Visible = not panel.Visible end))

		h.instance = r
		h.set = function(c) hue, satV, valV = c:ToHSV(); apply() end
		h.get = function() return h.value end
		h.setEnabled = function(v) head.Active = v; r.BackgroundTransparency = v and 0.35 or 0.6 end
		h.destroy = function() r:Destroy(); panel:Destroy() end
		return h
	end

	if kind == "progress" then
		local r = row(desc, 34); r.Parent = parent
		local l = label(desc, 12, -50); l.Parent = r
		local bar = Util.create("Frame", { Size = UDim2.new(1, -24, 0, 4), Position = UDim2.fromOffset(12, 26), BackgroundColor3 = Theme:Get("Border"), Parent = r })
		Util.corner(bar, 2)
		local fill = Util.create("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme:Get("Accent"), Parent = bar })
		Util.corner(fill, 2)
		h.instance = r
		h.set = function(p) Util.tween(fill, { Size = UDim2.fromScale(math.clamp(p or 0, 0, 1), 1) }, 0.25) end
		h.get = function() return fill.Size.X.Scale end
		h.setEnabled = function(v) r.Visible = v end
		h.destroy = function() r:Destroy() end
		return h
	end

	if kind == "circle" then
		local wrap = Util.create("Frame", { Size = UDim2.fromOffset(72, 72), BackgroundTransparency = 1, Parent = parent })
		local ring = Util.create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Theme:Get("Accent"), Parent = wrap })
		Util.corner(ring, 36)
		local hole = Util.create("Frame", { Size = UDim2.fromScale(0.78, 0.78), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Theme:Get("Window"), Parent = ring })
		Util.corner(hole, 36)
		local txt = Util.create("TextLabel", { Text = "0%", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Theme.Fonts.Bold, TextSize = 13, TextColor3 = Theme:Get("Text"), Parent = hole })
		h.instance = wrap
		h.set = function(p)
			p = math.clamp(p or 0, 0, 1)
			txt.Text = math.floor(p * 100) .. "%"
			Util.tween(ring, { BackgroundTransparency = 1 - p }, 0.25)
		end
		h.get = function() return tonumber(txt.Text:gsub("%%", "")) / 100 end
		h.setEnabled = function(v) wrap.Visible = v end
		h.destroy = function() wrap:Destroy() end
		return h
	end

	return h
end

Lib.registerBackend(Native)

local Raw = { name = "raw", priority = 10, caps = {}, detect = function() return true end }
Raw.mount = function(opts)
	local o = table.clone(opts or {})
	o.style = { Blur = 0, Glow = false, Gradient = false, Rounded = 0, Transparency = 0, Plain = true }
	return Native.mount(o)
end
Raw.tab, Raw.section, Raw.build = Native.tab, Native.section, Native.build
Lib.registerBackend(Raw)

--=====================================================================
-- §8  ÇEVİRİCİ ADAPTÖRLER
--=====================================================================
local function fetchSource(url)
	if not Env:Ok("net") or not Env:Ok("loadstring") then return nil end
	local ok, src = pcall(game.HttpGet, game, url, true)
	if not ok or type(src) ~= "string" or #src < 100 then return nil end
	return src
end

local function runSource(src)
	local loader = loadstring or genv.loadstring
	local ok, fn = pcall(loader, src)
	if not ok or type(fn) ~= "function" then return nil end
	local ok2, res = pcall(fn)
	if not ok2 then return nil end
	return res
end

Lib.Sources.Rayfield = Lib.Sources.Rayfield or "https://sirius.menu/rayfield"
Lib.Sources.WindUI   = Lib.Sources.WindUI   or "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"
Lib.Sources.Fluent   = Lib.Sources.Fluent   or "https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"
Lib.Sources.Orion    = Lib.Sources.Orion    or "https://raw.githubusercontent.com/shlexware/Orion/main/source"

-- Rayfield
local RayfieldA = { name = "rayfield", priority = 60, caps = { button = true, toggle = true, slider = true, dropdown = true, multi = true, textbox = true, keybind = true, label = true, paragraph = true, colorpicker = true } }
RayfieldA.detect = function() return genv.Rayfield ~= nil or (Env:Ok("net") and Env:Ok("loadstring")) end
RayfieldA.load = function()
	if genv.Rayfield then return true end
	local src = fetchSource(Lib.Sources.Rayfield)
	if not src then return false end
	genv.Rayfield = runSource(src)
	return genv.Rayfield ~= nil
end
RayfieldA.mount = function(opts)
	local R = genv.Rayfield
	local w = R:CreateWindow({ Name = opts.Title or Lib.Name, LoadingTitle = Lib.Name, ConfigurationSaving = { Enabled = false }, KeySystem = false })
	local h = { instance = w, lib = R }
	function h.setTitle(t) pcall(function() w:SetTitle(t) end) end
	function h.setMini() end
	function h.setLocked() end
	function h.destroy() pcall(function() R:Destroy() end) end
	return h
end
RayfieldA.tab = function(root, desc)
	local t = root.lib:CreateTab(desc.Name or "Tab", desc.Icon)
	local h = { instance = t }
	function h.select() end
	function h.setBadge() end
	return h
end
RayfieldA.section = function(tab, desc)
	pcall(function() tab.instance:CreateSection(desc.Name or "") end)
	return { container = tab.instance, instance = tab.instance }
end
RayfieldA.build = function(kind, parent, desc)
	local t = parent
	local h = { enabled = true }
	local function wrap(obj, setter, getter)
		h.instance = obj
		h.set = setter
		h.get = getter or function() return Lib.Flags[desc.Flag] end
		h.setEnabled = function(v) h.enabled = v end
		h.destroy = function() pcall(function() obj:Destroy() end) end
		return h
	end
	if kind == "button" then return wrap(t:CreateButton({ Name = desc.Text, Callback = desc.Callback }), function() end)
	elseif kind == "toggle" then return wrap(t:CreateToggle({ Name = desc.Text, CurrentValue = desc.Default, Flag = desc.Flag, Callback = desc.Callback }), function(v) end)
	elseif kind == "slider" then return wrap(t:CreateSlider({ Name = desc.Text, Range = { desc.Min or 0, desc.Max or 100 }, Increment = desc.Step or 1, Suffix = desc.Suffix, CurrentValue = desc.Default, Flag = desc.Flag, Callback = desc.Callback }), function(v) end)
	elseif kind == "dropdown" or kind == "multi" then return wrap(t:CreateDropdown({ Name = desc.Text, Options = desc.Options, CurrentOption = desc.Default, MultipleOptions = kind == "multi", Flag = desc.Flag, Callback = desc.Callback }), function(v) end)
	elseif kind == "textbox" then return wrap(t:CreateInput({ Name = desc.Text, PlaceholderText = desc.Placeholder, CurrentValue = desc.Default, RemoveTextAfterFocusLost = false, Callback = desc.Callback }), function(v) end)
	elseif kind == "keybind" then return wrap(t:CreateKeybind({ Name = desc.Text, CurrentKeybind = desc.Default, HoldToInteract = false, Flag = desc.Flag, Callback = desc.Callback }), function(v) end)
	elseif kind == "label" then return wrap(t:CreateLabel(desc.Text or ""), function(v) end, function() return nil end)
	elseif kind == "paragraph" then return wrap(t:CreateParagraph({ Title = desc.Title or "", Content = desc.Content or "" }), function(v) end, function() return nil end)
	elseif kind == "colorpicker" then return wrap(t:CreateColorPicker({ Name = desc.Text, Color = desc.Default or Color3.new(1, 1, 1), Flag = desc.Flag, Callback = desc.Callback }), function(c) end)
	elseif kind == "divider" then return wrap(t:CreateLabel(" "), function() end, function() return nil end)
	end
	return { instance = parent, set = function() end, get = function() end, setEnabled = function() end, destroy = function() end }
end
RayfieldA.notify = function(d) pcall(function() genv.Rayfield:Notify({ Title = d.Title, Content = d.Body, Duration = d.Duration, Image = d.Icon }) end) end
Lib.registerBackend(RayfieldA)

-- WindUI
local WindA = { name = "windui", priority = 55, caps = { button = true, toggle = true, slider = true, dropdown = true, multi = true, textbox = true, keybind = true, label = true, paragraph = true, colorpicker = true } }
WindA.detect = function() return genv.WindUI ~= nil or (Env:Ok("net") and Env:Ok("loadstring")) end
WindA.load = function()
	if genv.WindUI then return true end
	local src = fetchSource(Lib.Sources.WindUI)
	if not src then return false end
	genv.WindUI = runSource(src)
	return genv.WindUI ~= nil
end
WindA.mount = function(opts)
	local W = genv.WindUI
	local w = W:CreateWindow({ Title = opts.Title or Lib.Name, Icon = opts.Icon, Folder = Lib.Name, Size = UDim2.fromOffset(580, 400), Transparent = true })
	local h = { instance = w, lib = W }
	function h.setTitle(t) pcall(function() w:SetTitle(t) end) end
	function h.setMini() end
	function h.setLocked() end
	function h.destroy() pcall(function() W:Destroy() end) end
	return h
end
WindA.tab = function(root, desc)
	local tab = root.instance:Tab({ Title = desc.Name, Icon = desc.Icon })
	local h = { instance = tab }
	function h.select() pcall(function() tab:Select() end) end
	function h.setBadge() end
	return h
end
WindA.section = function(tab, desc)
	local s = tab.instance:Section({ Title = desc.Name or "" })
	return { container = s, instance = s }
end
WindA.build = function(kind, parent, desc)
	local s = parent
	local h = { enabled = true }
	local function wrap(obj)
		h.instance = obj
		h.set = function(v) pcall(function() obj:Set(v) end) end
		h.get = function() return Lib.Flags[desc.Flag] end
		h.setEnabled = function(v) h.enabled = v end
		h.destroy = function() pcall(function() obj:Destroy() end) end
		return h
	end
	if kind == "button" then return wrap(s:Button({ Title = desc.Text, Callback = desc.Callback }))
	elseif kind == "toggle" then return wrap(s:Toggle({ Title = desc.Text, Value = desc.Default, Callback = desc.Callback }))
	elseif kind == "slider" then return wrap(s:Slider({ Title = desc.Text, Value = desc.Default, Min = desc.Min or 0, Max = desc.Max or 100, Step = desc.Step or 1, Callback = desc.Callback }))
	elseif kind == "dropdown" or kind == "multi" then return wrap(s:Dropdown({ Title = desc.Text, Values = desc.Options, Value = desc.Default, Multi = kind == "multi", Callback = desc.Callback }))
	elseif kind == "textbox" then return wrap(s:Input({ Title = desc.Text, Value = desc.Default, Placeholder = desc.Placeholder, Callback = desc.Callback }))
	elseif kind == "keybind" then return wrap(s:Keybind({ Title = desc.Text, Value = desc.Default, Callback = desc.Callback }))
	elseif kind == "label" then return wrap(s:Paragraph({ Title = desc.Text, Content = "" }))
	elseif kind == "paragraph" then return wrap(s:Paragraph({ Title = desc.Title, Content = desc.Content }))
	elseif kind == "colorpicker" then return wrap(s:Colorpicker({ Title = desc.Text, Value = desc.Default, Callback = desc.Callback }))
	end
	return { instance = parent, set = function() end, get = function() end, setEnabled = function() end, destroy = function() end }
end
WindA.notify = function(d) pcall(function() genv.WindUI:Notify({ Title = d.Title, Content = d.Body, Duration = d.Duration, Icon = d.Icon }) end) end
Lib.registerBackend(WindA)

-- Fluent
local FluentA = { name = "fluent", priority = 50, caps = { button = true, toggle = true, slider = true, dropdown = true, multi = true, textbox = true, keybind = true, label = true, colorpicker = true } }
FluentA.detect = function() return genv.Fluent ~= nil or (Env:Ok("net") and Env:Ok("loadstring")) end
FluentA.load = function()
	if genv.Fluent then return true end
	local src = fetchSource(Lib.Sources.Fluent)
	if not src then return false end
	genv.Fluent = runSource(src)
	return genv.Fluent ~= nil
end
FluentA.mount = function(opts)
	local w = genv.Fluent:CreateWindow({ Title = opts.Title or Lib.Name, SubTitle = opts.Subtitle, TabWidth = 150, Size = UDim2.fromOffset(580, 400), Theme = "Dark", Acrylic = true })
	local h = { instance = w, lib = genv.Fluent }
	function h.setTitle(t) pcall(function() w:SetTitle(t) end) end
	function h.setMini() end
	function h.setLocked() end
	function h.destroy() pcall(function() genv.Fluent:Destroy() end) end
	return h
end
FluentA.tab = function(root, desc)
	local t = root.instance:AddTab({ Title = desc.Name, Icon = desc.Icon })
	local h = { instance = t }
	function h.select() pcall(function() t:Select() end) end
	function h.setBadge() end
	return h
end
FluentA.section = function(tab, desc)
	local g = tab.instance:AddLeftGroupbox(desc.Name or "")
	return { container = g, instance = g }
end
FluentA.build = function(kind, parent, desc)
	local g = parent
	local h = { enabled = true }
	local function wrap(obj)
		h.instance = obj
		h.set = function(v) pcall(function() obj:SetValue(v) end) end
		h.get = function() return Lib.Flags[desc.Flag] end
		h.setEnabled = function(v) h.enabled = v end
		h.destroy = function() pcall(function() obj:Destroy() end) end
		return h
	end
	if kind == "button" then return wrap(g:AddButton({ Title = desc.Text, Callback = desc.Callback }))
	elseif kind == "toggle" then return wrap(g:AddToggle(desc.Flag or desc.Text, { Title = desc.Text, Default = desc.Default, Callback = desc.Callback }))
	elseif kind == "slider" then return wrap(g:AddSlider(desc.Flag or desc.Text, { Title = desc.Text, Default = desc.Default, Min = desc.Min or 0, Max = desc.Max or 100, Rounding = 0, Callback = desc.Callback }))
	elseif kind == "dropdown" then return wrap(g:AddDropdown(desc.Flag or desc.Text, { Title = desc.Text, Values = desc.Options, Default = desc.Default, Multi = false, Callback = desc.Callback }))
	elseif kind == "multi" then return wrap(g:AddDropdown(desc.Flag or desc.Text, { Title = desc.Text, Values = desc.Options, Default = desc.Default, Multi = true, Callback = desc.Callback }))
	elseif kind == "textbox" then return wrap(g:AddInput(desc.Flag or desc.Text, { Title = desc.Text, Default = desc.Default, Placeholder = desc.Placeholder, Callback = desc.Callback }))
	elseif kind == "keybind" then return wrap(g:AddKeybind(desc.Flag or desc.Text, { Title = desc.Text, Mode = "Toggle", Callback = desc.Callback }))
	elseif kind == "label" then return wrap(g:AddLabel(desc.Text or ""))
	elseif kind == "colorpicker" then return wrap(g:AddColorPicker(desc.Flag or desc.Text, { Title = desc.Text, Default = desc.Default, Callback = desc.Callback }))
	end
	return { instance = parent, set = function() end, get = function() end, setEnabled = function() end, destroy = function() end }
end
FluentA.notify = function(d) pcall(function() genv.Fluent:Notify({ Title = d.Title, Content = d.Body, Duration = d.Duration }) end) end
Lib.registerBackend(FluentA)

-- Orion
local OrionA = { name = "orion", priority = 40, caps = { button = true, toggle = true, slider = true, dropdown = true, textbox = true, keybind = true, label = true, paragraph = true } }
OrionA.detect = function() return genv.OrionLib ~= nil or (Env:Ok("net") and Env:Ok("loadstring")) end
OrionA.load = function()
	if genv.OrionLib then return true end
	local src = fetchSource(Lib.Sources.Orion)
	if not src then return false end
	genv.OrionLib = runSource(src)
	return genv.OrionLib ~= nil
end
OrionA.mount = function(opts)
	local O = genv.OrionLib
	local w = O:MakeWindow({ Name = opts.Title or Lib.Name, HidePremium = false, SaveConfig = false })
	local h = { instance = w, lib = O }
	function h.setTitle(t) pcall(function() w:SetTitle(t) end) end
	function h.setMini() end
	function h.setLocked() end
	function h.destroy() pcall(function() O:Destroy() end) end
	return h
end
OrionA.tab = function(root, desc)
	local t = root.instance:MakeTab({ Name = desc.Name, Icon = desc.Icon })
	local h = { instance = t }
	function h.select() end
	function h.setBadge() end
	return h
end
OrionA.section = function(tab, desc)
	local s = tab.instance:AddSection({ Name = desc.Name or "" })
	return { container = s, instance = s }
end
OrionA.build = function(kind, parent, desc)
	local s = parent
	local h = { enabled = true }
	local function wrap(obj)
		h.instance = obj
		h.set = function(v) pcall(function() obj:Set(v) end) end
		h.get = function() return Lib.Flags[desc.Flag] end
		h.setEnabled = function(v) h.enabled = v end
		h.destroy = function() pcall(function() obj:Destroy() end) end
		return h
	end
	if kind == "button" then return wrap(s:AddButton({ Name = desc.Text, Callback = desc.Callback }))
	elseif kind == "toggle" then return wrap(s:AddToggle({ Name = desc.Text, Default = desc.Default, Flag = desc.Flag, Callback = desc.Callback }))
	elseif kind == "slider" then return wrap(s:AddSlider({ Name = desc.Text, Min = desc.Min or 0, Max = desc.Max or 100, Default = desc.Default, Increment = desc.Step or 1, ValueName = desc.Text, Callback = desc.Callback }))
	elseif kind == "dropdown" or kind == "multi" then return wrap(s:AddDropdown({ Name = desc.Text, Default = desc.Default, Options = desc.Options, Callback = desc.Callback }))
	elseif kind == "textbox" then return wrap(s:AddTextbox({ Name = desc.Text, Default = desc.Default, TextDisappear = false, Callback = desc.Callback }))
	elseif kind == "keybind" then return wrap(s:AddKeybind({ Name = desc.Text, Default = desc.Default, Callback = desc.Callback }))
	elseif kind == "label" or kind == "paragraph" then return wrap(s:AddParagraph({ Title = desc.Title or desc.Text or "", Content = desc.Content or "" }))
	end
	return { instance = parent, set = function() end, get = function() end, setEnabled = function() end, destroy = function() end }
end
OrionA.notify = function(d) pcall(function() genv.OrionLib:MakeNotification({ Name = d.Title, Content = d.Body, Time = (d.Duration or 4) }) end) end
Lib.registerBackend(OrionA)

--=====================================================================
-- §9  FACADE
--=====================================================================
local Comp = {}
Comp.__index = Comp

function Lib._setFlag(flag, value)
	if not flag then return end
	Lib.Flags[flag] = value
	Lib._evaluateDeps()
	Lib._configDirty = true
end

function Lib._evaluateDeps()
	for _, d in Lib._deps do
		local cur = Lib.Flags[d.flag]
		local want = type(d.expected) == "function" and d.expected(cur) or d.expected
		local on = (cur == want)
		if on ~= d.last then
			d.last = on
			for _, t in d.targets do
				if t.setEnabled then t.setEnabled(on) end
				if t.instance then t.instance.Visible = on end
			end
		end
	end
end

function Comp:_wrap(h, desc, kind)
	local o = setmetatable({ _h = h, Flag = desc.Flag }, Comp)
	Lib.Registry[#Lib.Registry + 1] = { Text = desc.Text or desc.Title, Object = o, Flag = desc.Flag }
	if desc.Flag then
		Lib.Options[desc.Flag] = {
			Set = function(v) o:Set(v) end,
			Get = function() return o:Get() end,
			Type = kind,
		}
		if desc.Default ~= nil then Lib.Flags[desc.Flag] = desc.Default end
	end
	return o
end

function Comp:Set(v) if self._h.set then self._h.set(v) end return self end
function Comp:Get() return self._h.get and self._h.get() end
function Comp:Enable(v) if self._h.setEnabled then self._h.setEnabled(v) end return self end
function Comp:Focus()
	if self._h.instance and self._h.instance:IsA("GuiObject") then
		local orig = self._h.instance.BackgroundTransparency
		self._h.instance.BackgroundTransparency = 0.8
		task.delay(0.4, function() if self._h.instance then self._h.instance.BackgroundTransparency = orig end end)
	end
end
function Comp:Destroy() if self._h.destroy then self._h.destroy() end end

local Section = {}
Section.__index = Section
function Section:Add(kind, desc)
	desc = desc or {}
	local h = Lib.Env.Backend.build(kind, self._h.container, desc)
	local o = Comp:_wrap(h, desc, kind)
	if desc.Depends then
		table.insert(Lib._deps, { flag = desc.Depends[1], expected = desc.Depends[2], targets = { h }, last = true })
		Lib._evaluateDeps()
	end
	return o
end
function Section:Button(d) return self:Add("button", d) end
function Section:Toggle(d) return self:Add("toggle", d) end
function Section:Slider(d) return self:Add("slider", d) end
function Section:RangeSlider(d) return self:Add("range", d) end
function Section:Dropdown(d) return self:Add("dropdown", d) end
function Section:MultiDropdown(d) return self:Add("multi", d) end
function Section:Textbox(d) return self:Add("textbox", d) end
function Section:Keybind(d) return self:Add("keybind", d) end
function Section:ColorPicker(d) return self:Add("colorpicker", d) end
function Section:Label(d) return self:Add("label", d) end
function Section:Paragraph(d) return self:Add("paragraph", d) end
function Section:Code(d) return self:Add("code", d) end
function Section:Divider(d) return self:Add("divider", d or {}) end
function Section:Progress(d) return self:Add("progress", d) end
function Section:CircularProgress(d) return self:Add("circle", d) end
function Section:SetOpen(v) self._h.setOpen(v) end
function Section:Destroy() if self._h.instance then self._h.instance:Destroy() end end

local Tab = {}
Tab.__index = Tab
function Tab:Section(desc)
	desc = desc or {}
	local h = Lib.Env.Backend.section(self._h, desc)
	return setmetatable({ _h = h, Name = desc.Name }, Section)
end
function Tab:Select() self._h.select() end
function Tab:Badge(v) self._h.setBadge(v) end
function Tab:Destroy()
	if self._h.page then self._h.page:Destroy() end
	if self._h.instance then self._h.instance:Destroy() end
end

local WindowObj = {}
WindowObj.__index = WindowObj
function Lib:Window(opts)
	opts = opts or {}
	local root = Lib._resolver.mount(opts)
	local self = setmetatable({ _root = root, _tabs = {}, Title = opts.Title }, WindowObj)
	table.insert(Lib._windows, self)
	return self
end
function WindowObj:Tab(desc)
	local h = Lib.Env.Backend.tab(self._root, desc)
	local t = setmetatable({ _h = h, Name = desc.Name }, Tab)
	table.insert(self._tabs, t)
	if #self._tabs == 1 then h.select() end
	return t
end
function WindowObj:Notify(d) return Lib:Notify(d) end
function WindowObj:SetLocked(v) self._root.setLocked(v) end
function WindowObj:SetMini(v) self._root.setMini(v) end
function WindowObj:SetTitle(t) self._root.setTitle(t) end
function WindowObj:Destroy() for _, t in self._tabs do t:Destroy() end self._root.destroy() end

--=====================================================================
-- §10  BİLDİRİM + TOAST + MERKEZ + TOOLTIP
--=====================================================================
Lib._notifHistory = {}
local toastLayer
local COLORS = { info = "Accent", success = "Success", warn = "Warn", error = "Danger" }

local function ensureLayer()
	if toastLayer and toastLayer.Parent then return toastLayer end
	local gui = Instance.new("ScreenGui")
	gui.Name = "VNR_Toast"
	gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100000; gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parentForGui()
	toastLayer = Util.create("Frame", {
		Name = "Layer", Size = UDim2.fromOffset(300, 400), AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -14, 1, -14), BackgroundTransparency = 1, Parent = gui,
	})
	Util.list(toastLayer, Enum.FillDirection.Vertical, 8, nil, Enum.VerticalAlignment.Bottom)
	return toastLayer
end

function Lib:Notify(d)
	d = d or {}
	local kind = d.Type or "info"
	local color = Theme:Get(COLORS[kind] or "Accent")
	table.insert(Lib._notifHistory, { Title = d.Title, Body = d.Body, Type = kind, Time = os.time() })
	if Env.Backend and Env.Backend.notify then
		Env.Backend.notify({ Title = d.Title, Body = d.Body, Duration = d.Duration, Icon = d.Icon })
	end

	local layer = ensureLayer()
	local card = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme:Get("Surface"), BackgroundTransparency = 0.05, Parent = layer })
	Util.corner(card, 10); Util.stroke(card, color, 1, 0.3); Util.pad(card, 10, 12, 10, 12)
	local bar = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = color, Parent = card })
	Util.corner(bar, 1)
	Util.create("TextLabel", { Text = d.Title or "", Font = Theme.Fonts.Bold, TextSize = 13, TextColor3 = Theme:Get("Text"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	Util.create("TextLabel", { Text = d.Body or "", Font = Theme.Fonts.Regular, TextSize = 11, TextColor3 = Theme:Get("SubText"), TextWrapped = true, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = Enum.TextXAlignment.Left, Parent = card })
	local life = d.Duration or 4
	Util.tween(bar, { Size = UDim2.fromScale(0, 0.005) }, life, Enum.EasingStyle.Linear)
	task.delay(life, function()
		if card.Parent then
			Util.tween(card, { BackgroundTransparency = 1 }, 0.25)
			task.delay(0.3, function() card:Destroy() end)
		end
	end)
	return card
end

function Lib:NotificationCenter()
	local gui = Instance.new("ScreenGui"); gui.Name = "VNR_NotifCenter"; gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true; gui.DisplayOrder = 100001; gui.Parent = parentForGui()
	local panel = Util.create("Frame", { Size = UDim2.fromOffset(320, 400), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Theme:Get("Window"), BackgroundTransparency = 0.05, Parent = gui })
	Util.corner(panel, 14); Util.stroke(panel, Theme:Get("Border"), 1, 0.3); Util.pad(panel, 12, 12, 12, 12)
	Util.create("TextLabel", { Text = I18n:t("notifications"), Font = Theme.Fonts.Bold, TextSize = 14, TextColor3 = Theme:Get("Text"), BackgroundTransparency = 1, Size = UDim2.new(1, -40, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
	local close = Util.create("TextButton", { Text = "✕", Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, TextColor3 = Theme:Get("SubText"), Font = Theme.Fonts.Bold, Parent = panel })
	close.Activated:Connect(function() gui:Destroy() end)
	local scroll = Util.create("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -30), Position = UDim2.fromOffset(0, 30), BackgroundTransparency = 1, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = panel })
	Util.list(scroll, Enum.FillDirection.Vertical, 6)
	for i = #Lib._notifHistory, 1, -1 do
		local n = Lib._notifHistory[i]
		local c = Util.create("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme:Get("Surface"), Parent = scroll })
		Util.corner(c, 8); Util.pad(c, 8, 10, 8, 10)
		Util.create("TextLabel", { Text = n.Title or "", Font = Theme.Fonts.Bold, TextSize = 12, TextColor3 = Theme:Get(COLORS[n.Type] or "Accent"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), TextXAlignment = Enum.TextXAlignment.Left, Parent = c })
		Util.create("TextLabel", { Text = n.Body or "", Font = Theme.Fonts.Regular, TextSize = 11, TextColor3 = Theme:Get("SubText"), TextWrapped = true, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = Enum.TextXAlignment.Left, Parent = c })
	end
	if #Lib._notifHistory == 0 then
		Util.create("TextLabel", { Text = I18n:t("empty"), Font = Theme.Fonts.Regular, TextSize = 12, TextColor3 = Theme:Get("Muted"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), Parent = scroll })
	end
	return gui
end

function Lib._tip(target, text)
	local tipGui
	Util.track(target.MouseEnter:Connect(function()
		if tipGui then return end
		local holder = target:FindFirstAncestorWhichIsA("ScreenGui")
		if not holder then return end
		tipGui = Util.create("TextLabel", {
			Text = text, Font = Theme.Fonts.Regular, TextSize = 11, TextColor3 = Theme:Get("Text"),
			BackgroundColor3 = Theme:Get("SurfaceAlt"), AutomaticSize = Enum.AutomaticSize.XY,
			Position = UDim2.fromOffset(target.AbsolutePosition.X, target.AbsolutePosition.Y - 24),
			Parent = holder,
		})
		Util.corner(tipGui, 5); Util.pad(tipGui, 4, 7, 4, 7)
	end))
	Util.track(target.MouseLeave:Connect(function() if tipGui then tipGui:Destroy(); tipGui = nil end end))
end

--=====================================================================
-- §11  TEMA EDİTÖRÜ + KOMUT PALETİ + ARAMA
--=====================================================================
function Lib:ThemeEditor()
	if not Lib._ui then return end
	local tab = Lib._ui:Tab({ Name = I18n:t("theme_editor") })
	local s = tab:Section({ Name = "Palet" })
	local keys = { "Window", "Surface", "SurfaceAlt", "Border", "Accent", "Accent2", "Text", "SubText", "Success", "Danger" }
	for _, k in keys do
		s:ColorPicker({ Text = k, Default = Theme:Get(k), Callback = function(c)
			local p = Theme.Palette[Theme.Current]
			p[k] = c
			for _, b in Theme._binds do
				if b.key == k and b.inst.Parent then Util.safe(function() b.inst[b.prop] = c end) end
			end
		end })
	end
	local g = tab:Section({ Name = "Geometri" })
	g:Slider({ Text = "Köşe", Min = 0, Max = 28, Default = Style.Rounded, Callback = function(v) Style.Rounded = v end })
	g:Slider({ Text = "Saydamlık", Min = 0, Max = 0.6, Step = 0.01, Default = Style.Transparency, Callback = function(v) Style.Transparency = v end })
	g:Slider({ Text = "Blur", Min = 0, Max = 40, Default = Style.Blur, Callback = function(v)
		local b = Lighting:FindFirstChild("VNR_Blur")
		if b then b.Size = v end
	end })
	g:Dropdown({ Text = "Font", Options = Theme.FontMap, Default = "Gotham", Callback = function(v)
		if Enum.Font[v] then Theme.Fonts.Regular = Enum.Font[v] end
	end })
	g:Dropdown({ Text = "Tema", Options = Theme:GetAll(), Default = Theme.Current, Callback = function(v) Theme:Set(v) end })
	g:Textbox({ Text = "Tema adı", Placeholder = "kaydet...", Callback = function(v)
		if v ~= "" then Theme:SaveCustom(v); Lib:Notify({ Title = "Tema", Body = v, Type = "success" }) end
	end })
	g:Button({ Text = I18n:t("undo"), Callback = function() Lib:Undo() end })
	g:Button({ Text = I18n:t("redo"), Callback = function() Lib:Redo() end })
	tab:Select()
end

function Lib:CommandPalette()
	if Lib._paletteGui and Lib._paletteGui.Parent then Lib._paletteGui:Destroy() end
	local gui = Instance.new("ScreenGui"); gui.Name = "VNR_Palette"; gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true; gui.DisplayOrder = 100002; gui.Parent = parentForGui()
	Lib._paletteGui = gui
	local shade = Util.create("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.55, Parent = gui })
	local box = Util.create("Frame", { Size = UDim2.fromOffset(420, 300), Position = UDim2.fromScale(0.5, 0.35), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Theme:Get("Window"), Parent = gui })
	Util.corner(box, 14); Util.stroke(box, Theme:Get("Border"), 1, 0.3); Util.pad(box, 10, 10, 10, 10)
	local input = Util.create("TextBox", { Text = "", PlaceholderText = I18n:t("command_palette") .. "  (CTRL+K)", Font = Theme.Fonts.Regular, TextSize = 14, TextColor3 = Theme:Get("Text"), BackgroundColor3 = Theme:Get("SurfaceAlt"), ClearTextOnFocus = true, Size = UDim2.new(1, 0, 0, 34), Parent = box })
	Util.corner(input, 8)
	local list = Util.create("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -44), Position = UDim2.fromOffset(0, 44), BackgroundTransparency = 1, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = box })
	Util.list(list, Enum.FillDirection.Vertical, 3)

	local function build(q)
		for _, c in list:GetChildren() do if c:IsA("TextButton") then c:Destroy() end end
		local count = 0
		for _, e in Lib.Registry do
			if count >= 40 then break end
			local text = e.Text or ""
			if q == "" or text:lower():find(q:lower(), 1, true) then
				count += 1
				local b = Util.create("TextButton", { Text = text, Font = Theme.Fonts.Regular, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Theme:Get("Text"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Parent = list })
				Util.pad(b, 0, 8, 0, 8)
				b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.85; b.BackgroundColor3 = Theme:Get("Accent") end)
				b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
				b.Activated:Connect(function()
					gui:Destroy()
					if e.Object and e.Object.Focus then e.Object:Focus() end
				end)
			end
		end
	end
	build("")
	input:GetPropertyChangedSignal("Text"):Connect(function() build(input.Text) end)
	input:CaptureFocus()
	shade.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then gui:Destroy() end end)
	Util.track(UserInputService.InputBegan:Connect(function(i, gp)
		if gp then return end
		if i.KeyCode == Enum.KeyCode.Escape and gui.Parent then gui:Destroy() end
	end))
	return gui
end

function Lib:Search()
	local gui = Instance.new("ScreenGui"); gui.Name = "VNR_Search"; gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true; gui.DisplayOrder = 100003; gui.Parent = parentForGui()
	local panel = Util.create("Frame", { Size = UDim2.fromOffset(340, 320), Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Theme:Get("Window"), Parent = gui })
	Util.corner(panel, 12); Util.pad(panel, 10, 10, 10, 10)
	local input = Util.create("TextBox", { PlaceholderText = I18n:t("search"), Font = Theme.Fonts.Regular, TextSize = 13, TextColor3 = Theme:Get("Text"), BackgroundColor3 = Theme:Get("SurfaceAlt"), Size = UDim2.new(1, 0, 0, 30), Parent = panel })
	Util.corner(input, 7)
	local out = Util.create("ScrollingFrame", { Size = UDim2.new(1, 0, 1, -40), Position = UDim2.fromOffset(0, 40), BackgroundTransparency = 1, ScrollBarThickness = 2, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, BorderSizePixel = 0, Parent = panel })
	Util.list(out, Enum.FillDirection.Vertical, 3)
	local function run(q)
		for _, c in out:GetChildren() do if c:IsA("TextLabel") then c:Destroy() end end
		for _, e in Lib.Registry do
			if e.Text and (q == "" or e.Text:lower():find(q:lower(), 1, true)) then
				Util.create("TextLabel", { Text = e.Text, Font = Theme.Fonts.Regular, TextSize = 12, TextColor3 = Theme:Get("SubText"), TextXAlignment = Enum.TextXAlignment.Left, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 24), Parent = out })
			end
		end
	end
	run("")
	input:GetPropertyChangedSignal("Text"):Connect(function() run(input.Text) end)
	input:CaptureFocus()
	return gui
end

--=====================================================================
-- §12  CONFIG + UNDO/REDO + OTO KAYIT
--=====================================================================
Lib._undo, Lib._redo = {}, {}
Lib.ConfigPath = Lib.Name .. "/configs/"
Lib.AutoSave = true

local function fsWrite(path, data)
	if not Env:Ok("fsWrite") then return false end
	return (pcall(writefile, path, data))
end
local function fsRead(path)
	if not Env:Ok("fsRead") then return nil end
	local ok, d = pcall(readfile, path)
	return ok and d or nil
end

function Lib._snapshot()
	local snap = {}
	for k, v in Lib.Flags do snap[k] = v end
	return snap
end

function Lib:Undo()
	local prev = table.remove(Lib._undo)
	if not prev then return end
	table.insert(Lib._redo, Lib._snapshot())
	for k, v in prev do if Lib.Options[k] then Lib.Options[k].Set(v) end end
end
function Lib:Redo()
	local nxt = table.remove(Lib._redo)
	if not nxt then return end
	table.insert(Lib._undo, Lib._snapshot())
	for k, v in nxt do if Lib.Options[k] then Lib.Options[k].Set(v) end end
end

function Lib:SaveConfig(name)
	name = name or Store.profile or "default"
	table.insert(Lib._undo, Lib._snapshot())
	local data = HttpService:JSONEncode(Lib._snapshot())
	if fsWrite(Lib.ConfigPath .. name .. ".json", data) then
		Lib:Notify({ Title = I18n:t("save"), Body = name, Type = "success" })
	else
		Lib:ExportConfig()
	end
end
function Lib:LoadConfig(name)
	name = name or Store.profile or "default"
	local raw = fsRead(Lib.ConfigPath .. name .. ".json")
	if not raw then return Lib:Notify({ Title = I18n:t("load"), Body = I18n:t("empty"), Type = "warn" }) end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok then return end
	for k, v in data do if Lib.Options[k] then Lib.Options[k].Set(v) end end
	Lib:Notify({ Title = I18n:t("load"), Body = name, Type = "success" })
end
function Lib:ResetConfig()
	for k in Lib.Options do Lib.Options[k].Set(nil) end
	Lib:Notify({ Title = I18n:t("reset"), Type = "warn" })
end
function Lib:ExportConfig()
	local data = HttpService:JSONEncode(Lib._snapshot())
	local fn = setclipboard or toclipboard
	if fn and Env:Ok("clipboard") then
		pcall(fn, data)
		Lib:Notify({ Title = I18n:t("export"), Body = "panoya kopyalandı", Type = "info" })
	end
	return data
end
function Lib:ImportConfig(raw)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok then return Lib:Notify({ Title = I18n:t("import"), Type = "error" }) end
	for k, v in data do if Lib.Options[k] then Lib.Options[k].Set(v) end end
end
function Lib:Profile(name)
	Store.profile = name
	Lib:LoadConfig(name)
end

Lib._autosaveConn = task.spawn(function()
	while true do
		task.wait(20)
		if Lib._configDirty and Lib.AutoSave then
			Lib._configDirty = false
			fsWrite(Lib.ConfigPath .. (Store.profile or "default") .. ".json", HttpService:JSONEncode(Lib._snapshot()))
		end
	end
end)

--=====================================================================
-- §13  KEYBIND YÖNETİCİSİ + WIDGET + WATERMARK + PERF
--=====================================================================
function Lib:KeybindManager()
	if not Lib._ui then return end
	local tab = Lib._ui:Tab({ Name = I18n:t("keybinds") })
	local s = tab:Section({ Name = I18n:t("keybinds") })
	local found = false
	for flag, opt in Lib.Options do
		if opt.Type == "keybind" then
			found = true
			s:Keybind({ Text = flag, Default = Lib.Flags[flag], Callback = function(k)
				Lib.Flags[flag] = k
				Lib:Notify({ Title = flag, Body = tostring(k), Type = "info" })
			end })
		end
	end
	if not found then s:Label({ Text = I18n:t("empty") }) end
	tab:Select()
end

function Lib:Widget(title, content)
	local gui = Instance.new("ScreenGui"); gui.Name = "VNR_Widget"; gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true; gui.DisplayOrder = 100004; gui.Parent = parentForGui()
	local w = Util.create("Frame", { Size = UDim2.fromOffset(200, 60), Position = UDim2.fromOffset(40, 40), BackgroundColor3 = Theme:Get("Window"), Parent = gui })
	Util.corner(w, 10); Util.stroke(w, Theme:Get("Border"), 1, 0.3)
	local drag
	Util.track(w.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			drag = i.Position - w.AbsolutePosition
		end
	end))
	Util.track(UserInputService.InputChanged:Connect(function(i)
		if drag then local p = i.Position - drag w.Position = UDim2.fromOffset(p.X, p.Y) end
	end))
	Util.track(UserInputService.InputEnded:Connect(function() drag = nil end))
	Util.create("TextLabel", { Text = title, Font = Theme.Fonts.Bold, TextSize = 12, TextColor3 = Theme:Get("Text"), BackgroundTransparency = 1, Size = UDim2.new(1, -10, 0, 20), Position = UDim2.fromOffset(8, 6), TextXAlignment = Enum.TextXAlignment.Left, Parent = w })
	Util.create("TextLabel", { Text = content or "", Font = Theme.Fonts.Regular, TextSize = 11, TextColor3 = Theme:Get("SubText"), BackgroundTransparency = 1, Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 26), TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = w })
	return { instance = w, destroy = function() gui:Destroy() end }
end

function Lib:Watermark(text, corner)
	local gui = Instance.new("ScreenGui"); gui.Name = "VNR_WM"; gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true; gui.DisplayOrder = 100005; gui.Parent = parentForGui()
	local pos = corner == "bottomleft" and UDim2.new(0, 12, 1, -30) or UDim2.new(0, 12, 0, 12)
	local l = Util.create("TextLabel", { Text = text, Font = Theme.Fonts.Bold, TextSize = 13, TextColor3 = Theme:Get("Accent"), BackgroundColor3 = Theme:Get("Window"), BackgroundTransparency = 0.3, Position = pos, AutomaticSize = Enum.AutomaticSize.XY, Parent = gui })
	Util.corner(l, 6); Util.pad(l, 5, 10, 5, 10)
	return { instance = l, destroy = function() gui:Destroy() end }
end

function Lib:PerformanceMonitor()
	local gui = Instance.new("ScreenGui"); gui.Name = "VNR_Perf"; gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true; gui.DisplayOrder = 100006; gui.Parent = parentForGui()
	local f = Util.create("Frame", { Size = UDim2.fromOffset(150, 64), Position = UDim2.new(1, -160, 0, 12), BackgroundColor3 = Theme:Get("Window"), Parent = gui })
	Util.corner(f, 8); Util.pad(f, 6, 8, 6, 8)
	local fps = Util.create("TextLabel", { Text = "FPS: --", Font = Theme.Fonts.Mono, TextSize = 11, TextColor3 = Theme:Get("Text"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	local ping = Util.create("TextLabel", { Text = "PING: --", Font = Theme.Fonts.Mono, TextSize = 11, TextColor3 = Theme:Get("SubText"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 16), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	local inst = Util.create("TextLabel", { Text = "INST: --", Font = Theme.Fonts.Mono, TextSize = 11, TextColor3 = Theme:Get("Muted"), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 32), TextXAlignment = Enum.TextXAlignment.Left, Parent = f })
	local frames, acc = 0, 0
	Util.track(RunService.RenderStepped:Connect(function(dt)
		frames += 1; acc += dt
		if acc >= 1 then
			fps.Text = "FPS: " .. frames
			frames, acc = 0, 0
			local ok, p = pcall(function() return LocalPlayer:GetNetworkPing() * 1000 end)
			ping.Text = "PING: " .. (ok and math.floor(p) or "--")
			inst.Text = "INST: " .. #game:GetDescendants()
		end
	end))
	return { instance = f, destroy = function() gui:Destroy() end }
end

--=====================================================================
-- §14  PLAYGROUND + BAŞLATMA + YIKIM
--=====================================================================
function Lib:Playground()
	if not Lib._ui then return end
	local tab = Lib._ui:Tab({ Name = "Playground" })
	local s = tab:Section({ Name = "Bileşenler" })
	s:Label({ Text = "Tüm bileşenler burada." })
	s:Button({ Text = "Buton", Description = "callback örneği", Callback = function() Lib:Notify({ Title = "Buton", Body = "tıklandı", Type = "success" }) end })
	s:Toggle({ Text = "Toggle", Description = "aç/kapa", Default = true, Flag = "pg_toggle" })
	s:Slider({ Text = "Slider", Min = 0, Max = 100, Default = 50, Flag = "pg_slider" })
	s:RangeSlider({ Text = "Range", Min = 0, Max = 100, Default = { 20, 80 }, Flag = "pg_range" })
	s:Dropdown({ Text = "Dropdown", Options = { "a", "b", "c" }, Flag = "pg_drop" })
	s:MultiDropdown({ Text = "Multi", Options = { "x", "y", "z" }, Flag = "pg_multi" })
	s:Textbox({ Text = "Textbox", Placeholder = "yaz...", Flag = "pg_text" })
	s:Keybind({ Text = "Keybind", Flag = "pg_key" })
	s:ColorPicker({ Text = "Renk", Flag = "pg_color" })
	s:Paragraph({ Title = "Paragraph", Content = "Başlık ve gövde." })
	s:Code({ Code = 'print("merhaba")' })
	s:Divider()
	s:Progress({ Text = "Progress" }):Set(0.4)
	s:CircularProgress({}):Set(0.7)
	local dep = tab:Section({ Name = "Bağımlılık" })
	dep:Toggle({ Text = "Ana anahtar", Flag = "pg_master", Default = false })
	dep:Button({ Text = "Bağımlı buton", Depends = { "pg_master", true }, Callback = function() Lib:Notify({ Title = "Bağımlı", Type = "info" }) end })
	tab:Select()
end

function Lib:Init(opts)
	opts = opts or {}
	Lib._ui = Lib:Window({ Title = opts.Title or Lib.Name, Subtitle = opts.Subtitle, Width = opts.Width, Height = opts.Height })
	local win = Lib._ui
	local home = win:Tab({ Name = "Ana" })
	local genel = home:Section({ Name = "Genel" })
	genel:Button({ Text = I18n:t("theme_editor"), Callback = function() Lib:ThemeEditor() end })
	genel:Button({ Text = I18n:t("command_palette"), Description = "CTRL+K", Callback = function() Lib:CommandPalette() end })
	genel:Button({ Text = "Ara", Callback = function() Lib:Search() end })
	local araclar = home:Section({ Name = "Araçlar" })
	araclar:Button({ Text = I18n:t("notifications"), Callback = function() Lib:NotificationCenter() end })
	araclar:Button({ Text = I18n:t("keybinds"), Callback = function() Lib:KeybindManager() end })
	araclar:Button({ Text = "Playground", Callback = function() Lib:Playground() end })
	araclar:Button({ Text = "Performans", Callback = function() Lib:PerformanceMonitor() end })
	local cfg = home:Section({ Name = "Config" })
	cfg:Button({ Text = I18n:t("save"), Callback = function() Lib:SaveConfig() end })
	cfg:Button({ Text = I18n:t("load"), Callback = function() Lib:LoadConfig() end })
	cfg:Button({ Text = I18n:t("export"), Callback = function() Lib:ExportConfig() end })
	cfg:Toggle({ Text = I18n:t("auto_save"), Default = true, Callback = function(v) Lib.AutoSave = v end })

	Util.track(UserInputService.InputBegan:Connect(function(i, gp)
		if gp then return end
		if i.KeyCode == Enum.KeyCode.K and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
			Lib:CommandPalette()
		end
	end))

	if Env.Score < Env.THRESHOLD then
		Lib:Notify({
			Title = "Kısıtlı ortam",
			Body = "Backend: " .. tostring(Env.Backend and Env.Backend.name) .. " · düşen: " .. table.concat(Env.Degraded, ", "),
			Type = "warn", Duration = 8,
		})
	end
	return win
end

function Lib:Destroy()
	for _, c in Lib._conns do pcall(function() c:Disconnect() end) end
	table.clear(Lib._conns)
	for _, w in Lib._windows do pcall(function() w:Destroy() end) end
	table.clear(Lib._windows)
	local b = Lighting:FindFirstChild("VNR_Blur")
	if b then b:Destroy() end
	if Lib._paletteGui then Lib._paletteGui:Destroy() end
	table.clear(Lib._deps)
	table.clear(Lib.Registry)
end

genv.Veneer = Lib
return Lib
