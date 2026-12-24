-- Generated from CHANGELOG.md by tools/release-notes.cjs --write.
local addon, ns = ...
local notes = {
    {"version", "1.13.0"},
    {"heading", "New"},
    {"item", "See who has a delivery waiting in your bags with optional Errand Steward. Click a recipient’s errand for directions to a mailbox."},
    {"item", "Hover a delivery to see the stacks and reasons. Uncheck a stack in Mail Steward to remove it from the suggestion."},
    {"version", "1.12.0"},
    {"heading", "New"},
    {"item", "Click an order at the bank to withdraw the missing items. Covered orders show Ready to mail."},
    {"item", "Choose the gift beside Profiles in Mail Steward settings to read recent changes."},
    {"heading", "Improved"},
    {"item", "When you have a draft and no extra stacks selected, Mail Steward points you to Send in the mail window."},
    {"heading", "Fixed"},
    {"item", "Mailing an order to the character who requested it no longer suggests making them your bank alt."},
    {"item", "Changing a Bank recommendation to Keep as items are attached no longer stops a reviewed mailing. Recipient, contents and postage checks still run."},
}
function ns.ShowWhatsNew()
    LibStub("StewardProfiles-1.0"):ShowNews(addon, "Mail Steward", notes)
end
