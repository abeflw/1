# Brainrot Pirates: Grand Heist

A pirate-themed, brainrot steal-and-collect Roblox game. One server Script builds everything at runtime: the island, 8 pirate ships, the Sea Lane, the Pirate Market, the brainrot pirate characters, the HUD, sound and visual effects, and saving.

## Setup

**Easiest:** open `BrainrotPirates.rbxlx` in Roblox Studio and press **Play**.

**Or by hand:** create a new place, add a **Script** to **ServerScriptService**, paste in `BrainrotPirates.server.lua`, and press Play.

Before you publish:
- **Saving:** publish the place, then turn on **Game Settings → Security → Enable Studio Access to API Services**. Until then the game runs, but nothing is saved.
- **Max Players:** set it to **8**, one per ship.
- **Robux items (optional):** create Developer Products in Creator Hub, then put their ids in the `robux` field of the `SHOP` table. Items with `robux = 0` can only be bought with Berries.

## How to play

| | |
|---|---|
| **Sea Lane** | Brainrot pirates float down the lane. Press **E** to buy one with Berries. |
| **Your ship** | You get 8 pedestals. Each pirate earns Berries every second, shown in the HUD and as floating "+$" text. |
| **Steal** | Hold **E** on a rival's pirate, then carry it back to your deck. While you carry it you're slower and glow red. |
| **Defend** | Click with your **Slap Oar** to knock a thief back. They drop the pirate and it goes home. If a thief dies, the pirate also goes home. |
| **Lock** | The red pad raises a force-field shield for 45s. Intruders are pushed off, and no one can steal while it's up. |
| **Upgrades** (pads on your ship) | **Sea Legs**: +2 run speed per level. **Golden Treasury**: +25% Berries per level. **Iron Hull**: +10s lock time per level. Upgrades are saved and kept through rebirths. |
| **Pirate Market** (east end of the lane) | **Speed Rum**: +10 speed for 3 minutes. **Double Doubloons**: 2× Berries for 3 minutes. **Wooden, Golden and Cursed Chests**: open into a random pirate, and pricier chests have better odds. The Cursed Chest has a 1% chance at a Sea Emperor. |
| **Sell** | Press **F** on one of your own pirates to sell it for half its price. |
| **Rebirth** | The purple pad resets your Berries and pirates. Each rebirth gives +0.5× income permanently. |

There are 15 pirates across 6 rarities, from Common to **Sea Emperor**. Every player gets an alert and a sound when a Mythic or Sea Emperor spawns, and when someone unboxes a Legendary or better.

## Tuning

Everything is in tables at the top of the script: `CONFIG` (speeds, timers, costs), `RARITIES` (spawn weights), `BRAINROTS` (price, income, look), `UPGRADES`, `SHOP` and `SOUNDS`. The sounds use the clips that ship with every Roblox client, so they always load. Swap in Creator Store sounds (`rbxassetid://...`) for a richer mix.

After editing the script, run `python3 build_place.py` to rebuild the `.rbxlx` file.

## Testing

`test/run.sh` runs the real server script against a small fake Roblox runtime (`test/mock.luau`). It plays through joining, buying, stealing, slapping, claiming, locking, selling, upgrades, the shop, chests, rebirth, saving and loading (including a tampered save and a failed load), and a full server. You need the [`luau` CLI](https://github.com/luau-lang/luau/releases).

The mock doesn't check physics or visuals, so before you publish, do a 2-player test in Studio (**Test → Clients and Servers → 2 Players**).
