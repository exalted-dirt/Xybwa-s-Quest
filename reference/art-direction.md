# Art-direction benchmark

Source of truth for what Xybwa's Quest looks like, measured from the Game Maker 7 build.
Any engine candidate is judged by whether it can reproduce **this frame**, not by its defaults.

Claims marked **[UNVERIFIED]** are inferences about the project's internals rather than
measurements. Each one points to a check in **Open checks** that settles it. Nothing should be
treated as a spec until it is either measured here or confirmed by one of those checks.

Three further markers track provenance wherever something is not a measurement:
**[AUTHOR-REPORTED]** — stated by the project's author; **[ASSUMPTION]** — mine, unconfirmed;
**[PROPOSED]** — a suggestion offered, not a decision taken.

## Provenance

| | |
|---|---|
| Original | `C:\Users\Owner\OneDrive\Documents\screenshot100.bmp` (the active desktop wallpaper) |
| Copy | `reference/desktop.png` — lossless conversion, 32bpp BMP → PNG |
| Frame | 1280 × 720, title screen ("XYBWA'S QUEST — NEW ADVENTURE"), doors CONTINUE / ARCADE |
| Measured with | `.gmkwork/analyze_bmp.pl` (palette, grid, luminance), `.gmkwork/resize.ps1` (crops) |

**Author clarification (2026-11-17):** the terrain technique described below is reported by the
project's author, not inferred from the image. Treat it as first-hand where it appears.

Crops used for the spatial measurements, kept as working files:

```
.gmkwork/crop_char.png   180×160 at 4×,   character detail
.gmkwork/crop_env.jpg    500×380 at 2×,   door, fence, ground, foliage
```

Gameplay reuses this look; what changes is the framing. The **Camera envelope** below is part
of the benchmark, not an implementation detail. A second reference frame captured from play is
still worth adding when one exists, to confirm the default framing in situ.

## Measured facts

### Display

* **1280 × 720, rendered 1:1.** No integer upscale grid: block-uniformity is 100% only at
  n=1 and falls to 33% at n=2, and colour changes align to even columns at 50.5% — the
  random baseline. The frame is native resolution, so any chunky look comes from the art
  inside the frame, not from scaling a low-resolution surface.

### Palette

* **182,409 unique colours** across 921,600 pixels (19.8%). Covering 90% of pixels takes
  **90,249 colours**. There is **no limited palette** — this is continuous-tone rendering,
  not quantised pixel art.
* Most common: black 2.51%, then the logo yellows `#fcf62b` 1.46%, `#f8b229` 0.70%,
  `#fbd12d` 0.65%, `#eb921e` 0.38%, `#f87322` 0.26%.
* Foliage is a tight family of very dark greens: `#082010`, `#071c0e`, `#092412`, `#06180c`,
  `#0a2814` — five nearly-identical darks, ~1.4% combined.
* Wood: `#644a34` and neighbours.

**Mechanism (author-reported).** The colour is neither dithered nor palettised. Each vertex
carries a **colour map**, and polygons are filled with **grayscale textures** — so hue comes
entirely from interpolating vertex colours, and a grey texel encodes texture detail only. There
is no palette to match and no dither pattern to reproduce. An engine that cannot do per-vertex
colour on textured faces cannot reproduce this look at any palette size.

Two further author-reported constraints:

* The terrain is **three separate models**, and low-alpha vertices fade each mesh's edges out so
  one model blends into the next. This is why the ground shows no seams, not seamless texturing.
* **Each model uses exactly one texture.** The three-model split is what buys three textures;
  model count and texture count are the same number.

Unresolved: the visible dot/noise pattern in the grass and foliage is most likely in the grayscale
textures themselves, but that has not been confirmed — see **Check C**.

### Luminance

* 68% of pixels sit in the darkest quarter of the range (bins 0–4).
* A bright accent spike at the top end (bin 14, 1.7%) — the logo and the lit ground pool.
* Net: **dark, moody frame with a warm pool of light and a near-black vignette at the edges.**

### Scale (screen pixels at 720p)

Measured from the 4× and 2× crops; perspective projection means world units do **not** map to
a fixed pixel size, so all figures are in screen pixels at a specific depth.

