-- Drift legacy migration notice | V2.7.1
-- This is the compatibility entry point, not the main application.
local destination="https://raw.githubusercontent.com/ItzRealFisher/Drift/main/dist/Drift.lua"
local loader='loadstring(game:HttpGet("'..destination..'?t=" .. os.time()))()'
local G=type(getgenv)=="function" and getgenv() or _G
if type(G.DriftMigrationNoticeCleanup)=="function" then pcall(G.DriftMigrationNoticeCleanup) end
local player=game:GetService("Players").LocalPlayer
local playerGui=player:WaitForChild("PlayerGui")
local function new(class,parent,props)
 local obj=Instance.new(class)
 for k,v in pairs(props or {}) do obj[k]=v end
 obj.Parent=parent
 return obj
end
local theme={
 bg=Color3.fromRGB(17,22,20),surface=Color3.fromRGB(26,34,30),line=Color3.fromRGB(46,56,50),
 mint=Color3.fromRGB(67,222,160),accentDark=Color3.fromRGB(25,62,46),white=Color3.fromRGB(239,242,240),
 muted=Color3.fromRGB(171,181,175),off=Color3.fromRGB(35,41,38),black=Color3.fromRGB(12,35,24),
 amber=Color3.fromRGB(235,174,79)
}
local gui=new("ScreenGui",nil,{Name="DriftMigrationNotice",ResetOnSpawn=false,IgnoreGuiInset=true,DisplayOrder=1000002,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local parent
if type(gethui)=="function" then
 local ok,value=pcall(gethui)
 if ok and typeof(value)=="Instance" then parent=value end
end
if not parent then
 local ok,value=pcall(function() return game:GetService("CoreGui") end)
 if ok then parent=value end
end
if not parent then parent=playerGui end
local function attachTo(layer)
 return pcall(function()
  local previous=layer:FindFirstChild(gui.Name)
  if previous and previous~=gui then previous:Destroy() end
  gui.Parent=layer
 end)
end
if not attachTo(parent) then
 if not attachTo(playerGui) then gui:Destroy();warn("[Drift] Could not display migration notice. New URL: "..destination);return end
end
local closed,busy=false,false
local connections={}
local dispose
dispose=function(fromApplication)
 if closed or (fromApplication==true and busy) then return end
 closed=true
 for _,connection in ipairs(connections) do pcall(function() connection:Disconnect() end) end
 if gui.Parent then gui:Destroy() end
 if G.DriftMigrationNoticeCleanup==dispose then G.DriftMigrationNoticeCleanup=nil end
end
G.DriftMigrationNoticeCleanup=dispose
local function connect(signal,callback)
 table.insert(connections,signal:Connect(callback))
end
local function corner(obj,r) new("UICorner",obj,{CornerRadius=UDim.new(0,r or 9)}) end
local panel=new("Frame",gui,{BackgroundColor3=theme.bg,BorderSizePixel=0,AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),Size=UDim2.fromOffset(680,386),Active=true})
corner(panel,12)
new("UIStroke",panel,{Color=theme.line,Thickness=1})
local scale=new("UIScale",panel,{Scale=1})
local function refit()
 local camera=workspace.CurrentCamera
 local size=camera and camera.ViewportSize or Vector2.new(800,600)
 if size.X>0 and size.Y>0 then scale.Scale=math.min(1,math.max(.25,math.min((size.X-24)/680,(size.Y-24)/386))) end
end
refit()
local cameraConnection
local function watchCamera()
 if cameraConnection then cameraConnection:Disconnect();cameraConnection=nil end
 local camera=workspace.CurrentCamera
 if camera then
  cameraConnection=camera:GetPropertyChangedSignal("ViewportSize"):Connect(refit)
  table.insert(connections,cameraConnection)
 end
 refit()
end
connect(workspace:GetPropertyChangedSignal("CurrentCamera"),watchCamera)
watchCamera()
local function label(parent,text,x,y,w,h,size,color,font)
 return new("TextLabel",parent,{Text=text,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),TextSize=size,Font=font or Enum.Font.GothamMedium,TextColor3=color,BackgroundTransparency=1,TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true})
