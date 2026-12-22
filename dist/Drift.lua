-- Drift V2.7.6 | Christmas SnowToken detector | Target search and Fisher Yeet integration
-- Full standalone replacement. Starts OFF.
-- Only run in the official MM2 main place, including its private servers.
-- Only the MM2 adapter is registered in this release.
do
 local adapters={[142823291]="mm2"}
 if adapters[game.PlaceId]~="mm2" then
  warn(("[Drift] Unsupported place: %s. Murder Mystery 2 only."):format(tostring(game.PlaceId)))
  return
 end
end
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
local C={FlingHorizontalLimit=52,FlingUpwardLimit=78,FlingAngularLimit=18,FlySpeed=36,FlyTimeout=15,FlyStallSeconds=1.35,FlyProgress=.55,FlyArrivalRadius=.65,FlyArrivalWait=.65,FlyAltitudeTolerance=1.25,FlyRouteMargin=1.5,CollectRadius=1.1,RetargetRadius=24,RetargetInterval=.10,RetargetCooldown=.35,WaypointRadius=1.2,SteerRate=22,StuckSeconds=2.6,MoveThreshold=.65,RecoverySeconds=2.4,RecoveryJumpLimit=2,JumpCooldown=.95,TargetTimeout=30,SurvivalTimeout=20,PathInterval=.25,PathComputeTimeout=3,PickupWait=.65,FailedCoinTTL=20,FailedPointTTL=20,MaxAttempts=5,MaxDistance=165,ScanRadius=75,ScanSpacing=14,ScanLimit=110,DangerRadius=14,KnifeRadius=45,ThreatClearance=28,EvadeRadius=28,EvadeExitRadius=35,MapGrace=2.5}
local B={Alive=true,Enabled=false,AutoVote=false,MultiVote=false,PreferredMaps="",KnownMaps={},MapCatalogRevision=0,VoteBusy=false,VoteStatus="Waiting for voting",VoteOptions={},MovementMode="WALK",Flight=nil,ShowPath=true,GunESP=false,AutoGrabGun=false,RoleESP=false,ShowNames=true,ShowHighlights=true,AvoidMurderer=true,StartupSafety=true,AvoidWhitelist=true,ProtectedPlayers={},AvoidRadius=18,AutoResetFull=false,AutoResetEnd=false,ResetTimerStatus="Timer not detected",EquipFull=true,LowPerformance=false,ManualNoclip=false,NoclipKey="E",PreviewKey="X",WalkOverride=false,JumpOverride=false,WalkSpeed=16,JumpPower=50,AimEnabled=false,AimKey="Q",AimStatus="Ready",CrosshairEnabled=false,CrosshairMode="Center",CrosshairColor="White",CrosshairSize=8,CrosshairGap=4,FovOverride=false,CombatFov=70,ToggleKey="RightShift",FloatX=.95,FloatY=.5,HudEnabled=true,HudX=.78,HudY=.06,HudW=248,HudH=205,AntiAFK=true,AntiFling=true,LastFlingLog=-math.huge,AfkPulses=0,AfkLastAttempt=-math.huge,AfkError=nil,Mode="IDLE",Status="Ready",Serial=0,Map=nil,Coins=nil,Round=false,MissingAt=nil,Full=false,Count=nil,BagInfo="Unknown",BadCoins={},BadPoints={},Points={},Scanned=nil,Scanning=false,ScanSerial=0,LastPath=0,PathBusy=false,Desired=Vector3.zero,Moving=false,LastDangerCheck=0,Danger=nil,LastDangerChange=0,Logs={},Connections={},Stats={Routes=0,Rejected=0,Reached=0,Lost=0,Stuck=0,Repath=0,Survival=0,Resets=0},Gui=nil,Visuals=nil}
G.DriftFarm=B;G.FisherCandyFarm=B
local fname="Drift/Movement_V276_"..os.time()..".txt"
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
local settingsKeys={"AutoVote","MultiVote","ShowPath","GunESP","AutoGrabGun","RoleESP","ShowNames","ShowHighlights","AvoidMurderer","EquipFull","LowPerformance","AntiAFK","AntiFling","WalkOverride","JumpOverride","CrosshairEnabled","FovOverride","AimEnabled","HudEnabled","AvoidWhitelist","AutoResetFull","AutoResetEnd","StartupSafety","RecoverStuck"}
local function loadSettings()
 if type(readfile)~="function" then return end
 local ok,data=pcall(function()
  if type(isfile)=="function" and not isfile(configPath) then return nil end
  return HttpService:JSONDecode(readfile(configPath))
 end)
 if not ok or type(data)~="table" then return end
 for _,key in ipairs(settingsKeys) do if type(data[key])=="boolean" then B[key]=data[key] end end
 B.MovementMode=B.NormalizeMovementMode(data.MovementMode)
 for _,entry in ipairs(B.TargetMethods) do if data.TargetMode==entry[1] then B.TargetMode=entry[1];break end end
 if type(data.FarmWalkSpeed)=="number" then B.FarmWalkSpeed=math.clamp(math.floor(data.FarmWalkSpeed+.5),8,80) end
 if type(data.CollectionDelay)=="number" then B.CollectionDelay=math.clamp(data.CollectionDelay,0,3) end
 if type(data.TeleportDelay)=="number" then B.TeleportDelay=math.clamp(data.TeleportDelay,0,10) end
 if type(data.SearchRadius)=="number" then C.MaxDistance=math.clamp(data.SearchRadius,20,300) end
 if type(data.HeightOffset)=="number" then B.HeightOffset=math.clamp(data.HeightOffset,-.75,1.5) end
 if type(data.TargetTimeout)=="number" then B.CustomTimeout=math.clamp(data.TargetTimeout,5,60);C.TargetTimeout=B.CustomTimeout;C.FlyTimeout=B.CustomTimeout end
 if type(data.FlySpeed)=="number" then C.FlySpeed=math.clamp(data.FlySpeed,12,60) end
 if type(data.ToggleKey)=="string" then
  local valid,key=pcall(function() return Enum.KeyCode[data.ToggleKey] end)
  if valid and key and key~=Enum.KeyCode.Unknown and key~=Enum.KeyCode.Escape then B.ToggleKey=data.ToggleKey end
 end
 if type(data.NoclipKey)=="string" then
  local valid,key=pcall(function() return Enum.KeyCode[data.NoclipKey] end)
  if valid and key and key~=Enum.KeyCode.Unknown and key~=Enum.KeyCode.Escape and data.NoclipKey~=B.ToggleKey then B.NoclipKey=data.NoclipKey end
 end
 if type(data.WalkSpeed)=="number" then B.WalkSpeed=math.floor(math.clamp(data.WalkSpeed,8,80)+.5) end
 if data.CrosshairMode=="Center" or data.CrosshairMode=="Cursor" then B.CrosshairMode=data.CrosshairMode end
 if type(data.CrosshairColor)=="string" and ({White=true,Green=true,Cyan=true,Red=true,Yellow=true})[data.CrosshairColor] then B.CrosshairColor=data.CrosshairColor end
 if type(data.CrosshairSize)=="number" then B.CrosshairSize=math.floor(math.clamp(data.CrosshairSize,3,20)+.5) end
 if type(data.CrosshairGap)=="number" then B.CrosshairGap=math.floor(math.clamp(data.CrosshairGap,0,15)+.5) end
 if type(data.CombatFov)=="number" then B.CombatFov=math.floor(math.clamp(data.CombatFov,50,100)+.5) end
 if type(data.PreferredMaps)=="string" then B.PreferredMaps=data.PreferredMaps:sub(1,250) end
 if type(data.KnownMaps)=="table" then
  for i,name in ipairs(data.KnownMaps) do if i<=200 and type(name)=="string" and #name>0 and #name<=80 then B.KnownMaps[name:lower()]=name end end
 end
 if type(data.JumpPower)=="number" then B.JumpPower=math.floor(math.clamp(data.JumpPower,0,150)+.5) end
 if type(data.FloatX)=="number" then B.FloatX=math.clamp(data.FloatX,0,1) end
 if type(data.FloatY)=="number" then B.FloatY=math.clamp(data.FloatY,0,1) end
 if type(data.AvoidRadius)=="number" then B.AvoidRadius=math.floor(math.clamp(data.AvoidRadius,8,40)+.5) end
 if type(data.ProtectedPlayers)=="table" then
  local count=0
  for id,name in pairs(data.ProtectedPlayers) do
   if count<200 and type(id)=="string" and id:match("^%d+$") and type(name)=="string" and #name<=40 and id~=tostring(P.UserId) then B.ProtectedPlayers[id]=name;count+=1 end
  end
 end
 if type(data.HudX)=="number" then B.HudX=math.clamp(data.HudX,0,1) end
 if type(data.HudY)=="number" then B.HudY=math.clamp(data.HudY,0,1) end
 if type(data.HudW)=="number" then B.HudW=math.clamp(data.HudW,190,520) end
 if type(data.HudH)=="number" then B.HudH=math.clamp(data.HudH,165,420) end
 if B.NoclipKey==B.ToggleKey then B.NoclipKey=B.ToggleKey=="E" and "N" or "E" end
 if type(data.PreviewKey)=="string" then
  local valid,key=pcall(function() return Enum.KeyCode[data.PreviewKey] end)
  if valid and key and key~=Enum.KeyCode.Unknown and key~=Enum.KeyCode.Escape and data.PreviewKey~=B.ToggleKey and data.PreviewKey~=B.NoclipKey and not ({W=true,A=true,S=true,D=true,Space=true,LeftControl=true,RightControl=true})[data.PreviewKey] then B.PreviewKey=data.PreviewKey end
 end
 if B.PreviewKey==B.ToggleKey or B.PreviewKey==B.NoclipKey then
  for _,key in ipairs({"X","G","V"}) do if key~=B.ToggleKey and key~=B.NoclipKey then B.PreviewKey=key;break end end
 end
 local function validAimKey(name)
  if type(name)~="string" or name==B.ToggleKey or name==B.NoclipKey or name==B.PreviewKey or ({W=true,A=true,S=true,D=true,Space=true,LeftControl=true,RightControl=true,Escape=true,Unknown=true})[name] then return false end
  local ok,key=pcall(function() return Enum.KeyCode[name] end)
  return ok and key~=nil
 end
 if validAimKey(data.AimKey) then B.AimKey=data.AimKey
 elseif not validAimKey(B.AimKey) then
  for _,name in ipairs({"Q","T","Y","F","H"}) do if validAimKey(name) then B.AimKey=name;break end end
 end
end
local function saveSettings()
 if type(writefile)~="function" then return false end
 local data={MovementMode=B.MovementMode,TargetMode=B.TargetMode,FarmWalkSpeed=B.FarmWalkSpeed,CollectionDelay=B.CollectionDelay,TeleportDelay=B.TeleportDelay,SearchRadius=C.MaxDistance,HeightOffset=B.HeightOffset,TargetTimeout=B.CustomTimeout,FlySpeed=C.FlySpeed,ToggleKey=B.ToggleKey,NoclipKey=B.NoclipKey,PreviewKey=B.PreviewKey,AimKey=B.AimKey,WalkSpeed=B.WalkSpeed,JumpPower=B.JumpPower,CrosshairMode=B.CrosshairMode,CrosshairColor=B.CrosshairColor,CrosshairSize=B.CrosshairSize,CrosshairGap=B.CrosshairGap,CombatFov=B.CombatFov,PreferredMaps=B.PreferredMaps,KnownMaps=knownMapList(),FloatX=B.FloatX,FloatY=B.FloatY,HudX=B.HudX,HudY=B.HudY,HudW=B.HudW,HudH=B.HudH,AvoidRadius=B.AvoidRadius,ProtectedPlayers=B.ProtectedPlayers}
 for _,key in ipairs(settingsKeys) do data[key]=B[key] end
 return pcall(function() writefile(configPath,HttpService:JSONEncode(data)) end)
end
loadSettings()
if B.MultiVote then B.AutoVote=true end
local function log(tag,info)
 local s=("[%.2f] %s %s"):format(os.clock(),tag,tostring(info or ""))
 table.insert(B.Logs,s)
 if #B.Logs>6000 then table.remove(B.Logs,1) end
 if tag=="ERROR" or tag=="MODE_CHANGE" or tag=="BAG_FULL" or tag=="AFK_PULSE" or tag=="AFK_ERROR" or tag=="STARTUP_STATE" then print("[Drift V2.7.6]",s) end
end
local function save()
 if type(writefile)=="function" then pcall(function() writefile(fname,table.concat(B.Logs,"\n")) end) end
end
-- Idle handling is independent of the round and collection state.
local virtualUser
local gotVirtualUser,service=pcall(function() return game:GetService("VirtualUser") end)
if gotVirtualUser then virtualUser=service else B.AfkError=tostring(service);log("AFK_ERROR",B.AfkError) end
local function idlePulse(idleSeconds,source)
 if not B.Alive or not B.AntiAFK or os.clock()-B.AfkLastAttempt<45 then return end
 B.AfkLastAttempt=os.clock()
 if not virtualUser then
  B.AfkError="VirtualUser unavailable";log("AFK_ERROR",B.AfkError);return
 end
 local ok,err=pcall(function()
  pcall(function() virtualUser:CaptureController() end)
  virtualUser:ClickButton2(Vector2.new(0,0))
 end)
 if ok then
  B.AfkPulses+=1;B.AfkError=nil
  log("AFK_PULSE",("%s; idle %.0fs; call %d"):format(source or "Idled",tonumber(idleSeconds) or 0,B.AfkPulses))
 else
  B.AfkError=tostring(err);log("AFK_ERROR",B.AfkError)
 end
end
table.insert(B.Connections,P.Idled:Connect(idlePulse))
-- Keep an independent maintenance check in case the Idled signal is delayed.
task.spawn(function()
 local nextCheck=os.clock()+240
 while B.Alive do
  if B.AntiAFK and os.clock()>=nextCheck then
   idlePulse(0,"Maintenance")
   nextCheck=os.clock()+(B.AfkError and 60 or 240)
  end
  task.wait(5)
 end
end)
local function character()
 local ch=P.Character
 if not ch then return end
 local h=ch:FindFirstChildOfClass("Humanoid")
 local r=ch:FindFirstChild("HumanoidRootPart")
 if h and r and h.Health>0 then return h,r,ch end
end
-- Optional local humanoid property overrides, preserving original values.
local movementOriginals
local function restorePlayerOverrides()
 local state=movementOriginals
 movementOriginals=nil
 if not state or not state.Humanoid.Parent then return end
 local h=state.Humanoid
 if state.Walk~=nil then pcall(function() h.WalkSpeed=state.Walk end) end
 if state.Jump then pcall(function()
  h.JumpHeight=state.Jump.Height;h.JumpPower=state.Jump.Power;h.UseJumpPower=state.Jump.UsePower
 end) end
end
local function updatePlayerOverrides()
 local h=character()
 if movementOriginals and movementOriginals.Humanoid~=h then restorePlayerOverrides() end
 if not h then return end
 if not movementOriginals then movementOriginals={Humanoid=h} end
 local state=movementOriginals
 local farmSpeed=B.Enabled and B.Mode=="COLLECT" and (not B.IsAirMode(B.MovementMode) or (B.MovementMode=="HYBRID" and not B.Flight)) and B.FarmWalkSpeed
 local desiredWalk=farmSpeed or (B.WalkOverride and B.WalkSpeed)
 if desiredWalk then
  if state.Walk==nil then state.Walk=h.WalkSpeed end
  if h.WalkSpeed~=desiredWalk then h.WalkSpeed=desiredWalk end
 elseif state.Walk~=nil then h.WalkSpeed=state.Walk;state.Walk=nil end
 if B.JumpOverride then
  if not state.Jump then state.Jump={Height=h.JumpHeight,Power=h.JumpPower,UsePower=h.UseJumpPower} end
  h.UseJumpPower=true
  if h.JumpPower~=B.JumpPower then h.JumpPower=B.JumpPower end
 elseif state.Jump then
  h.JumpHeight=state.Jump.Height;h.JumpPower=state.Jump.Power;h.UseJumpPower=state.Jump.UsePower;state.Jump=nil
 end
end
task.spawn(function()
 while B.Alive do updatePlayerOverrides();task.wait(.2) end
end)
-- Local-only knockback mitigation. Never changes other players or health.
do
 local safe=nil
 local function deliberateMove()
  return B.Flight or B.Preview or B.LoopTarget or B.VoteBusy or os.clock()<(B.ManualTeleportUntil or 0)
 end
 local function protect(phase)
  if not B.Alive or not B.AntiFling then safe=nil;return end
  local h,root,ch=character()
  if not h or not root or root.Anchored or h.SeatPart then safe=nil;return end
  local now=os.clock()
  if safe and (safe.Root~=root or safe.Serial~=B.Serial) then safe=nil end
  local velocity=root.AssemblyLinearVelocity
  local angular=root.AssemblyAngularVelocity
  local horizontal=Vector3.new(velocity.X,0,velocity.Z).Magnitude
  local jumpSpeed=h.UseJumpPower and h.JumpPower or math.sqrt(math.max(0,2*WS.Gravity*h.JumpHeight))
  -- Respect custom movement settings and normal falling/jumping.
  local horizontalLimit=math.max(C.FlingHorizontalLimit,h.WalkSpeed*1.65+12)
  local upLimit=math.max(C.FlingUpwardLimit,jumpSpeed*1.4+12)
  local excessiveHorizontal=horizontal>horizontalLimit
  local excessiveUp=velocity.Y>upLimit
  local excessiveSpin=angular.Magnitude>C.FlingAngularLimit
  local excessiveDown=velocity.Y<-95 and (excessiveSpin or excessiveHorizontal)
  local deliberate=deliberateMove()
  if deliberate then safe=nil end
  if not (excessiveHorizontal or excessiveUp or excessiveDown or excessiveSpin) then
   if phase=="PRE" and not deliberate then safe={Root=root,Serial=B.Serial,CF=root.CFrame,At=now} end
   return
  end
  local recovered=false
  -- Recover only a recent, local pre-physics position after a strong impulse.
  -- Do not interfere with intentional movement, respawns or ordinary falls.
  if not deliberate and safe and now-safe.At<=.15 and (excessiveHorizontal or excessiveUp or excessiveDown) then
   local delta=root.Position-safe.CF.Position
   local horizontalShift=Vector3.new(delta.X,0,delta.Z).Magnitude
   if horizontalShift>math.max(5,h.WalkSpeed*.15+2) or delta.Y>6 or (excessiveDown and delta.Y<-6) then
    root.CFrame=safe.CF
    recovered=true;safe=nil
   end
  end
  if excessiveHorizontal or excessiveUp or excessiveDown then
   root.AssemblyLinearVelocity=Vector3.new(excessiveHorizontal and 0 or velocity.X,(excessiveUp or excessiveDown) and 0 or velocity.Y,excessiveHorizontal and 0 or velocity.Z)
  end
  if excessiveSpin then root.AssemblyAngularVelocity=Vector3.zero end
  if now-B.LastFlingLog>=.5 then
   B.LastFlingLog=now
   log("ANTI_FLING",("%s horizontal=%.1f upward=%.1f spin=%.1f recovered=%s"):format(phase,horizontal,velocity.Y,angular.Magnitude,tostring(recovered)))
  end
 end
 -- Clamp before physics and again after contact resolution.
 table.insert(B.Connections,RS.PreSimulation:Connect(function() protect("PRE") end))
 table.insert(B.Connections,RS.PostSimulation:Connect(function() protect("POST") end))
end
local function flat(v) return Vector3.new(v.X,0,v.Z) end
local function dist(a,b) return flat(a-b).Magnitude end
local function roleOf(player)
 local role=player and player:GetAttribute("Role")
 return type(role)=="string" and role:lower() or nil
end
local function inRound(player)
 local alive=player and player:GetAttribute("Alive")
 if type(alive)=="boolean" then return alive end
 local role=roleOf(player)
 return role~="dead" and role~="lobby" and role~="spectator"
end
local roundUIActive
local function live(s)
 return B.Alive and B.Enabled and B.Serial==s and B.Round and B.Coins~=nil and not B.RoundOutside and not B.VoteBusy and not B.LoopTarget and not B.Preview and not B.Yeet and os.clock()>=(B.ManualTeleportUntil or 0) and roundUIActive~=nil and roundUIActive()
end
-- Shared collision tracking prevents manual noclip and flight from restoring
-- each other's saved collision states prematurely.
local collisionState
local function restoreCharacterCollisions()
 local state=collisionState;collisionState=nil
 if not state then return end
 if state.Added then state.Added:Disconnect() end
 if state.Removing then state.Removing:Disconnect() end
 for _,watcher in pairs(state.Watchers or {}) do watcher:Disconnect() end
 for part,original in pairs(state.Parts) do
  if part.Parent then pcall(function() part.CanCollide=original end) end
 end
end
local function applyCharacterNoclip(ch)
 if not ch then return end
 if collisionState and collisionState.Character~=ch then restoreCharacterCollisions() end
 if not collisionState then
  local state={Character=ch,Parts={},Watchers={}}
  collisionState=state
  local function track(part)
   if not part:IsA("BasePart") or state.Parts[part]~=nil then return end
   state.Parts[part]=part.CanCollide
   -- Enforce noclip even if the humanoid or another local script re-enables collision.
   state.Watchers[part]=part:GetPropertyChangedSignal("CanCollide"):Connect(function()
    if collisionState==state and part:IsDescendantOf(ch) and part.CanCollide then part.CanCollide=false end
   end)
   part.CanCollide=false
  end
  for _,part in ipairs(ch:GetDescendants()) do track(part) end
  state.Added=ch.DescendantAdded:Connect(track)
  state.Removing=ch.DescendantRemoving:Connect(function(part)
   local watcher=state.Watchers[part]
   if watcher then
    watcher:Disconnect();state.Watchers[part]=nil
    local original=state.Parts[part];state.Parts[part]=nil
    if original~=nil then pcall(function() part.CanCollide=original end) end
   end
  end)
 end
 for part in pairs(collisionState.Parts) do
  if part:IsDescendantOf(ch) and part.CanCollide then part.CanCollide=false end
 end
end
local function setManualNoclip(value)
 if value and B.StopYeet then B.StopYeet("Yeet stopped for noclip",true) end
 B.ManualNoclip=value
 if value then applyCharacterNoclip(P.Character) elseif not B.Flight then restoreCharacterCollisions() end
 log("MANUAL_NOCLIP",value and "ON" or "OFF")
end
local mapFloor
local function restoreFlight()
 local flight=B.Flight;B.Flight=nil;B.FlightExpectedY=nil
 -- If flight stopped over a gap, do not release the character into the void.
 if flight and not B.ManualNoclip and B.Round and B.Map and B.Map==flight.Map and flight.Character==P.Character and flight.Root and flight.Root.Parent and flight.Humanoid and flight.Humanoid.Health>0 and flight.SafeCF and mapFloor and roundUIActive and roundUIActive() then
  pcall(function()
   local current=flight.Root.Position
   local floor=mapFloor(current)
   local clearance=floor and current.Y-floor
   if not clearance or clearance<1.4 or clearance>5.5 then
    local safe=flight.SafeCF.Position
    local safeFloor=mapFloor(safe)
    if safeFloor and safe.Y-safeFloor>=1.4 and safe.Y-safeFloor<=5.5 then
     flight.Root.CFrame=flight.SafeCF
     flight.Root.AssemblyLinearVelocity=Vector3.zero
     flight.Root.AssemblyAngularVelocity=Vector3.zero
     log("FLIGHT_SAFE_LANDING","Released flight on last supported position")
    end
   end
  end)
 end
 if not B.ManualNoclip then restoreCharacterCollisions() end
 if flight and flight.Root and flight.Root.Parent then pcall(function() flight.Root.AssemblyLinearVelocity=Vector3.zero end) end
 if flight and flight.Humanoid and flight.Humanoid.Parent and flight.Humanoid.Health>0 then
  pcall(function()
   if flight.Humanoid:GetState()==Enum.HumanoidStateType.Physics then
    flight.Humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
   end
  end)
 end
end
local function applyFlightCollisions(flight)
 if flight and flight.Character==P.Character then applyCharacterNoclip(flight.Character) end
end
local function enforceNoclip()
 if not B.Alive then return end
 local flight=B.Flight
 if flight and flight.Character==P.Character then
  applyCharacterNoclip(flight.Character)
  if flight.Humanoid and flight.Humanoid.Health>0 and flight.Humanoid:GetState()~=Enum.HumanoidStateType.Physics then
   flight.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
  end
  if flight.Root.Parent then
   flight.Root.AssemblyLinearVelocity=Vector3.zero
   flight.Root.AssemblyAngularVelocity=Vector3.zero
  end
 elseif B.ManualNoclip then applyCharacterNoclip(P.Character)
 elseif collisionState then restoreCharacterCollisions() end
end
table.insert(B.Connections,RS.PreSimulation:Connect(enforceNoclip))
table.insert(B.Connections,RS.Heartbeat:Connect(enforceNoclip))
table.insert(B.Connections,P.CharacterAdded:Connect(function()
 setManualNoclip(false);restoreFlight();restoreCharacterCollisions();restorePlayerOverrides()
 if B.OnFarmRespawn then B.OnFarmRespawn() else B.Serial+=1;B.Moving=false;B.Handoff=nil;B.Desired=Vector3.zero end
end))
local function halt()
 restoreFlight()
 B.Moving=false; B.Desired=Vector3.zero;B.JumpUntil=nil;B.Handoff=nil;B.StartupMoving=false
 local h=character()
 if h then h:Move(Vector3.zero,false) end
end
-- The working test used BindToRenderStep AFTER the default character controller.
-- All steering commands are applied here; navigation only updates B.Desired.
local bindName="DriftSteerV276"
RS:BindToRenderStep(bindName,Enum.RenderPriority.Character.Value+1,function()
 if not B.Alive then return end
 if B.Handoff and (os.clock()>B.Handoff.Expires or B.Serial~=B.Handoff.Serial or not B.Enabled) then halt() end
 local h=character()
 if h then
  if B.Flight or B.Preview or B.Yeet then h:Move(Vector3.zero,false)
  elseif (B.Enabled or B.VoteBusy) and B.Moving and B.Desired.Magnitude>.01 then
   h:Move(B.Desired,false)
   if B.JumpUntil and os.clock()<B.JumpUntil then h.Jump=true end
  elseif B.Moving then
   h:Move(Vector3.zero,false)
  end
 end
end)
local function mode(name,why)
 if B.Mode==name then return end
 B.Serial+=1;halt();B.Mode=name;log("MODE_CHANGE",name.." "..tostring(why))
