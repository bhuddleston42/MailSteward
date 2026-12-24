## 1.13.0

### New

- See who has a delivery waiting in your bags with optional Errand Steward. Click a recipient’s errand for directions to a mailbox.
- Hover a delivery to see the stacks and reasons. Uncheck a stack in Mail Steward to remove it from the suggestion.

## 1.12.0

### New

- Click an order at the bank to withdraw the missing items. Covered orders show **Ready to mail**.
- Choose the gift beside **Profiles** in Mail Steward settings to read recent changes.

### Improved

- When you have a draft and no extra stacks selected, Mail Steward points you to **Send** in the mail window.

### Fixed

- Mailing an order to the character who requested it no longer suggests making them your bank alt.
- Changing a Bank recommendation to Keep as items are attached no longer stops a reviewed mailing. Recipient, contents and postage checks still run.

## 1.11.0

- Alt Steward can place a craft order and optional material requests in the opposite direction. Completing or canceling the craft clears its unsent material requests.

## 1.10.0

- Automatic subjects show the items and quantities in each package. Split stacks are added together and multiple packages are numbered per recipient. Subjects you write are preserved.

## 1.9.0

- Hover over Mail Steward to check open orders, which ones you can fill, attachments and missing items.

## 1.8.1

- Show a simple “Mail sent.” confirmation after sending a batch. The duplicate send guard remains in place.

## 1.8.0

- Save named profiles for sale rules, send preferences and display options. Share future changes or copy settings once.

## 1.7.4

- Review and cancel your own requests in My orders from Profession Steward. Choose Mail Steward in your broker display.

## 1.7.3

- Bank mail lists outgoing stacks and follows their intended recipients. Materials reserved for an active project stay with the character who needs them.
- The Send button prevents postage on an empty letter with an automatically filled subject.

## 1.7.2

- Hide the native Request reagents shortcut while Profession Steward is open. It returns when you switch back to the original crafting window.

## 1.7.1

- With Bag Steward 0.6.0, Alt deliveries includes recipes a named alt can learn now. Mail Steward checks the recipient before sending and records confirmed deliveries so another copy is not offered to the same learner.

## 1.7.0

- Profession Steward can request crafting materials from alts and send shopping requests to the bank alt. Review these requests in Orders.

## 1.6.3

- Reopen Mail Steward when switching to Send Mail, including the first time Daylight creates the compose tab.

## 1.6.2

- Fixed the mailbox Send button getting stuck on an order warning. If you edit a staged letter so it no longer matches the order, Send mails it as written. The original request stays open.

## 1.6.1

- Order items from your bank alt, request missing crafting reagents, and review drafts before sending. If you request 12 Linen Cloth and your bank alt carries 4, the bank view shows 8 to withdraw. Confirmed partial shipments reduce the remaining quantity.
- Review equipment upgrades by recipient, keep bank mail separate, and fit the panel beside Posty. Respect Bag Steward keeps and update the recipient on an empty suggested draft.

## 1.3.0

- Make Daylight optional. Mail Steward now opens beside the standard mailbox, including ForeverForge setups, as well as Daylight's mailbox.
- Provide independent review/settings controls without enabling or manufacturing a UI-suite dependency.
- Preserve draft combining, explicit bank-recipient confirmation, newer edits and the main Send guard in both integrations. Native reply identity is retained for the draft's first letter.
- Add conditional short commands `/ms`, `/om` and `/mst`, keeping `/outmail` available.

## 1.2.4

- Refresh Daylight's attachment tiles and postage after each confirmed batch letter, removing the stale display of items already sent.
- Clear unchanged sent fields using the actual composer state at dispatch, including automatic item subjects. Preserve newer edits, replies and attachments.
- Keep the main Send protection active after confirmed sends, including late success following Stop.

## 1.2.3

- Show Sending / Already sent on the main mail Send button while Mail Steward owns the batch or has just sent it.
- Prevent a second empty letter from automatic recipient/subject placeholders after a successful batch. New attachments, money, replies and authored drafts remain available normally.
- Keep the completed-batch guidance visible after attachment/default refreshes. Send selected still sends the batch itself.

## 1.2.2

- Fix all recommended stacks becoming unchecked after a bank-recipient change or refreshed advice following one checkbox edit.
- Track individual checkbox choices instead of freezing the whole list. Preserve explicit unchecks across recipient changes, while eligible stacks retain their defaults and Keep items remain unchecked.
- Keep explicit Keep approvals tied to the exact reviewed destination/decision; changing the bank still requires confirmation and another deliberate Send click.

## 1.2.1

- Ask before saving a new ordinary mail recipient as the bank alt. Recent-recipient history no longer silently changes bank routing.
- When the To field and bank alt differ, Send selected asks whether to set the new bank alt and review, use the shown recipients, or cancel.
- Preserve existing settings until an explicit choice. Reject stale confirmations if the recipient, realm/faction or bank setting changes while the question is open.

## 1.2.0

- Use existing draft attachments instead of requiring you to remove them before Send selected.
- Fill that mail's remaining attachment slots with selected stacks for the same recipient; send overflow and other recipients separately.
- Preserve the draft recipient, subject and letter text. The button shows “Send draft + N” when attachments are present.
- Leave the draft attached on Stop or failure, while rechecking newly selected items before sending.

## 1.1.2

- Fix Send selected remaining blocked by “Finish or clear your draft” after Clear refills the automatic recipient and subject.
- Preserve default ownership across delayed native notifications and unchanged programmatic text updates.
- Continue protecting actual user edits, replies, money and draft attachments.

## 1.1.1

- Restore the default subject after a batch finishes, after Clear, and when attaching items.
- Preserve custom drafts, reply subjects and active batch protections.

## 1.1.0

- Published the standalone Mail Steward companion for WoW Forever.
- Daylight mailbox panel with whole-stack selection and visible recipients.
- Shared K/V/A/B decisions and configurable auction threshold from Bag Steward.
- Remembered bank recipient, blank-field defaults, and existing draft protection.
- Added stable GitHub-tag releases and automated package validation.

