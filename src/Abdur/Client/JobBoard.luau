--!strict
-- The sign over a mission's van (Client/Quests/QuestClient; the van itself is Server/Quests/QuestVan).

local UiKit = require(script.Parent.UiKit)

local JobBoard = {}

function JobBoard.VanSign(at: Vector3, label: string): BasePart
	local base = Instance.new("Part")
	base.Name = "VanSign"
	base.Anchored, base.CanCollide, base.CanTouch, base.CanQuery = true, false, false, false
	base.Transparency = 1
	base.Size = Vector3.one
	base.Position = at + Vector3.new(0, 5, 0)
	local tag = Instance.new("BillboardGui")
	tag.Name = "Label"
	tag.Size = UDim2.fromOffset(150, 34)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 10, 0)
	tag.AlwaysOnTop = true
	tag.MaxDistance = 600
	tag.LightInfluence = 0
	local text = UiKit.Text({
		Size = UDim2.fromScale(1, 1),
		Text = label,
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = UiKit.BoldFont,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.2,
		Parent = tag,
	})
	text.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	tag.Parent = base
	return base
end

return JobBoard
