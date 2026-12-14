# Mnemosyne

A WoW Forever addon that helps players recognize the people they know behind characters whose names are word plays or role-play names. This file is the glossary: the words used in code, tests, UI and docs.

## Language

**Player**:
The person playing, known to their friends by a nickname. One player can have several characters.
_Avoid_: user, account

**Character**:
A WoW Forever character, named with a first name and a last name, often a word play rather than the player's nickname.
_Avoid_: toon, avatar, alt (for a character in general)

**Nickname**:
The name a player is really known by in their community, as the player types it: free text, self-declared, never verified, tied to no other service, and neither unique nor owned (two players can both be Tony).
_Avoid_: Discord nickname, username, handle, tag, battle tag

**Registration**:
A character's declaration of its player's nickname, made by the player on that character only. Each character is registered, or not, on its own.
_Avoid_: sign-up, claim, link

**Anonymous character**:
A character whose player chose not to register it. Mnemosyne never links it to a nickname or to the player's other characters.
_Avoid_: hidden, private, unregistered (a character not asked yet is neither)

**Recognition**:
Showing a character's nickname where the character appears: its tooltip and its chat lines.
_Avoid_: identification, detection

**Identity**:
What Mnemosyne knows about one character: that it belongs to the player with a given nickname, heard first-hand or second-hand.
_Avoid_: record, entry, mapping, profile

**Profession**:
What Mnemosyne knows about one of a character's professions: its skill level and the recipes it has learned, heard first-hand or second-hand.
_Avoid_: record, tradeskill, craft, trade

**Recipe**:
Something a profession lets a character make, once learned.
_Avoid_: craft, pattern, schematic

**Sharing professions**:
Letting your registered characters' professions spread to peers. On by default, account-wide; turning it off makes peers forget them.
_Avoid_: publishing, broadcasting

**Progress**:
What Mnemosyne knows about a character's attunements, entrance keys and summoning items: one milestone each, heard first-hand or second-hand.
_Avoid_: achievements, attunements (for the whole category), unlocks

**Milestone**:
One tracked attunement, entrance key or summoning item, and where a character stands on it: has it now, in progress, or neither. Each has its own revision.
_Avoid_: step, goal, key (for a milestone in general)

**Cell**:
Where one character stands on one milestone, as the Progress tab shows it and peers pass it on: ✓ (it holds the item that counts), In progress (a quest of it in the log, an item on the way, or a gem: Upper Blackrock Spire's, or Barrow Deeps' Corrupted Shards), or — (neither). A summon is only ever ✓ or —. A cell heard from a peer is taken whole or dropped whole, never trimmed.
_Avoid_: status, value, entry

**Progress tab**:
Where progress shows, in Mnemosyne's window and in the Guild & Communities window: five sub-tabs (Attunements, Entrances, Shortcuts, Summons, T0.5: the dungeon entrances, the dungeon shortcuts, the dungeon summons and the Tier 0.5 summons), each a grid with one row per character and one column per milestone.
_Avoid_: keys tab, attunement tab, achievements

**Sharing progress**:
Letting your registered characters' progress spread to peers. On by default, account-wide; turning it off makes peers forget it.
_Avoid_: publishing, broadcasting

**Peer**:
Another player's character running Mnemosyne, which you can exchange messages with.
_Avoid_: node, client, user

**First-hand**:
Heard from the character itself. A first-hand identity always wins over a second-hand one.
_Avoid_: verified, trusted (nothing is verified: a player can still lie about themselves)

**Second-hand**:
Heard from a peer that is not the character, passed along from its memory. Shown apart from first-hand, because any peer can pass along something false.
_Avoid_: gossip, rumor, relayed, unverified

**Vouched**:
A second-hand identity whose source says it heard it first-hand in the last day. Still second-hand: nothing proves the claim. It only counts toward a larger daily limit, and is passed on without the claim.
_Avoid_: verified, trusted, certified

**Source**:
The peer a second-hand identity came from, shown with it so you can judge it.
_Avoid_: origin, provider, relay

**Memory**:
Every identity, profession and milestone one character holds, first-hand and second-hand. Each of the account's characters has its own.
_Avoid_: database, cache, store

**Copy**:
An identity, profession or milestone as one memory holds it: peers hold copies of the same character's identity, and among second-hand copies the later revision wins. A whole memory a character starts from is not "the copy": the character starts from the seed.
_Avoid_: replica, mirror

