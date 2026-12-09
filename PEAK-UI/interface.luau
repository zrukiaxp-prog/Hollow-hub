-- PEAK UI v2.1.1 | Independent Roblox UI library
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local Lib = {Version = "2.1.1", _windows = {}, _theme = "dark"}
local palette = {
    bg = Color3.fromRGB(12, 17, 26), panel = Color3.fromRGB(22, 30, 44),
    field = Color3.fromRGB(32, 43, 59), text = Color3.fromRGB(238, 241, 247),
    muted = Color3.fromRGB(158, 167, 182), accent = Color3.fromRGB(100, 216, 200),
    ink = Color3.fromRGB(19, 22, 28), line = Color3.fromRGB(49, 65, 85),
}
local function new(class, props, parent)
    local obj = Instance.new(class)
    for k, v in pairs(props) do obj[k] = v end
    if obj:IsA("GuiObject") and parent and parent:FindFirstChildOfClass("UIListLayout") then
        obj.LayoutOrder = #parent:GetChildren()
    end
    obj.Parent = parent
    return obj
end
local function rounded(obj, r)
    new("UICorner", {CornerRadius = UDim.new(0, r or 6)}, obj)
    return obj
end
local function stack(parent, gap)
    return new("UIListLayout", {Padding = UDim.new(0, gap or 6), SortOrder = Enum.SortOrder.LayoutOrder}, parent)
end
local function pad(parent, n)
    new("UIPadding", {PaddingTop=UDim.new(0,n),PaddingBottom=UDim.new(0,n),PaddingLeft=UDim.new(0,n),PaddingRight=UDim.new(0,n)},parent)
end
local function label(parent, text, h)
    return new("TextLabel", {BackgroundTransparency=1, Size=UDim2.new(1,0,0,h or 24), Font=Enum.Font.Gotham, TextSize=13, TextColor3=palette.text, TextXAlignment=Enum.TextXAlignment.Left, Text=tostring(text)},parent)
end
local function button(parent, text, h)
    return rounded(new("TextButton", {Size=UDim2.new(1,0,0,h or 32), BorderSizePixel=0,BackgroundColor3=palette.field,TextColor3=palette.text,Font=Enum.Font.Gotham,TextSize=13,Text=tostring(text),AutoButtonColor=true},parent))
end
local function invoke(callback, ...)
    if type(callback) ~= "function" then return end
    local ok, err = pcall(callback, ...)
    if not ok then warn("[PEAK UI] " .. tostring(err)) end
end
local function bind(win, signal, callback)
    local c = signal:Connect(callback)
    table.insert(win._connections,c)
    return c
end
local function getParent()
    local player = Players.LocalPlayer
    assert(player, "PEAK UI must run on a Roblox client")
    local parent = player:WaitForChild("PlayerGui", 10)
    assert(parent, "PEAK UI: PlayerGui not available after 10 seconds")
    return parent
end
local function scroll(parent, size, position)
    local obj = new("ScrollingFrame", {Size=size,Position=position or UDim2.new(),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,ScrollBarImageColor3=palette.muted},parent)
    stack(obj,8); pad(obj,5)
    return obj
end
function Lib:Theme(name)
    assert(name == "white" or name == "dark", "Supported themes: white, dark")
    self._theme = name
    palette.accent = name == "white" and Color3.fromRGB(230,235,245) or Color3.fromRGB(100,216,200)
    return self
