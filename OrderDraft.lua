-- Fill only stages a draft. The composer's own Send button submits one reviewed
-- letter through Mailer, which already snapshots the form and verifies every
-- attachment again at dispatch. Neither an inbox event nor a subject is an order.
local _, ns = ...
local Orders, Mailer = ns.Orders, ns.Mailer
local active
-- A host may update recent recipients after Confirm removed the final order
-- in this very MAIL_SEND_SUCCESS dispatch.
local delivered
function Orders.DeliveryRecipient()
    return delivered and delivered.recipient
end

local function find(id)
    for _, row in ipairs(Orders.List()) do
        if row.id == id and row.fulfiller and Orders.ValidRecipient(row) then return row end
    end
end

local function ready()
    local send, host = ns.Compose()
    if not send or not send.page or not send.page:IsVisible() then return nil, "Open Send Mail first." end
    local state = send.state or {}
    if state.reply or host and host.Window and host.Window.replyTo then return nil, "Finish your reply first." end
    if state.cod or send.kind == "native" and SendMailCODButton and SendMailCODButton:GetChecked() then
        return nil, "Turn off C.O.D. before filling an order."
    end
    if state.sending or state.waiting or C_Mail and ns.Util.Call(C_Mail.IsCommandPending) then
        return nil, "Wait for the mailbox to finish."
    end
    return send
end

local function attached()
    for i = 1, ATTACHMENTS_MAX_SEND or Mailer.PER_MAIL do
        if ns.Util.Call(GetSendMailItem, i) or ns.Util.Call(HasSendMailItem, i) then return true end
    end
end

local function amount(stacks, id)
    local total = 0
    for _, stack in ipairs(stacks) do
        if stack.itemID ~= id or tonumber(stack.link:match("|Hitem:(%d+)")) ~= id then return 0 end
        total = total + stack.count
    end
    return total
end

function Orders.DraftQuantity(id)
    if not active or active.id ~= id then return 0 end
    local draft = ns.ReadOutgoingDraft()
    if not draft or draft.to ~= active.recipient then return 0 end
    return math.min(amount(draft.stacks, active.itemID), active.limit)
end

function Orders.DraftActive()
    return active ~= nil
end

-- Cancel ownership when the last attachment is removed. Never clear a new
-- letter or replace an edited recipient while returning to ordinary mail.
local function released()
    if not active or active.filling or Mailer.WaitingForConfirmation() or attached() then return end
    local old = active
    active = nil
    local send = ns.Compose()
    local page = send and send.page
    if page and page == old.page and old.filledTo and page.to:GetText() == old.recipient
        and not (send.state and send.state.reply) and (page.body:GetText() or "") == ""
        and ((page.subject:GetText() or "") == "" or page.subject:GetText() == old.subject
            or ns.IsOutgoingDefault and ns.IsOutgoingDefault(page.subject)) then
        page.to:SetText("")
        if ns.FillOutgoingDefaults then ns.FillOutgoingDefaults(page) end
    end
    Orders.Changed()
end
ns.On("MAIL_SEND_INFO_UPDATE", function()
    if active and not active.filling then C_Timer.After(0, released) end
end)
ns.On("MAIL_CLOSED", function() active = nil end)
Mailer.OnChanged(released)

local function attach(stack, n, index)
    if GetCursorInfo() or ns.Util.Call(GetSendMailItem, index) or ns.Util.Call(HasSendMailItem, index)
        or not ns.Bags.StillThere(stack, {bound=true}) then return false end
    if n == stack.count then
        C_Container.PickupContainerItem(stack.bag, stack.slot)
    else
        C_Container.SplitContainerItem(stack.bag, stack.slot, n)
    end
    local kind, id = GetCursorInfo()
    if kind ~= "item" or id ~= stack.itemID then return false end
    ClickSendMailItemButton(index)
    return not GetCursorInfo()
end

