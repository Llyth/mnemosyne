# Mnemosyne

[![CI](https://github.com/Llyth/mnemosyne/actions/workflows/ci.yml/badge.svg)](https://github.com/Llyth/mnemosyne/actions/workflows/ci.yml)
![WoW Forever](https://img.shields.io/badge/WoW-Forever%201.60.1-blue)
![Lua 5.1](https://img.shields.io/badge/Lua-5.1-2C2D72?logo=lua&logoColor=white)
![pre-commit](https://img.shields.io/badge/pre--commit-enabled-brightgreen?logo=precommit&logoColor=white)
![License: all rights reserved](https://img.shields.io/badge/license-all%20rights%20reserved-lightgrey)

On WoW Forever every character has a first and a last name, and most players
pick a word play or a role-play name instead of the nickname their friends know
them by. Mnemosyne, named after the Greek goddess of memory, puts the nickname
back: when you hover a character or read its chat line, you see who plays it.
It also shows the professions and recipes of your guildmates and friends, which
WoW Forever's own guild professions view no longer does.

> **Status: 1.10.0.** Mnemosyne does everything version 1 set out to do:
> registering, recognition on tooltips and in chat, sharing first-hand and
> second-hand, and every language WoW Forever has. Later releases added:
>
> - 1.1.0: Mnemosyne's window, with the professions of the characters you know;
> - 1.3.0: the same professions in the Guild & Communities window;
> - 1.5.0: the **Progress** tab, with who has the attunements, entrance keys and
>   summoning items;
> - 1.7.0: recipes sorted by the skill level they need, in either order since
>   1.8.0;
> - 1.9.0: the recipes nobody you know has learned, and Dawn's Gambit in
>   Progress's Leveling sub-tab;
> - 1.10.0: a recipe's reagents with what they cost and how many your bags and
>   bank hold, favorite recipes, a pinned recipe tooltip, a **Settings** tab, and
>   the settings grouped in two columns.
>
> Not released yet, on `main` only: Progress in five sub-tabs (Attunements,
> Entrances, Shortcuts, Summons, T0.5) in place of the Leveling sub-tab, Barrow
> Deeps with its five Corrupted Shards, and the game's own names for City of
> Dalaran, Krol'dok Stronghold and The Barrow Deeps. The Progress section below
> already describes them.
>
> Nameplates and unit frames come later; the plan is in
> [docs/decisions/](docs/decisions/) and the words in [CONTEXT.md](CONTEXT.md).

## Contents

- [How it works](#how-it-works)
- [Installing](#installing)
- [Using it](#using-it)
- [Privacy](#privacy)
- [Reporting a problem](#reporting-a-problem)
- [More documentation](#more-documentation)

## How it works

The first time you log in on a character, Mnemosyne asks who plays it, a few
seconds after you enter the world, never in combat, during a loading screen or
in an instance. You can register it with your nickname, keep it anonymous, or
ask to be asked again at your next login on it. The nickname is filled in from
your other registered characters, or else from what other players say about this
one, and nothing is registered until you click Register. A nickname cannot hold
invisible characters, except that the invisible mark a phone adds to some emoji
(as in ❤️) is dropped for you. If an older version registered a nickname with
other invisible characters, Mnemosyne asks again on that character. Another
player's nickname an older version saved with invisible characters (the emoji
mark included) is no longer shown or passed on, until that player updates
Mnemosyne too. Only a
character's own player can register it, and Mnemosyne never links an anonymous
character to your other characters in what it shows or shares (see
[Privacy](#privacy) for what a player who records syncs could still guess).
Trial accounts are not asked: they cannot send addon
messages.

There is no server. Copies of Mnemosyne talk to each other in the background
with the game's addon messages, over your guild and group channels and by
whisper. By default Mnemosyne talks only with your friends (your friend list and
your Battle.net friends' characters) and your guild: it ignores everyone else
and sends nothing on your group's channel. Turn **Talk with everyone** on in the
settings panel to open it to your groups and to anyone you hover or target.
You learn your guildmates' nicknames when you log in, your group's when
you join it (with **Talk with everyone** on), and a friend's or a stranger's
when you hover them. Other players also pass along
what they learned before you, second-hand: two copies of Mnemosyne sync their
memories privately by whisper, in the background, at login with the first few
players who answer, with each new group member who has Mnemosyne, and when you
type `/mnemosyne sync`, at most once every 15 minutes with the same friend or guildmate and once
every 6 hours with anyone else, counted for each of your characters on its own.
When a
sync brings you a nickname that is new to you or newer, or an unregistration,
Mnemosyne posts it to your guild once, after a few seconds, unless a guildmate
posted it first, so the whole guild learns it at once.

Anyone can pass along something false, so a nickname heard from the character
itself always wins and shows plainly, `Hugh Jass (Tony)`. One heard second-hand
shows in grey, `Hugh Jass (~Tony)`, with the name of the player who passed it on
in its tooltip. When players pass along different nicknames for the same
character, it shows none until the character says who plays it. When a
character is deleted or renamed and another one takes its name, Mnemosyne
notices the new character in chat or in your group and stops showing the old
nickname until the new character says who plays it. The same goes for a name
one of your own characters had: once another player's character takes it, it
shows that player's nickname, not yours. You keep at
most 20,000 second-hand nicknames, and take at most 1,000 changes a day (new
nicknames, newer ones, removed ones and disputed ones) from any one player,
plus up to 5,000 that player says it heard from the characters themselves in
the last day; a sync passes on at most as much, those first-hand changes first,
the rest in later syncs.

Nicknames show on tooltips and in chat (the **Show on tooltips** and **Show in
chat** switches turn each off): every chat type except emotes (channels and
Communities included), in the Communities window too, and when you hover a name
in a chat line. Your own registered characters show their nickname there too.
Nameplates and unit frames come later.

## Installing

Mnemosyne is for **WoW Forever** only (client 1.60.1). Install it with:

- WoWUp: search for Mnemosyne (it comes from
  [Wago](https://addons.wago.io/addons/56nby069)), or add it from its GitHub
  URL, `https://github.com/Llyth/mnemosyne`.
- CurseForge app: search for Mnemosyne under WoW Forever, or open its
  [CurseForge page](https://www.curseforge.com/wow/addons/mnemosyne).
- By hand: download the zip from the
  [latest release](https://github.com/Llyth/mnemosyne/releases/latest) and
  unzip it into `World of Warcraft\_forever_\Interface\AddOns\`, so that you get
  `AddOns\Mnemosyne\Mnemosyne.toc`.

Mnemosyne speaks every language WoW Forever has: English, French, German,
Spanish (Spain and Latin America), Brazilian Portuguese, Russian, Korean and
Chinese (simplified and traditional). It follows your game client's language,
using the game's own words for guilds, groups, chat and the rest, and falls back
to English for anything not translated. The slash commands stay
the same in every language (`/mnemosyne register`, `/mnemosyne lookup`...).

## Using it

Mnemosyne's window opens from the **Mnemosyne** button under the Escape menu,
or with `/mnemosyne` alone. You can drag the window
anywhere; it opens again where you left it, on the tab you last used, and Escape
closes it. Its **Identities** tab (the Guild & Communities window has the same tab, under its guild
tabs, above Professions) lists the characters this character knows, one row each,
sorted by nickname, searched by name or nickname, ignoring case and accents.
Each row shows the nickname, whether you heard it first-hand or from whom, and
when, and the version of Mnemosyne the player runs (sent by versions after 1.4.0,
and by 1.4.0 only in answer to them, so blank for older versions and for players
you haven't heard since); disputed ones are listed as disputed. Forget drops one (as
`/mnemosyne forget` does), Undo takes the forgetting back, and Whisper opens a
whisper to the character. Second-hand ones are listed only while **Show
second-hand** is on, and the first 50 found show. Your own registered and
anonymous characters come first, marked as yours. Under the list, the sync
status: this character's last sync, with whom and when, and how many players
wait for theirs.

Its **Professions** tab (`/mnemosyne professions` opens it, and the Guild &
Communities window has the same tab, under Identities) shows every profession of
the game as a tile: primary ones first, the crafting ones before the gathering
ones (which have their own row), then secondary ones. Each tile shows how many
distinct recipes the profession has and how many of the characters you know and
your own have it (0 when none does).

Click a tile for the profession's page: its recipes and its characters. Every
recipe of the game is listed with how many characters know it, 0 for those
nobody you know has learned. Recipes are sorted by name; the **Sort: name**
button above them sorts them by the skill level they need, then by name, and
then reads **Sort: skill**. The **Asc.** button beside it, with an arrow,
turns either order round and then reads **Desc.** Characters are sorted by skill level.
Each recipe and character shows its icon, and a recipe shows its tooltip when
you point at it. Click a recipe to see who knows it, online characters first, or
that nobody you know does; shift-click links it in chat. Under who knows it,
the recipe's reagents show: how many it needs (in red when you hold fewer), and
how many your bags and your bank hold. Under them, **Total cost** is what one
craft's reagents cost, from
[Auctionator](https://www.curseforge.com/wow/addons/auctionator)'s prices, else
Naowh Forever's, when either is installed: a reagent a vendor sells at what the
vendor charges (Naowh Forever's merchant prices), any other at its auction
price. A reagent that binds on pickup
and no vendor sells (Demonic Rune...) is left out, as it never sells; the line says how many others
have no price. The **Show: all** button beside the search box hides the recipes nobody
you know has learned (your favorites stay) and then reads **Show: known**, as
**Hide recipes nobody knows** in the settings does. Right-click a recipe to make it a
favorite: it is starred and stays at the top of the list, sorted among the
favorites, until you right-click it again. Shift-right-click a recipe to pin its
tooltip, as clicking a link in chat does. Click a character to
whisper it. The search box
finds recipes by name and characters by name or nickname, ignoring case and
accents. A character shows its nickname only while its identity shows, and is
listed by name otherwise; your own characters are marked as yours and show
their professions as they are now, shared or not. A
profession heard second-hand shows its skill level with ~ and who passed it on,
and only while **Show second-hand** is on.

Its **Progress** tab (the Guild & Communities window has the same tab, under
Professions) shows who has the attunements, entrance keys and summoning items
of WoW Forever, in five sub-tabs; each window opens again on the sub-tab you
last used:

- **Attunements**: Onyxia's Lair, Molten Core and Barrow Deeps (its last
  three bosses, behind the Vord'anaar Prison: the Brooch of the Wardens).
- **Entrances**, the dungeon keys needed to get in: Scholomance, Upper
  Blackrock Spire and City of Dalaran.
- **Shortcuts**, the keys that open doors inside a dungeon: Blackrock Depths,
  Dire Maul, Stratholme, Scarlet Monastery, Gnomeregan, Maraudon and Krol'dok
  Stronghold. Dawn's Gambit (quest 4771) is there too: its item makes Vectus in
  Scholomance an easy kill, and a character gets a tick while the quest is in
  its log and once it is done.
- **Summons**, a dungeon's extra bosses: Gahz'rilla and Lyn the Ignored.
- **T0.5**, the Tier 0.5 summons: Theldren and the five bosses of the Braziers
  of Beckoning.

Each row is a character, named as in the Professions tab, and each column a
milestone: a tick with the item's icon when the character holds it (in its
bags, keyring or bank, as last seen), "In progress" with the icon of what it
leads to when it is on the way (its quest in the log, or part of the item),
and - otherwise. Point at a cell for the item or the quest. Upper Blackrock
Spire shows its three gems, and Barrow Deeps the five Corrupted Shards of its
first five bosses, lit when held (all of them with the Forged or Unforged Seal,
or with the Corrupted Gemstone or its quest, Secret of the Barrow Deeps); point
at one to see who lacks it.
Molten Core is greyed: it is not in WoW Forever yet. Click a column's header to
put those who have it first, then those on the way; click again for the usual
order, by nickname, then name. Characters with nothing in a sub-tab are left
out unless **Show everyone** is ticked (saved for all your characters, and in
the settings too), which also lists every one of your own characters. Whisper opens a whisper to the character (not on your own). A
milestone heard second-hand is dimmed, says who passed it on, and shows only
while **Show second-hand** is on.

The settings panel is in Options, AddOns, Mnemosyne; the addon drawer next to
the minimap, `/mnemosyne settings`, and the **Settings** tab at the bottom
right of Mnemosyne's window open it too. It has:

- **This character**: its registration, the nickname to register or change,
  Unregister and Keep anonymous, working like the commands and the first-login
  question. A trial account sees why it cannot register.
- The switches, by category in two columns: **Display** (**Show on tooltips**,
  **Show in chat**, **Show second-hand**), **Sharing** (**Pass on what I know**,
  **Talk with everyone**) and **Other** (**Ask strangers**, **Offer a report
  after an error**) on the left; **Professions** (**Share my professions**,
  **Hide recipes nobody knows**) and **Progress** (**Share my progress**, **Show
  everyone**) on the right. All are on until you turn them off, but **Talk with
  everyone** (see [Privacy](#privacy)), **Hide recipes nobody knows** and **Show
  everyone**, off until you turn them on. Each is saved for all your characters
  and applies at once.
- **Status**: what `/mnemosyne status` says, and a **Report a bug** button that
  opens the same window as `/mnemosyne report`.

| Command | What it does |
| --- | --- |
| `/mnemosyne` | Open Mnemosyne's window |
| `/mnemosyne professions` | Open the Professions tab of Mnemosyne's window |
| `/mnemosyne settings` | Open the settings panel |
| `/mnemosyne register <nickname>` | Register the character you are playing |
| `/mnemosyne unregister` | Withdraw its registration; peers forget it |
| `/mnemosyne lookup <text>` | Find characters by name or by nickname, ignoring case and accents; a second-hand nickname shows with who passed it on |
| `/mnemosyne forget <character>` | Forget a character (its full name): drop its nickname from this character's memory and refuse what other players pass on about it; what the character says itself still counts. Without a name, lists the characters this character forgot |
| `/mnemosyne unforget <character>` | Undo forget: learn about the character from other players again |
| `/mnemosyne sync` | Sync with the players heard this session who have Mnemosyne (at most once every 15 minutes with each friend or guildmate, once every 6 hours with anyone else) |
| `/mnemosyne sync reset` | Forget when you last synced with each player, on all your characters, so you can sync with them again at once. It works on your side only: a player who synced with you recently still refuses until they type `/mnemosyne sync reset` too |
| `/mnemosyne status` | How many identities this character knows (second-hand ones only while **Show second-hand** is on), how many of your characters are registered or anonymous, how many players who have Mnemosyne you heard this session, whom this character synced with in the last 6 hours, and this character's registration (registered, anonymous, unregistered, or not registered yet) |
| `/mnemosyne report` | A debug report to paste in a bug report |
| `/mnemosyne debug` | Log every message sent and received in the chat frame, or stop |
| `/mnemosyne echo` | A test peer, Echo Mnemosyne, that sends back what you send, to test alone, or stop |
| `/mnemosyne debug copy` | The session's debug log in a window, to copy |
| `/mnemosyne help` | The list of commands |

## Privacy

Mnemosyne keeps everything on your computer, in the game's saved variables, and
sends nothing outside the game.

When you hover or target a character Mnemosyne doesn't know, it whispers that
character an ask, invisible in chat, at most once a day per character: only a
friend or a guildmate, unless **Talk with everyone** is on. Turn **Ask
strangers** off in the settings panel to stop it.

Syncs and guild posts pass along every nickname you know, second-hand, what
other players say about your own characters included, so what you hold and
pass on doesn't single them out; Mnemosyne still shows your own registrations
for them. Two
switches of the settings panel, both on by default, change that: **Pass on what
I know**, off to share only your own registrations, and **Show second-hand**, off
to see only what characters said about themselves. When a player with a newer Mnemosyne talks
to yours, it tells you once a session that a newer version exists, naming the
release that player runs when it can.

Each of your characters has its own memory: what one learns, the others don't
show or pass on, so another player can't plant something through one and find
it through another. When you update from 1.4.0 or earlier, each character
starts, the first time you play it, from a copy of the memory your characters
shared; a new character, one you never registered nor kept anonymous before the
update and whose professions Mnemosyne never read, or one you first play more
than 30 days after the update, starts empty and learns from your guild, group
and friends. That shared
past still links your characters for a while: what another player planted in
it before the update can be found through each of them until syncs replace it,
the characters you forgot before the update stay forgotten on each, and for up
to 23 hours after its first login each character vouches, in its syncs, for
what your characters heard first-hand just before it.

When you register a character, its nickname spreads to every player who has
Mnemosyne, through other players too. Characters you don't register are never
shared: an anonymous character only tells other players who have Mnemosyne that
it is anonymous, so they forget any nickname they held for it. Unregistering
spreads the same way, but more slowly than the nickname did.

Mnemosyne also reads your registered characters' professions: each one's skill
level, and the recipes you have learned once you open its window (Mnemosyne
never opens it itself). Until then, it finds the learned recipes your
guildmates and friends also know, and asks you once to open each window. **Share my professions**, on by default for all your
characters, shares them when you sync with another player; off, or for a
character you don't register, other players forget them. Your registered
characters also say which professions they don't have, so a profession another
player made up for one of them is dropped when it syncs. A recipe another
player passes on is dropped when it belongs to another profession, or needs a
higher skill level than the profession has. A guildmate gets the
professions of your guild roster and of your own characters (only your own with
**Pass on what I know** off); a friend outside your guild gets only your own
characters'. While you play a character you haven't registered, your other
characters' professions go only as anyone's would: to a guildmate, only those
of characters on your guild roster, and only with **Pass on what I know** on;
their changes, and turning **Share my professions** off, reach other players at
the next sync of one of your registered characters. Your characters you keep
anonymous or unregister go that way whichever character you play, and only the
character itself, when you play it, tells other players to forget its
professions. A player whose professions you never received gets one sync even
within 15 minutes (a friend or a guildmate) or 6 hours of the last one, so professions don't wait for the next. Each of your characters keeps the professions of its guild roster's characters and its
friends' only, dropped once a character has gone 30 days unseen on your roster
or online as a friend's. The **Professions** tab of Mnemosyne's window shows
them (see [Using it](#using-it)).

Mnemosyne also shares each registered character's progress (its attunements,
entrance keys and summoning items) with your guildmates and friends who have
Mnemosyne, shown in the **Progress** tab of Mnemosyne's window and of the Guild
& Communities window. **Share my
progress**, on by default for all your characters, shares it the way **Share my
professions** shares professions; off, other players forget it.

Forgetting a character (`/mnemosyne forget`) removes it from the memory of the
character you play and keeps what other players pass on about it out until you
undo it, without telling anyone. Your syncs stop passing it on too. If
the character itself tells you who plays it, that still counts, and is passed on
like anything you heard first-hand.

## Reporting a problem

Type `/mnemosyne report` in the game, or click **Report a bug** in the settings
panel's Status. Either opens a window with a link to copy (Ctrl+C) and open in
your browser: a [bug report](https://github.com/Llyth/mnemosyne/issues/new?template=bug_report.yml)
already filled in with the debug report, where you only add what you did. If the
link does not open, copy the full report from the same window and paste it in the
form. When Mnemosyne hits one of its own errors, it offers the same report once
per session, until you click **Don't ask again** (the **Offer a report after an
error** switch turns it back on). Nothing is sent by itself.

The report holds the Mnemosyne version, the game's build and locale, your
settings, how many identities and characters you have, the last errors and the
last 200 messages sent, received or dropped (kept across a `/reload`). It never
holds a nickname or a message's text, and it replaces other players' names with
short codes. For a
security problem, follow [SECURITY.md](SECURITY.md) instead.

## More documentation

- [CONTEXT.md](CONTEXT.md): the project's words
- [docs/decisions/](docs/decisions/): the design decisions and why
- [CONTRIBUTING.md](CONTRIBUTING.md): development, tests, releases and
  repository protection
- [SECURITY.md](SECURITY.md): how to report a vulnerability
- [LICENSE](LICENSE): all rights reserved; you may read the code and install
  the addon, not reuse it
