local _, ns = ...
-- Companion hooks only: Daylight owns the form, send validation and reply handling.
local defaults, hooked, applying = {}, {}, false

function ns.IsOutgoingDefault(box)
    return box and defaults[box] ~= nil and box:GetText() == defaults[box]
end

local function watch(box)
    if not box or hooked[box] then return end
    hooked[box] = true
    box:HookScript("OnTextChanged", function()
        if not applying then defaults[box] = nil end
    end)
end

local function put(box, value)
    if not box or not value or value == "" then return end
    if (box:GetText() or "") ~= "" and not ns.IsOutgoingDefault(box) then return end
    watch(box)
    applying = true
    box:SetText(value)
    applying = false
    defaults[box] = value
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

local installed
local function install()
    local mail = DaylightUI and DaylightUI.Mail
    local send = mail and mail.Send
    if not send or not send.page or installed == send then return end
    installed = send
    watch(send.page.to)
    watch(send.page.subject)
    -- Fill runs after Daylight has restored any reply. Never replace a reply's fields.
    hooksecurefunc(send, "Fill", ns.FillOutgoingDefaults)
    -- Daylight calls Remember only when a manual mail succeeds, not on an attempt
    -- or on Outgoing Mail's separate profession-route batches.
    hooksecurefunc(send, "Remember", function(name)
        name = ns.Config.Clean(name)
        local own = ns.PlayerName()
        if name and (not own or name:lower() ~= own:lower()) then ns.Config.SetBankAlt(name) end
        -- Daylight clears the successful letter after Remember returns.
        C_Timer.After(0, function()
            if send.page:IsVisible() then ns.FillOutgoingDefaults(send.page) end
        end)
    end)
    if send.page:IsVisible() then ns.FillOutgoingDefaults(send.page) end
end

ns.On("PLAYER_ENTERING_WORLD", install)
ns.On("MAIL_SHOW", function() C_Timer.After(0, install) end)
