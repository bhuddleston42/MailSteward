local _, ns = ...
local api, mailer = ns.UI or DaylightUI.API, ns.Mailer
local frame, page, preview, choices, note = nil, 1, {}, {}, nil
local excluded, PAGE = {}, 6
local render, refresh
local reasons = {ah="Auction", de="Disenchant", bank="Bank", vendor="Vendor", friend="Profession route",
    ["return"]="Return to sender", noprice="Bank for pricing", payback="Payback"}

local function sendPage()
    if ns.Compose then
        local send,host=ns.Compose()
        if send and host and host.Window then return send.page,host.Window.frame end
        return
    end
    local mail = DaylightUI.Mail
    if DaylightUI.mailOwnWindow and mail and mail.Send and mail.Window then
        return mail.Send.page, mail.Window.frame
    end
end

function ns.DaylightSendTab()
    local pane = sendPage()
    return pane ~= nil and pane:IsVisible() or false
end

function ns.OutgoingDraftHasText()
    local pane = sendPage()
    if not pane then return true end
    for _, key in ipairs({"to", "subject", "body"}) do
        if pane[key] and (pane[key]:GetText() or "") ~= ""
            and not (ns.IsOutgoingDefault and ns.IsOutgoingDefault(pane[key])) then return true end
    end
    for _, key in ipairs({"gold", "silver", "copper"}) do
        if pane[key] and (tonumber(pane[key]:GetText()) or 0) > 0 then return true end
    end
    return false
end

