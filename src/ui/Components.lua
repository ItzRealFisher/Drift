 local function new(class,parent,props)
  local obj=Instance.new(class)
  for k,v in pairs(props or {}) do obj[k]=v end
  obj.Parent=parent
  return obj
 end
 local function round(obj,r) new("UICorner",obj,{CornerRadius=UDim.new(0,r or 8)}) end
 local function stroke(obj) new("UIStroke",obj,{Color=theme.line,Thickness=1}) end
 local function connect(signal,fn) table.insert(B.Connections,signal:Connect(fn)) end
 local function label(parent,value,x,y,w,h,size,color,font)
  return new("TextLabel",parent,{BackgroundTransparency=1,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h),
   Text=value,TextColor3=color or theme.white,TextSize=size or 14,Font=font or Enum.Font.GothamMedium,
   TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
 end
 local function button(parent,value,x,y,w,h,color)
  local b=new("TextButton",parent,{Text=value,TextColor3=theme.white,TextSize=14,Font=Enum.Font.GothamMedium,
   AutoButtonColor=false,BackgroundColor3=color or theme.surface,BorderSizePixel=0,Position=UDim2.fromOffset(x,y),Size=UDim2.fromOffset(w,h)})
  round(b,8);return b
 end
