class_name StageVariants
extends RefCounted
## M159 (mockup v60, owner 2026-12-18): the stages that can stand in a slot of the run. A slot with
## a variant built plays it or the original, half and half, by the run's seed: the same seed, the
## same stages (a replay is the same). The pick reads the seed only (an md5 of seed and slot), never
## a RunState stream, so no draw moves for it. A variant keeps its slot's layout, enemies, elite,
## boss and map events; it changes the look (Stage.look) and adds one hazard.

## The slot (Stage.stage_no) -> its variant.
const OF := {1: "psu", 2: "bin", 4: "sandbox", 5: "cloud"}
## The variants in the game so far (a slot whose variant is not built always plays the original).
const BUILT: Array[String] = ["sandbox", "cloud", "psu", "bin"]
const NAMES := {"psu": "POWER SUPPLY", "bin": "RECYCLE BIN", "sandbox": "SANDBOX", "cloud": "THE CLOUD"}


## The variant run `run_seed` plays in slot `stage_no` ("": the original).
static func pick(run_seed: int, stage_no: int) -> String:
	var v := String(OF.get(stage_no, ""))
	if v == "" or not v in BUILT:
		return ""
	var h := ("variant:%d:%d" % [run_seed, stage_no]).md5_text()
	return v if h.substr(0, 6).hex_to_int() % 2 == 1 else ""


## A variant's name as shown ("" for none).
static func title(variant: String) -> String:
	return String(NAMES.get(variant, ""))