| Element | Size | Relative |
|---|---|---|
| Character (hair top → boot sole) | **≈103 px** | 14.3% of screen height |
| Door (the CONTINUE door) | **≈120 × 145 px** | 1.41× character height |
| Fence post spacing | **≈220 px** | 2.1× character height |
| Flower bush | ≈100 × 60 px | about half the character's height |

* **No visible ground tiling.** The surface reads as continuous because the three terrain
  models fade into one another with low-alpha edge vertices; no tile seams appear at this
  distance. The only modular repetition is the fence and the scattered bushes.

Implication: the world does not read as tiles in this frame. "Tile scale" is not exposed, so
the character is the reliable scale reference — design against **character height**, not tiles.

## Era limits, and which ones still bind

GM6/GM7 guidance was written for early-2000s PCs: 640×480 surfaces, small texture budgets,
CPU-side drawing, and a strong preference for models over point-by-point primitives. Most of that
does not constrain a modern target, and the author's shipped work already exceeds those limits —
forests of multi-part trees with per-part scale and wind animation.

* **No longer binding: performance.** Draw counts, texture memory, frame budget. Modern hardware
  absorbs the densities this game wants, which is why GM's documentation recommends models over
  primitives in the first place.
* **Still binding: anything that defines the look.** Resolution and 1:1 pixel rendering, texel
  density, the per-vertex colour technique, the single-texture part kit, the low-poly read. These
  bind because changing them changes the picture, not because the machine is slow.

The distinction matters when reading the engine's own docs: take their advice on *technique*, 
ignore their advice on *limits*.

## Style rules extracted

1. **Vertex-coloured grayscale texturing.** One texture per model, greyscale, coloured per
   vertex; mesh edges faded with low-alpha vertices so models blend together.
2. **Warm key light, cold edges.** A warm pool on the ground and lit faces; frame corners fall
   to near-black. Resolved (author): the scene is lit by **directional lights only**, which cannot
   produce a local pool or a vignette. Every *spatial* variation in colour is therefore painted
   into the **vertex colour map**. The shading term is dynamic; the character of the frame is art.
3. **Sprites are pre-rendered 3D with dark outlines** and a soft contact shadow. The character
   is a rendered Anim8or figure, not hand-drawn pixel art.
4. **2.5D composite.** Architecturally it is 3D geometry (doors show a side face, trees are
   cones) with 2D sprites drawn as a **screen-space overlay on top of the projection**, not as
   billboards placed inside the 3D scene.
5. **Arcade lettering.** Bitmap display type with a red fill and black outline.

## Camera envelope

Gameplay uses the same look as the title screen. Four framing behaviours vary around it.

| Behaviour | Trigger | Constraint |
|---|---|---|
| **Contextual zoom** | open town pulls back; tight cave pushes in | one continuous range, no visible pop between zones |
| **Angle rise** | trees or walls obscure the character | lift to look over the obstruction, then settle back |
| **Look-ahead** | always, biased into the facing direction | frame the scenery ahead of the player, not just the player |
| **Action punch** | attacks and other scripted beats | fast transient zoom in and back; eased and short |

Derived requirements:

* **Asset resolution is set by the closest framing, not the default.** At ≈103 px character
  height in the default view, a 1.5× punch-in demands ≈155 px sprites — on *every* animation,
  because any of them may be punched.
* **Texel magnification ceiling.** Detail is carried by grayscale textures, so zooming in
  magnifies texels directly. Fix the maximum zoom-in before authoring them; it sets their minimum
  resolution and therefore the art budget. And because a model holds only one texture, more
  terrain detail means **more models**, not a bigger texture — a hard ceiling on world detail per
  mesh budget.
* **Angle rise costs sprites, but not for the billboard reason.** Because the sprites are a 2D
  overlay, raising the camera does not rotate them — the leaning-card artefact does not occur.
  What occurs is **viewpoint divergence**: the world's projection steepens while the sprite keeps
  showing the elevation it was rendered from. Small rises are invisible; large ones make the
  figure read as pasted onto the ground behind it. Fixing that means rendering additional sprite
  sets per camera elevation (yaw × pitch), which is the actual cost and the real reason
  "sparingly" is correct. A 3D character is one asset for all pitches.