function Orders.Prepare(id)
    released()
    if active or Mailer.Busy() or Mailer.WaitingForConfirmation() then return false, "Finish the current letter first." end
    if InCombatLockdown() then return false, "Leave combat first." end
    local send, why = ready()
    if not send then return false, why end
    local page = send.page
    local order = find(id)
    if not order then return false, "Check the order and its recipient again." end
    if order.carried < 1 then
        return false, order.kind=="craft" and "Craft the requested item first." or "Withdraw the requested items at the bank first."
    end
    local draft, problem = ns.ReadOutgoingDraft()
    if not draft then return false, problem end
    local function authored(key)
        return draft.fields[key]:find("%S") and not (ns.IsOutgoingDefault and ns.IsOutgoingDefault(page[key]))
    end
    if attached() or draft.body:find("%S") or authored("subject")
        or authored("to") and draft.to ~= order.requester then
        return false, "Finish or clear your current draft first."
    end
    if not GetCursorInfo or GetCursorInfo() then return false, "Clear the cursor first." end
    if not ns.EnsureOutgoingGuard() then return false, "Reopen the Send Mail window." end
    local stock = Orders.Stock({[order.itemID]=true})
    table.sort(stock, function(a,b) return a.count > b.count end)
    local limit = math.min(order.remaining, order.carried)
    active = {id=id, itemID=order.itemID, recipient=order.requester, guid=order.requesterGUID,
        page=page, filling=true, filledTo=not authored("to"), limit=limit}
    page.to:SetText(order.requester)
    if page.to.ClearFocus then page.to:ClearFocus() end
    if ns.Config.Clean(page.to:GetText()) ~= order.requester then
        active = nil
        page.to:SetText(draft.fields.to)
        return false, "The mail window could not set the requested recipient."
    end
    local left = limit
    for i, stack in ipairs(stock) do
        if left == 0 or i > (ATTACHMENTS_MAX_SEND or Mailer.PER_MAIL) or GetCursorInfo() then break end
        local n = math.min(left, stack.count)
        local ok, done = pcall(attach, stack, n, i)
        if not ok or not done then
            local kind, itemID = GetCursorInfo()
            if kind == "item" and itemID == order.itemID then pcall(ClearCursor) end
            break
        end
        left = left - n
    end
    if send.Render then send.Render(page) end
    active.subject, active.filling = page.subject:GetText(), nil
    released()
    if not active then return false, "No items were attached. Check the bags and try again." end
    local n = Orders.DraftQuantity(id)
    Orders.Changed()
    if n == 0 then return false, "Check the order attachments and recipient before sending." end
    return true, ("Review %d of %d for %s, then click Send."):format(n, order.remaining, order.requester)
end

function Orders.ValidateDraft(draft)
    local ticket = draft.order
    if not active or not ticket or ticket.token ~= active or active.filling then return false end
    local send = ready()
    if not send or send.page ~= active.page or draft.to ~= active.recipient then return false end
    local row = find(active.id)
    if not row or row.requesterGUID ~= active.guid or row.requester ~= active.recipient
        or row.itemID ~= active.itemID or ticket.count < 1 or ticket.count > math.min(row.remaining, active.limit)
        or ticket.count ~= amount(draft.stacks, row.itemID) or ns.Locks.IsItemLocked(row.itemID) then return false end
    for _, stack in ipairs(draft.stacks) do
        if ns.Quests.For(stack.link) or ns.Ammo.Is(stack.link) then return false end
    end
    return true
end

function Orders.SendDraft()
    if not active then return nil end
    if active.filling or Mailer.Busy() or Mailer.WaitingForConfirmation() then return false, "Wait for the current mail." end
    local draft = ns.ReadOutgoingDraft()
    if draft then draft.order = {token=active, count=amount(draft.stacks, active.itemID)} end
    if not draft or not Orders.ValidateDraft(draft) then
        -- This click belongs to the composer. Leave its fields and attachments
        -- exactly as reviewed and keep this manual letter out of order receipts.
        active = nil
        C_Timer.After(0, Orders.Changed)
        return nil
    end
    local ok = Mailer.Start({}, nil, ns.Config.Values(), draft)
    return ok, Mailer.Status()
end

Mailer.OnMailSent(function(mail)
    local ticket = mail.draft and mail.draft.order
    if not ticket or ticket.confirmed or not mail.sent then return end
    ticket.confirmed = true
    local token = ticket.token
    if active == token then active = nil end
    if mail.to == token.recipient and amount(mail.attached, token.itemID) == ticket.count then
        delivered = token
        C_Timer.After(0,function() if delivered==token then delivered=nil end end)
        Orders.Confirm(token.id, mail.to, token.itemID, ticket.count)
    end
end)
