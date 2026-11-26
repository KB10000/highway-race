--!strict
-- Rebindable action keys, shared by the car controller (Nafis) and the settings
-- menu (Abdur) so both agree on the action list, the default keys, and which
-- keys are off-limits. Driving itself (W/A/S/D + arrows) always stays fixed so a
-- bad rebind can never leave a player unable to steer.

local Keybinds = {}

export type Action = "Nitro" | "Drift" | "Handbrake" | "ShiftUp" | "ShiftDown" | "ToggleMode" | "Engine"

Keybinds.Actions = { "Nitro", "Drift", "Handbrake", "ShiftUp", "ShiftDown", "ToggleMode", "Engine" } :: { Action }

Keybinds.Labels = {
	Nitro = "Nitro boost",
	Drift = "Drift",
	Handbrake = "Handbrake",
	ShiftUp = "Shift up (manual)",
	ShiftDown = "Shift down (manual)",
	ToggleMode = "Camera / gearbox toggle",
	Engine = "Engine on / off",
} :: { [Action]: string }

Keybinds.Defaults = {
	Nitro = "N",
	Drift = "LeftShift",
	Handbrake = "Space",
	ShiftUp = "E",
	ShiftDown = "Q",
	ToggleMode = "V",
	Engine = "I", -- ignition (E is shift up and the "Get in" prompt)
} :: { [Action]: string }

-- Driving keys that stay fixed; never valid as a rebind target.
local RESERVED = {
	W = true,
	A = true,
	S = true,
	D = true,
	Up = true,
	Down = true,
	Left = true,
	Right = true,
	Escape = true, -- cancels a rebind capture instead of binding to it
}

-- True for any real Enum.KeyCode name that isn't reserved for driving.
function Keybinds.IsValidKeyName(name: unknown): boolean
	return typeof(name) == "string" and (Enum.KeyCode :: any)[name] ~= nil and not RESERVED[name :: string]
end

-- A full, validated keybind table built from the defaults plus any valid override
-- in `saved` (ignores unknown actions and invalid/reserved key names).
function Keybinds.Resolve(saved: { [string]: any }?): { [Action]: string }
	local resolved = table.clone(Keybinds.Defaults)
	if typeof(saved) == "table" then
		for _, action in Keybinds.Actions do
			local value = saved[action]
			if Keybinds.IsValidKeyName(value) then
				resolved[action] = value :: string
			end
		end
	end
	return resolved
end

return Keybinds
