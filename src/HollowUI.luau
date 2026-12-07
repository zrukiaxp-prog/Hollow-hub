-- Hollow UI 3.0 | Independent UI for authorized Roblox experiences.
-- No external code downloads, executor APIs or game automation.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local UI = {}
local function rgb(r,g,b) return Color3.fromRGB(r,g,b) end
local palettes = {
    Crimson = {bg=rgb(17,16,21), panel=rgb(23,21,29), card=rgb(27,25,34), line=rgb(49,43,56), accent=rgb(244,92,120), muted=rgb(163,160,177), radius=12, nav=220},
    Obsidian = {bg=rgb(17,20,24), panel=rgb(23,27,33), card=rgb(26,31,38), line=rgb(48,55,65), accent=rgb(213,219,235), muted=rgb(164,173,189), radius=5, nav=0},
    Frost = {bg=rgb(14,24,38), panel=rgb(20,35,56), card=rgb(25,43,65), line=rgb(43,67,91), accent=rgb(146,216,255), muted=rgb(160,185,208), radius=16, nav=184},
}
local white=rgb(238,239,246)
local function new(class,parent,props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
function UI.create(opts)
    opts=opts or {}
    local style=palettes[opts.style] and opts.style or "Crimson"
    local C=palettes[style]
    local horizontal=style=="Obsidian"
    local w={connections={},tabs={},values={},dead=false,key=opts.key or Enum.KeyCode.RightShift}
    local function on(signal,fn)
        local c=signal:Connect(fn)
        table.insert(w.connections,c)
        return c
    end
    local function round(o,r) new("UICorner",o,{CornerRadius=UDim.new(0,r or C.radius)}) end
    local function stroke(o) new("UIStroke",o,{Color=C.line,Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border}) end
    local function frame(parent,props)
        local p={BackgroundColor3=C.card,BorderSizePixel=0}
        for k,v in pairs(props or {}) do p[k]=v end
        return new("Frame",parent,p)
    end
    local function text(parent,value,size,props)
        local p={Text=tostring(value),TextSize=size or 14,TextColor3=white,BackgroundTransparency=1,Font=Enum.Font.Gotham,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd}
        for k,v in pairs(props or {}) do p[k]=v end
        return new("TextLabel",parent,p)
    end
    local function button(parent,value,props)
        local p={Text=tostring(value),TextColor3=white,TextSize=13,Font=Enum.Font.GothamMedium,BackgroundColor3=C.card,BorderSizePixel=0}
        for k,v in pairs(props or {}) do p[k]=v end
        local o=new("TextButton",parent,p); round(o,7); return o
    end
    local function list(parent,gap)
        return new("UIListLayout",parent,{SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,gap or 8)})
    end
    local function pad(parent,n)
        new("UIPadding",parent,{PaddingLeft=UDim.new(0,n),PaddingRight=UDim.new(0,n),PaddingTop=UDim.new(0,n),PaddingBottom=UDim.new(0,n)})
    end
    local function invoke(fn,...)
        if type(fn)=="function" then
            local ok,err=pcall(fn,...)
            if not ok then warn("HollowUI:",err) end
        end
    end
    local player=assert(Players.LocalPlayer,"Use a LocalScript")
    local gui=new("ScreenGui",player:WaitForChild("PlayerGui"),{Name="HollowUI",ResetOnSpawn=false,DisplayOrder=20,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
    local root=frame(gui,{BackgroundColor3=C.bg,Size=UDim2.fromOffset(900,590),Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),ClipsDescendants=true})
    round(root,16); stroke(root)
    local head=frame(root,{BackgroundColor3=C.panel,Size=UDim2.new(1,0,0,64),Active=true})
    frame(head,{BackgroundColor3=C.accent,Size=UDim2.fromOffset(4,64)})
    text(head,opts.title or "HOLLOW HUB",20,{Font=Enum.Font.GothamBold,Position=UDim2.fromOffset(18,8),Size=UDim2.new(1,-110,0,26)})
    text(head,string.upper(style).."  /  UI 3.0",10,{TextColor3=C.muted,Position=UDim2.fromOffset(18,36),Size=UDim2.new(1,-110,0,18)})
    local hide=button(head,"–",{Size=UDim2.fromOffset(32,32),Position=UDim2.new(1,-80,0,14)})
    local close=button(head,"×",{Size=UDim2.fromOffset(32,32),Position=UDim2.new(1,-40,0,14)})
    local nav=new("ScrollingFrame",root,{BackgroundColor3=C.panel,BorderSizePixel=0,Position=UDim2.fromOffset(0,64),Size=horizontal and UDim2.new(1,0,0,50) or UDim2.new(0,C.nav,1,-64),CanvasSize=UDim2.new(),AutomaticCanvasSize=horizontal and Enum.AutomaticSize.X or Enum.AutomaticSize.Y,ScrollingDirection=horizontal and Enum.ScrollingDirection.X or Enum.ScrollingDirection.Y,ScrollBarThickness=3})
    pad(nav,8); local nl=list(nav,6)
    if horizontal then nl.FillDirection=Enum.FillDirection.Horizontal end
    local body=frame(root,{BackgroundTransparency=1,Position=UDim2.fromOffset(C.nav,horizontal and 114 or 64),Size=UDim2.new(1,-C.nav,1,-(horizontal and 114 or 64))})
    local search=new("TextBox",body,{Text="",PlaceholderText="Buscar ajustes...",ClearTextOnFocus=false,TextColor3=white,PlaceholderColor3=C.muted,TextSize=13,Font=Enum.Font.Gotham,BackgroundColor3=C.panel,BorderSizePixel=0,Position=UDim2.fromOffset(16,12),Size=UDim2.new(1,-32,0,34)})
    round(search,7); stroke(search)
    local resize=button(root,"↘",{Size=UDim2.fromOffset(22,22),Position=UDim2.new(1,-25,1,-25),ZIndex=8,Active=true})
    local restore=button(gui,"HOLLOW",{Size=UDim2.fromOffset(92,34),Position=UDim2.fromOffset(10,10),Visible=false})
    function w:setVisible(v)
        if self.dead then return end
        root.Visible=v==true; restore.Visible=not root.Visible
    end
    function w:destroy()
        if self.dead then return end
        self.dead=true
        for _,c in ipairs(self.connections) do c:Disconnect() end
        table.clear(self.connections); gui:Destroy()
    end
    function w:getSettings() return table.clone(self.values) end
    function w:setKey(key)
        if typeof(key)=="EnumItem" and key.EnumType==Enum.KeyCode then self.key=key; return true end
        return false
    end
    local drag
    local function fit()
        local v=gui.AbsoluteSize
        if v.X<1 or v.Y<1 then return end
        local size=root.AbsoluteSize
        local a=math.max(1,v.X-12); local b=math.max(1,v.Y-12)
        local width=math.clamp(size.X,math.min(420,a),a)
        local height=math.clamp(size.Y,math.min(320,b),b)
        local p=root.AbsolutePosition+size/2
        root.Size=UDim2.fromOffset(width,height)
        root.Position=UDim2.fromOffset(math.clamp(p.X,width/2,v.X-width/2),math.clamp(p.Y,height/2,v.Y-height/2))
        if not horizontal then
            local n=math.min(C.nav,math.max(85,math.floor(width*.25)))
            nav.Size=UDim2.new(0,n,1,-64); body.Position=UDim2.fromOffset(n,64); body.Size=UDim2.new(1,-n,1,-64)
        end
    end
    local function begin(i,mode)
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then
            drag={input=i,mode=mode,start=Vector2.new(i.Position.X,i.Position.Y),pos=root.AbsolutePosition+root.AbsoluteSize/2,size=root.AbsoluteSize}
        end
    end
    on(head.InputBegan,function(i) begin(i,"move") end)
    on(resize.InputBegan,function(i) begin(i,"resize") end)
    on(UIS.InputChanged,function(i)
        if not drag or (i~=drag.input and i.UserInputType~=Enum.UserInputType.MouseMovement) then return end
        local d=Vector2.new(i.Position.X,i.Position.Y)-drag.start
        if drag.mode=="move" then local p=drag.pos+d; root.Position=UDim2.fromOffset(p.X,p.Y)
        else local s=drag.size+d; root.Size=UDim2.fromOffset(math.max(1,s.X),math.max(1,s.Y)) end
        fit()
    end)
    on(UIS.InputEnded,function(i) if drag and i==drag.input then drag=nil end end)
    on(UIS.WindowFocusReleased,function() drag=nil end)
    on(gui:GetPropertyChangedSignal("AbsoluteSize"),fit)
    task.defer(function() if not w.dead then fit() end end)
    on(hide.Activated,function() w:setVisible(false) end)
    on(close.Activated,function() w:destroy() end)
    on(restore.Activated,function() w:setVisible(true) end)
    on(UIS.InputBegan,function(i,processed)
        if not processed and not UIS:GetFocusedTextBox() and i.KeyCode==w.key then w:setVisible(not root.Visible) end
    end)
    local toast=frame(gui,{Size=UDim2.fromOffset(280,66),AnchorPoint=Vector2.new(1,1),Position=UDim2.new(1,-12,1,-12),Visible=false}); round(toast); stroke(toast)
    local toastText=text(toast,"",13,{Position=UDim2.fromOffset(12,4),Size=UDim2.new(1,-24,1,-8),TextWrapped=true,TextTruncate=Enum.TextTruncate.None})
    local serial=0
    function w:notify(title,message,seconds)
        if self.dead then return end
        serial+=1; local token=serial
        toastText.Text=tostring(title).."\n"..tostring(message); toast.Visible=true
        task.delay(math.clamp(tonumber(seconds) or 3,1,15),function() if not w.dead and token==serial then toast.Visible=false end end)
    end
    local function filter()
        local q=search.Text:lower()
        for _,t in ipairs(w.tabs) do
            for _,s in ipairs(t.sections) do
                local match=false
                for _,r in ipairs(s.rows) do
                    local show=q=="" or (t.name.." "..s.name.." "..r.name):lower():find(q,1,true)~=nil
                    r.object.Visible=show; match=match or show
                end
                s.object.Visible=match or q==""
            end
        end
    end
    on(search:GetPropertyChangedSignal("Text"),filter)
    function w:addTab(name,description)
        local t={name=tostring(name),sections={}}
        local navButton=button(nav,name,{Size=horizontal and UDim2.fromOffset(110,32) or UDim2.new(1,0,0,40),LayoutOrder=#w.tabs+1,TextTruncate=Enum.TextTruncate.AtEnd})
        local page=new("ScrollingFrame",body,{BackgroundTransparency=1,BorderSizePixel=0,Position=UDim2.fromOffset(0,54),Size=UDim2.new(1,0,1,-58),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,Visible=false})
        pad(page,16); list(page,12)
        t.page=page; t.nav=navButton
        local hero=frame(page,{Size=UDim2.new(1,0,0,86),BackgroundColor3=C.panel,LayoutOrder=-1}); round(hero); stroke(hero)
        text(hero,name,24,{Font=Enum.Font.GothamBold,Position=UDim2.fromOffset(16,10),Size=UDim2.new(1,-32,0,30)})
        text(hero,description or "Configuración y preferencias",12,{TextColor3=C.muted,Position=UDim2.fromOffset(16,48),Size=UDim2.new(1,-32,0,24)})
        local columns=frame(page,{BackgroundTransparency=1,Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y})
        list(columns,10).FillDirection=Enum.FillDirection.Horizontal
        local left=frame(columns,{BackgroundTransparency=1,Size=UDim2.new(.5,-5,0,0),AutomaticSize=Enum.AutomaticSize.Y}); list(left,10)
        local right=frame(columns,{BackgroundTransparency=1,Size=UDim2.new(.5,-5,0,0),AutomaticSize=Enum.AutomaticSize.Y}); list(right,10)
        local function selectTab()
            for _,other in ipairs(w.tabs) do
                other.page.Visible=other==t
                other.nav.BackgroundColor3=other==t and C.accent or C.card
                other.nav.TextColor3=other==t and C.bg or white
            end
        end
        table.insert(w.tabs,t); on(navButton.Activated,selectTab)
        if #w.tabs==1 then selectTab() end
        function t:addSection(sectionName,side)
            local s={name=tostring(sectionName),rows={}}
            local card=frame(side=="right" and right or left,{Size=UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y})
            round(card); stroke(card); pad(card,10); list(card,8)
            text(card,sectionName,14,{TextColor3=C.accent,Font=Enum.Font.GothamBold,Size=UDim2.new(1,0,0,25),LayoutOrder=-1})
            s.object=card; table.insert(t.sections,s)
            local function row(name,height)
                local r=frame(card,{Size=UDim2.new(1,0,0,height or 40),BackgroundTransparency=1,LayoutOrder=#s.rows+1})
                table.insert(s.rows,{object=r,name=tostring(name)})
                return r
            end
            local function store(id,value,fn,emit)
                w.values[id]=value
                if emit then invoke(fn,value) end
            end
            function s:addLabel(value)
                local r=row(value,36)
                text(r,value,12,{TextColor3=C.muted,Size=UDim2.fromScale(1,1),TextWrapped=true})
            end
            function s:addToggle(id,name,initial,fn)
                local r=row(name,42)
                text(r,name,13,{Size=UDim2.new(1,-62,1,0)})
                local b=button(r,"",{Size=UDim2.fromOffset(55,26),Position=UDim2.new(1,-55,.5,-13)})
                local control={}; local value
                function control:set(v,emit)
                    value=v==true; b.Text=value and "ON" or "OFF"; b.BackgroundColor3=value and C.accent or C.bg; b.TextColor3=value and C.bg or white
                    store(id,value,fn,emit)
                end
                function control:get() return value end
                control:set(initial,false); on(b.Activated,function() control:set(not value,true) end); return control
            end
            function s:addButton(name,fn)
                local r=row(name,36); local b=button(r,name,{Size=UDim2.fromScale(1,1),BackgroundColor3=C.panel})
                on(b.Activated,function() invoke(fn) end); return b
            end
            function s:addInput(id,name,initial,fn)
                local r=row(name,66)
                text(r,name,12,{Size=UDim2.new(1,0,0,20)})
                local b=new("TextBox",r,{Text=tostring(initial or ""),TextColor3=white,TextSize=13,Font=Enum.Font.Gotham,ClearTextOnFocus=false,BackgroundColor3=C.bg,BorderSizePixel=0,Position=UDim2.fromOffset(0,25),Size=UDim2.new(1,0,0,32)})
                round(b,6); stroke(b)
                local control={}
                function control:set(v,emit) b.Text=tostring(v or ""); store(id,b.Text,fn,emit) end
                function control:get() return b.Text end
                control:set(initial,false); on(b.FocusLost,function() store(id,b.Text,fn,true) end); return control
            end
            function s:addSelect(id,name,choices,initial,fn)
                assert(type(choices)=="table" and #choices>0,"Expected choices")
                local r=row(name,64)
                text(r,name,12,{Size=UDim2.new(1,0,0,20)})
                local b=button(r,"",{Position=UDim2.fromOffset(0,24),Size=UDim2.new(1,0,0,32),BackgroundColor3=C.bg})
                local menu=frame(r,{Position=UDim2.fromOffset(0,60),Size=UDim2.new(1,0,0,#choices*30),Visible=false,BackgroundTransparency=1}); list(menu,3)
                local value=table.find(choices,initial) and initial or choices[1]
                local expanded=false; local control={}
                local function expand(v)
                    expanded=v; menu.Visible=v; r.Size=UDim2.new(1,0,0,v and 66+#choices*30 or 64)
                    b.Text=tostring(value)..(v and "  ▴" or "  ▾")
                end
                function control:set(v,emit)
                    if not table.find(choices,v) then return false end
                    value=v; expand(false); store(id,value,fn,emit); return true
                end
                function control:get() return value end
                for _,choice in ipairs(choices) do
                    local option=choice
                    local item=button(menu,option,{Size=UDim2.new(1,0,0,27),BackgroundColor3=C.panel})
                    on(item.Activated,function() control:set(option,true) end)
                end
                control:set(value,false); on(b.Activated,function() expand(not expanded) end); return control
            end
            function s:addSlider(id,name,lo,hi,initial,fn)
                assert(type(lo)=="number" and type(hi)=="number" and hi>lo,"Invalid slider")
                local r=row(name,58)
                text(r,name,12,{Size=UDim2.new(1,-46,0,20)})
                local number=text(r,"",12,{Position=UDim2.new(1,-44,0,0),Size=UDim2.fromOffset(44,20),TextXAlignment=Enum.TextXAlignment.Right,TextColor3=C.muted})
                local track=button(r,"",{Position=UDim2.fromOffset(0,30),Size=UDim2.new(1,0,0,14),BackgroundColor3=C.bg,Active=true})
                local fill=frame(track,{Size=UDim2.fromScale(0,1),BackgroundColor3=C.accent}); round(fill,6)
                local control={}; local value; local held
                function control:set(v,emit)
                    local x=math.clamp(math.floor((tonumber(v) or lo)+.5),lo,hi)
                    local changed=x~=value; value=x; number.Text=tostring(x); fill.Size=UDim2.fromScale((x-lo)/(hi-lo),1)
                    store(id,x,fn,emit and changed)
                end
                function control:get() return value end
                local function update(i)
                    if track.AbsoluteSize.X>0 then control:set(lo+(hi-lo)*math.clamp((i.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1),true) end
                end
                on(track.InputBegan,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then held=i; update(i) end end)
                on(UIS.InputChanged,function(i) if held and (i==held or i.UserInputType==Enum.UserInputType.MouseMovement) then update(i) end end)
                on(UIS.InputEnded,function(i) if i==held then held=nil end end)
                on(UIS.WindowFocusReleased,function() held=nil end)
                control:set(initial,false); return control
            end
            return s
        end
        return t
    end
    return w
end
return UI
