local function log(tag,info)
 local s=("[%.2f] %s %s"):format(os.clock(),tag,tostring(info or ""))
 table.insert(B.Logs,s)
 if #B.Logs>6000 then table.remove(B.Logs,1) end
 if tag=="ERROR" or tag=="MODE_CHANGE" or tag=="BAG_FULL" or tag=="AFK_PULSE" or tag=="AFK_ERROR" or tag=="STARTUP_STATE" then print("[Drift V@DRIFT_VERSION@]",s) end
end
local function save()
 if type(writefile)=="function" then pcall(function() writefile(fname,table.concat(B.Logs,"\n")) end) end
end
