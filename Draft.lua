local _, ns = ...
-- The compose form is input to the batch, not an obstacle to it.
local fields = {"to", "subject", "body", "gold", "silver", "copper"}
local function compose()
    local mail = DaylightUI and DaylightUI.Mail
    return mail and mail.Send, mail and mail.Send and mail.Send.page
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
        local automatic = key=="subject" and draft.autoSubject and (current[key]==""
            or send and send.state and current[key]==send.state.previousItem)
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
    draft.autoSubject=values.subject=="" or send and send.state and values.subject==send.state.previousItem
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
