local _, ns = ...
-- Companion hooks only: Daylight owns the form, send validation and reply handling.
local defaults, hooked, applying = {}, {}, false
local function compose()
    if ns.Compose then return ns.Compose() end
    local mail=DaylightUI and DaylightUI.Mail
    return mail and mail.Send,mail
end

function ns.IsOutgoingDefault(box)
    return box and defaults[box] ~= nil and box:GetText() == defaults[box]
end

local edited = {}
function ns.IsOutgoingItemSubject(send, box)
    return box and send and send.state and box:GetText() == send.state.previousItem
        and edited[box] ~= box:GetText()
end

local function watch(box)
    if not box or hooked[box] then return end
    hooked[box] = true
    box:HookScript("OnTextChanged", function(_, userInput)
        -- Native EditBox notifications can arrive after SetText returns, and
        -- autocomplete/render code may set the same text again. Neither makes
        -- an untouched helper value an authored draft. A real edit still does.
        if userInput then edited[box] = box:GetText()
        elseif edited[box] ~= box:GetText() then edited[box] = nil end
        if not applying and (userInput or box:GetText() ~= defaults[box]) then defaults[box] = nil end
    end)
end

local function put(box, value, replace)
    if not box or not value or value == "" then return end
    if not replace and (box:GetText() or "") ~= "" and not ns.IsOutgoingDefault(box) then return end
    if ns.IsOutgoingDefault(box) and box:GetText()==value then return end
    watch(box)
    defaults[box] = value
    applying = true
    box:SetText(value)
    applying = false
end

function ns.ClearOutgoingDefaults()
    for box in pairs(defaults) do
        if ns.IsOutgoingDefault(box) then box:SetText("") end
        defaults[box] = nil
    end
end

local routed
function ns.SyncUpgradeDraft()
    if routed or (ns.UpgradeDraftTarget and ns.UpgradeDraftTarget()) then ns.FillOutgoingDefaults() end
end

local function fillDefaults(page, bankTask)
    local send,mail=compose()
    page = page or send and send.page
    if not page or ns.Mailer.Busy() or (send and send.state and send.state.reply)
        or (mail and mail.Window and mail.Window.replyTo) then return end
    -- Refresh the subject independently of recipient routing, including
    -- when an existing draft prevents us from changing the destination.
    if page.subject and not (send and send.state and send.state.sending) then
        local title = ns.Mailer.AttachmentSubject and ns.Mailer.AttachmentSubject()
        put(page.subject, title or ns.Mailer.SUBJECT or "Outgoing Mail", title and ns.IsOutgoingItemSubject(send, page.subject))
    end
    local active,name
    if ns.UpgradeDraftTarget then active,name=ns.UpgradeDraftTarget() end
    if bankTask or active or routed==page.to then
        -- Never redirect a real letter, including a draft started on our default.
        if (send and send.state and send.state.sending)
            or (ns.Orders and ns.Orders.DraftActive and ns.Orders.DraftActive())
            or (ns.Mailer.PendingOrder and ns.Mailer.PendingOrder()) then return end
        local draft=ns.ReadOutgoingDraft()
        if not draft or #draft.stacks>0 or draft.body~=""
            or (draft.subject~="" and not ns.IsOutgoingDefault(page.subject) and not (bankTask and draft.fields.to==""))
            or (not bankTask and draft.fields.to~="" and not ns.IsOutgoingDefault(page.to)) then return end
        routed=active and page.to or nil
        if ns.IsOutgoingDefault(page.to) and (not active or not name) then
            defaults[page.to]=nil
            page.to:SetText("")
        end
    end
    if not active then
        name=ns.Config.BankAlt()
        if not name and send and send.Recent then name=send.Recent()[1] end
    end
    name = ns.Config.Clean(name)
    local own = ns.PlayerName()
    if name and (not own or name:lower() ~= own:lower()) then put(page.to, name, bankTask) end
end

function ns.FillOutgoingDefaults(page)
    fillDefaults(page, false)
end

-- An explicit task choice supplies the destination even if the mailbox
-- restored a previous recipient. Ordinary refreshes preserve manual edits.
function ns.FillBankTaskRecipient()
    fillDefaults(nil, true)
end

local queued
local function queueFill()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        local send=compose()
        if send and send.page and send.page:IsVisible() then ns.FillOutgoingDefaults(send.page) end
    end)
end

local function sameName(a,b)
    return (ns.Config.Clean(a) or ""):lower()==(ns.Config.Clean(b) or ""):lower()
end

local function context()
    return ns.Util and ns.Util.RealmKey and ns.Util.RealmKey() or ""
end

local function stillCurrent(data)
    if context()~=data.context or not sameName(ns.Config.BankAlt(),data.current) then return false end
    if data.mismatch then
        local send=compose()
        local to=send and send.page and send.page.to
        if not to or not sameName(to:GetText(),data.name) then return false end
    end
    return true
