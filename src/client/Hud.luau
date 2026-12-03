--!strict
-- M1 HUD: HP, O2, credits, bag, zone, detector signal bar (label + bar + tone text: not color-only),
-- dig progress, toasts, pending pickup button, inventory panel (B), Finn sell panel,
-- and touch buttons (Action, Up, Down, Bag). Placeholder styling, large readable text.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Hud = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local refs: { [string]: any } = {}
local pub: any = nil

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local inst = Instance.new(className)
	for k, v in props do
		(inst :: any)[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2): TextLabel
	return make("TextLabel", {
		Text = text,
		Position = pos,
		Size = size,
		BackgroundColor3 = Color3.fromRGB(10, 25, 40),
		BackgroundTransparency = 0.35,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = Enum.Font.GothamBold,
	}, parent)
end

local function bar(parent: Instance, name: string, pos: UDim2, color: Color3)
	local frame = make("Frame", { Name = name, Position = pos, Size = UDim2.new(0, 260, 0, 26), BackgroundColor3 = Color3.fromRGB(20, 20, 30), BackgroundTransparency = 0.2 }, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, frame)
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = color }, frame)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, fill)
	local text = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextColor3 = Color3.new(1, 1, 1), TextScaled = true, Font = Enum.Font.GothamBold, Text = name, ZIndex = 2 }, frame)
	make("UIStroke", { Thickness = 1.5, Color = Color3.new(0, 0, 0) }, text)
	return { frame = frame, fill = fill, text = text }
end

