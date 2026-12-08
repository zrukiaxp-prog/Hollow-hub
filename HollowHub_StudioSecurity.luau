--!nonstrict
-- Shared ModuleScript: Studio only. Server runs finite tests; client displays results.
-- StartServer(factory) accepts a server-owned, isolated validator fixture.
local RunService=game:GetService("RunService")
assert(RunService:IsStudio(),"Hollow security tests are restricted to Roblox Studio")
if RunService:IsServer() then
    local Suite=(function()
--!nonstrict
-- Hollow Hub | Combat anti-cheat regression suite
-- ModuleScript in ServerScriptService. Studio only; no live remotes or player automation.
-- Each case receives an isolated fixture. All clock values are server-side test values.
local RunService = game:GetService("RunService")
assert(RunService:IsServer() and RunService:IsStudio(), "Studio server tests only")

local Suite = {}
local function parry()
    return {action = "parry"}
end

-- Reference policy, not a claim about your existing game's implementation.
function Suite.ReferenceFactory()
    local now, lastAccepted = 0, -math.huge
    local alive, open, used = true, false, false
    local accepted, rejected = 0, 0
    local fixture = {}
    function fixture.advance(seconds)
        assert(type(seconds) == "number" and seconds >= 0 and seconds < math.huge)
        now += seconds
    end
    function fixture.window(value)
        assert(type(value) == "boolean")
        if value and not open then used = false end
        open = value
    end
    function fixture.alive(value)
        assert(type(value) == "boolean")
        alive = value
        if not alive then open = false end
    end
    function fixture.submit(payload)
        local function deny(reason)
            rejected += 1
            return false, reason
        end
        if type(payload) ~= "table" or payload.action ~= "parry" then
            return deny("invalid_request")
        end
        for key in pairs(payload) do
            if key ~= "action" then return deny("unexpected_field") end
        end
        if not alive then return deny("not_alive") end
        if not open then return deny("outside_window") end
        if used then return deny("duplicate_defense") end
        if now - lastAccepted < 0.25 then return deny("cooldown") end
        used, lastAccepted = true, now
        accepted += 1
        return true, "accepted"
    end
    function fixture.count()
        return accepted, rejected
    end
    return fixture
end

local cases = {
    {mode="Auto Parry", name="Valid defense", run=function(f, check)
        f.window(true)
        check(parry(), true, "First valid defense")
    end},
    {mode="Auto Parry", name="Outside defense window", run=function(f, check)
        check(parry(), false, "Early defense")
        f.window(true)
        check(parry(), true, "Valid defense")
        f.window(false)
        f.advance(1)
        check(parry(), false, "Late defense")
    end},
    {mode="Auto Parry", name="Dead player", run=function(f, check)
        f.alive(false)
        f.window(true)
        check(parry(), false, "Defense while dead")
    end},
    {mode="Auto Spam", name="Repeated submissions", run=function(f, check)
        f.window(true)
        check(parry(), true, "First defense")
        for _ = 1, 32 do check(parry(), false, "Duplicate") end
        f.advance(1)
        check(parry(), false, "Same window after cooldown")
    end},
    {mode="Auto Spam", name="Cooldown between windows", run=function(f, check)
        f.window(true)
        check(parry(), true, "First window")
        f.window(false)
        f.window(true)
        check(parry(), false, "New window before cooldown")
        f.advance(1)
        check(parry(), true, "New window after cooldown")
    end},
    {mode="Manual Spam", name="Repeated key-press equivalents", run=function(f, check)
        f.window(true)
        check(parry(), true, "Initial press")
        check(parry(), false, "Duplicate press")
        f.window(false)
        check(parry(), false, "Press outside window")
        f.advance(1)
        f.window(true)
        check(parry(), true, "Next legitimate press")
    end},
    {mode="Input Validation", name="Malformed payloads", run=function(f, check)
        f.window(true)
        check(nil, false, "Nil")
        check(123, false, "Number")
        check("parry", false, "String")
        check({}, false, "Empty object")
        check({action = true}, false, "Boolean action")
        check({action = "unknown"}, false, "Unknown action")
        check({action = "parry", timestamp = 0}, false, "Untrusted timestamp")
        check(parry(), true, "Valid payload still works")
    end},
    {mode="Input Validation", name="Rejected requests do not consume valid window", run=function(f, check)
        f.window(true)
        check({action = "invalid"}, false, "Invalid action")
        check(parry(), true, "Valid action")
        check(parry(), false, "Duplicate after acceptance")
    end},
}

-- factory() must return a NEW isolated fixture with advance(seconds), window(bool),
-- alive(bool), submit(payload) -> boolean, optional reason and count() -> accepted,rejected.
-- Adapt these to the real server validator; never call a client RemoteEvent from here.
-- Expectations describe the reference policy (one accepted defense per window, cooldown).
-- Update cases to match your documented rules before assessing your real anti-cheat.
function Suite.Run(mode, factory)
    assert(type(factory) == "function", "Supply a fresh server-side test fixture factory")
    mode = mode or "All"
    assert(mode == "All" or mode == "Auto Parry" or mode == "Auto Spam"
        or mode == "Manual Spam" or mode == "Input Validation", "Unknown test mode")
    local result = {mode=mode, passed=0, failed=0, assertions=0, cases={}}
    for _, case in ipairs(cases) do
        if mode ~= "All" and mode ~= case.mode then continue end
        local entry = {name=case.name, mode=case.mode, assertions=0, errors={}}
        local ok, err = pcall(function()
            local f = factory()
            assert(type(f) == "table", "Fixture must be a table")
            for _, name in ipairs({"advance", "window", "alive", "submit"}) do
                assert(type(f[name]) == "function", "Missing fixture method: " .. name)
            end
            local observedAccepted, observedRejected = 0, 0
            local function check(payload, expected, label)
                entry.assertions += 1
                local submitted, actual, reason = pcall(f.submit, payload)
                if not submitted then
                    table.insert(entry.errors, label .. ": validator error: " .. tostring(actual))
                    return
                end
                if actual == true then observedAccepted += 1
                elseif actual == false then observedRejected += 1 end
                if type(actual) ~= "boolean" or actual ~= expected then
                    table.insert(entry.errors, string.format("%s: expected %s, got %s (%s)",
                        label, tostring(expected), tostring(actual), tostring(reason)))
                end
            end
            case.run(f, check)
            if type(f.count) == "function" then
                local a, r = f.count()
                entry.assertions += 1
                if a ~= observedAccepted or r ~= observedRejected then
                    table.insert(entry.errors, "Outcome counters disagree with validator results")
                end
            end
        end)
        if not ok then table.insert(entry.errors, tostring(err)) end
        entry.passed = #entry.errors == 0
        result.assertions += entry.assertions
        if entry.passed then result.passed += 1 else result.failed += 1 end
        table.insert(result.cases, entry)
        print(string.format("[Hollow Test] %s | %s | %s", entry.passed and "PASS" or "FAIL", case.mode, case.name))
        for _, message in ipairs(entry.errors) do warn("[Hollow Test] " .. message) end
    end
    print(string.format("[Hollow Test] %d passed, %d failed, %d assertions", result.passed, result.failed, result.assertions))
    return result
end

function Suite.RunReference(mode)
    warn("[Hollow Test] Reference validator only; this does NOT assess your game's anti-cheat.")
    return Suite.Run(mode, Suite.ReferenceFactory)
end

return Suite
    end)()
    local ReplicatedStorage=game:GetService("ReplicatedStorage")
    local Players=game:GetService("Players")
    local allowed={["Auto Parry"]=true,["Auto Spam"]=true,["Manual Spam"]=true,["Input Validation"]=true,["All"]=true}
    local active=false
    local function start(factory)
        assert(not active,"Regression bridge already started")
        assert(factory==nil or type(factory)=="function","Expected server fixture factory")
        assert(not ReplicatedStorage:FindFirstChild("HollowStudioRegressionV1"),"Regression bridge name already used")
        local reference=factory==nil
        local selectedFactory=factory or Suite.ReferenceFactory
        local remote=Instance.new("RemoteFunction")
        remote.Name="HollowStudioRegressionV1"
        local running,last={},{}
        local playerRemoving=Players.PlayerRemoving:Connect(function(player)
            running[player]=nil
            last[player]=nil
        end)
        remote.OnServerInvoke=function(player,mode,...)
            if not active or not RunService:IsStudio() or player.Parent~=Players or type(mode)~="string" or not allowed[mode] or select("#",...)~=0 then
                return {ok=false}
            end
            local now=os.clock()
            if running[player] or now-(last[player] or -math.huge)<1 then return {ok=false} end
            last[player]=now
            running[player]=true
            local ok,report=pcall(Suite.Run,mode,selectedFactory)
            running[player]=nil
            if not ok then warn("[Hollow Studio] "..tostring(report)); return {ok=false} end
            local cases={}
            for i,entry in ipairs(report.cases) do
                cases[i]={name=entry.name,passed=entry.passed}
            end
            return {ok=true,reference=reference,passed=report.passed,failed=report.failed,assertions=report.assertions,cases=cases}
        end
        active=true
        remote.Parent=ReplicatedStorage
        return {Stop=function()
            if not active then return end
            active=false
            playerRemoving:Disconnect()
            remote:Destroy()
            table.clear(running)
            table.clear(last)
        end}
    end
    return {StartServer=start}
