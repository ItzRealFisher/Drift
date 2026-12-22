-- Only the MM2 adapter is registered in this release.
do
 local adapters={[142823291]="mm2"}
 if adapters[game.PlaceId]~="mm2" then
  warn(("[Drift] Unsupported place: %s. Murder Mystery 2 only."):format(tostring(game.PlaceId)))
  return
 end
end
