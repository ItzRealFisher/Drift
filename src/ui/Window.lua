local function buildGUI()
-- @include ui/Theme.lua
-- @include ui/Components.lua
 local gui=new("ScreenGui",nil,{Name="DriftV@DRIFT_CODE@",ResetOnSpawn=false,IgnoreGuiInset=false,DisplayOrder=1000000,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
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
 label(sidebar,"v@DRIFT_VERSION@",20,405,125,22,12,theme.muted)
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
-- @include games/mm2/UI.lua
-- @include ui/StatusHUD.lua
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
