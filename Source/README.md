# Orange Lambo campaign edition

Groundwork Simulator 0.1.4.8 on Windows x64 gains a €100,000 dealer listing named Orange Lambo. The shop uses its standard funds and delivery checks. Both game builds retain their own menus. This package contains the coupe model, store artwork, V10 sounds, and source for the native changes.

## Rebuild the native changes

Use Python 3.11 or newer, GCC 14.2 and GNU binutils 2.44 on x86-64 Linux or WSL. The campaign release uses the launcher’s shared dealer icons and Machine Transport modules. Use the composition source from Groundwork Mod Launcher v0.2.29 to reproduce its native patches. [Launcher composition source](https://github.com/Set5dot0/groundwork-mod-loader/tree/v0.2.29/Composition)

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
| Stock 0.1.4.8 | `19a1f01e041e7b8cc31ff2102f4fd8ef3e7812fd5c97b6b53ca18aa040c52baf` |
| Menu Map Selector on 0.1.4.8 | `12398efdee82685c5067203fe2bd1ec0302fb0e41b46fba06df0822c5a27b30c` |

`coupe_showroom.c` contains the campaign purchase price and description. `coupe_delivery.c` creates an owned identity for each purchase. The geometry and suspension modules supply the four wheel contacts and suspension response. The audio modules suppress the coupe's pickup powertrain sounds and start the V10 helper when a local player drives the coupe. The helper's audio files and source are included with the campaign kit.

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
