local _, ns = ...
local api, mailer = ns.UI or DaylightUI.API, ns.Mailer
local frame, page, preview, note = nil, 1, {}, nil
local excluded, PAGE = {}, 6
local render, refresh, waitingForAdvice
local task, allRows, counts, choosing, reviewTask
local taskOrder = {"orders", "bank", "upgrades", "other", "all"}
local taskNames = {bank="Bank mail", upgrades="Alt deliveries", other="Other recipients", all="All outgoing mail"}
local taskLabels = {orders="Fill orders", bank="Mail items to your bank alt", upgrades="Mail items your alts need",
    other="Mail to other recipients", all="Review all outgoing mail"}
local reasons = {ah="Auction", de="Disenchant", bank="Bank", vendor="Vendor", friend="Profession route",
    ["return"]="Return to sender", noprice="No current AH price", payback="Payback"}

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

local function stackIdentity(item,slot)
    return table.concat({slot.bag,slot.slot,item.itemID,item.link or "",slot.count},"\031")
end

local function scan(readOnly)
    local result, bank = ns.Bags.Evaluate(nil, readOnly), ns.Config.BankAlt()
    local list, pending = {}, false
    for _, item in ipairs(result.mail) do
        local r = item.result
        local to = r.to or bank
        for _, s in ipairs(item.slots) do
            local advice=ns.ItemTreeAdvice(item.itemID,item.link,{bag=s.bag,slot=s.slot,count=s.count,item=item})
            if advice == "ItemTree loading" or advice == "Shared evaluation loading" then
                pending = true
            elseif advice == "" then
                local u=r.altUpgrade or r.altBagUpgrade
                local reason = (u and u.kind=="material" and "Materials for "..u.name) or (u and u.kind=="recipe" and "Learn recipe") or (u and u.kind=="equipment" and (u.slotName or "Equipment").." upgrade")
                    or (u and ("Bag upgrade (+"..(u.capacity-u.size)..")")) or r.what or reasons[r.route] or r.reason or "Mail"
                local stackKey=stackIdentity(item,s)
                local id = table.concat({s.bag, s.slot, item.itemID, item.link or "", s.count, to or "",
                    r.route or "", reason, u and mailer.UpgradeIdentity(u) or "",
                    u and item.sharedRows[1].item.guid or ""}, "\031")
                local group = r.route=="altUpgrade" and "upgrades" or (r.to and "other" or "bank")
                list[#list+1] = {id=id, stackKey=stackKey, item=item, slot=s, to=to, reason=reason, task=group}
            end
        end
    end
    table.sort(list, function(a,b)
        if a.to ~= b.to then return (a.to or "") < (b.to or "") end
        if a.slot.bag ~= b.slot.bag then return a.slot.bag < b.slot.bag end
        return a.slot.slot < b.slot.slot
    end)
    if not readOnly then waitingForAdvice = pending end
    return list, bank, result.settings, result
end

-- If advice changes between display and click, honor the reviewed choice
-- only for the same ordinary stack and destination. Upgrade offers must
-- still match the full identity, and a split or excluded stack is ineligible.
local function unchangedSelection(old, result, bank)
    if old.task=="upgrades" or (old.task=="bank" and old.to~=bank) then return end
    for _,group in ipairs({result.mail, result.keep or {}}) do
        for _,item in ipairs(group) do
            local r=item.result
            local ordinary=group==result.mail and r.route~="altUpgrade" and (r.to or bank)==old.to
                and ((not r.to and old.task=="bank") or (old.task=="other" and r.route==old.item.result.route))
            local revised=group==result.keep and r.shared and old.task=="bank" and not r.to and not r.held
            if (ordinary or revised) and not r.altMailExcluded and item.itemID==old.item.itemID
                and item.link==old.item.link then
                for _,slot in ipairs(item.slots) do
                    if stackIdentity(item,slot)==old.stackKey
                        and (slot.itemGUID or slot.guid)==(old.slot.itemGUID or old.slot.guid) then
                        return old
                    end
                end
            end
        end
    end
end

local function review(rows)
    allRows, counts = rows, {bank=0, upgrades=0, other=0, all=#rows}
    for _,row in ipairs(rows) do counts[row.task] = counts[row.task]+1 end
    counts.orders = ns.Orders and ns.Orders.Count() or 0
    choosing = task=="choose" or (not task and (counts.orders>0 or (counts.upgrades>0 and counts.upgrades<#rows)))
    reviewTask = task or (counts.upgrades>0 and "upgrades" or "all")
    preview = {}
    if not choosing then
        for _,row in ipairs(rows) do
            if reviewTask=="all" or reviewTask==row.task then preview[#preview+1]=row end
        end
    end
end

local function choose(key)
    if mailer.Busy() then return end
    if key=="orders" then ns.Orders.Show(true); return end
    task, page, note = key, 1, nil
    review(allRows)
    if key=="bank" and ns.Config.BankAlt() then ns.FillBankTaskRecipient() end
    render()
end

local function selected(row)
    return row.to ~= nil and not excluded[row.stackKey]
end

-- Expose copies of the same eligible stacks used in the outgoing review.
-- No preview selection changes, attachments, drafts or send operations.
if MailStewardOrderAPI then
    function MailStewardOrderAPI.OutgoingSuggestions()
        local result={}
        local me=ns.Util.NameKey(ns.PlayerName())
        for _,row in ipairs((scan(true))) do
            local recipient=ns.Util.NameKey(row.to)
            if selected(row) and recipient and recipient~=me then
                local item,s=row.item,row.slot
                result[#result+1]={bag=s.bag,slot=s.slot,itemID=item.itemID,link=item.link,
                    count=s.count,recipient=row.to,reason=row.reason}
            end
        end
        return result
    end
    MailStewardOrderAPI.OnOutgoingChanged=ns.Bags.OnInputsChanged
end

-- Derive the draft from the entire review, including rows on other pages.
-- With nothing checked, a single proposed alt still gives a useful preview.
function ns.UpgradeDraftTarget()
    if not frame or not frame:IsVisible() or choosing then return false end
    local target, mixed, any
    for _,row in ipairs(preview) do
        if selected(row) then
            if row.task~="upgrades" then return false end
            any=true
            if target and target~=row.to then mixed=true end
            target=row.to
        end
    end
    if not any then
        if reviewTask~="upgrades" or #preview==0 then return false end
        for _,row in ipairs(preview) do
            if target and target~=row.to then mixed=true end
            target=row.to
        end
    end
    if mixed then return true,nil end
    return true,target
end

local function send(useShownRecipients,upgradeApproval)
    if mailer.Busy() then mailer.RequestStop("stopped by you"); return end
    if ns.Orders and ns.Orders.DraftActive() then return end
    if not frame:IsVisible() or not ns.DaylightSendTab() then return end
    if choosing then return end
    local draft, why = ns.ReadOutgoingDraft()
    if not draft then note=why; render(); return end
    local fresh, bank, settings, result = scan()
    local byID, parts, ordered = {}, {}, {}
    for _, row in ipairs(fresh) do byID[row.id] = row end
    for _, old in ipairs(preview) do
        if selected(old) then
            local live = byID[old.id] or unchangedSelection(old,result,bank)
            if not live then
                review(fresh)
                note = "A selected stack changed. Review the list before sending."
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
        end
    end
    local items = {}
    for _, item in ipairs(ordered) do
        local r = {}
        for k,v in pairs(item.result) do r[k] = v end
        local part = ns.Bags.Part(item, parts[item], r)
        r.postage = (item.result.postage or 0) * part.stacks / item.stacks
        r.gain = mailer.GainOf(item, part.count, part.stacks, settings)
        items[#items+1] = part
    end
    if #items == 0 then return end
    local function stillReviewed()
        if mailer.Busy() or not frame:IsVisible() or choosing then return false end
        local current = {}
        for _,row in ipairs(preview) do if selected(row) then current[#current+1]=row.id end end
        return table.concat(current,"\030")
    end
    local approvalScope = stillReviewed()
    local conflict,question,onlyUpgrades=mailer.UpgradeDraftChoice(items,bank,draft)
    if upgradeApproval and upgradeApproval~=conflict then
        note="The draft or the selected items changed. Review the recipients again."
        render();return
    end
    if conflict and not upgradeApproval then
        note="Confirm the recipients before sending these items."
        if StaticPopupDialogs and StaticPopup_Show then
            local key="MAILSTEWARD_UPGRADE_RECIPIENTS"
            if not StaticPopupDialogs[key] then
                StaticPopupDialogs[key]={text="%s",button1="Send as listed",button2=CANCEL or "Cancel",
                    OnAccept=function(_,confirm) confirm() end,timeout=0,whileDead=false,hideOnEscape=true}
            end
            StaticPopup_Show(key,question,nil,function()
                if stillReviewed()==approvalScope then send(true,conflict) end
            end)
        end
        render();return
    end
    if not onlyUpgrades and useShownRecipients~=true and ns.ConfirmOutgoingRecipient and ns.ConfirmOutgoingRecipient(draft,
        function() if stillReviewed()==approvalScope then send(true) end end,function()
            note="Bank alt updated. Review the recipients before sending."
            refresh()
        end) then
        note="The To field and bank alt differ. Choose the recipients before sending."
        render();return
    end
    note = nil
    mailer.Start(items, bank, settings, draft, upgradeApproval)
    note = mailer.Status()
    render()
end

render = function()
    local pages = math.max(1, math.ceil(#preview/PAGE))
    page = math.min(page, pages)
    local count, busy = 0, mailer.Busy()
    local nTasks = 0
    for _,key in ipairs(taskOrder) do
        local control = frame.tasks[key]
        control:SetShown(choosing and counts[key]>0)
        if choosing and counts[key]>0 then
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT",12,-42-nTasks*35)
            control.text:SetText(taskLabels[key].." ("..counts[key]..")")
            nTasks = nTasks+1
        end
    end
    local multiple = counts.all>math.max(counts.upgrades,counts.bank,counts.other)
    frame.changeTask:SetShown(not choosing and (counts.orders>0 or multiple or task~=nil))
    frame.changeTask:SetEnabled(not busy)
    frame.title:SetText(choosing and "Choose a mail task" or
        (reviewTask~="all" and taskNames[reviewTask]) or "Mail Steward")
    frame:SetHeight(124 + (choosing and math.max(1,nTasks)*35 or 41*math.max(1,math.min(PAGE,#preview))))
    for _, row in ipairs(preview) do
        if selected(row) then count=count+1 end
    end
    for i, button in ipairs(frame.rows) do
        local row = preview[(page-1)*PAGE+i]
        button.row = row
        button:SetShown(row ~= nil)
        if row then
            button.icon:SetTexture(row.item.icon)
            button.name:SetText(ns.Util.LinkName(row.item.link) or tostring(row.item.itemID))
            button.qty:SetText("×" .. row.slot.count)
            button.route:SetText((row.to or "No recipient") .. "  ·  " .. row.reason)
            button.check:SetText(selected(row) and "|cff92e1be[X]|r" or "[ ]")
            button:SetEnabled(not busy and row.to ~= nil)
        end
    end
    frame.page:SetText(page .. " / " .. pages)
    frame.page:SetShown(not choosing)
    frame.prev:SetShown(not choosing)
    frame.next:SetShown(not choosing)
    frame.send:SetShown(not choosing or busy)
    frame.prev:SetEnabled(page > 1)
    frame.next:SetEnabled(page < pages)
    local canSend = ns.DaylightSendTab()
    local draftCount=0
    for index=1,ATTACHMENTS_MAX_SEND or 12 do if GetSendMailItem(index) then draftCount=draftCount+1 end end
    frame.send.text:SetText(busy and "Stop" or (draftCount>0 and count>0 and ("Send draft + "..count) or ("Send selected (" .. count .. ")")))
    local orderDraft = ns.Orders and ns.Orders.DraftActive() and not busy
    local upgradeView,alt=ns.UpgradeDraftTarget()
    if canSend and not busy and not orderDraft and ns.SyncUpgradeDraft then ns.SyncUpgradeDraft() end
    frame.send:SetEnabled(canSend and not orderDraft and (busy or count > 0) and not mailer.Stopping())
    frame.status:SetText((orderDraft and "Review the order and click Send in the mail window, or clear its attachments.") or note or (busy and mailer.Status()) or
        (not upgradeView and ns.OutgoingBatchMessage and ns.OutgoingBatchMessage()) or
        (upgradeView and not alt and count>0 and "Multiple alts selected. Each gets a separate letter.") or
        (not canSend and "Open Send Mail to send selected stacks.") or
        (draftCount>0 and count==0 and "Use Send in the mail window for the attached items.") or
        (#preview == 0 and waitingForAdvice and (not choosing or nTasks==0) and "Checking outgoing stacks…") or
        (choosing and (nTasks>0 and "Choose a mail task." or "No stacks to mail under your routing rules.")) or
        (#preview == 0 and (task and task~="all" and "No stacks left for this task." or "No stacks to mail under your routing rules.")) or
        (count == 0 and "Select a stack to include it in this mailing.") or
        (draftCount>0 and ("Include "..draftCount.." attached stack(s); matching items fill this mail first.")) or "")
end

refresh = function()
    if not frame or not frame:IsVisible() then return end
    if not mailer.Busy() or not allRows then review(scan()) end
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
    excluded[row.stackKey] = selected(row) or nil
    ns.Bags.InputsChanged("outgoing selection",true)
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
    frame.title=label(frame,"title","TOPLEFT",14,-11,260)
    frame.changeTask=button(frame,"Mail tasks",84,22,function() choose("choose") end)
    frame.changeTask:SetPoint("TOPRIGHT",-38,-8)
    frame.tasks={}
    for _,key in ipairs(taskOrder) do
        local taskKey=key
        frame.tasks[key]=button(frame,taskLabels[key],406,29,function() choose(taskKey) end)
    end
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
                local upgrade=self.row.item.result.altUpgrade
                if upgrade and upgrade.kind=="equipment" and upgrade.previousLink then
                    local previous=ns.Util.LinkName(upgrade.previousLink)
                    if previous then GameTooltip:AddLine("Replaces "..previous,1,1,1,true) end
                end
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
    -- Only confirmation callbacks can supply recipient approval to send.
    frame.send=control("Send selected",142,276,37,function() send() end)
    frame:SetScript("OnShow",refresh)
    frame:SetScript("OnHide",function() if ns.SyncUpgradeDraft then ns.SyncUpgradeDraft() end end)
end

local launcherPage, launcher
local launchers = {}
local watched, queued = {}, false
local layout
local function queueLayout()
    if queued then return end
    queued=true
    C_Timer.After(0,function()
        queued=false
        local pane,anchor=sendPage()
        if pane and pane==launcherPage and pane:IsVisible() and anchor then layout(anchor) end
    end)
end

-- Posty positions Quick Recipients after the scaled Quick Attach columns.
-- Measure visible edges in mailbox units, including when either module is off.
local function postyEdge(anchor,right)
    local edge=right
    local function include(control)
        if not control then return end
        if not watched[control] then
            watched[control]=true
            control:HookScript("OnShow",queueLayout)
            control:HookScript("OnHide",queueLayout)
            control:HookScript("OnSizeChanged",queueLayout)
        end
        local x=control:IsVisible() and control:GetRight()
        if x then edge=math.max(edge,x*control:GetEffectiveScale()/anchor:GetEffectiveScale()) end
    end
    include(_G.PostyQR_Frame)
    local i=1
    while _G["Postal_QuickAttachButton"..i] do
        include(_G["Postal_QuickAttachButton"..i])
        i=i+1
    end
    return edge
end

layout=function(anchor)
    local right=anchor:GetRight()
    local edge=right
    if right and anchor==_G.MailFrame then edge=postyEdge(anchor,right) end
    local gap=8
    local leftSpace=(anchor:GetLeft() or 0)-gap
    local rightSpace=UIParent:GetWidth()*UIParent:GetEffectiveScale()/anchor:GetEffectiveScale()-(edge or 0)-gap
    local width=frame and frame:GetWidth() or 430
    local extra=right and edge-right or 0
    local left=right and rightSpace<width and (leftSpace>=width or (extra>0 and leftSpace>rightSpace))
    local space=left and leftSpace or rightSpace
    local scale=extra>0 and space>0 and math.min(1,space/width) or 1
    local function dock(widget,y)
        if not widget then return end
        widget:ClearAllPoints()
        widget:SetScale(scale)
        local ratio=anchor:GetEffectiveScale()/widget:GetEffectiveScale()
        if left then widget:SetPoint("TOPRIGHT",anchor,"TOPLEFT",-gap*ratio,y*ratio)
        else widget:SetPoint("TOPLEFT",anchor,"TOPRIGHT",(extra+gap)*ratio,y*ratio) end
    end
    dock(launcher,-4)
    dock(frame,-35)
end

local function show()
    local pane, anchor = sendPage()
    if not pane or not pane:IsVisible() or not anchor then return end
    if not frame then build(anchor) end
    frame:SetParent(anchor)
    layout(anchor)
    if frame:IsShown() then refresh() else frame:Show() end
end

local function install()
    local pane, anchor = sendPage()
    if not pane or not anchor then return end
    local function opened()
        if pane==launcherPage or pane~=sendPage() or not pane:IsVisible() then return end
        if launcher then launcher:Hide() end
        if frame then frame:Hide() end
        launcherPage, launcher = pane, launchers[pane]
        launcher:Show()
        if ns.Features.On("autoOpen") then show() else layout(anchor) end
        -- Let Posty's own OnShow finish laying out its recipients first.
        if anchor==_G.MailFrame then queueLayout() end
    end
    if not launchers[pane] then
        launchers[pane] = button(pane.frame or pane,"Mail Steward",124,25,function()
            if frame and frame:IsVisible() then frame:Hide() else show() end
        end)
        launchers[pane]:Hide()
        pane:HookScript("OnShow",opened)
        pane:HookScript("OnHide",function()
            if launcherPage~=pane then return end
            launcherPage=nil
            if frame then frame:Hide() end
            if mailer.Busy() then mailer.RequestStop("the Send Mail tab closed") end
        end)
    end
    if pane:IsVisible() then opened() end
end

-- Daylight builds its composer on the first Send tab click. Both mail UIs
-- report compose visibility here; resolve the host after their tab switch.
if type(SetSendMailShowing)=="function" then
    hooksecurefunc("SetSendMailShowing",function(shown)
        if shown then C_Timer.After(0,install) end
    end)
end
ns.On("PLAYER_ENTERING_WORLD",install)
ns.On("MAIL_SHOW",function() C_Timer.After(0,install) end)
ns.On("MAIL_CLOSED",function()
    launcherPage=nil
    excluded, preview, page, note = {}, {}, 1, nil
    task, allRows = nil, nil
    if frame then frame:Hide() end
end)
ns.On("BAG_UPDATE_DELAYED",refresh)
ns.On("STEWARD_ORDERS_CHANGED",function() note=nil; refresh() end)
ns.On("PLAYER_MONEY",refresh)
ns.On("MAIL_SEND_INFO_UPDATE",function() note=nil; refresh() end)
ns.Bags.OnInputsChanged(function(_, lazy)
    if not lazy then refresh() end
end)
mailer.OnChanged(function() note=mailer.Status(); refresh() end)
SLASH_DAYLIGHTOUTGOINGMAIL1="/outmail"
SlashCmdList.DAYLIGHTOUTGOINGMAIL=function(input)
    if input and input:lower():match("^%s*orders?%s*$") then
        ns.Orders.Show(ns.DaylightSendTab() and ns.Orders.Count()>0)
        return
    end
    if ns.DaylightSendTab() then show() else ns.SettingsUI.Show(UIParent) end
end

local function orderSummary(tip)
    local orders = ns.Orders
    if not (orders and orders.List and DaylightOutgoingMailDB) then return end
    local ready, attached, missing, waiting, tasks = 0,0,0,0,{}
    for _,row in ipairs(orders.List()) do
        if row.fulfiller then
            ready = ready + row.carried
            attached = attached + row.staged
            missing = missing + row.withdraw
            tasks[#tasks+1] = row
        elseif row.mine then
            waiting = waiting + row.remaining
        end
    end
    if #tasks>0 then
        tip:AddDoubleLine("Orders to fill", "In bags  /  Attached  /  Needed", .4,.85,1, .4,.85,1)
        if #tasks>4 then
            tip:AddDoubleLine(#tasks.." orders", ("%d  /  %d  /  %d"):format(ready,attached,missing), 1,1,1, 1,1,1)
        end
        for i=1,math.min(4,#tasks) do
            local row=tasks[i]
            tip:AddDoubleLine(row.name.." → "..row.requester,
                ("%d  /  %d  /  %d"):format(row.carried,row.staged,row.withdraw), 1,1,1,
                row.withdraw>0 and 1 or .55, row.withdraw>0 and .75 or 1, .55)
        end
        if #tasks>4 then tip:AddLine(("and %d more"):format(#tasks-4),.8,.85,.9) end
    end
    if waiting>0 then
        tip:AddDoubleLine("Requested by you",waiting.." still due",1,1,1,1,.8,.4)
    elseif #tasks==0 then tip:AddLine("No open orders.",.8,.85,.9) end
end

local broker = LibStub and LibStub("LibDataBroker-1.1", true)
if broker then
    broker:NewDataObject("Mail Steward", {
        type="launcher", icon="Interface\\Icons\\INV_Letter_15", label="Mail Steward",
        OnClick=function(_, mouse)
            if mouse == "RightButton" then ns.RoutesUI.Show(UIParent)
            elseif IsShiftKeyDown() then SlashCmdList.DAYLIGHTOUTGOINGMAIL("orders")
            else SlashCmdList.DAYLIGHTOUTGOINGMAIL() end
        end,
        OnTooltipShow=function(tip)
            if not tip.NumLines or tip:NumLines()==0 then tip:AddLine("Mail Steward") end
            if tip.AddDoubleLine then orderSummary(tip) end
            tip:AddLine(ns.DaylightSendTab() and "Click to review outgoing stacks." or "Click for mail settings.")
            tip:AddLine("Right-click for routing.")
            tip:AddLine("Shift-click for orders.")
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

