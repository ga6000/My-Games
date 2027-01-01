# The baked look (trial)

Ry on the first still, 2027-01-01: "miles above and tremendously more visually compelling". Trial look,
first built in `takeoff-2.html`. Use this page to try it on another game. It does not replace
`AESTHETIC_GUIDE.md` until Ry says so.

**In one line:** chunky low-poly 3D in the spirit of the game DUSK, light baked into the surfaces, drawn
at 360 rows of fat pixels, and played on one flat plane. Show one still per game first and wait for a yes.

## The rules that make it work
1. **Real 3D, flat play.** Everything in play sits on one plane (`T2.plane`) and all rules are 2D. The
   depth is scenery. A 2D game can keep its simulation and swap only its drawing.
2. **Light is baked, not live.** One low warm sun, hard shadows, dark corners, small lamps. Live lights
   (eight at most) are only for things that move: shots, fires, engines, weak spots.
3. **Colour means something.** Blue light = ours, working, or the goal. Red flesh = them. Yellow glow =
   shoot this. Nothing else gets those colours at full strength. When a thing of ours dies, its blue goes out.
4. **Show it, don't write it.** State is shape and light: lean, strain, smoke, lights going out.
5. **Scale comes from tiny repeats.** Small windows, plates, ribs and haze beside a small player.
6. **Near is dark, far is hazy.** Nearest scenery is almost a silhouette; the distance fades to dusk.

## Numbers
| What | Value | Where |
|---|---|---|
| Picture | 360 rows, width follows the window, scaled up with hard pixels | `T2.H`, CSS `image-rendering: pixelated` |
| Finish | sRGB, vignette 0.6, contrast 1.06, 4x4 ordered dither, 19 steps per channel | `t2Post` in `t2-main.js` |
| Camera | 46 degree lens, 480 units back, level | `t2View` |
| Textures | 64x64, made in code, hard pixels, 40 units per tile | `t2Metal`, `t2FleshTex` in `t2-kit.js` |
| Light map | one texel per 3 units, smoothed, square-root coded, range 0 to 4 | `scripts/takeoff2-bake.js` |
| Sun (linear) | 2.5, 1.18, 0.48 from the left, low, slightly in front | same |
| Shade (linear) | 0.17 to 0.32, 0.13 to 0.28, 0.20 to 0.40 (purple, more from above) | same |
| Haze (linear) | 0.44, 0.105, 0.040 | `uFog` |
| Hull tints | steel .52 .57 .66, dark .26 .28 .34, rust .60 .42 .34, pale .74 .78 .84 | `t2-hull.js` |
| Flesh / bone | .86 .38 .36 / .78 .62 .44; airkrill .72 .13 .42 | `t2-flesh.js` |
| Ours | `#6fe6ff` | `T2_BLUE` |
| Weak spot | `#ff8a28` glow round a yellow-white core | `t2NewTendrilMesh` |

## How to reuse it
- `lib/three.min.js` (0.160, classic script) runs from a double-click. Light maps and images must be
  embedded as data, because a page opened from disk can't load picture files into 3D.
- Take `t2-kit.js` whole: materials, moving lights, shape merging, textures. Take `t2Post` and `t2RT`.
- Build a level as a list of boxes (see `t2-hull.js`), then bake. The bake takes about ten seconds here
  and nothing at load. Any change to the boxes needs a new bake.
- Creatures: `T2_GEO.crab*` and `krill*` are the current aircrab and airkrill, waiting on Ry's verdict.

## Costs to weigh per game
- It suits games seen from the side. Top-down games (Zombie, RD Arena) need their own still: same
  light and finish, camera overhead.
- three.js adds 670 KB. Speed is NOT yet measured on Ry's laptop.
