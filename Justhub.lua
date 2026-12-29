--[[ JUST HUB — หน้าใส่คีย์ v19.1
     คีย์ผ่าน -> เรียก GameLoader -> เปิดสคิปของเกม ]]
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TweenService")
local SS = game:GetService("SoundService")
local HTTP = game:GetService("HttpService")
if not game:IsLoaded() then game.Loaded:Wait() end
local LP = Players.LocalPlayer
local PG = LP:WaitForChild("PlayerGui")
local MOB = UIS.TouchEnabled and not UIS.KeyboardEnabled
local LS = loadstring or load

-- ===== ตั้งค่า =====
local SERVICE_ID = "justhubkey"
local DISCORD_URL = "https://discord.gg/er5KkVYeS8"
local BUY_URL = "https://ads.pandauth.com/getkey/justhubkey"
local SAVE_FILE = "JustHub_SavedKey.json"
local LOADER_URL = "https://raw.githubusercontent.com/oveearn20/Game/main/GameLoader.lua"
-- รหัสถอดไฟล์แมพ ต้อง obfuscate ไฟล์นี้ก่อนแจก
local DECRYPT_KEY = "Justreally095"

_G.JustHubExpiry = 0

-- ===== จำคีย์ / โหลดไฟล์ (เหมือนเดิม) =====
local function SaveKey(k, p, e)
    pcall(function()
        if writefile then
            writefile(SAVE_FILE, HTTP:JSONEncode({
                key = k, premium = p, expiry = e or 0, usedAt = os.time()
            }))
        end
    end)
end

local function LoadKey()
    local ok, data = pcall(function()
        if isfile and isfile(SAVE_FILE) then
            return HTTP:JSONDecode(readfile(SAVE_FILE))
        end
        return nil
    end)
    if ok then return data end
    return nil
end

local HTTP_METHODS = {
    function(url) return game:HttpGet(url, true) end,
    function(url) return game:HttpGet(url) end,
    function(url) return game:HttpGetAsync(url) end,
    function(url)
        if not request then error("no request") end
        local r = request({Url = url, Method = "GET"})
        if r and r.Body then return r.Body end
        error("empty body")
    end,
    function(url)
        if not syn or not syn.request then error("no syn") end
        local r = syn.request({Url = url, Method = "GET"})
        if r and r.Body then return r.Body end
        error("empty body")
    end,
    function(url)
        if not http_request then error("no http_request") end
        local r = http_request({Url = url, Method = "GET"})
        if r and r.Body then return r.Body end
        error("empty body")
    end,
}

local function httpGet(url)
    local lastErr = "unknown"
    for i = 1, #HTTP_METHODS do
        local fn = HTTP_METHODS[i]
        local ok, result = pcall(fn, url)
        if ok and type(result) == "string" and #result > 0 then
            print(">>> [HTTP] OK method #" .. i .. " | size:", #result)
            return result
        end
        lastErr = tostring(result)
    end
    warn(">>> [HTTP] FAILED:", lastErr)
    return nil, lastErr
end

local function LoadGame(validatedKey)
    -- ส่ง key จริง + เวลา ไปให้ GameLoader validate ซ้ำ (กัน bypass)
    local env = (getgenv and getgenv()) or _G
    env.JustHubSession = {
        key    = validatedKey,
        decKey = DECRYPT_KEY,   -- ส่งรหัสถอดให้ GameLoader
        t      = os.time(),
    }
    _G.JustHubAuth = nil  -- ลบตัวที่เคยถูก bypass ทิ้ง

    local src = httpGet(LOADER_URL .. "?nocache=" .. tostring(os.time()) .. tostring(math.random(1,999999)))
    if not src or #src < 30 or src:sub(1, 1) == "<" then
        return false, "HTTP_FAIL"
    end

    local fn, syntaxErr = LS(src)
    if not fn then
        warn(">>> [LOAD] SYNTAX:", tostring(syntaxErr))
        return false, "SYNTAX"
    end

    local success, ok, reason = pcall(fn)
    if not success then
        warn(">>> [LOAD] RUNTIME:", tostring(ok))
        return false, "RUNTIME"
    end
    if ok == false then
        return false, reason or "RUNTIME"
    end
    return true
end

-- ===== เช็กคีย์กับ PandaAuth =====
local PUSL
local pandaBusy = false
local function loadPanda() -- โหลดระบบคีย์ เรียกซ้ำได้จนกว่าจะติด
	if PUSL then return true end
	if pandaBusy then
		local t = os.clock()
		while pandaBusy and os.clock() - t < 15 do task.wait(0.1) end
		return PUSL ~= nil
	end
	pandaBusy = true
	for try = 1, 3 do
		local ok, lib = pcall(function()
			local src = httpGet("https://secure.pandauth.com/pv4/lib")
			if not src or src == "" then error("empty") end
			return LS(src)()
		end)
		if ok and lib and type(lib.configure) == "function" then
			pcall(function() lib.configure({ serviceId = SERVICE_ID }) end)
			PUSL = lib
			break
		end
		if try < 3 then task.wait(1) end
	end
	pandaBusy = false
	return PUSL ~= nil
end
task.spawn(loadPanda)

local function readExpiry(result) -- เวลาหมดอายุเป็นวินาที 0 = ไม่มีวันหมดอายุ
	for _, field in ipairs({ "expiresAtUnix", "expiry", "expires", "expiresAt", "expiresOn", "expiration", "validUntil", "timeRemaining", "remaining", "days",
		"expires_on", "expires_at", "expireson", "expiresat" }) do
		local v, at = result[field], 0
		if type(v) == "number" and v > 0 then
			if v > 1e12 then at = math.floor(v / 1000)
			elseif v > 1e9 then at = v
			elseif field == "days" then at = os.time() + v * 86400
			else at = os.time() + v end
		elseif type(v) == "string" then
			local y, mo, d, h, mi, s = v:match("(%d+)-(%d+)-(%d+)[ T](%d+):(%d+):(%d+)")
			if y then at = os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi), sec = tonumber(s) }) end
		end
		if at > 0 then return at end
	end
	return 0
