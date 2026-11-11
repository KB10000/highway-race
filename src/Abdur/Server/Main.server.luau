--!strict
-- Bootstraps Abdur's server systems.

local Police = require(script.Parent.Police)
local Scoring = require(script.Parent.Scoring)
local Progression = require(script.Parent.Progression)

Scoring.Start()
Police.Start()
Progression.Start() -- after Police and Scoring (listens to their signals)