* **[UNVERIFIED] An overlay draws over geometry, so it may have no depth test.** If the sprites
  are composited after the 3D pass, nothing in the scene can occlude them — which would explain
  why obstruction is handled as a camera behaviour rather than as a rendering one. That is an
  inference from the compositing arrangement, not an observed behaviour. **Check A** settles it.
* **Camera zoom does not zoom the sprite by itself.** In an overlay, world scale and sprite scale
  are independent, so the sprite draw has to be scaled in lockstep with the projection or the
  character will change size relative to the world. That turns the punch-in's pixel demand into
  a hard number: the sprite is drawn at default × punch factor.
* **Punch-in magnifies sprites and is free for models.** Resolution-independent geometry has no
  ceiling; a sprite has its source pixels and nothing more.
* **Dolly versus FOV.** A dolly moves the camera and can clip geometry; an FOV punch cannot.
  Impact flourishes should usually be FOV; "look over there" moves should be dolly.
* **Reduce-motion option.** Rapid zooms are a known comfort problem. The toggle is cheap while
  the camera is being written and awkward to retrofit once every action assumes its punch.

Consequence for engine choice: angle rise and action punch both reward **transformed 3D
characters** and penalise **2D overlay sprites**. That is an asset-model decision, and it outranks
most of the engine feature comparisons in this project's history.

## Obstruction handling

Tall trees are the main occluder. The camera looks north and down, so anything north of a trunk
lands behind it on screen. Three approaches, none chosen.

**[AUTHOR-REPORTED] Alpha fade — tried, disliked.** Fading the obscuring tree was done early in the
project's 3D experiments and works. It is the standard trope in 3D sprite games, including current
ones, but the author does not like the look. Recorded as a fallback, not a plan.

**[AUTHOR-REPORTED] Extended bounding box to the north — proposed, never written.** Extend a tall
tree's box a considerable distance north so the player cannot stand in the tree's occlusion shadow.
The tree still obscures the *background* — which is correct scenery, not a defect — but the player
can no longer be the thing hidden.

Read as the collision box, this converts a strip of ground north of each tall tree into unwalkable
space. Three conditions follow, worth settling before adopting it:

* It assumes a fixed camera azimuth. If the camera swings, "north" stops being the occluded
  direction and the box protrudes into normal play space instead.
* It resolves occlusion for the **player only**. An enemy or pickup standing in the same strip stays
  hidden unless it is barred from that ground too.
* Its price is invisible walls — a dead zone north of every tall tree, felt exactly when the player
  tries to walk through one.

**[AUTHOR-REPORTED] Boundary filler — proposed.** Trees on the southern boundary leave an obvious
empty strip north of themselves once the box bars it. The idea is to have each tree place a smaller
boundary object or two north of itself to cover that space, with smaller trees preferred because
they do not obscure the view.

This is what removes the box route's weakest cost: the invisible wall becomes a visible hedge, and
"you cannot walk here" reads as scenery rather than as a defect. Two structural conditions keep it
sound:

* **The filler must be short enough to need no box of its own.** Otherwise each filler spawns its
  own fillers and the recursion never terminates. The practical ceiling is the height at which a
  character standing behind the object still reads — head and shoulders clear of it.
* **Box depth and filler depth should come from one number.** The bar only needs to cover the
  occluded strip — from about (H−r)/tanθ − r north of the trunk to (H+r)/tanθ + r, where H is
  canopy height, r its radius and θ the camera's downward angle. The filler only needs to cover
  the bar. Deriving both from H and r keeps them in agreement; extending either one further buys
  nothing but dead ground.

A side benefit: the same planting hides the world edge behind the boundary trees, so the player is
stopped before the map visibly runs out.

**Camera angle rise** is the third route and already sits in the envelope (acceptance item 7): lift
and tilt over the obstruction rather than removing or fencing it.

The two forward-looking routes overlap: if the extended box keeps the player out of the shadow
entirely, tree occlusion needs no camera work at all. Rise would then be reserved for walls and
buildings, which cannot be fenced off so cheaply.

## Open checks

Inferences still awaiting confirmation, with the test that settles each.

### Check A — does 3D geometry occlude the overlay sprites? *(status: unverified)*

1. In a test room, put a solid 3D block between the camera and the character so that it covers
   him from roughly the waist down.
2. Hold off the obstruction handling for the test — the camera behaviour that lifts over trees
   and walls. The project's debug overlay exposes the camera pitch as `CameraAug` (≈53 in the
   reference frame), so watch that value stay put; if the camera rises, it is answering the
   question for you.