local function button(parent: Instance, text: string, pos: UDim2, size: UDim2, color: Color3): TextButton
	local b = make("TextButton", {
		Text = text,
		Position = pos,
		Size = size,
		BackgroundColor3 = color,
		TextColor3 = Color3.new(1, 1, 1),
		TextScaled = true,
		Font = Enum.Font.GothamBold,
		AutoButtonColor = true,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, b)
	return b
end

function Hud.itemName(itemId: string): string
	local item = pub and pub.items[itemId]
	return if item then item.displayName else itemId
end

function Hud.init(publicConfig: any)
	pub = publicConfig
	gui = make("ScreenGui", { Name = "SalvageHud", ResetOnSpawn = false, IgnoreGuiInset = false }, player:WaitForChild("PlayerGui"))

	refs.hp = bar(gui, "HP", UDim2.new(0, 16, 0, 16), Color3.fromRGB(200, 60, 60))
	refs.o2 = bar(gui, "O2", UDim2.new(0, 16, 0, 48), Color3.fromRGB(60, 160, 230))
	refs.credits = label(gui, "0 CR", UDim2.new(0, 16, 0, 80), UDim2.new(0, 160, 0, 26))
	refs.bag = label(gui, "Bag 0/20", UDim2.new(0, 180, 0, 80), UDim2.new(0, 96, 0, 26))
	refs.zone = label(gui, "Station (safe)", UDim2.new(0, 16, 0, 112), UDim2.new(0, 260, 0, 24))

	refs.signal = bar(gui, "Signal", UDim2.new(0.5, -130, 1, -150), Color3.fromRGB(80, 220, 120))
	refs.signal.frame.Visible = false
	refs.dig = bar(gui, "Dig", UDim2.new(0.5, -130, 1, -186), Color3.fromRGB(230, 190, 70))
	refs.dig.frame.Visible = false

	refs.toast = label(gui, "", UDim2.new(0.5, -230, 0, 16), UDim2.new(0, 460, 0, 34))
	refs.toast.Visible = false

	refs.pending = button(gui, "Collect pending salvage", UDim2.new(0, 16, 0, 144), UDim2.new(0, 260, 0, 34), Color3.fromRGB(170, 100, 30))
	refs.pending.Visible = false

	-- Inventory panel (B)
	refs.inv = make("Frame", { Name = "Inventory", Position = UDim2.new(1, -300, 0, 16), Size = UDim2.new(0, 284, 0, 360), BackgroundColor3 = Color3.fromRGB(10, 25, 40), BackgroundTransparency = 0.15, Visible = false }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 10) }, refs.inv)
	label(refs.inv, "Bag (B)", UDim2.new(0, 8, 0, 8), UDim2.new(1, -16, 0, 28))
	refs.invList = make("ScrollingFrame", { Position = UDim2.new(0, 8, 0, 42), Size = UDim2.new(1, -16, 1, -50), BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8 }, refs.inv)
	make("UIListLayout", { Padding = UDim.new(0, 4) }, refs.invList)

	-- Merchant panel
	refs.shop = make("Frame", { Name = "Finn", Position = UDim2.new(0.5, -200, 0.5, -190), Size = UDim2.new(0, 400, 0, 380), BackgroundColor3 = Color3.fromRGB(40, 30, 15), BackgroundTransparency = 0.1, Visible = false }, gui)
	make("UICorner", { CornerRadius = UDim.new(0, 12) }, refs.shop)
	label(refs.shop, "Finn - Salvage Merchant", UDim2.new(0, 8, 0, 8), UDim2.new(1, -60, 0, 32))
	refs.shopClose = button(refs.shop, "X", UDim2.new(1, -46, 0, 8), UDim2.new(0, 38, 0, 32), Color3.fromRGB(150, 50, 50))
	refs.shopList = make("ScrollingFrame", { Position = UDim2.new(0, 8, 0, 48), Size = UDim2.new(1, -16, 1, -56), BackgroundTransparency = 1, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8 }, refs.shop)
	make("UIListLayout", { Padding = UDim.new(0, 6) }, refs.shopList)
	refs.shopClose.Activated:Connect(function()
		refs.shop.Visible = false
	end)

	-- Touch controls (shown on touch devices). Default jump button also swims up.
	refs.touch = make("Frame", { Name = "Touch", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = UserInputService.TouchEnabled }, gui)
	refs.actionBtn = button(refs.touch, "ACTION", UDim2.new(1, -230, 1, -250), UDim2.new(0, 96, 0, 96), Color3.fromRGB(40, 130, 90))
	refs.upBtn = button(refs.touch, "UP", UDim2.new(1, -120, 1, -330), UDim2.new(0, 72, 0, 60), Color3.fromRGB(40, 90, 150))
	refs.downBtn = button(refs.touch, "DOWN", UDim2.new(1, -120, 1, -262), UDim2.new(0, 72, 0, 60), Color3.fromRGB(40, 90, 150))
	refs.bagBtn = button(refs.touch, "BAG", UDim2.new(1, -330, 1, -120), UDim2.new(0, 72, 0, 50), Color3.fromRGB(90, 70, 40))
	refs.hint = label(gui, "1 Detector  2 Shovel  3 Knife  |  Hold LMB: use  |  Space up / Ctrl down  |  B bag  |  E talk", UDim2.new(0.5, -330, 1, -36), UDim2.new(0, 660, 0, 24))
	refs.hint.BackgroundTransparency = 0.6
	if UserInputService.TouchEnabled then
		refs.hint.Text = "Tap tool icons to equip | Hold ACTION to use | UP/DOWN to swim"
	end
	return refs
end

function Hud.refs()
	return refs
end

local toastToken = 0
function Hud.toast(text: string, seconds: number?)
	toastToken += 1
	local my = toastToken
	refs.toast.Text = text
	refs.toast.Visible = true
	task.delay(seconds or 2.5, function()
		if my == toastToken then
			refs.toast.Visible = false
		end
	end)
end

local function setBar(b: any, frac: number, text: string)
	b.fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
	b.text.Text = text
end

function Hud.setSignal(visible: boolean, intensity: number, steps: number, tone: string?, code: string?)
	refs.signal.frame.Visible = visible
	if not visible then
		return
	end
	local level = math.floor(intensity * steps + 0.5)
	local text
	if code == "MARKER" then
		text = "DIG HERE - switch to shovel (2)"
	elseif level == 0 then
		text = "Signal: none"
	else
		text = ("Signal %d/%d  tone: %s"):format(level, steps, tone or "?")
	end
	setBar(refs.signal, intensity, text)
