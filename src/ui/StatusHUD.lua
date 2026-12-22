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
  hudText(hud,"Version","v@DRIFT_VERSION@",.65,.025,.29,.13,Enum.TextXAlignment.Right,theme.muted,12)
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
