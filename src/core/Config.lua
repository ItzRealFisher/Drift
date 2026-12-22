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
