# Cloud Ranch

Raise fluffy cloud creatures on your own floating island. Catch baby clouds, keep them in pens so they make drizzle coins, merge twins to level them up, and keep your pens full when a storm rolls in, because storms can mutate clouds into Snowy, Charged or Rainbow forms.

This is the first playable version. Everything is built from code, so it runs in an empty place with no map.

## What's in this version

- 8 islands per server around a central hub, joined by bridges, so players can visit each other
- 8 cloud types across 4 rarities (Common, Uncommon, Rare, Legendary)
- Wild baby clouds that float over your island. Walk up and press **Catch**
- Up to 4 pens (3 bought with coins, 1 from a game pass), each upgradable from 4 to 8 clouds
- Drizzle coins every second from penned clouds, collected at your Drizzle Tank or with the Collect button
- Merging: two clouds of the same type and level become one cloud a level higher (up to level 5)
- A storm every 8 minutes (every 90 seconds in Studio) that can mutate penned clouds
- Offline earnings for up to 8 hours
- Sky Shop with eggs that restock every 5 minutes, with odds shown for every egg
- Gifting a cloud to another player in the same server
- A 30-second tutorial with a glowing beam that points the way
- 3 game passes (Extra Pen, 2x Drizzle, Auto Collect)
- Developer products: 3 coin packs that scale with your income, a Storm Egg Bundle, a Golden Egg and the Storm Charm
- A rewarded video ad: watch an ad for a free Storm Charm, up to 3 a day
- Aurora Weekend every Saturday and Sunday (UTC): stronger storms and the rare Aurora mutation (8x income)
- Every paid item shows "coming soon" until you add its ID
- Saving with DataStores

Not in this version yet: trading, leaderboards across servers, sounds and music. Those are good next steps once the basics feel fun.

---

## Part 1: Play it in 5 minutes (no coding tools needed)

