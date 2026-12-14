# Brainrot Pirates: Grand Heist

A pirate-themed, brainrot steal-and-collect Roblox game in a single server Script. The script builds the island, the ships, the Sea Lane and the UI, so you don't need to place any models.

## Setup (2 minutes)

1. Open Roblox Studio and create a new **Baseplate** place. Delete the `Baseplate` part.
2. In **ServerScriptService**, add a **Script** and paste in `BrainrotPirates.server.lua`.
3. Press **Play**.

To keep progress between sessions: publish the place, then turn on **Game Settings → Security → Enable Studio Access to API Services**. Until you do, the game still works but nothing is saved.
Set **Max Players to 8**, because there are 8 ships.

## How to play

- **Sea Lane**: brainrot pirates float down the blue lane. Press **E** to buy one with Berries.
- **Your ship**: each pirate stands on one of your 8 pedestals and earns Berries every second.
- **Steal**: on someone else's ship, hold **E** on a pirate and carry it back to your own deck. You move slower while carrying it.
- **Defend**: hit a thief with your **Slap Oar** to knock them back and send the pirate home. The red **Lock** button keeps intruders off your ship for 45 seconds.
- **Sell**: press **F** on one of your own pirates to sell it for half its price.
- There are 6 rarities, from Common to **Sea Emperor**. When a Mythic or Sea Emperor spawns, every player gets an alert.

Edit the `CONFIG`, `RARITIES` and `BRAINROTS` tables at the top of the script to tune prices, income, spawn rate and lock time.