3. Stand still and look.
   * **Sprite still fully visible on top of the block** → no depth test; the overlay composites
     over geometry. Claim confirmed.
   * **Lower half hidden behind the block** → the sprite is drawn inside the 3D pass and is
     depth-tested. Claim is wrong, and obstruction handling is a preference rather than a
     necessity.

Code cross-check: open the character object's Draw event. If it calls `draw_sprite` or
`draw_sprite_ext` outside any `d3d_transform_*` / `d3d_model_draw` block, it is 2D drawn over the
projection. The deobfuscated **script source** contains only 15 `draw_sprite` and 4
`draw_sprite_ext` calls, so the character's draw most likely lives in an object event rather than
a script — check there before concluding. Camera-related identifiers found in script source:
`CameraDistance`, `CameraAug`, `CameraWidth`, `LowerCameraLimit`, `UpperCameraLimit`,
`SecondaryCamera`, `CameraParent`.

### Check B — does camera zoom scale the overlay? *(status: settled by context)*

Given the overlay arrangement, "sprites" means the 2D layer, so the scaling statement stands as
defined behaviour rather than an inference. If it is ever doubted: pull the framing back and
watch whether the character changes size with the world (overlay scaled with the projection) or
stays fixed while the world zooms (independent). Ten seconds of eye; if he does not change size,
the sprite draw needs the projection factor applied by hand and the punch-in pixel budget becomes
exact rather than approximate.

### Check C — is the dot/noise pattern in the texture or in the shading? *(status: unverified)*

Zoom the 4× crop on the grass or a foliage cone. If the dots are locked to the surface and move
with it under camera motion, they are in the grayscale texture. If they shift relative to the
surface as the camera moves, they are a screen-space or shading effect and the texture itself is
smooth. `.gmkwork/crop_env.jpg` and `.gmkwork/crop_char.png` are already at usable zoom.

### Check D — where does the colour variation come from? *(status: resolved — author, 2026-11-17)*

**Answer: a clean split.** The scene is lit by directional lights only. A directional light gives
a roughly uniform N·L term across a face, so it cannot produce a local pool of warmth on the
ground or darken the frame's corners. Every *spatial* variation in colour — the pool, the
vignette, the hue shifts between surfaces — is painted into the vertex colour map, and the light
supplies the shading term.

Consequence: the signature of this look is **portable artwork**, not an engine feature. Any engine
with a directional light and per-vertex colour reproduces it. The painted vertex colours are the
asset to carry across, and glTF's `COLOR_0` attribute (with alpha) is a lossless container for
them.

## Character variation

### [AUTHOR-REPORTED] How the existing character is built

Xybwa is not one mesh. He is a kit of single-texture parts, produced by the **one-texture-per-model**
constraint already recorded above:

| Region | Parts | Textures |
|---|---|---|
| Upper torso | 3 adjoining models | skin; a brighter canvas-like texture with stitching drawn in; a darker canvas |
| Head | skull, eyes, nose, mouth, ears | one separate coloured texture each |
| Hair | 1 model, drawn over the top of the head | its own |

**Method:** duplicate the original mesh in Anim8or, then keep only the portion in each copy that
uses a given texture. The result is adjoining parts that share a shape but not a material.

**Draw cost, checked against shipped work (author-reported).** Nine named parts for head and torso
alone, and every part is its own draw — but this is not the constraint it superficially looks like.
The author has already populated large areas with trees, each tree made of multiple parts, each
part independently scaled and rotated on an animated cycle to read as wind. That forest is a far
larger draw budget than a town of twenty NPCs, and it runs. In GM6/GM7 a model is one call however
many vertices it holds, and GM's own documentation says so: models are the cheap way to draw and
point-by-point primitives are the expensive way.

So draw count does not bound NPC density at these densities. The existing tree population is the
budget precedent to measure against, not a ceiling to fear.

**Outlines** are black shells — extra geometry, not a shader or a post-process. The author notes the
work stays low-poly even with the shells included.

### [AUTHOR-REPORTED] Intent

Townsfolk come from one generic body. In the author's words: x and y values determine **clothing
colour schemes**, **variations in scale**, and **vertex augmentation** such as making a nose longer
or wider. Ten or twenty instances of a `generic_boy` placed in an area should each look different
because of coordinate-related coding.