end
local function button(text,x,y,w,h,bg,fg)
 local b=new("TextButton",panel,{Text=text,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),TextSize=15,Font=Enum.Font.GothamSemibold,TextColor3=fg,BackgroundColor3=bg,BorderSizePixel=0,AutoButtonColor=true})
 corner(b,8);return b
end
label(panel,"≈ DRIFT",18,10,280,38,20,theme.mint,Enum.Font.GothamBold)
local version=label(panel,"V2.7.1",540,10,122,38,12,theme.muted);version.TextXAlignment=Enum.TextXAlignment.Right
new("Frame",panel,{Position=UDim2.fromOffset(18,55),Size=UDim2.fromOffset(644,1),BackgroundColor3=theme.line,BorderSizePixel=0})
label(panel,"Drift has moved!",18,68,644,32,20,theme.white,Enum.Font.GothamBold)
label(panel,"Drift now has its own dedicated repository. Update your saved loadstring to receive future updates.",18,104,644,44,14,theme.muted)
local card=new("Frame",panel,{Position=UDim2.fromOffset(18,154),Size=UDim2.fromOffset(644,60),BackgroundColor3=theme.surface,BorderSizePixel=0})
corner(card,8)
label(card,"ItzRealFisher/Drift",14,5,614,27,15,theme.white,Enum.Font.GothamBold)
label(card,"New official repository",14,31,614,23,13,theme.muted)
local copy=button("Copy New Loadstring",18,224,644,45,theme.mint,theme.black)
local close=button("Close",18,279,317,44,theme.off,theme.white)
local advance=button("Continue",345,279,317,44,theme.accentDark,theme.mint)
local status=label(panel,"Your existing settings will be preserved.",18,332,644,34,13,theme.muted)
status.TextXAlignment=Enum.TextXAlignment.Center
local manual=new("TextBox",panel,{Position=UDim2.fromOffset(18,154),Size=UDim2.fromOffset(644,60),BackgroundColor3=theme.surface,TextColor3=theme.white,TextSize=12,Font=Enum.Font.Code,Text=loader,TextWrapped=true,ClearTextOnFocus=false,MultiLine=false,BorderSizePixel=0,Visible=false})
corner(manual,8)
connect(copy.Activated,function()
 if closed then return end
 local clipboard=type(setclipboard)=="function" and setclipboard or type(toclipboard)=="function" and toclipboard
 if clipboard then
  local ok=pcall(clipboard,loader)
  if ok then copy.Text="Copied New Loadstring";status.Text="New loadstring copied.";status.TextColor3=theme.mint;return end
 end
 card.Visible=false;manual.Visible=true
 manual:CaptureFocus()
 pcall(function() manual.CursorPosition=#loader+1;manual.SelectionStart=1 end)
 status.Text="Clipboard unavailable. Select and copy the displayed loadstring.";status.TextColor3=theme.amber
end)
connect(close.Activated,dispose)
local function fail(message)
 if closed then return end
 busy=false;advance.Text="Retry";advance.Active=true
 status.Text="Unable to load Drift. Retry or copy the new loadstring.";status.TextColor3=theme.amber
 warn("[Drift migration] "..tostring(message))
end
connect(advance.Activated,function()
 if closed or busy then return end
 busy=true;advance.Text="Loading...";advance.Active=false
 status.Text="Fetching the new release...";status.TextColor3=theme.muted
 task.spawn(function()
  if closed then return end
  local ok,source=pcall(function() return game:HttpGet(destination.."?t="..os.time()) end)
  if closed then return end
  if not ok then fail(source);return end
  if type(source)~="string" or not source:match("^%s*%-%- Drift V%d+%.%d+%.%d+") then fail("Unexpected release response");return end
  if type(loadstring)~="function" then fail("Lua loader is unavailable");return end
  local compiled,fn,compileError=pcall(loadstring,source)
  if not compiled or type(fn)~="function" then fail(compileError or fn);return end
  if closed then return end
  -- Hide the notification while loading. If the application errors, restore it.
  gui.Enabled=false
  local ran,runtimeError=pcall(fn)
  if closed then return end
  if ran then dispose() else gui.Enabled=true;fail(runtimeError) end
 end)
end)
