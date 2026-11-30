# Orange Lambo for Groundwork Simulator

Buy a badge-free orange V10 coupe in the normal single-player campaign. It has fitted body collision, coupe-specific suspension and wheel geometry, and V10 audio that starts when you get in.

![Orange Lambo dealer preview](Orange_Road_Coupe_Store_Card.png)

## Campaign edition

[Download the Windows installer ZIP](https://github.com/Set5dot0/groundwork-sim-sports-car/releases)

1. Close Groundwork Simulator and extract the ZIP.
2. Run **Install_Coupe.cmd** and select `game.exe` in the game's Steam installation. Open **Manage → Browse local files** in Steam to find it.
3. Click **Play** in Steam and load your normal single-player campaign.
4. With **€100,000** and an open delivery bay, buy **Orange Lambo** under **Machine Dealer → Machines & Equipment**.

For an existing standalone 0.1.4.7 install, run `Remove_Coupe.cmd` from this ZIP before installing on 0.1.4.8. It clears the earlier mod files and preserves an executable already updated by Steam.

The v0.1.2 campaign installer supports the **Windows x64 edition of Groundwork Simulator 0.1.4.8**, including its matching Menu Map Selector build. Use **Remove_Coupe.cmd** from the same extracted ZIP to restore the supported original executable. Steam updates can replace the modded executable.

## Proving Ground edition

[Download the Proving Ground test ZIP](https://raw.githubusercontent.com/Set5dot0/groundwork-sim-sports-car/main/downloads/Orange_Road_Coupe_Integrated_Test.zip)

The test edition creates a separate game copy. It includes a preplaced coupe, a **€100** dealer listing and a marked test hump for comparing ride and sound against the stock pickup. Use **Set_Up_and_Play.cmd** from that ZIP.

## Source and verification

The [Source folder](Source/) contains the native build code, vehicle registration, dealer integration, collision, suspension and the V10 companion source. The checkout also contains the rigged model, dealer image, audio samples and Windows installer scripts. Packaged campaign builds are listed under [Releases](https://github.com/Set5dot0/groundwork-sim-sports-car/releases).

Offline checks verified the exact stock and map selector patches, their reverse transforms, the 0.1.4.8 player collision hook, and the embedded model and store artwork. A Windows gameplay test is still pending.

## Model credits

The exterior is adapted from **Lamborghini Gallardo 2010** by **Artem Pismarev (Artem P)** under **CC BY 4.0**. Modifications include removing badges, refining the bodywork, repainting, rescaling, cockpit and engine bay work, wheel changes, rigging and vertex color baking. The V10 audio was synthesized for this mod. [Original model](https://sketchfab.com/3d-models/lamborghini-gallardo-2010-ff0eb2242d0e42eb8b7034b4db639e56) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) · [Credits](CREDITS.txt)
