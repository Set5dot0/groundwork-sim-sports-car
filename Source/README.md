# Orange Lambo campaign edition

Groundwork Simulator 0.1.4.8 on Windows x64 gains a €1,000,000 dealer listing named Orange Lambo. The shop uses its standard funds and delivery checks. Both game builds retain their own menus. This package contains the coupe model, store artwork, V10 sounds, and source for the native changes.

## Rebuild the native changes

Use Python 3.11 or newer, GCC 14.2 and GNU binutils 2.44 on x86-64 Linux or WSL. The campaign release uses the launcher’s shared dealer icons and Machine Transport modules. Use the composition source included with Groundwork Mod Launcher v0.2.32 to reproduce its native patches.

```sh
python3 -B /path/to/launcher/Composition/build_profile_deltas.py \
  --stock-exe "/path/to/stock/game.exe" \
  --selector-exe "/path/to/selector/game.exe" \
  --coupe "/path/to/extracted/coupe" \
  --profile coupe --output ./profiles
```

Supply the stock executable and the matching Menu Map Selector executable to reproduce both variants. Omit either input to build only the other variant. The builder checks the supplied executable and model hashes and records the reversible deltas in `profiles/coupe.json`. The installer uses these deltas in `Campaign_Patch_Data.json` alongside hashes for the bundled audio files and earlier campaign versions.

| Input | Reconstructed campaign executable SHA-256 |
| --- | --- |
| Stock 0.1.4.8 | `28ff849b9caeab215f397cc166f2b18e883a7046730f38cd52a1097a9a5d1be4` |
| Menu Map Selector on 0.1.4.8 | `ee00d68904fa3cd56cd2c61bed326f4cab7526967a8b797555ac5b0f804ccf2a` |

`coupe_showroom.c` contains the campaign purchase price and description. `coupe_delivery.c` creates an owned identity for each purchase. The geometry and suspension modules supply the four wheel contacts and suspension response. The audio modules suppress the coupe's pickup powertrain sounds and start the V10 helper when a local player drives the coupe. The game retries launching the helper if it fails to start or exits while the driver remains seated. The helper's audio files and source are included with the campaign kit.

`coupe_driver_seat.S` selects the native hidden state for the local coupe driver. `coupe_visuals.S` selects the coupe wheel meshes and omits the pickup hitch meshes. `coupe_suspension.S` sets the coupe-specific springs, damping, and compression limits. `coupe_road_powertrain.S` sets the forward acceleration, governor, service-brake torque, and longitudinal braking grip. The audio companion source is in `Audio/`.

The dealer pending ID uses the same formatter as the delivered coupe. `coupe_lights.S` positions the native headlights and rear lights at the model’s lenses. The light renderer caches the coupe’s layout under its own identity.


## Reproduce the v0.1.8 model

From the extracted ZIP root, start with `Orange_Road_Coupe_PU44.glb` from
the v0.1.7 download. Lower both seats by 75 mm before applying the darker
smoke tint to the windshield and side windows.

```sh
python3 Source/lower_seats.py /path/to/v0.1.7/Orange_Road_Coupe_PU44.glb /tmp/coupe-lowered.glb
python3 Source/strong_cabin_tint.py /tmp/coupe-lowered.glb /tmp/coupe-v0.1.8.glb
```

Use the resulting GLB as `--model` when rebuilding the native manifest.

## Reproduce the v0.1.12 model changes

From the extracted ZIP root, use the v0.1.11 model as input.

```sh
python3 Source/fix_lamps_calipers.py /path/to/v0.1.11/Orange_Road_Coupe_PU44.glb /tmp/coupe-v0.1.12.glb
```

This removes the always-on lamp emission and moves the four calipers from
the spinning wheels to the chassis at their authored neutral positions.
