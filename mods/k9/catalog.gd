extends RefCounted

# Stable save keys. The game's Kind enum supplies the build-local numeric IDs.
const FRONT := "k9.front"
const HIND := "k9.hind"
const TAIL := "k9.tail"
const LIGHT := "light"
const STANDARD := "standard"
const PLUS := "plus"
const PAWS := {
	LIGHT: {"level": 3, "front": 300.0, "hind": 250.0, "suffix": " · 轻型"},
	STANDARD: {"level": 4, "front": 350.0, "hind": 350.0, "suffix": ""},
	PLUS: {"level": 5, "front": 450.0, "hind": 400.0, "suffix": " Plus"},
}

static func base_for(id: String, spec: String) -> float:
	return PAWS[spec].front if id == FRONT else PAWS[spec].hind

static func spec_for(alert: int, mode: int, iron_custody: bool) -> String:
	if mode < 1 or mode > 3: return ""
	if mode == 3 and iron_custody: return PLUS
	return STANDARD if alert >= 70 else LIGHT
