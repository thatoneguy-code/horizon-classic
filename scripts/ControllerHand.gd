extends Reference
# Stage YZ.7: which hand the Go controller is set up for (Oculus Go: Settings > Device > Controller > left / right handed).
# Godot reports it two ways, and which one the headset's runtime fills in is NOT confirmed on a Go yet:
#   1. ARVRController.get_hand()  - TRACKER_LEFT_HAND (1) or TRACKER_RIGHT_HAND (2); 0 = the runtime did not say
#   2. the controller id the runtime gave the remote (1 = left, 2 = right, by Godot's convention)
# The pointer shows the answer's source so a test on the headset can tell which one worked. "Auto" follows the detection;
# Left and Right in Settings override it.

const AUTO = "auto"
const LEFT = "left"
const RIGHT = "right"

# returns {"hand": "left"|"right", "source": text, "known": bool}
static func detect(ctrl) -> Dictionary:
	if ctrl == null or not is_instance_valid(ctrl):
		return {"hand": RIGHT, "source": "no controller object, assuming right", "known": false}
	var th = 0
	if ctrl.has_method("get_hand"):
		th = int(ctrl.get_hand())
	if th == 1:
		return {"hand": LEFT, "source": "tracker hand: left", "known": true}
	if th == 2:
		return {"hand": RIGHT, "source": "tracker hand: right", "known": true}
	var id = int(ctrl.controller_id)
	if id == 1 and ctrl.get_is_active():
		return {"hand": LEFT, "source": "controller id 1 (left by convention); the tracker did not say", "known": false}
	if id == 2 and ctrl.get_is_active():
		return {"hand": RIGHT, "source": "controller id 2 (right by convention); the tracker did not say", "known": false}
	return {"hand": RIGHT, "source": "not reported, assuming right", "known": false}

static func resolve(pref: String, detected: Dictionary) -> String:
	if pref == LEFT or pref == RIGHT:
		return pref
	return str(detected.get("hand", RIGHT))
