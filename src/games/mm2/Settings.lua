local C={FlingHorizontalLimit=52,FlingUpwardLimit=78,FlingAngularLimit=18,FlySpeed=36,FlyTimeout=15,FlyStallSeconds=1.35,FlyProgress=.55,FlyArrivalRadius=.65,FlyArrivalWait=.65,FlyAltitudeTolerance=1.25,FlyRouteMargin=1.5,CollectRadius=1.1,RetargetRadius=24,RetargetInterval=.10,RetargetCooldown=.35,WaypointRadius=1.2,SteerRate=22,StuckSeconds=2.6,MoveThreshold=.65,RecoverySeconds=2.4,RecoveryJumpLimit=2,JumpCooldown=.95,TargetTimeout=30,SurvivalTimeout=20,PathInterval=.25,PathComputeTimeout=3,PickupWait=.65,FailedCoinTTL=20,FailedPointTTL=20,MaxAttempts=5,MaxDistance=165,ScanRadius=75,ScanSpacing=14,ScanLimit=110,DangerRadius=14,KnifeRadius=45,ThreatClearance=28,EvadeRadius=28,EvadeExitRadius=35,MapGrace=2.5}
local B={Alive=true,Enabled=false,AutoVote=false,MultiVote=false,PreferredMaps="",KnownMaps={},MapCatalogRevision=0,VoteBusy=false,VoteStatus="Waiting for voting",VoteOptions={},MovementMode="WALK",Flight=nil,ShowPath=true,GunESP=false,AutoGrabGun=false,RoleESP=false,ShowNames=true,ShowHighlights=true,AvoidMurderer=true,StartupSafety=true,AvoidWhitelist=true,ProtectedPlayers={},AvoidRadius=18,AutoResetFull=false,AutoResetEnd=false,ResetTimerStatus="Timer not detected",EquipFull=true,LowPerformance=false,ManualNoclip=false,NoclipKey="E",PreviewKey="X",WalkOverride=false,JumpOverride=false,WalkSpeed=16,JumpPower=50,AimEnabled=false,AimKey="Q",AimStatus="Ready",CrosshairEnabled=false,CrosshairMode="Center",CrosshairColor="White",CrosshairSize=8,CrosshairGap=4,FovOverride=false,CombatFov=70,ToggleKey="RightShift",FloatX=.95,FloatY=.5,HudEnabled=true,HudX=.78,HudY=.06,HudW=248,HudH=205,AntiAFK=true,AntiFling=true,LastFlingLog=-math.huge,AfkPulses=0,AfkLastAttempt=-math.huge,AfkError=nil,Mode="IDLE",Status="Ready",Serial=0,Map=nil,Coins=nil,Round=false,MissingAt=nil,Full=false,Count=nil,BagInfo="Unknown",BadCoins={},BadPoints={},Points={},Scanned=nil,Scanning=false,ScanSerial=0,LastPath=0,PathBusy=false,Desired=Vector3.zero,Moving=false,LastDangerCheck=0,Danger=nil,LastDangerChange=0,Logs={},Connections={},Stats={Routes=0,Rejected=0,Reached=0,Lost=0,Stuck=0,Repath=0,Survival=0,Resets=0},Gui=nil,Visuals=nil}
G.DriftFarm=B;G.FisherCandyFarm=B
local fname="Drift/Movement_V@DRIFT_CODE@_"..os.time()..".txt"
if type(makefolder)=="function" then pcall(function() if type(isfolder)~="function" or not isfolder("Drift") then makefolder("Drift") end end) end
-- Per-account preferences. Collection always starts disabled.
local HttpService=game:GetService("HttpService")
local configPath="Drift/Settings_"..tostring(P.UserId)..".json"
-- Seed only map names confirmed in the in-game vote displays.
for _,name in ipairs({"Office 3","Train Station","Police Station","Snowball Fight!","Ice Castle","Ski Village"}) do B.KnownMaps[name:lower()]=name end
local function knownMapList()
 local list={}
 for _,name in pairs(B.KnownMaps) do table.insert(list,name) end
 table.sort(list,function(a,b) return a:lower()<b:lower() end)
 return list
end
-- Farming method registry. Persist stable IDs; the legacy TELEPORT value remains
-- an alias for the previous Flight preference, not the newly selectable mode.
B.Methods={{"WALK","Legit"},{"SMART","Smart Walk"},{"FLY","Flight"},{"INSTANT","Teleport"}}
function B.NormalizeMovementMode(value)
 for _,entry in ipairs(B.Methods) do if entry[1]==value then return value end end
 if value=="TWEEN" or value=="GLIDE" or value=="FLOAT" or value=="CURVE" or value=="TELEPORT" then return "FLY" end
 if value=="HYBRID" then return "SMART" end
 return "WALK"
end
B.TargetMethods={{"Nearest","Nearest"},{"Random","Random"},{"Planned","Planned Route"},{"Adaptive","Adaptive"}}
B.TargetMode="Nearest";B.CollectionDelay=0;B.TeleportDelay=0;B.HeightOffset=.5;B.RecoverStuck=true
-- Minimum interval between farming teleport commands; independent of pickup delay.
function B.TeleportWait(now)
 if B.MovementMode~="INSTANT" or not B.LastFarmTeleportAt then return 0 end
 return math.max(0,B.TeleportDelay-(now-B.LastFarmTeleportAt))
end
function B.IsAirMode(value) return value=="FLY" or value=="INSTANT" end
function B.MethodLabel(value)
 for _,entry in ipairs(B.Methods) do if entry[1]==value then return entry[2] end end
 return "Legit"
end
function B.TargetLabel(value)
 for _,entry in ipairs(B.TargetMethods) do if entry[1]==value then return entry[2] end end
 return "Nearest"
end
