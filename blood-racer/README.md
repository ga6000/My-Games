# Blood Racer
Two-player split-screen roguelite race down a round well. Godot 4.8, Compatibility renderer. Not part of PLEURA.

A run is one map: three stages, a blood market between them (the clock stops), a medal at the end.
Maps keep a fixed layout so a route can be learnt; items are random every run. THE SHIFTING WELL is new every time.

Controller: left stick run, right stick look (click it to face the next landing), A jump, X strike (homes in on bats, gazers and ticks),
B / RB / right trigger dash, LB / left trigger slam (once picked up), Y open, give or buy, Start pause.
Keyboard: WASD + mouse, Space jump, F or left click strike, Shift or right click dash, C slam, E use, Q face next, Esc pause.
Second keyboard player: arrows + numpad 0 jump, 1 strike, 2 dash, 6 slam, 3 use, 5 face next. F11 full screen, F2 picture, F3 frame rate.

Rules Ry set, keep them:
- The camera belongs to the player: no automatic steering, no lag.
- Enemies are obstacles. They shove, slow, block and bounce; they never take hearts. Falls do, and so do altars.
- Run length: 5 to 6 minutes careful, 3 to 4 rushing, 1 to 2 with the best route. Medals in `scripts/maps.gd`.

Where things are: `items.gd` items and pairings, `maps.gd` maps, `foes.gd` enemies, `track.gd` stage building (`room_*`, `_drop_lines`),
`player.gd` movement and item effects, `menu.gd` menus, `store.gd` settings and best times (saved in `user://blood_racer.cfg`).
Sounds and music are made by `tools/make_sounds.py`; after changing them run `godot --headless --import`.

Tests (add `--headless --path . --fixed-fps 60` before `--`; they use controller events):
- `-- --test=rules --seed=7 --order=steps,plunge,altar,fork,bats,puff,sweep,gaze` movement, enemies, items, pairings
- `-- --test=bots --map=0..4 [--route=fast] --max=420` two bots play a whole run; fast takes the drop lines
- `-- --test=layout --map=0 --count=40` checks wells without playing; `-- --test=menus` walks the menus
- `-- --test=tour --map=0 --at=6,12 --dir=/tmp` pictures of a bot race (needs a display)

Building in a cloud thread: `/mnt/project-files/blood-racer/tools/godot-4.8-build-tools.zip` holds a Linux editor and the Windows template.
Put the template at `/tmp/tpl/w.exe`, then `godot --headless --path . --export-release Windows build/BloodRacer.exe`.
The template is Godot 4.8-stable built from source with unused modules off and one fix in `platform/windows/os_windows.cpp`
(line 2925 passes `&old_protect`, not `nullptr`; without it the game crashes under Wine, which is how it is smoke-tested. Run Wine with `env -i`).
