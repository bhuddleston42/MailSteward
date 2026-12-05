local _, ns = ...
-- Keep the mail engine independent of the UI suite. This adapter never creates
-- a replacement Daylight global or enables another addon.
local sizes = {small=12,body=14,title=20}
local function daylightAPI()
    local api = DaylightUI and DaylightUI.API
    return api and type(api.Text)=="function" and api or nil
end
local function text(parent,size,align)
    local api=daylightAPI()
    if api then return api.Text(parent,size,align) end
    local label=parent:CreateFontString(nil,"OVERLAY")
    local media=ForeverForge and ForeverForge.Media
    local font=media and media.FontFor and media:FontFor("body") or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    label:SetFont(font,sizes[size] or 14,"")
    label:SetTextColor(1,.95,.82)
    label:SetJustifyH(align or "LEFT")
    return label
end
local function skin(frame)
    frame:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
    frame:SetBackdropColor(.075,.07,.06,.98)
    frame:SetBackdropBorderColor(.48,.4,.25,1)
end
local function button(parent,label,height)
    local api=daylightAPI()
    if api then return api.Button(parent,label,height) end
    local b=CreateFrame("Button",nil,parent,"BackdropTemplate")
    b:SetHeight(height or 24);skin(b)
    b.text=text(b,"body","CENTER");b.text:SetPoint("CENTER");b.text:SetText(label)
    local over=b:CreateTexture(nil,"HIGHLIGHT");over:SetAllPoints();over:SetColorTexture(1,1,1,.12)
    b:SetScript("OnEnable",function(self)self:SetAlpha(1)end)
    b:SetScript("OnDisable",function(self)self:SetAlpha(.5)end)
    b.SetOff=function(off)b:SetEnabled(not off)end
    return b
end
ns.UI={Text=text,Button=button}
function ns.UI.Input(parent,opts)
    local api=daylightAPI()
    if api then return api.Input(parent,opts) end
    opts=opts or {}
    local box=CreateFrame("EditBox",nil,parent,"BackdropTemplate")
    box:SetHeight(opts.height or 24);skin(box)
    box:SetAutoFocus(false);box:SetMaxLetters(opts.maxLetters or 60)
    box:SetFontObject(ChatFontNormal or GameFontNormal)
    box:SetTextInsets(6,6,0,0)
    box:SetScript("OnEscapePressed",function(self)self:ClearFocus()end)
    local hint=text(box,"small");hint:SetPoint("LEFT",6,0);hint:SetText(opts.hint or "");hint:SetTextColor(.6,.57,.5)
    box:HookScript("OnTextChanged",function(self)hint:SetShown((self:GetText() or "")=="")end)
    return box
end
function ns.UI.Menu(owner,keys,values,selected,pick,width)
    local api=daylightAPI()
    if api then return api.Menu(owner,keys,values,selected,pick,width) end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner,function(_,root)
            for _,key in ipairs(keys) do
                local value=key
                root:CreateRadio(values[value],function()return value==selected end,function()pick(value)end)
            end
        end)
    end
end
function ns.UI.Close(parent,click)
    local api=daylightAPI()
    if api then return api.Close(parent,click) end
    local b=button(parent,"×",22);b:SetWidth(22);b:SetScript("OnClick",click);return b
end

