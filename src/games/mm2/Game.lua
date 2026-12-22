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
local bindName="DriftSteerV@DRIFT_CODE@"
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
local visuals=Instance.new("Folder");visuals.Name="DriftV@DRIFT_CODE@Visuals";visuals.Parent=WS;B.Visuals=visuals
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
 local shotBind="DriftVisibleShotV@DRIFT_CODE@"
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
