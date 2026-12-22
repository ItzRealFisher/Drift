-- Run with Lua 5.4 from the repository root; no Roblox or network required.

local state={objects={},fetches=0,executions=0,queued={}}
local G={}
function getgenv() return G end
function typeof(x) return "Instance" end
function warn(...) end
local function signal()
 local sig={listeners={}}
 function sig:Connect(f)
  local c={active=true,f=f};function c:Disconnect() self.active=false end
  table.insert(self.listeners,c);return c
 end
 function sig:Fire()
  for _,c in ipairs(self.listeners) do if c.active then c.f() end end
 end
 return sig
end
local mt={}
mt.__index=function(obj,key)
 if key=="Activated" then local s=signal();rawset(obj,key,s);return s end
 if key=="Destroy" then return function(self) self.Parent=nil;self.destroyed=true end end
 if key=="GetPropertyChangedSignal" then return function() return signal() end end
 if key=="CaptureFocus" then return function(self) self.focused=true end end
 if key=="FindFirstChild" then return function(self,name)
  for _,o in ipairs(state.objects) do if o.Parent==self and o.Name==name and not o.destroyed then return o end end
 end end
 if key=="WaitForChild" then return function(self,name) return self:FindFirstChild(name) end end
end
local function obj(class)
 local o=setmetatable({Class=class,Enabled=true},mt);table.insert(state.objects,o);return o
end
Instance={new=obj}
Color3={fromRGB=function() return {} end}
Vector2={new=function(x,y)return {X=x,Y=y} end}
UDim={new=function()return {} end};UDim2={fromScale=function()return {} end,fromOffset=function()return {} end}
Enum=setmetatable({},{__index=function()return setmetatable({},{__index=function(_,k)return k end})end})
local guiParent=obj("PlayerGui");guiParent.Name="PlayerGui"
local player=obj("Player");guiParent.Parent=player
local camera=obj("Camera");camera.ViewportSize={X=800,Y=600}
workspace=obj("Workspace");workspace.CurrentCamera=camera
local services={Players={LocalPlayer=player},CoreGui=guiParent}
game={GetService=function(_,n)return services[n] end,HttpGet=function()
 state.fetches=state.fetches+1
 if state.failFetch then error("fetch failed") end
 return "-- Drift V2.7.1\n"
end}
function gethui() return guiParent end
function setclipboard(value) state.copied=value end
function loadstring() return function() state.executions=state.executions+1;if state.failRuntime then error("runtime failed") end end end
task={spawn=function(f) table.insert(state.queued,f) end}
local function flush()
 local q=state.queued;state.queued={}
 for _,f in ipairs(q)do f()end
end
local function button(text)
 for i=#state.objects,1,-1 do local o=state.objects[i];if o.Class=="TextButton" and o.Text==text then return o end end
 error("Button missing: "..text)
end
local function current() return guiParent:FindFirstChild("DriftMigrationNotice") end
local function open()
 assert(loadfile("src/ui/Notifications.lua"))()

end
open();assert(current());assert(state.fetches==0 and state.executions==0)
button("Copy New Loadstring").Activated:Fire();assert(state.copied:find("Drift/main/dist/Drift.lua",1,true))
button("Close").Activated:Fire();assert(current()==nil and state.fetches==0)
open();local old=current();open();assert(old.destroyed and current()~=old)
button("Continue").Activated:Fire();flush();assert(state.fetches==1 and state.executions==1 and current()==nil)
open();state.failFetch=true;button("Continue").Activated:Fire();flush();assert(current() and button("Retry"))
state.failFetch=false;button("Retry").Activated:Fire();flush();assert(state.executions==2 and current()==nil)
open();state.failRuntime=true;button("Continue").Activated:Fire();flush();assert(current().Enabled and button("Retry"));state.failRuntime=false
button("Close").Activated:Fire()
open();button("Continue").Activated:Fire();button("Close").Activated:Fire();local count=state.executions;flush();assert(state.executions==count and current()==nil)
open();setclipboard=nil;button("Copy New Loadstring").Activated:Fire();local visible=false
for _,o in ipairs(state.objects) do if o.Class=="TextBox" and o.Visible and o.focused then visible=true end end
assert(visible);G.DriftMigrationNoticeCleanup(true);assert(current()==nil)
print("Migration popup simulated actions PASS: no autoload, copy, close, deduplication, continue, fetch retry, runtime error, cancellation, manual copy.")

