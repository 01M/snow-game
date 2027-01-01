--!strict
-- Клиент сообщает ShovelChunksClient о двух фазах взмаха каждой видимой лопаты.
-- Impact — вход лезвия, Throw — бросок. Срез снега по-прежнему определяет сервер.
local ShovelSwing = {}

local impactEvent = Instance.new("BindableEvent")
local throwEvent = Instance.new("BindableEvent")

ShovelSwing.Impact = impactEvent.Event
ShovelSwing.Throw = throwEvent.Event

function ShovelSwing.fireImpact(owner: Player)
	impactEvent:Fire(owner)
end

function ShovelSwing.fireThrow(owner: Player)
	throwEvent:Fire(owner)
end

return ShovelSwing
