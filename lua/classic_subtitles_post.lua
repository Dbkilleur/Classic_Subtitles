-- Classic Subtitles 1.0 - Diegeau
local CONFIG = { fontSize = 22, fontFamily = "Stratum2Regular", fontAsset = "", fallbackFamily = "PrimaryRegular", width = 1220, bottomFraction = 0.84, dialogueGap = 5, transitionMs = 300, slideDistance = 18, exitSlide = 26, interval = 16, shadow = true, shadowX = 1.5, shadowY = 1.5, shadowAlpha = 0.88 }
local old = rawget(_G, "ClassicSubtitles")
if old and old.stop then pcall(old.stop) end
local S = { enabled = true, entries = setmetatable({}, {__mode="k"}), ticks = 0, motion = {} }
rawset(_G,"ClassicSubtitles",S)
local C = rawget(_G,"CLUA")
local H = rawget(_G,"xhash") or rawget(_G,"PushXHash") or (type(C)=="table" and C.PushXHash)
local hashes = {}
local function hash(k)
    if type(H)~="function" then return nil end
    if hashes[k]~=nil then return hashes[k] end
    local ok,v=pcall(H,k); if ok and v~=nil then hashes[k]=v;return v end
end
local function get(o,k)
    if o==nil then return nil end
    local ok,v=pcall(function() return o[k] end)
    if ok and v~=nil then return v end
    local h=hash(k);if h==nil then return nil end
    ok,v=pcall(function() return o[h] end);if ok then return v end
end
local function method(o,k,...)
    local f=get(o,k);if type(f)~="function" then return false end
    return pcall(f,o,...)
end
local function invoke(o,k,...)
    local f=get(o,k);if type(f)~="function" then return nil end
    local ok,v=pcall(f,...);if ok then return v end
end
local function value(o,k,...)
    local ok,v=method(o,k,...);if ok then return v end
