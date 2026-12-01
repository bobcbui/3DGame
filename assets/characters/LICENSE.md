# Character asset provenance

The walk and run use marker data from the CMU Graphics Lab Motion Capture Database. The database was created with funding from NSF EIA-0196217. The game uses retargeted, phase-aligned loops with mirrored footfalls and adjustments for the playable sprint speed. [Walking, subject 07 trial 01](https://mocap.cs.cmu.edu/search.php?subjectnumber=7) · [Running, subject 09 trial 01](https://mocap.cs.cmu.edu/search.php?subjectnumber=9) · [CMU usage terms](https://mocap.cs.cmu.edu/)

The project includes modified renders and runtime derivatives of the following VRoid Studio beta sample models by pixiv:

- **Victoria Rubin / β Ver AvatarSample_4** — CC0 1.0. [Official terms](https://vroid.pixiv.help/hc/en-us/articles/360014900233), [source model](https://github.com/madjin/vrm-samples/blob/master/vroid/beta/Victoria_Rubin.vrm).
- **Sendagaya Shino** — CC0 1.0. [Official terms](https://vroid.pixiv.help/hc/en-us/articles/360013482714-Sendagaya-Shino), [source model](https://github.com/madjin/vrm-samples/blob/master/vroid/beta/Sendagaya_Shino.vrm).

Both files retain the original embedded VRM metadata with `licenseName: CC0`. The binary VRM files are glTF 2.0 containers, included here with `.glb` extensions for native Godot import. Corresponding `*-source.json` files record their download URLs and metadata.

Local changes: custom Godot toon materials and outlines; texture recoloring; procedural face and hair deformation; idle/walk pose animation; rendered preset portraits. No Genshin Impact models, textures, branding, audio or game files are included.

CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/
