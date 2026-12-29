--!strict
-- The native picker does not report who received an invitation. Choose the single
-- reserved passenger here, then let Roblox handle its normal confirmation prompt.
local Players = game:GetService("Players")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local L = require(Shared:WaitForChild("Locale")).t
local Ui = require(Shared:WaitForChild("Ui"))

return function(list: ScrollingFrame, choose: (number?) -> ())
	local function row(name: string, text: string, index: number): TextButton
		return Ui.button({
			Name = name,
			Text = text,
			Kind = "neutral",
			Size = UDim2.new(1, -8, 0, 60),
			TextSize = 19,
			LayoutOrder = index,
			Parent = list,
		})
	end
	local regular = row("Regular", L("Lobby.Menu.StandardInvite"), 0)
	regular.Activated:Connect(function()
		choose(nil)
	end)
	local more = row("Status", "", 10000)
	local label = more:FindFirstChild("Text") :: TextLabel
	local pages: FriendPages? = nil
	local count, generation = 0, 0
	local function nextPage()
		local request = generation
		label.Text = L("Lobby.Menu.Checking")
		Ui.setKind(more, "disabled")
		local ok, result = pcall(function(): FriendPages
			local current = pages
			if current then
				current:AdvanceToNextPageAsync()
				return current
			end
			return Players:GetFriendsAsync(Players.LocalPlayer.UserId)
		end)
		if request ~= generation then
			return
		end
		if not ok then
			label.Text = L("Lobby.Menu.ListUnavailable")
			return
		end
		local page = result :: FriendPages
		pages = page
		for _, user in page:GetCurrentPage() do
			local id = user.Id
			if Players:GetPlayerByUserId(id) then
				continue
			end
			count += 1
			local item = row("Friend", user.DisplayName .. "  @" .. user.Username, count)
			item.Activated:Connect(function()
				choose(id)
			end)
		end
		more.Visible = not page.IsFinished or count == 0
		if not page.IsFinished then
			label.Text = L("Lobby.Menu.MoreFriends")
			Ui.setKind(more, "secondary")
		elseif count == 0 then
			label.Text = L("Lobby.Menu.NoFriends")
		end
	end
	more.Activated:Connect(function()
		if not more:GetAttribute("Disabled") then
			nextPage()
		end
	end)
	return function(visible: boolean)
		generation += 1
		list.Visible = visible
		pages, count = nil, 0
		for _, item in list:GetChildren() do
			if item.Name == "Friend" then
				item:Destroy()
			end
		end
		if visible then
			list.CanvasPosition = Vector2.zero
			more.Visible = true
			task.spawn(nextPage)
		end
	end
end
