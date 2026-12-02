# Orange Lambo for Groundwork Simulator

Buy a badge-free orange V10 coupe in the normal single-player campaign. It has fitted body collision, coupe-specific suspension and wheel geometry, and V10 audio that starts when you get in.

![Orange Lambo dealer preview](Orange_Road_Coupe_Store_Card.png)

## Campaign edition

[Download Orange Lambo v0.1.27](https://github.com/Set5dot0/groundwork-sim-sports-car/releases/download/v0.1.27/Orange_Lambo_Campaign_v0.1.27.zip) · [Release notes](https://github.com/Set5dot0/groundwork-sim-sports-car/releases/tag/v0.1.27)

1. Close Groundwork Simulator and extract the ZIP.
2. Run **Install_Coupe.cmd** and select `game.exe` in the game's Steam installation. Open **Manage → Browse local files** in Steam to find it.
3. Click **Play** in Steam and load your normal single-player campaign.
4. With **€1,000,000** and an open delivery bay, buy **Orange Lambo** under **Machine Dealer → Machines & Equipment**.

The v0.1.27 campaign installer supports the **Windows x64 edition of Groundwork Simulator 0.1.4.8**, including its matching Menu Map Selector build. Run the new installer to update a v0.1.23 standalone installation. To update v0.1.8, v0.1.8-r1, v0.1.9, v0.1.10, v0.1.11, v0.1.12, v0.1.13, v0.1.14, v0.1.15, v0.1.16, or v0.1.17, run `Remove_Coupe.cmd` from this ZIP first. For earlier standalone editions, use the matching removal command. A launcher-managed installation should be restored using **Play Vanilla** before installing this test build. Use **Remove_Coupe.cmd** from the same extracted ZIP to restore the supported original executable. When the current Mod Launcher manages the car, the remover clears the standalone install record and keeps the launcher’s active audio. Steam updates can replace the modded executable.

## Proving Ground edition

[Download the Proving Ground test ZIP](https://raw.githubusercontent.com/Set5dot0/groundwork-sim-sports-car/main/downloads/Orange_Road_Coupe_Integrated_Test.zip)

The test edition creates a separate game copy. It includes a preplaced coupe, a **€100** dealer listing and a marked test hump for comparing ride and sound against the stock pickup. Use **Set_Up_and_Play.cmd** from that ZIP.

## Source and verification

The [Source folder](Source/) contains the native build code, vehicle registration, dealer integration, collision, suspension and the V10 companion source. The checkout also contains the rigged model, dealer image, audio samples and Windows installer scripts. Packaged campaign builds are listed under [Releases](https://github.com/Set5dot0/groundwork-sim-sports-car/releases).

The coupe uses opaque grille and intake materials, hides the local seated worker model and the pickup hitch, and uses fitted wheel meshes on its native rotating pivots. Firmer springs, more damping and earlier bump-stop support reduce bounce while retaining the existing wheel travel limits. The windshield and side windows have a stronger smoke tint. Both seats sit 75 mm lower in the cabin. The native lights line up with the model's lamp housings and follow the game's light controls. All four calipers follow suspension travel while the rotors spin. The front calipers also follow steering. The service brakes apply one-third more torque and allow more longitudinal tire grip while braking, targeting about 25% less stopping time from the same speed. The forward speed limit is 120 km/h (about 75 mph). The V10 companion synthesizes a continuous engine tone that responds to throttle and speed. The game retries launching the audio helper while you are seated. The dealer lists the simulation’s 1,950 kg empty weight. The Machine Dealer now closes each purchase using the delivered coupe's ID. Offline checks verified patch reconstruction and removal for both supported game builds. In-game braking measurements are pending.

Machine Transport uses the coupe’s own name and model. [Machine Transport source](https://github.com/Set5dot0/groundwork-mod-loader/tree/v0.2.53/Composition/Transport).

## Model credits

The exterior is adapted from **Lamborghini Gallardo 2010** by **Artem Pismarev (Artem P)** under **CC BY 4.0**. Modifications include removing badges, refining the bodywork, repainting, rescaling, cockpit and engine bay work, wheel changes, rigging and vertex color baking. The V10 audio was synthesized for this mod. [Original model](https://sketchfab.com/3d-models/lamborghini-gallardo-2010-ff0eb2242d0e42eb8b7034b4db639e56) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) · [Credits](CREDITS.txt)

## Asset use

You may install and play using SetAName’s original mod assets. Get written permission before reuploading or reusing them. Third-party material follows its existing licenses. [Asset license](ASSET_LICENSE.txt)

The Machine Dealer shows the mod’s name and high-resolution thumbnail.

Aim at the car and press E at the Enter Lambo prompt. The refueling prompt calls the car Lambo. The front and rear spring rates are 10% higher than in v0.1.14.

Exhaust smoke starts at the model’s exhaust outlets.

The front calipers follow the front wheels through steering and suspension travel while the rotors spin.

Sell purchased units from their Machine Dealer listing to receive the standard resale offer.

Rear preload targets about 20 mm more ride height at rest. Front and rear spring rates are 15% higher than in the previous version.
