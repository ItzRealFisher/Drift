-- Inert example for a future authorised experience. Not included in the release.
return {
 Id="template",
 PlaceIds={},
 Initialize=function(context)
  return {Destroy=function() end}
 end,
}