end
-- คืน: ผ่านไหม, ข้อมูลหรือข้อความ, เป็นปัญหาเน็ตไหม (เน็ต = ลองใหม่ได้ คีย์ผิด = ไม่ต้องลอง)
local function validate(key)
	if not loadPanda() then return false, "ต่อระบบคีย์ไม่ได้ เช็กเน็ตแล้วลองใหม่", true end
	local ok, result = pcall(function() return PUSL.validate(key) end)
	if not ok or type(result) ~= "table" then return false, "ระบบคีย์ไม่ตอบ ลองใหม่อีกครั้ง", true end
	if result.success then return true, { premium = result.isPremium or false, expiry = readExpiry(result) } end
	local raw = tostring(result.message or "")
	local low = raw:lower()
	for _, w in ipairs({ "network", "timeout", "timed out", "connect", "http", "too many", "rate limit", "try again", "server error" }) do
		if low:find(w, 1, true) then return false, "ระบบคีย์ไม่ตอบ ลองใหม่อีกครั้ง", true end
	end
	if low:find("expire", 1, true) then return false, "คีย์หมดอายุแล้ว กดรับคีย์ใหม่", false end
	if low:find("hwid", 1, true) or low:find("device", 1, true) then return false, "คีย์นี้ผูกกับเครื่องอื่นอยู่ แจ้งใน Discord", false end
	return false, raw ~= "" and not low:find("invalid", 1, true) and not low:find("not found", 1, true) and ("คีย์ใช้ไม่ได้: " .. raw:sub(1, 60)) or "คีย์ไม่ถูกต้อง เช็กแล้ววางใหม่", false
end
local WHY = {
	UNSUPPORTED = "เกมนี้ยังไม่มีสคิป",
	HTTP_FAIL = "โหลดสคิปไม่ได้ เช็กเน็ตแล้วลองใหม่",
	INVALID_KEY = "ตรวจคีย์รอบสองไม่ผ่าน ลองใหม่อีกครั้ง",
	SYNTAX = "ไฟล์สคิปเสีย แจ้งใน Discord",
	RUNTIME = "สคิปเปิดไม่ขึ้น ลองใหม่อีกครั้ง",
}
local AGAIN = { HTTP_FAIL = true, INVALID_KEY = true } -- เหตุผลที่ลองใหม่เองได้

-- ===== ตัวช่วยวาด =====
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local C = {
	ink = rgb(255, 246, 240), dim = rgb(201, 180, 222), faint = rgb(140, 118, 170), night = rgb(22, 10, 48),
	peach = rgb(255, 207, 131), pink = rgb(255, 158, 196), gold = rgb(255, 198, 92), coral = rgb(240, 143, 110),
	good = rgb(95, 224, 170), bad = rgb(255, 105, 125), dark = rgb(42, 15, 54),
}
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function box(parent, x, y, w, h, color, alpha, radius, z)
	local f = new("Frame", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = color, BackgroundTransparency = alpha or 0,
		BorderSizePixel = 0, ZIndex = z or 1 }, parent)
	if radius then new("UICorner", { CornerRadius = UDim.new(0, radius) }, f) end
	return f
