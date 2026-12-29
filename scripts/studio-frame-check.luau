--!strict
-- Studio client. Collect frame intervals while playing, without changing quality, input or camera.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient() and workspace:GetAttribute("TestSave"), "Use a TestSave client")
local p = game:GetService("Players").LocalPlayer
local stats = game:GetService("Stats")
local frames = {}
local slow, bytes, full, delta = 0, 0, 0, 0
local cut = tonumber(p:GetAttribute("SnowCut")) or 0
local house = game:GetService("ReplicatedStorage"):FindFirstChild("SnowGame")
local stream: RBXScriptConnection?
if house then
	local sync = house:WaitForChild("Remotes"):WaitForChild("SnowSync") :: RemoteEvent
	stream = sync.OnClientEvent:Connect(function(kind, _, data)
		bytes += buffer.len(data)
		if kind == "full" then
			full += 1
		else
			delta += 1
		end
	end)
end
local started = os.clock()
repeat
	local dt = run.PreRender:Wait()
	table.insert(frames, dt * 1000)
	if dt > 1 / 30 then
		slow += 1
	end
until os.clock() - started >= 12
if stream then
	stream:Disconnect()
end
table.sort(frames)
local function at(fraction: number)
	return math.round(frames[math.ceil(#frames * fraction)] * 100) / 100
end
return {
	frames = #frames,
	p50ms = at(0.50),
	p95ms = at(0.95),
	p99ms = at(0.99),
	worstMs = at(1),
	over33ms = slow,
	pingMs = math.round(p:GetNetworkPing() * 1000),
	studioMB = math.round(stats:GetTotalMemoryUsageMb()),
	view = tostring(assert(workspace.CurrentCamera, "Camera").ViewportSize),
	cut = (tonumber(p:GetAttribute("SnowCut")) or 0) - cut,
	snowPayloadBytes = bytes,
	full = full,
	delta = delta,
}
