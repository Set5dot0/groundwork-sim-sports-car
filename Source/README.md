# Orange Lambo campaign edition

Groundwork Simulator 0.1.4.8 on Windows x64 gains a €100,000 dealer listing named Orange Lambo. The shop uses its standard funds and delivery checks. Both game builds retain their own menus. This package contains the coupe model, store artwork, V10 sounds, and source for the native changes.

## Rebuild the native changes

Use Python 3.12 with Pillow, GCC 14.2 and GNU binutils 2.44 on x86-64 Linux or WSL. From the extracted Source folder, provide the original game.exe from your 0.1.4.8 installation and a new output directory.

```sh
python3 -B build.py \
  --original "/path/to/stock/game.exe" \
  --model ../Orange_Road_Coupe_PU44.glb \
  --dealer-card ../Orange_Road_Coupe_Store_Card.png \
  --work ./build
```

To also build the Menu Map Selector variant, add `--menu-selector "/path/to/selector/game.exe"` to the command. The builder checks each supplied executable against its known digest and assembles each variant directly against that input. Each variant contains three additional sections for the coupe. Assembling the stock version requires only the stock game, these two assets and the packaged source.

The native manifest is written to `build/Coupe_Native_Data.json`. Each variant folder contains `game-coupe-campaign.exe` and a symbol list. The native manifest contains the verified replace-and-insert data for the installer. The installer uses `Campaign_Patch_Data.json` with additional hashes for the companion files.

| Input | Reconstructed campaign executable SHA-256 |
| --- | --- |
| Stock 0.1.4.8 | `5fd1342dcd380e8e9af86520c710de524695da1b1beeafe26c31c693f8a512b4` |
| Menu Map Selector on 0.1.4.8 | `fc9fce5a95d8cc145fd4c3228df89741aa74846dbfe66711bd2c83a036b42218` |

`coupe_showroom.c` contains the campaign purchase price and description. `coupe_delivery.c` creates an owned identity for each purchase. The geometry and suspension modules supply the four wheel contacts and suspension response. The audio modules suppress the coupe's pickup powertrain sounds and start the V10 helper when a local player drives the coupe. The helper's audio files and source are included with the campaign kit.

`coupe_driver_seat.S` selects the native hidden state for the local coupe driver. `coupe_visuals.S` selects the coupe wheel meshes and omits the pickup hitch meshes. `coupe_suspension.S` sets the coupe-specific springs, damping, and compression limits. `coupe_road_powertrain.S` sets the forward acceleration and governor. The audio companion source is in `Audio/`.

The dealer pending ID uses the same formatter as the delivered coupe.


## Reproduce the v0.1.8 model

From the extracted ZIP root, start with `Orange_Road_Coupe_PU44.glb` from
the v0.1.7 download. Lower both seats by 75 mm before applying the darker
smoke tint to the windshield and side windows.

```sh
python3 Source/lower_seats.py /path/to/v0.1.7/Orange_Road_Coupe_PU44.glb /tmp/coupe-lowered.glb
python3 Source/strong_cabin_tint.py /tmp/coupe-lowered.glb /tmp/coupe-v0.1.8.glb
```

Use the resulting GLB as `--model` when rebuilding the native manifest.
