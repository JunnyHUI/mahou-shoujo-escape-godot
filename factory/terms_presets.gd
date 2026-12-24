extends RefCounted

const Terms := preload("res://factory/terms.gd")
const Alert := preload("res://factory/alert_rules.gd")
const Build := preload("res://player/talent_build.gd")
const LAST := "last"
const SLOTS := ["slot1","slot2","slot3"]
const NAME_LIMIT := 20

var entries := {}

# Both scene changes are deferred. Only queue a new opening once the switch succeeds.
func start(tree: SceneTree, selected: Dictionary, alert: int, hardcore: bool) -> void:
	Alert.initial = alert
	Alert.hardcore_requested = hardcore
	tree.set_meta(Terms.PENDING,selected.duplicate())
	if not save(LAST,selected,alert,hardcore):
		push_warning("Could not save last opening rules.")

static func path() -> String:
	return Build.Progress.profile_path(Build.storage_path).get_basename()+"_terms.cfg"

func _init() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path()) != OK: return
	for key in SLOTS+[LAST]:
		var data = cfg.get_value("opening",key,{})
		if not data is Dictionary or not Terms.valid(data.get("selected")): continue
		var alert = data.get("alert")
		if not alert is int or alert<0 or alert>100 or alert%10!=0: continue
		if not data.get("hardcore") is bool or (data.hardcore and alert<40): continue
		if not data.get("name") is String: data.erase("name")
		entries[key] = data

func save(key: String, selected: Dictionary, alert: int, hardcore: bool) -> bool:
	var snapshot := {"selected":selected.duplicate(),"alert":alert,"hardcore":hardcore}
	if entries.has(key) and entries[key].has("name"): snapshot.name = entries[key].name
	return _commit(key,snapshot)

func rename_slot(key: String, title: String) -> bool:
	if key not in SLOTS or not entries.has(key): return false
	var snapshot: Dictionary = entries[key].duplicate()
	title = title.strip_edges().left(NAME_LIMIT)
	if title.is_empty(): snapshot.erase("name")
	else: snapshot.name = title
	return _commit(key,snapshot)

func delete_slot(key: String) -> bool:
	return key in SLOTS and entries.has(key) and _commit(key,{})

func _commit(key: String, snapshot: Dictionary) -> bool:
	if entries.get(key)==snapshot: return true
	var next := entries.duplicate()
	if snapshot.is_empty(): next.erase(key)
	else: next[key] = snapshot
	var cfg := ConfigFile.new()
	for slot in next:
		cfg.set_value("opening",slot,next[slot])
	var target := ProjectSettings.globalize_path(path())
	var temp := target+".%d.tmp"%OS.get_process_id()
	if cfg.save(temp)!=OK: return false
	if DirAccess.rename_absolute(temp,target)!=OK:
		DirAccess.remove_absolute(temp)
		return false
	entries = next
	return true