local native, nativeMail, hookedFrame, hookedButton, painting, manual, confirmed
local function nativeComposer()
    local frame,anchor=SendMailFrame,MailFrame
    if not frame or not anchor or not SendMailNameEditBox or not SendMailSubjectEditBox or not SendMailBodyEditBox then return end
    if native and native.page.frame==frame then return native,nativeMail end
    local page={frame=frame,to=SendMailNameEditBox,subject=SendMailSubjectEditBox,body=SendMailBodyEditBox,
        gold=SendMailMoneyGold,silver=SendMailMoneySilver,copper=SendMailMoneyCopper,foot={}}
    -- The fields live in a private facade; never add generic fields to Blizzard frames.
    setmetatable(page,{__index=function(_,key)
        local value=frame[key]
        if type(value)=="function" then return function(_,...)return value(frame,...)end end
        return value
    end})
    local sending=false
    local state=setmetatable({},{__index=function(_,key)
        if key=="reply" then return frame.sendMode=="reply" and (frame.replyMailID or true) or nil end
        if key=="sending" then return sending end
        if key=="previousItem" then return frame.previousItem end
    end,__newindex=function(_,key,value)
        if key=="previousItem" then frame.previousItem=value
        elseif key=="reply" and not value and frame.sendMode=="reply" then frame.sendMode="send"
        elseif key=="sending" then sending=value end
    end})
    native={kind="native",page=page,state=state}
    nativeMail={Window={frame=anchor}}
    function native.Recent()return {}end
    function native.Remember()end -- the defaults module hooks successful manual recipients
    function native.Fill(p)if ns.FillOutgoingDefaults then ns.FillOutgoingDefaults(p or page)end end
    function native.Say(message)ns.Print(message)end
    function page.foot:Set(list)
        local item=list and list[1]
        if SendMailMailButton and item then
            SendMailMailButton:SetText(item.text or SEND_MAIL or "Send")
            SendMailMailButton:SetEnabled(not item.off)
        end
    end
    function native.PaintFooter()
        if painting or not SendMailMailButton then return end
        painting=true
        if type(SendMailFrame_CanSend)=="function" then SendMailFrame_CanSend() end
        page.foot:Set({{text=SEND_MAIL or "Send",off=not SendMailMailButton:IsEnabled(),onClick=native.Send}})
        painting=false
    end
    function native.Render()
        if type(SendMailFrame_Update)=="function" then SendMailFrame_Update() end
        native.PaintFooter()
    end
    return native,nativeMail
end

function ns.Compose()
    local dui=DaylightUI
    local mail=dui and dui.Mail
    if dui and dui.mailOwnWindow and mail and mail.Send and mail.Send.page and mail.Window then
        return mail.Send,mail
    end
    return nativeComposer()
end
function ns.OutgoingReplyID(mail)
    local send=ns.Compose()
    return send and send.kind=="native" and mail.draft and mail.draft.replyID or nil
end

local function install()
    local send=ns.Compose()
    if not send or send.kind~="native" then return end
    local page,frame=send.page,MailFrame
    if hookedFrame~=frame and frame.GetScript and frame.SetScript then
        hookedFrame=frame
        local original=frame:GetScript("OnEvent")
        if original then frame:SetScript("OnEvent",function(self,event,...)
            -- Native success normally clears the entire composer. The shared
            -- sender instead clears only its unchanged, confirmed draft, so
            -- a newer manual letter/reply survives and overflow can continue.
            local active=ns.Compose()
            if event=="MAIL_SEND_SUCCESS" and active==send and (confirmed or ns.Mailer.WaitingForConfirmation
                and ns.Mailer.WaitingForConfirmation()) then return end
            return original(self,event,...)
        end)end
        if type(SendMailFrame_CanSend)=="function" then
            hooksecurefunc("SendMailFrame_CanSend",function()
                if not painting then send.PaintFooter() end
            end)
        end
    end
    if hookedButton~=SendMailMailButton and SendMailMailButton then
        hookedButton=SendMailMailButton
        local original=SendMailMailButton:GetScript("OnClick")
        if original then
            send.Send=function(...)
                manual={to=page.to:GetText(),reply=send.state.reply}
                send.state.sending=true
                return original(...)
            end
            SendMailMailButton:SetScript("OnClick",function(...)return send.Send(...)end)
        end
    end
end
if ns.Mailer.OnMailSent then ns.Mailer.OnMailSent(function(mail)
    if native and mail.composeSent and mail.composeSent.page==native.page then
        confirmed=true
        C_Timer.After(0,function()confirmed=nil end)
    end
end)end
ns.On("PLAYER_ENTERING_WORLD",install)
ns.On("ADDON_LOADED",function(name)if name=="Blizzard_MailFrame" then C_Timer.After(0,install)end end)
ns.On("MAIL_SHOW",function()C_Timer.After(0,install)end)
ns.On("MAIL_SEND_SUCCESS",function()
    if not native then return end
    native.state.sending=false
    local sent=manual;manual=nil
    if sent and not sent.reply then native.Remember(sent.to)end
end)
ns.On("MAIL_FAILED",function()if native then native.state.sending=false end;manual=nil end)
ns.On("MAIL_CLOSED",function()if native then native.state.sending=false end;manual=nil end)
