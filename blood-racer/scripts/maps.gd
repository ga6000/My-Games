extends RefCounted
# The maps. Each has three fixed stages, so a route can be learnt; seed 0 means a new layout every run.
# wall = inside radius, near/far = the two rings the path runs on, cols = wall, deep wall, horizon, sky, stone, dark stone, trim.
const STAGES := 3
const LIST := [
	{name = "THE WELL", line = "steps, chains and one long way down", seed = 1, wall = 31.0, near = 13.0, far = 21.0,
		cols = ["4f7886", "2c3f5c", "4b6a80", "0f1428", "8d8296", "4a4560", "cfc3b4"],
		stages = [["steps", "bats", "plunge", "chain", "fork"], ["steps", "movers", "fight", "hop", "gaze", "plunge"], ["steps", "chain", "altar", "puff", "plunge", "bats", "sweep"]]},
	{name = "THE CHAINWORKS", line = "wide open, swing from bat to bat", seed = 1, wall = 36.0, near = 16.0, far = 24.5,
		cols = ["6d6a92", "35305c", "6a6a98", "120f2c", "8a8fa6", "444a68", "c6cbd8"],
		stages = [["steps", "chain", "bats", "gaze", "chain"], ["bats", "chain", "movers", "plunge", "bats", "fork"], ["steps", "bats", "chain", "gaze", "bats", "chain", "altar", "plunge"]]},
	{name = "THE KILN", line = "everything moves", seed = 1, wall = 31.0, near = 13.0, far = 21.0,
		cols = ["93754f", "4a3540", "8d7358", "241a2a", "9a8a7c", "54463f", "e0cda8"],
		stages = [["steps", "movers", "puff", "hop", "sweep"], ["movers", "sweep", "fork", "plunge", "puff", "movers"], ["steps", "puff", "movers", "sweep", "altar", "hop", "gaze", "plunge"]]},
	{name = "THE GULLET", line = "narrow, and the hive is everywhere", seed = 2, wall = 25.0, near = 9.5, far = 16.5,
		cols = ["6f8a5e", "2c4a44", "66805f", "0e1f20", "8f9480", "454f47", "d6d3b0"],
		stages = [["steps", "fight", "plunge", "beams", "bats"], ["steps", "plunge", "fight", "puff", "plunge"], ["beams", "fight", "bats", "plunge", "altar", "fight", "plunge"]]},
	{name = "THE SHIFTING WELL", line = "a new well every run", seed = 0, wall = 31.0, near = 13.0, far = 21.0,
		cols = ["5a6f8f", "3a2f55", "566c8e", "150f28", "85879c", "454663", "cdc6c9"], stages = []},
]

# Gold, silver and bronze run times in seconds.
const MEDALS := [90.0, 180.0, 300.0]
