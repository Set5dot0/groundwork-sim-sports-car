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
| Stock 0.1.4.8 | `6190e1cb7e5cda3050d0dc2cac8db75e2bb5ac4a6d04df4dcbe06e42ea2976c3` |
| Menu Map Selector on 0.1.4.8 | `06468a1e3e9e4a292dbc0afc3767c907f3eabed4ddbf278798e1e92c36451bef` |

`coupe_showroom.c` contains the campaign purchase price and description. `coupe_delivery.c` creates an owned identity for each purchase. The geometry and suspension modules supply the four wheel contacts and suspension response. The audio modules suppress the coupe's pickup powertrain sounds and start the V10 helper when a local player drives the coupe. The helper's audio files and source are included with the campaign kit.
