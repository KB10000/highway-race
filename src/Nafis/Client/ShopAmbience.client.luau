--!strict
-- Tuning shop ambience (overnight plan B9). When the warehouse is placed (Server/
-- TuningShopBuilding -> workspace.TuningShop), a looping workshop bed plays at its centre
-- and, while the camera is near, random tool one-shots (impact wrench, ratchet, clank, air
-- hiss) pop off around the bays. Own ElevenLabs takes (flow "Highway Race - Roof gun SFX",
-- shop nodes; raw files in audio-raw/elevenlabs/shop). Plays through the Effects volume.

local SoundService = game:GetService("SoundService")

local NEAR = 260 -- studs: one-shots only while the camera is this close
local BED = { "rbxassetid://128544242518759" }
local TOOLS = {
	"rbxassetid://84425794402861", -- impact wrench
	"rbxassetid://124558192660032",
	"rbxassetid://102920725581469", -- ratchet
	"rbxassetid://79997238975409",
	"rbxassetid://79255787347543", -- clank
	"rbxassetid://137601424962005", -- air hiss
	"rbxassetid://83223424100868",
}

local function effectsGroup(): SoundGroup?
	-- Settings > Environment slider (background sound).
	local master = SoundService:FindFirstChild("HighwayAudio")
	if not master then
		master = Instance.new("SoundGroup")
		master.Name = "HighwayAudio"
		master.Parent = SoundService
	end
	local group = master:FindFirstChild("Environment")
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = "Environment"
		group.Parent = master
	end
	return if group:IsA("SoundGroup") then group else nil
end

local function makeSound(id: string, parent: Instance, volume: number, maxDistance: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 20
	sound.RollOffMaxDistance = maxDistance
	sound.SoundGroup = effectsGroup()
	sound.Parent = parent
	return sound
end

local function ready(ids: { string }): boolean
	return #ids > 0 and string.find(ids[1], "rbxassetid://", 1, true) == 1
end

local shop = workspace:WaitForChild("TuningShop", math.huge) :: Instance
local centreCf: CFrame, size: Vector3
if shop:IsA("Model") then
	centreCf, size = shop:GetBoundingBox()
else
	local model = Instance.new("Model")
	for _, child in shop:GetChildren() do
		if child:IsA("BasePart") or child:IsA("Model") then
			child:Clone().Parent = model
		end
	end
	centreCf, size = model:GetBoundingBox()
	model:Destroy()
end
local floorY = centreCf.Position.Y - size.Y / 2

local anchor = Instance.new("Attachment")
anchor.Name = "ShopAmbience"
anchor.WorldPosition = Vector3.new(centreCf.Position.X, floorY + 6, centreCf.Position.Z)
anchor.Parent = workspace.Terrain

if ready(BED) then
	local bed = makeSound(BED[math.random(1, #BED)], anchor, 0.55, 180)
	bed.Looped = true
	bed:Play()
end

if ready(TOOLS) then
	task.spawn(function()
		while true do
			task.wait(2.5 + math.random() * 4)
			local camera = workspace.CurrentCamera
			if camera and (camera.CFrame.Position - anchor.WorldPosition).Magnitude < NEAR then
				local spot = Instance.new("Attachment")
				spot.WorldPosition = anchor.WorldPosition
					+ Vector3.new((math.random() - 0.5) * size.X * 0.7, 0, (math.random() - 0.5) * size.Z * 0.7)
				spot.Parent = workspace.Terrain
				local tool = makeSound(TOOLS[math.random(1, #TOOLS)], spot, 0.5 + math.random() * 0.3, 120)
				tool.PlaybackSpeed = 0.95 + math.random() * 0.1
				tool.Ended:Once(function()
					spot:Destroy()
				end)
				tool:Play()
				task.delay(5, function()
					if spot.Parent then
						spot:Destroy()
					end
				end)
			end
		end
	end)
end