**Seed**:
The account's memory as Mnemosyne 1.4.x left it, which all its characters shared. Each character played since the update starts from it at its first login (its identities, professions and forgotten characters, without disputes and daily counts), unless it was created since, or 1.4.x never knew it (never registered nor kept anonymous, its professions never read): then it starts empty. Never written again, and dropped 30 days after the first login since the update.
_Avoid_: legacy memory, account memory, migration, the copy

**Revision**:
When, by the game server's clock, a character's player last registered it, changed its nickname, unregistered it or kept it anonymous. Between second-hand copies, the later revision wins.
_Avoid_: version, timestamp

**Disputed**:
An identity heard second-hand with the same revision but different nicknames. A nickname and a removal at the same revision dispute too, and the identity is then held as a removal, whichever came first. Not shown until the character settles it first-hand.
_Avoid_: conflict, invalid

**Held as a removal**:
An identity whose last revision is a removal, even disputed or stale: what the character withdrew stays withdrawn (in code, withdrawn). Its character's second-hand professions and progress are refused and dropped, so no peer can link an anonymous character to a profession list or its milestones.
_Avoid_: deleted, forgotten (forgetting is your own choice, not the character's)

**Disputed removal**:
An identity held as a removal because a nickname and a removal came at the same revision. Any peer can forge one with a single guild news, so it refuses only second-hand professions and progress; a removal that is not disputed refuses the character's first-hand professions and progress too.
_Avoid_: conflict

**Stale**:
An identity, profession or milestone whose full name now belongs to another character (a different GUID), after its own was deleted or renamed. Hidden until the new character speaks first-hand.
_Avoid_: expired, outdated, invalid

**Taken name**:
The full name of one of your characters that another player's character has now, after yours was deleted or renamed: told by its GUID, another than the one your character had when last played. It is that character's, held and shown as any other player's.
_Avoid_: reused name, stolen name

**Sync**:
Two peers bringing each other's memory up to date, privately and in the background.
_Avoid_: exchange, transfer, replication

**Digest**:
A short summary of a memory that a sync starts with, one each for identities, professions and progress (the progress digest, which an older peer never sends): each identity, profession or milestone hashed, the hashes summed in the bucket of its character's name. Two peers compare digests and pass on only what is in the buckets that differ.
_Avoid_: checksum, hash (one hash is a single entry's), fingerprint

**Bucket**:
One of the 128 parts of a digest, holding the sum of the hashes of the characters whose names fall in it. A bucket that differs between two peers is passed on whole.
_Avoid_: shard, slot, partition

**News**:
An identity that a sync brought you new or at a higher revision, posted once to your guild so it spreads in seconds.
_Avoid_: update, broadcast, event

**Ask**:
A message asking a character to say who plays it. A peer answers with its identity, or that it is anonymous.
_Avoid_: ping, request, query

**Stranger**:
A character met in the game (hovered or targeted) whose identity you don't know. Mnemosyne asks it who plays it.
_Avoid_: unknown character, newcomer

**Scope**:
Whom Mnemosyne talks with: by default your friends (your friend list and your Battle.net friends' characters) and your guild, or everyone once you turn it on. A message from outside the scope is ignored, and, unless you talk with everyone, nothing goes out on a group's channel.
_Avoid_: whitelist, trust list

**Unregistering**:
Withdrawing a character's registration. The character tells its peers, and they forget its identity.
_Avoid_: deleting, opting out

**Removal**:
The message a character sends when it unregisters: a revision without a nickname, so its peers forget its identity. In a sync, any identity passed on without a nickname is a removal, whether the character unregistered or is anonymous. A profession passed on empty is a removal too: the character dropped it, stopped sharing professions, or is anonymous or unregistered (those go only from the character itself, while it is the one played, never from its account's other characters). A registered character also passes on a removal of each of the game's professions it lacks, so a profession a peer made up for it is dropped. A milestone passed on without a cell is a removal the same way: the character no longer has it, stopped sharing progress, or is anonymous or unregistered, and a registered character passes on a removal of each milestone it lacks.
_Avoid_: deletion

**As anyone's**:
How your memory holds what peers say about your own characters: a second-hand copy kept and passed on like any other player's, under the same rules and limits, so your digest looks like any peer's. It is never adopted: what shows for your characters is your own registration, and the copy never shows as another player's character. While you play a character you have not registered, your other characters' professions and progress go and come as anyone's too.
_Avoid_: own copy, mirror

**Forgetting**:
Dropping a character's identity from the memory of the character played and refusing second-hand copies of it until you undo it. A first-hand message from the character still gets through. Nobody else is told.
_Avoid_: deleting, blocking