local function scan()
    local result, bank = ns.Bags.Evaluate(), ns.Config.BankAlt()
    local list = {}
    for _, item in ipairs(result.mail) do
        local r = item.result
        local to = r.to or bank
        for _, s in ipairs(item.slots) do
            local advice=ns.ItemTreeAdvice(item.itemID,item.link,{bag=s.bag,slot=s.slot,count=s.count,item=item})
            local reason = r.what or reasons[r.route] or r.reason or "Mail"
            local stackKey=table.concat({s.bag,s.slot,item.itemID,item.link or "",s.count},"\031")
            local id = table.concat({s.bag, s.slot, item.itemID, item.link or "", s.count, to or "",
                r.route or "", reason, advice}, "\031")
            list[#list+1] = {id=id, stackKey=stackKey, item=item, slot=s, to=to, reason=reason, advice=advice}
        end
    end
    table.sort(list, function(a,b)
        if a.to ~= b.to then return (a.to or "") < (b.to or "") end
        if a.slot.bag ~= b.slot.bag then return a.slot.bag < b.slot.bag end
        return a.slot.slot < b.slot.slot
    end)
    return list, bank, result.settings
end

local function selected(row)
    if not row.to or row.advice == "ItemTree loading" or row.advice=="Shared evaluation loading" then return false end
    if excluded[row.stackKey] then return false end
    if choices[row.id] ~= nil then return choices[row.id] end
    return row.advice == ""
end

local function send(useShownRecipients)
    if mailer.Busy() then mailer.RequestStop("stopped by you"); return end
    if not frame:IsVisible() or not ns.DaylightSendTab() then return end
    local draft, why = ns.ReadOutgoingDraft()
    if not draft then note=why; render(); return end
    local fresh, bank, settings = scan()
    local byID, parts, ordered, allowedKeep = {}, {}, {}, {}
    for _, row in ipairs(fresh) do byID[row.id] = row end
    for _, old in ipairs(preview) do
        if selected(old) then
            local live = byID[old.id]
            if not live then
                preview, note = fresh, "A selected stack changed. Review the list before sending."
                render()
                return
            end
            local slots = parts[live.item]
            if not slots then
                slots = {}
                parts[live.item] = slots
                ordered[#ordered+1] = live.item
            end
            slots[#slots+1] = live.slot
            if (ns.IsKeepAdvice and ns.IsKeepAdvice(old.advice) or old.advice=="ItemTree: Keep")
                and choices[old.id] then allowedKeep[live.item] = true end
        end
    end
    local items = {}
    for _, item in ipairs(ordered) do
        local r = {}
        for k,v in pairs(item.result) do r[k] = v end
        local part = ns.Bags.Part(item, parts[item], r)
        r.postage = (item.result.postage or 0) * part.stacks / item.stacks
        r.gain = mailer.GainOf(item, part.count, part.stacks, settings)
        part.allowItemTreeKeep = allowedKeep[item] == true
        items[#items+1] = part
    end
    if #items == 0 then return end
    if useShownRecipients~=true and ns.ConfirmOutgoingRecipient and ns.ConfirmOutgoingRecipient(draft,
        function()send(true)end,function()
            note="Bank alt updated. Review the recipients before sending."
            refresh()
        end) then
        note="The To field and bank alt differ. Choose the recipients before sending."
        render();return
    end
    note = nil
    mailer.Start(items, bank, settings, draft)
    note = mailer.Status()
    render()
end

render = function()
    local pages = math.max(1, math.ceil(#preview/PAGE))
    page = math.min(page, pages)
    frame:SetHeight(124 + 41 * math.max(1, math.min(PAGE, #preview)))
    local count, busy = 0, mailer.Busy()
    for _, row in ipairs(preview) do if selected(row) then count = count + 1 end end
    for i, button in ipairs(frame.rows) do
        local row = preview[(page-1)*PAGE+i]
        button.row = row
        button:SetShown(row ~= nil)
        if row then
            button.icon:SetTexture(row.item.icon)
            button.name:SetText(ns.Util.LinkName(row.item.link) or tostring(row.item.itemID))
            button.qty:SetText("×" .. row.slot.count)
            button.route:SetText((row.to or "No recipient") .. "  ·  " .. row.reason)
            button.keep:SetText(row.advice)
            button.check:SetText(selected(row) and "|cff92e1be[X]|r" or "[ ]")
            button:SetEnabled(not busy and row.to ~= nil and row.advice ~= "ItemTree loading"
                and row.advice~="Shared evaluation loading")
        end
    end
    frame.page:SetText(page .. " / " .. pages)
    frame.prev:SetEnabled(page > 1)
    frame.next:SetEnabled(page < pages)
    local canSend = ns.DaylightSendTab()
    local draftCount=0
    for index=1,ATTACHMENTS_MAX_SEND or 12 do if GetSendMailItem(index) then draftCount=draftCount+1 end end
    frame.send.text:SetText(busy and "Stop" or (draftCount>0 and ("Send draft + "..count) or ("Send selected (" .. count .. ")")))
    frame.send:SetEnabled(canSend and (busy or count > 0) and not mailer.Stopping())
    frame.status:SetText(note or (busy and mailer.Status()) or
        (ns.OutgoingBatchMessage and ns.OutgoingBatchMessage()) or
        (not canSend and "Open Send Mail to send selected stacks.") or
        (#preview == 0 and "No stacks to mail under your routing rules.") or
        (count == 0 and "Select a stack to include it in this mailing.") or
        (draftCount>0 and ("Include "..draftCount.." attached stack(s); matching items fill this mail first.")) or "")
end

refresh = function()
    if not frame or not frame:IsVisible() then return end
    if not mailer.Busy() then preview = scan() end
    render()
end

local function label(parent, size, point, x, y, width)
    local t = api.Text(parent, size, point == "TOPRIGHT" and "RIGHT" or "LEFT")
    t:SetPoint(point, parent, point, x, y)
    if width then t:SetWidth(width); t:SetWordWrap(false) end
    return t
end

local function highlight(b)
    local light = b:CreateTexture(nil,"HIGHLIGHT")
    light:SetAllPoints(b)
    light:SetColorTexture(.40,.60,.80,.19)
end

local function button(parent, name, width, height, fn)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(width,height)
    b:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    b:SetBackdropColor(.15,.16,.18,.98)
    b:SetBackdropBorderColor(.31,.33,.36,1)
    b.text = api.Text(b,"body")
    b.text:SetPoint("CENTER")
    b.text:SetText(name)
    b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    b:SetScript("OnDisable", function(self) self:SetAlpha(.5) end)
    highlight(b)
    b:SetScript("OnClick",fn)
    return b
end

local function pick(row)
    local include=not selected(row)
    -- Remember only actual checkbox choices. A recipient/advice refresh must
    -- not turn every previously recommended stack into an implicit uncheck.
    -- Exclusions follow the same carried stack across a routing change; an
    -- explicit Keep inclusion remains tied to its exact reviewed decision ID.
    excluded[row.stackKey]=not include or nil
    choices[row.id] = include
    note = nil
    render()
end

local function build(anchor)
    frame = CreateFrame("Frame","DaylightOutgoingMailPanel",anchor,"BackdropTemplate")
    frame:Hide()
    frame:SetSize(430,370)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    frame:SetBackdropColor(.10,.105,.12,.98)
    frame:SetBackdropBorderColor(.31,.33,.36,1)
    label(frame,"title","TOPLEFT",14,-11):SetText("Mail Steward")
    local close = button(frame,"×",22,22,function() frame:Hide() end)
    close:SetPoint("TOPRIGHT",-8,-8)
    frame.rows = {}
    for i=1,PAGE do
        local b = CreateFrame("Button",nil,frame)
        b:SetSize(406,39)
        b:SetPoint("TOPLEFT",12,-42-(i-1)*41)
        highlight(b)
        b.check = label(b,"body","TOPLEFT",0,-10)
        b.icon = b:CreateTexture(nil,"ARTWORK")
        b.icon:SetSize(29,29)
        b.icon:SetPoint("LEFT",25,0)
        b.name = label(b,"body","TOPLEFT",61,-2,285)
        b.qty = label(b,"small","TOPRIGHT",-3,-3)
        b.route = label(b,"small","TOPLEFT",61,-21,218)
        b.keep = label(b,"small","TOPRIGHT",-3,-21,120)
        b.keep:SetTextColor(1,.83,.3)
        b:RegisterForClicks("LeftButtonUp","RightButtonUp")
        b:SetScript("OnClick",function(self,mouse)
            if not self.row then return end
            if mouse=="RightButton" then
                if ns.ShowStewardItemMenu then ns.ShowStewardItemMenu(self.row,self) end
            else pick(self.row) end
        end)
        b:SetScript("OnEnter",function(self)
            if self.row and self.row.item.link then
                GameTooltip:SetOwner(self,"ANCHOR_LEFT")
                GameTooltip:SetHyperlink(self.row.item.link)
                GameTooltip:AddLine(self.row.item.result.reason or self.row.reason,1,1,1,true)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        frame.rows[i]=b
    end
    local function control(name,width,x,y,fn)
        local b=button(frame,name,width,24,fn)
        b:SetPoint("TOPLEFT",frame,"BOTTOMLEFT",x,y)
        return b
    end
    frame.prev=control("<",23,12,77,function() page=page-1; render() end)
    frame.page=api.Text(frame,"small","LEFT")
    frame.page:SetPoint("TOPLEFT",frame,"BOTTOMLEFT",42,71)
    frame.next=control(">",23,83,77,function() page=page+1; render() end)
    control("Refresh",64,122,77,function() note=nil; refresh() end)
    control("Routing",68,198,77,function() ns.RoutesUI.Show(frame) end)
    control("Settings",72,278,77,function() ns.SettingsUI.Show(frame) end)
    frame.status=api.Text(frame,"small","LEFT")
    frame.status:SetPoint("TOPLEFT",frame,"BOTTOMLEFT",12,42)
    frame.status:SetWidth(242)
    frame.send=control("Send selected",142,276,37,send)
    frame:SetScript("OnShow",refresh)
end

local function show()
    local pane, anchor = sendPage()
    if not pane or not pane:IsVisible() or not anchor then return end
    if not frame then build(anchor) end
    frame:SetParent(anchor)
    frame:ClearAllPoints()
    local right = anchor:GetRight()
    if right and right + frame:GetWidth() + 10 > UIParent:GetWidth() * UIParent:GetEffectiveScale()/anchor:GetEffectiveScale()
        and (anchor:GetLeft() or 0) > frame:GetWidth()+10 then
        frame:SetPoint("TOPRIGHT",anchor,"TOPLEFT",-8,-35)
    else
        frame:SetPoint("TOPLEFT",anchor,"TOPRIGHT",8,-35)
    end
    if frame:IsShown() then refresh() else frame:Show() end
end

local launcherPage
local function install()
    local pane, anchor = sendPage()
    if not pane or not anchor or launcherPage == pane then return end
    launcherPage = pane
    local launcher = button(pane.frame or pane,"Mail Steward",124,25,function()
        if frame and frame:IsVisible() then frame:Hide() else show() end
    end)
    launcher:SetPoint("TOPLEFT",anchor,"TOPRIGHT",8,-4)
    local function opened()
        if ns.Features.On("autoOpen") then show() end
    end
    pane:HookScript("OnShow",opened)
    pane:HookScript("OnHide",function()
        if frame then frame:Hide() end
        if mailer.Busy() then mailer.RequestStop("the Send Mail tab closed") end
    end)
    if pane:IsVisible() then opened() end
end

ns.On("PLAYER_ENTERING_WORLD",install)
ns.On("MAIL_SHOW",function() C_Timer.After(0,install) end)
ns.On("MAIL_CLOSED",function()
    choices, excluded, preview, page, note = {}, {}, {}, 1, nil
    if frame then frame:Hide() end
end)
ns.On("BAG_UPDATE_DELAYED",refresh)
ns.On("PLAYER_MONEY",refresh)
ns.On("MAIL_SEND_INFO_UPDATE",function() note=nil; refresh() end)
ns.Bags.OnInputsChanged(function(_, lazy)
    if not lazy then refresh() end
end)
mailer.OnChanged(function() note=mailer.Status(); refresh() end)
SLASH_DAYLIGHTOUTGOINGMAIL1="/outmail"
SlashCmdList.DAYLIGHTOUTGOINGMAIL=function()
    if ns.DaylightSendTab() then show() else ns.SettingsUI.Show(UIParent) end
end

local broker = LibStub and LibStub("LibDataBroker-1.1", true)
if broker then
    broker:NewDataObject("Daylight Outgoing Mail", {
        type="launcher", icon="Interface\\Icons\\INV_Letter_15", label="Mail Steward",
        OnClick=function(_, mouse)
            if mouse == "RightButton" then ns.RoutesUI.Show(UIParent) else SlashCmdList.DAYLIGHTOUTGOINGMAIL() end
        end,
        OnTooltipShow=function(tip)
            tip:AddLine("Mail Steward")
            tip:AddLine(ns.DaylightSendTab() and "Click to review outgoing stacks." or "Click for mail settings.")
            tip:AddLine("Right-click for routing.")
        end,
    })
end

-- BEGIN STEWARD SHORT COMMANDS 20261203
do
    local specs = {{target="DAYLIGHTOUTGOINGMAIL",aliases={"/ms","/om","/mst"},label="Mail Steward",fallback="/outmail"}}
    local function occupied(alias)
        local upper=alias:upper()
        for _,name in ipairs({"hash_SlashCmdList","hash_EmoteTokenList","hash_ChatTypeInfoList"}) do
            local cache=_G[name]
            if type(cache)=="table" and cache[upper]~=nil then return true end
        end
        -- Pending addon aliases and native secure/emote aliases may not yet
        -- have been imported into the client's dispatch caches.
        for name,value in pairs(_G) do
            if type(name)=="string" and (name:match("^SLASH_") or name:match("^EMOTE%d+_CMD%d+$"))
                and type(value)=="string" and not (issecretvalue and issecretvalue(value))
                and value:lower()==alias then return true end
        end
        return false
    end
    local done=false
    local function register()
        if done then return end
        done=true
        for _,spec in ipairs(specs) do
            local handler=SlashCmdList[spec.target]
            if type(handler)~="function" and type(hash_SlashCmdList)=="table" then
                handler=hash_SlashCmdList[spec.fallback:upper()]
            end
            -- An intentionally inactive companion must stay inactive.
            if type(handler)=="function" then
                local key="STEWARD_SHORT_"..spec.target
                local index,first=1,nil
                for _,alias in ipairs(spec.aliases) do
                    if not occupied(alias) then
                        _G["SLASH_"..key..index]=alias
                        first=first or alias;index=index+1
                    end
                end
                if first then
                    -- Globals precede the handler: native SlashCmdList may
                    -- import aliases immediately through its metatable.
                    SlashCmdList[key]=handler
                    if spec.chosen then spec.chosen(first) end
                elseif #spec.fallback>4 then
                    print(spec.label..": short commands are in use; use "..spec.fallback..".")
                end
            end
        end
    end
    local frame=CreateFrame("Frame")
    frame:RegisterEvent("PLAYER_LOGIN")
    frame:SetScript("OnEvent",function(self)
        self:UnregisterEvent("PLAYER_LOGIN")
        C_Timer.After(0,register)
    end)
    if IsLoggedIn and IsLoggedIn() then C_Timer.After(0,register) end
end
-- END STEWARD SHORT COMMANDS 20261203

