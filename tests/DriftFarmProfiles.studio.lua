-- Drift V2.7.0: isolated algorithm checks for an authorised Roblox Studio test place.
-- Place this Script in ServerScriptService of a blank, owned Studio experience and press Play.
-- Uses native Vector3 only; does not load Drift, move avatars or interact with any game.
-- This is a snapshot of the two pure algorithm functions in commit 8dd4b168.
assert(game:GetService("RunService"):IsStudio(), "Studio only")
local B={CoinFailures={},MovementMode="WALK"}
function B.IsAirMode(value) return value~="WALK" and value~="SMART" end
local function flat(value) return Vector3.new(value.X,0,value.Z) end
local function lineClear() return true end -- isolated open-path ranking fixture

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

local goal=Vector3.new(20,3,0)
for _,method in ipairs({"FLY","TWEEN","GLIDE","INSTANT","FLOAT","CURVE"}) do
 local origin=Vector3.new(0,3,0)
 local profile=B.NewMotionProfile(method,origin,goal)
 local curved=false
 for _=1,120 do
  local nextPoint=B.MotionStep(profile,origin,goal,1/60,36)
  assert(math.abs(nextPoint.Y-3)<.001,method.." changed altitude")
  assert(method=="INSTANT" or (nextPoint-origin).Magnitude<=3.5001,method.." exceeded step bound")
  if math.abs(nextPoint.Z)>.01 then curved=true end
  origin=nextPoint
 end
 assert((origin-goal).Magnitude<.01,method.." did not arrive")
 assert(curved==(method=="CURVE"),method.." unexpected path shape")
 print("[Drift Studio]",method,"PASS")
end
local function candidates()
 return {{coin={Position=Vector3.new(10,3,0)},d=10},{coin={Position=Vector3.new(2,3,0)},d=2},{coin={Position=Vector3.new(5,3,0)},d=5}}
end
local root={Position=Vector3.new(0,3,0)}
B.TargetMode="Nearest";local list=candidates();B.RankTargets(list,root);assert(list[1].d==2 and list[3].d==10)
B.TargetMode="Random";list=candidates();B.RankTargets(list,root);local sum=0;for _,entry in ipairs(list) do sum+=entry.d end;assert(sum==17 and #list==3)
B.TargetMode="Planned";list=candidates();B.RankTargets(list,root);assert(list[1].d==2)
B.TargetMode="Adaptive";list=candidates();B.CoinFailures[list[2].coin]=3;B.RankTargets(list,root);assert(list[1].d==5)
print("[Drift Studio] Target ranking PASS")
print("[Drift Studio] Isolated algorithm checks complete. Character physics, UI and integration not covered.")
