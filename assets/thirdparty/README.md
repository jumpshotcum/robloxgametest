# Third-party assets (all CC0 1.0 Public Domain)

Only the files actually used by `tools/blender/build_world.py` are vendored here, each pack with its
original `License.txt`. Downloaded 2026-12-03 from the official CC0 releases on OpenGameArt
(the same packs Kenney/Quaternius publish on their own sites). Attribution is not required by CC0;
we credit the authors anyway in the game credits.

| Folder | Pack (version) | Author | Source page | Zip SHA-256 |
|---|---|---|---|---|
| `kenney_pirate_kit/` | Pirate Kit 2.1 | Kenney (kenney.nl) | https://opengameart.org/content/pirate-kit | `667ed2caf92954ddb98f7b7cede831fe99ab75063c26b25e23d32715bee9c943` |
| `kenney_watercraft_kit/` | Watercraft Pack 2.0 | Kenney (kenney.nl) | https://opengameart.org/content/watercraft-kit | `149e303de27b7eeb7b6b6ae3471649175b6ff6ad8b8e4afc8fc4b47a6e2940bb` |
| `kenney_nature_kit/` | Nature Kit 2.1 | Kenney (kenney.nl) | https://opengameart.org/content/nature-kit | `fa7974a0d342bfe63c38664ba9f8ec1a4aab8ea25f099bdc56870e33588c4d9d` |
| `quaternius_stylized_nature_megakit/` | Stylized Nature MegaKit (Standard, free) | Quaternius | https://opengameart.org/content/stylized-nature-megakit | `298f6732b872e4cf7b30e6e7abf9641c7f6dc6b326df37ac089533ed7e3d58c9` |
| `kenney_fantasy_town_kit/` | Fantasy Town Kit 2.0 (all GLB modules) | Kenney (kenney.nl) | https://opengameart.org/content/fantasy-town-kit | `1a7530c09f4d2fa2cdee259876f089334f8b1f27fa86a0c4f54ef86cdd8676ef` |
| `quaternius_animated_fish/` | Animated Fish Pack | Quaternius | https://opengameart.org/content/animated-fish | `c56a4bf3468e900ed9d881037334152dc203f93b656373347c8a7fc3dedb1855` |

Rules
- Add a pack only if its license is CC0 (or another license recorded in `docs/DECISIONS.md` first).
- Keep the original `License.txt`; never rename authors' files in a way that hides their origin.
- The Shark/Whale models of the fish pack are intentionally NOT used: Dreadjaw and other monsters stay original.
- Every model placed in the world is listed with its pack in `assets/manifest/thirdparty_usage.json`.
