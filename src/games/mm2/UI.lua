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
