-- Send selected already sends. Keep the native composer from racing the batch
-- or mailing its freshly refilled placeholders as a second, empty letter.
local _, ns = ...
local completed = false
local installed, feet = {}, {}
local queued
local function native()
    if ns.Compose then return ns.Compose() end
    local mail = DaylightUI and DaylightUI.Mail
    return mail and mail.Send, mail
end
local function text(box) return box and box.GetText and (box:GetText() or "") or "" end
local function usefulDraft(send, mail)
    local page = send and send.page
    if not page then return true end -- unavailable integration stays with Daylight
    if send.state and send.state.reply or mail.Window and mail.Window.replyTo then return true end
    for index = 1, ATTACHMENTS_MAX_SEND or 12 do
        if ns.Util.Call(GetSendMailItem, index) then return true end
    end
    if (ns.Util.Call(GetSendMailMoney) or 0) > 0 or (ns.Util.Call(GetSendMailCOD) or 0) > 0 then return true end
    for _, key in ipairs({"gold", "silver", "copper"}) do
        if (tonumber(text(page[key])) or 0) > 0 then return true end
    end
    if text(page.body):find("%S") then return true end
    for _, key in ipairs({"to", "subject"}) do
        local box = page[key]
        if text(box):find("%S") and not (ns.IsOutgoingDefault and ns.IsOutgoingDefault(box)) then return true end
    end
    return false
end

function ns.OutgoingMainSendBlock()
    if ns.Mailer.Busy() then return "Sending...", "Mail Steward is sending. Use its Stop button to stop the batch." end
    if ns.Mailer.PendingOrder and ns.Mailer.PendingOrder() then
        return "Waiting...", "Waiting for the game to confirm the last order."
    end
    local send, mail = native()
    if send and (completed or ns.UpgradeDraftTarget and ns.UpgradeDraftTarget()) and not usefulDraft(send, mail) then
        if ns.UpgradeDraftTarget and ns.UpgradeDraftTarget() then
            return "Use panel", "Use Mail Steward to send the selected upgrades."
        end
        return "Already sent", "Sent by Mail Steward. Add items or write a new letter to send again."
    end
end

function ns.OutgoingBatchMessage()
    local label = ns.OutgoingMainSendBlock()
    if label == "Already sent" then return "Sent. No second Send is needed." end
end

local function paint()
    local send = native()
    if send and send.page and send.PaintFooter then send.PaintFooter(send.page) end
end
local function queuePaint()
    if queued then return end
    queued = true
    C_Timer.After(0, function() queued = false; paint() end)
end

local function install()
    local send = native()
    local page = send and send.page
    if not page or not page.foot or type(send.Send) ~= "function" or type(page.foot.Set) ~= "function" then return end
    if not installed[send] then
        installed[send] = true
        local original = send.Send
        send.Send = function(...)
            local _, why = ns.OutgoingMainSendBlock()
            if why then
                if send.Say then send.Say(why, "WARN") end
                paint()
                return
            end
            if ns.Orders and ns.Orders.DraftActive and ns.Orders.DraftActive() then
                local ok, message = ns.Orders.SendDraft()
                if ok ~= nil then
                    if not ok and send.Say then send.Say(message, "WARN") end
                    return
                end
            end
            return original(...)
        end
    end
    if not feet[page.foot] then
        feet[page.foot] = true
        local original = page.foot.Set
        page.foot.Set = function(self, list, ...)
            local label = ns.OutgoingMainSendBlock()
            if label and type(list) == "table" and list[1] then
                local copy, first = {}, {}
                for key, value in pairs(list) do copy[key] = value end
                for key, value in pairs(list[1]) do first[key] = value end
                first.text, first.off, first.onClick = label, true, send.Send
                copy[1] = first
                list = copy
            end
            return original(self, list, ...)
        end
        for _, key in ipairs({"to", "subject", "body", "gold", "silver", "copper"}) do
            local box = page[key]
            if box and box.HookScript then box:HookScript("OnTextChanged", queuePaint) end
        end
    end
    paint() -- replace any callback captured before the guard was installed
    return true
end
ns.EnsureOutgoingGuard = install

ns.Mailer.OnChanged(queuePaint)
if ns.Mailer.OnMailSent then ns.Mailer.OnMailSent(function(mail)
    completed=true
    -- Native Daylight's MAIL_SEND_SUCCESS handler returns early for external
    -- sends. Rebuild its item tiles/postage after the client's event settles.
    -- This never calls Clear or detaches anything from a newer manual draft.
    C_Timer.After(0,function()
        if ns.Mailer.RefreshSentForm then ns.Mailer.RefreshSentForm(mail) end
        local send=native()
        if send and send.page then
            if ns.PrepareOutgoingRefresh then ns.PrepareOutgoingRefresh(mail) end
            if send.Render then send.Render(send.page) end
            if ns.FillOutgoingDefaults then ns.FillOutgoingDefaults(send.page) end
            paint()
        end
    end)
end) end
ns.Mailer.OnSent(function(count)
    if not count or count <= 0 then return end
    completed = true
    local send, mail = native()
    if send and not usefulDraft(send, mail) and send.Say then
        send.Say("Sent by Mail Steward. No second Send is needed.", "GOOD")
    end
    queuePaint()
end)
ns.On("PLAYER_ENTERING_WORLD", install)
ns.On("MAIL_SHOW", function() C_Timer.After(0, install) end)
ns.On("MAIL_SEND_INFO_UPDATE", queuePaint)
ns.On("MAIL_CLOSED", function() completed = false; queuePaint() end)
