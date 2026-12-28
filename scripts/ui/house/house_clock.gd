extends RefCounted
## The time all the games of the house go by: that of the server (h_neptr tells it), so Marceline, James Baxter, the snail
## and Shelby are in the same place at the same moment for everybody, however the clock of a computer is set.

static var sync := 0.0               # seconds the server is ahead of this computer


static func unix() -> float:
	return Time.get_unix_time_from_system() + sync
