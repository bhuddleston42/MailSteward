local _, ns = ...
-- Companion hooks only: Daylight owns the form, send validation and reply handling.
local defaults, hooked, applying = {}, {}, false

function ns.IsOutgoingDefault(box)
    return box and defaults[box] ~= nil and box:GetText() == defaults[box]
end

local function watch(box)
    if not box or hooked[box] then return end
    hooked[box] = true
    box:HookScript("OnTextChanged", function(_, userInput)
        -- Native EditBox notifications can arrive after SetText returns, and
        -- autocomplete/render code may set the same text again. Neither makes
        -- an untouched helper value an authored draft. A real edit still does.
        if not applying and (userInput or box:GetText() ~= defaults[box]) then defaults[box] = nil end
    end)
end

local function put(box, value)
    if not box or not value or value == "" then return end
    if (box:GetText() or "") ~= "" and not ns.IsOutgoingDefault(box) then return end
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

function ns.FillOutgoingDefaults(page)
    local mail = DaylightUI and DaylightUI.Mail
    local send = mail and mail.Send
    page = page or send and send.page
    if not page or ns.Mailer.Busy() or (send and send.state and send.state.reply)
        or (mail and mail.Window and mail.Window.replyTo) then return end
    local name = ns.Config.BankAlt()
    if not name and send and send.Recent then name = send.Recent()[1] end
    name = ns.Config.Clean(name)
    local own = ns.PlayerName()
    if name and (not own or name:lower() ~= own:lower()) then put(page.to, name) end
    put(page.subject, ns.Mailer.SUBJECT or "Outgoing Mail")
end

local queued
local function queueFill()
    if queued then return end
    queued = true
    C_Timer.After(0, function()
        queued = false
        local send = DaylightUI and DaylightUI.Mail and DaylightUI.Mail.Send
        if send and send.page and send.page:IsVisible() then ns.FillOutgoingDefaults(send.page) end
    end)
end

local installed, mailerHooked
local function install()
    local mail = DaylightUI and DaylightUI.Mail
    local send = mail and mail.Send
    if not send or not send.page or installed == send then return end
    installed = send
    watch(send.page.to)
    watch(send.page.subject)
    -- Fill runs after Daylight has restored any reply. Never replace a reply's fields.
    hooksecurefunc(send, "Fill", ns.FillOutgoingDefaults)
    if type(send.Clear) == "function" then hooksecurefunc(send, "Clear", queueFill) end
    -- Batch sending temporarily removes our placeholders so draft protection can
    -- distinguish them from real edits. Restore them only after the mailer is idle.
    if not mailerHooked and ns.Mailer.OnChanged then
        mailerHooked = true
        ns.Mailer.OnChanged(function()
            if not ns.Mailer.Busy() then queueFill() end
        end)
    end
    -- Daylight calls Remember only when a manual mail succeeds, not on an attempt
    -- or on Outgoing Mail's separate profession-route batches.
    hooksecurefunc(send, "Remember", function(name)
        name = ns.Config.Clean(name)
        local own = ns.PlayerName()
        if name and (not own or name:lower() ~= own:lower()) then ns.Config.SetBankAlt(name) end
        -- Daylight clears the successful letter after Remember returns.
        queueFill()
    end)
    if send.page:IsVisible() then ns.FillOutgoingDefaults(send.page) end
end

ns.On("PLAYER_ENTERING_WORLD", install)
ns.On("MAIL_SHOW", function() C_Timer.After(0, install) end)
ns.On("MAIL_SEND_INFO_UPDATE", queueFill)
