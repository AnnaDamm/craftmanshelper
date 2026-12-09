# Changelog

## Unreleased

- **CraftProfit prices:** CraftProfit can now be the price source (Settings → Price source, or Automatic when no
  other price addon is installed). A writ item you can craft yourself is priced at what crafting it costs when that's
  cheaper than buying it, from CraftProfit's reagent prices, so writ tooltips, rep per gold, Buy Writs and the plans
  show what a writ really costs a crafter. Everything else gets CraftProfit's Auction House price (its own scan,
  Auctionator or TSM). Each price is aged by its oldest reagent price, and Buy Writs shows when CraftProfit (or
  Auctionator, when CraftProfit uses it) last scanned. CraftProfit is not required.

## 2.8.0

- **Writs are one-time quests now:** since the hotfixes of December 8 each writ can be turned in once instead of
  once a day, for more reputation. The addon follows:
  - A writ you've turned in stays **done**: "Hide done" in Buy Writs, All Writs and the Auction House lists hides it
    for good, and the reputation plans never pick it. Which writs are done comes from the game, so writs you did
    before the change count only if the game says so.
  - **See at a glance whether you've done a writ:** its tooltip says "Already done" or "Not done yet", and "Not done
    by" lists your other characters who could still use it, with their level when it's too low.
  - **New reputation:** 175 for Journeyman, 225 for Expert and 300 for Artisan writs (was 75, 125 and 200), with
    your Diplomat rank on top. Rep per gold, the plans and the route's reputation use them.
  - **Level limits:** Expert writs need level 20 and Artisan writs level 35. Writs you're too low for show "Needs
    level 35" and stay off your route and out of the plans. Buy Writs marks them for the character in "Hide done
    by".
  - **Bigger coin pouches:** they pay up to 1g, 2g 50s and 6g now. The estimates start from the old averages times
    2, 2.5 and 3, and learn from the pouches you open from now on; the ones opened before are kept apart.
  - "Done today" is now "Done" everywhere, and the daily reset countdown is gone: the status bar, the minimap
    button and `/writs status` show how many of the 150 writs you've done. All Writs' "Hide done" shows it too.
  - Your other characters' done writs are as of their next login with this version.

- **Mastercraft prices** (contributed by Ceaphyrel): Mastercraft's own Auction House scans can now be the price source (Settings → Price source,
  or Automatic when no other price addon is installed), so players who scan with Mastercraft no longer have to run a
  second scan with another addon. Writ tooltips, Buy Writs and the Route tab's worth-buying list use its lowest
  buyout for the writ and its item. Each price is aged by when Mastercraft last saw that item, and Buy Writs shows
  when it last scanned. It reads only your realm and faction's prices, and Mastercraft is not required.

- **Naowh Forever prices** (contributed by Llyth): Naowh Forever's Auction Prices can now be the price source (Settings → Price source,
  or Automatic when no other price addon is installed). Writ tooltips, Buy Writs and the Route tab's worth-buying
  list use its lowest buyout for the writ and its item, so you get the full cost and rep per gold. Buy Writs shows
  when it last scanned.

## 2.7.0

- **Reputation goal in Buy Writs:** type how much reputation you want above the list, and it works out the
  cheapest writs to buy for it, for example "Your goal of 2,500 reputation needs 1,975 more after the 525 from
  writs you have. Cheapest way: 14 writs for 52g (21g after the coin pouches)."
  - Shows the price before and after the coin pouches those writs give, whether or not Settings count the pouch
    in rep per gold.
  - Writs you have count toward it first, and writs done today aren't picked. Your Diplomat rank is included.
  - More than every writ for sale gives today? It plans the most you can get, from all of them.
  - Click the line to show only those writs, and hover it for each writ's price and the coin pouches back. A line
    under it says what the goal does for your standing.
  - Saved per character. Clear it to plan for your next standing again.

## 2.6.1

- **Better order for long routes:** routes with more than 10 stops could come out in a slower order, for example
  flying to Western Plaguelands first while Searing Gorge and the Badlands were right next to you. The planner now
  moves groups of nearby stops as a whole and tries more starting orders, and finds the quickest order exactly for
  up to 12 stops. On test maps it now misses the best order about 1 time in 60 instead of 1 in 3, and by at most 2%
  instead of up to 18%.