end
--!nonstrict
-- Hollow Hub | Studio security test dashboard
local HollowUI = (function()
--!nonstrict
-- HollowUI | standalone UI library for experiences you develop.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local UI = {Version = "1.2.0"}
local themes = {
    Crimson = {Color3.fromRGB(9,9,12), Color3.fromRGB(24,18,24), Color3.fromRGB(238,49,77)},
    Obsidian = {Color3.fromRGB(8,8,9), Color3.fromRGB(24,24,27), Color3.fromRGB(170,170,180)},
    Frost = {Color3.fromRGB(9,18,26), Color3.fromRGB(20,35,48), Color3.fromRGB(95,202,255)},
    Void = {Color3.fromRGB(13,8,22), Color3.fromRGB(28,19,44), Color3.fromRGB(174,111,255)},
    Rukia = {Color3.fromRGB(12,16,24), Color3.fromRGB(27,32,44), Color3.fromRGB(180,218,255)},
}
local theme = "Crimson"
local function finiteNumber(value)
    if type(value) ~= "number" and type(value) ~= "string" then return nil end
    local number = tonumber(value)
    if not number or number ~= number or math.abs(number) == math.huge then return nil end
    return number
end
local function validKey(value)
    return typeof(value) == "EnumItem" and value.EnumType == Enum.KeyCode and value ~= Enum.KeyCode.Unknown
end
local function create(class, props, parent)
    local obj = Instance.new(class)
    for k,v in pairs(props) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function round(obj, radius)
    create("UICorner", {CornerRadius=UDim.new(0,radius or 8)}, obj)
end
local function text(parent, value, class)
    return create(class or "TextLabel", {Text=value, Font=Enum.Font.Gotham,
        TextSize=13, TextColor3=Color3.fromRGB(240,240,246), BackgroundTransparency=1,
        BorderSizePixel=0}, parent)
end
function UI:Theme(name)
    if not themes[name] then return false end
    theme = name
    return true
end
function UI:AddWindow(title, subtitle)
    local player = assert(Players.LocalPlayer, "HollowUI requires a client")
    local parent = player:WaitForChild("PlayerGui",10)
    assert(parent, "PlayerGui unavailable")
    local old=parent:FindFirstChild("HollowUIWindow")
    if old then old:Destroy() end
    local win={connections={}, colors={}, tabs={}, cleanups={}, closed=false, key=Enum.KeyCode.RightShift}
    local function connect(signal, fn)
        local c=signal:Connect(fn); table.insert(win.connections,c); return c
    end
    local function paint(obj, prop, index)
        obj[prop]=themes[theme][index]
        table.insert(win.colors,{obj,prop,index})
    end
    local function callback(fn, ...)
        if type(fn) ~= "function" then return end
        local ok,err=pcall(fn,...)
        if not ok then warn("[HollowUI] "..tostring(err)) end
    end
    local gui=create("ScreenGui",{Name="HollowUIWindow",ResetOnSpawn=false,DisplayOrder=25},parent)
    win.Gui=gui
    local panel=create("Frame",{Size=UDim2.fromOffset(520,410),AnchorPoint=Vector2.new(.5,.5),Position=UDim2.fromScale(.5,.5),BorderSizePixel=0},gui)
    win.Frame=panel; round(panel,14); paint(panel,"BackgroundColor3",1)
    local border=create("UIStroke",{Thickness=1.2},panel); paint(border,"Color",3)
    local scale=create("UIScale",{},panel)
    local cameraConn
    local function resize()
        local cam=workspace.CurrentCamera
        if cam then local v=cam.ViewportSize; scale.Scale=math.max(.25,math.min(1,(v.X-20)/520,(v.Y-55)/410)) end
    end
    local function watchCamera()
        if cameraConn then cameraConn:Disconnect() end
        local cam=workspace.CurrentCamera
        if cam then cameraConn=cam:GetPropertyChangedSignal("ViewportSize"):Connect(resize) end
        resize()
    end
    connect(workspace:GetPropertyChangedSignal("CurrentCamera"),watchCamera); watchCamera()
    local header=create("Frame",{Size=UDim2.new(1,0,0,65),BackgroundTransparency=1,Active=true},panel)
    local brand=text(header,title or "HOLLOW HUB"); brand.Font=Enum.Font.GothamBold; brand.TextSize=23; brand.TextXAlignment=Enum.TextXAlignment.Left; brand.Position=UDim2.fromOffset(15,9); brand.Size=UDim2.fromOffset(395,29); paint(brand,"TextColor3",3)
    local sub=text(header,subtitle or "DEVELOPER INTERFACE"); sub.TextXAlignment=Enum.TextXAlignment.Left; sub.Position=UDim2.fromOffset(16,39); sub.Size=UDim2.fromOffset(395,18); sub.TextColor3=Color3.fromRGB(165,160,173)
    local function button(p,label)
        local b=text(p,label,"TextButton"); b.BackgroundTransparency=0; b.AutoButtonColor=true; round(b); paint(b,"BackgroundColor3",2); return b
    end
    local hide=button(header,"−"); hide.Size=UDim2.fromOffset(34,34); hide.Position=UDim2.fromOffset(436,14)
    local close=button(header,"×"); close.Size=UDim2.fromOffset(34,34); close.Position=UDim2.fromOffset(476,14)
    local reopen=button(gui,"HOLLOW"); reopen.Size=UDim2.fromOffset(92,36); reopen.Position=UDim2.fromOffset(12,12); reopen.Visible=false
    function win:SetVisible(value) panel.Visible=value==true; reopen.Visible=not panel.Visible end
    function win:OnDestroy(fn) table.insert(self.cleanups,fn) end
    local function cleanup()
        if win.closed then return end
        win.closed=true
        if cameraConn then cameraConn:Disconnect() end
        for _,c in ipairs(win.connections) do c:Disconnect() end
        for _,fn in ipairs(win.cleanups) do callback(fn) end
        table.clear(win.connections); table.clear(win.colors); table.clear(win.cleanups)
    end
    function win:Destroy() cleanup(); gui:Destroy() end
    connect(gui.Destroying,cleanup); connect(close.Activated,function() win:Destroy() end)
    connect(hide.Activated,function() win:SetVisible(false) end); connect(reopen.Activated,function() win:SetVisible(true) end)
    local capture, cancelCapture=nil,nil
    local drag, origin, start
    connect(header.InputBegan,function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then drag=i; origin=i.Position; start=panel.Position end
    end)
    connect(UIS.InputChanged,function(i)
        if drag and (i==drag or (drag.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then
            local d=i.Position-origin; panel.Position=UDim2.new(start.X.Scale,start.X.Offset+d.X,start.Y.Scale,start.Y.Offset+d.Y)
        end
    end)
    connect(UIS.InputEnded,function(i) if i==drag then drag=nil end end)
    connect(UIS.WindowFocusReleased,function()
        drag=nil
        if cancelCapture then cancelCapture() end
        capture,cancelCapture=nil,nil
    end)
    connect(UIS.InputBegan,function(i,processed)
        if capture then
            if i.KeyCode==Enum.KeyCode.Escape then
                if cancelCapture then cancelCapture() end
                capture,cancelCapture=nil,nil
                return
            end
            if validKey(i.KeyCode) and not UIS:GetFocusedTextBox() then
                local fn=capture
                capture,cancelCapture=nil,nil
                fn(i.KeyCode)
            end
            return
        end
        if not processed and not UIS:GetFocusedTextBox() and i.KeyCode==win.key then win:SetVisible(not panel.Visible) end
    end)
    local nav=create("ScrollingFrame",{Position=UDim2.fromOffset(12,67),Size=UDim2.fromOffset(124,330),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=2,BackgroundTransparency=1,BorderSizePixel=0},panel)
    create("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},nav)
    local pages=create("Frame",{Position=UDim2.fromOffset(145,67),Size=UDim2.fromOffset(363,330),BackgroundTransparency=1},panel)
    function win:Theme(name)
        if not UI:Theme(name) then return false end
        for _,entry in ipairs(self.colors) do if entry[1].Parent then entry[1][entry[2]]=themes[theme][entry[3]] end end
        if self.selected then self:Select(self.selected) end
        return true
    end
    function win:Select(tab)
        self.selected=tab
        for _,t in ipairs(self.tabs) do t.Page.Visible=t==tab; t.Button.TextColor3=t==tab and themes[theme][3] or Color3.fromRGB(240,240,246) end
    end
    function win:Notify(title2,message,duration)
        if self.closed then return end
        local toast=create("TextLabel",{Text=tostring(title2).."  |  "..tostring(message),TextWrapped=true,TextSize=13,Font=Enum.Font.Gotham,TextColor3=Color3.fromRGB(245,245,250),Size=UDim2.new(1,-24,0,48),Position=UDim2.new(0,12,1,-60),ZIndex=20,BorderSizePixel=0},panel)
        toast.BackgroundColor3=themes[theme][2]; round(toast)
        task.delay(math.clamp(finiteNumber(duration) or 3,1,15),function() if toast.Parent then toast:Destroy() end end)
    end
    local function valueControl(initial, normalize, render, fn)
        local current=normalize(initial)
        local control={}
        function control:Get() return current end
        function control:Value(value, silent)
            if win.closed or value==nil then return current end
            local nextValue=normalize(value)
            if nextValue==nil then return current end
            local changed=nextValue~=current; current=nextValue; render(current)
            if changed and not silent then callback(fn,current) end
            return current
        end
        render(current)
        return control
    end
    function win:AddTab(name)
        local tab={}
        local b=button(nav,name); b.Size=UDim2.new(1,-4,0,38); b.LayoutOrder=#self.tabs+1
        local page=create("ScrollingFrame",{Size=UDim2.fromScale(1,1),CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,BackgroundTransparency=1,BorderSizePixel=0,Visible=false},pages)
        create("UIListLayout",{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder},page)
        tab.Page=page; tab.Button=b; table.insert(self.tabs,tab); connect(b.Activated,function() self:Select(tab) end)
        if not self.selected then self:Select(tab) end
        function tab:AddSection(name2)
            local section={}
            local frame=create("Frame",{Size=UDim2.new(1,-7,0,0),AutomaticSize=Enum.AutomaticSize.Y,BorderSizePixel=0},page); paint(frame,"BackgroundColor3",2); round(frame)
            local padding=create("UIPadding",{PaddingTop=UDim.new(0,9),PaddingBottom=UDim.new(0,9),PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,9)},frame)
            create("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},frame)
            local order=0
            local function row(obj,h) order+=1; obj.LayoutOrder=order; obj.Size=UDim2.new(1,0,0,h or 34); return obj end
            local heading=row(text(frame,string.upper(name2)),22); heading.TextXAlignment=Enum.TextXAlignment.Left; heading.Font=Enum.Font.GothamBold; paint(heading,"TextColor3",3)
            function section:AddLabel(value)
                local l=row(text(frame,tostring(value)),28); l.TextXAlignment=Enum.TextXAlignment.Left
                return {Instance=l,Value=function(_,v) l.Text=tostring(v) end,Get=function() return l.Text end}
            end
            function section:AddButton(label,fn)
                local x=row(button(frame,label)); connect(x.Activated,function() callback(fn) end); return x
            end
            function section:AddToggle(label,initial,fn)
                local x=row(button(frame,"")); local c=valueControl(initial,function(v) return v==true end,function(v) x.Text=label..(v and "   [ON]" or "   [OFF]") end,fn)
                connect(x.Activated,function() c:Value(not c:Get()) end); return c
            end
            function section:AddSlider(label,min,max,initial,fn)
                assert(finiteNumber(min) and finiteNumber(max) and type(min)=="number" and type(max)=="number" and max>min,"Invalid slider range")
                local f=row(create("Frame",{BackgroundTransparency=1},frame),48)
                local l=text(f,""); l.Size=UDim2.new(1,0,0,20); l.TextXAlignment=Enum.TextXAlignment.Left
                local track=create("TextButton",{Text="",BackgroundColor3=themes[theme][1],BorderSizePixel=0,Size=UDim2.new(1,0,0,16),Position=UDim2.fromOffset(0,25)},f); round(track)
                local fill=create("Frame",{BorderSizePixel=0,Active=false},track); round(fill); paint(fill,"BackgroundColor3",3)
                local c=valueControl(initial,function(v) return math.clamp(math.floor((finiteNumber(v) or min)+.5),min,max) end,function(v) l.Text=label..": "..tostring(v); fill.Size=UDim2.fromScale((v-min)/(max-min),1) end,fn)
                local active
                local function update(i) if track.AbsoluteSize.X>0 then c:Value(min+math.clamp((i.Position.X-track.AbsolutePosition.X)/track.AbsoluteSize.X,0,1)*(max-min)) end end
                connect(track.InputBegan,function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 or i.UserInputType==Enum.UserInputType.Touch then active=i; update(i) end end)
                connect(UIS.InputChanged,function(i) if active and (i==active or (active.UserInputType==Enum.UserInputType.MouseButton1 and i.UserInputType==Enum.UserInputType.MouseMovement)) then update(i) end end)
                connect(UIS.InputEnded,function(i) if i==active then active=nil end end); connect(UIS.WindowFocusReleased,function() active=nil end)
                return c
            end
            function section:AddDropdown(label,options,initial,fn)
                assert(type(options)=="table", "Invalid dropdown options")
                local x=row(button(frame,"")); local values=table.clone(options)
                local choices=row(create("Frame",{BackgroundTransparency=1,AutomaticSize=Enum.AutomaticSize.Y,Visible=false},frame),0)
                create("UIListLayout",{Padding=UDim.new(0,3)},choices)
                local choiceConnections={}
                local c=valueControl(initial,function(v) return table.find(values,v) and v or values[1] or "" end,function(v) x.Text=label..": "..tostring(v).."  ▾" end,fn)
                local function populate()
                    for _,conn in ipairs(choiceConnections) do conn:Disconnect() end
                    table.clear(choiceConnections)
                    for _,child in ipairs(choices:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
                    for _,option in ipairs(values) do
                        local choice=text(choices,tostring(option),"TextButton"); choice.Size=UDim2.new(1,0,0,30); choice.BackgroundTransparency=.5; choice.BackgroundColor3=themes[theme][1]; round(choice)
                        table.insert(choiceConnections,choice.Activated:Connect(function() c:Value(option); choices.Visible=false end))
                    end
                end
                win:OnDestroy(function() for _,conn in ipairs(choiceConnections) do conn:Disconnect() end end)
                connect(x.Activated,function() choices.Visible=not choices.Visible end)
                function c:Refresh(nextValues)
                    if type(nextValues)~="table" or win.closed then return false end
                    values=table.clone(nextValues); self:Value(self:Get(),true); populate(); return true
                end
                populate()
                return c
            end
            function section:AddKeybind(label,initial,fn)
                local x=row(button(frame,""))
                assert(validKey(initial), "Invalid initial keybind")
                local c=valueControl(initial,function(v) if validKey(v) then return v end return nil end,function(v) x.Text=label..": "..v.Name end,fn)
                local function restoreLabel() x.Text=label..": "..c:Get().Name end
                connect(x.Activated,function()
                    if capture then return end
                    x.Text=label..": press a key (Esc cancels)"
                    cancelCapture=restoreLabel
                    capture=function(k) c:Value(k); restoreLabel() end
                end)
                return c
            end
            function section:AddTextInput(label,placeholder,initial,fn,multiline)
                local l=row(text(frame,label),20); l.TextXAlignment=Enum.TextXAlignment.Left
                local x=row(text(frame,"","TextBox"),multiline and 88 or 36); x.BackgroundTransparency=0; x.ClearTextOnFocus=false; x.PlaceholderText=placeholder or ""; x.MultiLine=multiline==true; x.TextWrapped=x.MultiLine; round(x); paint(x,"BackgroundColor3",1)
                local c=valueControl(initial,function(v) return tostring(v or "") end,function(v) x.Text=v end,fn)
                connect(x.FocusLost,function() c:Value(x.Text) end); return c
            end
            return section
        end
        return tab
    end
    return win
end
return UI

end)()

--!nonstrict
-- Hollow Hub | Local visual and performance dashboard
-- Intended for a LocalScript in an experience you own or develop.
-- No external loaders, private remotes, or executor-only APIs.

-- Integration contract for a game-owned training controller, not a Roblox API.
-- GetTrainingState() -> {defenseWindow: boolean, repeatAllowed: boolean}
-- RequestDefense(mode: string) -> boolean (true only if accepted by controller)
-- The game server must independently authorize every action.
-- Test panel: only named regression suites, no gameplay actions.
local function attachCombat(win, remote)
    local tab=win:AddTab("Combat tests")
    local section=tab:AddSection("Server regression tests")
    local status=section:AddLabel("Ready | Studio only")
    local summary=section:AddLabel("No tests executed")
    local results={}
    local busy=false
    local modes={"Auto Parry","Auto Spam","Manual Spam","Input Validation","All"}
    for _,mode in ipairs(modes) do
        section:AddButton("Test: "..mode,function()
            if busy or win.closed then return end
            busy=true
            status:Value("Running: "..mode)
            summary:Value("Waiting for server results")
            for _,label in ipairs(results) do label:Value("") end
            local ok,report=pcall(function() return remote:InvokeServer(mode) end)
            busy=false
            if win.closed then return end
            if not ok or type(report)~="table" or report.ok~=true then
                status:Value("Test unavailable or rejected")
                summary:Value("Check server output")
                return
            end
            status:Value(report.reference and "Reference policy only" or "Game validator fixture")
            summary:Value(string.format("PASS %d | FAIL %d | Checks %d",report.passed,report.failed,report.assertions))
            for index,entry in ipairs(report.cases) do
                local label=results[index]
                if label then
                    label:Value((entry.passed and "PASS | " or "FAIL | ")..entry.name)
                end
            end
        end)
    end
    for i=1,8 do results[i]=section:AddLabel("") end
    section:AddLabel("Details are printed in server Output.")
    section:AddLabel("No live combat or automated player input.")
end

local function boot(combatController)
    local Players = game:GetService("Players")
    local UIS = game:GetService("UserInputService")
    local RunService = game:GetService("RunService")
    local Lighting = game:GetService("Lighting")
    local CollectionService = game:GetService("CollectionService")
    local player = Players.LocalPlayer
    if not player then return end
    local playerGui = player:WaitForChild("PlayerGui", 10)
    if not playerGui then return end
    if playerGui:FindFirstChild("HollowUIWindow") then
        warn("[Hollow Hub] A session is already open.")
        return
    end

    local palette = {
        bg = Color3.fromRGB(9, 9, 12),
        panel = Color3.fromRGB(21, 17, 23),
        border = Color3.fromRGB(93, 29, 43),
        red = Color3.fromRGB(238, 49, 77),
        text = Color3.fromRGB(245, 239, 243),
        muted = Color3.fromRGB(163, 151, 161),
    }
    local state = { lowGraphics = false, stats = true, alive = true, ballStats = false, decorations = false, abilities = false }
    local connections = {}
    local saved = {}
    local effectClasses = {
        BloomEffect = true, BlurEffect = true,
        DepthOfFieldEffect = true, SunRaysEffect = true,
    }

    local function disconnect(key)
        local c = connections[key]
        if c then c:Disconnect(); connections[key] = nil end
    end
    local function bind(key, signal, callback)
        disconnect(key)
        local c = signal:Connect(callback)
        connections[key] = c
        return c
    end
    local function create(class, properties, parent)
        local object = Instance.new(class)
        for k, v in pairs(properties) do object[k] = v end
        object.Parent = parent
        return object
    end
    local function round(object, radius)
        create("UICorner", {CornerRadius = UDim.new(0, radius)}, object)
    end
    local function stroke(object)
        create("UIStroke", {Color = palette.border, Thickness = 1}, object)
    end
    local function label(parent, text, size, pos, color, fontSize)
        return create("TextLabel", {
            BackgroundTransparency = 1, Size = size, Position = pos,
            Text = text, TextColor3 = color or palette.text,
            Font = Enum.Font.Gotham, TextSize = fontSize or 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, parent)
    end
    local function button(parent, text, size, pos)
        local b = create("TextButton", {
            BackgroundColor3 = palette.panel, BorderSizePixel = 0,
            Size = size, Position = pos, Text = text,
            Font = Enum.Font.GothamBold, TextSize = 12,
            TextColor3 = palette.text, AutoButtonColor = true,
        }, parent)
        round(b, 8); stroke(b)
        return b
    end

    local function saveAndSet(object, property, value)
        local ok, original = pcall(function() return object[property] end)
        if not ok then return false end
        local record = saved[object]
        if not record then record = {}; saved[object] = record end
        if record[property] == nil then record[property] = {value = original} end
        return pcall(function() object[property] = value end)
    end
    local function restoreGraphics()
        for object, record in pairs(saved) do
            for property, entry in pairs(record) do
                pcall(function() object[property] = entry.value end)
            end
        end
        table.clear(saved)
    end
    local function processEffect(object)
        if effectClasses[object.ClassName] then
            saveAndSet(object, "Enabled", false)
        end
    end
    local function setLowGraphics(enabled)
        enabled = enabled == true
        if state.lowGraphics == enabled then return end
        state.lowGraphics = enabled
        if enabled then
            saveAndSet(Lighting, "GlobalShadows", false)
            saveAndSet(Lighting, "EnvironmentDiffuseScale", 0)
            saveAndSet(Lighting, "EnvironmentSpecularScale", 0)
            local terrain = workspace:FindFirstChildOfClass("Terrain")
            if terrain then
                saveAndSet(terrain, "WaterWaveSize", 0)
                saveAndSet(terrain, "WaterWaveSpeed", 0)
                saveAndSet(terrain, "WaterReflectance", 0)
            end
            for _, object in ipairs(Lighting:GetDescendants()) do
                processEffect(object)
            end
            bind("lightingAdded", Lighting.DescendantAdded, function(object)
                if state.lowGraphics then processEffect(object) end
            end)
            bind("lightingRemoving", Lighting.DescendantRemoving, function(object)
                local record = saved[object]
                if record then
                    for property, entry in pairs(record) do
                        pcall(function() object[property] = entry.value end)
                    end
                    saved[object] = nil
                end
            end)
        else
            disconnect("lightingAdded")
            disconnect("lightingRemoving")
            restoreGraphics()
        end
    end

    local win = HollowUI:AddWindow("HOLLOW HUB", "STUDIO SECURITY TEST")
    local gui = win.Gui
    local performance = win:AddTab("Performance"):AddSection("Graphics and FPS")
    local visual = win:AddTab("Visual"):AddSection("Public telemetry")
    attachCombat(win, combatController)
    local settings = win:AddTab("Settings"):AddSection("Interface")
    local stats = performance:AddLabel("FPS: -- | Frame: -- ms").Instance
    local ballText = visual:AddLabel("Ball telemetry disabled").Instance

    local function setStats(enabled)
        state.stats = enabled == true
        disconnect("fps")
        if state.stats then
            local frames, elapsed = 0, 0
            stats.Text = "FPS: --   |   Frame: -- ms"
            bind("fps", RunService.RenderStepped, function(dt)
                frames += 1
                elapsed += dt
                if elapsed >= 0.5 then
                    stats.Text = string.format("FPS: %.0f   |   Frame: %.1f ms", frames/elapsed, elapsed*1000/frames)
                    frames, elapsed = 0, 0
                end
            end)
        end
        if not state.stats then stats.Text = "FPS monitor disabled" end
    end
    -- Only objects deliberately tagged by the experience developer are monitored.
    local function setBallStats(enabled)
        state.ballStats = enabled == true
        disconnect("ballTelemetry")
        if not state.ballStats then
            ballText.Text = "Ball telemetry disabled"
            return
        end
        local elapsed = 0
        local peaks = setmetatable({}, {__mode = "k"})
        ballText.Text = "Waiting for HollowBall tags..."
        bind("ballTelemetry", RunService.Heartbeat, function(dt)
            elapsed += dt
            if elapsed < 0.2 then return end
            elapsed = 0
            local count, speed, peak = 0, 0, 0
            local present = {}
            for _, object in ipairs(CollectionService:GetTagged("HollowBall")) do
                if object:IsA("BasePart") and object:IsDescendantOf(workspace) then
                    local velocity = object.AssemblyLinearVelocity.Magnitude
                    if velocity ~= velocity or velocity == math.huge then continue end
                    present[object] = true
                    peaks[object] = math.max(peaks[object] or 0, velocity)
                    count += 1
                    speed = math.max(speed, velocity)
                    peak = math.max(peak, peaks[object])
                end
            end
            for object in pairs(peaks) do
                if not present[object] then peaks[object] = nil end
            end
            ballText.Text = count == 0 and "No tagged balls available" or
                string.format("%d balls | %.0f / %.0f studs/s", count, speed, peak)
        end)
    end

    -- Reversible, local-only decorative VFX. Never changes collision or physics.
    local decorations = {}
    local function restoreDecoration(object)
        local original = decorations[object]
        if original ~= nil then
            pcall(function() object.Enabled = original end)
            decorations[object] = nil
        end
    end
    local function hideDecoration(object)
        if not object:IsDescendantOf(workspace) then return end
        if not (object:IsA("ParticleEmitter") or object:IsA("Beam") or object:IsA("Trail")) then return end
        if decorations[object] == nil then decorations[object] = object.Enabled end
        object.Enabled = false
    end
    local function restoreDecorations()
        for object, original in pairs(decorations) do
            pcall(function() object.Enabled = original end)
        end
        table.clear(decorations)
    end
    local function setDecorationsHidden(enabled)
        state.decorations = enabled == true
        disconnect("decorAdded")
        disconnect("decorRemoved")
        disconnect("decorWorldAdded")
        disconnect("decorWorldRemoved")
        if state.decorations then
            for _, object in ipairs(CollectionService:GetTagged("HollowDecorative")) do
                hideDecoration(object)
            end
            bind("decorAdded", CollectionService:GetInstanceAddedSignal("HollowDecorative"), hideDecoration)
            bind("decorRemoved", CollectionService:GetInstanceRemovedSignal("HollowDecorative"), restoreDecoration)
            bind("decorWorldAdded", workspace.DescendantAdded, function(object)
                if CollectionService:HasTag(object, "HollowDecorative") then hideDecoration(object) end
            end)
            bind("decorWorldRemoved", workspace.DescendantRemoving, restoreDecoration)
        else
            restoreDecorations()
        end
    end
    -- Developer-authorized public ability display: tag a BasePart with
    -- HollowPublicAbility and set its PublicAbility string attribute.
    -- Labels are occluded by geometry and never alter gameplay state.
    local abilityLabels = {}
    local function clearAbility(part)
        local record = abilityLabels[part]
        if not record then return end
        abilityLabels[part] = nil
        record.changed:Disconnect()
        record.gui:Destroy()
    end
    local function clearAbilities()
        for part in pairs(abilityLabels) do clearAbility(part) end
    end
    local function addAbility(part)
        if not state.abilities or abilityLabels[part] then return end
        if not part:IsA("BasePart") or not part:IsDescendantOf(workspace) then return end
        local billboard = create("BillboardGui", {
            Name = "HollowPublicAbilityLabel", Adornee = part,
            AlwaysOnTop = false, MaxDistance = 60,
            Size = UDim2.fromOffset(180, 24), StudsOffset = Vector3.new(0, 2, 0),
        }, gui)
        local textLabel = create("TextLabel", {
            Size = UDim2.fromScale(1, 1), BackgroundColor3 = palette.bg,
            BackgroundTransparency = 0.25, TextColor3 = palette.text,
            TextSize = 12, Font = Enum.Font.Gotham,
            TextTruncate = Enum.TextTruncate.AtEnd,
        }, billboard)
        round(textLabel, 5)
        local function refresh()
            local value = part:GetAttribute("PublicAbility")
            local valid = typeof(value) == "string" and value ~= "" and utf8.len(value) ~= nil
            billboard.Enabled = valid
            textLabel.Text = valid and (utf8.len(value) > 80 and string.sub(value,1,utf8.offset(value,81)-1) or value) or ""
        end
        abilityLabels[part] = {gui = billboard, changed = part:GetAttributeChangedSignal("PublicAbility"):Connect(refresh)}
        refresh()
    end
    local function setAbilities(enabled)
        state.abilities = enabled == true
        disconnect("abilityAdded")
        disconnect("abilityRemoved")
        disconnect("abilityWorldAdded")
        disconnect("abilityWorldRemoved")
        clearAbilities()
        if state.abilities then
            for _, part in ipairs(CollectionService:GetTagged("HollowPublicAbility")) do addAbility(part) end
            bind("abilityAdded", CollectionService:GetInstanceAddedSignal("HollowPublicAbility"), addAbility)
            bind("abilityRemoved", CollectionService:GetInstanceRemovedSignal("HollowPublicAbility"), clearAbility)
            bind("abilityWorldAdded", workspace.DescendantAdded, function(part)
                if CollectionService:HasTag(part, "HollowPublicAbility") then addAbility(part) end
            end)
            bind("abilityWorldRemoved", workspace.DescendantRemoving, clearAbility)
        end
    end
    -- Event-driven trail for explicitly developer-tagged balls only.
    local trails = {}
    local trailEnabled = false
    local function removeTrail(part)
        local record = trails[part]
        if not record then return end
        trails[part] = nil
        for _, instance in ipairs(record) do instance:Destroy() end
    end
    local function addTrail(part)
        if not trailEnabled or trails[part] or not part:IsA("BasePart") or not part:IsDescendantOf(workspace) then return end
        local offset = math.max(0.05, part.Size.Y * 0.35)
        local a = create("Attachment", {Name="HollowTrailA", Position=Vector3.new(0,offset,0)}, part)
        local b = create("Attachment", {Name="HollowTrailB", Position=Vector3.new(0,-offset,0)}, part)
        local trail = create("Trail", {
            Name="HollowVisualTrail", Attachment0=a, Attachment1=b,
            Color=ColorSequence.new(Color3.fromRGB(255,75,94),Color3.fromRGB(115,22,42)),
            Transparency=NumberSequence.new(0.15,1), Lifetime=0.3,
            FaceCamera=true, LightEmission=0.5, MinLength=0.1
        }, part)
        trails[part]={trail,a,b}
    end
    local function setTrail(enabled)
        trailEnabled = enabled == true
        disconnect("trailTagAdded")
        disconnect("trailTagRemoved")
        disconnect("trailWorldAdded")
        disconnect("trailWorldRemoved")
        for part in pairs(trails) do removeTrail(part) end
        if not trailEnabled then return end
        for _,part in ipairs(CollectionService:GetTagged("HollowBall")) do addTrail(part) end
        bind("trailTagAdded",CollectionService:GetInstanceAddedSignal("HollowBall"),addTrail)
        bind("trailTagRemoved",CollectionService:GetInstanceRemovedSignal("HollowBall"),removeTrail)
        bind("trailWorldAdded",workspace.DescendantAdded,function(part)
            if CollectionService:HasTag(part,"HollowBall") then addTrail(part) end
        end)
        bind("trailWorldRemoved",workspace.DescendantRemoving,removeTrail)
    end
    local function cleanup()
        if not state.alive then return end
        state.alive = false
        for _, connection in pairs(connections) do connection:Disconnect() end
        table.clear(connections)
        restoreGraphics()
        restoreDecorations()
        clearAbilities()
        setTrail(false)
    end
    win:OnDestroy(cleanup)
    performance:AddToggle("Anti-Lag", false, setLowGraphics)
    performance:AddToggle("FPS monitor", true, setStats)
    visual:AddToggle("Ball Stats", false, setBallStats)
    visual:AddToggle("Ball Trail", false, setTrail)
    visual:AddLabel("Ball telemetry and trails require developer-tagged objects.")
    visual:AddToggle("No Render (decorative VFX)", false, setDecorationsHidden)
    visual:AddToggle("Public ability labels", false, setAbilities)
    settings:AddDropdown("Theme", {"Crimson", "Obsidian", "Frost", "Void", "Rukia"}, "Crimson", function(v) win:Theme(v) end)
    settings:AddKeybind("Show / hide", Enum.KeyCode.RightShift, function(v) win.key=v end)
    settings:AddButton("Center window", function() win.Frame.Position=UDim2.fromScale(.5,.5) end)
    settings:AddButton("Close and restore", function() win:Destroy() end)
    setStats(true)
    win:Notify("Hollow Hub", "Dashboard ready", 3)
    return win
end

return {
    StartClient=function()
        local remote=game:GetService("ReplicatedStorage"):WaitForChild("HollowStudioRegressionV1",10)
        assert(remote and remote:IsA("RemoteFunction"),"Start the Studio server test module first")
        return boot(remote)
    end,
}