### [ASSUMPTION] What is still unconfirmed

* **How the variation is generated.** The construction above makes a shared, single-texture part
  kit the natural unit to vary, but whether NPCs share one kit or each carry their own copies is
  not stated.
* **How clothing colour varies.** Two routes are open: a per-instance tint on the garment model, or
  a small set of garment texture variants. The construction favours the first — the garment is its
  own part, so tinting it leaves skin, face and hair untouched — but the choice is unmade.
* **What "vertex augmentation" touches.** The nose is its own model, so length and width can be had
  by scaling that model's vertices about its attachment ring. Whether that is the intended route,
  rather than a bone, is not stated.
* That ten to twenty is a **per-area** count rather than a per-town cap.

### Variation levels and cost

| Level | Mechanism | Cost |
|---|---|---|
| Clothing colour | tint the garment part — it is its own model, so skin and face are untouched | free — no new assets |
| Scale | per-instance transform | free |
| Shape (nose, jaw, brow) | per-instance mesh change | **the discriminator** |

Shape is the discriminator because a sprite must be re-rendered for every permutation: nose
length × nose width × clothing colour × direction set. A model varies one shared mesh at runtime.

### [PROPOSED] Two routes to augmentation — neither settled

Because each feature is already its own model, there is a cheaper option than bones: **scale that
feature's vertices about its attachment ring**, leaving the ring itself fixed so no gap opens at the
seam. Nose length and width then become two numbers on one model, with no rig, no skinning and no
extra geometry.

Bones remain the better route for any feature that shares a mesh with something it must not
distort. Put a bone on the feature and vary its rest scale or offset per instance; that survives
export, since glTF carries bone transforms and Roblox is bone-driven for skinned meshes.

The counter-case against both is real: regenerating geometry per instance is simpler to implement
and genuinely fine at twenty NPCs. It becomes the wrong choice only as counts grow, because each
instance then owns its buffers. Which route is right depends on town sizes, which are not known —
so both stay proposals.

### Open decision (the author's, not mine)

Hashing over `(x, y)` keeps a town's inhabitants stable across visits; hashing over
`(x, y, saveSeed)` reshuffles them per playthrough. Both are one line, and they are different
games.

### To be filled in when built

NPCs per town, morph parameters per body, and the count of permutation assets avoided.

## Acceptance test for any engine

Reproduce the frame, then check all ten:

1. **1280 × 720 at 1:1**, or a smaller surface upscaled by a whole number, with no filtering
   artefacts on sprite edges — the sprite must stay crisp, not smeared.
2. **Per-vertex colour over grayscale textures**, with vertex alpha available for edge fading.
   This is the load-bearing feature: an engine without textured per-vertex colour cannot
   reproduce the frame at any palette size. The 180k distinct colours measured here are a
   consequence, not a target.
3. **Character reads at ≈103 px tall** (14% of frame height) at gameplay depth, with a 1:1 door
   at ≈145 px beside it.
4. **Continuous ground** — no visible tile seams under the character's feet from the play camera.
5. **Warm centre light + dark vignette**, reproduced as painted **vertex colours** under a single
   directional light — no custom shader, and nothing depending on engine lighting beyond a
   directional term.
6. **Zoom range** — from the tightest cave framing to the widest town framing, with the
   character crisp and readable at both ends and no pop between them.
7. **Angle rise** over an obstructing tree or wall, with the hero still reading correctly at the
   raised pitch — and correctly *scaled*, since an overlay sprite must be scaled with the
   projection. This is the check that exposes viewpoint divergence.
8. **Look-ahead** offset into the facing direction, framing the path ahead without pushing the
   character so far off-centre that it reads as a bug.
9. **Action punch** — a sub-second zoom in and out that magnifies both character and ground
   without exposing texel blocks, vertex-colour banding, or pixel stair-stepping.
10. **Per-instance variation** — one shared set of single-texture parts yields visibly different
    townsfolk through clothing colour, scale and shape, with no per-variant asset and no
    per-instance mesh copy.

Pass on all ten and the engine can carry the look, the camera and a populated world. Failing
(4), (5), (7), (9) or (10) means the game will look like the engine, not like Xybwa's Quest.