end

local function changedWhileAsking()
    if ns.Print then ns.Print("The recipient or bank setting changed. Review the recipients again.") end
end

local function setConfirmed(_,data)
    if not data or not stillCurrent(data) then changedWhileAsking();return end
    -- This is the only inferred-recipient bank write: the user clicked Set bank alt.
    ns.Config.SetBankAlt(data.name)
    queueFill()
    if data.onSet then data.onSet() end
end

local function useShown(_,data)
    if not data or not stillCurrent(data) then changedWhileAsking();return end
    if data.onKeep then data.onKeep() end
end

local function askBank(name,mismatch,onKeep,onSet)
    name=ns.Config.Clean(name)
    local bank=ns.Config.BankAlt()
    if not name or name=="" or sameName(name,bank) then return false end
    if sameName(name,ns.PlayerName()) then
        if mismatch and ns.Print then ns.Print("The To field is this character. Choose a recipient or clear it before sending selected items.") end
        return mismatch==true
    end
    -- Do not guess a surname or silently save an incomplete recipient.
    if not name:find("%S+%s+%S+") then
        if mismatch and ns.Print then ns.Print("Enter the full recipient name before choosing a bank alt.") end
        return mismatch==true
    end
    if not (StaticPopupDialogs and StaticPopup_Show) then
        if ns.Print then ns.Print("Open Mail Steward Settings to choose the bank alt explicitly.") end
        return mismatch==true
    end
    local key=mismatch and "MAILSTEWARD_BANK_MISMATCH" or "MAILSTEWARD_BANK_CHOICE"
    if not StaticPopupDialogs[key] then
        StaticPopupDialogs[key]={text="%s",button1="Set bank alt",button2=mismatch and "Cancel" or "Keep current",
            button3=mismatch and "Use shown recipients" or nil,OnAccept=setConfirmed,OnAlt=useShown,
            timeout=0,whileDead=false,hideOnEscape=true,preferredIndex=3}
    end
    local text="Set "..name.." as your bank alt?\n\nCurrent bank alt: "..(bank or "None selected")..
        "\nThis changes Mail Steward's default routing for this realm and faction."
    if mismatch then
        text="The To field and Mail Steward's bank alt differ.\n\n"..text..
            "\n\nSet bank alt updates the list for review. Use shown recipients keeps the bank setting and sends to the recipients listed in Mail Steward."
    end
    StaticPopup_Show(key,text,nil,{name=name,current=bank,context=context(),mismatch=mismatch,
        onKeep=onKeep,onSet=onSet})
    return true
end

function ns.ConfirmOutgoingRecipient(draft,onKeep,onSet)
    if not draft or not draft.to or draft.to=="" or sameName(draft.to,ns.Config.BankAlt()) then return false end
    return askBank(draft.to,true,onKeep,onSet)
end

local installed, mailerHooked
local function install()
    local send,mail=compose()
    if not send or not send.page or installed == send then return end
    installed = send
    watch(send.page.to)
    watch(send.page.subject)
    -- Fill runs after Daylight has restored any reply. Never replace a reply's fields.
    hooksecurefunc(send, "Fill", ns.FillOutgoingDefaults)
    -- Daylight can cache Fill before the hook is installed. Wait for its reply
    -- handling to finish before filling any blank fields on each tab visit.
    if send.kind~="native" and send.page.HookScript then
        send.page:HookScript("OnShow",queueFill)
    end
    if type(send.Clear) == "function" then hooksecurefunc(send, "Clear", queueFill) end
    -- Batch sending temporarily removes our placeholders so draft protection can
    -- distinguish them from real edits. Restore them only after the mailer is idle.
    if not mailerHooked and ns.Mailer.OnChanged then
        mailerHooked = true
        ns.Mailer.OnChanged(function()
            if not ns.Mailer.Busy() then queueFill() end
        end)
    end
    -- Recent-recipient history is separate from bank routing. Ask before saving
    -- a different successful manual recipient as the bank alt; never infer consent.
    hooksecurefunc(send, "Remember", function(name)
        if not ns.Mailer.Busy() and not ns.rememberingOutgoingBatch
            and not (ns.Orders and ns.Orders.IsOrderRecipient and ns.Orders.IsOrderRecipient(name))
            and not (send.state and send.state.reply) and not (mail.Window and mail.Window.replyTo) then
            askBank(name,false)
        end
        -- Daylight clears the successful letter after Remember returns.
        queueFill()
    end)
    if send.page:IsVisible() then ns.FillOutgoingDefaults(send.page) end
end

ns.On("PLAYER_ENTERING_WORLD", install)
ns.On("MAIL_SHOW", function() C_Timer.After(0, install) end)
ns.On("MAIL_SEND_INFO_UPDATE", queueFill)
