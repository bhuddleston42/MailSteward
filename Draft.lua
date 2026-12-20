local _, ns = ...
-- The compose form is input to the batch, not an obstacle to it.
local fields = {"to", "subject", "body", "gold", "silver", "copper"}
local revisions = setmetatable({}, {__mode="k"})
local function compose()
    if ns.Compose then local send=ns.Compose();return send,send and send.page end
    local mail = DaylightUI and DaylightUI.Mail
    return mail and mail.Send, mail and mail.Send and mail.Send.page
end

local function revision(page)
    local tracked = revisions[page]
    if not tracked then
        tracked={value=0};revisions[page]=tracked
        for _,key in ipairs(fields) do
            local field=key
            local box=page[key]
            if box and box.HookScript then
                box:HookScript("OnTextChanged",function(_,userInput)
                    if userInput then
                        tracked.value=tracked.value+1
                        if field=="subject" then
                            tracked.subjectRevision=tracked.value
                            tracked.subjectText=box:GetText() or ""
                        end
                    end
                end)
            end
        end
    end
    return tracked.value
end

local function automaticSubject(send, page, value)
    if value == "" then return true end
    if send and send.state and send.state.reply then return false end
    if ns.IsOutgoingDefault and ns.IsOutgoingDefault(page.subject) then return true end
    if ns.IsOutgoingItemSubject then return ns.IsOutgoingItemSubject(send, page.subject) end
    return send and send.state and value == send.state.previousItem
end

-- Capture the actual composer just before dispatch, including Daylight's item
-- subject. The original batch draft can predate that automatic subject change.
function ns.CaptureOutgoingMail(mail)
    local send,page=compose()
    local values=ns.OutgoingDraftFields()
    if not page or not values then return end
    local automatic=automaticSubject(send, page, values.subject)
    local own=mail.draft~=nil
    if not own then
        own=not values.body:find("%S")
        for _,key in ipairs({"to","subject"}) do
            if values[key]:find("%S") and not (key=="subject" and automatic)
                and not (ns.IsOutgoingDefault and ns.IsOutgoingDefault(page[key])) then own=false end
        end
    end
    local _,host
    if ns.Compose then _,host=ns.Compose() end
    local window=host and host.Window or DaylightUI and DaylightUI.Mail and DaylightUI.Mail.Window
    mail.composeSent={fields=values,to=mail.to,money=ns.Util.Call(GetSendMailMoney) or 0,
        cod=ns.Util.Call(GetSendMailCOD) or 0,autoSubject=automatic,revision=revision(page),page=page,owned=own,
        reply=send.state and send.state.reply,windowReply=window and window.replyTo}
end

function ns.CompleteOutgoingMail(mail)
    local snapshot=mail.composeSent
    local send,page=compose()
    local _,host
    if ns.Compose then _,host=ns.Compose() end
    local window=host and host.Window or DaylightUI and DaylightUI.Mail and DaylightUI.Mail.Window
    if not snapshot or snapshot.cleaned or not snapshot.owned or snapshot.page~=page
        or revision(page)~=snapshot.revision or not ns.OutgoingDraftMatches(snapshot)
        or (send.state and send.state.reply)~=snapshot.reply
        or (window and window.replyTo)~=snapshot.windowReply then return end
    -- A newly attached draft must not be cleared by the previous letter's success.
    for index=1,ATTACHMENTS_MAX_SEND or ns.Mailer.PER_MAIL do
        if ns.Util.Call(GetSendMailItem,index) then return end
    end
    if not ns.CompleteOutgoingDraft(snapshot) then return end
    snapshot.cleaned=true
    return true
end

function ns.PrepareOutgoingRefresh(mail)
    local snapshot=mail.composeSent
    local send,page=compose()
    local tracked=page and revisions[page]
    -- A deliberate subject edit can equal the old automatic item title. Keep
    -- the native renderer from mistaking that newer choice for its old title.
    if snapshot and snapshot.page==page and tracked and tracked.subjectRevision
        and tracked.subjectRevision>snapshot.revision
        and page.subject:GetText()==tracked.subjectText and send.state then
        send.state.previousItem=nil
    end
end

function ns.OutgoingDraftFields()
    local _, page = compose()
    if not page then return end
    local values = {}
    for _, key in ipairs(fields) do values[key] = page[key] and (page[key]:GetText() or "") or "" end
    return values
end

function ns.OutgoingDraftMatches(draft)
    local current = ns.OutgoingDraftFields()
    if not current then return false end
    local send = compose()
    for _, key in ipairs(fields) do
        local automatic = key=="subject" and draft.autoSubject and automaticSubject(send, send.page, current[key])
        if current[key] ~= draft.fields[key] and not automatic then return false end
    end
    return (ns.Util.Call(GetSendMailMoney) or 0) == draft.money
        and (ns.Util.Call(GetSendMailCOD) or 0) == draft.cod
end

function ns.ReadOutgoingDraft()
    local send = compose()
    if send and send.state and send.state.sending then return nil, "Wait for your current mail to finish sending." end
    local values = ns.OutgoingDraftFields()
    if not values then return nil, "Open Send Mail first." end
    local draft = {fields=values, to=ns.Config.Clean(values.to), subject=values.subject, body=values.body,
        money=ns.Util.Call(GetSendMailMoney) or 0, cod=ns.Util.Call(GetSendMailCOD) or 0, stacks={}}
    draft.replyID=send and send.kind=="native" and send.state.reply and send.page.frame.replyMailID or nil
    draft.autoSubject=automaticSubject(send, send.page, values.subject)
    -- Money/COD are separate from ordinary item batching, including unsent edit-box amounts.
    for _, key in ipairs({"gold", "silver", "copper"}) do
        if (tonumber(values[key]) or 0) > 0 then return nil, "Send or remove the gold/COD amount before starting an item batch." end
    end
    if draft.money ~= 0 or draft.cod ~= 0 then return nil, "Send or remove the gold/COD amount before starting an item batch." end
    for index=1,ATTACHMENTS_MAX_SEND or ns.Mailer.PER_MAIL do
        local name, id, _, count = ns.Util.Call(GetSendMailItem, index)
        if name then
            local link = ns.Util.Call(GetSendMailItemLink, index)
            if not link or not link:match("|Hitem:") or type(count)~="number" or count<=0 then
                return nil, "Waiting for the attached item details. Try again in a moment."
            end
            id = id or tonumber(link:match("item:(%d+)"))
            if not id then return nil, "Waiting for the attached item details. Try again in a moment." end
            local item = {itemID=id, link=link, count=count, stacks=1,
                result={route="manual", reason="Manually attached", postage=30}}
            draft.stacks[#draft.stacks+1]={itemID=id, link=link, count=count, item=item, manualDraft=true}
        end
    end
    if #draft.stacks>0 and (not draft.to or not draft.to:find("%S+%s+%S+")) then
        return nil, "Enter the full recipient name for your attached items."
    end
    return draft
end

-- Clear only the form just confirmed sent. Edits made while awaiting the server stay put.
function ns.CompleteOutgoingDraft(draft)
    if not ns.OutgoingDraftMatches(draft) then return end
    local send, page = compose()
    for _, key in ipairs(fields) do if page[key] then page[key]:SetText("") end end
    if send and send.state then send.state.previousItem=nil; send.state.reply=nil end
    if send and send.Remember then
        ns.rememberingOutgoingBatch=true
        local ok,why=pcall(send.Remember,draft.to)
        ns.rememberingOutgoingBatch=nil
        if not ok then error(why,0) end
    end
    return true
end