end

function Hud.setDig(visible: boolean, progress: number, text: string?)
	refs.dig.frame.Visible = visible
	if visible then
		setBar(refs.dig, progress, text or ("Digging %d%%"):format(math.floor(progress * 100)))
	end
end

function Hud.setZone(text: string)
	refs.zone.Text = text
end

local function rowLabel(parent: Instance, text: string): TextLabel
	local l = make("TextLabel", { Size = UDim2.new(1, -10, 0, 30), BackgroundColor3 = Color3.fromRGB(20, 40, 60), BackgroundTransparency = 0.3, TextColor3 = Color3.new(1, 1, 1), TextScaled = true, Font = Enum.Font.Gotham, Text = text, TextXAlignment = Enum.TextXAlignment.Left }, parent)
	return l
end

local lastSnapshot: any = nil

function Hud.setSnapshot(s: any)
	lastSnapshot = s
	setBar(refs.hp, s.hp / s.maxHp, ("HP %d/%d"):format(math.ceil(s.hp), s.maxHp))
	setBar(refs.o2, s.o2 / s.maxO2, ("O2 %ds"):format(math.ceil(s.o2)))
	refs.credits.Text = ("%d CR"):format(s.credits)
	refs.bag.Text = ("Bag %d/%d"):format(s.bag.used, s.bag.slots)
	refs.pending.Visible = s.pending ~= nil
	if s.pending then
		local p = s.pending[1]
		refs.pending.Text = ("Collect pending: %s x%d"):format(Hud.itemName(p.itemId), p.qty)
	end
	for _, c in refs.invList:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	if #s.bag.stacks == 0 then
		rowLabel(refs.invList, "  (empty)")
	end
	for _, st in s.bag.stacks do
		local item = pub.items[st.itemId]
		rowLabel(refs.invList, ("  %s x%d  [%s]  %d CR ea"):format(Hud.itemName(st.itemId), st.qty, item and item.rarity or "?", item and item.sell or 0))
	end
end

function Hud.toggleInventory()
	refs.inv.Visible = not refs.inv.Visible
end

-- onSell(itemId, qty)
function Hud.showMerchant(onSell: (string, number) -> ())
	local s = lastSnapshot
	for _, c in refs.shopList:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	refs.shop.Visible = true
	if not s or #s.bag.stacks == 0 then
		rowLabel(refs.shopList, "  Nothing to sell. Go dig!")
		return
	end
	local totals: { [string]: number } = {}
	local order = {}
	for _, st in s.bag.stacks do
		if not totals[st.itemId] then
			table.insert(order, st.itemId)
		end
		totals[st.itemId] = (totals[st.itemId] or 0) + st.qty
	end
	for _, itemId in order do
		local qty = totals[itemId]
		local item = pub.items[itemId]
		local row = make("Frame", { Size = UDim2.new(1, -10, 0, 40), BackgroundTransparency = 1 }, refs.shopList)
		local l = rowLabel(row, ("  %s x%d (%d CR ea)"):format(Hud.itemName(itemId), qty, item.sell))
		l.Size = UDim2.new(0.58, 0, 1, 0)
		local one = button(row, "Sell 1", UDim2.new(0.6, 0, 0, 0), UDim2.new(0.18, 0, 1, 0), Color3.fromRGB(60, 120, 60))
		local all = button(row, "Sell all", UDim2.new(0.8, 0, 0, 0), UDim2.new(0.2, 0, 1, 0), Color3.fromRGB(60, 140, 60))
		one.Activated:Connect(function()
			onSell(itemId, 1)
		end)
		all.Activated:Connect(function()
			onSell(itemId, qty)
		end)
	end
end

function Hud.merchantVisible(): boolean
	return refs.shop.Visible
end

return Hud