end
local function label(parent, t, x, y, w, h, size, color, z, props)
	local l = new("TextLabel", { Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Text = t, TextSize = size, TextColor3 = color,
		Font = Enum.Font.GothamBold, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = z or 1 }, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end
local function fade(parent, rotation, colors) -- colors = { {ตำแหน่ง, สี}, ... }
	local keys = {}
	for i, k in ipairs(colors) do keys[i] = ColorSequenceKeypoint.new(k[1], k[2]) end
	return new("UIGradient", { Rotation = rotation, Color = ColorSequence.new(keys) }, parent)
end
local function line(parent, color, thick, alpha) return new("UIStroke", { Color = color, Thickness = thick, Transparency = alpha, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, parent) end
local function glow(parent, x, y, r, color, z, strong, rings) -- แสงฟุ้ง: วงกลมซ้อนกันหลายชั้น ยิ่งเยอะยิ่งเนียน
	rings = rings or 4
	for i = rings, 1, -1 do
		local s = r * (1 + 1.7 * i / rings)
		box(parent, x - s, y - s, s * 2, s * 2, color, 1 - (strong or 0.14) * 1.6 / rings, 999, z)
	end
end
local function tween(o, sec, props, style, dir, loops, back)
	local t = TS:Create(o, TweenInfo.new(sec, style or Enum.EasingStyle.Quart, dir or Enum.EasingDirection.Out, loops or 0, back or false), props)
	t:Play()
	return t
end
local SINE, INOUT = Enum.EasingStyle.Sine, Enum.EasingDirection.InOut
local function sound(id, volume, pitch)
	pcall(function()
		local s = SS:FindFirstChild("JustHub" .. id) or new("Sound", { Name = "JustHub" .. id, SoundId = "rbxassetid://" .. id }, SS)
		s.Volume, s.PlaybackSpeed, s.TimePosition = volume, pitch or 1, 0
		s:Play()
	end)
end
local function left(sec) -- เวลาที่เหลือแบบอ่านง่าย
	sec = math.max(0, math.floor(sec))
	local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
	if d > 0 then return d .. " วัน " .. h .. " ชม." end
	if h > 0 then return h .. " ชม. " .. m .. " นาที" end
	if m > 0 then return m .. " นาที " .. sec % 60 .. " วิ" end
	return sec .. " วิ"
end
local function screen(gui)
	local s = gui.AbsoluteSize
	if s.X > 50 and s.Y > 50 then return s end
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(800, 400)
end

-- ===== กล่องเวลาคีย์ (ลากย้ายได้) ชื่อ JustHubClock ต้องคงไว้ สคิปหลักดูจากชื่อนี้ =====
for _, name in ipairs({ "JustHubClock", "JustHubKeyUI" }) do
	local old = PG:FindFirstChild(name)
	if old then old:Destroy() end
end
local showClock
do
	local W, H = 172, 46
	local gui = new("ScreenGui", { Name = "JustHubClock", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, PG)
	local card = box(gui, 0, 0, W, H, rgb(255, 255, 255), 0.06, 15)
	card.Name, card.Active, card.Visible = "Clock", true, false
	fade(card, 20, { { 0, rgb(58, 26, 102) }, { 1, rgb(24, 11, 50) } })
	line(card, C.peach, 1.3, 0.35)
	local lamp = box(card, 14, 11, 18, 23, rgb(255, 255, 255), 0, 7, 3)
	fade(lamp, 90, { { 0, C.coral }, { 0.6, C.gold }, { 1, rgb(255, 240, 181) } })
	glow(card, 23, 23, 9, C.gold, 2, 0.2)
	local big = label(card, "--", 44, 5, W - 54, 20, 15, C.ink, 3, { Font = Enum.Font.GothamBlack })
	local small = label(card, "เวลาคีย์ที่เหลือ", 44, 25, W - 54, 14, 11, C.dim, 3)
	local moved = false
	local function place(x, y)
		local s, pad = screen(gui), 8
		card.Position = UDim2.fromOffset(math.clamp(x, pad, math.max(pad, s.X - W - pad)), math.clamp(y, pad, math.max(pad, s.Y - H - pad)))
	end
	local function home() local s = screen(gui) place(s.X - W - (MOB and 70 or 30), MOB and 70 or 50) end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if moved then place(card.AbsolutePosition.X, card.AbsolutePosition.Y) else home() end
	end)
	local from, start
	local function pointer(i) return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch end
	card.InputBegan:Connect(function(i) if pointer(i) then from, start = i.Position, card.AbsolutePosition end end)
	UIS.InputEnded:Connect(function(i) if pointer(i) then from = nil end end)
	UIS.InputChanged:Connect(function(i)
		if from and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			moved = true
			place(start.X + i.Position.X - from.X, start.Y + i.Position.Y - from.Y)
		end
	end)
	task.spawn(function()
		while gui.Parent do
			if card.Visible then
				local exp = tonumber(_G.JustHubExpiry) or 0
				local rest = exp - os.time()
				big.Text = exp <= 0 and "ไม่มีวันหมดอายุ" or rest <= 0 and "หมดเวลาแล้ว" or left(rest)
				small.Text = exp > 0 and rest <= 0 and "รับคีย์ใหม่เพื่อใช้ต่อ" or "เวลาคีย์ที่เหลือ"
				big.TextColor3 = exp > 0 and (rest < 3600 and C.bad or rest < 86400 and C.gold) or C.ink
			end
			task.wait(1)
		end
	end)
	function showClock()
		if card.Visible then return end
		home()
		card.Visible = true
		local pop = new("UIScale", { Scale = 0.3 }, card)
		tween(pop, 0.6, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

-- ===== หน้าต่างใส่คีย์ =====
local gui = new("ScreenGui", { Name = "JustHubKeyUI", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999998, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, PG)
local ui = {}

-- แถบเล็กตอนเช็กคีย์ที่จำไว้ (เข้าเกมใหม่เอง ไม่ต้องเปิดหน้าใหญ่บัง)
do
	local bar = box(gui, 0, 0, 268, 48, rgb(255, 255, 255), 0.05, 24, 5)
	bar.AnchorPoint, bar.Position, bar.Visible = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, -60), false
	fade(bar, 15, { { 0, rgb(66, 30, 112) }, { 1, rgb(24, 11, 50) } })
	line(bar, C.peach, 1.2, 0.4)
	local dots = {}
	for i = 1, 3 do dots[i] = box(bar, 18 + (i - 1) * 12, 20, 8, 8, C.gold, 0, 4, 6) end
	local t = label(bar, "", 60, 0, 196, 48, 13, C.ink, 6, { TextTruncate = Enum.TextTruncate.AtEnd })
	function ui.bar(text)
		if not text then
			if bar.Visible then
				tween(bar, 0.35, { Position = UDim2.new(0.5, 0, 0, -60) })
				task.delay(0.4, function() bar.Visible = false end)
			end
			return
		end
		t.Text = text
		if bar.Visible then return end
		bar.Visible = true
		tween(bar, 0.5, { Position = UDim2.new(0.5, 0, 0, 16) }, Enum.EasingStyle.Back)
		for i, d in ipairs(dots) do
			task.delay(i * 0.15, function() if d.Parent then tween(d, 0.45, { Position = UDim2.fromOffset(18 + (i - 1) * 12, 14) }, SINE, INOUT, -1, true) end end)
		end
	end
end

local function build() -- สร้างหน้าใหญ่เฉพาะตอนต้องใช้จริง
	if ui.win then return end
	local s = screen(gui)
	local tall = s.Y > s.X -- จอตั้ง: ฉากอยู่บน ฟอร์มอยู่ล่าง
	local W, H = tall and 330 or 620, tall and 520 or 330
	local SEA = tall and 176 or 236 -- เส้นขอบน้ำ
	local shade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(8, 3, 20), BackgroundTransparency = 1, BorderSizePixel = 0, Active = true }, gui)
	local win = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(W, H), BackgroundTransparency = 1, ZIndex = 2 }, gui)
	local zoom = new("UIScale", { Scale = 1 }, win)
	local function fit() local v = screen(gui) return math.min(v.X * 0.94 / W, v.Y * 0.92 / H, MOB and 1.25 or 1.4) end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() if win.Parent and not ui.closing then zoom.Scale = fit() end end)
	for i = 3, 1, -1 do box(win, -i * 5, -i * 5 + 6, W + i * 10, H + i * 10, rgb(0, 0, 0), 1 - 0.13 / i, 24 + i * 5, 1) end -- เงา

	-- ฉาก: ท่าเรือกลางคืน
	local art = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(255, 255, 255), BorderSizePixel = 0, ClipsDescendants = true, ZIndex = 2 }, win)
	new("UICorner", { CornerRadius = UDim.new(0, 22) }, art)
	local k = SEA / H
	fade(art, 90, { { 0, rgb(18, 9, 44) }, { k * 0.45, rgb(52, 24, 98) }, { k * 0.78, rgb(142, 58, 122) }, { k, rgb(246, 156, 112) }, { 1, rgb(36, 18, 74) } })
	local wide = tall and W or 318 -- ส่วนที่เห็นฉาก
	math.randomseed(os.time())
	for i = 1, 26 do
		local r = i % 5 == 0 and 3 or 2
		local star = box(art, 24 + math.random(W - 48), 14 + math.random(math.floor(SEA * 0.55)), r, r, rgb(255, 255, 255), 0.25, 2, 3)
		if i <= 12 then task.delay(math.random() * 2, function() if star.Parent then tween(star, 0.9 + math.random() * 1.3, { BackgroundTransparency = 0.9 }, SINE, INOUT, -1, true) end end) end
	end
	local mx, my = tall and W - 78 or 236, tall and 62 or 92
	glow(art, mx, my, 30, rgb(255, 214, 170), 3, 0.24, 9)
	local moon = box(art, mx - 29, my - 29, 58, 58, rgb(255, 255, 255), 0, 29, 4)
	fade(moon, 60, { { 0, rgb(255, 250, 228) }, { 1, rgb(255, 205, 150) } })
	for _, c in ipairs({ { 12, 16, 11 }, { 32, 11, 7 }, { 30, 32, 13 }, { 14, 38, 7 } }) do box(moon, c[1], c[2], c[3], c[3], rgb(232, 172, 128), 0.55, 8, 5) end
	for _, h in ipairs({ { -60, 46, 220, rgb(96, 42, 108) }, { 110, 58, 260, rgb(82, 36, 102) }, { 330, 50, 240, rgb(96, 42, 108) }, { -30, 28, 170, rgb(58, 26, 86) }, { 190, 32, 210, rgb(52, 23, 80) }, { 400, 34, 260, rgb(58, 26, 86) } }) do
		if h[1] < W - 30 then box(art, h[1], SEA - h[2], math.min(h[3], W + 40 - h[1]), h[2] * 2, h[4], 0, h[2], 4) end
	end
	for i = 0, 8 do -- ไฟริมฝั่ง + เงาในน้ำ
		local x = 20 + i * (W - 40) / 8 + (i * 37 % 19)
		if x < W - 14 then
			box(art, x, SEA - 6 - i * 13 % 7, 3, 3, C.gold, 0.05, 2, 5)
			local dip = box(art, x, SEA + 5, 3, 14 + i * 11 % 12, C.gold, 0.6, 2, 7)
			tween(dip, 1 + i % 4 * 0.3, { BackgroundTransparency = 0.88 }, SINE, INOUT, -1, true)
		end
	end
	local sea = rgb(38, 19, 78)
	box(art, 0, SEA, W, 34, sea, 0, nil, 6)
	box(art, 0, SEA + 2, W, H - SEA - 2, sea, 0, 22, 6)
	box(art, 0, SEA, W, 2, rgb(255, 196, 150), 0.35, nil, 7)
	for i = 0, 6 do -- เงาพระจันทร์ในน้ำ
		local w = 52 - i * 5 + i * 7 % 9
		local r = box(art, mx - w / 2, SEA + 8 + i * 9, w, 2, rgb(255, 214, 170), 0.35 + i * 0.06, 1, 7)
		tween(r, 1.1 + i * 0.17, { Size = UDim2.fromOffset(w * 0.55, 2), Position = UDim2.fromOffset(mx - w * 0.275, SEA + 8 + i * 9) }, SINE, INOUT, -1, true)
	end
	-- เรือตกปลา
	local bx, by = tall and 22 or 38, SEA - 44
	local boat = new("Frame", { Position = UDim2.fromOffset(bx, by), Size = UDim2.fromOffset(120, 66), BackgroundTransparency = 1, ZIndex = 9 }, art)
	local hull, wood = rgb(24, 9, 44), rgb(122, 54, 82)
	box(boat, 6, 44, 104, 20, hull, 0, 10, 2) -- ท้องเรือ
	box(boat, 0, 42, 116, 8, wood, 0, 4, 3)
	box(boat, 6, 43, 104, 2, C.coral, 0.2, 1, 4)
	box(boat, 21, 2, 3, 42, hull, 0, 1, 2) -- เสาโคม
	box(boat, 21, 2, 17, 3, hull, 0, 1, 2)
	glow(boat, 36, 14, 12, C.gold, 1, 0.24)
	local lamp = box(boat, 30, 6, 12, 16, rgb(255, 255, 255), 0, 5, 3)
	fade(lamp, 90, { { 0, C.coral }, { 0.6, C.gold }, { 1, rgb(255, 240, 181) } })
	box(boat, 62, 25, 16, 20, rgb(232, 104, 120), 0, 6, 2) -- คนตกปลา
	box(boat, 65, 14, 11, 12, rgb(255, 214, 176), 0, 6, 3)
	box(boat, 59, 12, 23, 4, C.gold, 0, 2, 4)
	box(boat, 65, 7, 11, 7, C.gold, 0, 4, 4)
	box(boat, 74, 29, 12, 4, rgb(255, 214, 176), 0, 2, 4).Rotation = -14
	local rod = box(boat, 80, 13, 56, 2, rgb(255, 226, 190), 0, 1, 4)
	rod.Rotation = -32
	box(boat, 131, -1, 1, 62, C.ink, 0.45, nil, 3) -- สายเบ็ด
	tween(boat, 2.2, { Position = UDim2.fromOffset(bx, by + 4), Rotation = 1.6 }, SINE, INOUT, -1, true)
	local fx, fy = bx + 131, by + 62
	local float = box(art, fx - 4, fy - 3, 8, 8, rgb(255, 92, 100), 0, 4, 10)
	tween(float, 1.1, { Position = UDim2.fromOffset(fx - 4, fy) }, SINE, INOUT, -1, true)
	task.spawn(function() -- วงน้ำรอบทุ่น
		while art.Parent do
			local ring = box(art, fx - 3, fy + 2, 6, 3, rgb(255, 255, 255), 1, 8, 8)
			local edge = line(ring, rgb(255, 226, 200), 1.2, 0.3)
			tween(ring, 1.8, { Size = UDim2.fromOffset(56, 16), Position = UDim2.fromOffset(fx - 28, fy - 5) })
			tween(edge, 1.8, { Transparency = 1 })
			task.wait(2)
			ring:Destroy()
		end
	end)
	for i = 1, 6 do -- โคมลอย
		task.spawn(function()
			local size = 9 + i * 5 % 9
			local g = new("Frame", { Size = UDim2.fromOffset(size, size * 1.25), BackgroundTransparency = 1, ZIndex = 5 }, art)
			local far = new("UIScale", { Scale = 1 }, g)
			glow(g, size / 2, size * 0.7, size * 0.7, C.gold, 1, 0.2)
			local body = box(g, 0, 0, size, size * 1.25, rgb(255, 255, 255), 0, math.floor(size * 0.38), 2)
			fade(body, 90, { { 0, C.coral }, { 0.6, C.gold }, { 1, rgb(255, 240, 181) } })
			local first = i / 7
			while art.Parent do
				local x = 16 + (i * 53 + math.random(24)) % (wide - 40)
				local sec = 11 + i % 3 * 2.5
				local low = SEA - 14
				local high = x < 240 and 92 or 24 -- ฝั่งซ้ายหยุดใต้ชื่อ ไม่ลอยทับตัวหนังสือ
				g.Position, far.Scale = UDim2.fromOffset(x, low - (low - high) * first), 1.15 - first * 0.6
				local go = sec * (1 - first)
				tween(g, go, { Position = UDim2.fromOffset(x + 14 - i * 5 % 28, high) }, Enum.EasingStyle.Linear)
				tween(far, go, { Scale = 0.5 }, Enum.EasingStyle.Linear) -- ยิ่งสูงยิ่งไกล ยิ่งเล็ก
				task.wait(go)
				tween(far, 0.8, { Scale = 0 }, SINE, INOUT)
				task.wait(0.9)
				first = 0
			end
		end)
	end
	-- ชื่อ
	local name = label(art, "JUST HUB", 26, 22, 220, 34, 31, rgb(255, 255, 255), 11, { Font = Enum.Font.GothamBlack })
	fade(name, 0, { { 0, rgb(255, 238, 205) }, { 0.55, C.peach }, { 1, C.pink } })
	label(art, "Saimai Town", 27, 56, 160, 18, 14, C.ink, 11)

	-- ฟอร์ม
	local PW, PH = 290, 298
	local px, py = tall and 20 or W - PW - 16, tall and H - PH - 16 or 16
	local panel = box(win, px, py, PW, PH, rgb(255, 255, 255), 0.07, 18, 20)
	fade(panel, 70, { { 0, rgb(50, 24, 92) }, { 1, rgb(20, 9, 44) } })
	local edge = line(panel, C.peach, 1.2, 0.55)
	label(panel, "ใส่คีย์เพื่อเริ่ม", 20, 16, 240, 24, 19, C.ink, 2, { Font = Enum.Font.GothamBlack })
	label(panel, "ใส่ครั้งเดียว รอบหน้าเข้าให้เอง", 20, 41, 240, 16, 12, C.dim, 2)
	local field = box(panel, 20, 68, PW - 40, 46, rgb(9, 3, 24), 0.3, 13, 2)
	local ring = line(field, C.faint, 1.3, 0.4)
	local input = new("TextBox", { Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(PW - 40 - 14 - 66, 46), BackgroundTransparency = 1, Text = "", PlaceholderText = "วางคีย์ตรงนี้",
		PlaceholderColor3 = C.faint, TextColor3 = C.ink, Font = Enum.Font.GothamBold, TextSize = 14, ClearTextOnFocus = false, ClipsDescendants = true, TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 3 }, field)
	local note = label(panel, "", 20, 118, PW - 40, 34, 12, C.dim, 2, { TextWrapped = true })

	local function button(t, x, y, w, h, colors, ink, fn, parent)
		local b = new("TextButton", { Position = UDim2.fromOffset(x + w / 2, y + h / 2), AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(w, h), BackgroundColor3 = rgb(255, 255, 255),
			BorderSizePixel = 0, AutoButtonColor = false, Text = "", ClipsDescendants = true, ZIndex = 3 }, parent or panel)
		new("UICorner", { CornerRadius = UDim.new(0, h > 40 and 14 or 11) }, b)
		local paint = fade(b, 0, colors)
		local l = label(b, t, 0, 0, w, h, h > 44 and 16 or 13, ink, 5, { TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.GothamBlack })
		local z = new("UIScale", { Scale = 1 }, b)
		b.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then tween(z, 0.1, { Scale = 0.94 }) end
		end)
		b.InputEnded:Connect(function() tween(z, 0.45, { Scale = 1 }, Enum.EasingStyle.Back) end)
		b.Activated:Connect(function() sound("7058512845", 0.35) fn() end)
		return b, l, paint
	end
	local quiet = { { 0, rgb(92, 58, 140) }, { 1, rgb(74, 44, 120) } }
	local function send() -- เอาคีย์ที่ก็อปไว้มาใส่แล้วเข้าให้เลย กดครั้งเดียวจบ
		if ui.locked() then return end
		local ok, clip = pcall(function() return getclipboard() end)
		if not ok or type(clip) ~= "string" then
			ui.say("ตัวรันนี้อ่านที่ก็อปไว้ไม่ได้ แตะช่องค้างแล้ววางเอง", C.gold)
			pcall(function() input:CaptureFocus() end)
			return
		end
		clip = clip:gsub("%s", "")
		if clip == "" then return ui.fail("ยังไม่ได้ก็อปคีย์ ก็อปแล้วกดอีกครั้ง") end
		if clip:lower():find("http", 1, true) or #clip > 120 then return ui.fail("ที่ก็อปไว้ไม่ใช่คีย์ ก็อปคีย์แล้วกดอีกครั้ง") end -- เช่นลิงก์รับคีย์ที่เพิ่งคัดลอก
		input.Text = clip
		ui.press(clip)
	end
	button("วาง", PW - 40 - 62, 6, 56, 34, quiet, C.ink, send, field)
	local function idle() return input.Text:gsub("%s", "") == "" and "วางคีย์แล้วเข้าเลย" or "เข้าใช้งาน" end
	local go, goText, goPaint = button(idle(), 20, 156, PW - 40, 50, { { 0, C.peach }, { 1, C.pink } }, C.dark, function()
		if input.Text:gsub("%s", "") == "" then send() else ui.press(input.Text) end
	end)
	input:GetPropertyChangedSignal("Text"):Connect(function() if not ui.locked() then goText.Text = idle() end end)
	local shine = new("UIGradient", { Rotation = 20, Offset = Vector2.new(-1, 0), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 1),
		NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(0.6, 1), NumberSequenceKeypoint.new(1, 1) }) }, box(go, 0, 0, PW - 40, 50, rgb(255, 255, 255), 0, 14, 4))
	local fill = box(go, 0, 45, 0, 5, C.dark, 0.25, nil, 4) -- ความคืบหน้า
	task.spawn(function()
		while go.Parent do
			shine.Offset = Vector2.new(-1, 0)
			tween(shine, 0.9, { Offset = Vector2.new(1, 0) }, SINE, INOUT)
			task.wait(ui.busy and 1 or 3.2)
		end
	end)
	local function copy(url, done)
		local put = setclipboard or toclipboard
		if put and pcall(put, url) then ui.say(done, C.good) else ui.say(url, C.gold) end
	end
	button("รับคีย์", 20, 216, 120, 40, quiet, C.ink, function() copy(BUY_URL, "คัดลอกลิงก์รับคีย์แล้ว เปิดในเบราว์เซอร์") end)
	button("Discord", 150, 216, 120, 40, quiet, C.ink, function() copy(DISCORD_URL, "คัดลอกลิงก์ Discord แล้ว") end)
	local lampOk = box(panel, 20, 273, 8, 8, C.gold, 0, 4, 2)
	local ready = label(panel, "กำลังต่อระบบคีย์", 34, 268, 170, 18, 11, C.dim, 2)
	label(panel, "v19.1", PW - 60, 268, 40, 18, 11, C.faint, 2, { TextXAlignment = Enum.TextXAlignment.Right })
	task.spawn(function()
		local ok = loadPanda()
		if not ready.Parent then return end
		lampOk.BackgroundColor3, ready.Text = ok and C.good or C.bad, ok and "ระบบคีย์พร้อม" or "ต่อระบบคีย์ไม่ได้ กดเข้าใช้งานเพื่อลองใหม่"
		ready.Size = UDim2.fromOffset(ok and 170 or 230, 18)
		if ok then tween(lampOk, 0.9, { BackgroundTransparency = 0.6 }, SINE, INOUT, -1, true) end
	end)

	input.Focused:Connect(function() tween(ring, 0.2, { Color = C.peach, Transparency = 0, Thickness = 2 }) end)
	input.FocusLost:Connect(function(enter)
		tween(ring, 0.2, { Color = C.faint, Transparency = 0.4, Thickness = 1.3 })
		if enter and input.Text ~= "" then ui.press(input.Text) end
	end)
	function ui.say(t, color)
		note.Text, note.TextColor3, note.TextTransparency = t, color or C.dim, 0.7
		tween(note, 0.25, { TextTransparency = 0 })
	end
	function ui.step(n, t) -- 0 = ว่าง, 1 เช็กคีย์, 2 โหลดสคิป, 3 เสร็จ
		ui.busy = n > 0 and n < 3
		goText.Text = t or idle()
		tween(fill, n == 0 and 0.2 or 0.7, { Size = UDim2.fromOffset((PW - 40) * ({ [0] = 0, 0.4, 0.8, 1 })[n], 5) })
		if n == 3 then goPaint.Color = ColorSequence.new(rgb(140, 240, 190), rgb(72, 205, 165)) end
	end
	function ui.fail(t)
		ui.step(0)
		ui.say(t, C.bad)
		sound("3744371091", 0.4)
		edge.Color, edge.Transparency = C.bad, 0
		tween(edge, 1.4, { Color = C.peach, Transparency = 0.55 })
		task.spawn(function() -- สั่นเตือน
			for i = 1, 6 do
				panel.Position = UDim2.fromOffset(px + (i % 2 == 0 and -1 or 1) * (7 - i), py)
				task.wait(0.04)
			end
			panel.Position = UDim2.fromOffset(px, py)
		end)
	end
	function ui.fill(key) input.Text = key end
	function ui.close() -- พลุแล้วย่อหาย
		ui.closing = true
		for i = 1, 22 do
			local a, far = i / 22 * math.pi * 2, 90 + i * 47 % 110
			local p = box(gui, 0, 0, 6, 6, ({ C.gold, C.pink, C.peach, C.good })[i % 4 + 1], 0, 3, 30)
			p.AnchorPoint, p.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
			tween(p, 0.9, { Position = UDim2.new(0.5, math.cos(a) * far * 1.6, 0.5, math.sin(a) * far), Size = UDim2.fromOffset(2, 2), BackgroundTransparency = 1 })
		end
		tween(shade, 0.6, { BackgroundTransparency = 1 })
		tween(zoom, 0.45, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	end
	ui.win = win
	-- เปิดตัว: หน้าต่างเด้งขึ้น ฟอร์มเลื่อนเข้า
	zoom.Scale = fit() * 0.6
	tween(zoom, 0.65, { Scale = fit() }, Enum.EasingStyle.Back)
	tween(shade, 0.5, { BackgroundTransparency = 0.4 })
	panel.Position = UDim2.fromOffset(tall and px or px + 60, tall and py + 60 or py)
	tween(panel, 0.8, { Position = UDim2.fromOffset(px, py) })
	sound("4612375230", 0.3)
end

-- ===== เข้าใช้งาน =====
local touched = false -- ผู้ใช้กดเองแล้ว ระบบลองเองต้องหยุด
local working = false
local function enter(key, quiet) -- คืน: สำเร็จไหม, ข้อความ, ลองใหม่เองได้ไหม
	local ok, info, net = validate(key)
	if not ok then return false, info, net end
	_G.JustHubExpiry = info.expiry
	SaveKey(key, info.premium, info.expiry)
	if ui.win and not quiet then ui.step(2, "กำลังโหลดสคิป") end
	local loaded, why = LoadGame(key)
	if not loaded then return false, WHY[why] or ("เปิดสคิปไม่ได้: " .. tostring(why)), AGAIN[why] == true end
	return true, info
end
local function finish()
	showClock()
	ui.bar(nil)
	if ui.win then
		local exp = tonumber(_G.JustHubExpiry) or 0
		ui.step(3, "เข้าเรียบร้อย")
		ui.say(exp > 0 and "คีย์เหลืออีก " .. left(exp - os.time()) or "คีย์นี้ไม่มีวันหมดอายุ", C.good)
		sound("4612375230", 0.5)
		task.wait(0.9)
		ui.close()
	end
	task.wait(1.1)
	gui:Destroy()
end
function ui.locked() return working end
function ui.press(raw)
	touched = true
	if working then return end
	local key = tostring(raw or ""):gsub("%s", "")
	if key == "" then return ui.fail("ยังไม่ได้ใส่คีย์ กดรับคีย์ถ้ายังไม่มี") end
	working = true
	ui.step(1, "กำลังเช็กคีย์")
	ui.say("รอสักครู่")
	task.spawn(function()
		local safe, ok, why = pcall(enter, key)
		if safe and ok then return finish() end
		working = false
		if gui.Parent then ui.fail(safe and why or "เกิดข้อผิดพลาด ลองใหม่อีกครั้ง") end
	end)
end

task.spawn(function()
	local saved = LoadKey()
	local key = type(saved) == "table" and type(saved.key) == "string" and saved.key:gsub("%s", "") or ""
	if key == "" then return build() end
	-- มีคีย์ที่จำไว้: เข้าให้เอง เน็ตสะดุดก็ลองต่อ จะได้ไม่ค้างหน้านี้ตอนไม่มีคนอยู่
	local n = 0
	while gui.Parent do
		n = n + 1
		if not touched and not working then
			working = true
			if not ui.win then ui.bar(n == 1 and "กำลังเช็กคีย์ที่จำไว้" or "ลองใหม่ครั้งที่ " .. n) end
			local safe, ok, why, again = pcall(enter, key, true)
			if safe and ok then return finish() end
			working = false
			if not safe then why, again = "เกิดข้อผิดพลาด ลองใหม่อีกครั้ง", true end
			if not gui.Parent or touched then return end
			if not again or n == 3 then
				ui.bar(nil)
				build()
				ui.fill(key)
				ui.fail(why)
			end
			if not again then return end
			if ui.win then ui.say(tostring(why) .. "\nจะลองให้เองทุก 20 วิ", C.gold) end
		end
		if touched then return end
		task.wait(n < 3 and 3 or 20)
	end
end)
