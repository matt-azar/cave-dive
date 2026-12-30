class_name DivePlan
## The plan for the dive: where to go, when to turn, and what counts as keeping to it.
## The surface card shows it, the map marks the goal, and DiveReview judges against it.

const TITLE := "Recover the water logger from the Bone Room"
const GOAL_NAME := "Water logger"
## Where the logger stands. DiveGoal drops it to the floor below this point.
const GOAL := Vector3(45.2, -27.5, -137.4)

## Turn for home at whichever of these comes first.
const TURN_MINUTES := 15.0
const TURN_PSI := 1500.0
## Longest the diver should go without reading the handset, in minutes.
const LOOK_MINUTES := 3.0

const TEXT := """A research team left a small recorder in the Bone Room to log the spring's temperature and flow. Bring it back.
Going in: down the Ear. Run the primary reel from open water to the gold line. Follow the gold line through the Lips and the Keyhole to the Junction Room, about 300 ft in. Run a jump spool from the gold line to the white line on the right, then follow that to the Bone Room.
Coming out: the same way, with the flow behind you. Reel in your own lines as you pass.
Turn at %d minutes, at %d psi of oxygen or diluent, or when anything fails. The logger can wait for another day."""


static func text() -> String:
	return TEXT % [TURN_MINUTES, TURN_PSI]
