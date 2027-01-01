# Blood Racer
Split-screen roguelite race down a round well for one to four players. Godot 4.8, Compatibility renderer. Not part of PLEURA.

A run is one level: three stages, a blood market between them (the clock stops), up to five stars at the end, by time or by blood.
Three stars open the next level. Layouts are fixed so a route can be learnt; items are random. The Shifting Well is new every time.
First steps are taught once. Each level teaches one move before it starts (dash, homing strike, swirl, slam, long chains), then needs it.
X on the level select practises a learnt move.

Controller: left stick run, right stick look (click it to face the next landing), A jump, X strike (homes in on bats, gazers and ticks),
B / RB / right trigger dash, again for the swirl (each dash in the air takes 10 m off the fall, a late one lands you running), LB / left trigger slam, Y open, give or buy, Start pause.
Keyboard: WASD + mouse, Space jump, F or left click strike, Shift or right click dash, C slam, E use, Q face next, Esc pause.
Second keyboard player: arrows + numpad 0 jump, 1 strike, 2 dash, 6 slam, 3 use, 5 face next. F11 full screen, F2 picture, F3 frame rate.
D and L held together: developer panel (frame times, draw calls, racer state; number keys open levels, skip, save the numbers to `user://numbers.txt`).

Rules Ry set, keep them:
- The camera belongs to the player: no automatic steering, no lag.
- Enemies are obstacles. They shove, slow, block and bounce; they never take hearts. Falls do, and so do altars.
- Run length: 5 to 6 minutes careful, 3 to 4 rushing, 1 to 2 with the best route. Star marks in `scripts/maps.gd`.
- Only black, white and red. Red means something. Level 1 is mostly white; each level is darker and redder; level 5 is hard to see.
- Movement stays slow enough to predict: run 6.6 m/s, never above 12.

Where things are: `items.gd` items and pairings, `maps.gd` maps, `foes.gd` enemies, `track.gd` stage building (`room_*`, `_drop_lines`),
`player.gd` movement and item effects, `menu.gd` menus, `store.gd` settings and best times (saved in `user://blood_racer.cfg`).
Sounds and music are made by `tools/make_sounds.py`; after changing them run `godot --headless --import`.

Tests (add `--headless --path . --fixed-fps 60` before `--`; they use controller events):
- `-- --test=rules --map=5 --seed=3 --moves=all --order=steps,pole,altar,fork,bats,fight,puff,sweep,gaze,plunge,chain` movement, enemies, items, pairings
- `-- --test=bots --map=0..5 --moves=all [--route=fast] [--players=4] --max=220` bots play a whole run; fast takes the drop lines
- `-- --test=bots --map=0 --moves=all --skip=33` bots fall as far as they can each time, to see how much of a level can be missed
- `-- --test=bots --lesson=starter|dash|strike|swirl|slam|pole` bots play one lesson
- `-- --test=layout --map=0 --count=40` checks wells without playing; `-- --test=menus` walks the menus
- `-- --test=tour --map=0 --at=6,12 --dir=/tmp` pictures of a bot race (needs a display)
- `BloodRacer.exe -- --bench --moves=all --out=C:/path/numbers.json` measures the frame rate on that PC in about three minutes, then quits

Building in a cloud thread: `/mnt/project-files/blood-racer/tools/godot-4.8-build-tools.zip` holds a Linux editor and the Windows template.
Put the template at `/tmp/tpl/w.exe`, then `godot --headless --path . --export-release Windows build/BloodRacer.exe`.
The template is Godot 4.8-stable built from source with unused modules off and one fix in `platform/windows/os_windows.cpp`
(line 2925 passes `&old_protect`, not `nullptr`; without it the game crashes under Wine, which is how it is smoke-tested. Run Wine with `env -i`).