1. **Install Roblox Studio.** Go to [create.roblox.com](https://create.roblox.com), sign in with your Roblox account, and click **Start Creating** to download Studio. It's free.
2. **Open the game.** Unzip the download, then double-click `CloudRanch.rbxlx`. Or open Studio and choose **File > Open from File** and pick `CloudRanch.rbxlx`.
3. **Press Play** (the ▶ button on the Home tab, or F5). You appear on the hub and are moved to your own island a moment later.
4. **Try the loop:** follow the yellow beam to the baby cloud and press **E** (or tap Catch on a phone). Then press **Collect** at the top. Open **Shop**, **Pens** and **Clouds** at the bottom.
5. **Press Stop** (■) when you're done.

**If something looks broken,** open **View > Output** in Studio. Red lines are errors. Copy them and send them to Claude, and Claude can fix the code.

### Turn on saving

Saving only works for a game that is published, and Studio needs permission to use it:

1. **File > Publish to Roblox**, give it a name, and click **Create**. It stays private until you choose to make it public.
2. On the Home tab click **Game Settings > Security**, turn on **Enable Studio Access to API Services**, and click **Save**.
3. Press Play again. The red "Saving is off" message should be gone.

### Test with friends in Studio

On the **Test** tab, set Clients to 2 and click **Start**. Two players open, so you can try gifting and visiting islands.

### Phone check

On the **Test** tab, click **Device** and pick a phone to see how the buttons fit on a small screen.

---

## Part 2: Set up Rojo (so Claude can keep changing the code)

Rojo copies the code files in `src/` into Studio while you work. Claude edits the files, and Studio updates by itself. You only need to do this setup once.

These steps are for a Mac. On Windows, use PowerShell and the Windows instructions on the Rokit page.

1. **Install Rokit** (a tool installer). Open the **Terminal** app and paste:
   ```bash
   curl -sSf https://raw.githubusercontent.com/rojo-rbx/rokit/main/scripts/install.sh | bash
   ```
   Then close Terminal and open it again.
2. **Install Rojo.** In Terminal, go to this folder and install the tools it lists. For example, if the folder is in Downloads:
   ```bash
   cd ~/Downloads/cloud-ranch
   rokit install
   ```
   If it asks whether to trust `rojo-rbx/rojo`, say yes.
3. **Install the Rojo plugin for Studio:**
   ```bash
   rojo plugin install
   ```
   Then quit and reopen Studio.
4. **Start syncing.** In Terminal, in this folder:
   ```bash
   rojo serve
   ```
   Leave that Terminal window open. In Studio, open your Cloud Ranch place, go to the **Plugins** tab, click **Rojo**, then **Connect**.

Now any change to the files in `src/` shows up in Studio right away.

**Two rules while Rojo is connected:**
- Change code in the files, not in Studio's script editor (Rojo would overwrite those edits).
- Build and decorate the map in Studio as normal. Rojo only touches the three script folders, never your Workspace. Save the place with Cmd+S.

---

## Part 3: Make money settings real

1. Open the [Creator Dashboard](https://create.roblox.com/dashboard/creations), pick Cloud Ranch, and go to **Monetization**.
2. Under **Passes**, create these and copy each ID into `Config.GamePasses` in `src/shared/Config.luau`:

   | Pass | Suggested price |
   | --- | --- |
   | Extra Pen | 99 Robux |
   | 2x Drizzle | 199 Robux |
   | Auto Collect | 149 Robux |

3. Under **Developer Products**, create these and copy each ID into `Config.DevProducts`:

   | Product | Suggested price |
   | --- | --- |
   | Pouch of Drizzle (CoinsSmall) | 29 Robux |
   | Bucket of Drizzle (CoinsMedium) | 99 Robux |
   | Cloudburst (CoinsLarge) | 499 Robux |
   | Storm Egg Bundle | 149 Robux |
   | Golden Egg | 199 Robux |
   | Storm Charm | 25 Robux |
   | Free Storm Charm (AdStormCharm) | any price; players get it free by watching an ad |

4. **Rewarded ads:** in the Creator Dashboard, turn on rewarded video ads for the experience under Monetization. Ads only appear in the live game for eligible players, never in Studio.
5. Turn on **regional pricing** for passes and products if offered. It helps sales in lower-income countries.

Purchases you make in Studio are test purchases and never cost real Robux. To try passes without buying them, set `Config.StudioGiveAllPasses = true`.

## Part 4: Go live

1. In the Creator Dashboard, fill in the **maturity questionnaire**, add a description, an icon and a few thumbnails (screenshots from the game with big bold text work well).
2. Under **Settings**, set the experience to **Public**.
3. Watch **Analytics** for day-1 retention and session length. The plan: if next-day retention is clearly above 10% and sessions average 15 minutes or more after 2 weeks, keep going with weekly updates.

---

## Sounds

Music and sound effects live in `src/client/Sounds.luau`. All of them come from Roblox's Creator Store and are licensed for Roblox games: music courtesy of APM Music, effects by Pro Sound Effects. To swap one, find a sound in the Creator Store (Audio), copy the number from its link and replace the ID. Players can turn the music off with the 🎵 button.

## Where things are

| File | What it does |
| --- | --- |
| `src/shared/Config.luau` | **Every number in the game**: prices, odds, income, storm timing, pass IDs. Start here to rebalance. |
| `src/shared/Util.luau` | Small helpers (income maths, number formatting, shop rolls) |
| `src/server/init.server.luau` | Starts everything |
| `src/server/Ranch.luau` | The game rules: catching, pens, merging, shop, gifts, storms, tutorial |
| `src/server/World.luau` | Builds the islands, pens and cloud creatures from parts |
| `src/server/DataService.luau` | Saving and loading |
| `src/server/Weather.luau` | The storm timer |
| `src/server/Monetization.luau` | Game passes and developer products |
| `src/client/init.client.luau` | The buttons and panels on screen |
| `src/client/Effects.luau` | Bobbing clouds, rainbow colours, storm visuals, tutorial beam |
| `CloudRanch.rbxlx` | A ready-made place file with all the code in it, for Part 1 |

Note: `CloudRanch.rbxlx` is a snapshot. Once you use Rojo, the files in `src/` are the real version.
