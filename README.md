# KarQoL

A modular, lightweight quality-of-life utility suite built specifically for **World of Warcraft: Forever**.

I created **KarQoL** to combine the everyday quality-of-life features I wanted from dozens of separate addons into a single, lightweight package—reducing addon bloat, memory overhead, and clutter. Every module is **disabled by default** so you can turn on only the exact features you want.

---

## Included Modules

* **Auto-Sell Junk:** Automatically sells poor-quality (gray) items when opening a merchant window, with an optional chat summary of gold earned.
* **Auto-Repair:** Automatically repairs damaged gear at repair-capable vendors using personal gold or guild bank funds.
* **Fast Loot:** Removes the default loot window delay so items are scooped up instantaneously (hold **Shift** to pause and loot manually).
* **Loot Sparkle:** Enhances 3D world outlines, sparkles, and floating interact icons on nearby lootable corpses and chests.
* **Rez Announce:** Announces resurrection casts in party, raid, `/say`, or direct whispers using a custom message or a randomized pool of quotes (`%t` for target, `%s` for spell).
* **Mute Sounds:** Selectively mutes noisy in-game sounds—including minimap pings, tactical pings, individual Warlock demons, specific professions, mounts, companion pets, or custom Sound FileDataIDs.
* **Auto Rank-Up Bars:** Automatically replaces lower-rank spells on your action bars with the highest learned rank whenever you train or learn a new spell.
- **Reminders:** Displays a draggable, copper-styled on-screen alert banner (with optional sound/chat warnings) when ammo is low, class talent points are unspent, gear durability drops below your threshold, or a timed self-cast class buff from your spellbook expires.
- **Event Alerts:** Triggers customizable sound and toast notifications for in-game events such as low ammow/arrows, equipment durability, etc.
- **Professions:** Monitors your primary and secondary professions and fires a toast and sound alert the moment a skill hits its current tier cap (e.g., `75/75`, `150/150`, `225/225`, `300/300`) so you know when to visit a trainer.
* **Automation:** Automates Warlock/meeting stone summons, resurrections (with combat-rez protection), quest accept/turn-in, single-option NPC gossip, cinematic/movie skipping, grounded auto-dismounting, auto-standing, whisper-keyword group invites, Battleground spirit release, and Bind-on-Pickup loot confirmation.
* **Calculator:** Adds a `/calc` slash command and a copper-themed in-game calculator featuring WoW currency shorthand (`1g 12s 50c`), a quick **Gold / Silver / Copper** coin builder, a **-5% AH** cut button, **x20** stack math, and one-click paste to chat.
* **Self-Cast Buff Tracking:** Monitors timed buffs cast by you above a configurable minimum duration (ignoring short combat procs, mounts, passive perks, and other players' buffs) and fires a toast + sound alert when they expire.
* **Skill-Cap Training Alerts:** Automatically notifies you via toast and sound the moment a primary or secondary profession hits its current tier cap (e.g., `75/75`, `150/150`, `225/225`, `300/300`, `375/375`) so you know to visit a trainer, with a configurable final expansion cap threshold.
* **Auction Sold Alerts:** Detects when a buyer is found for your listed auctions and triggers a sound alert and toast popup with the sold item name.


---

## Core Features

* **Zero Bloat Opt-In Design:** Every module and sub-option starts disabled until you enable it.
* **Minimap Toggle:** `Left-Click` the minimap icon (or type `/ku`) to toggle the settings window; `Shift-Click` the minimap icon to toggle the Calculator directly.
* **Profile Support:** Powered by AceDB so you can share settings across characters or create character-specific profiles.
* **Peer-to-Peer Update Alerts:** Silently checks with nearby, guild, and group players running KarQoL to let you know when a newer version is available.

---

## Installation

1. Download and extract the `KarQoL` folder.
2. Move it into your WoW: Forever AddOns directory: `World of Warcraft/_forever_/Interface/AddOns/KarQoL`
3. Restart the game or type `/reload` in chat.

---

## Slash Commands

* `/kq` or `/KarQoL` — Open or close the KarQoL configuration window.
* `/calc` — Open or close the in-game Calculator window (when the Calculator module is enabled).
* `/calc <expression>` — Calculate math or WoW currency directly in chat (e.g., `/calc 1g 12s * 20`).
