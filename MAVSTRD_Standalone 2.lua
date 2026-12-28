-- MAVERICK STANDALONE CLIENT VERSION
-- Intended for use in your own Roblox experience. Client-only effects do not grant server permissions or replicate authoritative changes.
-- One standalone client-side file. Server-only voting/admin permissions are intentionally excluded.
if game:GetService("RunService"):IsClient() then
	local Players = game:GetService("Players")
	local TweenService = game:GetService("TweenService")
	local AvatarEditorService = game:GetService("AvatarEditorService")
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local PINK, LILAC = Color3.fromRGB(255, 143, 186), Color3.fromRGB(184, 160, 255)
	local CREAM, CARD = Color3.fromRGB(255, 247, 251), Color3.fromRGB(255, 232, 243)
	local INK, WHITE = Color3.fromRGB(92, 62, 100), Color3.new(1, 1, 1)
	local CATEGORIES = { -- label, catalog type, accessory type
		{"Hats", "Hat", "Hat"}, {"Hair", "HairAccessory", "Hair"},
		{"Face", "FaceAccessory", "Face"}, {"Neck", "NeckAccessory", "Neck"},
		{"Shoulder", "ShoulderAccessory", "Shoulder"}, {"Front", "FrontAccessory", "Front"},
		{"Back", "BackAccessory", "Back"}, {"Waist", "WaistAccessory", "Waist"},
		{"Shirts", "Shirt"}, {"Pants", "Pants"},
	}
	local SKIN_PROPS = {"HeadColor", "TorsoColor", "LeftArmColor", "RightArmColor", "LeftLegColor", "RightLegColor"}
	local SKINS = {
		"FFE0C4", "F5C9A3", "EAB38A", "D99A6C", "C68642", "A86B3C",
		"8D5524", "6B3F22", "4A2C17", "FFC8DD", "CDB4DB", "BDE0FE",
	}

	---------------- appearance (local only)
	local original -- {desc, items, colors} for the current character
	local look -- customised HumanoidDescription, nil = original
	local busy = false
	local searchCache = {}

	local function humanoidOf()
		local character = player.Character
		return character and character:FindFirstChildOfClass("Humanoid"), character
	end

	local function isClothing(object)
		return object:IsA("Accessory") or object:IsA("Shirt") or object:IsA("Pants")
	end

	local function capture()
		local humanoid, character = humanoidOf()
		if not humanoid then return false end
		if original and original.character == character then return true end
		local ok, desc = pcall(function()
			local applied = humanoid:FindFirstChildOfClass("HumanoidDescription")
			return applied and applied:Clone() or Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1))
		end)
		if not ok then warn(desc) return false end
		original = {character = character, desc = desc, items = {}, colors = {}}
		for _, child in character:GetChildren() do
			if isClothing(child) then table.insert(original.items, child) end
			if child:IsA("BasePart") then original.colors[child] = child.Color end
		end
		return true
	end

	-- client-side AddAccessory does not weld, so weld by matching attachments
	local function weld(accessory, character)
		local handle = accessory:FindFirstChild("Handle")
		if not handle then return end
		for _, child in handle:GetChildren() do
			if child:IsA("Weld") then child:Destroy() end
		end
		local mine = handle:FindFirstChildOfClass("Attachment")
		local target, part = nil, character:FindFirstChild("Head")
		for _, found in character:GetDescendants() do
			if mine and found:IsA("Attachment") and found.Name == mine.Name and found.Parent.Parent == character then
				target, part = found, found.Parent
				break
			end
		end
		if not part then return end
		handle.Anchored, handle.CanCollide, handle.Massless = false, false, true
		local joint = Instance.new("Weld")
		joint.Name = "AccessoryWeld"
		joint.Part0, joint.Part1 = part, handle
		joint.C0 = target and target.CFrame or CFrame.new(0, part.Size.Y / 2, 0)
		joint.C1 = mine and mine.CFrame or CFrame.identity
		handle.CFrame = part.CFrame * joint.C0 * joint.C1:Inverse()
		joint.Parent = handle
	end

	local function clearClothing(character)
		for _, child in character:GetChildren() do
			if isClothing(child) then
				if table.find(original.items, child) then child.Parent = nil else child:Destroy() end
			end
		end
	end

	local function buildModel(desc)
		local humanoid = humanoidOf()
		return Players:CreateHumanoidModelFromDescription(desc, humanoid.RigType)
	end

	local function apply(desc)
		if busy or not capture() then return false end
		busy = true
		local ok, err = pcall(function()
			local model = buildModel(desc)
			local humanoid, character = humanoidOf()
			if character ~= original.character then
				model:Destroy()
				error("character changed")
			end
			clearClothing(character)
			for _, child in model:GetChildren() do
				if isClothing(child) then
					child.Parent = character
					if child:IsA("Accessory") then weld(child, character) end
				end
			end
			local colors = character:FindFirstChildOfClass("BodyColors")
			local source = model:FindFirstChildOfClass("BodyColors")
			for _, child in character:GetChildren() do
				local match = model:FindFirstChild(child.Name)
				if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and match then
					child.Color = match.Color
				end
			end
			if colors and source then
				for _, prop in SKIN_PROPS do colors[prop .. "3"] = source[prop .. "3"] end
			end
			model:Destroy()
		end)
		busy = false
		if ok then look = desc:Clone() else warn("Avatar change failed: " .. tostring(err)) end
		return ok
	end

	local function restoreAll()
		if busy or not capture() then return false end
		local character = original.character
		clearClothing(character)
		for _, item in original.items do
			item.Parent = character
			if item:IsA("Accessory") then weld(item, character) end
		end
		for part, color in original.colors do part.Color = color end
		local colors = character:FindFirstChildOfClass("BodyColors")
		if colors then
			for _, prop in SKIN_PROPS do colors[prop .. "3"] = original.desc[prop] end
		end
		look = nil
		return true
	end

	local function current()
		if not capture() then return nil end
		return (look or original.desc):Clone()
	end

	---------------- interface
	local function tween(object, props, seconds, style)
		TweenService:Create(object, TweenInfo.new(seconds or 0.2, style or Enum.EasingStyle.Quint), props):Play()
	end
	local function make(class, props, parent)
		local object = Instance.new(class)
		for key, value in props do object[key] = value end
		object.Parent = parent
		return object
	end
	local function round(object, radius)
		make("UICorner", {CornerRadius = UDim.new(0, radius or 12)}, object)
	end
	local function text(parent, value, props)
		local label = make("TextLabel", {BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = INK, TextSize = 14, TextWrapped = true, Text = value}, parent)
		for key, v in props or {} do label[key] = v end
		return label
	end
	local function button(parent, value, onClick, props)
		local b = make("TextButton", {BackgroundColor3 = CARD, TextColor3 = INK, Font = Enum.Font.FredokaOne, TextSize = 14, Text = value, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38)}, parent)
		for key, v in props or {} do b[key] = v end
		round(b)
		local scale = make("UIScale", {}, b)
		b.MouseEnter:Connect(function() tween(scale, {Scale = 1.04}, 0.12) end)
		b.MouseLeave:Connect(function() tween(scale, {Scale = 1}, 0.12) end)
		b.Activated:Connect(function()
			scale.Scale = 0.94
			tween(scale, {Scale = 1}, 0.25, Enum.EasingStyle.Back)
			onClick(b)
		end)
		return b
	end
	local function scroller(parent, props)
		local frame = make("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = PINK, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, parent)
		for key, v in props do frame[key] = v end
		return frame
	end

	-- Build a self-contained client GUI; no server-created AdminUI is required.
	local gui = make("ScreenGui", {Name = "MaverickStandalone", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, playerGui)
	local window = make("Frame", {Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.704, 0, 0.576, 0), BackgroundColor3 = CREAM, BorderSizePixel = 0}, gui)
	make("UISizeConstraint", {MinSize = Vector2.new(290, 230), MaxSize = Vector2.new(416, 304)}, window)
	window.ClipsDescendants = true
	round(window, 16)
	local heading = text(window, "MAVERICK", {Position = UDim2.fromOffset(12, 3), Size = UDim2.new(1, -58, 0, 30), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left})
	local minimizeButton = make("TextButton", {Name = "MinimizeButton", Position = UDim2.new(1, -38, 0, 4), Size = UDim2.fromOffset(30, 26), BackgroundColor3 = CARD, TextColor3 = INK, Text = "−", Font = Enum.Font.FredokaOne, TextSize = 20, BorderSizePixel = 0, AutoButtonColor = true}, window)
	round(minimizeButton, 8)
	local tabBar = make("Frame", {Name = "TabBar", Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 0, 36), BackgroundTransparency = 1}, window)
	local holder = make("Frame", {Name = "Holder", Position = UDim2.fromOffset(8, 78), Size = UDim2.new(1, -16, 1, -86), BackgroundColor3 = CREAM, BorderSizePixel = 0}, window)
	round(holder, 12)
	local movePage = make("Frame", {Name = "MovePage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = CREAM, BorderSizePixel = 0, Visible = true, ZIndex = 4}, window)
	local toolsPage = make("Frame", {Name = "ToolsPage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = CREAM, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
	round(movePage, 12)
	round(toolsPage, 12)
	local moveList = scroller(movePage, {Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20)})
	local toolsList = scroller(toolsPage, {Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20)})
	make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, moveList)
	make("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, moveList)
	make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, toolsList)
	make("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6)}, toolsList)
	local page = make("TextButton", {Name = "AvatarPage", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = CREAM, Position = holder.Position, Size = holder.Size, Visible = false, ZIndex = 5}, window)
	round(page, 12)
	-- Dragging (touch and mouse) plus the floating minimized button
	do
		local InputService = game:GetService("UserInputService")
		window.Active = true -- stop drags on the window from also turning the camera

		local bubble = make("TextButton", {Name = "RestoreButton", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = PINK, TextColor3 = WHITE, Text = "♥", Font = Enum.Font.FredokaOne, TextSize = 30, BorderSizePixel = 0, AutoButtonColor = false, Visible = false}, gui)
		round(bubble, 16)
		make("UIStroke", {Color = CREAM, Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, bubble)
		local bubbleScale = make("UIScale", {}, bubble)
		local windowScale = make("UIScale", {}, window)

		-- Centre an object on a screen point, keeping all of it on screen
		local function place(object, x, y)
			local screen, half = gui.AbsoluteSize, object.AbsoluteSize / 2
			x = math.clamp(x, math.min(half.X, screen.X / 2), math.max(screen.X - half.X, screen.X / 2))
			y = math.clamp(y, math.min(half.Y, screen.Y / 2), math.max(screen.Y - half.Y, screen.Y / 2))
			object.Position = UDim2.fromOffset(x, y)
		end
		local function centreOf(object)
			return object.AbsolutePosition - gui.AbsolutePosition + object.AbsoluteSize / 2
		end

		local dragTarget, dragInput, dragStart, startCentre
		local dragged = false

		-- A window drag may only start on an area that isn't a button or a scrolling list
		local function canDragWindow(position)
			local onWindow = false
			for _, object in playerGui:GetGuiObjectsAtPosition(position.X, position.Y) do
				if object == window then
					onWindow = true
				elseif object:IsDescendantOf(window) and object ~= page and (object:IsA("GuiButton") or object:IsA("ScrollingFrame")) then
					return false
				end
			end
			return onWindow
		end
		local function onBubble(position)
			return table.find(playerGui:GetGuiObjectsAtPosition(position.X, position.Y), bubble) ~= nil
		end

		InputService.InputBegan:Connect(function(input)
			if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
			if dragInput and dragInput.UserInputState ~= Enum.UserInputState.End then return end
			if bubble.Visible and onBubble(input.Position) then
				dragTarget = bubble
			elseif window.Visible and canDragWindow(input.Position) then
				dragTarget = window
			else
				return
			end
			dragInput, dragStart, startCentre, dragged = input, input.Position, centreOf(dragTarget), false
		end)
		InputService.InputChanged:Connect(function(input)
			if not dragInput then return end
			local mouse = dragInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement
			if input ~= dragInput and not mouse then return end
			local delta = input.Position - dragStart
			if delta.Magnitude > 8 then dragged = true end -- small wobbles still count as a tap
			if dragged then place(dragTarget, startCentre.X + delta.X, startCentre.Y + delta.Y) end
		end)
		InputService.InputEnded:Connect(function(input)
			if input == dragInput or (dragInput and input.UserInputType == Enum.UserInputType.MouseButton1) then dragInput = nil end
		end)

		local bubblePlaced = false
		minimizeButton.Activated:Connect(function()
			local corner = centreOf(minimizeButton)
			window.Visible = false -- only hides the GUI; Fly, Noclip and ESP keep running
			bubble.Visible = true
			if not bubblePlaced then
				bubblePlaced = true
				place(bubble, corner.X, corner.Y)
			end
			dragged = false
			bubbleScale.Scale = 0.5
			tween(bubbleScale, {Scale = 1}, 0.25, Enum.EasingStyle.Back)
		end)
		bubble.Activated:Connect(function()
			if dragged then return end -- this was a drag, not a tap
			bubble.Visible = false
			window.Visible = true
			windowScale.Scale = 0.85
			tween(windowScale, {Scale = 1}, 0.18)
		end)

		-- Keep moved objects on screen after rotating or resizing
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			task.defer(function()
				for _, object in {window, bubble} do
					if object.Position.X.Scale == 0 then place(object, object.Position.X.Offset, object.Position.Y.Offset) end
				end
			end)
		end)
	end

	local preview = make("ViewportFrame", {Size = UDim2.new(0.35, -6, 1, -40), BackgroundColor3 = CARD, Ambient = Color3.fromRGB(200, 200, 200)}, page)
	round(preview)
	local world = make("WorldModel", {}, preview)
	local camera = make("Camera", {FieldOfView = 40}, preview)
	preview.CurrentCamera = camera
	local status = text(page, "", {Position = UDim2.new(0, 0, 1, -36), Size = UDim2.new(0.35, -6, 0, 36), TextSize = 12})
	local toastId = 0
	local function toast(message)
		toastId += 1
		local id = toastId
		status.Text = message
		-- The status line lives on the Avatar page, so other tabs show messages in the title bar
		heading.Text = page.Visible and "MAVERICK" or message
		heading.TextSize = page.Visible and 19 or 13
		task.delay(2.5, function()
			if id == toastId then status.Text = ""; heading.Text = "MAVERICK"; heading.TextSize = 19 end
		end)
	end

	local previewId = 0
	local function showPreview(desc)
		previewId += 1
		local id = previewId
		if not desc then return end
		task.spawn(function()
			local ok, model = pcall(buildModel, desc)
			if not ok then return end
			if id ~= previewId then model:Destroy() return end
			world:ClearAllChildren()
			model:PivotTo(CFrame.new())
			model.Parent = world
			camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.5, -10), Vector3.new(0, -0.3, 0))
		end)
	end

	local chips = scroller(page, {Position = UDim2.fromScale(0.35, 0), Size = UDim2.new(0.65, 0, 0, 38), ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X})
	make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, chips)
	local content = scroller(page, {Position = UDim2.new(0.35, 0, 0, 44), Size = UDim2.new(0.65, 0, 1, -44)})

	local view = 0
	local function newView(grid)
		view += 1
		content:ClearAllChildren()
		content.CanvasPosition = Vector2.zero
		if grid then
			make("UIGridLayout", {CellSize = UDim2.new(0.333, -7, 0, 108), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		else
			make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		end
		make("UIPadding", {PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 7), PaddingTop = UDim.new(0, 3)}, content)
		content.Position = UDim2.new(0.35, 40, 0, 44)
		tween(content, {Position = UDim2.new(0.35, 0, 0, 44)}, 0.3)
		showPreview(current())
		return view
	end

	local function change(edit, message)
		local desc = current()
		if not desc then toast("Still loading...") return false end
		edit(desc)
		toast("Applying...")
		local ok = apply(desc)
		toast(ok and message or "Couldn't apply, try again")
		return ok
	end

	local function card(id, name, worn, onClick)
		local b = button(content, "", onClick, {BackgroundColor3 = worn and PINK or CARD})
		make("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(70, 70), Image = "rbxthumb://type=Asset&id=" .. id .. "&w=150&h=150"}, b)
		text(b, name, {Position = UDim2.fromOffset(3, 75), Size = UDim2.new(1, -6, 0, 30), TextSize = 11})
	end

	local function removeAccessory(desc, id)
		local items, removed = desc:GetAccessories(true), false
		for i = #items, 1, -1 do
			if items[i].AssetId == id then
				table.remove(items, i)
				removed = true
			end
		end
		desc:SetAccessories(items, true)
		return removed
	end

	local function showCategory(category)
		local mine = newView(true)
		local loading = text(content, "Loading...")
		local items = searchCache[category[2]]
		if not items then
			local ok, result = pcall(function()
				local params = CatalogSearchParams.new()
				params.AssetTypes = {Enum.AvatarAssetType[category[2]]}
				return AvatarEditorService:SearchCatalog(params):GetCurrentPage()
			end)
			if ok then items, searchCache[category[2]] = result, result else warn(result) end
		end
		if mine ~= view then return end
		if not items then loading.Text = "Catalog unavailable, tap again to retry" return end
		loading:Destroy()
		local desc = current()
		if not desc then return end
		local worn = {}
		for _, item in desc:GetAccessories(true) do worn[item.AssetId] = true end
		for _, item in items do
			local id = item.Id
			card(id, item.Name, worn[id] or (not category[3] and desc[category[2]] == id), function()
				local ok = change(function(d)
					if not category[3] then
						d[category[2]] = id
					elseif not removeAccessory(d, id) then
						local list = d:GetAccessories(true)
						table.insert(list, {AssetId = id, AccessoryType = Enum.AccessoryType[category[3]], IsLayered = false})
						d:SetAccessories(list, true)
					end
				end, "Outfit updated ✨")
				if ok and mine == view then showCategory(category) end
			end)
		end
	end

	local function showWorn()
		newView(true)
		local desc = current()
		if not desc then toast("Still loading...") return end
		for _, item in desc:GetAccessories(true) do
			card(item.AssetId, "Remove " .. item.AccessoryType.Name, true, function()
				if change(function(d) removeAccessory(d, item.AssetId) end, "Removed") then showWorn() end
			end)
		end
		for _, prop in {"Shirt", "Pants"} do
			if desc[prop] > 0 then
				card(desc[prop], "Remove " .. prop, true, function()
					if change(function(d) d[prop] = 0 end, "Removed") then showWorn() end
				end)
			end
		end
	end

	local function showSkin()
		newView(false)
		local desc = current()
		if not desc then toast("Still loading...") return end
		local picked = desc.HeadColor
		local function paint(d, color)
			for _, prop in SKIN_PROPS do d[prop] = color end
		end
		local swatches = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 1}, content)
		make("UIGridLayout", {CellSize = UDim2.new(1 / 6, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, swatches)
		for i, hex in SKINS do
			local color = Color3.fromHex(hex)
			button(swatches, "", function()
				picked = color
				local trial = current()
				paint(trial, color)
				showPreview(trial)
				toast("Previewing, tap Apply to keep")
			end, {BackgroundColor3 = color, LayoutOrder = i})
		end
		button(content, "Apply skin color", function()
			change(function(d) paint(d, picked) end, "Skin color applied ✨")
		end, {BackgroundColor3 = PINK, TextColor3 = WHITE, LayoutOrder = 2})
		button(content, "Restore original skin", function()
			if change(function(d)
				for _, prop in SKIN_PROPS do d[prop] = original.desc[prop] end
			end, "Skin restored") then showSkin() end
		end, {LayoutOrder = 3})
	end

	local function showReset()
		newView(false)
		button(content, "Restore original clothing", function()
			if change(function(d)
				d.Shirt, d.Pants = original.desc.Shirt, original.desc.Pants
			end, "Clothing restored ✨") then showPreview(current()) end
		end, {LayoutOrder = 1})
		button(content, "Reset whole avatar", function()
			if restoreAll() then
				toast("Original avatar restored ✨")
				showPreview(current())
			end
		end, {LayoutOrder = 2})
	end

	local order = 0
	local function chip(label, onClick)
		order += 1
		button(chips, label, onClick, {Size = UDim2.fromOffset(74, 30), TextSize = 13, LayoutOrder = order})
	end
	chip("Worn", showWorn)
	for _, category in CATEGORIES do
		chip(category[1], function() showCategory(category) end)
	end
	chip("Skin", showSkin)
	chip("Reset", showReset)

	-- Standalone client controls. These affect only this client; they do not grant server admin rights.
	local RunService = game:GetService("RunService")
	local flying, noclipping = false, false
	local noclipOriginal = {}
	local UserInputService = game:GetService("UserInputService")
	local flyConnection, clipConnection
	local bodyVelocity, bodyGyro
	local function stopFly()
		flying = false
		if flyConnection then flyConnection:Disconnect(); flyConnection = nil end
		if bodyVelocity then bodyVelocity:Destroy(); bodyVelocity = nil end
		if bodyGyro then bodyGyro:Destroy(); bodyGyro = nil end
	end
	local function startFly()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid then toast("Character is not ready") return end
		stopFly()
		flying = true
		bodyVelocity = Instance.new("BodyVelocity")
		bodyVelocity.MaxForce = Vector3.new(1e5, 1e5, 1e5)
		bodyVelocity.Velocity = Vector3.zero
		bodyVelocity.Parent = root
		bodyGyro = Instance.new("BodyGyro")
		bodyGyro.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
		bodyGyro.P = 1e4
		bodyGyro.Parent = root
		flyConnection = RunService.RenderStepped:Connect(function(dt)
			if not flying or not root.Parent then stopFly() return end
			local camera = workspace.CurrentCamera
			local direction = Vector3.zero
			-- Joystick input, re-aimed along the camera so tilting up or down climbs or dives
			local move = humanoid.MoveDirection
			if camera and move.Magnitude > 0 then
				local right = camera.CFrame.RightVector
				local flatRight = Vector3.new(right.X, 0, right.Z).Unit
				local flatForward = Vector3.yAxis:Cross(flatRight)
				direction += camera.CFrame.LookVector * move:Dot(flatForward) + right * move:Dot(flatRight)
			end
			if UserInputService:IsKeyDown(Enum.KeyCode.Space) then direction += Vector3.yAxis end
			if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then direction -= Vector3.yAxis end
			if direction.Magnitude > 1 then direction = direction.Unit end
			-- Ease toward the target speed; with no input the target is zero, so you hover
			bodyVelocity.Velocity = bodyVelocity.Velocity:Lerp(direction * 55, 1 - math.exp(-12 * dt))
			if camera then bodyGyro.CFrame = camera.CFrame end
		end)
	end
	local function setNoclip(enabled)
		noclipping = enabled
		if clipConnection then clipConnection:Disconnect(); clipConnection = nil end
		if enabled then
			clipConnection = RunService.Stepped:Connect(function()
				local character = player.Character
				if character then for _, part in character:GetDescendants() do if part:IsA("BasePart") then if noclipOriginal[part] == nil then noclipOriginal[part] = part.CanCollide end; part.CanCollide = false end end end
			end)
		else
			for part, originalCollision in noclipOriginal do if part and part.Parent then part.CanCollide = originalCollision end; noclipOriginal[part] = nil end
		end
	end
	button(moveList, "Toggle Fly", function() if flying then stopFly(); toast("Fly disabled") else startFly(); if flying then toast("Fly enabled") end end end, {LayoutOrder = 1, BackgroundColor3 = PINK, TextColor3 = WHITE})
	button(moveList, "Toggle Noclip", function() setNoclip(not noclipping); toast(noclipping and "Noclip enabled" or "Noclip disabled") end, {LayoutOrder = 2})
	button(moveList, "Stop Movement", function() stopFly(); setNoclip(false); toast("Movement controls stopped") end, {LayoutOrder = 6})

	local espEnabled = {Statue = false, Bag = false}
	local espObjects = {Statue = {}, Bag = {}}
	local ESP_SCRIPTS = {Statue = "StatueScript", Bag = "BagScript"}
	local ESP_COLORS = {Statue = Color3.fromRGB(255, 220, 0), Bag = Color3.fromRGB(0, 220, 255)}
	local espSources = {Statue = {}, Bag = {}} -- identifier script -> what it is currently marking

	local function findESPTarget(source)
		local holder = source.Parent
		while holder and holder ~= workspace do
			if holder:IsA("Model") or (holder:IsA("BasePart") and not holder:IsA("Terrain")) then return holder end
			holder = holder.Parent
		end
		return nil
	end

	local ESP_LABELS = {Statue = "STATUE", Bag = "BAG"}

	-- Name tag that floats above the target; returns the tag and a connection to clean up
	local function makeESPLabel(kind, target)
		local tag = Instance.new("BillboardGui")
		tag.Name = "Maverick" .. kind .. "Label"
		tag.Size = UDim2.fromOffset(100, 24) -- pixel size, so it stays readable far away
		tag.AlwaysOnTop = true
		tag.MaxDistance = 1000
		tag.LightInfluence = 0
		text(tag, ESP_LABELS[kind], {Size = UDim2.fromScale(1, 1), TextSize = 18, TextColor3 = ESP_COLORS[kind], TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 0})

		local function place()
			local part
			if target:IsA("BasePart") then
				part = target
			else
				part = target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
			end
			tag.Adornee = part
			tag.Enabled = part ~= nil
			if not part then return end
			local cf, size
			if target:IsA("BasePart") then
				cf, size = target.CFrame, target.Size
			else
				cf, size = target:GetBoundingBox()
			end
			local halfHeight = (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) / 2
			tag.StudsOffsetWorldSpace = Vector3.new(cf.X, cf.Y + halfHeight + 1.5, cf.Z) - part.Position
		end

		place()
		tag.Parent = target
		-- Parts can stream in or be swapped out after the object appears
		local added = target.DescendantAdded:Connect(function(child)
			if child:IsA("BasePart") then task.defer(place) end
		end)
		local removed = target.DescendantRemoving:Connect(function(child)
			if child == tag.Adornee then task.defer(place) end
		end)
		return tag, {added, removed}
	end

	local function untrackESP(kind, source)
		local record = espSources[kind][source]
		if not record then return end
		espSources[kind][source] = nil
		record.connection:Disconnect()
		local mark = record.target and espObjects[kind][record.target]
		if mark then
			mark.count -= 1
			if mark.count <= 0 then
				mark.highlight:Destroy()
				mark.label:Destroy()
				for _, connection in mark.connections do connection:Disconnect() end
				espObjects[kind][record.target] = nil
			end
		end
	end

	local function trackESP(kind, source)
		if not espEnabled[kind] or espSources[kind][source] or not source:IsDescendantOf(workspace) then return end
		local target = findESPTarget(source)
		local record = {target = target}
		-- Fires when the script or anything above it is moved, removed or destroyed
		record.connection = source.AncestryChanged:Connect(function()
			untrackESP(kind, source)
			trackESP(kind, source)
		end)
		espSources[kind][source] = record
		if not target then return end
		local mark = espObjects[kind][target]
		if not mark then
			local h = Instance.new("Highlight")
			h.Name = "Maverick" .. kind .. "ESP"
			h.Adornee = target
			h.FillColor = ESP_COLORS[kind]
			h.OutlineColor = ESP_COLORS[kind]
			h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			h.Parent = target
			mark = {highlight = h, count = 0}
			mark.label, mark.connections = makeESPLabel(kind, target)
			espObjects[kind][target] = mark
		end
		mark.count += 1
	end

	local function clearLocalESP(kind)
		for source in espSources[kind] do untrackESP(kind, source) end
	end
	local function refreshLocalESP(kind)
		for _, object in workspace:GetDescendants() do
			if object:IsA("LuaSourceContainer") and object.Name == ESP_SCRIPTS[kind] then trackESP(kind, object) end
		end
	end
	local espIndicators = {}
	local function updateESPIndicator(kind)
		local pill = espIndicators[kind]
		pill.Text = espEnabled[kind] and "ON" or "OFF"
		pill.BackgroundColor3 = espEnabled[kind] and Color3.fromRGB(40, 170, 80) or Color3.fromRGB(130, 130, 130)
	end
	local function toggleLocalESP(kind)
		espEnabled[kind] = not espEnabled[kind]
		if espEnabled[kind] then refreshLocalESP(kind); toast(kind .. " ESP enabled") else clearLocalESP(kind); toast(kind .. " ESP disabled") end
		updateESPIndicator(kind)
	end
	workspace.DescendantAdded:Connect(function(object)
		if not object:IsA("LuaSourceContainer") then return end
		for kind, name in ESP_SCRIPTS do
			if espEnabled[kind] and object.Name == name then task.defer(trackESP, kind, object) end
		end
	end)
	for i, kind in {"Statue", "Bag"} do
		local b = button(toolsList, kind .. " ESP", function() toggleLocalESP(kind) end, {LayoutOrder = 2 * i - 1})
		local pill = text(b, "", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundTransparency = 0, TextColor3 = WHITE, TextSize = 12})
		round(pill, 11)
		espIndicators[kind] = pill
		updateESPIndicator(kind)
	end
	-- Set this to the exact name of the objective part if Workspace.Challenge has several touch parts
	local OBJECTIVE_PATH = {"Assets", "Challenge", "Challenge", "Build"} -- under Workspace
	local OBJECTIVE_NAME = ""
	local OBJECTIVE_HINTS = {"finish", "win", "goal", "trophy", "objective"}

	local function findObjective()
		-- Looked up fresh on every click, so new or replaced objectives are picked up
		local folder = workspace
		for _, step in OBJECTIVE_PATH do
			local parent = folder
			folder = parent:FindFirstChild(step)
			if not folder then return nil, step .. " not found in " .. parent.Name end
		end
		local parts, seen = {}, {}
		for _, object in folder:GetDescendants() do
			local part = object.Parent
			if object:IsA("TouchTransmitter") and part:IsA("BasePart") and not seen[part] then
				seen[part] = true
				table.insert(parts, part)
			end
		end
		if OBJECTIVE_NAME ~= "" then
			for _, part in parts do
				if part.Name == OBJECTIVE_NAME then return part end
			end
			return nil, "Objective \"" .. OBJECTIVE_NAME .. "\" not found"
		end
		if #parts == 0 then return nil, "No touch objective found in Build" end
		if #parts == 1 then return parts[1] end
		-- Several touch parts (some may be hazards): only pick one if exactly one is clearly named
		local matches = {}
		for _, part in parts do
			local name = string.lower(part.Name)
			for _, hint in OBJECTIVE_HINTS do
				if string.find(name, hint, 1, true) then table.insert(matches, part) break end
			end
		end
		if #matches == 1 then return matches[1] end
		for _, part in parts do print("[Maverick] Possible objective:", part:GetFullName()) end
		return nil, #parts .. " touch parts found, check F9 console"
	end

	local function teleportAbove(cf, size, message)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then toast("Character is not ready") return end
		if humanoid.SeatPart then toast("Stand up first, then try again") return end

		-- Fly would hold you above the part, and Noclip would drop you through the floor
		stopFly()
		if noclipping then setNoclip(false) end

		local halfHeight = (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) / 2
		local legs = humanoid.RigType == Enum.HumanoidRigType.R6 and 2 or humanoid.HipHeight
		local standHeight = root.Size.Y / 2 + legs
		local position = Vector3.new(cf.X, cf.Y + halfHeight + standHeight + 1.5, cf.Z)
		local _, yaw = root.CFrame:ToOrientation()

		local function settle()
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
		settle()
		root.CFrame = CFrame.new(position) * CFrame.Angles(0, yaw, 0)
		settle()
		task.spawn(function()
			RunService.Heartbeat:Wait()
			if root.Parent then settle() end
		end)
		toast(message)
	end

	local function goToObjective()
		local target, problem = findObjective()
		if not target then toast(problem) return end
		teleportAbove(target.CFrame, target.Size, "Moved to challenge objective")
	end

	button(toolsList, "Auto Win: Go to Challenge", goToObjective, {LayoutOrder = 5, BackgroundColor3 = PINK, TextColor3 = WHITE})
	do
		-- Nearest object carrying the identifier script
		local function goToMarked(kind)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not root then toast("Character is not ready") return end
			local best, bestPart, bestDistance
			for _, object in workspace:GetDescendants() do
				if not object:IsA("LuaSourceContainer") or object.Name ~= ESP_SCRIPTS[kind] then continue end
				local target = findESPTarget(object)
				if not target then continue end
				local touch = target:FindFirstChildWhichIsA("TouchTransmitter", true)
				local part = touch and touch.Parent
				if not (part and part:IsA("BasePart")) then
					part = target:IsA("BasePart") and target or target.PrimaryPart or target:FindFirstChildWhichIsA("BasePart", true)
				end
				if not part then continue end
				local distance = (part.Position - root.Position).Magnitude
				if not best or distance < bestDistance then
					best, bestPart, bestDistance = target, touch and part or nil, distance
				end
			end
			if not best then toast("No " .. kind .. " found") return end
			-- Land on the touch part if there is one, otherwise above the whole object
			local cf, size
			if bestPart then
				cf, size = bestPart.CFrame, bestPart.Size
			elseif best:IsA("Model") then
				cf, size = best:GetBoundingBox()
			else
				cf, size = best.CFrame, best.Size
			end
			teleportAbove(cf, size, "Moved to " .. kind)
		end
		button(toolsList, "Go to Statue", function() goToMarked("Statue") end, {LayoutOrder = 2})
		button(toolsList, "Go to Bag", function() goToMarked("Bag") end, {LayoutOrder = 4})
	end
	button(toolsList, "Clear ESP", function() clearLocalESP("Statue"); clearLocalESP("Bag"); espEnabled.Statue = false; espEnabled.Bag = false; updateESPIndicator("Statue"); updateESPIndicator("Bag"); toast("ESP cleared") end, {LayoutOrder = 6})

	-- Client-side overhead name editor: only changes what you see
	local namePage = make("Frame", {Name = "NamePage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = CREAM, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
	round(namePage, 12)
	do
		local NAME_MODEL = "" -- set this if your model in Workspace.Assets isn't named after the player
		local customName, customColor
		local records = setmetatable({}, {__mode = "k"}) -- what each label looked like normally
		local cachedLabel

		local function labelIn(model)
			local head = model and model:FindFirstChild("Head")
			local nameGui = head and head:FindFirstChild("NameGUI")
			local label = nameGui and nameGui:FindFirstChild("name", true)
			return label and label:IsA("TextLabel") and label or nil
		end
		local function findLabel()
			local label = labelIn(player.Character)
			if label then return label end
			if cachedLabel and cachedLabel:IsDescendantOf(workspace) then return cachedLabel end
			local assets = workspace:FindFirstChild("Assets")
			if not assets then return nil end
			for _, object in assets:GetDescendants() do
				if object:IsA("Model") and (object.Name == NAME_MODEL or object.Name == player.Name or object.Name == player.DisplayName) then
					cachedLabel = labelIn(object)
					if cachedLabel then return cachedLabel end
				end
			end
			return nil
		end

		local function applyName()
			local label = findLabel()
			if not label then return false end
			local record = records[label]
			if not record then
				record = {text = label.Text, lastText = label.Text, color = label.TextColor3, lastColor = label.TextColor3}
				records[label] = record
			end
			-- A value we didn't write came from the game, so it becomes the new original
			if label.Text ~= record.lastText then record.text = label.Text end
			if label.TextColor3 ~= record.lastColor then record.color = label.TextColor3 end
			label.Text = customName or record.text
			label.TextColor3 = customColor or record.color
			record.lastText, record.lastColor = label.Text, label.TextColor3
			return true
		end
		local function report(message)
			toast(applyName() and message or "Name label not found yet")
		end

		-- Reapply after respawns or if the game rebuilds the name tag
		task.spawn(function()
			while gui.Parent do
				if customName or customColor then applyName() end
				task.wait(0.5)
			end
		end)

		local list = scroller(namePage, {Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16)})
		local box = make("TextBox", {Size = UDim2.new(1, -112, 0, 30), BackgroundColor3 = WHITE, TextColor3 = INK, Font = Enum.Font.FredokaOne, TextSize = 14, Text = "", PlaceholderText = "New name", ClearTextOnFocus = false, BorderSizePixel = 0}, list)
		round(box, 8)
		local function row(value, y, onClick, props)
			local b = button(list, value, onClick, {Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, -112, 0, 28), TextSize = 13})
			for key, v in props or {} do b[key] = v end
		end
		local function setName()
			local typed = string.sub((string.gsub(box.Text, "^%s*(.-)%s*$", "%1")), 1, 40)
			if typed == "" then toast("Type a name first") return end
			customName = typed
			report("Name changed")
		end
		row("Set name", 34, setName, {BackgroundColor3 = PINK, TextColor3 = WHITE})
		box.FocusLost:Connect(function(enterPressed) if enterPressed then setName() end end)
		row("Reset name", 66, function() customName = nil; box.Text = ""; report("Name reset") end)
		row("Reset color", 98, function() customColor = nil; report("Color reset") end)

		-- Color wheel: angle picks the hue, distance from the centre picks the strength
		local SIZE, CELL = 100, 5
		local wheel = make("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 0), Size = UDim2.fromOffset(SIZE, SIZE), BackgroundTransparency = 1, Text = "", AutoButtonColor = false}, list)
		local radius = SIZE / 2
		for x = 0, SIZE - CELL, CELL do
			for y = 0, SIZE - CELL, CELL do
				local dx, dy = x + CELL / 2 - radius, y + CELL / 2 - radius
				local distance = math.sqrt(dx * dx + dy * dy)
				if distance <= radius then
					local hue = (math.atan2(dy, dx) / (2 * math.pi)) % 1
					make("Frame", {Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(CELL, CELL), BorderSizePixel = 0, BackgroundColor3 = Color3.fromHSV(hue, distance / radius, 1)}, wheel)
				end
			end
		end
		local marker = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(10, 10), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 2}, wheel)
		round(marker, 5)
		make("UIStroke", {Color = INK, Thickness = 2}, marker)

		local shade = make("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 108), Size = UDim2.fromOffset(SIZE, 18), BackgroundColor3 = WHITE, Text = "", AutoButtonColor = false, BorderSizePixel = 0}, list)
		round(shade, 6)
		make("UIGradient", {Color = ColorSequence.new(Color3.new(0, 0, 0), WHITE)}, shade)
		local shadeMarker = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(6, 22), BackgroundColor3 = PINK, BorderSizePixel = 0}, shade)
		round(shadeMarker, 3)

		local InputService = game:GetService("UserInputService")
		local hue, saturation, brightness = 0, 0, 1
		local active, activeInput
		local function pick(position)
			if active == wheel then
				local offset = Vector2.new(position.X, position.Y) - wheel.AbsolutePosition - wheel.AbsoluteSize / 2
				local half = wheel.AbsoluteSize.X / 2
				if offset.Magnitude > half then offset = offset.Unit * half end
				hue = (math.atan2(offset.Y, offset.X) / (2 * math.pi)) % 1
				saturation = offset.Magnitude / half
				marker.Position = UDim2.new(0.5, offset.X, 0.5, offset.Y)
			else
				brightness = math.clamp((position.X - shade.AbsolutePosition.X) / shade.AbsoluteSize.X, 0, 1)
				shadeMarker.Position = UDim2.fromScale(brightness, 0.5)
			end
			customColor = Color3.fromHSV(hue, saturation, brightness)
			applyName()
		end
		for _, control in {wheel, shade} do
			control.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
					active, activeInput = control, input
					list.ScrollingEnabled = false -- keep the page still while picking
					pick(input.Position)
				end
			end)
		end
		InputService.InputChanged:Connect(function(input)
			if active and (input == activeInput or (activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
				pick(input.Position)
			end
		end)
		InputService.InputEnded:Connect(function(input)
			if active and (input == activeInput or input.UserInputType == Enum.UserInputType.MouseButton1) then
				active = nil
				list.ScrollingEnabled = true
				report("Name color changed")
			end
		end)
	end

	-- Vote Logs: reads the published season chart and notes your own ballot clicks. Never fires any remote.
	local votesPage = make("Frame", {Name = "VotesPage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = CREAM, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
	round(votesPage, 12)
	local refreshVotes
	do
		local myVotes = {} -- ballots you submitted while this script was running
		local roundFilter = "All"

		local function child(object, ...)
			for _, name in {...} do
				object = object and object:FindFirstChild(name)
			end
			return object
		end
		local function labelText(object, ...)
			local label = child(object, ...)
			return label and label:IsA("TextLabel") and label.Text or nil
		end

		-- Workspace.Chart.ChartGui.Background.ActualChart: one column per round, one row per player
		local function readChart()
			local chart = child(workspace, "Chart", "ChartGui", "Background", "ActualChart")
			local rounds = child(chart, "Rounds")
			local rows = child(chart, "Titles", "Players")
			if not rounds or not rows then return {}, {}, false end
			local records, tallies = {}, {}
			for _, column in rounds:GetChildren() do
				if not column:IsA("GuiObject") or not column.Visible then continue end
				local roundName = labelText(column, "Info", "Episode", "text") or column.Name
				local votes = child(column, "Votes")
				for _, cell in votes and votes:GetChildren() or {} do
					for _, kind in {"Vote", "TieVote", "Layover"} do
						local box = child(cell, kind)
						local target = labelText(box, "text")
						if not (box and box:IsA("GuiObject") and box.Visible) or not target or target == "" or target == "-" then continue end
						local voter = labelText(rows, cell.Name, "user", "text")
						if not voter or voter == "username" then voter = "Unknown (row " .. cell.Name .. ")" end
						local struck = child(box, "text", "Strike")
						table.insert(records, {round = roundName, voter = voter, target = target, kind = kind, struck = struck ~= nil and struck.Visible, row = tonumber(cell.Name) or 0})
						tallies[roundName] = labelText(column, "Info", "Vote", "text")
					end
				end
			end
			table.sort(records, function(a, b)
				if a.round ~= b.round then
					local x, y = tonumber(a.round), tonumber(b.round)
					if x and y then return x > y end
					return a.round > b.round
				end
				return a.row < b.row
			end)
			return records, tallies, true
		end

		local list = scroller(votesPage, {Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16)})
		make("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, list)
		make("UIPadding", {PaddingRight = UDim.new(0, 7), PaddingLeft = UDim.new(0, 2)}, list)

		local search = make("TextBox", {Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 1, BackgroundColor3 = WHITE, TextColor3 = INK, Font = Enum.Font.FredokaOne, TextSize = 13, Text = "", PlaceholderText = "Search player", ClearTextOnFocus = false, BorderSizePixel = 0}, list)
		round(search, 8)
		local bar = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 30), LayoutOrder = 2}, list)
		local function barButton(label, x, width, onClick)
			return button(bar, label, onClick, {Position = UDim2.new(x, 0, 0, 0), Size = UDim2.new(width, -4, 1, 0), TextSize = 12})
		end
		local copyBox = make("TextBox", {Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 3, Visible = false, BackgroundColor3 = WHITE, TextColor3 = INK, Font = Enum.Font.Code, TextSize = 11, Text = "", MultiLine = true, ClearTextOnFocus = false, TextEditable = false, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ClipsDescendants = true, BorderSizePixel = 0}, list)
		round(copyBox, 8)
		local function note(order)
			return text(list, "", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left})
		end
		local message, totals = note(4), note(5)
		local function tableRow(values, order, color)
			local frame = make("Frame", {Size = UDim2.new(1, 0, 0, 30), LayoutOrder = order, BackgroundColor3 = color, BorderSizePixel = 0}, list)
			round(frame, 6)
			local x = 0
			for i, width in {0.12, 0.25, 0.27, 0.21, 0.15} do
				text(frame, values[i], {Position = UDim2.fromScale(x, 0), Size = UDim2.fromScale(width, 1), TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd})
				x += width
			end
			return frame
		end
		tableRow({"Round", "Voter", "Target", "UTC Time", "Changed"}, 6, PINK)

		local shown = {}
		local exportLines = {}
		local roundNames = {}
		local roundButton

		refreshVotes = function()
			for _, frame in shown do frame:Destroy() end
			table.clear(shown)
			local records, tallies, loaded = readChart()

			-- Rounds for the filter, newest first
			local seen = {}
			roundNames = {}
			for _, record in records do
				if not seen[record.round] then seen[record.round] = true; table.insert(roundNames, record.round) end
			end
			if #myVotes > 0 then table.insert(roundNames, "Unknown") end
			if roundFilter ~= "All" and not table.find(roundNames, roundFilter) then roundFilter = "All" end
			roundButton.Text = "Round: " .. roundFilter

			local query = string.lower(search.Text)
			local function matches(record)
				if roundFilter ~= "All" and record.round ~= roundFilter then return false end
				return query == "" or string.find(string.lower(record.voter), query, 1, true) ~= nil or string.find(string.lower(record.target), query, 1, true) ~= nil
			end

			exportLines = {"Round\tVoter\tTarget\tUTC Time\tChanged Vote\tSource"}
			local order = 10
			local function add(record, time, shortTime, source)
				order += 1
				local target = record.target
				if record.kind == "TieVote" then target ..= " (tie)" elseif record.kind == "Layover" then target ..= " (layover)" end
				if record.struck then target ..= " (struck)" end
				table.insert(shown, tableRow({record.round, record.voter, target, shortTime, "—"}, order, CARD))
				table.insert(exportLines, table.concat({record.round, record.voter, target, time, "Unknown", source}, "\t"))
			end
			-- Your own ballots have real click times, so they lead, newest first
			for i = #myVotes, 1, -1 do
				local record = myVotes[i]
				if matches(record) then add(record, record.time, string.sub(record.time, 12, 19), "your click (" .. record.ballot .. ")") end
			end
			for _, record in records do
				if matches(record) then add(record, "Not recorded", "—", "season chart") end
			end

			-- Totals cover every chart vote in the round, whatever the player search says
			local lines = {}
			for _, roundName in roundNames do
				if roundFilter ~= "All" and roundName ~= roundFilter then continue end
				local counts, names = {}, {}
				for _, record in records do
					if record.round ~= roundName or record.struck or record.kind == "Layover" then continue end
					local key = record.target .. (record.kind == "TieVote" and " (tie)" or "")
					if not counts[key] then counts[key] = 0; table.insert(names, key) end
					counts[key] += 1
				end
				if #names == 0 then continue end
				table.sort(names, function(a, b) if counts[a] ~= counts[b] then return counts[a] > counts[b] end return a < b end)
				for i, key in names do names[i] = key .. " " .. counts[key] end
				local tally = tallies[roundName]
				table.insert(lines, "Round " .. roundName .. ": " .. table.concat(names, ", ") .. (tally and tally ~= "-" and "  [chart: " .. tally .. "]" or ""))
			end
			totals.Text = table.concat(lines, "\n")
			totals.Visible = #lines > 0

			if #shown > 0 then
				message.Text = "— means the game doesn't record it."
			elseif #records > 0 or #myVotes > 0 then
				message.Text = "No votes match that search or round ♥"
			elseif loaded then
				message.Text = "No votes yet ♥ They appear once the season chart shows them."
			else
				message.Text = "The season chart isn't available here yet ♥ Try Refresh later."
			end
			if copyBox.Visible then copyBox.Text = table.concat(exportLines, "\n") end
		end

		roundButton = barButton("Round: All", 0, 0.4, function()
			local index = table.find(roundNames, roundFilter) or 0
			roundFilter = roundNames[index + 1] or "All"
			refreshVotes()
		end)
		barButton("Refresh", 0.4, 0.3, function() refreshVotes(); toast("Vote logs refreshed") end)
		barButton("Copy", 0.7, 0.3, function()
			copyBox.Visible = true
			refreshVotes()
			-- Roblox scripts can't write to the clipboard, so select everything for a manual copy
			copyBox:CaptureFocus()
			copyBox.SelectionStart = 1
			copyBox.CursorPosition = #copyBox.Text + 1
			toast("Text selected: now use Copy")
		end)
		search:GetPropertyChangedSignal("Text"):Connect(function() refreshVotes() end)

		-- Listen alongside the game's VoteScript; the original click handling is untouched
		local watched = setmetatable({}, {__mode = "k"})
		local function watchBallot(object)
			if object.Name ~= "VoteScript" or not object:IsA("LocalScript") then return end
			local ballotButton = object.Parent
			if not ballotButton or not ballotButton:IsA("GuiButton") or watched[ballotButton] then return end
			local entry = ballotButton.Parent
			local ballot = entry and entry.Parent and entry.Parent.Parent and entry.Parent.Parent.Parent
			if not ballot then return end
			watched[ballotButton] = true
			local target = entry.Name
			-- Connect after VoteScript so this still runs before it closes the ballot
			task.delay(0.1, function()
				ballotButton.MouseButton1Click:Connect(function()
					local ability = ballot:FindFirstChild("Ability")
					if object.Disabled or (ability and ability.Value ~= "") then return end -- not a normal vote
					table.insert(myVotes, {round = "Unknown", voter = player.Name, target = target, ballot = ballot.Name, time = os.date("!%Y-%m-%d %H:%M:%S")})
				end)
			end)
		end
		playerGui.DescendantAdded:Connect(watchBallot)
		for _, object in playerGui:GetDescendants() do watchBallot(object) end
	end

	-- Edit Stats: edits the Value objects in Workspace["5fjjvfuu3"].Statistics on this client only. Never fires any remote.
	local statsPage = make("Frame", {Name = "StatsPage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = CREAM, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
	round(statsPage, 12)
	do
		local STATS_OWNER = "5fjjvfuu3" -- change this if your stats live under another name in Workspace
		local STAT_NAMES = {"Damage", "Health", "Hunger", "MaxStamina", "Social", "SprintSpeed", "Stamina", "Strength"}
		local MAXIMUM = 1e15
		local GOOD, BAD = Color3.fromRGB(40, 140, 70), Color3.fromRGB(200, 60, 90)

		local list = scroller(statsPage, {Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16)})
		make("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, list)
		make("UIPadding", {PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 7), PaddingBottom = UDim.new(0, 4)}, list)
		text(list, "♥ Local only: edits change your screen, not the server's stats.", {Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 0, TextSize = 11})

		local function findStat(name)
			local owner = workspace:FindFirstChild(STATS_OWNER)
			local folder = owner and owner:FindFirstChild("Statistics")
			return folder and folder:FindFirstChild(name)
		end

		-- The number held by a Value object, or nil if it is missing or not numeric
		local function numberIn(object)
			if not object or not object:IsA("ValueBase") then return nil end
			local raw = object.Value
			if type(raw) == "number" then return raw end
			if type(raw) == "string" then return tonumber(raw) end
			return nil
		end

		local entries = {}

		local function addStat(order, name)
			local entry = {shown = ""} -- original is only set while a local edit is in place
			local card = make("Frame", {Name = name, Size = UDim2.new(1, 0, 0, 58), LayoutOrder = order, BackgroundColor3 = CARD, BorderSizePixel = 0}, list)
			round(card, 10)
			text(card, name, {Position = UDim2.fromOffset(8, 2), Size = UDim2.new(0.45, -8, 0, 20), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left})
			local state = text(card, "", {Position = UDim2.new(0.45, 0, 0, 2), Size = UDim2.new(0.55, -8, 0, 20), TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd})
			local box = make("TextBox", {Position = UDim2.fromOffset(6, 24), Size = UDim2.new(0.5, -8, 0, 28), BackgroundColor3 = WHITE, TextColor3 = INK, Font = Enum.Font.FredokaOne, TextSize = 14, Text = "", PlaceholderText = "Number", ClearTextOnFocus = false, BorderSizePixel = 0}, card)
			round(box, 8)
			local applyButton, resetButton

			local function setNote(note, color)
				entry.note, entry.noteColor = note, color
			end

			-- Anything other than the value we wrote came from the game or server, so it wins
			local function checkOverwrite()
				local object = entry.object
				if entry.original == nil or not object or object.Value == entry.applied then return end
				entry.original, entry.applied = nil, nil
				setNote("Overwritten by the game", BAD)
				if os.clock() - entry.appliedAt < 3 then toast(name .. " was overwritten by the game") end
			end

			local function bind(object)
				if object == entry.object then return end
				if entry.connection then entry.connection:Disconnect(); entry.connection = nil end
				entry.object, entry.original, entry.applied = object, nil, nil
				setNote(nil)
				if object and object:IsA("ValueBase") then
					entry.connection = object.Changed:Connect(function() entry.refresh() end)
				end
			end

			entry.refresh = function()
				bind(findStat(name))
				checkOverwrite()
				local object = entry.object
				local number = numberIn(object)
				local editable = number ~= nil
				box.TextEditable = editable
				for _, b in {applyButton, resetButton} do b.TextTransparency = editable and 0 or 0.6 end
				if not editable then
					box.Text, entry.shown = "", ""
					state.Text = object and ("Read-only (" .. object.ClassName .. ")") or "Unavailable"
					state.TextColor3 = BAD
					return
				end
				-- Leave the box alone while it is in use or holds a number you haven't applied yet
				if not box:IsFocused() and box.Text == entry.shown then
					entry.shown = tostring(object.Value)
					box.Text = entry.shown
				end
				state.Text = entry.note or object.ClassName
				state.TextColor3 = entry.note and entry.noteColor or INK
			end

			local function discardTyped()
				box.Text = entry.shown
			end

			-- Writes using the object's own type, then reads back what actually stuck
			local function write(value)
				local object = entry.object
				local ok = pcall(function() object.Value = value end)
				return ok, object.Value
			end

			local function fail(message)
				discardTyped()
				entry.refresh()
				toast(message)
			end

			local function applyStat()
				local typed = box.Text
				entry.refresh()
				local object = entry.object
				if numberIn(object) == nil then toast(name .. " is unavailable") return end
				local number = tonumber(typed)
				if not number or number ~= number or number < 0 or number > MAXIMUM then
					fail("Enter a number, 0 or higher")
					return
				end
				if object.ClassName:sub(1, 3) == "Int" and number % 1 ~= 0 then
					fail(name .. " needs a whole number")
					return
				end
				local before, previousOriginal = object.Value, entry.original
				local wanted = number
				if type(before) == "string" then wanted = tostring(number) end
				entry.original = nil -- so our own write isn't mistaken for an overwrite
				local ok, result = write(wanted)
				if not ok or (result == before and wanted ~= before) then
					entry.original = previousOriginal
					setNote("Rejected", BAD)
					fail(name .. " could not be changed")
					return
				end
				if previousOriginal == nil then entry.original = before else entry.original = previousOriginal end
				entry.applied, entry.appliedAt = result, os.clock()
				box.Text, entry.shown = tostring(result), tostring(result)
				if result == wanted then
					setNote("Edited (local only)", GOOD)
					toast(name .. " set on your screen only")
				else
					setNote("Limited by the game", BAD)
					toast(name .. " became " .. tostring(result))
				end
				entry.refresh()
			end

			local function resetStat()
				discardTyped()
				entry.refresh()
				if numberIn(entry.object) == nil then toast(name .. " is unavailable") return end
				local saved = entry.original
				if saved == nil then toast(name .. " has no edit to reset") return end
				entry.original, entry.applied = nil, nil
				local ok, result = write(saved)
				if ok and result == saved then
					setNote(nil)
					box.Text, entry.shown = tostring(result), tostring(result)
					toast(name .. " reset")
				else
					entry.original, entry.applied = saved, result
					setNote("Reset failed", BAD)
					toast(name .. " could not be reset")
				end
				entry.refresh()
			end

			applyButton = button(card, "Apply", applyStat, {Position = UDim2.new(0.5, 2, 0, 24), Size = UDim2.new(0.25, -5, 0, 28), BackgroundColor3 = PINK, TextColor3 = WHITE, TextSize = 13})
			resetButton = button(card, "Reset", resetStat, {Position = UDim2.new(0.75, 1, 0, 24), Size = UDim2.new(0.25, -7, 0, 28), BackgroundColor3 = WHITE, TextSize = 13})
			entry.discard = discardTyped
			table.insert(entries, entry)
			entry.refresh()
		end

		local function header(order, title)
			local label = text(list, title, {Size = UDim2.new(1, 0, 0, 24), LayoutOrder = order, BackgroundTransparency = 0, BackgroundColor3 = LILAC, TextColor3 = WHITE, TextSize = 13})
			round(label, 8)
		end

		local function statCard(order, label, property, default, limit, step)
			local value, enabled = default, false
			local humanoid, original, originalUseJumpPower, watcher
			local statObject, statOriginal, statWritten -- matching value in Statistics, if there is one

			local card = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 92), LayoutOrder = order}, list)
			local toggle = button(card, label, function() end, {Size = UDim2.new(1, 0, 0, 36)})
			local pill = text(toggle, "OFF", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundTransparency = 0, BackgroundColor3 = Color3.fromRGB(130, 130, 130), TextColor3 = WHITE, TextSize = 12})
			round(pill, 11)
			local box = make("TextBox", {Position = UDim2.new(0.13, 1, 0, 58), Size = UDim2.new(0.27, -4, 0, 32), BackgroundColor3 = WHITE, TextColor3 = INK, Font = Enum.Font.FredokaOne, TextSize = 14, Text = tostring(default), ClearTextOnFocus = false, BorderSizePixel = 0}, card)
			round(box, 8)
			local info = text(card, "", {Position = UDim2.fromOffset(6, 38), Size = UDim2.new(1, -12, 0, 18), TextSize = 10, TextTruncate = Enum.TextTruncate.AtEnd})

			-- Statistics value that shares this name (WalkSpeed); nil if missing or not numeric
			local function releaseStat()
				if statObject and statObject.Parent and statObject.Value == statWritten then
					statObject.Value = statOriginal
				end
				statObject, statOriginal, statWritten = nil, nil, nil
			end
			local function holdStat()
				local object = findStat(property)
				if numberIn(object) == nil then releaseStat() return end
				if object ~= statObject then
					releaseStat()
					statObject, statOriginal = object, object.Value
				elseif object.Value ~= statWritten then
					statOriginal = object.Value -- the game changed it, so that is the new normal
				end
				local wanted = value
				if type(object.Value) == "string" then wanted = tostring(value) end
				if object.Value ~= wanted then object.Value = wanted end
				statWritten = object.Value
			end

			local function release()
				if watcher then watcher:Disconnect(); watcher = nil end
				releaseStat()
				if humanoid and humanoid.Parent then
					humanoid[property] = original
					if property == "JumpPower" then humanoid.UseJumpPower = originalUseJumpPower end
				end
				humanoid = nil
			end
			local function hold()
				-- keep the saved Statistics original while changing the number
				if watcher then watcher:Disconnect(); watcher = nil end
				if humanoid and humanoid.Parent then
					humanoid[property] = original
					if property == "JumpPower" then humanoid.UseJumpPower = originalUseJumpPower end
				end
				humanoid = nil
				humanoid = humanoidOf()
				if not humanoid then return end
				original = humanoid[property]
				if property == "JumpPower" then
					originalUseJumpPower = humanoid.UseJumpPower
					humanoid.UseJumpPower = true
				end
				humanoid[property] = value
				holdStat()
				-- If the game changes it, remember that as the normal value and keep yours
				local held = humanoid
				watcher = held:GetPropertyChangedSignal(property):Connect(function()
					if math.abs(held[property] - value) > 0.01 then
						original = held[property]
						held[property] = value
					end
				end)
			end
			local function show()
				box.Text = tostring(value)
				pill.Text = enabled and "ON" or "OFF"
				pill.BackgroundColor3 = enabled and Color3.fromRGB(40, 170, 80) or Color3.fromRGB(130, 130, 130)
			end
			local function refresh()
				local current = humanoidOf()
				local line = current and ("Current: " .. math.floor(current[property] * 100 + 0.5) / 100) or "Character unavailable"
				local stat = findStat(property)
				if numberIn(stat) ~= nil then line ..= "  •  Statistics: " .. tostring(stat.Value) end
				info.Text = line
				if enabled then holdStat() end
			end
			local function setValue(number)
				if not number or number ~= number or number < 0 then toast("Enter a number, 0 or higher") return false end
				value = math.clamp(math.floor(number + 0.5), 0, limit)
				if enabled then hold() end
				show()
				toast(label .. " set to " .. value .. (enabled and "" or " (OFF)"))
				refresh()
				return true
			end

			toggle.Activated:Connect(function()
				enabled = not enabled
				if enabled then hold() else release() end
				show()
				refresh()
				toast(label .. (enabled and " enabled" or " disabled"))
			end)
			box.FocusLost:Connect(function() setValue(tonumber(box.Text)) end)
			local function small(name, x, width, onClick)
				button(card, name, onClick, {Position = UDim2.new(x, 0, 0, 58), Size = UDim2.new(width, -3, 0, 32), TextSize = 13})
			end
			small("−", 0, 0.13, function() setValue(value - step) end)
			small("+", 0.40, 0.13, function() setValue(value + step) end)
			small("Apply", 0.53, 0.25, function()
				if not setValue(tonumber(box.Text)) then return end
				if not humanoidOf() then toast(label .. " is unavailable") return end
				enabled = true
				hold()
				show()
				refresh()
				toast(label .. " applied: " .. value)
			end)
			small("Reset", 0.78, 0.22, function()
				enabled, value = false, default
				release()
				show()
				refresh()
				toast(label .. " reset")
			end)

			player.CharacterAdded:Connect(function(character)
				character:WaitForChild("Humanoid")
				if enabled and player.Character == character then hold() end
			end)
			table.insert(entries, {refresh = refresh, discard = show})
			refresh()
		end
		header(2, "Character Statistics")
		for i, name in STAT_NAMES do addStat(2 + i, name) end
		header(20, "Movement Statistics")
		statCard(21, "WalkSpeed", "WalkSpeed", 16, 200, 4)
		statCard(22, "JumpPower", "JumpPower", 50, 300, 10)

		button(list, "Refresh values", function()
			for _, entry in entries do entry.discard(); entry.refresh() end
			toast("Values refreshed")
		end, {LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 30), TextSize = 13})

		-- Picks up values that load late, get replaced, or return after a respawn
		task.spawn(function()
			while gui.Parent do
				for _, entry in entries do entry.refresh() end
				task.wait(0.25)
			end
		end)
	end

	local moveTab, toolsTab, nameTab, votesTab, statsTab, avatarTab
	local function showMain(which)
		page.Visible = false
		movePage.Visible = which == "Move"
		toolsPage.Visible = which == "Tools"
		namePage.Visible = which == "Name"
		votesPage.Visible = which == "Votes"
		statsPage.Visible = which == "Stats"
		statsTab.BackgroundColor3 = which == "Stats" and PINK or CARD
		statsTab.TextColor3 = which == "Stats" and WHITE or INK
		votesTab.BackgroundColor3 = which == "Votes" and PINK or CARD
		votesTab.TextColor3 = which == "Votes" and WHITE or INK
		nameTab.BackgroundColor3 = which == "Name" and PINK or CARD
		nameTab.TextColor3 = which == "Name" and WHITE or INK
		moveTab.BackgroundColor3 = which == "Move" and PINK or CARD
		toolsTab.BackgroundColor3 = which == "Tools" and PINK or CARD
		moveTab.TextColor3 = which == "Move" and WHITE or INK
		toolsTab.TextColor3 = which == "Tools" and WHITE or INK
		if avatarTab then avatarTab.BackgroundColor3 = CARD; avatarTab.TextColor3 = INK end
	end
	moveTab = button(tabBar, "Move", function() showMain("Move") end, {Size = UDim2.new(0.33, -6, 1, 0), Position = UDim2.new(0, 3, 0, 0), BackgroundColor3 = PINK, TextColor3 = WHITE})
	toolsTab = button(tabBar, "Tools", function() showMain("Tools") end, {Size = UDim2.new(0.33, -6, 1, 0), Position = UDim2.new(0.33, 3, 0, 0)})
	nameTab = button(tabBar, "Name", function() showMain("Name") end)
	votesTab = button(tabBar, "Votes", function() showMain("Votes"); refreshVotes() end)
	statsTab = button(tabBar, "Edit Stats", function() showMain("Stats") end)
	local serverTabs = {moveTab, toolsTab, nameTab, votesTab, statsTab}
	local count = #serverTabs + 1
	local saved = {}

	local function openAvatar()
		if page.Visible then return end
		movePage.Visible, toolsPage.Visible, namePage.Visible, votesPage.Visible = false, false, false, false
		statsPage.Visible = false
		for _, tab in serverTabs do
			saved[tab] = {tab.BackgroundColor3, tab.TextColor3}
			tab.BackgroundColor3, tab.TextColor3 = CARD, INK
		end
		tween(avatarTab, {BackgroundColor3 = PINK, TextColor3 = WHITE})
		page.Position = holder.Position + UDim2.fromScale(0.25, 0)
		page.Visible = true
		tween(page, {Position = holder.Position}, 0.3)
		showWorn()
	end
	avatarTab = button(tabBar, "♥ Avatar", openAvatar, {Size = UDim2.new(1 / count, -6, 1, 0), Position = UDim2.new((count - 1) / count, 3, 0, 0)})

	for i, tab in serverTabs do
		tab.Size = UDim2.new(1 / count, -6, 1, 0)
		tab.Position = UDim2.new((i - 1) / count, 3, 0, 0)
		tab.Activated:Connect(function()
			if not page.Visible then return end
			page.Visible = false
			tween(avatarTab, {BackgroundColor3 = CARD, TextColor3 = INK})
			for other, colors in saved do
				other.BackgroundColor3, other.TextColor3 = colors[1], colors[2]
			end
		end)
	end
	for _, tab in {moveTab, toolsTab, nameTab, votesTab, statsTab, avatarTab} do -- six tabs: shrink text to fit narrow screens
		tab.TextScaled = true
		make("UITextSizeConstraint", {MaxTextSize = 12, MinTextSize = 8}, tab)
	end
	-- Move page is the default standalone view.

	-- keep the custom look after respawning
	player.CharacterAdded:Connect(function(character)
		stopFly()
		if noclipping then setNoclip(false) end
		character:WaitForChild("Humanoid")
		task.wait(1.5) -- let the normal appearance arrive first
		original = nil
		if look then apply(look:Clone()) end
	end)
	return
end
