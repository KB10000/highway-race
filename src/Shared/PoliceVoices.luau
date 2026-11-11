--!strict
-- Recorded police voice lines (ElevenLabs, generated for this game and uploaded by Nafis
-- as private audio, 2026-11-11). Keyed by the exact line text Abdur's police code says,
-- so Megaphone can play the clip when there is one and fall back to TTS when not.
--   Megaphone lines: gruff officer, cheap-megaphone filter + street reverb (4-7 s).
--   Dispatch lines: calm dispatcher, old police-radio filter (2.5-4.5 s).
--
--   local PoliceVoices = require(ReplicatedStorage.Shared.PoliceVoices)
--   local id = PoliceVoices.Lines[text] -- nil = no clip, use TTS

local PoliceVoices = {}

PoliceVoices.Lines = {
	-- Megaphone (from the cruisers / helicopter / tank)
	["Driver, pull over to the right shoulder now!"] = "rbxassetid://70592925737469",
	["Driver, kill the engine and step out of the vehicle!"] = "rbxassetid://77264284137797",
	["Ease off the gas and pull over, now!"] = "rbxassetid://113210979032056",
	["Pull over now, you're putting lives in danger!"] = "rbxassetid://75845757725837",
	["Pull over or we will stop you!"] = "rbxassetid://111023250097677",
	["Reduce your speed and pull over to the shoulder!"] = "rbxassetid://71238496934247",
	["Stop the vehicle. Pull over immediately!"] = "rbxassetid://118787239942694",
	["This is the police. Pull over and stop your vehicle!"] = "rbxassetid://111968217275830",
	["Turn off the vehicle and put your hands out the window!"] = "rbxassetid://92111381716053",
	["You are not getting away. Pull over!"] = "rbxassetid://86991058415247",
	["We are taking the vehicle down!"] = "rbxassetid://115656686205684",
	["Air unit overhead. We have eyes on you!"] = "rbxassetid://85367754280400",
	["Air one has the suspect in the light!"] = "rbxassetid://130881723868842",
	["Tank in position. Firing on the suspect vehicle!"] = "rbxassetid://92440610869467",
	["This is no longer a police matter. The army is taking over!"] = "rbxassetid://128455494762632",
	-- Dispatch radio
	["Suspect vehicle is weaving through traffic at high speed!"] = "rbxassetid://95871351491128",
	["Suspect is threading through traffic, near collisions reported!"] = "rbxassetid://97256310384588",
	["Multiple near misses, all units use caution!"] = "rbxassetid://122062078163222",
	["Suspect is sliding the vehicle sideways through traffic!"] = "rbxassetid://89448540231589",
	["Be advised, suspect vehicle is leaking smoke, it can't last long!"] = "rbxassetid://88341756280265",
	["Requesting backup, suspect is not stopping!"] = "rbxassetid://95043878577848",
	["Unit moving in for a PIT, brace!"] = "rbxassetid://116052551499617",
	["We've lost visual on the suspect, check the side streets!"] = "rbxassetid://112035745247706",
	["No eyes on the suspect, units search the area!"] = "rbxassetid://92627972103758",
	["Be advised, roads are wet out there, watch your speed!"] = "rbxassetid://76814095075415",
	["Tactical units deployed, all cars clear the way for SWAT!"] = "rbxassetid://137217001173290",
} :: { [string]: string }

return PoliceVoices
