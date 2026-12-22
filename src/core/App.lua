local G = getgenv()
-- Direct launch dismisses an open migration notice unless it is already launching this release.
if type(G.DriftMigrationNoticeCleanup)=="function" then pcall(G.DriftMigrationNoticeCleanup,true) end
-- The integrated noclip replaces the standalone FisherNoclipMini controller (credit @ItzOnlyFisher).
if type(G.FisherNoclipMiniCleanup)=="function" then pcall(G.FisherNoclipMiniCleanup) end
if G.DriftFarm and type(G.DriftFarm.Destroy)=="function" then pcall(function() G.DriftFarm:Destroy() end) end
-- Compatibility with a session running the previous release.
if G.FisherCandyFarm and type(G.FisherCandyFarm.Destroy)=="function" then pcall(function() G.FisherCandyFarm:Destroy() end) end
local Players=game:GetService("Players")
local RS=game:GetService("RunService")
local WS=game:GetService("Workspace")
local PF=game:GetService("PathfindingService")
local UIS=game:GetService("UserInputService")
local CAS=game:GetService("ContextActionService")
local P=Players.LocalPlayer
local PG=P:WaitForChild("PlayerGui")
