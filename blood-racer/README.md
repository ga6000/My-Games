# Blood Racer
Two-player split-screen dropper race with roguelite runs. Godot 4.8, Compatibility renderer. Not part of PLEURA.

Controller: left stick move, A jump, B or right trigger dash, X slash (slam in the air once picked up), Y open/buy, right stick look.
Player 2 joins at any time with A or Start. F11 fullscreen, F2 picture chunkiness, F3 frame rate.
Keyboard fallback: WASD + Space/Shift/F/E, and arrows + numpad 0/2/1/3.

Rules live at the top of `scripts/player.gd` (falls, dash, hearts), `scripts/swarm.gd` (hive) and `scripts/main.gd` (prices, stages).
Rooms are the `room_*` functions in `scripts/track.gd`.

Tests: `godot --headless --path . --fixed-fps 60 -- --test=rules --seed=7 --order=ledges,plunge,altar,fork`
and `-- --test=bots --seed=11 --stages=5 --max=300`. Both drive real controller events.

Building in a cloud thread: `/mnt/project-files/blood-racer/tools/godot-4.8-build-tools.zip` holds a Linux editor and the Windows template.
Put the template at `/tmp/tpl/w.exe`, then `godot --headless --path . --export-release Windows build/BloodRacer.exe`.
The template is Godot 4.8-stable built from source with unused modules off and one fix in `platform/windows/os_windows.cpp`
(line 2925 passes `&old_protect`, not `nullptr`; without it the game crashes under Wine, which is how it is smoke-tested. Run Wine with `env -i`).
