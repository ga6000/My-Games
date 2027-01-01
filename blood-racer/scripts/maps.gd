extends RefCounted
# The levels. Each has three fixed stages, so a route can be learnt; seed 0 means a new layout every run.
# move = what its lesson teaches; from then on the racer has it everywhere.
# wall = inside radius, near/far = the two rings the path runs on, dive = the last drop of a stage.
# cols = wall, deep wall, fog, deep fog, stone, dark stone, trim; then red at the top and bottom, fog end, shade, grain.
# time and blood = the five star marks, easiest first.
const STAGES := 3
const LIST := [
	{name = "The White Stair", seed = 1, wall = 31.0, near = 13.0, far = 21.0, move = "dash", dive = 23.0,
		cols = ["ffffff","f4f1ec","ffffff","f0eae5","fffdf8","cfcbc8","0d0b0d",0.01,0.07,95.0, 0.95, 0.5],
		time = [420, 320, 240, 150, 95], blood = [15, 30, 50, 80, 120],
		stages = [["steps", "gap", "fork", "hop"], ["steps", "chain", "gap", "puff", "dive"], ["steps", "gap", "altar", "chain", "gap", "dive"]]},
	{name = "The Chainworks", seed = 1, wall = 36.0, near = 16.0, far = 24.5, move = "strike", dive = 24.0,
		cols = ["ece9e4","a89e9c","e6e3de","8e7e7e","f6f3ee","7c797a","0d0b0d",0.06,0.2,92.0, 0.72, 0.8],
		time = [440, 330, 250, 165, 105], blood = [20, 40, 70, 110, 160],
		stages = [["steps", "chain", "bats", "span", "chain"], ["bats", "chain", "movers", "span", "dive", "fork"], ["steps", "span", "chain", "gaze", "bats", "altar", "span", "dive"]]},
	{name = "The Kiln", seed = 1, wall = 31.0, near = 13.0, far = 21.0, move = "swirl", dive = 24.0,
		cols = ["8a8586","4a3236","85797b","6c1420","f4f1ea","6a6668","0d0b0d",0.24,0.5,82.0, 0.55, 1.0],
		time = [440, 330, 250, 165, 105], blood = [20, 40, 70, 110, 160],
		stages = [["steps", "movers", "rise", "puff", "sweep"], ["movers", "rise", "fork", "span", "puff", "dive"], ["steps", "puff", "rise", "sweep", "altar", "movers", "rise", "dive"]]},
	{name = "The Gullet", seed = 2, wall = 29.0, near = 12.0, far = 19.5, move = "slam", dive = 32.0,
		cols = ["4a4044","2e0c12","3c3034","6a0e1a","6a6466","2a2628","e9e4dc",0.34,0.62,72.0, 0.45, 1.0],
		time = [440, 330, 250, 160, 95], blood = [30, 60, 100, 150, 220],
		stages = [["steps", "fight", "abyss", "bats"], ["steps", "abyss", "fight", "rise", "plunge"], ["beams", "fight", "span", "abyss", "altar", "fight", "abyss"]]},
	{name = "The Heart", seed = 3, wall = 31.0, near = 13.0, far = 21.0, move = "pole", dive = 32.0,
		cols = ["1c1619","12080a","22060b","8a0c1c","2a2326","0c080a","d3122f",0.5,0.8,62.0, 0.4, 1.0],
		time = [520, 400, 300, 210, 145], blood = [30, 60, 100, 150, 220],
		stages = [["steps", "pole", "span", "pole", "plunge"], ["steps", "pole", "sweep", "rise", "abyss", "pole"], ["movers", "pole", "gaze", "altar", "rise", "pole", "span", "abyss"]]},
	{name = "The Shifting Well", seed = 0, wall = 31.0, near = 13.0, far = 21.0, move = "", dive = 32.0,
		cols = ["1c1a1c","efe9e2","1c181a","c9bfba","efe9e2","4a4648","d3122f",0.2,0.3,85.0, 0.5, 1.0],
		time = [480, 360, 270, 180, 110], blood = [30, 60, 100, 150, 220], stages = []},
]
# In the order they are learnt.
const MOVES := ["dash", "strike", "swirl", "slam", "pole"]
const MOVE_NAMES := {dash = "The Dash", strike = "The Homing Strike", swirl = "The Swirl", slam = "The Slam", pole = "The Long Chains", starter = "First Steps"}

static func stars(m: Dictionary, t: float, blood: int) -> int:
	return maxi(1, maxi(m.time.filter(func(x): return t <= x).size(), m.blood.filter(func(x): return blood >= x).size()))
