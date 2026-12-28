-- MAVERICK STANDALONE CLIENT VERSION
-- Intended for use in your own Roblox experience. Client-only effects do not grant server permissions or replicate authoritative changes.
-- One standalone client-side file. Server-only voting/admin permissions are intentionally excluded.
if game:GetService("RunService"):IsClient() then
	local Players = game:GetService("Players")
	local TweenService = game:GetService("TweenService")
	local AvatarEditorService = game:GetService("AvatarEditorService")
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	-- Dark purple theme
	local BG = Color3.fromRGB(45, 31, 66) -- window and pages
	local BUTTON = Color3.fromRGB(33, 22, 50)
	local HOVER = Color3.fromRGB(64, 45, 93)
	local SELECTED = Color3.fromRGB(96, 68, 140) -- selected tab, worn item, ON
	local INPUT = Color3.fromRGB(25, 17, 38) -- text boxes, OFF
	local BORDER = Color3.fromRGB(80, 60, 112)
	local TEXT = Color3.fromRGB(241, 237, 248)
	local MUTED = Color3.fromRGB(178, 164, 204)
	local WHITE = Color3.new(1, 1, 1) -- only for the color picker controls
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
	local function outline(object)
		make("UIStroke", {Color = BORDER, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, object)
	end
	local function text(parent, value, props)
		local label = make("TextLabel", {BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = TEXT, TextSize = 14, TextWrapped = true, Text = value}, parent)
		for key, v in props or {} do label[key] = v end
		return label
	end
	-- Hover and selected colors. "Selected" is an attribute, so hovering never overwrites it.
	local function themed(b)
		local hovered = false
		local function color()
			return b:GetAttribute("Selected") and SELECTED or hovered and HOVER or BUTTON
		end
		local function paint() tween(b, {BackgroundColor3 = color()}, 0.12) end
		b.AutoButtonColor = false
		b.BackgroundColor3 = color()
		b:GetAttributeChangedSignal("Selected"):Connect(paint)
		b.MouseEnter:Connect(function() hovered = true; paint() end)
		b.MouseLeave:Connect(function() hovered = false; paint() end)
		outline(b)
	end
	local function button(parent, value, onClick, props)
		local b = make("TextButton", {BackgroundColor3 = BUTTON, TextColor3 = TEXT, Font = Enum.Font.FredokaOne, TextSize = 14, Text = value, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 38)}, parent)
		for key, v in props or {} do b[key] = v end
		round(b, 8)
		-- Skin swatches keep their own color
		if b.BackgroundColor3 == BUTTON then themed(b) else outline(b) end
		local scale = make("UIScale", {}, b)
		b.MouseEnter:Connect(function() tween(scale, {Scale = 1.02}, 0.12) end)
		b.MouseLeave:Connect(function() tween(scale, {Scale = 1}, 0.12) end)
		b.Activated:Connect(function()
			scale.Scale = 0.96
			tween(scale, {Scale = 1}, 0.2)
			onClick(b)
		end)
		return b
	end
	local function scroller(parent, props)
		local frame = make("ScrollingFrame", {BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = BORDER, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y}, parent)
		for key, v in props do frame[key] = v end
		return frame
	end

	-- Build a self-contained client GUI; no server-created AdminUI is required.
	local gui = make("ScreenGui", {Name = "MaverickStandalone", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling}, playerGui)
	local window = make("Frame", {Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(0.704, 0, 0.576, 0), BackgroundColor3 = BG, BorderSizePixel = 0}, gui)
	make("UISizeConstraint", {MinSize = Vector2.new(290, 230), MaxSize = Vector2.new(416, 304)}, window)
	window.ClipsDescendants = true
	round(window, 12)
	outline(window)
	local heading = text(window, "MAVERICK", {Position = UDim2.fromOffset(12, 3), Size = UDim2.new(1, -58, 0, 30), TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left})
	local minimizeButton = make("TextButton", {Name = "MinimizeButton", Position = UDim2.new(1, -38, 0, 4), Size = UDim2.fromOffset(30, 26), BackgroundColor3 = BUTTON, TextColor3 = TEXT, Text = "−", Font = Enum.Font.FredokaOne, TextSize = 20, BorderSizePixel = 0}, window)
	round(minimizeButton, 8)
	themed(minimizeButton)
	local tabBar = make("Frame", {Name = "TabBar", Position = UDim2.fromOffset(8, 36), Size = UDim2.new(1, -16, 0, 36), BackgroundTransparency = 1}, window)
	local holder = make("Frame", {Name = "Holder", Position = UDim2.fromOffset(8, 78), Size = UDim2.new(1, -16, 1, -86), BackgroundColor3 = BG, BorderSizePixel = 0}, window)
	round(holder, 12)
	local movePage = make("Frame", {Name = "MovePage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = BG, BorderSizePixel = 0, Visible = true, ZIndex = 4}, window)
	local toolsPage = make("Frame", {Name = "ToolsPage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = BG, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
	round(movePage, 12)
	round(toolsPage, 12)
	local moveList = scroller(movePage, {Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20)})
	local toolsList = scroller(toolsPage, {Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -20)})
	make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, moveList)
	make("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 6)}, moveList)
	make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, toolsList)
	make("UIPadding", {PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 6)}, toolsList)
	local page = make("TextButton", {Name = "AvatarPage", Text = "", AutoButtonColor = false, BorderSizePixel = 0, BackgroundColor3 = BG, Position = holder.Position, Size = holder.Size, Visible = false, ZIndex = 5}, window)
	round(page, 12)
	-- Dragging (touch and mouse) plus the floating minimized button
	do
		local InputService = game:GetService("UserInputService")
		window.Active = true -- stop drags on the window from also turning the camera

		local bubble = make("TextButton", {Name = "RestoreButton", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(56, 56), BackgroundColor3 = BUTTON, TextColor3 = TEXT, Text = "M", Font = Enum.Font.FredokaOne, TextSize = 26, BorderSizePixel = 0, AutoButtonColor = false, Visible = false}, gui)
		round(bubble, 16)
		make("UIStroke", {Color = SELECTED, Thickness = 2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border}, bubble)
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

	local preview = make("ViewportFrame", {Size = UDim2.new(0.35, -6, 1, -40), BackgroundColor3 = BUTTON, Ambient = Color3.fromRGB(200, 200, 200)}, page)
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

	---------------- preview state (separate from the real character)
	local AssetService = game:GetService("AssetService")
	local draft, bundle, rig, skinPicked, trial
	local function blankDescription()
		local desc = Instance.new("HumanoidDescription") -- no clothing or accessories
		local grey = Color3.fromRGB(163, 162, 165) -- the default colors are black
		for _, prop in SKIN_PROPS do desc[prop] = grey end
		return desc
	end
	local function characterRig()
		local humanoid = humanoidOf()
		return humanoid and humanoid.RigType or Enum.HumanoidRigType.R15
	end
	local BODY = {"Head", "Torso", "LeftArm", "RightArm", "LeftLeg", "RightLeg"}
	-- draft = your picks; the bundle is layered on top so switching bundles stays clean
	local function compose(forRig, pack)
		local d = draft:Clone()
		local items = d:GetAccessories(true)
		if pack then
			for _, prop in BODY do d[prop] = pack.desc[prop] end
			if pack.desc.Face > 0 then d.Face = pack.desc.Face end
			if not skinPicked then
				for _, prop in SKIN_PROPS do d[prop] = pack.desc[prop] end
			end
			local have = {}
			for _, item in items do have[item.AssetId] = true end
			for _, item in pack.desc:GetAccessories(true) do
				if not have[item.AssetId] then table.insert(items, item) end
			end
		end
		if forRig == Enum.HumanoidRigType.R6 then
			d.Head = 0 -- mesh and animated heads are R15 only
			for i = #items, 1, -1 do
				if items[i].IsLayered then table.remove(items, i) end
			end
		end
		d:SetAccessories(items, true)
		return d
	end

	local previewId = 0
	local function showPreview(desc, onFail)
		previewId += 1
		local id, forRig = previewId, rig or characterRig()
		desc = desc or compose(forRig, bundle)
		task.spawn(function()
			local ok, model = pcall(function() return Players:CreateHumanoidModelFromDescription(desc, forRig) end)
			if id ~= previewId then
				if ok then model:Destroy() end
				return
			end
			if not ok then
				warn("Preview failed: " .. tostring(model))
				toast("Couldn't load that, try again")
				if onFail then onFail() end
				return
			end
			for _, child in model:GetChildren() do
				if child:IsA("Accessory") then
					local handle = child:FindFirstChild("Handle")
					if handle and not handle:FindFirstChildOfClass("WrapLayer") then weld(child, model) end
				end
			end
			model:PivotTo(CFrame.new())
			world:ClearAllChildren()
			model.Parent = world
			local centre, size = model:GetBoundingBox()
			local distance = math.max(size.Y, size.X * 2, 5) * 1.75
			camera.CFrame = CFrame.lookAt(centre.Position + Vector3.new(0, 0.3, -distance), centre.Position)
		end)
	end

	local chips = scroller(page, {Position = UDim2.fromScale(0.35, 0), Size = UDim2.new(0.65, 0, 0, 38), ScrollingDirection = Enum.ScrollingDirection.X, AutomaticCanvasSize = Enum.AutomaticSize.X})
	make("UIListLayout", {FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, chips)
	make("UIPadding", {PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2)}, chips)
	local content = scroller(page, {Position = UDim2.new(0.35, 0, 0, 44), Size = UDim2.new(0.65, 0, 1, -44)})
	local searchBox = make("TextBox", {Position = UDim2.new(0.35, 3, 0, 42), Size = UDim2.new(0.65, -44, 0, 30), BackgroundColor3 = INPUT, TextColor3 = TEXT, PlaceholderColor3 = MUTED, PlaceholderText = "Search by name...", Text = "", Font = Enum.Font.FredokaOne, TextSize = 13, ClearTextOnFocus = false, BorderSizePixel = 0, Visible = false}, page)
	round(searchBox, 8)
	outline(searchBox)
	local clearButton = button(page, "X", function() searchBox.Text = "" end, {Position = UDim2.new(1, -37, 0, 42), Size = UDim2.fromOffset(34, 30), Visible = false})

	local view, listing, onSearch = 0, 0, nil
	local function layout(grid)
		content:ClearAllChildren()
		content.CanvasPosition = Vector2.zero
		if grid then
			make("UIGridLayout", {CellSize = UDim2.new(0.333, -7, 0, 130), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		else
			make("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}, content)
		end
		make("UIPadding", {PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 7), PaddingTop = UDim.new(0, 3)}, content)
	end
	local function newView(grid, searchable)
		view += 1
		listing += 1
		onSearch = nil
		searchBox.Text = ""
		searchBox.Visible, clearButton.Visible = searchable == true, searchable == true
		local top = searchable and 78 or 44
		content.Size = UDim2.new(0.65, 0, 1, -top)
		content.Position = UDim2.new(0.35, 40, 0, top)
		tween(content, {Position = UDim2.new(0.35, 0, 0, top)}, 0.3)
		layout(grid)
		if trial then trial = false; showPreview() end
		return view
	end

	local function change(edit, message)
		local before, hadSkin = draft, skinPicked
		draft = draft:Clone()
		edit(draft)
		trial = false
		local after = draft
		showPreview(nil, function()
			if draft == after then draft, skinPicked = before, hadSkin end
		end)
		toast(message)
	end

	local function card(id, name, info, worn, onClick, kind)
		local b = button(content, "", onClick, {})
		b:SetAttribute("Selected", worn == true)
		make("ImageLabel", {BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 3), Size = UDim2.fromOffset(62, 62), Image = "rbxthumb://type=" .. (kind or "Asset") .. "&id=" .. id .. "&w=150&h=150"}, b)
		text(b, name, {Position = UDim2.fromOffset(3, 66), Size = UDim2.new(1, -6, 0, 28), TextSize = 11, TextTruncate = Enum.TextTruncate.AtEnd})
		text(b, info, {Position = UDim2.fromOffset(3, 95), Size = UDim2.new(1, -6, 0, 14), TextSize = 10, TextColor3 = MUTED})
		local action = text(b, worn and "Remove" or "Apply", {Position = UDim2.fromOffset(3, 111), Size = UDim2.new(1, -6, 0, 16), TextSize = 12})
		b:GetAttributeChangedSignal("Selected"):Connect(function()
			action.Text = b:GetAttribute("Selected") and "Remove" or "Apply"
		end)
		return b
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

	local function info(item)
		local price = item.Price and (item.Price == 0 and "Free" or "R$ " .. item.Price) or "Off sale"
		return item.CreatorName and price .. " · " .. item.CreatorName or price
	end

	-- Roblox catalog search, cached per type and keyword
	local function fetch(key, setup, query)
		local cacheKey = key .. "|" .. query
		if not searchCache[cacheKey] then
			local ok, result = pcall(function()
				local params = CatalogSearchParams.new()
				setup(params)
				params.SearchKeyword = query
				local pages = AvatarEditorService:SearchCatalog(params)
				return {pages = pages, items = table.clone(pages:GetCurrentPage())}
			end)
			if not ok then warn(result) return nil end
			searchCache[cacheKey] = result
		end
		return searchCache[cacheKey]
	end

	local function showResults(key, setup, draw)
		local mine = newView(true, true)
		local function run()
			listing += 1
			local ticket = listing
			local query = string.lower((searchBox.Text:gsub("^%s+", ""):gsub("%s+$", "")))
			task.delay(query == "" and 0 or 0.35, function()
				if ticket ~= listing or mine ~= view then return end
				layout(true)
				local loading = text(content, "Loading...")
				local result = fetch(key, setup, query)
				if ticket ~= listing or mine ~= view then return end
				loading:Destroy()
				local shown, count = {}, 0
				local function add(item)
					if shown[item.Id] then return end
					shown[item.Id] = true
					count += 1
					draw(item).LayoutOrder = count
				end
				-- partial matches among items already loaded, then Roblox's keyword results
				local browsed = searchCache[key .. "|"]
				if query ~= "" and browsed then
					for _, item in browsed.items do
						if string.find(string.lower(item.Name), query, 1, true) then add(item) end
					end
				end
				if result then for _, item in result.items do add(item) end end
				if not result then
					button(content, "Catalog unavailable. Retry", run, {LayoutOrder = 9999, TextWrapped = true})
				elseif count == 0 then
					text(content, "No results found")
				elseif not result.pages.IsFinished then
					button(content, "Load more", function(b)
						if b.Text ~= "Load more" then return end
						b.Text = "Loading..."
						local ok = pcall(function()
							result.pages:AdvanceToNextPageAsync()
							for _, item in result.pages:GetCurrentPage() do table.insert(result.items, item) end
						end)
						if ticket ~= listing or mine ~= view then return end
						if ok then run() else b.Text = "Load more" end
					end, {LayoutOrder = 9999})
				end
			end)
		end
		onSearch = run
		run()
	end
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if onSearch then onSearch() end
	end)

	local function showCategory(category)
		showResults(category[2], function(params)
			params.AssetTypes = {Enum.AvatarAssetType[category[2]]}
		end, function(item)
			local id = item.Id
			local worn = not category[3] and draft[category[2]] == id
			for _, entry in draft:GetAccessories(true) do
				if entry.AssetId == id then worn = true end
			end
			return card(id, item.Name, info(item), worn, function(b)
				local selected = not b:GetAttribute("Selected")
				change(function(d)
					if not category[3] then
						if not selected then d[category[2]] = 0 return end
						d[category[2]] = id
						for _, other in content:GetChildren() do
							if other:IsA("TextButton") then other:SetAttribute("Selected", false) end
						end
					elseif not removeAccessory(d, id) then
						local list = d:GetAccessories(true)
						table.insert(list, {AssetId = id, AccessoryType = Enum.AccessoryType[category[3]], IsLayered = false})
						d:SetAccessories(list, true)
					end
				end, "Preview updated")
				b:SetAttribute("Selected", selected)
			end)
		end)
	end

	local bundleRequest = 0
	local function wearBundle(id, name, done)
		bundleRequest += 1
		local request, forRig = bundleRequest, rig or characterRig()
		toast("Loading bundle...")
		task.spawn(function()
			local ok, pack, problem = pcall(function()
				local outfit
				for _, item in AssetService:GetBundleDetailsAsync(id).Items do
					if item.Type == "UserOutfit" then outfit = item.Id break end
				end
				if not outfit then return nil, "This bundle can't be previewed" end
				local found = {id = id, name = name, desc = Players:GetHumanoidDescriptionFromOutfitId(outfit)}
				if forRig == Enum.HumanoidRigType.R6 then
					local test = Players:CreateHumanoidModelFromDescription(compose(forRig, found), forRig)
					local meshes = test:FindFirstChildOfClass("CharacterMesh") ~= nil
					test:Destroy()
					if not meshes then
						local usable = found.desc.Face > 0
						for _, item in found.desc:GetAccessories(true) do
							if not item.IsLayered then usable = true end
						end
						if not usable then return nil, "Not compatible with R6" end
						return found, "Body is R15 only; added R6 parts"
					end
				end
				return found
			end)
			if request ~= bundleRequest then return end
			if not ok then warn(pack) toast("Bundle unavailable") return end
			if not pack then toast(problem) return end
			local before = bundle
			bundle = pack
			showPreview(nil, function() if bundle == pack then bundle = before end end)
			toast(problem or "Bundle applied")
			done()
		end)
	end

	local function showBundles()
		showResults("Bundles", function(params)
			params.BundleTypes = {Enum.BundleType.BodyParts, Enum.BundleType.DynamicHeadAvatar}
		end, function(item)
			return card(item.Id, item.Name, info(item), bundle and bundle.id == item.Id, function(b)
				if b:GetAttribute("Selected") then
					bundleRequest += 1
					bundle = nil
					showPreview()
					b:SetAttribute("Selected", false)
					toast("Bundle removed")
					return
				end
				wearBundle(item.Id, item.Name, function()
					if not b.Parent then return end
					for _, other in content:GetChildren() do
						if other:IsA("TextButton") then other:SetAttribute("Selected", false) end
					end
					b:SetAttribute("Selected", true)
				end)
			end, "BundleThumbnail")
		end)
	end

	local function showWorn()
		newView(true)
		local any = false
		if bundle then
			any = true
			card(bundle.id, bundle.name, "Bundle", true, function()
				bundle = nil
				showPreview()
				showWorn()
			end, "BundleThumbnail")
		end
		for _, item in draft:GetAccessories(true) do
			any = true
			card(item.AssetId, item.AccessoryType.Name, "Accessory", true, function()
				change(function(d) removeAccessory(d, item.AssetId) end, "Removed")
				showWorn()
			end)
		end
		for _, prop in {"Shirt", "Pants"} do
			if draft[prop] > 0 then
				any = true
				card(draft[prop], prop, "Clothing", true, function()
					change(function(d) d[prop] = 0 end, "Removed")
					showWorn()
				end)
			end
		end
		if not any then text(content, "Blank avatar. Pick a category above.") end
	end

	local function showSkin()
		newView(false)
		local picked = draft.HeadColor
		local function paint(d, color)
			for _, prop in SKIN_PROPS do d[prop] = color end
		end
		local swatches = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 70), LayoutOrder = 1}, content)
		make("UIGridLayout", {CellSize = UDim2.new(1 / 6, -6, 0, 30), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder}, swatches)
		for i, hex in SKINS do
			local color = Color3.fromHex(hex)
			button(swatches, "", function()
				picked = color
				local d = compose(rig or characterRig(), bundle)
				paint(d, color)
				trial = true
				showPreview(d)
				toast("Previewing, tap Apply to keep")
			end, {BackgroundColor3 = color, LayoutOrder = i})
		end
		button(content, "Apply skin color", function()
			skinPicked = true
			change(function(d) paint(d, picked) end, "Skin color applied")
		end, {LayoutOrder = 2})
		button(content, "Use my skin color", function()
			if not capture() then toast("Still loading...") return end
			skinPicked = true
			change(function(d)
				for _, prop in SKIN_PROPS do d[prop] = original.desc[prop] end
			end, "Skin copied")
		end, {LayoutOrder = 3})
	end

	local function blank()
		draft, bundle, skinPicked, trial = blankDescription(), nil, false, false
		bundleRequest += 1
		showPreview()
	end

	local function showReset()
		newView(false)
		button(content, "Blank Avatar", function()
			blank()
			toast("Preview set to blank avatar")
		end, {LayoutOrder = 1})
		button(content, "Wear clothing on my character", function()
			toast("Applying...")
			local ok = apply(compose(characterRig(), bundle))
			toast(ok and "Applied (body shape stays yours)" or "Couldn't apply, try again")
		end, {LayoutOrder = 2})
		button(content, "Restore my original avatar", function()
			toast(restoreAll() and "Original avatar restored" or "Still loading...")
		end, {LayoutOrder = 3})
	end

	local order = 0
	local function chip(label, onClick)
		order += 1
		return button(chips, label, onClick, {Size = UDim2.fromOffset(74, 30), TextSize = 13, LayoutOrder = order})
	end
	local rigChip = chip("Rig", function(b)
		local r6 = (rig or characterRig()) ~= Enum.HumanoidRigType.R6
		rig = r6 and Enum.HumanoidRigType.R6 or Enum.HumanoidRigType.R15
		b.Text = r6 and "Rig: R6" or "Rig: R15"
		bundleRequest += 1
		trial = false
		showPreview()
		toast(r6 and "R15-only parts are hidden on R6" or "R15 preview")
	end)
	chip("Worn", showWorn)
	chip("Bundles", showBundles)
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
	button(moveList, "Toggle Fly", function() if flying then stopFly(); toast("Fly disabled") else startFly(); if flying then toast("Fly enabled") end end end, {LayoutOrder = 1})
	button(moveList, "Toggle Noclip", function() setNoclip(not noclipping); toast(noclipping and "Noclip enabled" or "Noclip disabled") end, {LayoutOrder = 2})
	button(moveList, "Stop Movement", function() stopFly(); setNoclip(false); toast("Movement controls stopped") end, {LayoutOrder = 6})

	-- Adjustable WalkSpeed and JumpPower
	do
		local function statCard(order, label, property, default, limit, step)
			local value, enabled = default, false
			local humanoid, original, originalUseJumpPower, watcher

			local card = make("Frame", {BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 74), LayoutOrder = order}, moveList)
			local toggle = button(card, label, function() end, {Size = UDim2.new(1, 0, 0, 36)})
			local pill = text(toggle, "OFF", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundTransparency = 0, BackgroundColor3 = INPUT, TextColor3 = TEXT, TextSize = 12})
			round(pill, 11)
			local box = make("TextBox", {Position = UDim2.new(0.18, 3, 0, 40), Size = UDim2.new(0.34, -6, 0, 32), BackgroundColor3 = INPUT, TextColor3 = TEXT, PlaceholderColor3 = MUTED, Font = Enum.Font.FredokaOne, TextSize = 14, Text = tostring(default), ClearTextOnFocus = false, BorderSizePixel = 0}, card)
			round(box, 8)
			outline(box)

			local function release()
				if watcher then watcher:Disconnect(); watcher = nil end
				if humanoid and humanoid.Parent then
					humanoid[property] = original
					if property == "JumpPower" then humanoid.UseJumpPower = originalUseJumpPower end
				end
				humanoid = nil
			end
			local function hold()
				release()
				humanoid = humanoidOf()
				if not humanoid then return end
				original = humanoid[property]
				if property == "JumpPower" then
					originalUseJumpPower = humanoid.UseJumpPower
					humanoid.UseJumpPower = true
				end
				humanoid[property] = value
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
				pill.BackgroundColor3 = enabled and SELECTED or INPUT
			end
			local function setValue(number)
				if number and number == number then value = math.clamp(math.floor(number + 0.5), 0, limit) end
				if enabled then hold() end
				show()
				toast(label .. " set to " .. value .. (enabled and "" or " (OFF)"))
			end

			toggle.Activated:Connect(function()
				enabled = not enabled
				if enabled then hold() else release() end
				show()
				toast(label .. (enabled and " enabled" or " disabled"))
			end)
			box.FocusLost:Connect(function() setValue(tonumber(box.Text)) end)
			local function small(name, x, width, onClick)
				button(card, name, onClick, {Position = UDim2.new(x, 0, 0, 40), Size = UDim2.new(width, -3, 0, 32)})
			end
			small("−", 0, 0.18, function() setValue(value - step) end)
			small("+", 0.52, 0.18, function() setValue(value + step) end)
			small("Reset", 0.72, 0.28, function()
				enabled, value = false, default
				release()
				show()
				toast(label .. " reset")
			end)

			player.CharacterAdded:Connect(function(character)
				character:WaitForChild("Humanoid")
				if enabled and player.Character == character then hold() end
			end)
		end
		statCard(3, "WalkSpeed", "WalkSpeed", 16, 200, 4)
		statCard(4, "JumpPower", "JumpPower", 50, 300, 10)
	end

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
		pill.BackgroundColor3 = espEnabled[kind] and SELECTED or INPUT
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
		local pill = text(b, "", {AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(42, 22), BackgroundTransparency = 0, TextColor3 = TEXT, TextSize = 12})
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

	button(toolsList, "Auto Win: Go to Challenge", goToObjective, {LayoutOrder = 5})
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
	local namePage = make("Frame", {Name = "NamePage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = BG, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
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
		make("UIPadding", {PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2)}, list)
		local box = make("TextBox", {Size = UDim2.new(1, -112, 0, 30), BackgroundColor3 = INPUT, TextColor3 = TEXT, PlaceholderColor3 = MUTED, Font = Enum.Font.FredokaOne, TextSize = 14, Text = "", PlaceholderText = "New name", ClearTextOnFocus = false, BorderSizePixel = 0}, list)
		round(box, 8)
		outline(box)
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
		row("Set name", 34, setName)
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
		make("UIStroke", {Color = INPUT, Thickness = 2}, marker)

		local shade = make("TextButton", {AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -6, 0, 108), Size = UDim2.fromOffset(SIZE, 18), BackgroundColor3 = WHITE, Text = "", AutoButtonColor = false, BorderSizePixel = 0}, list)
		round(shade, 6)
		make("UIGradient", {Color = ColorSequence.new(Color3.new(0, 0, 0), WHITE)}, shade)
		local shadeMarker = make("Frame", {AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(1, 0.5), Size = UDim2.fromOffset(6, 22), BackgroundColor3 = SELECTED, BorderSizePixel = 0}, shade)
		round(shadeMarker, 3)
		outline(shadeMarker)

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

	-- Votes: reserved for future development
	local votesPage = make("Frame", {Name = "VotesPage", Position = holder.Position, Size = holder.Size, BackgroundColor3 = BG, BorderSizePixel = 0, Visible = false, ZIndex = 4}, window)
	round(votesPage, 12)
	text(votesPage, "COMING SOON", {Size = UDim2.fromScale(1, 1), TextSize = 24})

	local moveTab, toolsTab, nameTab, votesTab, avatarTab
	local function showMain(which)
		page.Visible = false
		movePage.Visible = which == "Move"
		toolsPage.Visible = which == "Tools"
		namePage.Visible = which == "Name"
		votesPage.Visible = which == "Votes"
		for name, tab in {Move = moveTab, Tools = toolsTab, Name = nameTab, Votes = votesTab} do
			tab:SetAttribute("Selected", which == name)
		end
		if avatarTab then avatarTab:SetAttribute("Selected", false) end
	end
	moveTab = button(tabBar, "Move", function() showMain("Move") end, {Size = UDim2.new(0.33, -6, 1, 0), Position = UDim2.new(0, 3, 0, 0)})
	moveTab:SetAttribute("Selected", true)
	toolsTab = button(tabBar, "Tools", function() showMain("Tools") end, {Size = UDim2.new(0.33, -6, 1, 0), Position = UDim2.new(0.33, 3, 0, 0)})
	nameTab = button(tabBar, "Name", function() showMain("Name") end)
	votesTab = button(tabBar, "Votes", function() showMain("Votes") end)
	local serverTabs = {moveTab, toolsTab, nameTab, votesTab}
	local count = #serverTabs + 1

	local function openAvatar()
		if page.Visible then return end
		movePage.Visible, toolsPage.Visible, namePage.Visible, votesPage.Visible = false, false, false, false
		for _, tab in serverTabs do tab:SetAttribute("Selected", false) end
		avatarTab:SetAttribute("Selected", true)
		page.Position = holder.Position + UDim2.fromScale(0.25, 0)
		page.Visible = true
		tween(page, {Position = holder.Position}, 0.3)
		rig = characterRig()
		rigChip.Text = "Rig: " .. rig.Name
		blank() -- every visit starts from an empty avatar
		showWorn()
	end
	avatarTab = button(tabBar, "Avatar", openAvatar, {Size = UDim2.new(1 / count, -6, 1, 0), Position = UDim2.new((count - 1) / count, 3, 0, 0)})

	for i, tab in serverTabs do
		tab.Size = UDim2.new(1 / count, -6, 1, 0)
		tab.Position = UDim2.new((i - 1) / count, 3, 0, 0)
	end
	for _, tab in {moveTab, toolsTab, nameTab, votesTab, avatarTab} do -- five tabs: shrink text to fit narrow screens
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