- **"Suggest writs to buy along the route"** is now also a checkbox in the Route tab, under the Plan route button.

## 2.6.0

- **Worth buying for this route** (contributed by albertlast): after you plan a route, the Route tab lists writs for sale on the Auction House
  that are delivered at an NPC the route already visits, or at most 5 minutes out of the way, for example
  "Iron Buckle - Kixxle, Wetlands: at stop 2. 1g 20s, 104 rep/g". Chat tells you how many there are.
  - The same NPC as a stop comes first, then the smallest detour, then the most rep per gold. When you have the
    items already, the price is just the writ.
  - Writs you've bought since show as "you have it now": plan the route again to add them.
  - Needs prices: a price addon, or your own searches in the Craftman's tab. Mage teleports count for the detour
    too. Turn it off with
    **Settings → Suggest writs to buy along the route**.
- **Find the writ and its item in one search:** at the Auction House, click a writ or a writ item to search for both
  together. Shift-click for just that row, ctrl-click for its counterpart: a writ's item, an item's writ, a crate's
  cheapest fill or a material's crate. The same clicks work in the Craftman's tab, Buy Writs, All Writs, Shopping and
  Crates.
- **Hide done today by another character** (based on jurinmaxim's idea): Buy Writs' "Hide done today" can count the
  writs done by one of your other characters, or any of them, for example while you shop on a bank alt for your main.
- Writs the server shows as done today are now saved even when the addon didn't see the turn-in, so your other
  characters know about them.

## 2.5.0

- **Filter by profession at the Auction House:** the Craftman's tab's Writs and Writ items lists get a Profession
  dropdown next to Level, the same filters as the All Writs tab. A writ more than one profession can make shows under
  each of them.
- **Fixed:** an error while looting or opening your bags in combat with a route active ("attempt to compare ... a
  secret number value"), most often on druids. Teleport and Hearthstone cooldowns now use the time last seen out of
  combat.

## 2.4.0

- **Shortest Path Forever:** when it's installed, it guides your route. Craftman's Helper picks the turn-ins and
  their order; Shortest Path shows the way to each in its journey window, on the map and minimap, and with its
  arrow, instead of the addon's own waypoints. Each stop stays until you've delivered its writs. If you stop the
  journey there, the addon's own arrow takes over, and the Route tab can hand it back. Turn it off under Settings →
  Route planning.
- The route tracker hides while Shortest Path guides (can be turned off in Settings).

## 2.3.0

- **Shop for another character:** the Shopping tab and the Auction House's **Items for my writs** get a
  **Shopping for** choice: you, or another of your characters on the same realm and faction. The list then shows
  what that character's writs still need (from their last login), and which copies you and your other
  characters already have to mail them. Both places follow the same choice.

## 2.2.2

- **Rep per gold no longer counts the coin pouch by default.** A writ whose pouch almost covers its cost showed a
  huge rep per gold (thousands), which looked like a bug. The new setting **Include the coin pouch in rep per
  gold** (Settings, unchecked) brings it back, for rep per gold, the cheapest way to your next standing and the
  crates' Favor per gold.

## 2.2.1

- **Reagent Economy:** mage teleports no longer need a Rune of Teleportation when you have the Legacy perk. It's
  noticed when the game lets you cast a teleport with no runes in your bags, and there's a setting for it under
  Settings → Route planning (per character).
- **Fixed:** with fewer runes than the route wanted to use, no mage teleports were used at all. The route now keeps
  the casts that save the most time.
- An active route re-plans by itself when the teleports you can use change, such as buying your first rune or
  using your last one.

## 2.2.0

- **Teleports in route planning:** mage city teleports and Teleport: Moonglade can be used from any stop, as often
  as they save time. Mage teleports only while you carry Runes of Teleportation, and never more casts than you
  have runes. Druids can also pick up Moonglade's druid-only flight paths on the way.
- **Engineering transporters** (Ultrasafe Transporter: Gadgetzan, Dimensional Ripper - Everlook) can be used once
  per route, like the Hearthstone. They can misfire, so they're off until you turn them on in Settings.
- New settings under Route planning, shown only for the teleports your character has.
- Where each teleport lands is learned the first time you use it.
- **Fixed:** routes never used your Hearthstone if you carried the Scarlet Hearthstone instead of the regular one.
  The Scarlet Hearthstone (and its toy) now counts.

## 2.1.0

- **TradeSkillMaster and auxForever:** a **Craftman's** button in their Auction House window (next to TSM's
  "WoW UI", or in aux's top bar) switches to the game's Auction House window on the Craftman's tab.
- **auxForever prices:** auxForever is a price source (its Value for each item), next to Auctionator,
  TradeSkillMaster and SnapPrice.
- **Fixed:** the Craftman's tab could be far too wide and run off the screen after switching from TSM's or aux's
  window to the game's.
- `/writs ahcheck` shows what the addon found of TSM's or aux's window, if the button doesn't appear.

## 2.0.1

- **New turn-in location:** Injured Soldier in Eastern Plaguelands for Imperial Plate Chest, from a player's
  `/writs export`. 140 of the 150 writs are now known.

## 2.0.0

- **Craftman's tab in the Auction House:** six lists (Writs, Writ items, Items for my writs, Crates, Crate materials,
  Materials for my crates) with the same filters as the addon's own tabs. **Search** looks every item up in turn and
  shows the cheapest buyout, how many are listed and what the amount you need costs; auctions are priced whole and
  bid-only auctions are left out. Writs show reputation per gold and crates Merchant's Favor per gold, optionally
  including the writ's item or the crate's cheapest fill. Click a row to open it in the Auction House's Buy screen.
  Buy Writs, Shopping and Crates get a "Search at the Auction House" button while it's open.
- **Your searches are prices:** they're used everywhere in the addon when they're newer than your price addon's, or
  on their own without a price addon.
- **Crates tab:** every Waylaid Crate with its cheapest fill, its cost, the Merchant's Favor it gives and the gold
  per Favor, your Favor balance, and what 50 reputation costs through a Forged Delivery Receipt next to the best writ
  to buy. Crate tooltips show the cheapest fill. `/writs crates` opens it.
- **Tutorials:** a guided tour of the window on your first login, and one of the Craftman's tab the first time you
  open it. Settings → Reset tutorials (or `/writs tutorial`) shows them again.
- **Two rows of tabs** in the window: your writs on top, buying, crates and settings below.
- **28 more turn-in locations** from QuestieDB and Wowhead: 139 of the 150 writs are now known, including every
  Journeyman and Expert writ.
- Embeds LibAHTab by plusmouse (MIT) to add the Auction House tab without tainting the game's UI.

## 1.14.0

- **Pick up flight paths on the way:** when a flight master you don't know yet is at most a minute off your route, the
  route goes past them ("Pick up the flight path at Booty Bay (Stranglethorn Vale)"), and the arrow moves on once you've
  learned the path. Works on continents where the addon knows at least one of your flight paths. Can be turned off in
  Settings.
- **Routes for one continent:** choose Kalimdor or Eastern Kingdoms in the Route tab to deliver only there. It's
  remembered per character, and the tab says how many writs you're leaving for later.
- **Filter the Shopping tab** by continent, zone and turn-in NPC, to see only what you need for the writs you're about to
  deliver.
- The addon also learns a flight path when you discover it, in case the flight map doesn't open.

## 1.13.0

- **Filter Buy Writs by continent:** the zone filter is now **Continent or zone**, and lists Kalimdor and Eastern
  Kingdoms with their zones under them. Pick a continent to see every writ you deliver there, so you can do it all in
  one trip. The Turn-in NPC filter follows along.

## 1.12.0

- **Flight directions name the place, not the flight master:** "Fly from Ratchet (The Barrens) to Gadgetzan (Tanaris),
  about 3 min" instead of "Fly from Bragok (The Barrens) to Bera Stonehammer (Tanaris)". The names are the ones on the
  flight map, in your game's language. Shown in the Route tab, the route tracker, the waypoints and `/writs why`.

## 1.11.1

- **Fixed:** opened coin pouches are recorded again. A pouch gives its gold without a loot window, which the addon was
  waiting for, so `/writs pouches` kept saying none were opened. Now each pouch that leaves your bags is paired with the
  gold that comes in at the same moment (not at a merchant, where selling a pouch looks the same).
  - `/writs pouches debug` shows in chat what the addon sees when you open a pouch, for when it still doesn't count.
- **Flight times in the directions:** flight steps say how long they take, for example "Fly from Bragok (The Barrens)
  to Bera Stonehammer (Tanaris), about 3 min".
- **Missing flight paths:** when your route goes to a continent where the addon doesn't know any of your flight paths
  yet, the Route tab says so: open a flight master's map there once, and routes can fly.

## 1.11.0

- **Start writs from the route tracker:** under the steps, a button for each writ at the current stop that's still
  unstarted in your bags. Click it to start the writ's quest, without digging through your bags.
  - The buttons are only for the stop you're heading to, so you never start more quests than you're about to hand in.
  - Or bind a key to **Start the next writ** (Key Bindings → Craftman's Helper). Each press starts the next one.
  - With a full quest log (40/40) the buttons are greyed out and say so.
  - In combat, the game doesn't let addons change these buttons; they catch up when the fight ends.
- **SnapPrice** can be your price source: choose it in **Settings → Price source**, or let Automatic pick it when
  Auctionator and TradeSkillMaster aren't installed. Prices are the lowest buyout from SnapPrice's last full scan, and
  Buy Writs shows when that was.
- **Coin pouch totals:** the route says about how much gold its coin pouches will give, for example "This route: 6
  writs, 750 reputation and about 3g 12s from the coin pouches". `/writs pouches` and Settings show what your pouches
  have given you so far, across all your characters.
- **Show or hide the route tracker** with a button in the Route tab.
- **Fixed:** the recipe marker in the profession window no longer covers the number of items you can craft.

## 1.10.3

- **Fixed:** routes only ride into another zone where you really can. They go through the roads, passes, tunnels and
  gates between zones, so a route no longer sends you to a flight master you can't reach on foot, such as Un'Goro's
  from Thousand Needles. Each crossing is a step with the arrow on it, for example "Ride into Tanaris (Thousand
  Needles 74.9, 93.3)".
  - Capital gates only count for their own faction. The Searing Gorge gate only counts when you carry the Key to
    Searing Gorge.
- **Fixed:** while your faction isn't known yet, routes no longer use faction-only flight masters and transports.
- **Coin pouch cashback:** the Coin Pouch each turn-in gives counts as money back in rep per gold, in the Buy Writs
  tooltips and in the cheapest way to your next standing. A writ whose pouch pays more than it costs shows "profit".
  - It starts from Wowhead's average for each pouch and learns from the pouches you open. `/writs pouches` shows
    what you've seen so far.
  - Turn it off with **Settings → Count the coin pouch as money back**.
- **Recipe markers:** recipes at the trainer and in your profession window that craft an item a writ asks for get a
  small icon. Hover it to see which writs. The trainer's recipe tooltips list them too. Turn it off with
  **Settings → Mark recipes used by writs**.
- **4 more turn-in locations** recorded by players, among them Spigot Operator Luglunket (Tanaris) and Gorzeeki
  Wildeyes (Burning Steppes). 111 of the 150 writs now have a known turn-in. Thank you!
- `/writs export` now also shares the coin pouches you've opened.

## 1.10.2

- **27 more turn-in locations:** 107 of the 150 writs now have a known turn-in, up from 80.
  - 10 recorded by players with `/writs export`, including Artisan turn-ins at Hastings (Deadwind Pass) and
    Kum'isha the Collector (Blasted Lands). Thank you!
  - 17 from Wowhead, among them Durganon (Searing Gorge), Taronn Redfeather and Eridan Bluewind (Felwood),
    Mylentha Riverbend (Moonglade), Bor'dorc (Winterspring), Calliard (Deadwind Pass) and Hermit Ortell (Silithus).
- These writs now get waypoints and a place in your route.

## 1.10.1

- **Fixed:** shift-clicking an item or writ in the addon now searches for it in Auctionator's Shopping tab, like
  shift-clicking an item in your bags. This works in My Writs, All Writs, Buy Writs and the Shopping list.
- **New command:** `/writs resetpos` moves the window back to the middle of the screen at its default size, and the
  route tracker back to its default spot, for when one ends up off-screen.

## 1.10.0

- **Cheapest way to your next standing:** Buy Writs picks the cheapest writs to buy to reach your next standing
  today, for example "Honored is 1,475 reputation away. Cheapest way there: 4 writs for 23g 10s".
  - Writs you already have (quest log, bags or bank) count toward it. Writs you've done today aren't suggested.
  - Click the line to show only those writs, and click again to show every writ. Hover it for the list.
- **Diplomat:** set your rank of the Legacy perk Diplomat (+2% reputation per rank) in **Settings → Reputation**.
  It's saved per character, and every reputation amount and rep per gold includes it.
- **Your other characters in My Writs:** below your own writs, a section for each of your characters on the same
  realm and faction, with the writs in their quest log, bags and bank.
  - Each heading shows their number of writs, the reputation they're worth and how many are ready. Click it to
    unfold their table, which also shows their standing.
  - It's as of when you last played them. Log in on each character once to fill it in.
  - Turn it off with **Show my other characters**.
- **My Writs** has a Rep/gold column.
- Hovering a writ in **My Writs** or **All Writs** shows the writ's own tooltip, and shift-click links the writ.

## 1.9.0

- **Fixed:** routes no longer use the other faction's transport. Horde routes skip the Alliance boats (Menethil,
  Auberdine, Theramore, Southshore, Rut'theran, Feathermoon, Stormwind), the Deeprun Tram and the Dalaran
  skycutter. Alliance routes skip every zeppelin, including Grom'gol to Tirisfal. Ratchet to Booty Bay and Tanaris
  to the Riverglades stay open to both.
- **Reputation totals:**
  - **My Writs** shows how much reputation the writs in your quest log and bags are worth, how much of it is
    ready to turn in now, and what's in your bank.
  - **Route** shows the route's reputation and, as you deliver, how much is still to go.
  - Both say what it does for your standing, such as "Friendly 5,600 / 6,000 now: enough to reach Honored".
  - Each writ counts once, since writs are daily. Amounts are base reputation, before bonuses.
- **My Writs and All Writs are now tables**, like Buy Writs: click a column title to sort, click again to reverse.
- **All Writs** is split into pages and has a Rep/gold column.

## 1.8.1

- **Fixed:** lists jumped back to the top after a few moments while you scrolled and hovered writs. The window
  now keeps its scroll position when it updates, on every tab.
- The window updates less often: only when a writ, item count or turn-in actually changes, not every time the
  game reports quest log or bag activity, or loads an item you hovered.

## 1.8.0

- **Alts and bank:** the addon now remembers which writs and writ items each of your characters has in their
  bags and bank.
  - **Buy Writs** shows where you already have a writ: your quest log, bags, bank, or an alt.
  - **Writ and crafted item tooltips** get an "Also have" line listing copies in your bank and on your alts.
  - The **Shopping** tab shows when a missing item is in your bank or on an alt.
  - Alts count when they're on your realm and faction, since they can mail you what they hold. Characters show
    by their full name, first name and surname.
  - Log in on each character once to add it, and open its bank once to include the bank.
  - **Settings → Characters** lists every remembered character, with a **Forget** button.
- **Buy Writs is now a table:** Name, Level, Price, Rep/gold and Have.
  - Click a column title to sort by it, and click again to reverse the order. The sort covers every page.
  - Fixed rows and columns with borders, a boxed header, and dotted lines between rows.
  - The Sort by and Level dropdowns are gone: sort with the column titles instead.
  - **Hide writs I have** now hides only writs in your quest log or bags. Writs in your bank or on an alt stay
    in the list, with where they are in the Have column.
- Writ names no longer show "x1". The one writ that asks for more, Crafted Solid Shot, still shows "x200".

## 1.7.1

- **Buy Writs:**
  - New **Hide writs I have** option, on by default. It hides writs that are already in your quest log, bags
    or bank.
  - The sort, filter and page controls are laid out in fixed rows, so they no longer jumble together,
    whatever the window size.
- **Fixed:** the Buy Writs tab said there had been no Auction House scan yet after Auctionator's normal scan.
  It now shows the time of your last scan.

## 1.7.0

- **Every Forever boat and zeppelin route:** routes now know all 27 boat, zeppelin, skycutter and tram
  connections, including Forever's new ones:
  - Southshore, and Stormwind ↔ Auberdine
  - Steamwheedle Port ↔ the Riverglades
  - Mulgore ↔ Zephras Isle, and the Dalaran skycutter
  - the Feathermoon ferry

  The dock positions are exact now, and the loop that some boats sail is followed correctly.
- **Measured flight times:** flights use the real flown length of every flight route, instead of a straight-line
  estimate. Only routes that exist are flown, and a trip that takes several hops shows as one flight in the
  directions.
- `/writs why` also shows how many flight masters were matched to measured flight routes.
- **Credits** section at the bottom of the Settings tab.
- The travel data was collected by **Glyalith** for EllesmereUI Forever Essentials and is used with their kind
  permission. Thank you!

## 1.6.0

- **TradeSkillMaster as a price source:**
  - Writ tooltips and the Buy Writs tab can now use TSM prices as well as Auctionator's.
  - **Settings → Price source:** Automatic (the default) uses Auctionator, or TSM if Auctionator isn't installed.
    You can also pick one.
  - TSM uses any custom price string you enter. The default is `first(DBMinBuyout, DBMarket)`.
- **Last scan time:** the Buy Writs tab and Settings show when Auctionator last did a full scan of the Auction
  House.
- **Your route survives a /reload or relog:** an active route is planned again from where you are a few seconds
  after logging in.

## 1.5.0

- **Smarter routes:** the route is now planned by travel time across both continents, instead of straight-line
  distance with each continent planned on its own.
  - **Flight paths:** used wherever flying is quicker. The addon learns which flight paths a character knows when
    you open a flight master's map, so open it once on each continent.
  - **Boats, zeppelins and the Deeprun Tram** connect the continents and islands.
  - **Hearthstone:** used once when it's off cooldown and saves at least a minute. The addon learns where it takes
    you when you use it or set it at an innkeeper. You can turn this off in Settings.
  - Riding speed follows your riding skill.
- **Directions for every stop**, for example "Fly from Bragok (The Barrens) to Bera Stonehammer (Tanaris)" or
  "Take the boat from Stranglethorn Vale to The Barrens", in the Route tab and in chat.
- **The arrow leads the way:** it points at the flight master or dock first, then at the turn-in NPC, and moves
  on by itself as you travel.
- **Route tracker** (`/writs tracker`): a small movable window with the next 5 steps of your route, so the main
  window can stay closed. Click a stop to head there instead. Its show and lock options are in Settings.
- **Buy Writs:**
  - Filter by turn-in zone and NPC.
  - Each writ shows how many of its item you need, and the tooltip shows where it's delivered.
- `/writs why` prints the route planner's travel times for the current leg, to help report a route that looks
  wrong.

Known gaps: Forever's new boat routes (Southshore, Stormwind, Steamwheedle Port, Zephras Isle) aren't included
yet, and some dock positions are estimates.

## 1.4.1

- **Route waypoints name the writs:** each TomTom waypoint now shows the turn-in NPC and the writs to deliver
  there, for example "Kixxle: Draught of Water Breathing, Goblin Rocket Fuel". After three writs it adds "+N more".
- The **Buy Writs** tab now comes before **All Writs**.

## 1.4.0

- **Buy Writs tab** (or `/writs buy`, requires Auctionator): the writs for sale on the Auction House, with what
  each one costs to complete. That's the writ plus the items it asks for.
  - Sort by price (cheapest first) or by rep per gold.
  - Filter by level, and hide writs you've already done today (on by default).
  - 20 writs per page. Hover a writ for the price breakdown, and shift-click to link it, for example into the
    Auction House search.
  - Writs whose item has no price yet are listed last.
- **Settings tab** (or `/writs settings`):
  - Turn writ info in item tooltips on or off.
  - Show or hide the minimap button.
  - **New option, off by default:** include the writ's own Auction House price in the tooltip's estimated price
    and rep per gold. Use it if you buy your writs rather than loot them.

## 1.3.0

- **Price estimates in writ tooltips** (requires [Auctionator](https://www.curseforge.com/wow/addons/auctionator)):
  - **Estimated price:** the Auction House price of the items the writ asks for, shown with coin icons. Prices
    more than 3 days old are marked with their age.
  - **Rep per gold:** how much reputation the writ gives for each gold spent. Base reputation is 75 for
    Journeyman, 125 for Expert and 200 for Artisan writs, before any reputation bonuses.
  - Prices come from your latest Auctionator scan. Both lines are left out when Auctionator isn't installed or
    has no price for the item.

## 1.2.0

- **Minimap button:**
  - Left-click opens the window; right-click plans a route.
  - The tooltip shows what's ready, what's in progress, the next route stop, and the time until the daily reset.
  - `/writs minimap` hides or shows the button. It's also available in the addon compartment.
- **Item tooltips:**
  - On a writ: whether it's done today, the item it needs (with how many you have), and where to deliver it.
  - On a crafted item that a writ asks for: which writs want it, and their status.
  - `/writs tooltips` turns them off or on.
- **Shopping tab** (or `/writs shopping`): the crafted items you're still missing for the writs you hold, with how
  many you need and where each writ goes. Shift-click an item to link it, for example into the Auction House
  search.
- **More turn-in locations:**
  - The delivery spot an accepted writ marks on your map is now remembered, so it stays known after the writ
    leaves your quest log, and shows up in routes from then on.
  - If Questie is installed, turn-ins it knows about are used automatically.
- **Share your locations:** `/writs export` shows the turn-in spots you've recorded that the addon doesn't ship
  with yet. Paste them into an issue at github.com/emsw0rth/craftmanshelper/issues to add them for everyone.
- **4 new turn-in locations** from players, including the first Artisan one (Gift of Arthas, Adon in Eastern
  Plaguelands). The addon now knows 80 of the 150 turn-ins.

## 1.1.0

- **Route planner:** the new **Route** tab (or `/writs route`) plans a delivery route for every writ you can hand
  in right now. That includes writs in your bags that you already have the item for.
  - Writs delivered to the same NPC are combined into one stop.
  - Each continent is planned separately, starting with the one you're on, and stops are ordered by the shortest
    path from where you're standing.
  - The waypoint arrow moves on to the next stop each time you deliver, and you can click any stop to go there
    instead.
  - Turn-in NPCs that won't deal with your faction are left out, and writs whose turn-in location isn't known yet
    are listed separately.
- **Waypoints:** click a writ to set a waypoint to its turn-in, or click a zone heading in My Writs for waypoints to
  every writ in that zone.
  - Uses TomTom when it's installed. Otherwise it falls back to the game's own map pin, which shows one stop at a
    time.
- New slash commands: `/writs route` and `/writs clear`.

## 1.0.0 (2026-11-12)

First release.

- **My Writs:** the writs in your quest log, grouped by continent (Kalimdor, then Eastern Kingdoms) and then by
  zone, A–Z. Each row shows whether it is ready to deliver, how many of the item you have, and the turn-in NPC.
- Optionally lists writs in your bags that haven't been started yet.
- **All Writs:** all 150 Craftsman's Writs, filterable by profession and level, showing which you've done today.
- Daily reset countdown.
- Tooltips with the turn-in NPC, zone and coordinates, the item you need, and any spare writs in your bank.
- Turn-in locations with coordinates for all 45 Journeyman writs and 31 of the 60 Expert writs (data from
  QuestieDB).
- Unknown turn-in locations are taken from the quest's map marker, and recorded every time you deliver a writ
  (`/writs learned`).
- Slash commands: `/writs`, `/writs all`, `/writs status`, `/writs learned`.