end
local visuals=Instance.new("Folder");visuals.Name="DriftV276Visuals";visuals.Parent=WS;B.Visuals=visuals
local function clearVisual() visuals:ClearAllChildren() end
local function draw(points,survival)
 clearVisual();if not B.ShowPath or B.LowPerformance then return end
 for i=2,math.min(#points,65) do
  local a=points[i-1].Position+Vector3.new(0,.6,0)
  local b=points[i].Position+Vector3.new(0,.6,0)
  local d=b-a
  if d.Magnitude>.1 then
   local part=Instance.new("Part")
   part.Name="Route";part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.Material=Enum.Material.Neon
   part.Color=survival and Color3.fromRGB(185,95,255) or Color3.fromRGB(35,235,130)
   part.Size=Vector3.new(.13,.13,d.Magnitude);part.CFrame=CFrame.lookAt((a+b)/2,b);part.Parent=visuals
  end
 end
end
-- Only the active Christmas bag is relevant. Hidden labels retain their text.
local function actuallyVisible(obj)
 local node=obj
 while node and node~=PG do
  if node:IsA("GuiObject") and not node.Visible then return false end
  if node:IsA("LayerCollector") and not node.Enabled then return false end
  node=node.Parent
 end
 return node==PG
end
local function snowBag()
 local main=PG:FindFirstChild("MainGUI")
 local gameUI=main and main:FindFirstChild("Game")
 local bags=gameUI and gameUI:FindFirstChild("CoinBags")
 local holder=bags and bags:FindFirstChild("Container")
 return holder and holder:FindFirstChild("SnowToken")
end
roundUIActive=function()
 if not inRound(P) then return false end
 local role=roleOf(P)
 if role=="dead" or role=="lobby" or role=="spectator" then return false end
 local snow=snowBag()
 return snow~=nil and actuallyVisible(snow)
end
local function bag()
 local snow=snowBag()
 if not snow then return false,nil,"SnowToken UI missing" end
 if not actuallyVisible(snow) then return false,nil,"SnowToken UI hidden" end
 local frame=snow:FindFirstChild("CurrencyFrame")
 local icon=frame and frame:FindFirstChild("Icon")
 local counter=icon and icon:FindFirstChild("Coins")
 local count,capacity
 if counter and (counter:IsA("TextLabel") or counter:IsA("TextButton")) then
  local txt=counter.Text:gsub(",","")
  local a,b=txt:match("^%s*(%d+)%s*/%s*(%d+)%s*$")
  if a and b then count,capacity=tonumber(a),tonumber(b)
  else count=tonumber(txt:match("^%s*(%d+)%s*$")) end
 end
 local full=snow:FindFirstChild("Full")
 local labelFull=full and (full:IsA("TextLabel") or full:IsA("TextButton")) and actuallyVisible(full) and full.Text:gsub("%s+",""):lower()=="full!"
 if labelFull then return true,count,"Visible SnowToken Full!",capacity end
 if count~=nil and capacity and capacity>0 and count>=capacity then return true,count,"SnowToken capacity reached",capacity end
 return false,count,count~=nil and "SnowToken Coins" or "SnowToken counter missing",capacity
end
-- Coin_Server may linger briefly after its displayed token is removed.
-- Only apply the visual check to coins whose actual visual has been observed.
local coinVisualHistory=setmetatable({}, {__mode="k"})
local function coinOK(coin,holder)
 if not coin or not holder or not coin:IsA("BasePart") or coin.Name~="Coin_Server" or coin.Parent~=holder or not coin:IsDescendantOf(WS) then return false end
 local visual=coin:FindFirstChild("CoinVisual")
 local history=coinVisualHistory[coin]
 if not visual then return not (history and history.HadVisual) end
 history=history or {};coinVisualHistory[coin]=history;history.HadVisual=true
 local hasDisplay=false;local visible=false
 local function inspect(obj)
  if obj:IsA("BasePart") or obj:IsA("Decal") or obj:IsA("Texture") then
   hasDisplay=true;if obj.Transparency<.98 then visible=true end
  end
 end
 inspect(visual)
 if not visual:IsA("BasePart") then for _,obj in ipairs(visual:GetDescendants()) do inspect(obj) end end
 if visible then history.WasVisible=true end
 if (hasDisplay and not visible) or (history.WasVisible and not hasDisplay) then return false end
 return true
end
local tryHandoff
local function watchCoin(opt,s)
 local coin,holder=opt.Coin,opt.Holder
 local active=true;local connections={}
 local function check()
  if not active or B.Serial~=s or not B.Alive or opt.Invalid then return end
  if not coinOK(coin,holder) then
   opt.Invalid=true
   local ok,continued=pcall(tryHandoff,opt,s)
   if not ok or not continued then log("HANDOFF_MISS",opt.Planning and "Next path still computing" or "Invalidated with no next route");halt() end
   log("TARGET_INVALIDATED","Coin removed or visual hidden")
  end
 end
 local function watch(signal,callback) table.insert(connections,signal:Connect(callback or check)) end
 watch(coin.AncestryChanged)
 watch(coin.ChildRemoved)
 watch(coin.DescendantRemoving,function() task.defer(check) end)
 local tracked={}
 local function track(obj)
  local visual=coin:FindFirstChild("CoinVisual")
  if visual and (obj==visual or obj:IsDescendantOf(visual)) and not tracked[obj] and (obj:IsA("BasePart") or obj:IsA("Decal") or obj:IsA("Texture")) then
   tracked[obj]=true
   watch(obj:GetPropertyChangedSignal("Transparency"))
  end
 end
 watch(coin.DescendantAdded,function(obj) track(obj);task.defer(check) end)
 local visual=coin:FindFirstChild("CoinVisual")
 if visual then
  track(visual)
  for _,obj in ipairs(visual:GetDescendants()) do track(obj) end
 end
 check()
 return function() active=false;for _,connection in ipairs(connections) do connection:Disconnect() end end
end
-- Keep failures scoped to the active token and give repeatedly rejected targets a longer break.
local function deferCoin(coin,reason,base)
 if not coinOK(coin,B.Coins) then return end
 B.CoinFailures=B.CoinFailures or {}
 local failures=(B.CoinFailures[coin] or 0)+1
 B.CoinFailures[coin]=failures
 local delay=math.min(45,(base or 4)*2^math.min(failures-1,3))
 B.BadCoins[coin]=os.clock()+delay
 B.Stats.RetryBackoffs=(B.Stats.RetryBackoffs or 0)+1
 log("COIN_BACKOFF",("%s attempt=%d retry=%.1fs"):format(reason,failures,delay))
end
local function pruneCoins(holder)
 for coin,expiry in pairs(B.BadCoins) do
  if not coinOK(coin,holder) or expiry<=os.clock() then B.BadCoins[coin]=nil end
 end
 for coin in pairs(B.CoinFailures or {}) do
  if not coinOK(coin,holder) then B.CoinFailures[coin]=nil end
 end
end
local function insideMap(map,root)
 if not map or not root or not map:IsDescendantOf(WS) then return false end
 local ok,box,size=pcall(function() return map:GetBoundingBox() end)
 if not ok then return false end
 local p=box:PointToObjectSpace(root.Position)
 return math.abs(p.X)<=size.X/2+6 and math.abs(p.Y)<=size.Y/2+6 and math.abs(p.Z)<=size.Z/2+6
end
local function findMap(root)
 local chosen,holder,best=nil,nil,math.huge
 for _,m in ipairs(WS:GetChildren()) do
  if m:IsA("Model") then
   local co=m:FindFirstChild("CoinContainer")
   if co and co~=B.EndedHolder and insideMap(m,root) then
    local score=0
    for _,coin in ipairs(co:GetChildren()) do
     if coinOK(coin,co) then score=math.min(score==0 and math.huge or score,(coin.Position-root.Position).Magnitude) end
    end
    if not chosen or (score>0 and score<best) then chosen,holder,best=m,co,score end
   end
  end
 end
 return chosen,holder
end
local function resetRound(reason)
 B.Serial+=1;halt();if B.ClearStartupSafety then B.ClearStartupSafety() end;B.Full=false;B.FullCount=nil;B.Count=nil;B.KnownMurderer=nil;B.Danger=nil;B.LastDangerCheck=0;B.Evading=false;B.LastEquipTry=0;B.FlightExpectedY=nil;B.FlightRecoveryUntil=nil;B.LastFlightClearance=nil;B.FlightNoRouteReason=nil;B.PriorityCoin=nil;B.LastSwitch=0;B.BadCoins={};B.CoinFailures={};B.RoundOutside=false;B.BagCapacity=nil;B.LastObservedCount=nil;B.BadPoints={};B.Points={};B.Scanned=nil;B.ScanSerial+=1;B.Scanning=false;clearVisual();B.Stats.Resets+=1
 if B.ResetCountdown then B.ResetCountdown() end
 B.Mode=B.Enabled and "COLLECT" or "IDLE";B.Status="New round";log("ROUND_RESET",reason)
end
-- Latch the finished container until it is removed or a genuine map re-entry
-- occurs. A leftover map model alone must never restart the farm.
local function endRound(reason)
 if not B.Round and not B.Coins then return end
 if B.CancelPreview then B.CancelPreview() end
 if B.StopYeet then B.StopYeet("Round ended",false) end
 B.EndedHolder=B.Coins;B.EndedMap=B.Map;B.EndedLeftMap=false
 B.Round=false;B.Map=nil;B.Coins=nil;B.MissingAt=nil
 if B.ManualNoclip then setManualNoclip(false) end
 resetRound(reason)
 B.Mode="IDLE";B.Status="Waiting for next round"
 log("ROUND_ENDED",reason);save()
end
B.OnFarmRespawn=function()
 if B.Round or B.Coins then endRound("Character respawn")
 else B.Serial+=1;halt();if B.ClearStartupSafety then B.ClearStartupSafety() end end
end
table.insert(B.Connections,P:GetAttributeChangedSignal("Alive"):Connect(function()
 if not inRound(P) then endRound("Alive=false")
 elseif B.Enabled then B.Status="Waiting for map" end
end))
table.insert(B.Connections,P:GetAttributeChangedSignal("Role"):Connect(function()
 local role=roleOf(P)
 if role=="dead" or role=="lobby" or role=="spectator" then endRound("Role="..role)
 elseif B.Enabled and (role=="innocent" or role=="sheriff" or role=="hero" or role=="murderer") then
  log("ROUND_ROLE_ASSIGNED",role.." (role phase, before coin readiness)")
 end
end))
-- These outcome tokens were observed in MM2's normal round-result log output.
-- Require the boolean + role + outcome format, not arbitrary text containing a token.
local resultReasons={MurdererDied=true,MurdererWin=true,MurdererLeft=true}
local resultRoles={innocent=true,sheriff=true,hero=true,murderer=true}
local connected,resultConnection=pcall(function()
 return game:GetService("LogService").MessageOut:Connect(function(message)
  if not B.Alive or not B.Round then return end
  local won,role,reason=tostring(message):match("^%s*(%a+)%s+(%a+)%s+(%a+)")
  if (won=="true" or won=="false") and role and resultRoles[role:lower()] and resultReasons[reason] then
   endRound("Result: "..reason)
  end
 end)
end)
if connected then table.insert(B.Connections,resultConnection) else log("ROUND_MONITOR","Result log unavailable") end
local function lineClear(a,b,holder)
 if math.abs(a.Y-b.Y)>3.5 then return false end
 local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude
 local excludes={P.Character,visuals};if holder then table.insert(excludes,holder) end
 params.FilterDescendantsInstances=excludes
 params.RespectCanCollide=true
 local horizontal=flat(b-a)
 if horizontal.Magnitude<.05 then return true end
 -- Cast at avatar-body height rather than downward into the coin's floor.
 local delta=horizontal
 local side=Vector3.new(-horizontal.Z,0,horizontal.X).Unit
 -- Test the width of the character, not just a single center line.
 for _,x in ipairs({-1.25,0,1.25}) do
  for _,y in ipairs({-.65,.45,1.3}) do
   if WS:Raycast(a+side*x+Vector3.new(0,y,0),delta,params) then return false end
  end
 end
 return true
end
local function direct(a,b)
 return {{Position=a,Action=Enum.PathWaypointAction.Walk},{Position=b,Action=Enum.PathWaypointAction.Walk}}
end
local function route(a,b,s,wideOnly,coin,holder,guard)
 local function valid() return live(s) and (not guard or guard()) and (not coin or coinOK(coin,holder)) end
 while B.PathBusy and valid() do task.wait(.04) end
 if not valid() then return nil,"cancelled" end
 B.PathBusy=true
 local untilTime=B.LastPath+C.PathInterval
 while os.clock()<untilTime and valid() do task.wait(.03) end
 if not valid() then B.PathBusy=false;return nil,"cancelled" end
 B.LastPath=os.clock()
 local points;local timedOut=false
 -- Bound each asynchronous navigation query so a stalled engine request
 -- cannot indefinitely hold the farming worker.
 for _,radius in ipairs(wideOnly and {2.5,2} or {2,1.5}) do
  if not valid() then break end
  local path=PF:CreatePath({AgentRadius=radius,AgentHeight=5,AgentCanJump=true,AgentCanClimb=true,WaypointSpacing=2.5})
  local done=false;local candidate=nil
  local computation=task.spawn(function()
   local ok,result=pcall(function()
    path:ComputeAsync(a,b)
    if path.Status==Enum.PathStatus.Success then return path:GetWaypoints() end
   end)
   if ok then candidate=result end
   done=true
  end)
  local deadline=os.clock()+C.PathComputeTimeout
  while not done and valid() and os.clock()<deadline do task.wait(.05) end
  if not done then
   pcall(task.cancel,computation)
   if valid() then
    B.Stats.PathTimeouts=(B.Stats.PathTimeouts or 0)+1
    log("PATH_TIMEOUT",("radius=%.1f"):format(radius))
    timedOut=true
   end
  end
  pcall(function() path:Destroy() end)
  if timedOut then break end
  if candidate and #candidate>=2 and valid() then
   points=candidate
   if radius<2 then log("PATH_NARROW","Standard route unavailable") end
   break
  end
 end
 B.PathBusy=false
 if not valid() then return nil,"cancelled" end
 if not points then B.Stats.Rejected+=1;return nil,timedOut and "path timeout" or "path failed" end
 local length=0
 for i=2,#points do length+=(points[i].Position-points[i-1].Position).Magnitude end
 local straight=(a-b).Magnitude
 -- Stairs can make a legitimate route substantially longer than its apparent distance.
 if length>math.max(120,straight*6) or length-straight>145 then B.Stats.Rejected+=1;return nil,"detour" end
 return points
end
local function scanMap(root,holder)
 if B.Scanning or B.Scanned==holder then return end
 B.Scanning=true;B.ScanSerial+=1;local id=B.ScanSerial;local origin=root.Position
 task.spawn(function()
  local params=RaycastParams.new();params.FilterType=Enum.RaycastFilterType.Exclude;params.FilterDescendantsInstances={P.Character,holder,visuals};params.IgnoreWater=true
  local points={};local steps=0
  for x=-C.ScanRadius,C.ScanRadius,C.ScanSpacing do
   for z=-C.ScanRadius,C.ScanRadius,C.ScanSpacing do
    if not B.Alive or id~=B.ScanSerial then return end
    local offset=Vector3.new(x,0,z)
    if offset.Magnitude<=C.ScanRadius then
     local hit=WS:Raycast(origin+offset+Vector3.new(0,25,0),Vector3.new(0,-75,0),params)
     if hit and hit.Normal.Y>.65 then table.insert(points,hit.Position+Vector3.new(0,3,0)) end
     steps+=1;if steps%7==0 then task.wait() end
    end
    if #points>=C.ScanLimit then break end
   end
   if #points>=C.ScanLimit then break end
  end
  if id==B.ScanSerial then B.Points=points;B.Scanned=holder;B.Scanning=false;log("MAP_SCANNED",#points) end
 end)
end
-- Identify the murderer only after seeing an equipped knife in the active round.
local function weaponKind(tool)
 if not tool or not tool:IsA("Tool") then return nil end
 local n=tool.Name:lower()
 if n:find("knife",1,true) or n:find("blade",1,true) then return "Knife" end
 if n:find("gun",1,true) or n:find("revolver",1,true) or n:find("pistol",1,true) then return "Gun" end
end
local function danger(root)
 if not B.AvoidMurderer or roleOf(P)=="murderer" then B.Evading=false;return nil end
 local known=B.KnownMurderer
 local function hasKnife(other)
  local ch=other and other.Character
  if not ch then return false end
  for _,tool in ipairs(ch:GetChildren()) do if weaponKind(tool)=="Knife" then return true end end
  return false
 end
 if known and (not known.Parent or not inRound(known) or (roleOf(known)~=nil and roleOf(known)~="murderer" and not hasKnife(known))) then
  B.KnownMurderer=nil;known=nil
 end
 if not known and os.clock()-B.LastDangerCheck>=.12 then
  B.LastDangerCheck=os.clock()
  -- Prefer the confirmed replicated role attribute, even if the knife is holstered.
  for _,other in ipairs(Players:GetPlayers()) do
   if other~=P and inRound(other) and roleOf(other)=="murderer" then
    known=other;B.KnownMurderer=other;log("MURDERER_IDENTIFIED",other.Name.." (Role attribute)");break
   end
  end
  if not known then
   for _,other in ipairs(Players:GetPlayers()) do
    if other~=P and inRound(other) and other.Character then
     for _,tool in ipairs(other.Character:GetChildren()) do
      if weaponKind(tool)=="Knife" then
       known=other;B.KnownMurderer=other;log("MURDERER_SEEN",other.Name.." (weapon fallback)");break
      end
     end
    end
    if known then break end
   end
  end
 end
 local ch=known and known.Character
 local r=ch and ch:FindFirstChild("HumanoidRootPart")
 local h=ch and ch:FindFirstChildOfClass("Humanoid")
 if not r or not h or h.Health<=0 then return nil end
 return {Position=r.Position,Distance=(r.Position-root.Position).Magnitude,Knife=true,Name=known.Name}
end
-- Escape starts immediately on proximity and resumes collection only after separation.
function B.NeedsEvade(root)
 local threat=danger(root)
 if not threat then B.Evading=false;return false end
 if threat.Distance<C.EvadeRadius then B.Evading=true
 elseif threat.Distance>=C.EvadeExitRadius then B.Evading=false end
 return B.Evading,threat
end
-- Respect explicitly selected players, using only their current visible character positions.
do
 local cache={};local nextScan=0
 function B.InvalidateProtection() nextScan=0 end
 local function positions()
  if not B.AvoidWhitelist or not next(B.ProtectedPlayers) then return {} end
  local now=os.clock()
  if now>=nextScan then
   cache={};nextScan=now+.10
   for _,other in ipairs(Players:GetPlayers()) do
    if other~=P and B.ProtectedPlayers[tostring(other.UserId)] and inRound(other) then
     local ch=other.Character;local r=ch and ch:FindFirstChild("HumanoidRootPart");local h=ch and ch:FindFirstChildOfClass("Humanoid")
     if r and h and h.Health>0 then table.insert(cache,r.Position) end
    end
   end
  end
  return cache
 end
 function B.ProtectedPoint(point,from)
  local radius=B.AvoidRadius
  for _,p in ipairs(positions()) do
   local blocked=false
   if not from then
    blocked=math.abs(point.Y-p.Y)<=6 and dist(point,p)<radius
   else
    local direction=point-from;local horizontal=flat(direction);local offset=flat(p-from)
    local t=horizontal.Magnitude>.01 and math.clamp(offset:Dot(horizontal)/(horizontal:Dot(horizontal)),0,1) or 0
    local closest=from+direction*t
    if math.abs(closest.Y-p.Y)<=6 and dist(closest,p)<radius then
     local startingNear=math.abs(from.Y-p.Y)<=6 and dist(from,p)<radius
     local movingAway=startingNear and (flat(from-p):Dot(horizontal)>=0) and (dist(point,p)>dist(from,p) or math.abs(point.Y-p.Y)>6)
     blocked=not movingAway
    end
   end
   if blocked then B.ProtectionBlockedUntil=os.clock()+.5;return true end
  end
  return false
 end
end
local function targetSafe(root,position)
 if B.ProtectedPoint(position) then return false end
 local threat=danger(root)
 if not threat then return true end
 local d=(position-threat.Position).Magnitude
 if d<C.ThreatClearance then return false end
 if threat.Distance<C.EvadeRadius and d<threat.Distance+5 then return false end
 return true
end
local function stepSafe(root,position)
 if B.ProtectedPoint(position,root.Position) then return false end
 local threat=danger(root)
 if not threat then return true end
 local segment=position-root.Position
 local t=segment.Magnitude>.01 and math.clamp((threat.Position-root.Position):Dot(segment)/segment:Dot(segment),0,1) or 0
 local nearest=root.Position+segment*t
 local d=(position-threat.Position).Magnitude
 if threat.Distance<C.ThreatClearance then
  return d>=threat.Distance-.1 and (root.Position-threat.Position):Dot(segment)>=-.1
 end
 return (nearest-threat.Position).Magnitude>=C.ThreatClearance
end
local function equipWhenFull()
 if not B.EquipFull then return nil end
 local h,_,ch=character()
 if not h or not inRound(P) then return nil end
 local role=roleOf(P)
 local desired=role=="murderer" and "Knife" or ((role=="sheriff" or role=="hero") and "Gun" or nil)
 if role and not desired then return nil end
 for _,obj in ipairs(ch:GetChildren()) do
  local kind=weaponKind(obj)
  if kind and (not desired or kind==desired) then return kind end
 end
 if os.clock()-(B.LastEquipTry or 0)<1 then return nil end
 B.LastEquipTry=os.clock()
 local backpack=P:FindFirstChildOfClass("Backpack")
 if backpack then
  for _,obj in ipairs(backpack:GetChildren()) do
   local kind=weaponKind(obj)
   if kind and (not desired or kind==desired) then
    local ok,err=pcall(function() h:EquipTool(obj) end)
    if ok then log("FULL_EQUIP",kind);return obj.Parent==ch and kind or nil end
    log("ERROR","Equip "..tostring(err));return nil
   end
  end
 end
 return nil
end
local function pauseFlight(reason)
 log("FLIGHT_RECOVER",reason)
 -- Stop only the current flight. Keep the farm enabled and retry once the
 -- character has settled on a validated floor, rather than disabling collection.
 halt()
 B.FlightRecoveryUntil=os.clock()+1.25
 B.Status="Flight recovering: height changed"
end
mapFloor=function(position)
 if not B.Map then return nil end
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Include
 params.FilterDescendantsInstances={B.Map}
 params.RespectCanCollide=true;params.IgnoreWater=true
 local hit=WS:Raycast(position+Vector3.new(0,.25,0),Vector3.new(0,-9,0),params)
 return hit and hit.Normal.Y>.55 and hit.Position.Y or nil
end
-- Straight noclip flight; valid endpoints keep the segment inside map bounds.
local function directFlight(root,goal,box,size)
 local function inBounds(p)
  local v=box:PointToObjectSpace(p)
  return math.abs(v.X)<=size.X/2+.5 and math.abs(v.Y)<=size.Y/2+.5 and math.abs(v.Z)<=size.Z/2+.5
 end
 if not inBounds(root.Position) or not inBounds(goal) then return nil end
 return direct(root.Position,goal)
end
local function flightTargetFloor(coin)
 local pos=coin.Position
 for _,offset in ipairs({Vector3.zero,Vector3.new(.6,0,0),Vector3.new(-.6,0,0),Vector3.new(0,0,.6),Vector3.new(0,0,-.6)}) do
  local floor=mapFloor(pos+offset+Vector3.new(0,.35,0))
  if floor and pos.Y>=floor-.5 and pos.Y<=floor+4 then return floor end
 end
end
local function nearbyCoin(root,holder,current,flightMode)
 if B.TargetMode=="Random" or B.TargetMode=="Planned" or B.MovementMode=="INSTANT" then return end
 if not coinOK(current,holder) then return end
 local currentDistance=(current.Position-root.Position).Magnitude
 if currentDistance<3 then return end
 local best,bestDistance=nil,math.huge
 for _,coin in ipairs(holder:GetChildren()) do
  if coin~=current and coinOK(coin,holder) and os.clock()>=(B.BadCoins[coin] or 0) and targetSafe(root,coin.Position) then
   local d=(coin.Position-root.Position).Magnitude
   if d<=math.min(C.RetargetRadius,C.MaxDistance) and d+math.max(2,currentDistance*.2)<currentDistance and d<bestDistance then
    if (flightMode and flightTargetFloor(coin)) or (not flightMode and math.abs(coin.Position.Y-root.Position.Y)<=3.5 and lineClear(root.Position,coin.Position,holder)) then best,bestDistance=coin,d end
   end
  end
 end
 return best
end
-- Adopt a precomputed route only when the avatar is close to its predicted start.
local function preparedWalk(root,holder,plan)
 if not plan or not plan.Points or not coinOK(plan.Coin,holder) or not targetSafe(root,plan.Coin.Position) or not stepSafe(root,plan.Coin.Position) then return end
 if dist(root.Position,plan.Start)>3.5 or math.abs(root.Position.Y-plan.Start.Y)>3.5 then return end
 local points=plan.Points
 local index=2
 while index<#points and points[index].Action~=Enum.PathWaypointAction.Jump and dist(root.Position,points[index].Position)<1.25 and math.abs(root.Position.Y-points[index].Position.Y)<3.5 do index+=1 end
 local first=points[index]
 if not first or not stepSafe(root,first.Position) then return end
 if dist(root.Position,first.Position)>2.5 and not lineClear(root.Position,first.Position,holder) then return end
 local result={{Position=root.Position,Action=Enum.PathWaypointAction.Walk}}
 for i=index,#points do table.insert(result,points[i]) end
 return result
end
-- Plan the next token while the current walk is still running.
local function primeNextWalk(opt,root,s,target)
 if opt.Survival or opt.Closed or opt.Invalid or opt.Planning or not live(s) or B.TargetMode=="Random" or B.TargetMode=="Planned" or B.MovementMode=="HYBRID" then return end
 if opt.NextPlan and coinOK(opt.NextPlan.Coin,opt.Holder) then return end
 local floor=mapFloor(target)
 local currentFloor=mapFloor(root.Position)
 if not floor or not currentFloor then return end
 local clearance=math.clamp(root.Position.Y-currentFloor,1.5,4)
 local start=Vector3.new(target.X,floor+clearance,target.Z)
 local nearest,best=nil,math.huge
 for _,coin in ipairs(opt.Holder:GetChildren()) do
  if coin~=opt.Coin and coinOK(coin,opt.Holder) and os.clock()>=(B.BadCoins[coin] or 0) and targetSafe(root,coin.Position) then
   local d=(coin.Position-start).Magnitude
   if d<best and d<C.MaxDistance then nearest=coin;best=d end
  end
 end
 if not nearest then return end
 opt.Planning=true
 task.spawn(function()
  local function valid() return not opt.Closed and not opt.Invalid and live(s) and B.Mode=="COLLECT" and not B.IsAirMode(B.MovementMode) and not B.NeedsEvade(root) end
  local ok,points=pcall(function()
   if not valid() or not coinOK(nearest,opt.Holder) then return end
   if best<=18 and lineClear(start,nearest.Position,opt.Holder) then return direct(start,nearest.Position) end
   return route(start,nearest.Position,s,false,nearest,opt.Holder,valid)
  end)
  opt.Planning=false
  if not ok then B.PathBusy=false;log("NEXT_ROUTE_ERROR",tostring(points)) end
  if ok and points and valid() and coinOK(nearest,opt.Holder) then
   opt.NextPlan={Coin=nearest,Start=start,Points=points}
   log("NEXT_ROUTE_READY",("distance=%.1f waypoints=%d"):format(best,#points))
  end
 end)
end
-- Shared ranking; planned lookahead is bounded to 12 candidates for multi-client use.
function B.RankTargets(list,root)
 if B.TargetMode=="Random" then
  for i=#list,2,-1 do local j=math.random(i);list[i],list[j]=list[j],list[i] end
  return
 end
 table.sort(list,function(a,b) return a.d<b.d end)
 if B.TargetMode=="Planned" or B.TargetMode=="Adaptive" then
  local n=math.min(#list,12)
  local shortlist={}
  for i=1,n do
   local entry=list[i];local score=entry.d
   if B.TargetMode=="Planned" then
    local onward=math.huge
    for j=1,n do if j~=i then onward=math.min(onward,(entry.coin.Position-list[j].coin.Position).Magnitude) end end
    if onward<math.huge then score=score+.6*onward end
   end
   if B.TargetMode=="Adaptive" then
    score=score+math.abs(entry.coin.Position.Y-root.Position.Y)*.4
    score=score+((B.CoinFailures or {})[entry.coin] or 0)*6
    if not B.IsAirMode(B.MovementMode) and entry.d<=20 and not lineClear(root.Position,entry.coin.Position,entry.coin.Parent) then score=score+8 end
   end
   entry.rank=score;table.insert(shortlist,entry)
  end
  table.sort(shortlist,function(a,b) return a.rank<b.rank end)
  for i=1,n do list[i]=shortlist[i] end
 end
end
local function selectCoin(root,holder,s,exclude,forceWalk)
 local air=not forceWalk and B.IsAirMode(B.MovementMode)
 if B.MovementMode=="HYBRID" and not forceWalk then
  -- Try nearby ordinary walking routes first; use flight only if no such target is available.
  for _,coin in ipairs(holder:GetChildren()) do
   if coin~=exclude and coinOK(coin,holder) and os.clock()>=(B.BadCoins[coin] or 0) and (coin.Position-root.Position).Magnitude<=math.min(12,C.MaxDistance) and targetSafe(root,coin.Position) and stepSafe(root,coin.Position) and lineClear(root.Position,coin.Position,holder) then air=false;break end
  end
 end
 if not exclude and B.Handoff then
  local handoff=B.Handoff;B.Handoff=nil
  if live(s) and handoff.Serial==s and os.clock()<=handoff.Expires and handoff.Holder==holder and coinOK(handoff.Coin,holder) and targetSafe(root,handoff.Coin.Position) then
   if handoff.Flight and air and B.Map then
    local ok,box,size=pcall(function() return B.Map:GetBoundingBox() end)
    local points=ok and directFlight(root,handoff.Goal,box,size)
    if points then return handoff.Coin,points,true end
   elseif not handoff.Flight and not air and stepSafe(root,handoff.Coin.Position) then
    local points=preparedWalk(root,holder,handoff.Plan)
    if points then return handoff.Coin,points end
    if (root.Position-handoff.Coin.Position).Magnitude<=18 and lineClear(root.Position,handoff.Coin.Position,holder) then return handoff.Coin,direct(root.Position,handoff.Coin.Position) end
   end
  end
  halt()
 end
 if air then
  if os.clock()<(B.FlightRecoveryUntil or 0) then return end
  -- A token can disappear while the avatar is inside an obstruction. Do not
  -- require a valid floor ray at the departure point in that situation.
  -- The start and destination still have to stay inside the map bounds.
  local floor=mapFloor(root.Position)
  local clearance=floor and root.Position.Y-floor or nil
  local supported=clearance~=nil and clearance>=1 and clearance<=5.5
  if supported then B.LastFlightClearance=math.clamp(clearance,1.5,3.5) end
  clearance=B.LastFlightClearance or 2.75
  if not B.Map or not B.Map:IsA("Model") then return end
  local ok,box,size=pcall(function() return B.Map:GetBoundingBox() end)
  if not ok then return end
  B.FlightNoRouteReason=supported and "No reachable snow tokens" or "Recovering from obstruction"
  local candidates={}
  for _,coin in ipairs(holder:GetChildren()) do
   if coin~=exclude and coinOK(coin,holder) and os.clock()>=(B.BadCoins[coin] or 0) and targetSafe(root,coin.Position) then
    local d=(coin.Position-root.Position).Magnitude
    if d<C.MaxDistance then table.insert(candidates,{coin=coin,d=d}) end
   end
  end
  B.RankTargets(candidates,root)
  for _,entry in ipairs(candidates) do
   if not live(s) then return end
   local coin=entry.coin
   if coinOK(coin,holder) then
    local targetFloor=flightTargetFloor(coin)
    if targetFloor then
     local offset=B.MovementMode=="FLOAT" and B.HeightOffset or 0
     local goal=Vector3.new(coin.Position.X,targetFloor+math.clamp(clearance+offset,1.5,4.5),coin.Position.Z)
     -- An unverified departure may escape at the current floor or a nearby
     -- level; do not launch upward toward a remote floor from a stuck spot.
     local points=(supported or goal.Y<=root.Position.Y or goal.Y-root.Position.Y<=14) and directFlight(root,goal,box,size) or nil
     if points then
      B.FlightExpectedY=root.Position.Y
      B.FlightNoRouteReason=nil
      if not supported then log("FLIGHT_ESCAPE","Departing obstructed floor") end
      log("FLIGHT_PLAN",("NOCLIP_DIRECT startY=%.2f goalY=%.2f"):format(root.Position.Y,goal.Y))
      return coin,points,true
     end
    end
   end
  end
  return
 end
 B.PriorityCoin=nil -- Always rank the current candidates again; don't force a stale retarget.
 local list={}
 for _,coin in ipairs(holder:GetChildren()) do
  if coin~=exclude and coinOK(coin,holder) and os.clock()>=(B.BadCoins[coin] or 0) and targetSafe(root,coin.Position) then
   local delta=coin.Position-root.Position
   local d=delta.Magnitude
   if d<C.MaxDistance and (B.MovementMode~="HYBRID" or (d<=12 and stepSafe(root,coin.Position) and lineClear(root.Position,coin.Position,holder))) then table.insert(list,{coin=coin,d=d}) end
  end
 end
 B.RankTargets(list,root)
 local tries=0
 for _,entry in ipairs(list) do
  if not live(s) or B.NeedsEvade(root) then return end
  local coin=entry.coin
  if not coinOK(coin,holder) then continue end
  if (root.Position-coin.Position).Magnitude<=12 and math.abs(root.Position.Y-coin.Position.Y)<=3.5 and lineClear(root.Position,coin.Position,holder) then return coin,direct(root.Position,coin.Position) end
  if tries>=C.MaxAttempts+(B.MovementMode=="SMART" and 2 or 0) then break end
  tries+=1
  local points,why=route(root.Position,coin.Position,s,false,coin,holder,function() return not B.NeedsEvade(root) end)
  if points and coinOK(coin,holder) and live(s) then return coin,points end
  if why~="cancelled" and live(s) then deferCoin(coin,why,why=="path timeout" and 6 or 3);log("PATH_REJECTED",why) end
  if why=="path timeout" then return end
 end
end
-- A handoff only continues movement when a valid next destination is ready.
tryHandoff=function(opt,s)
 if not opt or opt.Survival or not live(s) or B.Mode~="COLLECT" or B.CollectionDelay>0 or B.TargetMode=="Random" or B.TargetMode=="Planned" or B.MovementMode=="HYBRID" then return false end
 local _,root=character()
 if not root or B.NeedsEvade(root) then return false end
 local cached=B.Handoff
 if cached and cached.Coin~=opt.Coin and cached.Serial==s and cached.Holder==opt.Holder and os.clock()<=cached.Expires and coinOK(cached.Coin,opt.Holder) and targetSafe(root,cached.Coin.Position) and stepSafe(root,cached.Coin.Position) then return true end
 local nextCoin,points,flight,plan
 if B.IsAirMode(B.MovementMode) then
  if not B.Flight then return false end
  nextCoin,points,flight=selectCoin(root,opt.Holder,s,opt.Coin)
 else
  local best=math.huge
  local prepared=opt.NextPlan
  if prepared and prepared.Coin~=opt.Coin and os.clock()>=(B.BadCoins[prepared.Coin] or 0) then
   local ready=preparedWalk(root,opt.Holder,prepared)
   if ready then
    best=(prepared.Coin.Position-root.Position).Magnitude
    nextCoin=prepared.Coin;points=ready;plan=prepared
   end
  end
  local planned=opt.NextCoin
  if planned and planned~=opt.Coin and coinOK(planned,opt.Holder) and os.clock()>=(B.BadCoins[planned] or 0) and targetSafe(root,planned.Position) and stepSafe(root,planned.Position) and lineClear(root.Position,planned.Position,opt.Holder) then
   local d=(planned.Position-root.Position).Magnitude
   if d<=18 and d<best then
    best=d
    nextCoin=planned;points=direct(root.Position,planned.Position);plan=nil
   end
  end
  for _,coin in ipairs(opt.Holder:GetChildren()) do
   if coin~=opt.Coin and coinOK(coin,opt.Holder) and os.clock()>=(B.BadCoins[coin] or 0) then
    local delta=coin.Position-root.Position
    local d=delta.Magnitude
    if d<best and d<=18 and math.abs(delta.Y)<=3.5 and targetSafe(root,coin.Position) and stepSafe(root,coin.Position) and lineClear(root.Position,coin.Position,opt.Holder) then
     best=d;nextCoin=coin;points=direct(root.Position,coin.Position);plan=nil
    end
   end
  end
 end
 if not nextCoin or not points or not live(s) then return false end
 B.Handoff={Coin=nextCoin,Holder=opt.Holder,Serial=s,Expires=os.clock()+.5,Flight=flight==true,Goal=points[#points].Position,Plan=plan}
 if not flight then
  local delta=flat(points[2].Position-root.Position)
  B.Desired=delta.Magnitude>.05 and delta.Unit or Vector3.zero
  B.Moving=B.Desired.Magnitude>.01
 end
 log("ROUTE_HANDOFF",flight and "Flight" or (plan and "Prepared walk" or "Direct walk"))
 return true
end
local function finishTarget(opt,s)
 if not tryHandoff(opt,s) then log("HANDOFF_MISS",opt and opt.Planning and "Next path still computing" or "No validated next route");halt() end
end
-- Shared movement profiles use the existing guarded Heartbeat navigation loop.
function B.NewMotionProfile(method,start,goal)
 local delta=goal-start
 local flatDelta=flat(delta)
 local side=flatDelta.Magnitude>.1 and Vector3.new(-flatDelta.Z,0,flatDelta.X).Unit or Vector3.zero
 return {Method=method,Start=start,Goal=goal,Length=delta.Magnitude,Progress=0,Speed=0,Control=(start+goal)*.5+side*math.min(3,flatDelta.Magnitude*.12)}
end
function B.MotionStep(profile,origin,goal,dt,speed)
 dt=math.clamp(dt,0,.1)
 local delta=goal-origin
 if delta.Magnitude<.001 then return goal end
 local method=profile.Method
 if method=="INSTANT" then return goal end
 if method=="GLIDE" then
  profile.Speed=math.min(speed,math.max(speed*.35,profile.Speed)+speed*dt*3)
  return origin+delta.Unit*math.min(delta.Magnitude,profile.Speed*dt,3.5)
 elseif method=="TWEEN" or method=="CURVE" then
  local length=math.max(profile.Length,.001)
  profile.Progress=math.min(1,profile.Progress+math.min(speed*dt,3.5)/length)
  local t=profile.Progress
  local desired
  if method=="CURVE" then
   local u=1-t
   desired=profile.Start*(u*u)+profile.Control*(2*u*t)+profile.Goal*(t*t)
  else desired=profile.Start:Lerp(profile.Goal,t) end
  local step=desired-origin
  if step.Magnitude>3.5 then desired=origin+step.Unit*3.5 end
  return desired
 end
 return origin+delta.Unit*math.min(delta.Magnitude,speed*dt,3.5)
end
local function flyFollow(points,target,s,opt)
 local h,r,ch=character()
 if not h then return "NO_CHARACTER" end
 local flight=B.Flight
 if not flight or flight.Character~=ch or flight.Root~=r then
  halt()
  flight={Character=ch,Root=r,Humanoid=h,Map=B.Map}
  B.Flight=flight
  applyFlightCollisions(flight)
  h:ChangeState(Enum.HumanoidStateType.Physics)
  r.AssemblyLinearVelocity=Vector3.zero
  r.AssemblyAngularVelocity=Vector3.zero
  log("AUTO_NOCLIP","ON")
 end
 local expectedY=r.Position.Y
 local nextLandingCheck=0
 local function rememberLanding()
  local now=os.clock()
  if now<nextLandingCheck then return end
  nextLandingCheck=now+.12
  local floor=mapFloor(r.Position)
  local clearance=floor and r.Position.Y-floor
  if clearance and clearance>=1.8 and clearance<=4.5 then
   local params=OverlapParams.new();params.FilterType=Enum.RaycastFilterType.Include;params.FilterDescendantsInstances={B.Map};params.RespectCanCollide=true
   local ok,parts=pcall(function() return WS:GetPartBoundsInBox(CFrame.new(r.Position),Vector3.new(1.3,2.4,1.3),params) end)
   if ok and #parts==0 then flight.SafeCF=r.CFrame end
  end
 end
 rememberLanding()
 local started=os.clock()
 local arrivedAt=nil
 local index=2
 local bestDistance=math.huge;local lastProgress=started
 local finalGoal=points[#points].Position
 local method=B.MovementMode=="HYBRID" and "FLY" or B.MovementMode
 local profile=B.NewMotionProfile(method,r.Position,points[2].Position)
 if method=="GLIDE" then profile.Speed=flight.GlideSpeed or C.FlySpeed*.35 end
 local okBounds,routeBox,routeSize=pcall(function() return B.Map:GetBoundingBox() end)
 if not okBounds then halt();return "NO_ROUTE" end
 local function withinBounds(point)
  local p=routeBox:PointToObjectSpace(point)
  return math.abs(p.X)<=routeSize.X/2+.5 and math.abs(p.Y)<=routeSize.Y/2+.5 and math.abs(p.Z)<=routeSize.Z/2+.5
 end
 local lowY=math.min(expectedY,finalGoal.Y)-C.FlyRouteMargin
 local highY=math.max(expectedY,finalGoal.Y)+C.FlyRouteMargin
 local descending=finalGoal.Y<expectedY-.5
 local commanded=r.Position
 local lastRetargetScan=0
 draw(points,false)
 while live(s) and B.IsAirMode(B.MovementMode) and B.Mode=="COLLECT" do
  local dt=RS.Heartbeat:Wait()
  if not live(s) or not B.IsAirMode(B.MovementMode) or B.Mode~="COLLECT" then break end
  local nh,nr,nc=character()
  if not nh or nc~=ch or nr~=r then halt();return "CHARACTER_CHANGED" end
  if B.NeedsEvade(r) then halt();log("EVADE_INTERRUPT","Threat approached during flight");return "DANGER" end
  if opt.Invalid or not coinOK(opt.Coin,opt.Holder) then
   finishTarget(opt,s)
   if (r.Position-finalGoal).Magnitude<=3.5 then return "TARGET_REMOVED_NEAR" end
   B.Stats.Lost+=1;return "COIN_DISAPPEARED"
  end
  if os.clock()-lastRetargetScan>=C.RetargetInterval and os.clock()-(B.LastSwitch or 0)>=C.RetargetCooldown then
   lastRetargetScan=os.clock()
   local candidate=nearbyCoin(r,opt.Holder,opt.Coin,true)
   if candidate then
    B.LastSwitch=os.clock();finishTarget(opt,s)
    log("RETARGET","Closer flight coin")
    return "RETARGET",candidate
   end
  end
  local actualY=r.Position.Y
  local tolerance=descending and 2.75 or C.FlyAltitudeTolerance
  if math.abs(actualY-expectedY)>tolerance or actualY<lowY-C.FlyAltitudeTolerance or actualY>highY+C.FlyAltitudeTolerance then
   pauseFlight(("During flight: expectedY=%.2f actualY=%.2f"):format(expectedY,actualY))
   return "ALTITUDE_CHANGED"
  end
  if os.clock()-started>C.FlyTimeout then halt();return "TIMEOUT" end
  rememberLanding()
  applyFlightCollisions(flight)
  h:Move(Vector3.zero,false)
  local goal=points[index].Position
  if not targetSafe(r,opt.Coin.Position) or not stepSafe(r,goal) then halt();log("EVADE","Unsafe flight target");return "DANGER" end
  local delta=goal-r.Position
  local distance=delta.Magnitude
  r.AssemblyLinearVelocity=Vector3.zero
  r.AssemblyAngularVelocity=Vector3.zero
  local now=os.clock()
  if distance<=C.FlyArrivalRadius then
   if index<#points then
    index+=1;arrivedAt=nil;bestDistance=math.huge;lastProgress=now
    profile=B.NewMotionProfile(method,r.Position,points[index].Position)
   else
    arrivedAt=arrivedAt or now
    -- Hold the validated endpoint so gravity cannot reset the arrival timer
    -- on every frame while waiting for the token's touch event.
    r.CFrame=r.CFrame+delta
    commanded=goal;expectedY=goal.Y;B.FlightExpectedY=expectedY
    if now-arrivedAt>C.FlyArrivalWait then
     log("FLIGHT_NO_PICKUP","Token remained after arrival")
     finishTarget(opt,s);return "NOT_COLLECTED"
    end
   end
  else
   if distance>C.FlyArrivalRadius*2 then arrivedAt=nil end
   if distance<bestDistance-C.FlyProgress then bestDistance=distance;lastProgress=now end
   if now-lastProgress>C.FlyStallSeconds and not arrivedAt then
    B.Stats.Stuck+=1
    log("FLIGHT_STUCK",("distance=%.2f elapsed=%.2f"):format(distance,now-lastProgress))
    halt();return "FLIGHT_STUCK"
   end
   local origin=descending and commanded or r.Position
   local nextPosition=B.MotionStep(profile,origin,goal,dt,C.FlySpeed)
   if method=="GLIDE" then flight.GlideSpeed=profile.Speed end
   -- Validate the actual curved or direct segment, not only the endpoint.
   if method~="FLY" and (not withinBounds(nextPosition) or not stepSafe(r,nextPosition)) then halt();return "NO_ROUTE" end
   if nextPosition.Y<lowY or nextPosition.Y>highY then
    pauseFlight(("Route exceeded altitude bounds: %.2f"):format(nextPosition.Y));return "HEIGHT_LIMIT"
   end
   if method=="INSTANT" and B.TeleportWait(now)>0 then halt();return "TELEPORT_COOLDOWN" end
   commanded=nextPosition;expectedY=nextPosition.Y;B.FlightExpectedY=expectedY
   r.CFrame=r.CFrame+(nextPosition-r.Position)
   if method=="INSTANT" then B.LastFarmTeleportAt=now end
  end
 end
 halt();return "CANCELLED"
end
local function follow(points,target,s,opt)
 opt=opt or {}
 if B.IsAirMode(B.MovementMode) and opt.Flight and not opt.Survival then return flyFollow(points,target,s,opt) end
 local h,r,ch=character();if not h then return "NO_CHARACTER" end
 local index=2;local started=os.clock();local lastProgress=os.clock();local progressIndex=-1;local bestDistance=math.huge;local recovering=nil;local jumped={};local smoothed=B.Desired;local lastJump=B.LastFarmJump or 0;local lastRetargetScan=0;local recoveryJumps=0;local sampleAt=os.clock();local samplePosition=r.Position;local forwardMoving=true;local stillSince=nil;local lookaheadAt=0;local primeAt=0
 local function tryJump(reason)
  local now=os.clock()
  if now-lastJump<C.JumpCooldown or h.FloorMaterial==Enum.Material.Air then return false end
  local state=h:GetState()
  if state==Enum.HumanoidStateType.Jumping or state==Enum.HumanoidStateType.Freefall or state==Enum.HumanoidStateType.Seated or state==Enum.HumanoidStateType.Dead then return false end
  B.JumpUntil=now+.14
  h.Jump=true
  h:ChangeState(Enum.HumanoidStateType.Jumping)
  lastJump=now;B.LastFarmJump=now
  log("JUMP",reason.." waypoint="..index)
  return true
 end
 draw(points,opt.Survival);B.Moving=true
 while live(s) do
  local dt=RS.Heartbeat:Wait()
  if not live(s) then break end
  local nh,nr,nc=character();if not nh or nc~=ch then halt();return "CHARACTER_CHANGED" end
  h,r=nh,nr
  local now=os.clock()
  if now-sampleAt>=.18 then
   forwardMoving=flat(r.Position-samplePosition).Magnitude>=.45
   if forwardMoving then stillSince=nil else stillSince=stillSince or sampleAt end
   sampleAt=now;samplePosition=r.Position
  end
  if opt.Evade then
   if B.Mode~="COLLECT" then halt();return "MODE_CHANGED" end
   local threat=danger(r)
   if not threat or threat.Distance>=C.EvadeExitRadius then B.Evading=false;halt();return "SAFE" end
   if (target-threat.Position).Magnitude<threat.Distance-.5 then halt();return "THREAT_MOVED" end
  elseif B.Mode~="COLLECT" then halt();return "MODE_CHANGED"
  elseif B.NeedsEvade(r) then halt();log("EVADE_INTERRUPT","Threat approached during walk");return "DANGER"
  elseif opt.Invalid or not coinOK(opt.Coin,opt.Holder) then
   finishTarget(opt,s)
   if dist(r.Position,target)<=2.5 and math.abs(r.Position.Y-target.Y)<4 then return "TARGET_REMOVED_NEAR" end
   B.Stats.Lost+=1;return "COIN_DISAPPEARED"
  elseif not targetSafe(r,opt.Coin.Position) then halt();log("EVADE","Unsafe walking target");return "DANGER" end
  if not opt.Survival and now>=primeAt then
   primeAt=now+.6
   primeNextWalk(opt,r,s,target)
  end
  if not opt.Survival and (r.Position-target).Magnitude<=9 and now>=lookaheadAt then
   lookaheadAt=now+.22
   local best=math.huge;local nextCoin
   for _,candidate in ipairs(opt.Holder:GetChildren()) do
    if candidate~=opt.Coin and coinOK(candidate,opt.Holder) and now>=(B.BadCoins[candidate] or 0) then
     local d=(candidate.Position-r.Position).Magnitude
     if d<best and d<=18 and math.abs(candidate.Position.Y-r.Position.Y)<=3.5 and targetSafe(r,candidate.Position) and stepSafe(r,candidate.Position) and lineClear(r.Position,candidate.Position,opt.Holder) then
      best=d;nextCoin=candidate
     end
    end
   end
   opt.NextCoin=nextCoin
  end
  if dist(r.Position,target)<(opt.Survival and 5 or C.CollectRadius) and math.abs(r.Position.Y-target.Y)<4 then
   if opt.Survival then halt();return "REACHED" end
   local deadline=os.clock()+C.PickupWait
   local passUntil=os.clock()+.22
   local passOrigin=r.Position
   local pickupPaused=false
   -- Continue through the center while waiting for a confirmed pickup.
   local motion=flat(target-r.Position)
   local approach=motion.Magnitude>.05 and motion.Unit or B.Desired
   repeat
    if not live(s) or B.Mode~="COLLECT" then halt();return "CANCELLED" end
    if opt.Invalid or not coinOK(opt.Coin,opt.Holder) then finishTarget(opt,s);return "TARGET_REMOVED_NEAR" end
    if B.NeedsEvade(r) or not targetSafe(r,opt.Coin.Position) then halt();return "DANGER" end
    local remaining=flat(target-r.Position)
    if os.clock()<passUntil and (r.Position-passOrigin).Magnitude<2.8 and approach.Magnitude>.05 and stepSafe(r,r.Position+approach*2) then
     if remaining.Magnitude>.25 and remaining.Unit:Dot(approach)>.2 then approach=remaining.Unit end
     B.Desired=approach;B.Moving=true
    else
     if not pickupPaused then pickupPaused=true;log("PICKUP_WAIT","Token still present after approach");halt() end
    end
    RS.Heartbeat:Wait()
   until os.clock()>=deadline
   finishTarget(opt,s);return "NOT_COLLECTED"
  end
  if not opt.Survival and os.clock()-lastRetargetScan>=C.RetargetInterval and os.clock()-(B.LastSwitch or 0)>=C.RetargetCooldown then
   lastRetargetScan=os.clock()
   local candidate=nearbyCoin(r,opt.Holder,opt.Coin)
   if candidate then
    B.LastSwitch=os.clock();finishTarget(opt,s)
    log("RETARGET",("old=%.1f new=%.1f"):format(dist(r.Position,target),dist(r.Position,candidate.Position)))
    return "RETARGET",candidate
   end
  end
  if os.clock()-started>(opt.Survival and C.SurvivalTimeout or C.TargetTimeout) then halt();return "TIMEOUT" end
  -- Follow the path in order. Never skip a stair, jump or corner waypoint.
  local wp=points[index]
  if wp and wp.Action==Enum.PathWaypointAction.Jump and not jumped[index] and dist(r.Position,wp.Position)<3.25 and math.abs(r.Position.Y-wp.Position.Y)<5 then
   local ahead=flat((points[index+1] and points[index+1].Position or target)-r.Position)
   local floor=mapFloor(r.Position)
   local walkable=floor~=nil and ahead.Magnitude>.1
   if walkable then
    local prev=floor
    for _,d in ipairs({.65,1.3,1.95,2.6}) do
     local nextFloor=mapFloor(r.Position+ahead.Unit*d+Vector3.new(0,1,0))
     if not nextFloor or math.abs(nextFloor-prev)>1.1 then walkable=false;break end
     prev=nextFloor
    end
   end
   if walkable and forwardMoving then
    jumped[index]=true -- A continuous stair/ramp surface needs no jump.
   elseif not walkable or (stillSince and now-stillSince>.35) then
    if tryJump("Path waypoint") then jumped[index]=true end
   end
  end
  while index<=#points do
   local nextPoint=points[index]
   if dist(r.Position,nextPoint.Position)>=C.WaypointRadius or math.abs(r.Position.Y-nextPoint.Position.Y)>=3.5 then break end
   if nextPoint.Action==Enum.PathWaypointAction.Jump and not jumped[index] then break end
   index+=1
  end
  wp=points[index]
  local aim=wp and wp.Position or target
  if not stepSafe(r,aim) then halt();log("EVADE","Unsafe movement segment");return opt.Evade and "THREAT_MOVED" or "DANGER" end
  local delta=flat(aim-r.Position)
  if delta.Magnitude>.05 then
   local direction=delta.Unit
   -- Jump over low obstacles before a complete stall, but not into full-height walls.
   if stillSince and now-stillSince>.4 and os.clock()-lastJump>=C.JumpCooldown and h.FloorMaterial~=Enum.Material.Air then
    local params=RaycastParams.new()
    params.FilterType=Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances={ch,visuals,opt.Holder or visuals}
    params.RespectCanCollide=true
    local probe=direction*math.min(2.8,delta.Magnitude)
    local low=WS:Raycast(r.Position-Vector3.new(0,1.6,0),probe,params)
    local high=low and WS:Raycast(r.Position+Vector3.new(0,1.4,0),probe,params)
    if low and not high then tryJump("Low obstacle") end
   end
   -- Turn decisively at corners rather than continuing into the previous wall.
   if smoothed.Magnitude<.01 or smoothed.Unit:Dot(direction)<.9 then smoothed=direction
   else smoothed=smoothed:Lerp(direction,math.clamp(dt*C.SteerRate,0,1)) end
   if smoothed.Magnitude>.01 then B.Desired=smoothed.Unit;B.Moving=true end
  else
   B.Desired=Vector3.zero;smoothed=Vector3.zero
  end
  -- Measure horizontal progress so a vertical jump alone cannot hide a stuck route.
  local distance=dist(r.Position,aim)
  if progressIndex~=index then
   progressIndex=index;bestDistance=distance;lastProgress=os.clock();recovering=nil;recoveryJumps=0
  elseif distance<bestDistance-C.MoveThreshold then
   bestDistance=distance;lastProgress=os.clock();recovering=nil;recoveryJumps=0
  end
  if os.clock()-lastProgress>(B.MovementMode=="SMART" and math.min(C.StuckSeconds,1.8) or C.StuckSeconds) then
   if not B.RecoverStuck and not opt.Survival then halt();return "STUCK" end
   if not recovering then
    if B.MovementMode=="SMART" and not opt.Survival then B.Stats.Stuck+=1;halt();return "STUCK" end
    recovering=os.clock();recoveryJumps=0;B.Stats.Stuck+=1
    log("RECOVERY",("waypoint=%d distance=%.2f height=%.2f"):format(index,distance,aim.Y-r.Position.Y))
   end
   if delta.Magnitude>.01 then
    B.Desired=delta.Unit;B.Moving=true
   end
   -- Try again after landing if the first normal jump did not clear the obstruction.
   if recoveryJumps<C.RecoveryJumpLimit and tryJump("Obstacle recovery") then recoveryJumps+=1 end
   if os.clock()-recovering>C.RecoverySeconds then halt();return "STUCK" end
  end
 end
 halt();return "CANCELLED"
end
local function followWatched(points,coin,holder,s,flightRoute)
 local opt={Coin=coin,Holder=holder,Flight=flightRoute}
 local stopWatch=watchCoin(opt,s)
 local ok,result,nextCoin=pcall(function()
  if opt.Invalid then finishTarget(opt,s);return "COIN_DISAPPEARED" end
  return follow(points,coin.Position,s,opt)
 end)
 opt.Closed=true;stopWatch()
 return ok,result,nextCoin
end
-- Same-floor escape flight: reuse the flight controller, but never cross
-- unsupported gaps, roofs, or obstructed walking corridors during an escape.
function B.EscapeFlightStep(map,holder,goal,dt)
 local h,root,ch=character()
 if not B.IsAirMode(B.MovementMode) or not h or not map or not insideMap(map,root) or h.SeatPart or root.Anchored then return false end
 local origin=root.Position
 local delta=flat(goal-origin)
 if math.abs(goal.Y-origin.Y)>C.FlyAltitudeTolerance or delta.Magnitude<.05 then return false end
 local params=RaycastParams.new()
 params.FilterType=Enum.RaycastFilterType.Include;params.FilterDescendantsInstances={map};params.RespectCanCollide=true;params.IgnoreWater=true
 local function floor(at)
  local hit=WS:Raycast(at+Vector3.new(0,.25,0),Vector3.new(0,-7,0),params)
  return hit and hit.Normal.Y>.6 and hit.Position.Y or nil
 end
 local base=floor(origin)
 if not base or origin.Y-base<1.4 or origin.Y-base>5 then return false end
 local step=math.min(delta.Magnitude,C.FlySpeed*math.clamp(dt,0,.1),3.5)
 if step<.01 then return false end
 local point=origin+delta.Unit*step
 local surface=floor(point)
 if not surface or math.abs(surface-base)>1.0 or origin.Y-surface<1.4 or origin.Y-surface>5 or B.ProtectedPoint(point,origin) or not lineClear(origin,point,holder) then return false end
 local flight=B.Flight
 if flight and (not flight.Escape or flight.Character~=ch or flight.Map~=map) then return false end
 if flight and flight.ExpectedY and math.abs(origin.Y-flight.ExpectedY)>C.FlyAltitudeTolerance then return false end
 if not flight then
  flight={Character=ch,Root=root,Humanoid=h,Map=map,Escape=true,SafeCF=root.CFrame,ExpectedY=origin.Y}
  B.Flight=flight
  applyFlightCollisions(flight)
  h:ChangeState(Enum.HumanoidStateType.Physics)
  log("EVADE_FLIGHT","Using configured flight speed on supported escape route")
 end
 flight.SafeCF=root.CFrame;flight.ExpectedY=origin.Y
 B.FlightExpectedY=origin.Y;B.Moving=false;B.Desired=Vector3.zero
 root.AssemblyLinearVelocity=Vector3.zero;root.AssemblyAngularVelocity=Vector3.zero
 root.CFrame=root.CFrame+(point-origin)
 return true
end
local function selectEscape(root,s)
 local threat=danger(root)
 local floor=mapFloor(root.Position)
 if not threat or not floor then return end
 local candidates={}
 for _,radius in ipairs({8,12,18,24}) do
  for i=0,7 do
   local angle=i*math.pi/4
   local pos=root.Position+Vector3.new(math.cos(angle)*radius,0,math.sin(angle)*radius)
   local surface=mapFloor(pos)
   local safeDistance=(pos-threat.Position).Magnitude
   local away=flat(root.Position-threat.Position)
   local move=flat(pos-root.Position)
   if surface and math.abs(surface-floor)<2 and safeDistance>threat.Distance+4 and (away.Magnitude<.1 or move.Unit:Dot(away.Unit)>.15) then
    table.insert(candidates,{Point=pos,Score=safeDistance})
   end
  end
 end
 table.sort(candidates,function(a,b) return a.Score>b.Score end)
 for _,candidate in ipairs(candidates) do
  if not live(s) then return end
  local point=candidate.Point
  if not B.ProtectedPoint(point,root.Position) and lineClear(root.Position,point,B.Coins) then
   local offset=flat(point-root.Position);local supported=true
   for d=2,offset.Magnitude,2 do local y=mapFloor(root.Position+offset.Unit*d);if not y or math.abs(y-floor)>1.5 then supported=false;break end end
   if supported then return point,direct(root.Position,point) end
  end
 end
 for i=1,math.min(#candidates,3) do
  if not live(s) or not B.NeedsEvade(root) then return end
  local point=candidates[i].Point
  if not B.ProtectedPoint(point) then
   local points=route(root.Position,point,s,false,nil,nil,function() return B.NeedsEvade(root) end)
   if points then return point,points end
  end
 end
end
function B.RunEscape(root,s)
 halt()
 local air=B.IsAirMode(B.MovementMode)
 B.Status=air and "Avoiding murderer (flight)" or "Avoiding murderer"
 local _,actualRoot=character()
 if not actualRoot or not live(s) then return end
 root=actualRoot
 local target,escapePoints=selectEscape(root,s)
 if target and live(s) then
  log("EVADE",air and "Flight escape selected" or "Walking escape selected")
  local ok,result=pcall(function()
   -- Air modes must never enter the walking follower during avoidance.
   if air then
    local started=os.clock()
    local index=2
    local elevation=root.Position.Y
    draw(escapePoints,true)
    while live(s) and B.Mode=="COLLECT" and B.IsAirMode(B.MovementMode) and os.clock()-started<3 do
     local dt=RS.Heartbeat:Wait()
     if not live(s) or B.Mode~="COLLECT" or not B.IsAirMode(B.MovementMode) then return "CANCELLED" end
     local _,r=character()
     if not r then return "NO_CHARACTER" end
     local evading,threat=B.NeedsEvade(r)
     if not evading or not threat then return "SAFE" end
     if dist(r.Position,target)<1.25 or (target-threat.Position).Magnitude<threat.Distance+.3 then return "REPLAN" end
     -- Pathfinding points can be at floor height; preserve the verified
     -- escape altitude and let the existing flight step validate each segment.
     local waypoint=escapePoints[index]
     while waypoint and flat(waypoint.Position-r.Position).Magnitude<.45 do
      index+=1;waypoint=escapePoints[index]
     end
     if not waypoint then return "REPLAN" end
     local goal=Vector3.new(waypoint.Position.X,elevation,waypoint.Position.Z)
     if not stepSafe(r,goal) then return "UNSAFE_FLIGHT_SEGMENT" end
     if not B.EscapeFlightStep(B.Map,B.Coins,goal,dt) then
      log("EVADE_FLIGHT_BLOCKED","Flight step rejected; replanning without walking")
      return "FLIGHT_BLOCKED"
     end
    end
    return "REPLAN"
   end
   return follow(escapePoints,target,s,{Survival=true,Evade=true})
  end)
  if air then halt() end
  if ok then log("EVADE_END",result) else halt();log("ERROR",result) end
  clearVisual()
  if air and ok and (result=="FLIGHT_BLOCKED" or result=="UNSAFE_FLIGHT_SEGMENT") then task.wait(.1) end
 else B.Status=air and "Murderer nearby - no safe flight route" or "Murderer nearby - no safe route";task.wait(.12) end
end
-- Auto reset is optional, once per character. Timer reset needs a verified countdown.
do
 local timerLabel,scanAt,lastValue,lastLabel,confirmed=nil,0,nil,nil,false
 local function seconds(obj)
  if not obj or not obj.Parent or not actuallyVisible(obj) then return end
  local t=obj.Text:lower():gsub("^%s+",""):gsub("%s+$","")
  local m,sec=t:match("^(%d+)%s*m%s*(%d+)%s*s$")
  if not m then m,sec=t:match("^(%d+):(%d%d)$") end
  if m then local value=tonumber(m)*60+tonumber(sec);if tonumber(sec)<60 and value<=300 then return value end end
  local value=tonumber(t:match("^(%d+)%s*s$"))
  if value and value<=300 then return value end
 end
 local function timer()
  local value=seconds(timerLabel)
  if value~=nil then return value,timerLabel end
  if os.clock()<scanAt then return end
  scanAt=os.clock()+1
  local main=PG:FindFirstChild("MainGUI");local gameUI=main and main:FindFirstChild("Game")
  if not gameUI then return end
  local matches={}
  for _,obj in ipairs(gameUI:GetDescendants()) do
   if obj:IsA("TextLabel") or obj:IsA("TextButton") then
    local value=seconds(obj)
    if value~=nil then
     local node=obj;local named=false
     while node and node~=gameUI do
      local n=node.Name:lower():gsub("[^%a]","")
      if n=="timer" or n=="roundtimer" or n=="timeleft" or n=="time" or n=="timelefttext" or n=="roundtime" or n=="timertext" or n=="countdown" or n=="timerlabel" or n=="timeremaining" then named=true;break end
      node=node.Parent
     end
     if named then table.insert(matches,obj) end
    end
   end
  end
  if #matches==1 then timerLabel=matches[1];return seconds(timerLabel),timerLabel end
 end
 function B.ResetCountdown()
  timerLabel=nil;scanAt=0;lastValue=nil;lastLabel=nil;confirmed=false;B.ResetTimerStatus="Timer not detected"
 end
 function B.MaybeAutoReset()
  if not B.Enabled or not B.Round or not (B.AutoResetFull or B.AutoResetEnd) or B.RoundOutside or B.VoteBusy or B.Yeet or B.Preview or B.LoopTarget or os.clock()<(B.ManualTeleportUntil or 0) or not roundUIActive() then return end
  local h,_,ch=character()
  if not h or B.ResetCharacter==ch then return end
  -- Do not automatically reset the murderer or an unconfirmed role.
  local role=roleOf(P)
  if role~="innocent" and role~="sheriff" and role~="hero" then
   if B.AutoResetEnd then B.ResetTimerStatus=role=="murderer" and "Murderer — reset skipped" or "Waiting for confirmed role" end
   return
  end
  local reason
  if B.AutoResetFull and B.Full then reason="Bag full" end
  if B.AutoResetEnd then
   local value,obj=timer()
   if value~=nil then
    if obj~=lastLabel or (lastValue and value>lastValue) then confirmed=false end
    if obj==lastLabel and lastValue and value<lastValue and lastValue-value<=3 then confirmed=true end
    lastValue=value;lastLabel=obj
    B.ResetTimerStatus=(confirmed and "Round ends in " or "Checking timer: ")..value.."s"
    if confirmed and value>0 and value<=5 then reason=reason or "Round ending in "..value.."s" end
   else B.ResetTimerStatus="Timer not detected — reset skipped" end
  end
  if not reason then return end
  B.ResetCharacter=ch;B.ResetAttemptAt=os.clock()
  B.Serial+=1;halt();clearVisual()
  if B.ManualNoclip then setManualNoclip(false) end
  B.Status="Auto reset: "..reason
  log("AUTO_RESET",reason)
  save()
  h.Health=0
 end
end
-- Pre-round protection uses the selected movement mode on confirmed routes.
do
 local state=nil;local nextScan=0
 local function status(value)
  if B.StartupStatus~=value then
   B.StartupStatus=value;log("STARTUP_STATE",value)
  end
 end
 local function clear()
  state=nil;nextScan=0;B.StartupMoving=false;B.StartupThreat=false;B.StartupStatus=nil
 end
 -- Countdown geometry can exist before the coin container is replicated.
 -- Resolve only a supported floor inside a top-level non-lobby map model.
 local function startupMap(root)
  local map,holder=findMap(root)
  if map then return map,holder end
  local params=RaycastParams.new()
  params.FilterType=Enum.RaycastFilterType.Exclude;params.RespectCanCollide=true;params.IgnoreWater=true
  local exclusions={visuals}
  for _,player in ipairs(Players:GetPlayers()) do
   if player.Character then table.insert(exclusions,player.Character) end
  end
  params.FilterDescendantsInstances=exclusions
  local hit=WS:Raycast(root.Position+Vector3.new(0,.3,0),Vector3.new(0,-7,0),params)
  if not hit or hit.Normal.Y<=.6 then return nil end
  local top=hit.Instance
  while top and top.Parent~=WS do top=top.Parent end
  if not top or not top:IsA("Model") or top.Name:lower():find("lobby",1,true) then return nil end
  if top==B.EndedMap and not B.EndedLeftMap then return nil end
  local base=top:FindFirstChild("Base")
  local coins=top:FindFirstChild("CoinContainer")
  if not insideMap(top,root) then return nil end
  -- Before coins replicate, a map may have neither CoinContainer nor Base.Map.
  -- Accept a supported floor in a substantial non-lobby model only during the
  -- assigned-role startup phase; all escape steps still validate ground and bounds.
  if not coins and not (base and base:FindFirstChild("Map")) then
   local ok,box,size=pcall(function() return top:GetBoundingBox() end)
   if not ok or size.X<16 or size.Z<16 then return nil end
   local pos=box:PointToObjectSpace(root.Position)
   if math.abs(pos.X)>size.X/2 or math.abs(pos.Z)>size.Z/2 or math.abs(pos.Y)>size.Y/2+5 then return nil end
  end
  return top,coins
 end
 B.ClearStartupSafety=clear
 function B.TryStartupSafety()
  if not B.Enabled or not (B.StartupSafety or B.AvoidMurderer) or B.Round or B.RoundOutside or B.VoteBusy or B.Yeet or B.Preview or B.LoopTarget or B.ManualNoclip or B.Full then clear();return false end
  -- During the countdown, the role may be assigned before the Alive flag or bag.
  local role=roleOf(P)
  if role~="innocent" and role~="sheriff" and role~="hero" then clear();return false end
  local h,r,ch=character()
  if not h or h.SeatPart or r.Anchored then clear();return false end
  local now=os.clock()
  if state and (state.Serial~=B.Serial or state.Character~=ch or not state.Map:IsDescendantOf(WS) or (state.Map==B.EndedMap and not B.EndedLeftMap) or not insideMap(state.Map,r)) then clear() end
  if not state then
   if now<nextScan then return false end
   nextScan=now+.3
   local map,holder=startupMap(r)
   if not map then status("Roles assigned - awaiting verified map");return false end
   state={Map=map,Holder=holder,Character=ch,Serial=B.Serial,NextPlan=0}
   status("Role phase: "..map.Name..(holder and " (container present)" or " (geometry only)"))
  else
   state.Holder=state.Map:FindFirstChild("CoinContainer")
  end
  local origin=r.Position;local nearby={};local murderers={}
  for _,other in ipairs(Players:GetPlayers()) do
   if other~=P then
    local c=other.Character;local hr=c and c:FindFirstChild("HumanoidRootPart");local hum=c and c:FindFirstChildOfClass("Humanoid")
    if hr and hum and hum.Health>0 and math.abs(hr.Position.Y-origin.Y)<9 and dist(hr.Position,origin)<35 then
     table.insert(nearby,hr.Position)
     if B.AvoidMurderer and roleOf(other)=="murderer" then table.insert(murderers,hr.Position) end
    end
   end
  end
  local threats=#murderers>0 and murderers or (B.StartupSafety and nearby or {})
  local function separation(point)
   local d=math.huge
   for _,p in ipairs(threats) do d=math.min(d,(point-p).Magnitude) end
   return d
  end
  local currentDistance=separation(origin)
  local threshold=#murderers>0 and C.EvadeRadius or 18
  B.StartupThreat=#murderers>0 and currentDistance<threshold
  if currentDistance>=threshold then state.Goal=nil;B.StartupMoving=false;status("Countdown: no nearby danger");return false end
  -- Never give up for the remainder of the countdown after one attempted route.
  if state.Goal then
   local delta=flat(state.Goal-origin)
   if now-(state.PlanAt or now)>2.5 or delta.Magnitude<1.25 or separation(state.Goal)<currentDistance+.3 or B.ProtectedPoint(state.Goal,origin) or not lineClear(origin,state.Goal,state.Holder) then
    state.Goal=nil;state.NextPlan=now
   end
  end
  if not state.Goal then
   if now<state.NextPlan then B.StartupMoving=false;return false end
   state.NextPlan=now+.18
   local params=RaycastParams.new()
   params.FilterType=Enum.RaycastFilterType.Include;params.FilterDescendantsInstances={state.Map};params.RespectCanCollide=true;params.IgnoreWater=true
   local function floor(point)
    local hit=WS:Raycast(point+Vector3.new(0,.3,0),Vector3.new(0,-7,0),params)
    return hit and hit.Normal.Y>.6 and hit.Position.Y or nil
   end
   local baseFloor=floor(origin)
   if not baseFloor or origin.Y-baseFloor<1 or origin.Y-baseFloor>5 then B.StartupMoving=false;status("No verified floor for startup movement");return false end
   local bestScore=-math.huge;local choice
   for _,radius in ipairs({4,8,12,16}) do
    for i=0,7 do
     local angle=i*math.pi/4
     local offset=Vector3.new(math.cos(angle)*radius,0,math.sin(angle)*radius)
     local point=origin+offset
     local distance=separation(point)
     if distance>=currentDistance+1.5 then
      local good=not B.ProtectedPoint(point,origin) and lineClear(origin,point,state.Holder)
      if good then
       for step=2,radius,2 do
        local y=floor(origin+offset.Unit*step)
        if not y or math.abs(y-baseFloor)>1.2 then good=false;break end
       end
      end
      if good then
       local cover=0
       for _,p in ipairs(threats) do
        local ray=point-p;local hit=WS:Raycast(p,ray,params)
        if hit and hit.Distance<ray.Magnitude-1 then cover+=1 end
       end
       local score=distance-radius*.15+math.min(cover,3)*3
       if score>bestScore then choice=point;bestScore=score end
      end
     end
    end
   end
   if choice then state.Goal=choice;state.PlanAt=now;log("STARTUP_SAFE",B.StartupThreat and "Avoiding murderer during countdown" or "Moving away from nearby players") end
  end
  if not state.Goal then B.StartupMoving=false;status("No clear startup walking route");return false end
  local delta=flat(state.Goal-origin)
  if delta.Magnitude<.05 then B.StartupMoving=false;return false end
  if B.StartupThreat and B.IsAirMode(B.MovementMode) then
   local dt=state.LastFlightAt and now-state.LastFlightAt or .08;state.LastFlightAt=now
   if B.EscapeFlightStep(state.Map,state.Holder,state.Goal,dt) then
    B.StartupMoving=true;B.Status="Avoiding murderer (flight)";status(B.Status);return true
   end
   -- Retry a verified flight route rather than silently walking during countdown.
   state.Goal=nil;state.NextPlan=now;state.LastFlightAt=nil
   if B.Flight and B.Flight.Escape then restoreFlight() end
   B.StartupMoving=false;B.Moving=false;B.Desired=Vector3.zero
   status("Murderer nearby - no safe startup flight route");return false
  end
  state.LastFlightAt=nil
  if B.Flight and B.Flight.Escape then restoreFlight() end
  B.StartupMoving=true;B.Moving=true;B.Desired=delta.Unit;B.Status=B.StartupThreat and "Avoiding murderer (countdown)" or "Startup safety: moving away"
  status(B.Status)
  return true
 end
end
-- Collection starts on a visible token, not merely an empty container.
function B.HasStartingCoin(holder)
 if not holder then return false end
 for _,coin in ipairs(holder:GetChildren()) do if coinOK(coin,holder) then return true end end
 return false
end
-- Independent round / bag monitor
 task.spawn(function()
 local lastHolder=nil;local lastBag=0;local lastMap=0;local lowSamples=0
 local visibleSince=nil;local inactiveSince=nil;local outsideSince=nil
 while B.Alive do
  local ok,err=pcall(function()
  local _,root=character()
  local phase=roundUIActive()
  if not phase then
   visibleSince=nil;inactiveSince=inactiveSince or os.clock()
   -- Live movement stops immediately; only latch a finished map after a
   -- persistent UI disappearance or an explicit dead/lobby state.
   if B.Round and (not inRound(P) or os.clock()-inactiveSince>=5) then endRound("Active round UI closed") end
  else
   inactiveSince=nil
   if not visibleSince then visibleSince=os.clock() end
  end
  if B.EndedHolder then
   if not B.EndedHolder:IsDescendantOf(WS) then
    B.EndedHolder=nil;B.EndedMap=nil;B.EndedLeftMap=false
   elseif root and not insideMap(B.EndedMap,root) then
    B.EndedLeftMap=true
   elseif root and B.EndedLeftMap and phase and visibleSince and os.clock()-visibleSince>=.75 and insideMap(B.EndedMap,root) then
    -- Some maps may reuse their instance; require actual departure and re-entry.
    B.EndedHolder=nil;B.EndedMap=nil;B.EndedLeftMap=false
   end
  end
  if B.Enabled and phase and root and not B.VoteBusy and not B.Yeet then
   if B.Round and not insideMap(B.Map,root) then
    outsideSince=outsideSince or os.clock();B.RoundOutside=true
    if os.clock()-outsideSince>=1.5 then endRound("Character left round map");outsideSince=nil end
   else outsideSince=nil;B.RoundOutside=false end
   if not B.RoundOutside and os.clock()-lastMap>.7 and visibleSince and os.clock()-visibleSince>=.75 then
    lastMap=os.clock()
    local map,holder
    if B.Round and B.Map and B.Coins and B.Coins.Parent==B.Map and B.Coins:IsDescendantOf(WS) then map,holder=B.Map,B.Coins else map,holder=findMap(root) end
    if holder and (B.Round or B.HasStartingCoin(holder)) then
     B.MissingAt=nil
     if not B.Round or lastHolder~=holder then
      log("ROUND_COINS_READY",map.Name.." (collection phase)")
      B.Round=true;lastHolder=holder;B.Map=map;B.Coins=holder;lowSamples=0;resetRound("Map entered "..map.Name)
      B.Stats.RoundsStarted=(B.Stats.RoundsStarted or 0)+1
     else B.Map=map;B.Coins=holder end
     pruneCoins(holder)
     if not B.LowPerformance then scanMap(root,holder) end
    elseif B.Round then
     B.MissingAt=B.MissingAt or os.clock()
     if os.clock()-B.MissingAt>C.MapGrace then endRound("Map ended");lastHolder=nil end
    end
   end
   if os.clock()-lastBag>.4 then
    lastBag=os.clock();local full,count,info,capacity=bag();B.BagInfo=info
    if capacity and capacity>0 then B.BagCapacity=capacity end
    if count~=nil then
     if B.Round and B.LastObservedCount~=nil and count>B.LastObservedCount then
      local increase=count-B.LastObservedCount
      B.Stats.ObservedTokens=(B.Stats.ObservedTokens or 0)+increase
      log("BAG_INCREASE",("delta=%d count=%d capacity=%s"):format(increase,count,tostring(B.BagCapacity or "?")))
     end
     B.LastObservedCount=count;B.Count=count
    end
    if B.Round and full and not B.Full then
     B.Full=true;B.FullCount=count;mode("SURVIVAL","Bag full "..info);B.Status="Survival";if B.ManualNoclip then setManualNoclip(false) end;log("BAG_FULL",info);save()
    elseif B.Round and B.Full and not full and count~=nil and (count==0 or (B.FullCount~=nil and count<B.FullCount)) then
     lowSamples+=1
     if lowSamples>=4 then endRound("Bag counter reset after full");lowSamples=0 end
    else lowSamples=0 end
   end
   B.MaybeAutoReset()
  end
  end)
  if not ok then
   B.MonitorErrors=(B.MonitorErrors or 0)+1
   log("ERROR","Round monitor: "..tostring(err))
   task.wait(1)
  end
  task.wait(.2)
 end
end)
-- Main worker
 task.spawn(function()
 while B.Alive do
  local ok,err=pcall(function()
  if B.VoteBusy or (B.ResetCharacter and P.Character==B.ResetCharacter and os.clock()-(B.ResetAttemptAt or 0)<3) then task.wait(.2)
  elseif B.LoopTarget or B.Preview or B.Yeet or os.clock()<(B.ManualTeleportUntil or 0) then task.wait(.1)
  elseif not B.Enabled then task.wait(.4)
  elseif not roundUIActive() then
   if B.TryStartupSafety() then task.wait(.08) else halt();B.Status=B.StartupStatus or "Waiting for next round";task.wait(.2) end
  else
   local _,root=character()
   if not root then B.Status="Waiting for character";task.wait(.6)
   elseif B.RoundOutside then halt();B.Status="Waiting for map position";task.wait(.3)
   elseif not B.Round or not B.Coins then
    if B.TryStartupSafety() then task.wait(.08) else halt();B.Status=B.StartupStatus or "Waiting for next round";task.wait(.15) end
   else
    local s=B.Serial
    if B.Mode=="SURVIVAL" then
     halt()
     local weapon=equipWhenFull()
     B.Status=weapon and ("Bag full - "..weapon.." equipped") or "Bag full - waiting"
     task.wait(.6)
    elseif B.Mode=="COLLECT" and B.NeedsEvade(root) then
     B.RunEscape(root,s)
    elseif B.Mode=="COLLECT" and B.TeleportWait(os.clock())>0 then
     if B.Flight or B.Moving or B.Handoff then halt() end
     B.Status=("Teleport delay: %.1fs"):format(B.TeleportWait(os.clock()))
     task.wait(math.min(.1,B.TeleportWait(os.clock())))
    elseif B.Mode=="COLLECT" then
     local coin,points,flightRoute=selectCoin(root,B.Coins,s)
     if coin and live(s) and coinOK(coin,B.Coins) and not B.NeedsEvade(root) then
      if not flightRoute and B.Flight then halt() end
      B.Stats.Routes+=1;B.Stats.MethodRoutes=B.Stats.MethodRoutes or {};B.Stats.MethodRoutes[B.MovementMode]=(B.Stats.MethodRoutes[B.MovementMode] or 0)+1;B.Status=flightRoute and (B.MethodLabel(B.MovementMode).." — collecting") or "Collecting snow tokens";log("TARGET_SELECTED",("distance=%.1f movement=%s rootY=%.1f coinY=%.1f"):format(dist(root.Position,coin.Position),flightRoute and "FLY" or "WALK",root.Position.Y,coin.Position.Y))
      local ok,result,nextCoin=followWatched(points,coin,B.Coins,s,flightRoute)
      if ok and result=="STUCK" and B.RecoverStuck and not flightRoute and live(s) and coinOK(coin,B.Coins) then
       local _,retryRoot=character()
       if retryRoot and not B.NeedsEvade(retryRoot) then
        B.Stats.Repath+=1;B.Status="Recalculating route";log("REPATH","Stuck; retrying current token")
        local retryPoints=route(retryRoot.Position,coin.Position,s,true,coin,B.Coins,function() return not B.NeedsEvade(retryRoot) end)
        if retryPoints and live(s) and coinOK(coin,B.Coins) then
         ok,result,nextCoin=followWatched(retryPoints,coin,B.Coins,s,false)
        end
       end
      end
      if ok then
       log("NAV_END",result)
       if result=="RETARGET" then
        if live(s) and coinOK(nextCoin,B.Coins) then B.PriorityCoin=nextCoin end
       elseif result=="REACHED" or result=="TARGET_REMOVED_NEAR" then
         B.Stats.Reached+=1
         if B.CollectionDelay>0 then
          halt();local deadline=os.clock()+B.CollectionDelay
          while live(s) and B.Mode=="COLLECT" and os.clock()<deadline do
           local _,delayRoot=character();if not delayRoot or B.NeedsEvade(delayRoot) then break end
           task.wait(math.min(.1,math.max(0,deadline-os.clock())))
          end
         end
       elseif result=="DANGER" then if coinOK(coin,B.Coins) then B.BadCoins[coin]=os.clock()+3 end
       elseif result=="NOT_COLLECTED" then
        B.Stats.PickupMisses=(B.Stats.PickupMisses or 0)+1;deferCoin(coin,result,4)
       elseif result=="HEIGHT_LIMIT" or result=="ALTITUDE_CHANGED" or result=="FLIGHT_STUCK" or result=="NO_ROUTE" then deferCoin(coin,result,4)
       elseif result=="STUCK" or result=="TIMEOUT" then deferCoin(coin,result,8) end
      else
       halt();B.WorkerErrors=(B.WorkerErrors or 0)+1
       if live(s) then deferCoin(coin,"follow error",8) end
       log("ERROR",result)
      end
      clearVisual()
     else
      if B.Flight or B.Moving or B.Handoff then halt() end
      if live(s) and B.NeedsEvade(root) then
       B.RunEscape(root,s)
      else
       if B.Enabled then
        if B.IsAirMode(B.MovementMode) and os.clock()<(B.FlightRecoveryUntil or 0) then B.Status="Flight recovering: height changed"
        elseif os.clock()<(B.ProtectionBlockedUntil or 0) then B.Status="Leaving coins near whitelisted players"
        else B.Status=B.IsAirMode(B.MovementMode) and (B.FlightNoRouteReason or "No safe flight route") or "Searching for snow tokens" end
       end
       task.wait(.18)
      end
     end
    else task.wait(.3) end
   end
  end
  end)
  if not ok then
   B.WorkerErrors=(B.WorkerErrors or 0)+1
   B.Serial+=1;B.PathBusy=false;halt();clearVisual()
   B.FlightRecoveryUntil=os.clock()+1
   log("ERROR","Farm worker recovered: "..tostring(err))
   if B.Enabled then B.Status="Recovering from worker error" end
   task.wait(1)
  end
  if B.Handoff then task.wait() else task.wait(.03) end
 end
end)
task.spawn(function() while B.Alive do task.wait(15);if B.Alive then save() end end end)
-- Direct-map gun discovery: the confirmed object is Workspace.<Map>.GunDrop (Part).
local function gunOK(gun)
 return gun and gun:IsA("BasePart") and gun.Name=="GunDrop" and gun:IsDescendantOf(WS)
end
local function findDroppedGun()
 if B.Map then
  local gun=B.Map:FindFirstChild("GunDrop")
  if gunOK(gun) then return gun end
 end
 for _,map in ipairs(WS:GetChildren()) do
  if map:IsA("Model") or map:IsA("Folder") then
   local gun=map:FindFirstChild("GunDrop")
   if gunOK(gun) then return gun end
  end
 end
 return nil
end
local gunOverlay
local function clearGunESP()
 if gunOverlay then
  gunOverlay.Highlight:Destroy();gunOverlay.Billboard:Destroy();gunOverlay=nil
 end
end
local function updateGunESP(gun)
 if not B.GunESP or B.LowPerformance or not gunOK(gun) then clearGunESP();return end
 if gunOverlay and gunOverlay.Gun~=gun then clearGunESP() end
 if not gunOverlay then
  local gold=Color3.fromRGB(255,211,65)
  local hl=Instance.new("Highlight")
  hl.Name="DriftGunESP";hl.Adornee=gun;hl.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
  hl.FillColor=gold;hl.OutlineColor=gold;hl.FillTransparency=.65;hl.OutlineTransparency=0;hl.Parent=gun
  local bb=Instance.new("BillboardGui")
  bb.Name="DriftGunLabel";bb.Adornee=gun;bb.AlwaysOnTop=true;bb.Size=UDim2.fromOffset(180,32)
  bb.StudsOffsetWorldSpace=Vector3.new(0,1.5,0);bb.MaxDistance=500;bb.Parent=PG
  local txt=Instance.new("TextLabel")
  txt.BackgroundTransparency=1;txt.Size=UDim2.fromScale(1,1);txt.Font=Enum.Font.GothamBold
  txt.TextColor3=gold;txt.TextStrokeTransparency=.2;txt.TextSize=13;txt.Parent=bb
  gunOverlay={Gun=gun,Highlight=hl,Billboard=bb,Text=txt}
 end
 local _,root=character()
 gunOverlay.Text.Text=root and ("DROPPED GUN | %d"):format(math.floor((gun.Position-root.Position).Magnitude+.5)) or "DROPPED GUN"
end
local function canPullGun(gun)
 return B.Alive and B.AutoGrabGun and inRound(P) and roleOf(P)=="innocent" and gunOK(gun) and not (B.Enabled and B.Full)
end
local function pullGun(gun)
 local _,root=character()
 if not root or not canPullGun(gun) then return false end
 -- Move only the drop locally, never the player. Server ownership may reject this.
 local original=gun.CFrame
 local destination=root.CFrame
 local moved,moveErr=pcall(function() gun.CFrame=destination end)
 local touched=false
 if type(firetouchinterest)=="function" and gunOK(gun) and root.Parent then
  local ok=pcall(function()
   firetouchinterest(root,gun,0)
   task.wait(.08)
   if gunOK(gun) and root.Parent then firetouchinterest(root,gun,1) end
  end)
  touched=ok
 end
 log("GUN_PULL",("moved=%s touch=%s"):format(tostring(moved),tostring(touched)))
 if not moved then log("GUN_PULL_ERROR",tostring(moveErr)) end
 task.wait(.5)
 local role=roleOf(P)
 local acquired=role=="hero" or role=="sheriff"
 -- Do not leave an uncollected drop in a locally modified position.
 if moved and gunOK(gun) and (gun.Position-destination.Position).Magnitude<1.5 then
  pcall(function() gun.CFrame=original end)
 end
 if acquired then log("GUN_PICKUP","Role="..tostring(role));if not B.Enabled then B.Status="Gun collected" end
 else log("GUN_PULL_UNCONFIRMED","Role="..tostring(role));if not B.Enabled then B.Status="Gun pull not confirmed" end end
 return acquired
end
task.spawn(function()
 local lastGun=nil
 local attempts=0
 local nextAttempt=0
 while B.Alive do
  if B.GunESP or B.AutoGrabGun then
   local gun=findDroppedGun()
   if gun~=lastGun then lastGun=gun;attempts=0;nextAttempt=0 end
   updateGunESP(gun)
   if canPullGun(gun) and attempts<2 and os.clock()>=nextAttempt then
    attempts+=1;nextAttempt=os.clock()+2
    if not B.Enabled then B.Status="Pulling dropped gun" end
    local ok,err=pcall(pullGun,gun)
    if not ok then log("GUN_PULL_ERROR",err) end
   end
  else
   clearGunESP();lastGun=nil;attempts=0;nextAttempt=0
  end
  task.wait(B.LowPerformance and .75 or .35)
 end
 clearGunESP()
end)
-- Lobby voting, using the confirmed VotePads hierarchy.
local function trim(value) return (value:gsub("^%s+",""):gsub("%s+$","")) end
local function voteOptions()
 local lobby=WS:FindFirstChild("Lobby")
 local pads=lobby and lobby:FindFirstChild("VotePads")
 local options={}
 if not pads then return options end
 for i=1,3 do
  local model=pads:FindFirstChild("VotePad"..i)
  local gui=model and model:FindFirstChild("VoteInfoGui")
  local container=gui and gui:FindFirstChild("Container")
  local nameLabel=container and container:FindFirstChild("MapName")
  local votesLabel=container and container:FindFirstChild("Votes")
  local pad=model and model:FindFirstChild("Pad")
  if gui and gui:IsA("SurfaceGui") and gui.Enabled and container and container:IsA("GuiObject") and container.Visible and nameLabel and nameLabel:IsA("TextLabel") and nameLabel.Visible and votesLabel and votesLabel:IsA("TextLabel") and votesLabel.Visible and pad and pad:IsA("BasePart") then
   local name=trim(nameLabel.Text)
   local votes=tonumber(votesLabel.Text:match("(%d+)"))
   if name~="" and name:lower()~="map name" and votes~=nil then
    table.insert(options,{Name=name,Pad=pad,Label=nameLabel,Gui=gui,Votes=votes,Index=i,VotesLabel=votesLabel})
   end
  end
 end
 return options
end
local function chooseVote(options)
 for preference in B.PreferredMaps:gmatch("[^,;]+") do
  local wanted=trim(preference):lower()
  for _,option in ipairs(options) do if option.Name:lower()==wanted then return option end end
 end
 return options[math.random(1,#options)]
end
local function nearVoteArea(option)
 local _,root=character()
 return root and option.Pad:IsDescendantOf(WS) and (root.Position-option.Pad.Position).Magnitude<=120 and math.abs(root.Position.Y-option.Pad.Position.Y)<=35
end
local function lobbyVoteArea(option)
 if nearVoteArea(option) then return true end
 local _,root=character()
 local lobby=WS:FindFirstChild("Lobby")
 if not root or not lobby or not option.Pad:IsDescendantOf(lobby) then return false end
 if lobby:IsA("Model") then
  local ok,box,size=pcall(function() return lobby:GetBoundingBox() end)
  if ok then
   local p=box:PointToObjectSpace(root.Position)
   if math.abs(p.X)<=size.X/2+8 and math.abs(p.Y)<=size.Y/2+8 and math.abs(p.Z)<=size.Z/2+8 then return true end
  end
 end
 -- A dead character in the lobby may spawn outside the old walking range.
 return P:GetAttribute("Alive")==false and (root.Position-option.Pad.Position).Magnitude<=300 and math.abs(root.Position.Y-option.Pad.Position.Y)<=70
end
local function voteStillOpen(option)
 local eligible=B.MultiVote and lobbyVoteArea(option) or nearVoteArea(option)
 return B.Alive and B.AutoVote and eligible and option.Gui.Enabled and option.Label.Visible and trim(option.Label.Text)==option.Name
end
local function walkVote(option)
 local h,r,ch=character()
 if not h or not voteStillOpen(option) then return false end
 halt()
 local points
 local path=PF:CreatePath({AgentRadius=2,AgentHeight=5,AgentCanJump=true,WaypointSpacing=4})
 local ok=pcall(function() path:ComputeAsync(r.Position,option.Pad.Position) end)
 if ok and path.Status==Enum.PathStatus.Success then points=path:GetWaypoints() end
 if not points or #points<2 then
  if not lineClear(r.Position,option.Pad.Position,option.Pad) then return false end
  points=direct(r.Position,option.Pad.Position)
 end
 local index=2;local jumped={};local started=os.clock();local stepStarted=started
 B.Moving=true
 while voteStillOpen(option) do
  RS.Heartbeat:Wait()
  local nh,nr,nc=character()
  if not nh or nc~=ch then halt();return false end
  h,r=nh,nr
  if dist(r.Position,option.Pad.Position)<1.4 and math.abs(r.Position.Y-option.Pad.Position.Y)<4.5 then
   halt();task.wait(.6);return true
  end
  if os.clock()-started>20 or os.clock()-stepStarted>5 then halt();return false end
  local wp=points[index]
  if wp and wp.Action==Enum.PathWaypointAction.Jump and not jumped[index] and dist(r.Position,wp.Position)<4 and h.FloorMaterial~=Enum.Material.Air then h.Jump=true;jumped[index]=true end
  if wp and dist(r.Position,wp.Position)<1.4 and math.abs(r.Position.Y-wp.Position.Y)<4.5 and (wp.Action~=Enum.PathWaypointAction.Jump or jumped[index] or h.FloorMaterial==Enum.Material.Air) then
   index+=1;stepStarted=os.clock();wp=points[index]
  end
  local delta=flat((wp and wp.Position or option.Pad.Position)-r.Position)
  B.Moving=true;B.Desired=delta.Magnitude>.05 and delta.Unit or Vector3.zero
 end
 halt();return false
end
-- Repeat only while the same lobby voting phase is open.
local function repeatVote(option)
 local total=0
 local initial=voteOptions()
 if #initial~=3 then return total,"Voting not open" end
 local function sameSlate()
  local current=voteOptions()
  if #current~=3 then return false end
  for i,entry in ipairs(initial) do
   if current[i].Name~=entry.Name or current[i].Pad~=entry.Pad then return false end
  end
  return true
 end
 local function active()
  return B.Alive and B.AutoVote and B.MultiVote and sameSlate()
 end
 while active() do
  if not lobbyVoteArea(option) then return total,"Not in lobby" end
  local h,r,ch=character()
  if not h or not r then return total,"Waiting for character" end
  if B.ManualNoclip then setManualNoclip(false) end
  halt()
  local before=tonumber(option.VotesLabel.Text:match("(%d+)")) or 0
  local pad=option.Pad
  B.VoteStatus="Teleporting to "..option.Name;B.Status=B.VoteStatus
  log("VOTE_TELEPORT",option.Name)
  local height=pad.Size.Y/2+math.clamp(h.HipHeight+r.Size.Y/2,2,4)
  -- Approach the pad from above, then land with normal collisions.
  r.CFrame=pad.CFrame*CFrame.new(0,height+1.5,0)
  r.AssemblyLinearVelocity=Vector3.zero
  task.wait(.15)
  if not active() or not lobbyVoteArea(option) or P.Character~=ch then return total,"Voting closed" end
  r.CFrame=pad.CFrame*CFrame.new(0,height,0)
  r.AssemblyLinearVelocity=Vector3.zero
  local deadline=os.clock()+3
  local registered=false
  repeat
   task.wait(.1)
   if not active() or not lobbyVoteArea(option) or P.Character~=ch then return total,"Voting closed" end
   local count=tonumber(option.VotesLabel.Text:match("(%d+)")) or 0
   registered=count>before
  until registered or os.clock()>=deadline
  if not registered then log("VOTE_NO_INCREMENT",option.Name);return total,"Pad reached; no vote increase" end
  total+=1
  log("MULTI_VOTE",option.Name.." counter increased "..total)
  if not active() or not lobbyVoteArea(option) then return total,"Voting closed" end
  B.VoteStatus="Resetting after vote "..total;B.Status=B.VoteStatus
  log("VOTE_RESET",option.Name)
  h.Health=0
  task.wait(.2)
  if active() and P.Character==ch and h.Health>0 and lobbyVoteArea(option) then ch:BreakJoints() end
  local respawnDeadline=os.clock()+12
  local respawned=false
  repeat
   task.wait(.1)
   if not active() then return total,"Voting closed" end
   local newHumanoid,_,newCharacter=character()
   respawned=newHumanoid~=nil and newCharacter~=ch
  until respawned or os.clock()>=respawnDeadline
  if not respawned then log("VOTE_RESET_TIMEOUT",option.Name);return total,"Reset not confirmed" end
 end
 return total,"Voting ended"
end
task.spawn(function()
 local lastSlate=nil
 local attempts=0
 local chosen=nil
 local voted=false
 local lastMulti=B.MultiVote
 local lastAuto=B.AutoVote
 while B.Alive do
  if lastMulti~=B.MultiVote or lastAuto~=B.AutoVote then
   lastMulti=B.MultiVote;lastAuto=B.AutoVote;attempts=0;chosen=nil;voted=false
  end
  local options=voteOptions()
  local learned=false
  for _,option in ipairs(options) do
   local key=option.Name:lower()
   if not B.KnownMaps[key] and #option.Name<=80 then
    B.KnownMaps[key]=option.Name;B.MapCatalogRevision+=1;learned=true;log("MAP_DISCOVERED",option.Name)
   end
  end
  if learned then saveSettings() end
  local nearby=false
  for _,option in ipairs(options) do
   if (B.MultiVote and lobbyVoteArea(option)) or nearVoteArea(option) then nearby=true;break end
  end
  if inRound(P) and not nearby then
   lastSlate=nil;attempts=0;chosen=nil;voted=false;B.VoteOptions={};B.VoteStatus="Waiting for round to end"
  else
   B.VoteOptions=nearby and options or {}
   if nearby and #options==3 then
    local slate=options[1].Name.."|"..options[2].Name.."|"..options[3].Name
    if slate~=lastSlate then lastSlate=slate;attempts=0;chosen=nil;voted=false end
    if B.AutoVote and not B.Preview and not B.Yeet and not voted and attempts<2 then
     chosen=chosen or chooseVote(options)
     if voteStillOpen(chosen) then
      attempts+=1;B.Serial+=1;halt();B.VoteBusy=true;B.VoteStatus="Voting for "..chosen.Name;B.Status=B.VoteStatus
      log("MAP_VOTE_TARGET",chosen.Name)
      local multi=B.MultiVote
      local ok,reached,reason=pcall(multi and repeatVote or walkVote,chosen)
      halt();B.VoteBusy=false
      if multi then
       voted=(ok and type(reached)=="number" and reached>0) or attempts>=2
       if ok then B.VoteStatus=("%s (%d)"):format(reason or "Multi Vote ended",reached or 0)
       else B.VoteStatus="Multi Vote error";log("ERROR","Multi Vote: "..tostring(reached)) end
       B.Status=B.VoteStatus
      elseif ok and reached then
       voted=true;B.VoteStatus="Reached: "..chosen.Name;B.Status=B.VoteStatus;log("MAP_VOTE_PAD_REACHED",chosen.Name)
      else
       B.VoteStatus="Vote pad not reached";B.Status=B.VoteStatus
       if not ok then log("ERROR","Map vote: "..tostring(reached)) end
      end
     end
    elseif not B.AutoVote then B.VoteStatus="Auto Vote disabled" end
   else
    lastSlate=nil;attempts=0;chosen=nil;voted=false;B.VoteStatus=B.AutoVote and #options==3 and "Waiting: outside lobby area" or "Waiting for voting"
   end
  end
  task.wait(.9)
 end
 B.VoteBusy=false
end)
-- Optional client-only role overlay. Independent of collection and path visuals.
local roleColors={
 murderer=Color3.fromRGB(255,75,75),
 sheriff=Color3.fromRGB(85,155,255),
 hero=Color3.fromRGB(255,205,65),
 innocent=Color3.fromRGB(80,225,135)
}
local espItems={}
local function removeESP(player)
 local item=espItems[player]
 if item then
  item.Highlight:Destroy()
  item.Label:Destroy()
  espItems[player]=nil
 end
end
local function clearRoleESP()
 for player in pairs(espItems) do removeESP(player) end
end
local function updateRoleESP()
 if B.LowPerformance or not B.RoleESP then clearRoleESP();return end
 local seen={}
 for _,player in ipairs(Players:GetPlayers()) do
  local role=roleOf(player)
  local color=role and roleColors[role]
  local ch=player.Character
  local head=ch and ch:FindFirstChild("Head")
  local h=ch and ch:FindFirstChildOfClass("Humanoid")
  if player~=P and color and inRound(player) and ch and head and h and h.Health>0 then
   seen[player]=true
   local item=espItems[player]
   if item and item.Character~=ch then removeESP(player);item=nil end
   if not item then
    local highlight=Instance.new("Highlight")
    highlight.Name="DriftRoleESP";highlight.Adornee=ch
    highlight.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
    highlight.FillTransparency=.8;highlight.OutlineTransparency=.1;highlight.Parent=ch
    local billboard=Instance.new("BillboardGui")
    billboard.Name="DriftRoleLabel";billboard.Adornee=head;billboard.AlwaysOnTop=true
    billboard.Size=UDim2.fromOffset(170,34);billboard.StudsOffsetWorldSpace=Vector3.new(0,1.9,0);billboard.MaxDistance=300;billboard.Parent=PG
    local textLabel=Instance.new("TextLabel")
    textLabel.Size=UDim2.fromScale(1,1);textLabel.BackgroundTransparency=1
    textLabel.Font=Enum.Font.GothamBold;textLabel.TextSize=12;textLabel.TextStrokeTransparency=.25
    textLabel.TextWrapped=true;textLabel.Parent=billboard
    item={Character=ch,Highlight=highlight,Label=billboard,Text=textLabel}
    espItems[player]=item
   end
   item.Highlight.Enabled=B.ShowHighlights;item.Label.Enabled=B.ShowNames
   item.Highlight.FillColor=color;item.Highlight.OutlineColor=color
   item.Text.TextColor3=color
   item.Text.Text=player.Name.." | "..role:sub(1,1):upper()..role:sub(2)
  end
 end
 for player in pairs(espItems) do if not seen[player] then removeESP(player) end end
end
task.spawn(function()
 while B.Alive do
  if B.RoleESP and not B.LowPerformance then updateRoleESP() end
  task.wait(B.LowPerformance and .9 or .35)
 end
end)
-- Local position preview (not a replication exploit). The real character
-- stays at its original location; a local ghost is moved until commit/cancel.
local previewAction="DriftPreviewMove"
local previewKeys={Enum.KeyCode.W,Enum.KeyCode.A,Enum.KeyCode.S,Enum.KeyCode.D,Enum.KeyCode.Space,Enum.KeyCode.LeftControl,Enum.KeyCode.RightControl}
local function finishPreview(commit)
 local state=B.Preview
 if not state then return end
 B.Preview=nil
 CAS:UnbindAction(previewAction)
 local h,r,ch=character()
 local success=false
 local destination=state.Root and state.Root.Parent and state.Root.Position
 if commit and h and r and ch==state.Character and destination and (destination-state.Origin).Magnitude<=160 then
  if not state.Region or (state.Region:IsDescendantOf(WS) and insideMap(state.Region,state.Root)) then
   r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
   success=pcall(function() r.CFrame=CFrame.new(destination)*r.CFrame.Rotation end)
  end
 end
 for part,old in pairs(state.Hidden) do if part.Parent then pcall(function() part.LocalTransparencyModifier=old end) end end
 local camera=WS.CurrentCamera
 if camera then
  pcall(function()
   local subject=state.CameraSubject and state.CameraSubject.Parent and state.CameraSubject or (P.Character and P.Character:FindFirstChildOfClass("Humanoid"))
   if subject then camera.CameraSubject=subject end
   camera.CameraType=state.CameraType
  end)
 end
 if state.Ghost then state.Ghost:Destroy() end
 B.ManualTeleportUntil=os.clock()+1;B.FlightExpectedY=nil;B.FlightRecoveryUntil=nil
 B.Status=commit and (success and "Preview committed" or "Preview destination unavailable") or "Preview cancelled"
 log("PREVIEW_END",B.Status)
end
B.CancelPreview=function() finishPreview(false) end
local function startPreview()
 if B.Preview or not B.Alive then return end
 if B.Yeet then B.Status="Stop yeet first";return end
 if B.VoteBusy or B.LoopTarget or B.SpectateTarget then B.Status="Stop voting/loop/spectate first";return end
 local h,r,ch=character()
 local camera=WS.CurrentCamera
 if not h or not r or not camera then B.Status="Wait for your character";return end
 B.Serial+=1;halt();clearVisual()
 if B.ManualNoclip then setManualNoclip(false) end
 local old=ch.Archivable
 local ok,ghost=pcall(function() ch.Archivable=true;return ch:Clone() end)
 ch.Archivable=old
 if not ok or not ghost then B.Status="Unable to create local preview";return end
 ghost.Name="DriftLocalPreview"
 for _,obj in ipairs(ghost:GetDescendants()) do
  if obj:IsA("LocalScript") or obj:IsA("Script") or obj:IsA("ModuleScript") or obj:IsA("Humanoid") or obj:IsA("Tool") then obj:Destroy()
  elseif obj:IsA("BasePart") then obj.Anchored=true;obj.CanCollide=false;obj.CanTouch=false;obj.CanQuery=false end
 end
 local root=ghost:FindFirstChild("HumanoidRootPart")
 if not root or not root:IsA("BasePart") then ghost:Destroy();B.Status="Preview root unavailable";return end
 local region=B.Round and B.Map or nil
 if not region then
  local lobby=WS:FindFirstChild("Lobby")
  if lobby and lobby:IsA("Model") and insideMap(lobby,r) then region=lobby end
 end
 local hidden={}
 for _,part in ipairs(ch:GetDescendants()) do if part:IsA("BasePart") then hidden[part]=part.LocalTransparencyModifier;part.LocalTransparencyModifier=1 end end
 ghost.Parent=WS
 local state={Ghost=ghost,Root=root,Character=ch,Origin=r.Position,Region=region,Hidden=hidden,CameraSubject=camera.CameraSubject,CameraType=camera.CameraType,Keys={},Offset=ghost:GetPivot():ToObjectSpace(root.CFrame)}
 B.Preview=state
 camera.CameraType=Enum.CameraType.Custom;camera.CameraSubject=root
 CAS:BindActionAtPriority(previewAction,function(_,inputState,input)
  if B.Preview~=state then return Enum.ContextActionResult.Pass end
  local key=input.KeyCode
  if inputState==Enum.UserInputState.End or inputState==Enum.UserInputState.Cancel then state.Keys[key]=nil
  elseif inputState==Enum.UserInputState.Begin and not UIS:GetFocusedTextBox() then state.Keys[key]=true end
  return UIS:GetFocusedTextBox() and Enum.ContextActionResult.Pass or Enum.ContextActionResult.Sink
 end,false,Enum.ContextActionPriority.High.Value+1,table.unpack(previewKeys))
 B.Status="Preview: WASD / Space / Ctrl"
 log("PREVIEW_START","Local ghost; real character unchanged")
end
local function togglePreview()
 if B.Preview then finishPreview(true) else startPreview() end
end
table.insert(B.Connections,RS.RenderStepped:Connect(function(dt)
 local state=B.Preview
 if not state then return end
 local h,r,ch=character()
 if not B.Alive or not h or ch~=state.Character or not state.Root.Parent or (state.Region and not state.Region:IsDescendantOf(WS)) then finishPreview(false);return end
 h:Move(Vector3.zero,false);h.Jump=false
 local camera=WS.CurrentCamera
 if not camera then return end
 if UIS:GetFocusedTextBox() then table.clear(state.Keys);return end
 local dir=Vector3.new(camera.CFrame.LookVector.X,0,camera.CFrame.LookVector.Z)
 local side=Vector3.new(camera.CFrame.RightVector.X,0,camera.CFrame.RightVector.Z)
 if dir.Magnitude>.01 then dir=dir.Unit else dir=Vector3.new(0,0,-1) end
 if side.Magnitude>.01 then side=side.Unit else side=Vector3.new(1,0,0) end
 local k=state.Keys
 local delta=dir*((k[Enum.KeyCode.W] and 1 or 0)-(k[Enum.KeyCode.S] and 1 or 0))+side*((k[Enum.KeyCode.D] and 1 or 0)-(k[Enum.KeyCode.A] and 1 or 0))+Vector3.new(0,(k[Enum.KeyCode.Space] and 1 or 0)-((k[Enum.KeyCode.LeftControl] or k[Enum.KeyCode.RightControl]) and 1 or 0),0)
 if delta.Magnitude>.01 then
  local nextPos=state.Root.Position+delta.Unit*math.clamp(B.WalkSpeed,16,60)*math.min(dt,.1)
  if (nextPos-state.Origin).Magnitude<=160 then
   local previous=state.Ghost:GetPivot()
   local facing=Vector3.new(dir.X,0,dir.Z)
   state.Ghost:PivotTo(CFrame.lookAt(nextPos,nextPos+facing)*state.Offset:Inverse())
   if state.Region and not insideMap(state.Region,state.Root) then state.Ghost:PivotTo(previous) end
  end
 end
end))
-- GUI | Drift 2.0 dashboard
-- One-shot camera alignment uses normal Tool activation only.
-- No persistent camera lock, remote interception or through-wall firing.
do
 local shotBind="DriftVisibleShotV276"
 local function status(message)
  B.AimStatus=message
  log("VISIBLE_SHOT",message)
 end
 local function cancel()
  pcall(function() RS:UnbindFromRenderStep(shotBind) end)
  B.AimPending=false
 end
 B.CancelAim=cancel
 local function visible(camera,root,ch,part)
  if not camera or not part or not part:IsA("BasePart") or not part.Parent then return false end
  local _,onScreen=camera:WorldToViewportPoint(part.Position)
  if not onScreen then return false end
  local params=RaycastParams.new()
  params.FilterType=Enum.RaycastFilterType.Exclude
  params.FilterDescendantsInstances={P.Character,visuals}
  params.IgnoreWater=true
  for _,origin in ipairs({camera.CFrame.Position,root.Position}) do
   local delta=part.Position-origin
   if delta.Magnitude>.01 then
    local hit=WS:Raycast(origin,delta,params)
    if hit and not hit.Instance:IsDescendantOf(ch) then return false end
   end
  end
  return true
 end
 function B:ShootVisible()
  if not B.Alive or not B.AimEnabled or B.AimPending or B.Preview or B.Yeet or B.SpectateTarget or B.VoteBusy then return end
  if os.clock()-(B.LastAimAttempt or -math.huge)<.5 then return end
  B.LastAimAttempt=os.clock()
  local role=roleOf(P)
  if not inRound(P) or (role~="sheriff" and role~="hero") then status("Sheriff or Hero only");return end
  local h,root,ch=character()
  if not h then status("Character unavailable");return end
  local gun
  for _,tool in ipairs(ch:GetChildren()) do if weaponKind(tool)=="Gun" then gun=tool;break end end
  if not gun or not gun.Enabled then status("Equip a ready gun first");return end
  local camera=WS.CurrentCamera
  if not camera then status("Camera unavailable");return end
  local targetPlayer,targetPart
  for _,player in ipairs(Players:GetPlayers()) do
   if player~=P and roleOf(player)=="murderer" and inRound(player) then
    local targetChar=player.Character
    local targetHum=targetChar and targetChar:FindFirstChildOfClass("Humanoid")
    if targetHum and targetHum.Health>0 then
     for _,name in ipairs({"UpperTorso","Torso","HumanoidRootPart","Head"}) do
      local part=targetChar:FindFirstChild(name)
      if visible(camera,root,targetChar,part) then targetPlayer=player;targetPart=part;break end
     end
    end
    if targetPart then break end
   end
  end
  if not targetPart then status("No visible murderer");return end
  B.AimPending=true
  local frame=0;local started=os.clock()
  RS:BindToRenderStep(shotBind,Enum.RenderPriority.Camera.Value+1,function()
   local ok,err=pcall(function()
    local currentHum,currentRoot,currentChar=character()
    if not B.Alive or not B.AimEnabled or not currentHum or currentChar~=ch or gun.Parent~=ch or not gun.Enabled or not inRound(P) or (roleOf(P)~="sheriff" and roleOf(P)~="hero") or roleOf(targetPlayer)~="murderer" or not inRound(targetPlayer) or targetPlayer.Character~=targetPart.Parent or WS.CurrentCamera~=camera or B.Preview or B.SpectateTarget or B.VoteBusy or os.clock()-started>.3 then
     cancel();status("Shot cancelled");return
    end
    if not visible(camera,currentRoot,targetPart.Parent,targetPart) then cancel();status("Target obstructed");return end
    local origin=camera.CFrame.Position
    local mouse=UIS:GetMouseLocation()
    local ray=camera:ViewportPointToRay(mouse.X,mouse.Y)
    local cursorDirection=camera.CFrame:VectorToObjectSpace(ray.Direction)
    if (targetPart.Position-origin).Magnitude<.1 then cancel();return end
    -- Align the cursor ray (not simply the camera centre) with the visible target.
    camera.CFrame=CFrame.lookAt(origin,targetPart.Position)*CFrame.lookAt(Vector3.zero,cursorDirection):Inverse()
    frame+=1
    if frame>=2 then
     cancel()
     gun:Activate()
     status("Shot requested")
    end
   end)
   if not ok then cancel();status("Shot error: "..tostring(err)) end
  end)
 end
end
local function buildGUI()
 local theme={
  bg=Color3.fromRGB(17,19,21),side=Color3.fromRGB(20,23,25),surface=Color3.fromRGB(26,30,32),
  line=Color3.fromRGB(46,51,54),accent=Color3.fromRGB(72,228,155),accentDark=Color3.fromRGB(25,62,46),
  white=Color3.fromRGB(239,242,240),muted=Color3.fromRGB(152,160,163),off=Color3.fromRGB(63,69,73),
  amber=Color3.fromRGB(235,174,79)
 }
 local function new(class,parent,props)
  local obj=Instance.new(class)
  for k,v in pairs(props or {}) do obj[k]=v end
  obj.Parent=parent
  return obj
 end
 local function round(obj,r) new("UICorner",obj,{CornerRadius=UDim.new(0,r or 8)}) end
 local function stroke(obj) new("UIStroke",obj,{Color=theme.line,Thickness=1}) end
 local function connect(signal,fn) table.insert(B.Connections,signal:Connect(fn)) end
 local function label(parent,value,x,y,w,h,size,color,font)
  return new("TextLabel",parent,{BackgroundTransparency=1,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
   Text=value,TextColor3=color or theme.white,TextSize=size or 14,Font=font or Enum.Font.GothamMedium,
   TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
 end
 local function button(parent,value,x,y,w,h,color)
  local b=new("TextButton",parent,{Text=value,TextColor3=theme.white,TextSize=14,Font=Enum.Font.GothamMedium,
   AutoButtonColor=false,BackgroundColor3=color or theme.surface,BorderSizePixel=0,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h)})
  round(b,8);return b
 end
 local gui=new("ScreenGui",nil,{Name="DriftV276",ResetOnSpawn=false,IgnoreGuiInset=false,DisplayOrder=1000000,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
 -- Prefer the executor's overlay layer; ordinary PlayerGui remains a fallback.
 local parent
 if type(gethui)=="function" then
  local ok,layer=pcall(gethui)
  if ok and typeof(layer)=="Instance" then
   local attached=pcall(function() gui.Parent=layer end)
   if attached then parent=layer end
  end
 end
 if not parent then
  local ok=pcall(function() gui.Parent=game:GetService("CoreGui") end)
  if ok then parent=gui.Parent end
 end
 if not parent then gui.Parent=PG end
 B.Gui=gui
 local panel=new("Frame",gui,{Size=UDim2.fromOffset(680,440),Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),
  BackgroundColor3=theme.bg,BorderSizePixel=0,Active=true,ClipsDescendants=true})
 round(panel,12);stroke(panel)
 local scaler=new("UIScale",panel,{Scale=1})
 local sidebar=new("Frame",panel,{Size=UDim2.fromOffset(160,440),BackgroundColor3=theme.side,BorderSizePixel=0})
 new("Frame",sidebar,{Position=UDim2.fromOffset(159,0),Size=UDim2.fromOffset(1,440),BackgroundColor3=theme.line,BorderSizePixel=0})
 local emblem=label(sidebar,"≈",22,12,110,48,48,theme.accent,Enum.Font.GothamBold)
 emblem.TextXAlignment=Enum.TextXAlignment.Center
 local logo=label(sidebar,"DRIFT",12,54,136,31,24,theme.white,Enum.Font.GothamBlack)
 logo.TextXAlignment=Enum.TextXAlignment.Center
 label(sidebar,"v2.7.6",20,405,125,22,12,theme.muted)
 local main=new("Frame",panel,{Position=UDim2.fromOffset(160,0),Size=UDim2.fromOffset(520,440),BackgroundTransparency=1})
 local title=label(main,"Farm",20,14,160,42,27,theme.white,Enum.Font.GothamBold)
 title.Active=true;logo.Active=true;emblem.Active=true
 local statePill=button(main,"Paused",190,22,92,27,theme.surface);statePill.Active=false;statePill.TextSize=12
 local minimize=button(main,"−",471,15,32,32,theme.surface);minimize.TextSize=23;stroke(minimize)
 local footer=new("Frame",main,{Position=UDim2.fromOffset(18,382),Size=UDim2.fromOffset(484,40),BackgroundColor3=theme.surface,BorderSizePixel=0})
 round(footer,8);stroke(footer)
 local dot=new("Frame",footer,{Position=UDim2.fromOffset(12,15),Size=UDim2.fromOffset(10,10),BackgroundColor3=theme.muted,BorderSizePixel=0})
 round(dot,10)
 local footerText=label(footer,"Ready",30,0,438,40,13,theme.muted)
 local pages,navs,switches={},{},{}
 local activeTab="Farm"
 for i,name in ipairs({"Farm","Visuals","Player","Target","Combat","Voting","Premium","Settings"}) do
  local nav=button(sidebar,name,12,102+(i-1)*37,136,32,theme.side)
  nav.TextXAlignment=Enum.TextXAlignment.Left
  new("UIPadding",nav,{PaddingLeft=UDim.new(0,16)})
  navs[name]=nav
  local page=new("Frame",main,{Position=UDim2.fromOffset(18,66),Size=UDim2.fromOffset(484,305),BackgroundTransparency=1,Visible=name=="Farm"})
  pages[name]=page
  connect(nav.MouseButton1Click,function()
   activeTab=name
   for key,frame in pairs(pages) do frame.Visible=key==name end
   title.Text=name
  end)
 end
 local function refreshSwitch(row,value)
  row.Track.BackgroundColor3=value and theme.accent or theme.off
  row.Knob.Position=UDim2.fromOffset(value and 25 or 3,3)
 end
 local function switch(parent,y,name,getter,change,featured)
  local row=button(parent,"",0,y,484,44,featured and theme.accentDark or theme.surface)
  stroke(row)
  local switchLabel=label(row,name,13,0,370,44,featured and 16 or 14,theme.white,featured and Enum.Font.GothamBold or Enum.Font.GothamMedium)
  local track=new("Frame",row,{Position=UDim2.fromOffset(427,11),Size=UDim2.fromOffset(44,22),BackgroundColor3=theme.off,BorderSizePixel=0})
  round(track,12)
  local knob=new("Frame",track,{Position=UDim2.fromOffset(3,3),Size=UDim2.fromOffset(16,16),BackgroundColor3=theme.white,BorderSizePixel=0})
  round(knob,10)
  local entry={Track=track,Knob=knob,Get=getter}
  table.insert(switches,entry)
  refreshSwitch(entry,getter())
  connect(row.MouseButton1Click,function() change(not getter());refreshSwitch(entry,getter()) end)
  return row,switchLabel
 end
 local function setting(parent,y,name,key,after)
  return switch(parent,y,name,function() return B[key] end,function(value)
   B[key]=value
   if after then after(value) end
   saveSettings()
   log("SETTING",key.."="..tostring(value))
  end)
 end
 local function changeMovement(value)
  value=B.NormalizeMovementMode(value)
  if B.MovementMode==value then return end
  if B.StopYeet then B.StopYeet("Yeet stopped for movement change",true) end
  B.Serial+=1;halt();clearVisual();if B.ClearStartupSafety then B.ClearStartupSafety() end;B.FlightExpectedY=nil;B.FlightRecoveryUntil=nil;B.LastFlightClearance=nil;B.FlightNoRouteReason=nil;B.PriorityCoin=nil;B.BadCoins={};B.LastSwitch=0
  B.MovementMode=value;B.Status=B.Enabled and "Switching movement mode" or "Ready"
  saveSettings();log("MOVEMENT_MODE",value)
 end
 local farmScroll=new("ScrollingFrame",pages.Farm,{Size=UDim2.fromScale(1,1),CanvasSize=UDim2.fromOffset(0,600),ScrollBarThickness=4,BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y})
 local farm=new("Frame",farmScroll,{Size=UDim2.fromOffset(484,650),BackgroundTransparency=1,BorderSizePixel=0})
 do
  local controls=new("Frame",farmScroll,{Position=UDim2.fromOffset(0,54),Size=UDim2.fromOffset(474,300),BackgroundTransparency=1})
  local expanded=nil
  local rows={}
  local function changeTarget(value)
   if B.TargetMode==value then return end
   B.Serial+=1;halt();clearVisual();B.TargetMode=value;B.PriorityCoin=nil;B.LastSwitch=0
   saveSettings();log("TARGET_MODE",value)
  end
  local function dropdown(key,options,display,apply)
   local head=button(controls,"",0,0,474,38,theme.surface);stroke(head)
   local optionsUI={}
   connect(head.MouseButton1Click,function() if expanded==key then expanded=nil else expanded=key end;B.RefreshFarmControls() end)
   for _,entry in ipairs(options) do
    local id,name=entry[1],entry[2]
    local item=button(controls,name,0,0,474,32,theme.surface);item.Visible=false
    table.insert(optionsUI,{Row=item,Id=id})
    connect(item.MouseButton1Click,function() expanded=nil;apply(id);B.RefreshFarmControls() end)
   end
   table.insert(rows,{Head=head,Options=optionsUI,Key=key,Display=display})
  end
  dropdown("Method",B.Methods,function() return "Method: "..B.MethodLabel(B.MovementMode),B.MovementMode end,changeMovement)
  dropdown("Targets",B.TargetMethods,function() return "Targets: "..B.TargetLabel(B.TargetMode),B.TargetMode end,changeTarget)
  local function numeric(name,visible,get,set,delta,lo,hi)
   local row=new("Frame",controls,{Size=UDim2.fromOffset(474,38),BackgroundColor3=theme.surface,BorderSizePixel=0});round(row,8);stroke(row)
   label(row,name,12,0,270,38,13)
   local val=label(row,"",276,0,78,38,13,theme.accent);val.TextXAlignment=Enum.TextXAlignment.Center
   local minus=button(row,"−",361,4,48,30,theme.off);local plus=button(row,"+",418,4,48,30,theme.off)
   local function edit(direction)
    set(math.clamp(get()+delta*direction,lo,hi));saveSettings();B.RefreshFarmControls()
   end
   connect(minus.MouseButton1Click,function() edit(-1) end);connect(plus.MouseButton1Click,function() edit(1) end)
   table.insert(rows,{Row=row,Visible=visible,Refresh=function() val.Text=("%.2f"):format(get()):gsub("%.?0+$","") end})
  end
  local function always() return true end
  numeric("Farm walk speed",function() return not B.IsAirMode(B.MovementMode) end,function() return B.FarmWalkSpeed or (B.WalkOverride and B.WalkSpeed or 16) end,function(v) B.FarmWalkSpeed=v end,2,8,80)
  numeric("Flight speed",function() return B.IsAirMode(B.MovementMode) and B.MovementMode~="INSTANT" end,function() return C.FlySpeed end,function(v) C.FlySpeed=v end,2,12,60)
  numeric("Teleport delay (s)",function() return B.MovementMode=="INSTANT" end,function() return B.TeleportDelay end,function(v) B.TeleportDelay=math.floor(v*10+.5)/10 end,.5,0,10)
  numeric("Collection delay (s)",always,function() return B.CollectionDelay end,function(v) B.CollectionDelay=math.floor(v*10+.5)/10 end,.1,0,3)
  numeric("Target search radius",always,function() return C.MaxDistance end,function(v) C.MaxDistance=v end,10,20,300)
  numeric("Target timeout (s)",always,function() return B.CustomTimeout or (B.IsAirMode(B.MovementMode) and C.FlyTimeout or C.TargetTimeout) end,function(v) B.CustomTimeout=v;C.TargetTimeout=v;C.FlyTimeout=v end,5,5,60)
  local recovery=setting(controls,0,"Stuck Recovery","RecoverStuck")
  table.insert(rows,{Row=recovery,Visible=function() return B.MovementMode~="INSTANT" end})
  function B.RefreshFarmControls()
   local y=0
   for _,entry in ipairs(rows) do
    if entry.Head then
     local title,current=entry.Display()
     entry.Head.Text=title..(expanded==entry.Key and "  ▴" or "  ▾")
     entry.Head.Position=UDim2.fromOffset(0,y);y+=44
     for _,option in ipairs(entry.Options) do
      option.Row.Visible=expanded==entry.Key
      if option.Row.Visible then
       option.Row.Position=UDim2.fromOffset(0,y);y+=36
       option.Row.BackgroundColor3=option.Id==current and theme.accentDark or theme.surface
      end
     end
    else
     entry.Row.Visible=entry.Visible()
     if entry.Row.Visible then
      entry.Row.Position=UDim2.fromOffset(0,y);y+=entry.Row.Size.Y.Offset+6
      if entry.Refresh then entry.Refresh() end
     end
    end
   end
   controls.Size=UDim2.fromOffset(474,y)
   farm.Position=UDim2.fromOffset(0,y+54)
   farmScroll.CanvasSize=UDim2.fromOffset(0,y+54+farm.Size.Y.Offset+8)
  end
  B.RefreshFarmControls()
 end
 switch(farmScroll,0,"Auto Collect",function() return B.Enabled end,function(value)
  if value and B.StopYeet then B.StopYeet("Yeet stopped for farm",true) end
  B.Enabled=value;B.FlightExpectedY=nil;B.FlightRecoveryUntil=nil
  if B.Enabled then
   local full,count=bag();B.Count=count
   if B.Full and not full then B.Full=false;B.FullCount=nil end
   mode(B.Full and "SURVIVAL" or "COLLECT","User enabled");B.Status="Starting"
  else
   mode("IDLE","User disabled");halt();B.Status="Paused";clearVisual()
  end
  log("TOGGLE",value and "ON" or "OFF")
 end,true)
 setting(farm,0,"Avoid Murderer","AvoidMurderer")
 setting(farm,50,"Equip Weapon When Full","EquipFull")
 setting(farm,100,"Show Route","ShowPath",function(value) if not value then clearVisual() end end)
 setting(farm,150,"Auto Grab Gun (Pull)","AutoGrabGun")
 -- Farm whitelist and reset settings, kept independent of the Target tab.
 do
  setting(farm,200,"Avoid Whitelisted Players","AvoidWhitelist",B.InvalidateProtection)
  local radiusRow=new("Frame",farm,{Position=UDim2.fromOffset(0,250),Size=UDim2.fromOffset(474,40),BackgroundColor3=theme.surface,BorderSizePixel=0})
  round(radiusRow,8);stroke(radiusRow)
  label(radiusRow,"Player clearance",13,0,270,40,14)
  local radiusValue=label(radiusRow,tostring(B.AvoidRadius),296,0,64,40,14,theme.accent)
  radiusValue.TextXAlignment=Enum.TextXAlignment.Center
  local minus=button(radiusRow,"−",365,5,46,30,theme.off)
  local plus=button(radiusRow,"+",418,5,46,30,theme.off)
  local function changeRadius(delta)
   B.AvoidRadius=math.clamp(B.AvoidRadius+delta,8,40);radiusValue.Text=tostring(B.AvoidRadius);B.InvalidateProtection();saveSettings()
  end
  connect(minus.MouseButton1Click,function() changeRadius(-2) end)
  connect(plus.MouseButton1Click,function() changeRadius(2) end)
  setting(farm,300,"Reset Full Bag (Non-Murderer)","AutoResetFull")
  setting(farm,350,"Reset Before Round Ends (5s)","AutoResetEnd",B.ResetCountdown)
  local timerText=label(farm,"Timer not detected",4,398,470,23,12,theme.muted)
  B.RefreshResetLabel=function() timerText.Text=B.AutoResetEnd and B.ResetTimerStatus or "Round-end reset off" end
  setting(farm,426,"Round Start Safety","StartupSafety",function(value) if not value and B.StartupMoving then B.ClearStartupSafety();halt() end end)
  local whitelistTitle=label(farm,"Whitelist — select players to avoid",4,476,470,24,14,theme.white)
  local list=new("Frame",farm,{Position=UDim2.fromOffset(0,506),Size=UDim2.fromOffset(474,40),BackgroundTransparency=1})
  local function render()
   list:ClearAllChildren()
   local items,seen={},{}
   for _,other in ipairs(Players:GetPlayers()) do
    if other~=P then
     local id=tostring(other.UserId);seen[id]=true
     table.insert(items,{Id=id,Name=other.Name,Display=other.DisplayName,Online=true})
    end
   end
   for id,name in pairs(B.ProtectedPlayers) do if not seen[id] then table.insert(items,{Id=id,Name=name,Display=name,Online=false}) end end
   table.sort(items,function(a,b) if a.Online~=b.Online then return a.Online end;return a.Name:lower()<b.Name:lower() end)
   local count=0
   for _ in pairs(B.ProtectedPlayers) do count+=1 end
   whitelistTitle.Text=("Whitelist (%d) — select players to avoid"):format(count)
   for i,entry in ipairs(items) do
    local selected=B.ProtectedPlayers[entry.Id]~=nil
    local row=button(list,(selected and "✓  " or "+  ")..entry.Display.." (@"..entry.Name..")"..(entry.Online and "" or " · offline"),0,(i-1)*39,474,34,selected and theme.accentDark or theme.surface)
    row.TextXAlignment=Enum.TextXAlignment.Left;row.TextTruncate=Enum.TextTruncate.AtEnd
    new("UIPadding",row,{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,8)})
    row.MouseButton1Click:Connect(function()
     if not B.Alive then return end
     if B.ProtectedPlayers[entry.Id] then B.ProtectedPlayers[entry.Id]=nil else B.ProtectedPlayers[entry.Id]=entry.Name end
     B.InvalidateProtection();saveSettings();render()
    end)
   end
   if #items==0 then label(list,"No players available",4,0,460,30,12,theme.muted) end
   list.Size=UDim2.fromOffset(474,math.max(40,#items*39))
   farm.Size=UDim2.fromOffset(484,514+list.Size.Y.Offset)
   if B.RefreshFarmControls then B.RefreshFarmControls() end
  end
  connect(Players.PlayerAdded,function() task.defer(render) end)
  connect(Players.PlayerRemoving,function() task.defer(function() if B.Alive then render() end end) end)
  render()
 end
 local visual=pages.Visuals
 setting(visual,0,"Role ESP","RoleESP",function(value) if value then updateRoleESP() else clearRoleESP() end end)
 setting(visual,50,"Player Names & Roles","ShowNames",function() updateRoleESP() end)
 setting(visual,100,"Role Outlines","ShowHighlights",function() updateRoleESP() end)
 setting(visual,150,"Dropped Gun ESP","GunESP",function(value) if not value then clearGunESP() end end)
 label(visual,"Role colours",4,205,470,22,13,theme.muted)
 local names={"murderer","sheriff","hero","innocent"}
 for i,role in ipairs(names) do
  local x=((i-1)%2)*242+4
  local y=233+math.floor((i-1)/2)*36
  local swatch=new("Frame",visual,{Position=UDim2.fromOffset(x,y+8),Size=UDim2.fromOffset(12,12),BackgroundColor3=roleColors[role],BorderSizePixel=0})
  round(swatch,4)
  label(visual,role:sub(1,1):upper()..role:sub(2),x+23,y,202,28,14)
 end
 local capturingKey,capturingNoclip,capturingPreview=false,false,false
 -- Target tab: persistent selection, live search, and Fisher Yeet (credit @ItzOnlyFisher).
 do
 local targetPage=pages.Target
 local selectedPlayerId=nil
 local pickerOpen=false
 local friendCache={}
 local playerSelect=button(targetPage,"+  Choose player",0,0,320,40,theme.surface)
 stroke(playerSelect);playerSelect.TextXAlignment=Enum.TextXAlignment.Left
 playerSelect.TextTruncate=Enum.TextTruncate.AtEnd
 new("UIPadding",playerSelect,{PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)})
 local playerTeleport=button(targetPage,"Teleport",329,0,155,40,theme.accentDark);stroke(playerTeleport)
 local loopButton=button(targetPage,"Loop Teleport: OFF",0,48,238,38,theme.surface);stroke(loopButton)
 local spectateButton=button(targetPage,"Spectate: OFF",246,48,238,38,theme.surface);stroke(spectateButton)
 local yeetButton=button(targetPage,"Yeet player",0,94,238,34,theme.surface);stroke(yeetButton)
 local yeetStop=button(targetPage,"Stop yeet",246,94,238,34,theme.surface);stroke(yeetStop)
 local targetSearch=new("TextBox",targetPage,{Position=UDim2.fromOffset(0,48),Size=UDim2.fromOffset(484,36),Visible=false,BackgroundColor3=theme.surface,BorderSizePixel=0,Text="",PlaceholderText="Search username or display name",PlaceholderColor3=theme.muted,TextColor3=theme.white,TextSize=13,Font=Enum.Font.GothamMedium,ClearTextOnFocus=false,TextXAlignment=Enum.TextXAlignment.Left})
 round(targetSearch,8);stroke(targetSearch)
 new("UIPadding",targetSearch,{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12)})
 local playerTpStatus=label(targetPage,"Select a player",4,136,475,36,12,theme.muted)
 local targets=new("ScrollingFrame",targetPage,{Position=UDim2.fromOffset(0,92),Size=UDim2.fromOffset(484,213),CanvasSize=UDim2.fromOffset(0,0),Visible=false,Active=true,ScrollingEnabled=true,ClipsDescendants=true,ScrollBarThickness=5,BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y})
 local cameraSaved=nil
 local function refreshTargetButtons()
  loopButton.Text=B.LoopTarget and "Loop Teleport: ON" or "Loop Teleport: OFF"
  spectateButton.Text=B.SpectateTarget and "Spectate: ON" or "Spectate: OFF"
  loopButton.BackgroundColor3=B.LoopTarget and theme.accentDark or theme.surface
  spectateButton.BackgroundColor3=B.SpectateTarget and theme.accentDark or theme.surface
  yeetButton.Text=B.Yeet and "Yeeting..." or "Yeet player"
  yeetButton.BackgroundColor3=B.Yeet and theme.accentDark or theme.surface
  yeetStop.BackgroundColor3=B.Yeet and theme.accentDark or theme.surface
 end
 local function restoreTargetCamera()
  local state=cameraSaved;cameraSaved=nil
  if not state then return end
  local camera=WS.CurrentCamera
  if not camera then return end
  local own=P.Character and P.Character:FindFirstChildOfClass("Humanoid")
  pcall(function()
   camera.CameraSubject=state.Subject and state.Subject.Parent and state.Subject or own
   camera.CameraType=state.Type
  end)
 end
 B.RestoreTargetCamera=restoreTargetCamera
 -- Only the force and connection created here are removed. Never destroy unrelated movers.
 -- A single, short action is initiated manually; no looping or mass targeting.
 local function stopYeet(reason,restorePosition)
  local state=B.Yeet
  if not state then return end
  B.Yeet=nil
  if state.Connection then state.Connection:Disconnect() end
  if state.Thrust then pcall(function() state.Thrust:Destroy() end) end
  if P.Character==state.Character and state.Root.Parent then
   pcall(function()
    local alive=state.Humanoid.Parent and state.Humanoid.Health>0
    if restorePosition and alive and B.Serial==state.Serial and inRound(P)==state.InRound then
     state.Root.CFrame=state.Origin
    end
    state.Root.AssemblyLinearVelocity=Vector3.zero
    state.Root.AssemblyAngularVelocity=Vector3.zero
   end)
  end
  playerTpStatus.Text=reason or "Yeet stopped"
  refreshTargetButtons()
  log("YEET_STOP",reason)
 end
 B.StopYeet=stopYeet
 local function yeetConflict()
  if B.Enabled or B.Flight or B.VoteBusy or B.AutoVote then return "Pause auto farm and voting first" end
  if B.Preview or B.LoopTarget or B.SpectateTarget then return "Stop preview, loop and spectate first" end
  if B.AimPending then return "Wait for current shot to finish" end
  if B.ManualNoclip then return "Turn off noclip first" end
  if B.AntiFling then return "Turn off Anti-Fling first" end
  if os.clock()<(B.ManualTeleportUntil or 0) then return "Wait for teleport to settle" end
 end
 local function startYeet(other)
  if B.Yeet or not B.Alive then return end
  if not other or other==P or other.Parent~=Players then playerTpStatus.Text="Choose a player first";return end
  local conflict=yeetConflict()
  if conflict then playerTpStatus.Text=conflict;return end
  local h,r,ch=character()
  local targetCh=other.Character
  local targetRoot=targetCh and targetCh:FindFirstChild("HumanoidRootPart")
  local targetHum=targetCh and targetCh:FindFirstChildOfClass("Humanoid")
  if not h or not r or r.Anchored or h.SeatPart then playerTpStatus.Text="Your character is unavailable";return end
  if not targetRoot or not targetHum or targetHum.Health<=0 then playerTpStatus.Text="Target is respawning";return end
  B.Serial+=1;halt();clearVisual()
  local state={Character=ch,Root=r,Humanoid=h,Origin=r.CFrame,InRound=inRound(P),TargetRound=inRound(other),Serial=B.Serial,Started=os.clock()}
  B.Yeet=state
  local ok,err=pcall(function()
   local force=Instance.new("BodyThrust")
   state.Thrust=force;force.Name="DriftYeetForce"
   force.Force=Vector3.new(99999,99999,99999);force.Location=Vector3.zero;force.Parent=r
   state.Connection=RS.Heartbeat:Connect(function()
    if B.Yeet~=state then return end
    local stepOK,stepErr=pcall(function()
     if not B.Alive or B.Serial~=state.Serial or inRound(P)~=state.InRound or inRound(other)~=state.TargetRound then stopYeet("Yeet interrupted by round change",false);return end
     if P.Character~=ch or not r.Parent or h.Health<=0 or r.Anchored or h.SeatPart then stopYeet("Your character changed",false);return end
     if other.Parent~=Players or other.Character~=targetCh or not targetRoot.Parent or targetHum.Health<=0 then stopYeet("Target unavailable",true);return end
     if yeetConflict() then stopYeet("Yeet interrupted by another feature",true);return end
     if os.clock()-state.Started>=2 then stopYeet("Yeet finished",true);return end
     r.CFrame=targetRoot.CFrame*CFrame.new(math.random(-2,2),math.random(-1,1),math.random(-2,2))
     force.Location=Vector3.zero
     r.AssemblyAngularVelocity=Vector3.new(math.random(-9999,9999),math.random(-9999,9999),math.random(-9999,9999))
    end)
    if not stepOK then log("ERROR","Yeet: "..tostring(stepErr));stopYeet("Yeet interrupted",true) end
   end)
  end)
  if not ok then log("ERROR","Yeet start: "..tostring(err));stopYeet("Yeet failed to start",true);return end
  playerTpStatus.Text="Yeeting "..other.Name.." (2 seconds)"
  refreshTargetButtons();log("YEET_START",other.Name)
 end
 connect(yeetButton.MouseButton1Click,function()
  startYeet(selectedPlayerId and Players:GetPlayerByUserId(selectedPlayerId))
 end)
 connect(yeetStop.MouseButton1Click,function() stopYeet("Yeet stopped",true) end)
 connect(P.CharacterRemoving,function() stopYeet("Character respawning",false) end)
 local function stopTarget()
  stopYeet("Yeet stopped",true)
  B.LoopTarget=false;B.SpectateTarget=false;restoreTargetCamera();refreshTargetButtons()
 end
 local function updatePlayerSelection()
  local other=selectedPlayerId and Players:GetPlayerByUserId(selectedPlayerId)
  if not other then selectedPlayerId=nil end
  playerSelect.Text=(pickerOpen and "−  " or "+  ")..(other and (other.DisplayName.."  (@"..other.Name..")") or "Choose player")
  playerSelect.TextTruncate=Enum.TextTruncate.AtEnd
  playerTeleport.BackgroundColor3=other and theme.accentDark or theme.surface
  refreshTargetButtons()
 end
 local function setPickerOpen(open)
  pickerOpen=open
  playerSelect.Size=UDim2.fromOffset(open and 484 or 320,40)
  targetSearch.Visible=open;targets.Visible=open
  for _,control in ipairs({playerTeleport,loopButton,spectateButton,yeetButton,yeetStop,playerTpStatus}) do control.Visible=not open end
  updatePlayerSelection()
 end
 local function friendFirst(a,b)
  local af=friendCache[a.UserId]==true
  local bf=friendCache[b.UserId]==true
  if af~=bf then return af end
  return a.Name:lower()<b.Name:lower()
 end
 local function renderPlayerList(excludeId)
  if not B.Alive or not pickerOpen then return end
  local scroll=targets.CanvasPosition
  targets:ClearAllChildren()
  local list={}
  local query=targetSearch.Text:lower():gsub("^%s+",""):gsub("%s+$",""):gsub("^@","")
  for _,other in ipairs(Players:GetPlayers()) do
   if other~=P and other.UserId~=excludeId and (query=="" or other.Name:lower():find(query,1,true) or other.DisplayName:lower():find(query,1,true)) then table.insert(list,other) end
  end
  table.sort(list,friendFirst)
  for i,other in ipairs(list) do
   local id=other.UserId
   local prefix=friendCache[id]==true and "Friend · " or ""
   local row=button(targets,prefix..other.DisplayName.."  (@"..other.Name..")",0,(i-1)*42,474,37,id==selectedPlayerId and theme.accentDark or theme.surface)
   row.TextXAlignment=Enum.TextXAlignment.Left;row.TextTruncate=Enum.TextTruncate.AtEnd
   new("UIPadding",row,{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12)})
   row.MouseButton1Click:Connect(function()
    if not B.Alive or other.Parent~=Players then return end
    if selectedPlayerId~=id then stopTarget() end
    selectedPlayerId=id;playerTpStatus.Text="Target selected"
    setPickerOpen(false)
   end)
  end
  if #list==0 then label(targets,query=="" and "No other players in this server" or "No matching players",8,0,460,35,13,theme.muted) end
  targets.CanvasSize=UDim2.fromOffset(0,math.max(35,#list*42))
  targets.CanvasPosition=Vector2.new(0,math.clamp(scroll.Y,0,math.max(0,targets.CanvasSize.Y.Offset-targets.AbsoluteSize.Y)))
 end
 local friendRefreshRunning,friendRefreshAgain=false,false
 local function refreshFriends()
  if friendRefreshRunning then friendRefreshAgain=true;return end
  friendRefreshRunning=true
  task.defer(function()
   repeat
    friendRefreshAgain=false
    local result={}
    -- Friendship queries yield; keep search and selection responsive.
    local ok,found=pcall(function() return P:GetFriendsInServerAsync() end)
    if ok and type(found)=="table" then
     for _,other in ipairs(found) do if other.Parent==Players then result[other.UserId]=true end end
    else
     for _,other in ipairs(Players:GetPlayers()) do
      if not B.Alive then break end
      if other~=P then
       local success,isFriend=pcall(function() return P:IsFriendsWithAsync(other.UserId) end)
       if not success then success,isFriend=pcall(function() return P:IsFriendsWith(other.UserId) end) end
       if success and isFriend and other.Parent==Players then result[other.UserId]=true end
      end
     end
    end
    if B.Alive then friendCache=result;renderPlayerList() end
   until not B.Alive or not friendRefreshAgain
   friendRefreshRunning=false
  end)
 end
 connect(playerSelect.MouseButton1Click,function()
  if not B.Alive then return end
  setPickerOpen(not pickerOpen)
  if pickerOpen then
   targets.CanvasPosition=Vector2.zero;targetSearch.Text=""
   renderPlayerList();refreshFriends()
  end
 end)
 connect(targetSearch:GetPropertyChangedSignal("Text"),function() targets.CanvasPosition=Vector2.zero;renderPlayerList() end)
 connect(Players.PlayerAdded,function() if pickerOpen then renderPlayerList();refreshFriends() end end)
 connect(Players.PlayerRemoving,function(other)
  friendCache[other.UserId]=nil
  if selectedPlayerId==other.UserId then
   stopTarget();selectedPlayerId=nil;updatePlayerSelection();playerTpStatus.Text="Selected player left"
  end
  renderPlayerList(other.UserId)
 end)
 local function moveToTarget(other,looping)
  if B.Yeet then return false,"Stop yeet first" end
  if B.Preview then return false,"Close position preview first" end
  if not other or other==P then return false,"Choose a player first" end
  local targetCharacter=other.Character
  local targetRoot=targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
  local targetHumanoid=targetCharacter and targetCharacter:FindFirstChildOfClass("Humanoid")
  local h,r=character()
  if not h or not r then return false,"Wait for your character to spawn" end
  if not targetRoot or not targetHumanoid or targetHumanoid.Health<=0 then return false,"Target is respawning" end
  if B.VoteBusy then return false,"Wait until automatic voting finishes" end
  if not looping then B.Serial+=1;halt();clearVisual() end
  B.ManualTeleportUntil=os.clock()+3
  B.FlightExpectedY=nil;B.FlightRecoveryUntil=nil;B.PriorityCoin=nil
  r.AssemblyLinearVelocity=Vector3.zero;r.AssemblyAngularVelocity=Vector3.zero
  local destination=(targetRoot.CFrame*CFrame.new(0,0,3.5)).Position
  local ok,err=pcall(function() r.CFrame=CFrame.new(destination)*r.CFrame.Rotation end)
  if not ok then log("ERROR","Player teleport: "..tostring(err));return false,"Teleport failed" end
  if not looping then B.Status="Teleported to "..other.Name;log("PLAYER_TELEPORT",other.Name) end
  return true,looping and ("Following "..other.Name) or ("Teleported to "..other.Name)
 end
 connect(playerTeleport.MouseButton1Click,function()
  if not B.Alive then return end
  local other=selectedPlayerId and Players:GetPlayerByUserId(selectedPlayerId)
  local _,message=moveToTarget(other,false);playerTpStatus.Text=message
 end)
 connect(loopButton.MouseButton1Click,function()
  if B.Yeet then playerTpStatus.Text="Stop yeet first";return end
  if B.Preview then playerTpStatus.Text="Close position preview first";return end
  if not selectedPlayerId then playerTpStatus.Text="Choose a player first";return end
  B.LoopTarget=not B.LoopTarget
  if B.LoopTarget then B.Serial+=1;halt();clearVisual()
  else B.ManualTeleportUntil=nil;playerTpStatus.Text="Loop stopped" end
  refreshTargetButtons()
 end)
 connect(spectateButton.MouseButton1Click,function()
  if B.Yeet then playerTpStatus.Text="Stop yeet first";return end
  if B.Preview then playerTpStatus.Text="Close position preview first";return end
  if not selectedPlayerId then playerTpStatus.Text="Choose a player first";return end
  B.SpectateTarget=not B.SpectateTarget
  if B.SpectateTarget then
   local camera=WS.CurrentCamera
   if camera then cameraSaved={Subject=camera.CameraSubject,Type=camera.CameraType} end
  else restoreTargetCamera();playerTpStatus.Text="Spectate stopped" end
  refreshTargetButtons()
 end)
 task.spawn(function()
  while B.Alive do
   if B.LoopTarget or B.SpectateTarget then
    local other=selectedPlayerId and Players:GetPlayerByUserId(selectedPlayerId)
    if not other then stopTarget()
    else
     if B.LoopTarget then
      local _,message=moveToTarget(other,true);playerTpStatus.Text=message
     end
     if B.SpectateTarget then
      local camera=WS.CurrentCamera
      local h=other.Character and other.Character:FindFirstChildOfClass("Humanoid")
      if camera and h and h.Health>0 then
       if not cameraSaved then cameraSaved={Subject=camera.CameraSubject,Type=camera.CameraType} end
       camera.CameraType=Enum.CameraType.Custom;camera.CameraSubject=h
       if not B.LoopTarget then playerTpStatus.Text="Spectating "..other.Name end
      elseif not B.LoopTarget then playerTpStatus.Text="Waiting for target respawn" end
     end
    end
   end
   task.wait(.25)
  end
 end)
 setPickerOpen(false)
 end -- Target tab
 local player=new("ScrollingFrame",pages.Player,{Size=UDim2.fromScale(1,1),CanvasSize=UDim2.fromOffset(0,490),ScrollBarThickness=4,BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y})
 setting(player,0,"Anti-AFK","AntiAFK")
 setting(player,50,"Anti-Fling","AntiFling",function(value) if value and B.StopYeet then B.StopYeet("Yeet stopped for Anti-Fling",true) end end)
 local _,noclipLabel=switch(player,100,"Noclip",function() return B.ManualNoclip or B.Flight~=nil end,function(value)
  if B.Flight then return end
  setManualNoclip(value)
 end)
 local noclipKeyButton=button(player,"Noclip Key: "..B.NoclipKey,0,150,484,35,theme.surface);stroke(noclipKeyButton)
 connect(noclipKeyButton.MouseButton1Click,function()
  capturingNoclip=not capturingNoclip;capturingKey=false;capturingPreview=false;B.CaptureAim=false
  noclipKeyButton.Text=capturingNoclip and "Press a key (Esc cancels)" or ("Noclip Key: "..B.NoclipKey)
 end)
 local playerSliderActive=nil
 local playerSliderRefresh={}
 local function playerSlider(y,name,field,flag,minValue,maxValue)
  local row=new("Frame",player,{Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(484,62),BackgroundColor3=theme.surface,BorderSizePixel=0})
  round(row,8);stroke(row)
  label(row,name,13,4,264,24,14)
  local valueText=label(row,"",281,4,90,24,13,theme.accent);valueText.TextXAlignment=Enum.TextXAlignment.Right
  local enabled=button(row,"OFF",385,5,86,23,theme.off);enabled.TextSize=11
  local bar=button(row,"",13,36,458,14,theme.off)
  local filled=new("Frame",bar,{Size=UDim2.fromScale(.3,1),BackgroundColor3=theme.accent,BorderSizePixel=0});round(filled,7)
  local knob=new("Frame",bar,{Size=UDim2.fromOffset(18,18),AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.3,.5),BackgroundColor3=theme.white,BorderSizePixel=0});round(knob,10)
  local function refreshSlider()
   local ratio=math.clamp((B[field]-minValue)/(maxValue-minValue),0,1)
   filled.Size=UDim2.fromScale(ratio,1);knob.Position=UDim2.fromScale(ratio,.5)
   valueText.Text=("%d"):format(math.floor(B[field]+.5))
   enabled.Text=B[flag] and "ON" or "OFF"
   enabled.BackgroundColor3=B[flag] and theme.accentDark or theme.off
   enabled.TextColor3=B[flag] and theme.accent or theme.white
  end
  local function updateSlider(x)
   local ratio=math.clamp((x-bar.AbsolutePosition.X)/math.max(1,bar.AbsoluteSize.X),0,1)
   B[field]=math.floor(minValue+ratio*(maxValue-minValue)+.5)
   refreshSlider();updatePlayerOverrides()
  end
  connect(bar.InputBegan,function(input)
   if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
    playerSliderActive=updateSlider;updateSlider(input.Position.X)
   end
  end)
  connect(enabled.MouseButton1Click,function() B[flag]=not B[flag];updatePlayerOverrides();refreshSlider();saveSettings() end)
  table.insert(playerSliderRefresh,refreshSlider);refreshSlider()
 end
 playerSlider(193,"Walk Speed","WalkSpeed","WalkOverride",8,80)
 playerSlider(260,"Jump Power","JumpPower","JumpOverride",0,150)
 local afkStatus=label(player,"Anti-AFK status: waiting for idle event",4,330,475,27,12,theme.muted)
 switch(player,365,"Desync (local preview)",function() return B.Preview~=nil end,function() togglePreview() end)
 local previewKeyButton=button(player,"Preview Key: "..B.PreviewKey,0,413,484,35,theme.surface);stroke(previewKeyButton)
 connect(previewKeyButton.MouseButton1Click,function()
  capturingPreview=not capturingPreview;capturingKey=false;capturingNoclip=false;B.CaptureAim=false
  previewKeyButton.Text=capturingPreview and "Press a key (Esc cancels)" or ("Preview Key: "..B.PreviewKey)
 end)
 local cancelPreviewButton=button(player,"Cancel Preview (no teleport)",0,453,484,32,theme.surface)
 connect(cancelPreviewButton.MouseButton1Click,function() finishPreview(false) end)
 local voting=pages.Voting
 setting(voting,0,"Auto Map Vote","AutoVote",function(value)
  if value and B.StopYeet then B.StopYeet("Yeet stopped for voting",true) end
  if not value then B.MultiVote=false;if B.VoteBusy then halt() end end
 end)
 setting(voting,49,"Multi Vote (reset and repeat)","MultiVote",function(value)
  if value and B.StopYeet then B.StopYeet("Yeet stopped for voting",true) end
  if value then B.AutoVote=true end
 end)
 label(voting,"Preferred maps (comma-separated)",4,96,475,20,13,theme.muted)
 local mapInput=new("TextBox",voting,{Position=UDim2.fromOffset(0,118),Size=UDim2.fromOffset(484,32),BackgroundColor3=theme.surface,BorderSizePixel=0,Text=B.PreferredMaps,PlaceholderText="Office 3, Train Station, House 2",PlaceholderColor3=theme.muted,TextColor3=theme.white,TextSize=13,Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left,ClearTextOnFocus=false})
 round(mapInput,8);stroke(mapInput);new("UIPadding",mapInput,{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12)})
 connect(mapInput.FocusLost,function() B.PreferredMaps=mapInput.Text:sub(1,250);mapInput.Text=B.PreferredMaps;saveSettings() end)
 local browseMaps=button(voting,"Browse known maps",0,155,484,30,theme.surface);stroke(browseMaps)
 label(voting,"Available maps",4,188,475,20,13,theme.muted)
 local mapRows={}
 for i=1,3 do mapRows[i]=label(voting,"—",10,210+(i-1)*21,462,20,14,theme.white) end
 local voteStatus=label(voting,"Waiting for voting",4,277,475,25,12,theme.accent)
 local mapPicker=new("Frame",voting,{Position=UDim2.fromOffset(0,0),Size=UDim2.fromScale(1,1),BackgroundColor3=theme.bg,BorderSizePixel=0,Visible=false,ZIndex=5})
 local pickerHeading=label(mapPicker,"Known maps",5,0,350,35,16,theme.white,Enum.Font.GothamBold)
 local backButton=button(mapPicker,"Back",388,0,96,34,theme.surface);stroke(backButton)
 label(mapPicker,"Select maps in preference order. Random fallback if unavailable.",5,40,474,25,11,theme.muted)
 local mapList=new("ScrollingFrame",mapPicker,{Position=UDim2.fromOffset(0,72),Size=UDim2.fromOffset(484,190),CanvasSize=UDim2.fromOffset(0,0),ScrollBarThickness=4,BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y})
 local pickerNote=label(mapPicker,"New maps are saved as they appear in voting.",5,269,474,26,11,theme.muted)
 local pickerRevision=-1
 local function preferences()
  local list={}
  for value in B.PreferredMaps:gmatch("[^,;]+") do
   value=trim(value)
   if value~="" then table.insert(list,value) end
  end
  return list
 end
 local function redrawPicker()
  local scroll=mapList.CanvasPosition
  mapList:ClearAllChildren()
  local names=knownMapList()
  local selected=preferences()
  pickerHeading.Text=("Known maps (%d)"):format(#names)
  for i,name in ipairs(names) do
   local position=nil
   for j,value in ipairs(selected) do if value:lower()==name:lower() then position=j;break end end
   local row=button(mapList,(position and ("✓ "..position.."  ") or "+  ")..name,0,(i-1)*38,474,33,position and theme.accentDark or theme.surface)
   row.TextColor3=position and theme.accent or theme.white;row.TextXAlignment=Enum.TextXAlignment.Left
   new("UIPadding",row,{PaddingLeft=UDim.new(0,12)})
   row.MouseButton1Click:Connect(function()
    local items=preferences();local found
    for j,value in ipairs(items) do if value:lower()==name:lower() then found=j;break end end
    if found then table.remove(items,found) else table.insert(items,name) end
    local nextValue=table.concat(items,", ")
    if #nextValue>250 then pickerNote.Text="Preference list is full.";return end
    B.PreferredMaps=nextValue;mapInput.Text=nextValue;saveSettings()
    pickerNote.Text="New maps are saved as they appear in voting."
    redrawPicker()
   end)
  end
  mapList.CanvasSize=UDim2.fromOffset(0,#names*38)
  mapList.CanvasPosition=Vector2.new(0,math.min(scroll.Y,math.max(0,#names*38-190)))
  pickerRevision=B.MapCatalogRevision
 end
 connect(browseMaps.MouseButton1Click,function() mapPicker.Visible=true;redrawPicker() end)
 connect(backButton.MouseButton1Click,function() mapPicker.Visible=false end)
 -- Combat controls and manual visual references.
 local combat=new("ScrollingFrame",pages.Combat,{Size=UDim2.fromScale(1,1),CanvasSize=UDim2.fromOffset(0,448),ScrollBarThickness=4,BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y})
 local crosshairGui=new("ScreenGui",gui.Parent,{Name="DriftManualCrosshair",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=999999,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,Enabled=B.CrosshairEnabled})
 local crosshairRoot=new("Frame",crosshairGui,{Size=UDim2.fromOffset(0,0),Position=UDim2.fromScale(.5,.5),BackgroundTransparency=1,ClipsDescendants=false})
 local lines={}
 for j=1,4 do
  lines[j]=new("Frame",crosshairRoot,{BorderSizePixel=0,BackgroundColor3=Color3.new(1,1,1)})
  new("UIStroke",lines[j],{Color=Color3.new(0,0,0),Thickness=1})
 end
 local colorNames={"White","Green","Cyan","Red","Yellow"}
 local crosshairColors={White=Color3.fromRGB(255,255,255),Green=Color3.fromRGB(72,228,155),Cyan=Color3.fromRGB(80,220,255),Red=Color3.fromRGB(255,80,80),Yellow=Color3.fromRGB(255,226,65)}
 local function updateCrosshair()
  crosshairGui.Enabled=B.CrosshairEnabled
  local length,gap=B.CrosshairSize,B.CrosshairGap
  local color=crosshairColors[B.CrosshairColor] or crosshairColors.White
  for _,line in ipairs(lines) do line.BackgroundColor3=color end
  lines[1].Size=UDim2.fromOffset(length,2);lines[1].Position=UDim2.fromOffset(-gap-length,-1)
  lines[2].Size=UDim2.fromOffset(length,2);lines[2].Position=UDim2.fromOffset(gap,-1)
  lines[3].Size=UDim2.fromOffset(2,length);lines[3].Position=UDim2.fromOffset(-1,-gap-length)
  lines[4].Size=UDim2.fromOffset(2,length);lines[4].Position=UDim2.fromOffset(-1,gap)
 end
 local fovCamera=nil;local originalFov=nil
 local function restoreCombatFov()
  if fovCamera and originalFov then pcall(function() fovCamera.FieldOfView=originalFov end) end
  fovCamera=nil;originalFov=nil
 end
 local function updateCombatFov()
  if not B.FovOverride then restoreCombatFov();return end
  local camera=WS.CurrentCamera
  if camera~=fovCamera then
   restoreCombatFov()
   if camera then fovCamera=camera;originalFov=camera.FieldOfView end
  end
  if camera and camera.FieldOfView~=B.CombatFov then camera.FieldOfView=B.CombatFov end
 end
 B.CleanupCombat=function() if B.CancelAim then B.CancelAim() end;restoreCombatFov();crosshairGui:Destroy() end
 setting(combat,0,"Custom Crosshair","CrosshairEnabled",updateCrosshair)
 local modeButton=button(combat,"Mode: "..B.CrosshairMode,0,49,238,37,theme.surface);stroke(modeButton)
 local colorButton=button(combat,"Colour: "..B.CrosshairColor,246,49,238,37,theme.surface);stroke(colorButton)
 colorButton.TextColor3=crosshairColors[B.CrosshairColor]
 connect(modeButton.MouseButton1Click,function()
  B.CrosshairMode=B.CrosshairMode=="Center" and "Cursor" or "Center"
  modeButton.Text="Mode: "..B.CrosshairMode;saveSettings()
 end)
 connect(colorButton.MouseButton1Click,function()
  local index=table.find(colorNames,B.CrosshairColor) or 1
  B.CrosshairColor=colorNames[index%#colorNames+1]
  colorButton.Text="Colour: "..B.CrosshairColor;colorButton.TextColor3=crosshairColors[B.CrosshairColor]
  updateCrosshair();saveSettings()
 end)
 local function combatStepper(y,name,field,minValue,maxValue,step,after)
  local row=new("Frame",combat,{Position=UDim2.fromOffset(0,y),Size=UDim2.fromOffset(484,40),BackgroundColor3=theme.surface,BorderSizePixel=0})
  round(row,8);stroke(row)
  label(row,name,13,0,270,40,14,theme.white)
  local value=label(row,tostring(B[field]),300,0,62,40,14,theme.accent)
  value.TextXAlignment=Enum.TextXAlignment.Center
  local minus=button(row,"−",365,5,50,30,theme.off)
  local plus=button(row,"+",420,5,50,30,theme.off)
  local function change(delta)
   B[field]=math.clamp(B[field]+delta,minValue,maxValue)
   value.Text=tostring(B[field]);after();saveSettings()
  end
  connect(minus.MouseButton1Click,function() change(-step) end)
  connect(plus.MouseButton1Click,function() change(step) end)
 end
 combatStepper(91,"Crosshair length","CrosshairSize",3,20,1,updateCrosshair)
 combatStepper(136,"Crosshair gap","CrosshairGap",0,15,1,updateCrosshair)
 setting(combat,181,"Custom Field of View","FovOverride",updateCombatFov)
 combatStepper(230,"Field of view","CombatFov",50,100,5,updateCombatFov)
 setting(combat,278,"Visible-target Shot","AimEnabled",function(value) if not value and B.CancelAim then B.CancelAim() end end)
 local aimKeyButton=button(combat,"Shot Key: "..B.AimKey,0,327,484,39,theme.surface);stroke(aimKeyButton)
 local aimStatus=label(combat,B.AimStatus,4,371,475,24,12,theme.muted)
 label(combat,"Equip gun, hide menu, then press key. No continuous lock.",4,399,475,24,12,theme.muted)
 connect(aimKeyButton.MouseButton1Click,function()
  B.CaptureAim=not B.CaptureAim;capturingKey=false;capturingNoclip=false;capturingPreview=false
  aimKeyButton.Text=B.CaptureAim and "Press a key (Esc cancels)" or ("Shot Key: "..B.AimKey)
 end)
 updateCrosshair();updateCombatFov()
 connect(RS.RenderStepped,function()
  if not B.Alive then return end
  if B.CrosshairEnabled then
   if B.CrosshairMode=="Cursor" then
    local pos=UIS:GetMouseLocation()
    crosshairRoot.Position=UDim2.fromOffset(pos.X,pos.Y)
   else crosshairRoot.Position=UDim2.fromScale(.5,.5) end
  end
  if B.FovOverride then updateCombatFov() end
 end)
 local premium=pages.Premium
 local premiumCard=new("Frame",premium,{Position=UDim2.fromOffset(0,0),Size=UDim2.fromOffset(484,110),BackgroundColor3=theme.surface,BorderSizePixel=0})
 round(premiumCard,8);stroke(premiumCard)
 label(premiumCard,"Premium",13,9,450,28,18,theme.accent,Enum.Font.GothamBold)
 label(premiumCard,"Not available yet",13,39,450,25,14,theme.white)
 label(premiumCard,"The current farm remains free while reliability is tested.",13,68,450,25,12,theme.muted)
 local settings=new("ScrollingFrame",pages.Settings,{Size=UDim2.fromScale(1,1),CanvasSize=UDim2.fromOffset(0,370),ScrollBarThickness=4,BackgroundTransparency=1,BorderSizePixel=0,ScrollingDirection=Enum.ScrollingDirection.Y})
 local speedRow=new("Frame",settings,{Size=UDim2.fromOffset(484,68),BackgroundColor3=theme.surface,BorderSizePixel=0})
 round(speedRow,8);stroke(speedRow)
 label(speedRow,"Flight Speed",13,4,325,26,14)
 local speedValue=label(speedRow,"36",350,4,121,26,13,theme.accent);speedValue.TextXAlignment=Enum.TextXAlignment.Right
 local track=button(speedRow,"",13,36,458,14,theme.off)
 local fill=new("Frame",track,{Size=UDim2.new(.5,0,1,0),BackgroundColor3=theme.accent,BorderSizePixel=0});round(fill,7)
 local thumb=new("Frame",track,{Size=UDim2.fromOffset(18,18),AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),BackgroundColor3=theme.white,BorderSizePixel=0});round(thumb,10)
 local function speedRefresh()
  local ratio=math.clamp((C.FlySpeed-12)/48,0,1)
  fill.Size=UDim2.new(ratio,0,1,0);thumb.Position=UDim2.fromScale(ratio,.5)
  speedValue.Text=("%d"):format(math.floor(C.FlySpeed+.5))
 end
 local sliding=false
 local function setSpeed(x)
  local ratio=math.clamp((x-track.AbsolutePosition.X)/math.max(1,track.AbsoluteSize.X),0,1)
  C.FlySpeed=math.floor(12+ratio*48+.5);speedRefresh()
 end
 connect(track.InputBegan,function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
   sliding=true;setSpeed(input.Position.X)
  end
 end)
 speedRefresh()
 setting(settings,78,"Low Performance Mode","LowPerformance",function(value)
  if value then clearVisual();clearRoleESP();clearGunESP() elseif B.RoleESP then updateRoleESP() end
 end)
 label(settings,"Reduces visual rendering for multi-client farming.",5,123,475,23,11,theme.muted)
 local saveConfig=button(settings,"Save Settings",0,156,236,39,theme.surface);stroke(saveConfig)
 local saveLog=button(settings,"Save Log",248,156,236,39,theme.surface);stroke(saveLog)
 local fileStatus=label(settings,"Preferences are saved per Roblox account.",4,200,475,24,12,theme.muted)
 setting(settings,281,"Show Status HUD","HudEnabled",function() if B.RefreshHUD then B.RefreshHUD() end end)
 local workerStatus=label(settings,"",4,330,475,24,12,theme.muted)
 local keybindButton=button(settings,"Toggle Key: "..B.ToggleKey,0,238,484,39,theme.surface);stroke(keybindButton)
 capturingKey=false
 connect(keybindButton.MouseButton1Click,function()
  capturingKey=not capturingKey;capturingNoclip=false;capturingPreview=false;B.CaptureAim=false
  keybindButton.Text=capturingKey and "Press a key (Esc cancels)" or ("Toggle Key: "..B.ToggleKey)
 end)
 connect(saveConfig.MouseButton1Click,function() fileStatus.Text=saveSettings() and "Settings saved." or "Settings storage unavailable.";log("MANUAL_CONFIG","Requested") end)
 connect(saveLog.MouseButton1Click,function() log("MANUAL_SAVE","Requested");save();fileStatus.Text=type(writefile)=="function" and "Movement log requested." or "Log storage unavailable." end)
 local floating=button(gui,"D",18,90,48,48,theme.accentDark)
 floating.AnchorPoint=Vector2.new(.5,.5);floating.Position=UDim2.fromScale(B.FloatX,B.FloatY);floating.ZIndex=100
 floating.TextColor3=theme.accent;floating.TextSize=24;floating.Font=Enum.Font.GothamBlack;floating.Visible=false;stroke(floating)
 local function screenDimensions()
  local camera=WS.CurrentCamera
  local v=gui.AbsoluteSize
  if v.X<1 or v.Y<1 then v=camera and camera.ViewportSize or Vector2.new(800,600) end
  return math.max(48,v.X),math.max(48,v.Y)
 end
 -- Independent status HUD, with a saved position and corner resize handle.
 do
  local hudGui=new("ScreenGui",gui.Parent,{Name="DriftHUDLayer",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=1000001,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
  B.HudGui=hudGui
  -- Use the full viewport, not the main hub safe-area inset.
  pcall(function() hudGui.ScreenInsets=Enum.ScreenInsets.None end)
  pcall(function() hudGui.ClipToDeviceSafeArea=false end)
  local function hudDimensions()
   local v=hudGui.AbsoluteSize
   if v.X<1 or v.Y<1 then local camera=WS.CurrentCamera;v=camera and camera.ViewportSize or Vector2.new(800,600) end
   return math.max(48,v.X),math.max(48,v.Y)
  end
  local hud=new("Frame",hudGui,{Name="DriftStatusHUD",BackgroundColor3=theme.bg,BackgroundTransparency=.06,BorderSizePixel=0,ZIndex=30,ClipsDescendants=true,Active=true,Visible=B.HudEnabled})
  round(hud,9);stroke(hud)
  local function hudText(parent,name,text,x,y,w,h,align,color,maxSize)
   local obj=new("TextLabel",parent,{Name=name,Text=text,Position=UDim2.fromScale(x,y),Size=UDim2.fromScale(w,h),BackgroundTransparency=1,TextColor3=color or theme.white,Font=Enum.Font.GothamMedium,TextScaled=true,TextXAlignment=align or Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=31})
   new("UITextSizeConstraint",obj,{MinTextSize=9,MaxTextSize=maxSize or 17})
   return obj
  end
  local header=hudText(hud,"Header","≈ DRIFT",.055,.025,.59,.13,Enum.TextXAlignment.Left,theme.accent,20)
  header.Font=Enum.Font.GothamBold;header.Active=true
  hudText(hud,"Version","v2.7.6",.65,.025,.29,.13,Enum.TextXAlignment.Right,theme.muted,12)
  new("Frame",hud,{Position=UDim2.fromScale(.05,.17),Size=UDim2.new(.90,0,0,1),BackgroundColor3=theme.line,BorderSizePixel=0,ZIndex=31})
  local values={}
  for i,name in ipairs({"Noclip","Auto Farm","Aim Assist","Anti-Fling","Players"}) do
   local y=.19+(i-1)*.118
   hudText(hud,name.."Label",name,.055,y,.42,.112,Enum.TextXAlignment.Left,theme.white,17)
   values[name]=hudText(hud,name.."Value","—",.49,y,.45,.112,Enum.TextXAlignment.Right,theme.muted,17)
  end
  new("Frame",hud,{Position=UDim2.fromScale(.05,.795),Size=UDim2.new(.90,0,0,1),BackgroundColor3=theme.line,BorderSizePixel=0,ZIndex=31})
  local footer=hudText(hud,"Performance","FPS: —   •   Ping: —",.055,.825,.80,.13,Enum.TextXAlignment.Left,theme.muted,13)
  local grip=new("TextButton",hud,{Name="ResizeHandle",Text="◢",TextSize=18,Font=Enum.Font.GothamBold,TextColor3=theme.accent,BackgroundTransparency=1,AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,-2,1,-2),Size=UDim2.fromOffset(22,22),ZIndex=33,AutoButtonColor=false})
  local gesture,pointer,startPos,startRect
  local fps,frames,frameTime=nil,0,0
  local lastScreen
  local function geometry()
   local w,h=hudDimensions()
   local maxW,maxH=math.max(20,math.min(520,w-8)),math.max(20,math.min(420,h-8))
   local width=math.clamp(B.HudW,math.min(190,maxW),maxW)
   local height=math.clamp(B.HudH,math.min(165,maxH),maxH)
   local x=math.clamp(B.HudX*w,0,math.max(0,w-width-4))
   local y=math.clamp(B.HudY*h,0,math.max(0,h-height-4))
   hud.Size=UDim2.fromOffset(width,height);hud.Position=UDim2.fromOffset(x,y)
   lastScreen=Vector2.new(w,h)
  end
  local function begin(input,kind)
   if not B.HudEnabled or gesture or (input.UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch) then return end
   gesture=kind;pointer=input
   startPos=Vector2.new(input.Position.X,input.Position.Y)
   startRect={X=hud.Position.X.Offset,Y=hud.Position.Y.Offset,W=hud.Size.X.Offset,H=hud.Size.Y.Offset}
  end
  connect(header.InputBegan,function(input) begin(input,"drag") end)
  connect(grip.InputBegan,function(input) begin(input,"resize") end)
  connect(UIS.InputChanged,function(input)
   if not gesture then return end
   if pointer.UserInputType==Enum.UserInputType.Touch then if input~=pointer then return end
   elseif input.UserInputType~=Enum.UserInputType.MouseMovement then return end
   local delta=Vector2.new(input.Position.X,input.Position.Y)-startPos
   local w,h=hudDimensions()
   if gesture=="drag" then
    B.HudX=(startRect.X+delta.X)/w;B.HudY=(startRect.Y+delta.Y)/h
   else
    B.HudX=startRect.X/w;B.HudY=startRect.Y/h
    B.HudW=math.clamp(startRect.W+delta.X,190,520);B.HudH=math.clamp(startRect.H+delta.Y,165,420)
   end
   geometry()
  end)
  connect(UIS.InputEnded,function(input)
   if not gesture or (pointer.UserInputType==Enum.UserInputType.Touch and input~=pointer) or (pointer.UserInputType~=Enum.UserInputType.Touch and input.UserInputType~=Enum.UserInputType.MouseButton1) then return end
   gesture=nil;pointer=nil
   local w,h=hudDimensions()
   B.HudX=hud.Position.X.Offset/w;B.HudY=hud.Position.Y.Offset/h
   B.HudW=math.clamp(hud.Size.X.Offset,190,520);B.HudH=math.clamp(hud.Size.Y.Offset,165,420)
   saveSettings()
  end)
  connect(RS.RenderStepped,function(dt)
   if not B.Alive or not B.HudEnabled then frames=0;frameTime=0;fps=nil;return end
   frames+=1;frameTime+=dt
   if frameTime>=1 then fps=math.floor(frames/frameTime+.5);frames=0;frameTime=0 end
  end)
  local function setValue(name,value,color)
   values[name].Text=value;values[name].TextColor3=color or theme.muted
  end
  local function refreshHUD()
   hud.Visible=B.HudEnabled
   if not B.HudEnabled then gesture=nil;pointer=nil;return end
   local w,h=hudDimensions()
   if not lastScreen or lastScreen.X~=w or lastScreen.Y~=h then geometry() end
   local noclip=B.ManualNoclip or B.Flight~=nil
   setValue("Noclip",B.Flight and "AUTO" or ((noclip and "ON" or "OFF").." ["..B.NoclipKey.."]"),noclip and theme.accent or theme.muted)
   local farm=B.Enabled and (B.Full and "Bag full" or (B.Evading and (B.Flight and B.Flight.Escape and "Avoiding (fly)" or "Avoiding") or B.StartupThreat and (B.StartupMoving and (B.Flight and B.Flight.Escape and "Avoiding (fly)" or "Avoiding") or "Danger nearby") or B.StartupMoving and "Startup safety" or not B.Round and (B.StartupStatus=="Awaiting verified map" and "Checking map" or B.StartupStatus=="No verified floor for startup movement" and "No safe floor" or B.StartupStatus=="No clear startup walking route" and "No safe route" or "Waiting") or (B.MovementMode=="FLY" and "Flying" or B.MovementMode=="WALK" and "Walking" or B.MethodLabel(B.MovementMode)))) or "Paused"
   setValue("Auto Farm",farm,B.Enabled and (B.Full and theme.amber or theme.accent) or theme.muted)
   setValue("Aim Assist",B.AimEnabled and ("ON ["..B.AimKey.."]") or "OFF",B.AimEnabled and theme.accent or theme.muted)
   local recent=B.AntiFling and os.clock()-B.LastFlingLog<2.5
   setValue("Anti-Fling",recent and "Triggered" or (B.AntiFling and "Active" or "OFF"),recent and theme.amber or (B.AntiFling and theme.accent or theme.muted))
   local ok,maxPlayers=pcall(function() return Players.MaxPlayers end)
   setValue("Players",("%d / %s"):format(#Players:GetPlayers(),ok and tostring(maxPlayers) or "—"),theme.white)
   local ping
   pcall(function() ping=game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue() end)
   footer.Text=("FPS: %s   •   Ping: %s"):format(fps and tostring(fps) or "—",type(ping)=="number" and ("%d ms"):format(math.floor(ping+.5)) or "—")
  end
  B.RefreshHUD=refreshHUD
  geometry();refreshHUD()
  task.spawn(function()
   while B.Alive do
    task.wait(B.LowPerformance and 1 or .25)
    if B.Alive then refreshHUD() end
   end
  end)
 end
 local function clampFloat()
  local w,h=screenDimensions()
  B.FloatX=math.clamp(B.FloatX,24/w,1-24/w)
  B.FloatY=math.clamp(B.FloatY,24/h,1-24/h)
  floating.Position=UDim2.fromScale(B.FloatX,B.FloatY)
 end
 local function showWindow(value)
  panel.Visible=value;floating.Visible=not value
  if not value then capturingKey=false;capturingNoclip=false;capturingPreview=false;B.CaptureAim=false;aimKeyButton.Text="Shot Key: "..B.AimKey;keybindButton.Text="Toggle Key: "..B.ToggleKey;noclipKeyButton.Text="Noclip Key: "..B.NoclipKey;previewKeyButton.Text="Preview Key: "..B.PreviewKey;clampFloat() end
 end
 connect(minimize.MouseButton1Click,function() showWindow(false) end)
 local drag,start,origin=false,nil,nil
 local floatDragging,floatMoved,floatStart,floatOrigin=false,false,nil,nil
 local function dragStart(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then drag=true;start=input.Position;origin=panel.Position end
 end
 connect(floating.InputBegan,function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
   floatDragging=true;floatMoved=false;floatStart=input.Position;floatOrigin=Vector2.new(B.FloatX,B.FloatY)
  end
 end)
 connect(title.InputBegan,dragStart);connect(logo.InputBegan,dragStart);connect(emblem.InputBegan,dragStart)
 connect(UIS.InputChanged,function(input)
  if input.UserInputType~=Enum.UserInputType.MouseMovement and input.UserInputType~=Enum.UserInputType.Touch then return end
  if floatDragging then
   local d=input.Position-floatStart
   if d.Magnitude>5 then floatMoved=true end
   if floatMoved then
    local w,h=screenDimensions()
    B.FloatX=floatOrigin.X+d.X/w;B.FloatY=floatOrigin.Y+d.Y/h;clampFloat()
   end
  elseif playerSliderActive then playerSliderActive(input.Position.X)
  elseif sliding then setSpeed(input.Position.X)
  elseif drag then
   local d=input.Position-start;panel.Position=UDim2.new(origin.X.Scale,origin.X.Offset+d.X,origin.Y.Scale,origin.Y.Offset+d.Y)
  end
 end)
 connect(UIS.InputEnded,function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
   drag=false
   if floatDragging then
    floatDragging=false
    if floatMoved then saveSettings() else showWindow(true) end
   end
   if sliding then sliding=false;saveSettings();log("FLIGHT_SPEED",C.FlySpeed) end
   if playerSliderActive then playerSliderActive=nil;saveSettings() end
  end
 end)
 connect(UIS.InputBegan,function(input,processed)
  if (capturingKey or capturingNoclip or capturingPreview or B.CaptureAim) and input.UserInputType==Enum.UserInputType.Keyboard then
   local key=input.KeyCode.Name
   if input.KeyCode~=Enum.KeyCode.Escape and input.KeyCode~=Enum.KeyCode.Unknown then
    if B.CaptureAim and key~=B.ToggleKey and key~=B.NoclipKey and key~=B.PreviewKey and not ({W=true,A=true,S=true,D=true,Space=true,LeftControl=true,RightControl=true})[key] then B.AimKey=key;saveSettings();log("AIM_KEYBIND",key)
    elseif capturingKey and key~=B.NoclipKey and key~=B.PreviewKey and key~=B.AimKey then B.ToggleKey=key;saveSettings();log("GUI_KEYBIND",key)
    elseif capturingNoclip and key~=B.ToggleKey and key~=B.PreviewKey and key~=B.AimKey then B.NoclipKey=key;saveSettings();log("NOCLIP_KEYBIND",key)
    elseif capturingPreview and key~=B.ToggleKey and key~=B.NoclipKey and key~=B.AimKey and not ({W=true,A=true,S=true,D=true,Space=true,LeftControl=true,RightControl=true})[key] then B.PreviewKey=key;saveSettings();log("PREVIEW_KEYBIND",key) end
   end
   capturingKey=false;capturingNoclip=false;capturingPreview=false;B.CaptureAim=false
   aimKeyButton.Text="Shot Key: "..B.AimKey
   keybindButton.Text="Toggle Key: "..B.ToggleKey;noclipKeyButton.Text="Noclip Key: "..B.NoclipKey;previewKeyButton.Text="Preview Key: "..B.PreviewKey
   return
  end
  if processed or UIS:GetFocusedTextBox() or input.UserInputType~=Enum.UserInputType.Keyboard then return end
  local key=input.KeyCode.Name
  if key==B.ToggleKey then showWindow(not panel.Visible)
  elseif key==B.NoclipKey and not B.Preview then setManualNoclip(not B.ManualNoclip)
  elseif key==B.PreviewKey then togglePreview()
  elseif key==B.AimKey and not panel.Visible then B:ShootVisible() end
 end)
 local function refresh()
  local camera=WS.CurrentCamera
  if camera then
   local v=camera.ViewportSize
   scaler.Scale=math.clamp(math.min((v.X-24)/680,(v.Y-24)/440),.32,1)
  end
  for name,nav in pairs(navs) do
   nav.BackgroundColor3=activeTab==name and theme.accentDark or theme.side
   nav.TextColor3=activeTab==name and theme.accent or theme.muted
  end
  for _,entry in ipairs(switches) do refreshSwitch(entry,entry.Get()) end
  for _,refreshSlider in ipairs(playerSliderRefresh) do refreshSlider() end
  noclipLabel.Text=B.Flight and "Noclip (automatic flight)" or "Noclip"
  if not capturingNoclip then noclipKeyButton.Text="Noclip Key: "..B.NoclipKey end
  if not capturingPreview then previewKeyButton.Text="Preview Key: "..B.PreviewKey end
  if not capturingKey then keybindButton.Text="Toggle Key: "..B.ToggleKey end
  if not B.CaptureAim then aimKeyButton.Text="Shot Key: "..B.AimKey end
  aimStatus.Text=B.AimStatus
  if B.RefreshResetLabel then B.RefreshResetLabel() end
  speedRow.Visible=B.IsAirMode(B.MovementMode) and B.MovementMode~="INSTANT"
  if B.RefreshFarmControls and activeTab=="Farm" and os.clock()>=(B.NextFarmControlsRefresh or 0) then B.NextFarmControlsRefresh=os.clock()+.5;B.RefreshFarmControls() end
  statePill.Text=not B.Enabled and "Paused" or (B.Full and "Bag Full" or "Active")
  statePill.BackgroundColor3=B.Enabled and theme.accentDark or theme.surface
  statePill.TextColor3=B.Enabled and theme.accent or theme.muted
  dot.BackgroundColor3=B.Enabled and theme.accent or theme.muted
  footerText.Text=B.Status
  voteStatus.Text=B.VoteStatus
  browseMaps.Text=("Browse known maps (%d)"):format(#knownMapList())
  if mapPicker.Visible and pickerRevision~=B.MapCatalogRevision then redrawPicker() end
  for i,row in ipairs(mapRows) do local option=B.VoteOptions[i];row.Text=option and (option.Name.."  |  Votes: "..option.Votes) or "—" end
  workerStatus.Text=("Farm: %d  |  Monitor: %d  |  Path timeouts: %d"):format(B.WorkerErrors or 0,B.MonitorErrors or 0,B.Stats.PathTimeouts or 0)
  afkStatus.Text=not B.AntiAFK and "Anti-AFK disabled" or (B.AfkError and "Anti-AFK error - see movement log" or ("Anti-AFK calls: "..B.AfkPulses))
 end
 refresh()
 task.spawn(function()
  while B.Alive do
   if panel.Visible then refresh() end
   task.wait(B.LowPerformance and .6 or .25)
  end
 end)
end
buildGUI()
function B:Destroy()
 if not self.Alive then return end
 self.Alive=false;self.Enabled=false;self.LoopTarget=false;self.SpectateTarget=false
 if self.StopYeet then pcall(self.StopYeet,"Drift closed",true) end
 if self.CleanupCombat then pcall(self.CleanupCombat) end
 if self.CancelPreview then pcall(self.CancelPreview) end
 if self.RestoreTargetCamera then pcall(self.RestoreTargetCamera) end
 self.Serial+=1;self.ScanSerial+=1;setManualNoclip(false);halt();restoreCharacterCollisions();restorePlayerOverrides()
 pcall(function() RS:UnbindFromRenderStep(bindName) end)
 for _,c in ipairs(self.Connections) do pcall(function() c:Disconnect() end) end
 log("SHUTDOWN","V2.7.6 stopped");save();saveSettings()
 clearRoleESP();clearGunESP()
 if self.Visuals then self.Visuals:Destroy() end
 if self.HudGui then self.HudGui:Destroy() end
 if self.Gui then self.Gui:Destroy() end
 if G.DriftFarm==self then G.DriftFarm=nil end
 if G.FisherCandyFarm==self then G.FisherCandyFarm=nil end
end
log("BOT_START","V2.7.6 ready; starts OFF; steering priority Character+1")
print("[Drift V2.7.6] Ready; enable AUTO COLLECT in the GUI")
print("[Drift V2.7.6] Log:",fname)
