--!strict
-- Client-only pause. The public server and other drivers keep running.
local UIS = game:GetService("UserInputService")
local Gui = game:GetService("GuiService")
local Pause = {}
function Pause.open(ctx:any)
 local root=ctx.screen.gui
 local blur=Instance.new("BlurEffect")
 blur.Size=0
 blur.Name="ProloguePause"
 blur.Parent=workspace.CurrentCamera
 local shade=Instance.new("TextButton")
 shade.Name="QuickMenu"
 shade.Size=UDim2.fromScale(1,1)
 shade.BackgroundColor3=Color3.fromRGB(4,7,17)
 shade.BackgroundTransparency=.28
 shade.Text=""
 shade.Visible=false
 shade.Modal=true
 shade.AutoButtonColor=false
 shade.ZIndex=80
 shade.Parent=root
 local function button(parent:Instance,name:string,title:string,x:number,y:number,w:number,h:number)
  local b=Instance.new("TextButton")
  b.Name=name
  b.AnchorPoint=Vector2.new(.5,.5)
  b.Position=UDim2.fromScale(x,y)
  b.Size=UDim2.fromScale(w,h)
  b.Text=title
  b.Font=Enum.Font.GothamBold
  b.TextSize=16
  b.TextColor3=Color3.new(1,1,1)
  b.BackgroundColor3=Color3.fromRGB(31,36,50)
  b.ZIndex=if parent==shade then 82 else 37
  Instance.new("UICorner",b).CornerRadius=UDim.new(0,9)
  b.Parent=parent
  return b
 end
 local toggle=button(root,"Pause","",.05,.22,.065,.095)
 toggle.Size=UDim2.fromOffset(44,44)
 toggle.BackgroundTransparency=.2
 for _,x in {.41,.59} do local bar=Instance.new("Frame") bar.BackgroundColor3=Color3.new(1,1,1) bar.AnchorPoint=Vector2.new(.5,.5) bar.Size=UDim2.fromOffset(4,16) bar.Position=UDim2.fromScale(x,.5) bar.BorderSizePixel=0 bar.ZIndex=38 bar.Parent=toggle end
 local resume=button(shade,"Resume","RESUME  ›",.76,.5,.28,.13)
 resume.BackgroundColor3=Color3.fromRGB(206,65,27)
 local title=button(shade,"Title","QUICK MENU",.32,.31,.4,.12)
 title.BackgroundTransparency=1
 title.Selectable=false
 title.TextSize=24
 local view=button(shade,"View","CHANGE VIEW",.32,.49,.38,.115)
 local skip=button(shade,"Skip","SKIP TUTORIAL",.32,.64,.38,.115)
 local total,at=0,0
 local prev:any
 local function set(on:boolean)
  if on==ctx.paused then return end
  if on then
   if ctx.hook.drive or ctx.hook.frozen or not ctx.driving then return end
   at=os.clock()
   prev=Gui.SelectedObject
   skip.Visible=ctx.screen.skip.Visible
  else
   total+=os.clock()-at
  end
  ctx.paused=on
 ctx.screen.lesson.Visible=not on
 ctx.screen.clock.Visible=not on
 ctx.screen.radio.Visible=not on
 ctx.screen.call.Visible=not on
 if ctx.score and ctx.score.group then
 if on then ctx.pauseGain=ctx.score.group.Volume ctx.score.group.Volume=ctx.pauseGain*.18 elseif ctx.pauseGain then ctx.score.group.Volume=ctx.pauseGain end end
  ctx.hook.frozen=on
  shade.Visible=on
  toggle.Visible=not on
  blur.Size=if on then 19 else 0
  if on and UIS.GamepadEnabled then Gui.SelectedObject=resume elseif not on then Gui.SelectedObject=prev end
 end
 ctx.paused=false
 ctx.now=function() return (if ctx.paused then at else os.clock())-total end
 ctx.step=function()
  local delta=task.wait()
  while ctx.paused and ctx.alive() do delta=task.wait() end
  return delta
 end
 ctx.wait=function(seconds:number)
  local goal=ctx.now()+seconds
  while ctx.alive() and not ctx.skipped() and ctx.now()<goal do ctx.step() end
 end
 toggle.Activated:Connect(function() set(true) end)
 resume.Activated:Connect(function() set(false) end)
 view.Activated:Connect(function() set(false) ctx.nextView() end)
 skip.Activated:Connect(function() set(false) ctx.skipPractice() end)
 local key=UIS.InputBegan:Connect(function(i,processed)
  if not processed and (i.KeyCode==Enum.KeyCode.P or i.KeyCode==Enum.KeyCode.ButtonSelect) then set(not ctx.paused) end
 end)
 local menu=Gui.MenuOpened:Connect(function() set(true) end)
 local closed=false
 local function close()
  if closed then return end
  closed=true
  set(false)
  key:Disconnect() menu:Disconnect() shade:Destroy() toggle:Destroy() blur:Destroy()
 end
 ctx.undo(close)
 return close
end
return Pause