end
local function makeSection(win, tab, title, side)
    local parent = side == "right" and tab._right or tab._left
    local frame = rounded(new("Frame", {Name="Section",Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundColor3=palette.panel,BorderSizePixel=0},parent))
    stack(frame,9); pad(frame,13)
    new("UIStroke", {Color=palette.line,Thickness=1}, frame)
    local heading=label(frame,string.upper(tostring(title)),25)
    heading.Font=Enum.Font.GothamBold; heading.TextColor3=palette.accent
    new("Frame", {Size=UDim2.new(1,0,0,1), BackgroundColor3=palette.line, BorderSizePixel=0},frame)
    local section={Frame=frame}
    function section:AddSection(name, location) return makeSection(win,tab,name,location) end
    function section:AddLabel(text)
        local obj=label(frame,text,24); obj.TextWrapped=true; obj.AutomaticSize=Enum.AutomaticSize.Y
        return {Set=function(_,v) obj.Text=tostring(v) end,Frame=obj}
    end
    function section:AddButton(text, callback)
        local obj=button(frame,text)
        bind(win,obj.Activated,function() invoke(callback) end)
        return {Frame=obj,Set=function(_,v) obj.Text=tostring(v) end}
    end
    -- Each boolean gets its own switch; no feature logic is embedded here.
    function section:AddToggle(text, initial, callback)
        local obj=rounded(new("TextButton", {
            Size=UDim2.new(1,0,0,44), BackgroundColor3=palette.field,
            BorderSizePixel=0, Text="", AutoButtonColor=false,
            Selectable=true,
        },frame),8)
        local title=label(obj,text,44)
        title.Position=UDim2.fromOffset(12,0)
        title.Size=UDim2.new(1,-112,1,0)
        title.TextTruncate=Enum.TextTruncate.AtEnd
        local status=label(obj,"OFF",44)
        status.Position=UDim2.new(1,-96,0,0)
        status.Size=UDim2.fromOffset(38,44)
        status.Font=Enum.Font.GothamBold
        status.TextSize=11
        status.TextXAlignment=Enum.TextXAlignment.Center
        local rail=rounded(new("Frame", {
            Size=UDim2.fromOffset(42,24), Position=UDim2.new(1,-52,0.5,-12),
            BorderSizePixel=0, BackgroundColor3=palette.line,
        },obj),12)
        local knob=rounded(new("Frame", {
            Size=UDim2.fromOffset(18,18), Position=UDim2.fromOffset(3,3),
            BorderSizePixel=0, BackgroundColor3=palette.muted,
        },rail),9)
        local value=initial==true
        local enabled=true
        local busy=false
        local control={Frame=obj}
        local function draw()
            status.Text=value and "ON" or "OFF"
            status.TextColor3=value and palette.accent or palette.muted
            rail.BackgroundColor3=value and palette.accent or palette.line
            knob.BackgroundColor3=value and palette.ink or palette.muted
            knob.Position=UDim2.fromOffset(value and 21 or 3,3)
            obj.Active=enabled
            obj.Selectable=enabled
            title.TextTransparency=enabled and 0 or 0.5
            status.TextTransparency=enabled and 0 or 0.5
        end
        function control:Get() return value end
        function control:SetEnabled(v)
            enabled=v==true; draw()
        end
        function control:Value(v,silent)
            if type(v)~="boolean" or busy or win._destroyed then return false end
            if v==value then return true end
            local previous=value
            value=v;draw()
            if not silent and type(callback)=="function" then
                busy=true
                local ok,err=pcall(callback,v)
                busy=false
                if not ok then
                    value=previous;draw();warn("[PEAK UI] "..tostring(err));return false
                end
            end
            return true
        end
        bind(win,obj.Activated,function()
            if enabled then control:Value(not value) end
        end)
        draw();return control
    end
    function section:AddDropdown(text, values, initial, callback)
        local holder=new("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1},frame)
        stack(holder,3)
        local obj=button(holder,""); local options=new("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1,Visible=false},holder)
        stack(options,3)
        local items={}; local value=nil; local links={}; local control={Frame=holder}
        local function draw() obj.Text=tostring(text).."  /  "..tostring(value or "—") end
        function control:Get() return value end
        function control:Value(v,silent)
            if not table.find(items,v) then return false end
            local changed=value~=v; value=v; draw(); options.Visible=false
            if changed and not silent then invoke(callback,v) end; return true
        end
        function control:Refresh(list)
            assert(type(list)=="table","Dropdown options must be a table")
            for _,link in ipairs(links) do link:Disconnect() end; table.clear(links)
            for _,child in ipairs(options:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
            items={}; for _,v in ipairs(list) do if type(v)=="string" or type(v)=="number" then table.insert(items,v) end end
            if not table.find(items,value) then value=items[1] end
            for _,v in ipairs(items) do
                local choice=button(options,tostring(v),27)
                table.insert(links,choice.Activated:Connect(function() control:Value(v) end))
            end
            draw(); return control
        end
        table.insert(win._cleanups,function() for _,link in ipairs(links) do link:Disconnect() end end)
        bind(win,obj.Activated,function() options.Visible=not options.Visible end)
        control:Refresh(values or {}); control:Value(initial,true); return control
    end
    function section:AddSlider(text, minimum, maximum, initial, callback, step)
        assert(type(minimum)=="number" and type(maximum)=="number" and maximum>minimum and math.abs(minimum)<math.huge and math.abs(maximum)<math.huge,"Invalid slider range")
        local holder=new("Frame",{Size=UDim2.new(1,0,0,53),BackgroundTransparency=1},frame)
        local caption=label(holder,text,24)
        caption.Size=UDim2.new(1,-82,0,24)
        local entry=rounded(new("TextBox",{Size=UDim2.fromOffset(76,24),Position=UDim2.new(1,-76,0,0),BackgroundColor3=palette.field,BorderSizePixel=0,TextColor3=palette.text,Font=Enum.Font.Gotham,TextSize=13,ClearTextOnFocus=false,Text=""},holder))
        step=tonumber(step) or 1
        assert(step>0 and step<math.huge,"Invalid slider step")
        local track=rounded(new("TextButton",{Text="",Size=UDim2.new(1,0,0,16),Position=UDim2.fromOffset(0,29),BackgroundColor3=palette.field,BorderSizePixel=0,AutoButtonColor=false},holder))
        local fill=rounded(new("Frame",{Size=UDim2.new(),BackgroundColor3=palette.accent,BorderSizePixel=0},track))
        local value=minimum; local dragging=false; local control={Frame=holder}
        local function draw() entry.Text=tostring(value); fill.Size=UDim2.new((value-minimum)/(maximum-minimum),0,1,0) end
        function control:Get() return value end
        function control:Value(v,silent)
            if type(v)~="number" or v~=v or math.abs(v)==math.huge then return false end
            local nextValue=math.clamp(minimum+math.floor((v-minimum)/step+0.5)*step,minimum,maximum)
            if v>=maximum then nextValue=maximum end
            local changed=value~=nextValue; value=nextValue; draw(); if changed and not silent then invoke(callback,value) end; return true
        end
        local function move(x) if track.AbsoluteSize.X>0 then control:Value(minimum+(maximum-minimum)*math.clamp((x-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)) end end
        bind(win,track.InputBegan,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=true;move(i.Position.X) end end)
        bind(win,UIS.InputChanged,function(i) if dragging and i.UserInputType==Enum.UserInputType.MouseMovement then move(i.Position.X) end end)
        bind(win,UIS.InputEnded,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end)
        bind(win,entry.FocusLost,function()
            local n=tonumber(entry.Text)
            if not control:Value(n) then draw() end
        end)
        function control:SetRange(lo,hi,newStep)
            if type(lo)~="number" or type(hi)~="number" or lo~=lo or hi~=hi or math.abs(lo)==math.huge or math.abs(hi)==math.huge or hi<=lo then return false end
            if newStep~=nil and (type(newStep)~="number" or newStep~=newStep or newStep<=0 or newStep==math.huge) then return false end
            minimum,maximum=lo,hi; step=newStep or step
            return self:Value(value,true)
        end
        control:Value(initial or minimum,true); return control
    end
    function section:AddKeybind(text, initial, callback)
        local obj=button(frame,""); local value=Enum.KeyCode.Unknown; local listening=false; local control={Frame=obj}
        local function draw() obj.Text=tostring(text).."  /  "..(listening and "Press a key..." or value.Name) end
        function control:Get() return value end
        function control:Value(v,silent)
            if typeof(v)~="EnumItem" or v.EnumType~=Enum.KeyCode then return false end
            local changed=value~=v; value=v; listening=false; draw(); if changed and not silent then invoke(callback,v) end; return true
        end
        bind(win,obj.Activated,function() listening=not listening; draw() end)
        bind(win,UIS.InputBegan,function(i) if listening and i.KeyCode~=Enum.KeyCode.Unknown then if i.KeyCode==Enum.KeyCode.Escape then listening=false;draw() else control:Value(i.KeyCode) end end end)
        control:Value(initial,true); draw(); return control
    end
    function section:AddSeparator()
        local line=new("Frame",{Size=UDim2.new(1,0,0,1),BackgroundColor3=palette.line,BorderSizePixel=0},frame)
        return {Frame=line}
    end
    function section:AddParagraph(title,body)
        local holder=new("Frame",{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundTransparency=1},frame)
        stack(holder,3)
        local head=label(holder,title,22);head.Font=Enum.Font.GothamBold
        local content=label(holder,body,22);content.TextWrapped=true;content.AutomaticSize=Enum.AutomaticSize.Y;content.TextColor3=palette.muted
        return {Frame=holder,Set=function(_,v) content.Text=tostring(v) end}
    end
    function section:AddInput(text,initial,callback,placeholder)
        local holder=new("Frame",{Size=UDim2.new(1,0,0,58),BackgroundTransparency=1},frame)
        label(holder,text,23)
        local entry=rounded(new("TextBox",{Size=UDim2.new(1,0,0,30),Position=UDim2.fromOffset(0,26),BackgroundColor3=palette.field,BorderSizePixel=0,TextColor3=palette.text,Font=Enum.Font.Gotham,TextSize=13,ClearTextOnFocus=false,PlaceholderText=tostring(placeholder or ""),Text=tostring(initial or "")},holder))
        local value=entry.Text;local control={Frame=holder}
        function control:Get() return value end
        function control:Value(v,silent)
            if type(v)~="string" then return false end
            local changed=value~=v;value=v;entry.Text=v
            if changed and not silent then invoke(callback,v) end;return true
        end
        bind(win,entry.FocusLost,function() control:Value(entry.Text) end)
        return control
    end
    function section:AddProgress(text,initial)
        local holder=new("Frame",{Size=UDim2.new(1,0,0,44),BackgroundTransparency=1},frame)
        local caption=label(holder,"",23)
        local track=rounded(new("Frame",{Size=UDim2.new(1,0,0,10),Position=UDim2.fromOffset(0,28),BackgroundColor3=palette.field,BorderSizePixel=0,ClipsDescendants=true},holder))
        local fill=rounded(new("Frame",{Size=UDim2.new(),BackgroundColor3=palette.accent,BorderSizePixel=0},track))
        local value=0;local control={Frame=holder}
        function control:Get() return value end
        function control:Value(v)
            if type(v)~="number" or v~=v or math.abs(v)==math.huge then return false end
            value=math.clamp(v,0,100);caption.Text=tostring(text).."  /  "..string.format("%.0f%%",value);fill.Size=UDim2.fromScale(value/100,1);return true
        end
        control:Value(initial or 0);return control
    end
    section.AddTextbox=section.AddInput
    section.AddProgressBar=section.AddProgress
    function section:SetVisible(v) frame.Visible=v==true end
    function section:SetTitle(v) heading.Text=string.upper(tostring(v)) end
    return section
end
function Lib:AddWindow(title, subtitle)
    local gui=new("ScreenGui",{Name="PEAK_UI",Enabled=true,ResetOnSpawn=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling,DisplayOrder=15},getParent())
    local root=rounded(new("Frame",{Size=UDim2.new(0.92,0,0.86,0),Position=UDim2.fromScale(0.5,0.5),AnchorPoint=Vector2.new(0.5,0.5),BackgroundColor3=palette.bg,BorderSizePixel=0},gui),12)
    new("UISizeConstraint",{MaxSize=Vector2.new(920,620)},root)
    new("UIStroke", {Color=palette.line,Thickness=1}, root)
    local bar=new("Frame",{Size=UDim2.new(1,0,0,48),BackgroundTransparency=1,Active=true},root)
    local titleLabel=label(bar,title,28);titleLabel.Position=UDim2.fromOffset(14,4);titleLabel.Size=UDim2.new(1,-115,0,28);titleLabel.Font=Enum.Font.GothamBold;titleLabel.TextSize=17
    local sub=label(bar,subtitle or "",15);sub.Position=UDim2.fromOffset(14,29);sub.TextSize=11;sub.TextColor3=palette.muted;sub.Size=UDim2.new(1,-115,0,15)
    local close=button(bar,"×",28);close.Size=UDim2.fromOffset(32,28);close.Position=UDim2.new(1,-42,0,9)
    local minimize=button(bar,"−",28);minimize.Size=UDim2.fromOffset(32,28);minimize.Position=UDim2.new(1,-80,0,9)
    local nav=scroll(root,UDim2.new(0,156,1,-64),UDim2.fromOffset(7,55))
    local body=new("Frame",{Position=UDim2.fromOffset(170,55),Size=UDim2.new(1,-178,1,-64),BackgroundTransparency=1},root)
    local win={Gui=gui,Frame=root,_connections={},_cleanups={},_tabs={},_destroyed=false}
    table.insert(self._windows,win)
    function win:Destroy()
        if self._destroyed then return end;self._destroyed=true
        for _,c in ipairs(self._connections) do c:Disconnect() end
        for _,f in ipairs(self._cleanups) do pcall(f) end
        table.clear(self._connections);table.clear(self._cleanups)
        gui:Destroy();local i=table.find(Lib._windows,self);if i then table.remove(Lib._windows,i) end
    end
    function win:SetVisible(v) if not self._destroyed then root.Visible=v==true end end
    function win:ToggleVisible() if not self._destroyed then self:SetVisible(not root.Visible) end end
    function win:SetTitle(v) if not self._destroyed then titleLabel.Text=tostring(v) end end
    function win:SetSubtitle(v) if not self._destroyed then sub.Text=tostring(v) end end
    bind(win,close.Activated,function() win:Destroy() end)
    local minimized=false;local normalSize=root.Size
    bind(win,minimize.Activated,function()
        minimized=not minimized
        if minimized then normalSize=root.Size;root.Size=UDim2.new(normalSize.X.Scale,normalSize.X.Offset,0,48) else root.Size=normalSize end
        nav.Visible=not minimized;body.Visible=not minimized;minimize.Text=minimized and "+" or "−"
    end)
    local dragging=false;local start,origin
    bind(win,bar.InputBegan,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=true;start=i.Position;origin=root.Position end end)
    bind(win,UIS.InputChanged,function(i) if dragging and i.UserInputType==Enum.UserInputType.MouseMovement then local d=i.Position-start;root.Position=origin+UDim2.fromOffset(d.X,d.Y) end end)
    bind(win,UIS.InputEnded,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end end)
    function win:AddTab(name, icon)
        local navButton=button(nav,name,40)
        navButton.TextXAlignment=Enum.TextXAlignment.Left
        new("UIPadding", {PaddingLeft=UDim.new(0,12)},navButton)
        local page=new("Frame",{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Visible=false},body)
        local tab={_page=page,_button=navButton,Icon=icon}
        tab._left=scroll(page,UDim2.new(0.5,-3,1,0));tab._right=scroll(page,UDim2.new(0.5,-3,1,0),UDim2.new(0.5,3,0,0))
        function tab:Select()
            for _,t in ipairs(win._tabs) do t._page.Visible=t==self;t._button.BackgroundColor3=t==self and palette.accent or palette.field;t._button.TextColor3=t==self and palette.ink or palette.text end
        end
        function tab:AddSection(text,side) return makeSection(win,self,text,side) end
        table.insert(self._tabs,tab);bind(self,navButton.Activated,function() tab:Select() end)
        if #self._tabs==1 then tab:Select() end;return tab
    end
    return win
end
function Lib:Notification()
    return {Notify=function(_,kind,title,message,duration)
        local win=Lib._windows[#Lib._windows];if not win or win._destroyed then return end
        if not win._notices then
            win._notices=new("Frame",{Size=UDim2.new(0,260,1,-20),Position=UDim2.new(1,-270,0,10),BackgroundTransparency=1},win.Gui)
            local list=stack(win._notices,7);list.VerticalAlignment=Enum.VerticalAlignment.Bottom
        end
        local notice=rounded(new("Frame",{Size=UDim2.new(1,0,0,76),BackgroundColor3=palette.panel,BorderSizePixel=0},win._notices),8);pad(notice,8);stack(notice,3)
        local head=label(notice,title,21);head.Font=Enum.Font.GothamBold
        local msg=label(notice,message,36);msg.TextWrapped=true;msg.TextYAlignment=Enum.TextYAlignment.Top
        task.delay(math.clamp(tonumber(duration) or 3,0.5,30),function() if notice.Parent then notice:Destroy() end end)
    end}
end
function Lib:Destroy()
    while #self._windows>0 do self._windows[#self._windows]:Destroy() end
end
return Lib
