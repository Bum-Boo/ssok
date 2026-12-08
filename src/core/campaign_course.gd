class_name CampaignCourse
extends RefCounted

## Names and lead actions follow the mission-world brief. A row becomes playable only
## after its physical recipe exists. Unimplemented rows must not grade a substitute.
const ROWS: Array[Array] = [
	["1-5", "Windmill repair shop", "Spin the marked wheel, then let it stop.", "Attach the wheel and connect the left motor.", "wheel"],
	["1-6", "Railway crossing", "Lower the barrier for the train, then raise it.", "Connect the shoulder signal before testing the barrier.", "barrier"],
	["1-7", "Neighbourhood bakery", "Park the delivery cart at the counter.", "Attach the left rear wheel and connect the missing control wire.", "park"],
	["1-8", "Swimming pool starting block", "Flash the starting light exactly three times.", "Attach the LED to the mast and connect its signal.", "flashes"],
	["1-9", "Model mine entrance", "Brake near the wall without touching it.", "Add the forward distance sensor and connect power and signals.", "brake"],
	["1-10", "Gym finish photo", "Stop with the sensor over the black mat.", "Mount the downward sensor and wire it to the board.", "mat"],
	["1-11", "Botanical greenhouse", "Stop at the pot and only then turn on the light.", "Wire the distance sensor and position light.", "beacon_stop"],
	["1-12", "Festival information desk", "Press the ticket plate, light up, then return to the start.", "Build the drive and mount the button in front of the bumper.", "ticket"],
	["2-1", "Rotating stage", "Turn in place to face the audience.", "Install and wire the right drive. Turn the wheels in opposite directions.", "turn"],
	["2-2", "Rare book display", "Reach the marked point inside the display.", "Choose a link and adjust the arm angle.", "reach"],
	["2-3", "Mineral showcase", "Light the exhibit on black, and leave it dark on white.", "Wire a downward sensor and use its reading to switch the light.", "reflect"],
	["2-4", "Hillside overlook", "Climb the slope and stop on the platform.", "Install the wheels and wire both drive channels.", "ramp"],
	["2-5", "Exhibition ribbon", "Follow the ribbon through the curve to the exit.", "Use two downward sensors and steer toward the dark line.", "ribbon"],
	["2-6", "Rolling moon exhibit", "Push the moon fully into the cup, then back away.", "Build a fork to guide the rolling moon.", "cup"],
	["2-7", "Third archive shelf", "Stop and light up on the third floor strip.", "Count each light-to-dark change once.", "strips"],
	["2-8", "Silent doorbell", "Light the entrance only while the button is pressed.", "Mount the button where it touches the wall before the bumper.", "doorbell"],
	["2-9", "Darkroom", "Expose both heights in order, with the light off during travel.", "Wire the light and set two different arm heights.", "expose"],
	["2-10", "Miniature tunnel", "Fold the antenna to pass the tunnel, then raise it.", "Equip a hinged antenna, then test it against the height gauge.", "tunnel"],
	["2-11", "Model railway siding", "Reach the stopping distance from both sides.", "Use the distance sensor to choose forward, reverse, or stop.", "correct"],
	["2-12", "Mobile ticket booth", "Follow each ticket colour to its booth. Stop and light the lamp.", "Remember the first sensor reading before leaving the ticket.", "choose"],
	["3-1", "Clock tower reducer", "Make the output turn backwards at one third of the input speed.", "Mount the gearbox housing and build the input and output shafts.", "gear"],
	["3-2", "Geology sample cabinet", "Lift the sample over the divider and release it into the cup.", "Build the boom and jaws, then wire the three servos.", "sample"],
	["3-3", "Letterpress shop", "Pass the dark smudge and stop at the true printing line.", "Count consecutive dark readings to tell a smudge from a line.", "filter"],
	["3-4", "Foggy pier", "Ignore a brief loss of echo and stop at the end of the railing.", "Mount the distance sensor facing sideways.", "pier"],
	["3-5", "Greenhouse vent", "Keep the vent steady when the target hovers near the threshold.", "Use separate distances to open and close the vent.", "hysteresis"],
	["3-6", "Ceramics carrier", "Deliver the sample without letting it fall off the tray.", "Build a carrier and tune acceleration and braking.", "carry"],
	["3-7", "Record archive", "Point to the shelf on the card, then return to centre.", "Use the card colour to choose the direction of the arm.", "pointer"],
	["3-8", "Harbour mooring", "Approach quickly, then slow down to dock safely.", "Wire distance sensing and use several approach speeds.", "dock"],
	["3-9", "Broken guide line", "Recover the line after a gap and continue down the corridor.", "Keep the last steering error to search when both sensors see white.", "recover"],
	["3-10", "Night garage", "Reverse entirely into the bay and leave the aisle clear.", "Mount a rear-facing sensor and test your approach angle.", "reverse"],
	["3-11", "Mobile relay station", "Pass low gates and raise the antenna at the receiver.", "Use strips and program state to fold and raise the antenna.", "relay"],
	["3-12", "Antarctic receiving dock", "Deliver to the marked pocket and back away from the dock.", "Combine steering, a guide fork, and a front contact button.", "deliver"],
]
