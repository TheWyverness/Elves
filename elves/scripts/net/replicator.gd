extends RefCounted
## The host notes down everything that is only seen or heard (sounds, floating
## text, ability shapes, sparks) so that guests can show the same.

static var recording := false  # true only while hosting a match
static var events: Array = []


static func record(event: Array) -> void:
	if recording:
		events.append(event)


static func take() -> Array:
	var taken := events
	events = []
	return taken
