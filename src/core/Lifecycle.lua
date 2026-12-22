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
 log("SHUTDOWN","V@DRIFT_VERSION@ stopped");save();saveSettings()
 clearRoleESP();clearGunESP()
 if self.Visuals then self.Visuals:Destroy() end
 if self.HudGui then self.HudGui:Destroy() end
 if self.Gui then self.Gui:Destroy() end
 if G.DriftFarm==self then G.DriftFarm=nil end
 if G.FisherCandyFarm==self then G.FisherCandyFarm=nil end
end
log("BOT_START","V@DRIFT_VERSION@ ready; starts OFF; steering priority Character+1")
print("[Drift V@DRIFT_VERSION@] Ready; enable AUTO COLLECT in the GUI")
print("[Drift V@DRIFT_VERSION@] Log:",fname)