end
local function first(o) return value(o,"getFirstChild") or value(o,"GetFirstChild") or get(o,"firstChild") end
local function nextSibling(o) return value(o,"getNextSibling") or value(o,"GetNextSibling") or get(o,"nextSibling") end
local function children(o)
    local a,seen={},{};local c=first(o)
    while c and not seen[c] and #a<128 do
        a[#a+1]=c;seen[c]=true;c=nextSibling(c)
    end
    return a
end
local function rect(o,localRect)
    local ok,l,t,r,b=method(o,localRect and "getLocalRect" or "getRect")
    if not ok then ok,l,t,r,b=method(o,localRect and "GetLocalRect" or "GetRect") end
    if ok and type(l)=="number" and type(t)=="number" and type(r)=="number" and type(b)=="number" and r>l then return l,t,r,b end
end
local function readText(o)
    local t=value(o,"getText");if type(t)~="string" then t=value(o,"GetText") end
    if type(t)=="string" then return t end
end
local function setText(o,t)
    local ok=method(o,"setText",t);if not ok then ok=method(o,"SetText",t) end;return ok
end
local function alpha(o)
    local a=value(o,"getAlpha");if type(a)~="number" then a=value(o,"GetAlpha") end
    return type(a)=="number" and a or 1
end
local function restore(e,remove)
    if e.overlay then method(e.overlay,"SetAlpha",0,0);setText(e.overlay,"") end
    if e.shadow then method(e.shadow,"SetAlpha",0,0);setText(e.shadow,"") end
    e.shadowLast=nil
    if e.hidden then
        method(e.speaker,"SetAlpha",e.speakerAlpha or 1,0)
        method(e.dialogue,"SetAlpha",e.dialogueAlpha or 1,0)
        e.hidden=false
    end
    e.last=nil
    if remove and e.overlay then method(e.overlay,"closeTree");e.overlay=nil end
    if remove and e.shadow then method(e.shadow,"closeTree");e.shadow=nil end
end
local function font(el,size)
    local handles=rawget(_G,"FONT_HANDLE")
    local fonts=rawget(_G,"FONTS")
    local function exact(t,k)
        if type(t)~="table" then return nil end
        local v=rawget(t,k)
        if v~=nil then return v end
        if type(k)=="string" then local h=hash(k);if h~=nil then return rawget(t,h) end end
    end
    local function resolve(name,strict)
        local f
        if strict then f=exact(handles,name) else f=get(handles,name) end
        if f then return f end
        local family
        if strict then family=exact(fonts,name) else family=get(fonts,name) end
        local file=get(family,"File")
        if file then return invoke(fonts,"GetFont",file) end
    end
    local function apply(f)
        if not f or f==0 then return false end
        local ok,result=method(el,"SetFont",f)
        return ok and result~=false
    end
    local function normalized(v)
        if type(v)~="string" then return "" end
        return v:lower():gsub("[^%w]","")
    end
    local function stratum(v)
        local n=normalized(v)
        return n:find("stratum2",1,true)~=nil or n:find("stratumii",1,true)~=nil
    end
    local function rank(v)
        local n=normalized(v)
        if not stratum(v) then return nil end
        if n:find("bold",1,true) or n:find("black",1,true) or n:find("light",1,true) or n:find("italic",1,true) then return nil end
        if n:find("regular",1,true) then return 1 end
        if n:find("medium",1,true) then return 3 end
        return 2
    end
    if not S.fontResolved then
        -- Never register a guessed path: missing assets can return a generic font handle.
        local candidates={}
        local function add(label,handle,asset,score)
            if handle or asset then candidates[#candidates+1]={label=label,handle=handle,asset=asset,score=score} end
        end
        for _,name in ipairs({CONFIG.fontFamily,"Stratum2","Stratum 2 Regular","Stratum 2"}) do
            local family=exact(fonts,name)
            local asset=exact(family,"File")
            add(name,exact(handles,name),asset,rank(name) or 2)
        end
        if type(fonts)=="table" then
            for key,family in pairs(fonts) do
                if type(family)=="table" then
                    local asset=exact(family,"File")
                    local score=rank(asset) or rank(key)
                    if score and asset then add(tostring(key),exact(handles,key),asset,score) end
                end
            end
        end
        if type(handles)=="table" then
            for key,handle in pairs(handles) do
                local score=rank(key)
                if score then add(tostring(key),handle,nil,score) end
            end
        end
        table.sort(candidates,function(a,b) if a.score==b.score then return a.label<b.label end;return a.score<b.score end)
        for _,candidate in ipairs(candidates) do
            local f=candidate.handle or invoke(fonts,"GetFont",candidate.asset)
            if apply(f) then S.fontHandle=f;break end
        end
        -- 2
        if not S.fontHandle and CONFIG.fontAsset~="" then
            local f=invoke(_G,"RegisterFont",CONFIG.fontAsset) or invoke(fonts,"GetFont",CONFIG.fontAsset)
            if apply(f) then S.fontHandle=f end
        end
        if not S.fontHandle then
            S.fontHandle=resolve(CONFIG.fallbackFamily,false)
        end
        S.fontResolved=true
    end
    if not apply(S.fontHandle) then
        local f=resolve(CONFIG.fallbackFamily,false)
        apply(f)
    end
    local pt=tonumber(rawget(_G,"_PT")) or 1
    if not method(el,"SetFontSize",size*pt) then return false end
    method(el,"SetMinFontSize",size*pt)
    method(el,"SetNoSystemWideFontScaling")
    return true
end
local function newElement(kind)
    return invoke(get(rawget(_G,"LUI"),kind),"new")
end
local function passive(el) method(el,"SetHandleMouse",false);method(el,"setFocusable",false) end
local function root()
    local lui=rawget(_G,"LUI")
    local r=invoke(lui,"GetRoot") or get(lui,"primaryRoot") or invoke(get(lui,"UIRoot"),"GetRootForControllerIndex",0)
    for i=1,16 do local p=value(r,"getParent");if not p or p==r then break end;r=p end
    return r
end
local function findWidget(r)
    local lui=rawget(_G,"LUI")
    local layer=invoke(get(lui,"SubtitlesLayer"),"GetLayer") or get(r,"subtitlesLayer")
    local native=get(layer,"_subtitles")
    if type(get(native,"_entryWidgets"))=="table" then return native end
    local stack={r};local seen={};local count=0
    while #stack>0 and count<2600 do
        local el=table.remove(stack)
        if el and not seen[el] and el~=S.host then
            seen[el]=true;count=count+1
            local list=get(el,"_entryWidgets")
            if type(list)=="table" and list[1] and type(get(list[1],"InitEntry"))=="function" and type(get(list[1],"ClearEntry"))=="function" then return el end
            for _,c in ipairs(children(el)) do stack[#stack+1]=c end
        end
    end
    return nil
end
local function nativeTextPair(entry,data)
    local speaker=get(entry,"hash_92ba23760babcbe")
    local dialogue=get(entry,"hash_616707a21eec4d9f")
    if speaker and dialogue and speaker~=dialogue and readText(speaker)~=nil and readText(dialogue)~=nil then return speaker,dialogue end
    local list={}
    for _,c in ipairs(children(entry)) do
        if c~=get(S.entries[entry],"overlay") and c~=get(S.entries[entry],"shadow") and type(get(c,"SetFontSize"))=="function" and readText(c)~=nil then list[#list+1]=c end
    end
    if #list~=2 then return nil end
    local loc=invoke(rawget(_G,"Engine"),"Localize",get(data,"subtitleText"))
    if type(loc)=="string" and loc~="" then
        local a,b=readText(list[1]),readText(list[2])
        if a==loc and b~=loc then return list[2],list[1] end
        if b==loc and a~=loc then return list[1],list[2] end
    end
    local l1,_,r1=rect(list[1],true);local l2,_,r2=rect(list[2],true)
    if l1 and l2 then
        local w1,w2=r1-l1,r2-l2
        if w1>w2+30 then return list[2],list[1] end
        if w2>w1+30 then return list[1],list[2] end
    end
end
local function createOverlay(entry)
    local el=newElement("UIStyledText");if not el then return nil end
    passive(el)
    if not font(el,CONFIG.fontSize) or not method(el,"SetAlignment",1) or not method(el,"SetWordWrap",true) then method(el,"closeTree");return nil end
    method(el,"SetMaxVisibleLines",6);method(el,"SetRGB",0xffffff,0)
    method(el,"SetShadowUOffset",-0.00141421,0);method(el,"SetShadowVOffset",-0.00141421,0)
    method(el,"SetShadowMinDistance",-0.2,0);method(el,"SetShadowMaxDistance",0,0)
    method(el,"SetShadowRGB",0x000000,0);method(el,"SetOutlineRGB",0x000000,0)
    method(el,"SetAlpha",0,0);method(el,"setPriority",100)
    if not method(entry,"addElement",el) then method(el,"closeTree");return nil end
    return el
end
local function createShadow(entry)
    local el=newElement("UIStyledText");if not el then return nil end
    passive(el)
    if not font(el,CONFIG.fontSize) or not method(el,"SetAlignment",1) or not method(el,"SetWordWrap",true) then method(el,"closeTree");return nil end
    method(el,"SetMaxVisibleLines",6)
    if not method(el,"SetRGB",0x000000,0) then method(el,"closeTree");return nil end
    method(el,"SetShadowRGB",0x000000,0);method(el,"SetOutlineRGB",0x000000,0)
    method(el,"SetAlpha",0,0);method(el,"setPriority",99)
    if not method(entry,"addElement",el) then method(el,"closeTree");return nil end
    return el
end
local function applyShadow(e,entry,combined,left,width,yOffset,opacity)
    if not CONFIG.shadow then return end
    if not e.shadow then e.shadow=createShadow(entry) end
    if not e.shadow then return end
    -- 3
    local plain=combined:gsub("%^x%x%x%x%x%x%x", ""):gsub("%^[%d#]", "")
    local x,y=CONFIG.shadowX,CONFIG.shadowY
    if not method(e.shadow,"SetAnchorsAndPosition",0,1,0,1,left+x,left+width+x,yOffset+y,yOffset+150+y) then
        method(e.shadow,"SetAlpha",0,0);return
    end
    if plain~=e.shadowLast then
        if not setText(e.shadow,plain) then method(e.shadow,"SetAlpha",0,0);return end
        e.shadowLast=plain
    end
    method(e.shadow,"SetAlpha",CONFIG.shadowAlpha*opacity,0)
end
local function textHeight(el,entry)
    local layout=rawget(_G,"LAYOUT")
    local controller=get(entry,"_controllerIndex") or 0
    for _,key in ipairs({"GetTextHeight","gettextheight","hash_ee84b351ebbc53ab"}) do
        local h=invoke(layout,key,el,controller)
        if type(h)=="number" and h>=CONFIG.fontSize*0.5 and h<=500 then return math.max(h,CONFIG.fontSize),true end
    end
    -- 4
    local h=value(entry,"GetEntryHeight")
    if type(h)=="number" and h>0 and h<=500 then return math.max(h,CONFIG.fontSize),false end
    return nil,false
end
-- 5
local function prepare(entry,data,widget,width)
    local e=S.entries[entry]
    if not e then e={};S.entries[entry]=e end
    if not data or value(entry,"isVisible")==false or value(entry,"GetVisible")==false then restore(e,false);return nil end
    if not e.speaker or not e.dialogue then e.speaker,e.dialogue=nativeTextPair(entry,data) end
    if not e.speaker or not e.dialogue then restore(e,false);return nil end
    local speaker,dialogue=readText(e.speaker),readText(e.dialogue)
    if speaker==nil or dialogue==nil or dialogue=="" then restore(e,false);return nil end
    if CONFIG.shadow and not e.shadow then e.shadow=createShadow(widget) end
    if not e.overlay then e.overlay=createOverlay(widget) end
    if not e.overlay then restore(e,false);return nil end
    local combined=dialogue
    if speaker:gsub("%^.",""):match("%S") then combined=speaker.." ^7"..dialogue end
    -- Preserve the existing rectangle until the placement pass (avoid transient jumps).
    if e.width~=width then
        local x=e.left or 0;local y=e.top or 0
        if not method(e.overlay,"SetAnchorsAndPosition",0,1,0,1,x,x+width,y,y+150) then restore(e,false);return nil end
        e.width=width
    end
    if combined~=e.last then
        if not setText(e.overlay,combined) then restore(e,false);return nil end
        e.last=combined
    end
    local h=textHeight(e.overlay,entry)
    local guid=get(data,"GUID")
    local key=guid~=nil and ("guid:"..tostring(guid)) or data
    return {entry=entry,e=e,key=key,combined=combined,height=h or CONFIG.fontSize,opacity=math.max(0,math.min(1,alpha(entry)))}
end
local function place(item,widget,left,width,top)
    local e=item.e
    if not method(e.overlay,"SetAnchorsAndPosition",0,1,0,1,left,left+width,top,top+150) then restore(e,false);return false end
    e.left=left;e.top=top
    if not e.hidden then e.speakerAlpha=alpha(e.speaker);e.dialogueAlpha=alpha(e.dialogue) end
    if not method(e.overlay,"SetAlpha",item.opacity,0) then restore(e,false);return false end
    e.hidden=true
    if not method(e.speaker,"SetAlpha",0,0) or not method(e.dialogue,"SetAlpha",0,0) then restore(e,false);return false end
    pcall(applyShadow,e,widget,item.combined,left,width,top,item.opacity)
    return true
end
local function clearEntries()
    for _,e in pairs(S.entries) do restore(e,true) end
    S.entries=setmetatable({},{__mode="k"});S.widget=nil;S.motion={}
end
-- 6
local function motionPosition(item,target,enterDistance)
    local m=S.motion[item.key]
    local now=S.ticks*CONFIG.interval
    if not m then
        m={from=target+enterDistance,target=target,started=now,pos=target+enterDistance}
        S.motion[item.key]=m
    elseif math.abs(m.target-target)>0.1 then
        m.from=m.pos;m.target=target;m.started=now
    end
    local t=math.max(0,math.min(1,(now-m.started)/math.max(1,CONFIG.transitionMs)))
    local easing=t*t*(3-2*t)
    m.pos=m.from+(m.target-m.from)*easing
    return m.pos
end
local function tick(r)
    S.ticks=S.ticks+1
    if invoke(rawget(_G,"Engine"),"InFrontend")==true then clearEntries();return end
    if not S.widget or S.ticks%30==1 then
        local widget=findWidget(r)
        if widget~=S.widget then clearEntries();S.widget=widget end
    end
    if not S.widget then return end
    local list=get(S.widget,"_entryWidgets");local data=get(S.widget,"_entryData")
    if type(list)~="table" or type(data)~="table" then clearEntries();return end
    local rl,rt,rr,rb=rect(r)
    local wl,wt,wr,wb=rect(S.widget)
    local ll,lt,lr,lb=rect(S.widget,true)
    if not rl or not wl or not ll then
        for _,e in pairs(S.entries) do restore(e,false) end
        return
    end
    local sx=(wr-wl)/(lr-ll)
    local sy=(lb>lt and wb>wt) and (wb-wt)/(lb-lt) or sx
    if sx<=0 or sx>10 or sy<=0 or sy>10 then
        for _,e in pairs(S.entries) do restore(e,false) end;return
    end
    local width=math.min(CONFIG.width,(rr-rl)/sx*0.84)
    local left=((rl+rr)/2-wl)/sx-width/2
    local bottom=(rt+(rb-rt)*CONFIG.bottomFraction-wt)/sy
    local active,patched=0,0
    local items={}
    for i,entry in ipairs(list) do
        if data[i] then active=active+1 end
        local item=prepare(entry,data[i],S.widget,width)
        if item then items[#items+1]=item end
    end
    -- 7
    if #items~=active then
        for _,e in pairs(S.entries) do restore(e,false) end
        S.motion={}
    else
        local seen={}
        local moving=get(S.widget,"_moveAnimInProgress")==true
        for i=#items,1,-1 do
            local item=items[i]
            local target=bottom-item.height
            local enter=CONFIG.slideDistance
            if i==#items and #items>1 and S.motion[items[i-1].key] then
                enter=math.max(enter,item.height+CONFIG.dialogueGap)
            end
            local top=motionPosition(item,target,enter)
            -- 7
            if moving and i==1 then top=top-CONFIG.exitSlide*(1-item.opacity) end
            if place(item,S.widget,left,width,top) then patched=patched+1 end
            seen[item.key]=true
            bottom=target-CONFIG.dialogueGap
        end
        for key in pairs(S.motion) do if not seen[key] then S.motion[key]=nil end end
        if patched>0 and patched~=#items then for _,e in pairs(S.entries) do restore(e,false) end;patched=0 end
    end
end
local function ensureTimer()
    if not S.enabled then return end
    local r=root();if not r then return end
    if S.host and S.root==r and value(S.host,"getParent")==r then return end
    if S.host then method(S.host,"closeTree") end
    clearEntries();S.root=r;S.fontResolved=false;S.fontHandle=nil
    local host=newElement("UIElement");if not host then return end
    passive(host);if not method(r,"addElement",host) then return end;S.host=host
    local function schedule()
        if not S.enabled or S.host~=host then return end
        local anim=value(host,"Wait",CONFIG.interval);if not anim then return end
        anim.onComplete=function()
            if not S.enabled or S.host~=host then return end
            local ok=pcall(tick,r)
            if not ok then clearEntries() end
            pcall(schedule)
        end
    end
    pcall(tick,r);schedule()
end
S.stop=function()
    S.enabled=false;clearEntries();if S.host then method(S.host,"closeTree") end
end
local input=get(rawget(_G,"LUI"),"UIRoot")
local orig=get(input,"QueueInput")
if type(orig)=="function" then
    local wrap=function(...) if S.enabled then pcall(ensureTimer) end;return orig(...) end
    pcall(function() input.QueueInput=wrap end)
    local h=hash("QueueInput");if h then pcall(function() input[h]=wrap end) end
end
pcall(ensureTimer)
