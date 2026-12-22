extends SceneTree
## Makes the AI's network files (data/ai_policy*.json) three times lighter: the weights go from
## decimal text to the same 32-bit floats, so the network stays the same bit for bit.
## policy_agent.gd reads both kinds; the names stay (the export filter and the levels know them),
## though the packed file is not text any more. Run it after rl_training/export_model.py:
##   godot --headless --path . -s res://tools/pack_ai.gd

const PolicyAgent = preload("res://scripts/ai/policy_agent.gd")
const DIR := "res://data"


func _initialize() -> void:
	var failed := false
	for f: String in DirAccess.get_files_at(DIR):
		if f.begins_with("ai_policy") and f.get_extension() == "json" and not _pack(DIR.path_join(f)):
			push_error("not packed: " + f)
			failed = true
	quit(1 if failed else 0)


func _pack(path: String) -> bool:
	var old := FileAccess.get_file_as_bytes(path)
	if old.slice(0, 4).get_string_from_ascii() == PolicyAgent.PACKED:
		return true
	var data = JSON.parse_string(old.get_string_from_utf8())
	if not data is Dictionary:
		return false
	var numbers := {}
	var blob := PackedByteArray()
	for key: String in data:
		if data[key] is Dictionary and data[key].get("data") is Array:
			numbers[key] = PackedFloat32Array(data[key]["data"])
			data[key].erase("data")
			data[key]["at"] = blob.size()
			data[key]["count"] = numbers[key].size()
			blob.append_array(numbers[key].to_byte_array())
	var text := JSON.stringify(data, "", false, true).to_utf8_buffer()
	var out := PolicyAgent.PACKED.to_ascii_buffer()
	out.resize(8)
	out.encode_u32(4, text.size())
	out.append_array(text)
	out.append_array(blob)
	# Written beside and read back before it takes the old file's place.
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null or not file.store_buffer(out):
		return false
	file.close()
	var back = PolicyAgent.read_file(tmp)
	for key: String in numbers:
		if back[key]["data"].to_byte_array() != numbers[key].to_byte_array():
			DirAccess.remove_absolute(tmp)
			return false
	if DirAccess.rename_absolute(tmp, path) != OK:
		return false
	print("%s: %.2f MB -> %.2f MB" % [path.get_file(), old.size() / 1048576.0, out.size() / 1048576.0])
	return true
