# Assentry app: UX and layout spec

The single reference for how the app looks and behaves. Build to these numbers; any change to them is a change to this file first. The goal is an app that is right the first time: calm, modern, solid, and obviously Assentry.

Sizes are in points (logical pixels). "Light" and "Dark" are the two appearances; the app follows the phone's setting unless the person picks one.

## 1. Principles

1. **One template, no copies.** Every screen is the same page template (section 4). A new screen supplies only a title, a subtitle and its content.
2. **The same as the website.** Same data from the same API, same words, same rules. If the website calls it "Sites you've allowed", so does the app.
3. **Never make people wait blind.** Anything that takes time to appear shows the pulsing A loader, never a spinner. Changes show at once and roll back with a message if the server says no.
4. **Every action is reversible or confirmed.** Undo where possible; a confirmation popup where not.
5. **Nothing overflows, nothing hides.** Long names wrap or ellipsise by design; no sideways scrolling anywhere; tap targets at least 44 by 44.
6. **Plain words.** No em or en dashes, no jargon; Assentry authenticates, it does not verify (only email is confirmed).

## 2. Look

### Colour

| Role | Light | Dark |
| --- | --- | --- |
| Header band | `#15293D` with the grid texture | `#0A0A0A` with the grid texture |
| Page | `#F4F5F7` | `#000000` |
| Card | `#FFFFFF`, 1 pt border `#E7E9EE`, shadow `0 4 16` at 6% black | white at 5% over the page, 1 pt border white at 8%, background blur 16 (the website's glass) |
| Text | `#0B0F14` | `#F5F5F5` |
| Secondary text | `#4B5563` | `#A3A3A3` |
| Faint text, placeholders | `#8A94A3` | `#737373` |
| Divider | `#E7E9EE` | `#262626` |
| Brand (buttons, links, active tab) | `#15293D` | `#FFFFFF` |
| On brand | `#FFFFFF` | `#0A0A0A` |
| Approved, active, success | `#15803D` on `#DCFCE7` | `#4ADE80` on green at 15% |
| Waiting, needs you | `#B45309` on `#FEF3C7` | `#FBBF24` on amber at 15% |
| Danger, revoked, errors | `#DC2626` on `#FEE2E2` | `#F87171` on red at 15% |

- Text on the header band is white; its subtitle is white at 70%.
- **Grid texture:** 1 pt lines, white at 5%, every 32 pt, fading out towards the band's bottom edge. It is the website's grid, so the app and the site read as one product.
- Colour is never the only signal: every status also has a word or an icon.

### Type

One face everywhere: **Inter**, the website's font. Sizes follow the phone's text size setting, kept between 90% and 130% so layouts hold.

| Style | Size / weight / letter spacing / line height | Used for |
| --- | --- | --- |
| Display | 30 / 700 / -0.6 / 1.1 | Big numbers on Overview |
| Title | 20 / 700 / -0.3 / 1.2 | Header title, empty state titles, popup titles |
| Subtitle | 13 / 400 / 0 / 1.3 | Header subtitle |
| Heading | 17 / 600 / -0.2 / 1.3 | Card group headings |
| Row title | 15.5 / 600 / -0.1 / 1.3 | The first line of a row |
| Body | 15 / 400 / 0 / 1.45 | Paragraphs, values, helper text |
| Secondary | 13.5 / 400 / 0 / 1.4 | The second line of a row, notes under cards |
| Label | 11.5 / 600 / +0.6 / 1.2, uppercase | Small section labels, chips |
| Button | 15.5 / 600 / -0.1 | Buttons |
| Tab | 11.5 / 600 active, 500 otherwise | Bottom navigation labels |

Numbers use tabular figures so counts and times line up.

### Shape, space, depth

- Corners: cards 20, buttons and fields 12, chips and badges 8, sheets 28 at the top, round buttons fully round.
- Spacing works on a 4 pt grid. Page side margin 16. Between card groups 24. Inside cards 16. Row height at least 56 (one line) or 68 (two lines).
- Depth: the header band is the base; cards sit on the page with the soft shadow (light) or glass (dark); sheets and popups get a 40% black scrim.

### Icons

One rounded outline set at 22 (24 in the bottom navigation); the filled version marks the active tab. Each AI has a tile: a 40 rounded square (corner 12) in a soft tint with the AI's initial in bold (C, G, X, or a sparkle for Other). We never draw other companies' logos.

### Motion

- Pages slide in the phone's native way (iPhone push, Android predictive back).
- Small changes (a switch, a chip, a tab highlight): 200 ms, ease out.
- Presses: the pressed item sinks to 98.5% and fades to 75% for 120 ms, with no grey splash.
- Haptics: a light tick on tab changes, switches and picks; a firmer tap on Approve, Allow and Delete. Off in Settings for those who don't want it.
- **Reduce motion** (Settings, and the phone's own setting): no slides or scaling; things simply appear.

## 3. App frame

```
 ┌───────────────────────────────────────┐
 │ status bar (light text)               │
 │ [A]  Title                        (JD)│  header band, fixed
 │      Subtitle                         │
 │  ┌─────────────────────────────────┐  │  optional lead (overlaps the band's edge)
 │  └─────────────────────────────────┘  │
 │  content: the only part that scrolls  │
 │  ...                                  │
 │  optional action bar (e.g. Grant)     │  fixed
 ├───────────────────────────────────────┤
 │  Overview  Profile  Agents  Activity  │  bottom navigation, fixed
 └───────────────────────────────────────┘
```

## 4. Page template

**Header band**
- Padding: status bar height + 10 at the top, 16 at the sides, 20 at the bottom (or the lead's overlap, see below).
- Left: the Assentry mark (the double A only, white, 30 tall), then 12 to the title, on every page. No back button on any page: swiping from the left edge (or the phone's back) goes back.
- Middle: the title (Title style, one line, ellipsis) and the subtitle 2 pt below (Subtitle style, one line, ellipsis). Both are required on every page.
- Right, 40 round: **the menu button**, a menu icon in a white-at-12% circle. It opens the menu. It is part of the page template, so every page has the same one; no page adds its own or hides it. Optional page actions (also 40 round) sit to its left, 8 apart.

**Lead (optional):** a card or control that straddles the band's bottom edge, half on the band, half on the page, for the one thing that matters most on that page: Overview's "Needs you", Activity's two tabs. It stays put while the content scrolls beneath it.

**Content:** the only part that scrolls. Bounces at the ends. 14 above the first item, 32 below the last.
- Pull down to refresh on every page.
- Dragging the content closes the keyboard, and so does tapping outside a text box.

**Action bar (optional):** fixed above the bottom navigation, page colour with a top divider, 16 padding, holding one full-width button (e.g. Grant permission). It moves up above the keyboard.

**Opening pages:** a page is never opened twice. If it is already showing, nothing happens; if it is further back, the app goes back to it.

## 5. Bottom navigation

- Four tabs, the same four areas as the website: **Overview, Profile, Agents, Activity**. No "More" tab, ever.
- Height 64 plus the phone's safe area.
  - Light: white at 92% with background blur and a top divider.
  - Dark: black at 80% with background blur and a top divider.
- Each tab:
  - icon 24 above its label (Tab style), always both;
  - active tab: the filled icon in brand colour and the label in Text colour, with no background behind it;
  - other tabs: outline icons and labels in Secondary text.
- **Badges:**
  - Activity: the number of sites waiting for the person (red, white number, 16 high).
  - Profile: a red dot when details need attention.
  - Badges clear the moment the thing is handled.
- **Tapping tabs:**
  - Tapping another tab always lands on its main page.
  - Tapping the current tab goes back to its main page; tapping again scrolls to the top.
- Each tab keeps its own history while you visit others.
- **Android back button:** closes the page on top, then returns to Overview, then leaves the app.

## 6. Menu

- Opened from the menu button. A panel slides in from the right: 86% of the width, at most 360, full height, page colour.
- Behind it, a 40% scrim; tapping outside closes it, and so does swiping it right. It has no close button.
- **Contents, top to bottom:**
  1. **The person,** fixed at the top (it never scrolls), on a header band like every page's (band colour and grid, up behind the status bar): photo or initials (56, tap to change the photo), name and email in the band's text colours.
  2. **Two cards of rows:** Connect an agent (opens the connect sheet), Your profile, Notifications (what Assentry sent you; how it reaches you is set on the Settings page), Settings; then Share Assentry (the share sheet with the website's address), Privacy, Terms, Contact us. The list stops at its ends: no rubber band, and it doesn't move when everything fits.
  3. **Sign out** and **Delete account**, in danger colour. Sign out asks first; Delete account asks for the password.
  4. **Theme** (in the footer, no label): small round swatches (34, each showing the theme's header colour and accent, a ring around the chosen one, the name in 11.5 under it) for Match phone, Navy, Midnight, Graphite, Dusk and Sand. Match phone is Navy by day and Midnight at night; its swatch is the day and night symbol (half light, half black, the auto icon on top) so it never looks like Navy's. Picking one changes the theme at once, keeping the menu and the page open.
  5. **Footer,** pinned to the bottom of the panel, just clear of the home indicator (the rest scrolls above it): the theme swatches, then one line: "Open source. Version: {version}".
- Rows that open a website page open it in the in-app browser sheet, not by leaving the app.

## 7. Components

Build these once in the shared folder; screens only compose them.

- **Card group:** an optional Label-style heading (6 in from the card's edge, 8 above it), a card holding rows separated by dividers indented to the text, and an optional note under it (Secondary).
- **Row:**
  - left icon or tile (optional);
  - a title, with an optional second line;
  - on the right, one of: a value, a chip, a switch, or a chevron.
  - The whole row is the tap target.
- **Switch row:** the row with a switch. The Approved switch is green when on and grey when off, and its second line says "Approved" or "Not approved" so the state is never just a colour. Switching takes effect at once and rolls back with a message if it fails.
- **Buttons:** height 52, corner 12, Button style.
  - **Primary:** brand fill.
  - **Secondary:** brand outline at 1.4.
  - **Danger:** danger text and outline.
  - A busy button shows a small spinner in place of its label and ignores taps.
  - A long label shrinks slightly rather than wrapping.
- **Chips:** Label style in a tinted 8-corner box. Kinds:
  - **Active / Approved / Allowed:** success.
  - **Waiting:** warning.
  - **Revoked / Ended / Failed:** danger.
  - **Required:** brand tint.
- **Segmented control:** two or three equal parts across the full width, height 40, corner 12. The selected part gets a card-coloured pill with a soft shadow. Used for Activity's two tabs and the Not approved / Approved switch.
- **Fields:**
  - height 52, corner 12, card colour, 1 pt border, a label above (Secondary, 600);
  - focus: 2 pt brand border;
  - error: danger border and the message under it in danger colour;
  - a clear button inside when there is text;
  - phone fields: a country button (flag and dialling code) opening the country sheet, then the number;
  - email and number fields bring up the matching keyboard.
- **Picker sheet:** every dropdown on the website is a bottom sheet here.
  - Top corners 28 with a grab handle, a search box when there are more than 8 choices, and choices as rows with a tick.
  - Multiple choice adds a Done button.
  - It grows to fit its choices and scrolls past 75% of the screen; dragging down closes it.
  - Unavailable choices show greyed with their reason, e.g. "Claude (Already connected)".
- **Messages (toasts):**
  - At the top, under the status bar, 16 from the sides, corner 12, brand colour (dark: `#1A1A1A` with a border), white Body text.
  - One at a time: a new one replaces the old.
  - 3 seconds, or 5 with Undo; tap or swipe up to dismiss.
  - Never at the bottom.
  - Every action that changes something shows one: what was done on success ("Saved", "Permission renewed", "Shared with Demo Shop"), the reason on failure. Successes that change the person's data are also kept on the Notifications page.
- **Confirmation popup:** title (Title), what will happen in plain words (Body, Secondary), then Cancel and the action. The action is in danger colour when it can't be undone, e.g. "Delete agent", "Remove site", "Sign out".
- **Empty state:** a Title-style line, one or two lines of Body explaining what will appear here and how, and at most one Secondary button. Left aligned, 24 from the sides.
- **Loader (ALoader):** the A mark in brand colour (or the surface's own: band text on the ring screen, white on round buttons, the button's text colour inside a button), gently pulsing in size (0.88 to 1.06) and brightness (40% to 100%) every 0.9 seconds; still and a little faded with Reduce motion. It's the only loading sign in the app: no spinners anywhere.
- **Skeleton:** a card about the height of the rows on their way (58 a row, 96 to 300), with the loader in its middle.
- **Offline:** a slim bar under the header ("No connection. Showing what was last loaded."). The app keeps showing the last copy, and actions that need the server say so instead of failing silently.

## 8. Behaviours

- **Fresh, without asking:** each page reloads when the app comes back to the front, on pull to refresh, and every few seconds while waiting for something to happen. One example is a newly connected agent appearing on Agents, as on the website. Lists update in place and never jump to the top.
- **Keeping place:** opening an item and coming back returns to the same scroll position.
- **Swipes:** swipe a list row left for its main destructive action (End sign-in, Remove site, Delete a revoked agent). It still asks first. Every swipe action also has a visible button, so nothing depends on swiping.
- **Sign-in expiry:** if the session ends, the app returns to Log in with the message "You were signed out. Please log in again." and keeps nothing on screen.
- **Notifications** open the exact item they are about (a waiting site, a detail a site asked for), on its tab.
- **Forms:** validate when the field loses focus, not on every key. Save buttons stay disabled until something changed. A form never loses typed text when an error comes back.
- **Accessibility:**
  - every control has a label for screen readers;
  - the order of reading follows the screen;
  - contrast is at least 4.5:1 for text;
  - everything works with larger text up to 130% without overflowing.

## 9. Screens

The app has exactly what the people's side of the website has. Nothing on the developer side.

### Starting up (splash)

Never white: the band navy (#15293D) with the full white Assentry logo (the double A with "ssentry", 210 wide) in the middle and the tagline "open source delegated auth for AI agents" (white at 72%) under it, on iPhone (the launch screen) and Android (the launch background). Android 12 and later draw their own splash screen: the logo in the middle and the tagline at the bottom. The window behind the app is navy too, so there's no white flash before the first screen.

### Before signing in (outside the tabs, no menu)

Full-screen header band colour with the grid texture, the Assentry logo at the top, and white cards for the forms.

- **First screen is the form:** no welcome page and no back arrow. The Assentry logo (the mark with "ssentry", in white) sits above the card, all centred.
- **Brand files:** `assets/brand/mark.png` (the double A) and `assets/brand/wordmark.png`, cut out from the owner's logo files so the app can colour them for any theme. The app icon is the mark in white on the band navy.
- **Log in:** no card and no heading: the wordmark, then email, password with show/hide, and Log in (a white button). The fields sit straight on the band as see-through boxes: a faint tint, a thin white outline (thicker while typing), white text, and a red outline with the message under it when something is wrong. No mode switch and no extra sentence. The keyboard covers the bottom of the screen rather than squeezing it, so tapping a field never moves the form (a covered field scrolls up just enough). Under the card: "New to Assentry? Create an account", then the Privacy and Terms links.
- **Create an account:** no heading: name, email, password with show/hide (hint "At least 8 characters"), Create account. Under the card: "Already have an account? Log in", then the Privacy and Terms links.
- **Checking the fields:** the same rules as the website and the server. Email is required and must look like an email; the password needs at least 8 characters; creating an account needs a name (at most 80 characters). Nothing is checked until Log in or Create account is pressed. Then each problem shows under its own field with a red border (a lighter red, readable on navy), and a field's message updates as the person types. "Email already registered" shows under Email; a wrong email or password shows one line under the fields ("That email and password don't match an account."), never saying which one was wrong. Switching between log in and create account clears the messages.
- Email is verified later, from the Email detail in Profile, as on the website.

### Overview (tab 1)

- **Header:** the title "Overview" (no "Welcome back" and no name) and the subtitle "What your agents are authorised to do", with the Assentry mark in front, as on every page.
- **Lead, "Needs you":** a card showing how many sites are waiting and how many details need attention, each row going straight there. An agent whose permission ran out (or was revoked, or never set up) and is trying to sign in gets its own row first, "{agent} needs its permission renewed" ("needs a permission" if it never had one). Tapping it never opens the call screen: it drops open gently in place (the arrow turns over) with its details (Agent, Site, Asked, Permission: expired or revoked when, Shared) and two buttons, Not now and Renew (Set up if it never had one; the permission sheet opens over the page).
  - **More than one, stacked like an iPhone's notifications:** the newest shows with "N more" under it and the edges of the rest peeking out beneath. Each card says what it is and, under that, what it is about: the site and the state of the permission, or the reason the sign-ins are held, each on one straight line. Tapping the top opens them all out, each standing alone in its own card of the same height, and dragging it down does the same; the page behind blurs back while they are open, and a tap on it folds them. Then you tap the one you want. Swiping the open card up folds it back. Swiping a card left or right clears it: on its own when the stack is open, and the whole stack at once when it is shut. Clearing answers nothing, the way clearing a notification does not; the agent is still waiting, the ask is still on Activity and in Notifications, and it comes back when the app is started again. There is no button for any of it. While something is waiting the card floats over the page, like a notification: nothing under it moves when it appears, opens or goes. With nothing waiting it stands in the flow instead, since it has nothing to cover the page for. It is reached like anything else waiting: a notification, then rings. Renewing lets the held sign-in finish; Not now refuses it. With nothing to do it reads "All set. Nothing needs you right now." with a success tick.
- **Stats card:** one card split in three (a small tinted icon, the number, the label): Connected agents, Active permissions, Actions logged. Tapping a part opens its tab.
- **Activity panels:** Recent activity and Active activities share one place under the stats card, one panel at a time, named on one line above them exactly as a permission's History and Granted permission are: both names in sentence case (semibold, not capitals), "Recent activity" on the left edge, "Active activities" on the right edge, a pipe exactly midway in the gap between them. Neither name is hidden while the other panel is open: the open one is darker with a rounded 3-point brand-coloured bar under it, as wide as the name, that fades in under the newly open one. Tapping a name opens its panel, and swiping sideways changes it too. No dots, and the cards carry no titles of their own: the room that stood above a card's title now stands above the names, so they sit clear of the stats card and close to the panel they name. Recent activity is always the first panel and Active activities always the second. Each panel keeps its own height, so rows still open in place.
- **Active activities:** what is live right now. First the agents' sign-ins that are still active (not ended, and the agent and its permission still valid), newest first, at most three, then "See all N sign-ins" (opens Activity on Sign-ins) when there are more. Each row: the site's letter tile with a green dot, the site, "5 min ago · agent" (the time first, so a long agent name is what gets cut short), a green "signed in" label and a chevron. Tapping opens it in place, in the same name and value lines as Recent activity (names in a 92 wide column): Site (the web address), Agent (the full name), Signed in (date and time), then End sign-in (red, with a power icon, flush with the lines above). Ending asks first in a popup ("End sign-in?", "Claude is signed out of Demo Shop straight away.", Cancel or End sign-in in red), the same as End on Activity's Sign-ins; once ended, the row leaves the panel straight away. "Signed in" means the agent may still use the site, not that it is using it right now. After the sign-ins come the active permissions (not revoked, not expired), soonest to expire first, at most three, then "See all N permissions" (opens Agents) when there are more. Each row: a green shield tile, the agent's name, "Name, Email · until (date and time)", a green "permitted" label and a chevron; tapping it drops it open in place, like a sign-in beside it, never opening a page. What drops open is the permission itself, the same row as on the Agents tab: its details and when it runs out, its pencil menu (Update, Revoke, Renew) and, a tap further, its History and Granted permission panels. Everything the permission has is there, so there is nowhere else to go. With neither the panel says "Nothing active right now. Sign-ins and permissions your agents hold show here."
- **Recent activity:** the latest six entries of every kind (sign-ins included), an agent's repeated asks folded into the newest one (the same agent waiting on the same thing for the same site is one notification, so it gets one entry; everything else is listed as it happened), then "See all activity", which opens Activity on Other activity. Each row shows its icon, the action, the date and time with the site, and its label (allowed or denied, green or red; an ended sign-in reads "ended" in red with a red power icon, and Result reads Ended when opened) with a chevron. Tapping a row opens it in place to show what was recorded, as on Other activity.

### Profile (tab 2)

Same sections and words as the website's profile:

- **Needs your attention** (only when there is something): suggestions from your agent, and requests from sites with Approve, Share with {site}, Fill it in and Dismiss.
- **Your data:** the standard details. Each row shows the name, the value or "Not set", and an Approved switch at the end, which saves at once (off and greyed until there is a value).
- **Requested by sites:** details a site asked for, with the site and "required".
- **Your own data:** the person's own details, then Add a detail: a bottom sheet over Profile (not a separate page) that rises with the keyboard, with Name (ready to type), Type, Options for a choice, and Add. A missing name shows under Name; dragging the sheet down adds nothing.
- **Setting row:** "Let my agent fill in missing details without asking".
- Tapping a typed detail (text, email, link, number, phone, address) puts the cursor right where its value or "Not set" is: no box, no background, no buttons. It saves when you tap away or press return; emptying it deletes the value. An address shows its parts as plain lines, then the country. Choices, countries and yes/no open their picker sheet and save the choice. A date opens a bottom sheet (never a calendar in the middle of the screen): its name, Clear (when it has a date) and Done, over a day, month and year wheel; dragging it down changes nothing. Files open a small sheet: Upload or Replace, Download (share sheet), Remove. An unverified email has a Verify link that opens the code step. Your own details can be removed with the bin by their name while editing, or by a long press. "Fill it in" and a suggestion open the detail and scroll to it.

### Agents (tab 3)

- **Header:** "Your agents", subtitle "The AIs that act for you".
- **Agents list:** the agents in one plain card, with no card title or explanation (the page title already says it), right under the header.
  - Each row shows the AI tile, the agent's name with an icon right after it (22 points, a little larger than the name): a red revoke icon while it's active (tooltip "Revoke agent", asks first), which becomes a green reactivate icon once it's revoked (tooltip "Reactivate agent"; asks "Reactivate {agent}?", explaining it can act for you again with the same connection and that its permission stays ended until renewed; "{agent} reactivated", or a note to connect it again from the AI when its renewal key ran out), with a red bin icon just to its right (tooltip "Delete agent", asks "Delete this agent?"). There's no Delete agent button in the dropdown. On phones narrower than 360 points a revoked agent's Revoked chip is left out so both icons fit. Revoking and reactivating both show in the permission's history ("Agent revoked", "Agent reactivated"), "Claude · 2 details" (how many details its active permission covers; "no permission" without one), a chip (Active or Revoked) and a down chevron, both riding on the agent's own name line rather than centred between the two lines, so the label reads as the agent's. Tapping drops it down in place (no new page) to its one permission. An agent has one permission, updated in place, never a second one: the active one, or else the one that ended last (permissions made before this rule may still show more than one active). It shows a shield, the count of details it holds ("2 details", bold; "No details"; only the count on the line, never the names, which would swamp the screen as it grows; they're on the Granted permission panel), "Until", "Expired" or "Revoked" with the date and time, and a label (active, expired, revoked). The shield, the label, the pencil and the chevron all sit on the "Total permissions" line, level with it, never drifting down towards the line under it. An agent that never had one shows "Set up a permission" (opens the grant form as a sheet).  Tapping the agent again closes it.
  - **The permission:** a pencil at the end of the permission's line (after its label; "Edit permission" to screen readers; only while the agent is active) whose menu drops down under it: Update permission (opens the grant form as a sheet with its details already chosen and saves to the same permission: "Permission updated") and Revoke permission (red, asks first); once it has ended the menu holds Renew permission ("Permission renewed"). Tapping the line drops down to two panels swiped sideways, named on one line above them in sentence case (semibold, not capitals): "History" on the left edge, "Granted permission" on the right edge, a pipe exactly midway in the gap between them (on a very narrow screen a name is cut short with an ellipsis rather than wrapping, so the line stays one line). The open one is darker with a rounded 3-point brand-coloured bar under it, as wide as the name, that fades in under the newly open one when switching (not a text underline); tapping a name opens it too; no dots. History first, then Granted permission: the names of the details it lets the agent share, one per line, each ending with a mark for the permission's state: a green check while active, an amber timer once expired, a red block once revoked ("No details: it signs in without sharing any." when empty). Granted permission keeps the history's height, so the card doesn't shrink when switching; a longer list scrolls inside. There's never a loading spinner: a permission's history is read ahead as soon as its agent opens and kept, so tapping it shows the history at once (re-read quietly in the background). History is everything logged against it, newest first (granted, updated, renewed, revoked, sign-ins, details shared, checks), each with when and what changed (as a count, "4 details · until …") or where, plus "Permission expired" when it ran out. A long list on either panel grows down to the top of the Connect an agent button, then scrolls inside its own box, with no scroll bar; only the list moves, never the page. Renewing an ended permission starts it fresh: its old sign-ins stay ended and passes issued before stay dead.
  - Revoked agents also show Delete.
  - Empty state: "No agents connected yet."
- **Connect an agent:** a full-width primary button fixed at the bottom of the page, above the tabs (it stays put while the list scrolls), that opens a sheet.
  - The sheet is the list of AIs (Claude, ChatGPT, Grok, Other AI) in one card that spans the sheet, in line with its title (no extra side margins), rows exactly like the agents on the page: the AI's tile, its name, and a grey down arrow at the end. All start closed. Connected ones are greyed out as "(Already connected)", with no arrow, and can't be opened. Each row holds a tooltip saying in a line how that AI is connected (Claude: it opens with everything filled in; the rest: copy the address and add it as a new connector), so the way in can be read before the row is opened; a connected one says it is already connected. Screen readers read the same line after the AI's name.
  - Tapping an AI drops it open in place under its name, like an agent (the arrow turns over); tapping it again closes it, and opening another closes the first. Nothing sits under the list.
  - It always drops down, never up, and the sheet never grows or moves: it is as tall as the closed list (no empty space under it). An AI's steps open inside it, pushing the AIs below down; if they'd go past the bottom, the list scrolls just enough to show them (no scroll bar).
  - Inside: one line on what to do, then how to connect. Claude gets a "Connect with Claude" button (opens Claude with everything filled in); the others get the Assentry address in a box with a copy icon at its end (turns into a green tick once copied), then, for ChatGPT and Grok, a forward arrow that opens their connector page. No Copy or Open buttons.
  - Back on the list, the new agent appears by itself once the AI connects.
- **There is no agent page.** An agent and its permission are shown in place, wherever they appear: dropped open on the Agents tab, and dropped open on Overview's Active activities. Nothing opens a page on top. What used to be the agent page lives on the Agents tab: the agent's name and status, revoke, reactivate and delete on its row, the grant form ("Set up a permission") while it has none, and the permission itself with its menu and panels.
### Activity (tab 4)

- **Header:** "Activity", subtitle "What your agents did".
- **Lead:** the segmented control, **Sign-ins | Other activity**, full width. Sign-ins carries the waiting count. Swiping sideways anywhere on the page switches between them too (left for Other activity, right for Sign-ins, with a light tick); a slow drag doesn't. The view that comes in fades in over 240ms rather than appearing on the spot, so switching reads as a move and not a jump; with reduced motion it simply appears.

**Sign-ins**
- **Waiting for you** (only when there is something): one card per site, with an amber edge. It shows the site's name and domain and which agent wants to sign in, with Allow in the app's colour and Decline in red.
- **Sites you've allowed:** one card with a row per site, newest activity first.
  - Each row: a 40 letter tile (brand tint, corner 12), the site's name, then "{n} sign-ins · last {time ago}", an "{n} active" chip when any are active, and a chevron.
  - An ended sign-in says so once, in its label: the line reads "{agent} · {time ago}", never "ended" again in words.
  - Tapping a row opens it in place: the domain and when it was allowed, then one line per sign-in (a green dot when active, the date, the agent, a green "signed in" label or a red "ended" one, End for active ones), and Remove site (asks first).
  - Empty state: "No sites yet. When you allow a site your agent wants to sign in to, it shows up here."

**Other activity**
- Entries grouped under day headings (Today, Yesterday, then dates), as a timeline. Each entry shows:
  - a 34 round icon for the kind of action, tinted green when allowed and red when denied;
  - the action in plain words ("Permission granted", "Details shared", "Site allowed"…), on one line, cut short with an ellipsis rather than wrapping;
  - the agent and the site as the second line ("denied" added when it was);
  - its label on the right (allowed or denied, green or red; waiting, unanswered, ended or declined as on Overview), the time under the label, then a chevron. Every entry carries a label, here as on Overview: the day heading only says which day it was.
- Tapping an entry opens it in place, like a site's row on Sign-ins (the chevron turns; tapping again closes it). It lists, as name and value lines, only what that entry has: When (full date and time), Result, Why (the reason, when it isn't simply "ok"), By (You, when you did it), Agent, Site (name and web address), Asked for, Shared and Missing (details by their names), Detail, File (name and size), Message (what a reach message said), Device, and Expires or Expired.
- Loads more as you scroll.
- Empty state: "No activity recorded yet."

### Agents' attempts (in Activity, Overview and a permission's history)

- Every time an agent tries something for you that doesn't go straight through, it's listed. Waiting on you (amber, hourglass, "waiting"): "Tried to sign in, needs your permission", "Tried to sign in, needs you to allow the site", and the same for "Asked for a sign-in pass". Refused (red, "denied"): "Sign-in refused: unknown code", "code expired", "code already used", "code from another site" (opened, it also says which site the agent was on), "didn't say which permission", "no such permission", and "Sign-in pass refused: site not on Assentry". Opened, the result reads "Waiting on you" for the amber ones.
- While it's still waiting, its row has the answer buttons under it, the same as the ring screen: Not now and Renew (Set up) for a permission, Decline and Allow for a site. Refusing is red and answering is the app's own colour, wherever a pair of them stands. Once it's answered or has run out, the buttons go and it reads "unanswered" in grey ("Unanswered" opened).
- Something you turned down (a site, an agent's permission request) reads "declined" in red, never "allowed".

### Notifications (from the menu)

- **Header:** "Notifications", subtitle "What Assentry sent you, and what you did". Pull to refresh. At the end of the header, a round Clear all icon (only when there is something to clear), which asks "Clear all notifications?" first.
- **List,** newest first, one row each time Assentry reached you: an icon for how (bell for a notification, bell with a mark for an urgent alert, ringing phone for a ring, envelope for an email; urgent and rings in warn colour, the rest brand), what it was about as the title ("Claude needs its permission renewed"), and "How · Agent · when" under it. Tapping one opens the request it was about, or says it's no longer waiting.
- **What you did,** mixed in by time: every change you make in the app that shows a success toast (a permission set up, a detail saved, a site allowed, a sign-in ended, and so on) is kept as a row with a green tick, the toast's words as the title and "You · when" under it. Kept on this phone, per account, the latest 200. Toasts that change nothing of yours (a theme, Haptics, Reduce motion, "Address copied", hints) and failures aren't kept.
- **A card each:** every notification is its own card, newest first, with room between them; nothing is folded into anything else and nothing stacks. Swipe a card left to clear it or right to mark it read; each answers only for itself.
- **Swiping a row:** left to clear it (red behind, a bin and "Clear"; it goes and stays gone), right to mark it read (brand colour behind, a double tick and "Read"; it slides back). Unread rows end with a small brand dot; read ones lose it and their title turns softer. Opening a notification reads it too. Read and cleared are kept on this phone, per account.
- **Loading:** the loader. **Empty:** "Nothing yet. What Assentry sends you, and what you change here, shows up here." **Error:** "Couldn't load your notifications. Pull to refresh."

### Settings (from the menu)

- **Haptics** and **Reduce motion:** switches.
- **Notifications:** a switch. On asks the phone for permission (or opens the phone's settings if notifications are blocked there); off stops Assentry sending notifications to this phone.
- **Reaching you:** when to notify (an info icon on it explains how Assentry reaches you, and that only Assentry rings), Ring this phone ("Like a call, if still waiting."), then Ring: how often, every 1, 2, 3 (the default) or 5 minutes. The first ring comes a minute in and the rest follow until 10 minutes, which is as long as a site's sign-in page waits, so answering any ring lets the agent carry on: 10, 5, 4 or 2 rings, shown on the row ("Every 3 minutes, 4 rings in 10 minutes"). The same goes for sign-ins, a site asking for a detail, and an agent's suggestion. There is no daily limit. Email me (and after how long).
- **Quiet hours:** from and to. Nothing urgent and no rings in quiet hours.
- **Each agent:** Notifies and may ring, Notifies only, or Muted.
- **Account:** Sign out, and Delete account (asks for the password; deletes the account and everything in it).
- Every setting applies immediately. There is no test ring: only the Assentry service rings, and only for something really waiting.

### In the phone's status area (what's waiting)

While something is waiting (the same items as the Overview's waiting card), it stays in view at the top of the phone, even in other apps:
- **iPhone:** a Live Activity. In the Dynamic Island: an amber hourglass on the left and the count on the right; held open, the Assentry mark, the count, each line ("1 agent needs your permission" first, then "1 site is waiting for you", "1 detail needs your attention") and "Tap to open Assentry". On the lock screen: the same on the band navy. Phones without a Dynamic Island show it on the lock screen and in the banner area.
- **Android:** a quiet pinned notification with the same lines. Android 16 shows it as a Live Update: a chip in the status bar reading "1 waiting".
- A tap opens the home page when an agent is waiting for a permission (its Needs you row answers it), else Activity (sites waiting) or Profile (details needing attention).
- On iPhone the app starts it while it's open (the phone doesn't allow starting one from the background without a push for it), and it's only shown if Live Activities are allowed for Assentry in the phone's settings.
- It follows the app's own data: it updates when the app refreshes and ends at once when nothing is waiting or the person signs out. It never alerts by itself; notifications and rings do that.

### Request screen (when the system reaches you)

Like an incoming call, with as little text as possible, full screen on the band colour:
- Top: the full Assentry logo (the mark with "ssentry", small, left; not just the A) and "Later" (right). "Later" closes it and the item keeps waiting.
- Middle: who is asking (the agent, or the site for a site's request) as a large initial in a circle with soft rings pulsing out of it (still when the phone asks for less motion), their name large, and one short line on what they want ("wants to sign in to Demo Shop", "suggested your Email", "asks for your Phone").
- Only when it matters for the decision, one small pill: "Asks for: Email, Phone" for a site that wants details, or the suggested value.
- Under that line, for a sign-in or a site's request: the site's web address (like shop.example.com) with a small lock, faint, so the person can see exactly which site it is. A suggestion has no site, so no address.
- Bottom: two round buttons like a call's, each with one word under it: Decline (red, a cross) on the left, Allow (green, a tick) on the right. For a suggestion: Remove and Approve; for a site's request: Dismiss and Share, Approve or Fill in. Fill in happens right on the ring screen: the ring stops and a sheet rises with the detail's input for its type (one box with the right keyboard; for a phone number, the country's flag and code in front, like 🇬🇧 +44, starting on the phone's own country and tappable to pick another, and the number must be a real one for that country; an address's parts and country; or the date, choice, country, yes/no or file picker), and Save and approve. Saving puts the value on Profile with its approve switch on, which answers the site; a toast says "{Detail} saved and approved". Dragging the sheet down goes back to the ring screen.

It never decides anything by itself. "Later" closes it and the item keeps waiting.

**A ring is never a real phone call.** It is a sound that behaves like one, with this screen:
- **App open (both phones):** this screen slides up at once and plays the ring on a loop (even on silent) until the person acts or closes it, for at most 30 seconds.
- **iPhone, app closed or phone locked:** a time-sensitive notification that plays the ring (up to 30 seconds) and can break through Focus. Tapping it opens this screen, quietly: it has rung already.
- **Android, app in the background:** a full-screen ringing request over the lock screen, ringing until opened or for 45 seconds. Android 14 and later ask the person once to allow full-screen notifications (Settings, Notifications, Full-screen rings); without it, a loud high-priority notification.
- The sound is Assentry's own chime.

## 10. Done means

A screen is finished only when all of these hold:

- [ ] It is an instance of the page template, with a title and a subtitle.
- [ ] It works in Light and Dark, at 90% and 130% text size, on the smallest and largest current phones, with nothing overflowing.
- [ ] It has loading (the pulsing A), empty, error and offline states.
- [ ] Every destructive action asks first; every message appears at the top.
- [ ] Screen reader labels are present.
- [ ] Automated tests pass, including the house rules: no em or en dashes in any text, and a page never opens twice.
