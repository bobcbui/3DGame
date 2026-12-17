# Character asset provenance

The walk and run use marker data from the CMU Graphics Lab Motion Capture Database. The database was created with funding from NSF EIA-0196217. The game uses retargeted, phase-aligned loops with mirrored footfalls and adjustments for the playable sprint speed. [Walking, subject 07 trial 01](https://mocap.cs.cmu.edu/search.php?subjectnumber=7) · [Running, subject 09 trial 01](https://mocap.cs.cmu.edu/search.php?subjectnumber=9) · [CMU usage terms](https://mocap.cs.cmu.edu/)

The playable figures are project-modified versions of these pixiv VRoid Studio beta sample models. The shared character system uses their original skeletons and the project’s fitted wardrobe, shaders and facial controls.

- **Victoria Rubin / β Ver AvatarSample_4** — CC0 1.0. [Official terms](https://vroid.pixiv.help/hc/en-us/articles/360014900233), [source model](https://github.com/madjin/vrm-samples/blob/master/vroid/beta/Victoria_Rubin.vrm).
- **Sendagaya Shino** — CC0 1.0. [Official terms](https://vroid.pixiv.help/hc/en-us/articles/360013482714-Sendagaya-Shino), [source model](https://github.com/madjin/vrm-samples/blob/master/vroid/beta/Sendagaya_Shino.vrm).

The two original files retain the original embedded VRM metadata with `licenseName: CC0`. The binary VRM files are glTF 2.0 containers, included here with `.glb` extensions. Corresponding `*-source.json` files record their download URLs and metadata.

Rosewatch Adventurer is an in-project masculine sculpt derived from the CC0 Sendagaya Shino rig. The original graphite coat, trousers, boot uppers and layered hair are authored with Blender and fitted to the shared skeleton. The model retains the source expression metadata.

Project changes include hair refinement, character materials, facial controls, fitted wearable meshes and in-engine portraits. The toy playsets used for the game covers are authored separately in this project.

CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/

## Player VRoid presets

The four user-provided projects (model.vroid, model2.vroid, model3.vroid and model4.vroid) were exported locally with VRoid Studio 2.17.1. All four VRM 1.0 files identify **AvatarSample_E** and credit **pixiv VRoid Project**. Their export metadata specifies author-only, personal non-profit use, required credit, no redistribution and no modification. The CC0 descriptions above apply only to the older base models. Check permissions for the supplied projects before sharing a build.

The fifth hairstyle comes from the supplied 1.vrm (model name and author **1**). Five male hairstyles and the male face were exported locally from a new VRoid Studio 2.17.1 character, **Rosewatch** by **3DGame**. These exports also retain the restrictive metadata above. No VRM source files are needed at runtime.

The male build measurements were derived from male2, male1 and male3 in that order.

## Player clothing

The hoodie and jeans, collared shirt and chinos, and white tee with cropped pants come from local VRoid Studio 2.17.1 exports of **Rosewatch** by **3DGame**. The same export metadata applies. The mountain print, nautical trim, and two-piece swim design are drawn by the project shaders. The swim design uses each existing base mesh.

The original clothing exports include studio_hoodie.vrm, studio_shirt.vrm and male5.vrm.

## Player appearance choices

Each gender offers twenty hairstyles, ten body recipes, ten face outlines and ten eye choices. Hair uses five original Studio heads and fifteen combinations of imported Studio hair meshes per gender. Body presets combine two Studio skin sources per gender with project-rig proportions and fitted clothing. Face outlines are project-rig presets. Eye choices combine project-rig proportions with ten distinct Studio iris and eyeliner paintings, shared across genders. Color remains independently adjustable. These choices can be mixed and saved in the character editor. The VRM metadata and permission restrictions described above apply.

The alternate body exports are studio_body_f02.vrm and male2.vrm. The hair exports include studio_hair_01.vrm through studio_hair_21.vrm. The client ships prepared rigs and textures from content/rigs and content/textures/characters.
