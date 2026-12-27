extends Node

## Pure balancing formulas for Riverborn (Autoload: Economy).
## No mutable game state lives here; all functions are deterministic and mirrored
## in docs/BALANCING.md and tools/verify_project.py.

const MAX_OFFLINE_SECONDS := 28800.0  # 8 hours cap
const OFFLINE_EFFICIENCY := 0.85
const MIN_OFFLINE_STORY_SECONDS := 60.0

const SEA_LENGTH_LEVEL := 15
const MAX_FERTILE_STACKS := 5
const MAX_OLD_RIVERBEDS_DRAWN := 8

const AD_BOOST_MULTIPLIER := 2.0
const AD_BOOST_DURATION_SECONDS := 1800.0  # 30 minutes

const VILLAGE_UNLOCK_LEVELS: Array[int] = [1, 2, 4, 6, 8, 10, 12]

const CURVATURE_STRAIGHT_THRESHOLD := 0.24
const CURVATURE_CURVED_THRESHOLD := 0.42

const CALM_FLOW_MULTIPLIER := 0.65
const PRESTIGE_BONUS_PER_CYCLE := 0.60
const OLD_RIVERBED_BONUS_EACH := 0.15


func widen_cost(level: int) -> float:
	return roundf(12.0 * pow(1.55, float(max(0, level - 1))))


func deepen_cost(level: int) -> float:
	return roundf(15.0 * pow(1.62, float(max(0, level - 1))))


func lengthen_cost(level: int) -> float:
	return roundf(25.0 * pow(1.72, float(max(0, level - 1))))


func mend_silt_cost(damaged_count: int, total_fertile: int) -> float:
	if damaged_count > 0:
		return roundf(5.0 + float(damaged_count) * 4.0)
	return roundf(10.0 * pow(1.48, float(max(0, total_fertile))))


func river_width_px(widen_level: int) -> float:
	return 26.0 + 9.0 * pow(float(max(0, widen_level - 1)), 0.82)


func river_depth_m(deepen_level: int) -> float:
	return 1.0 + 0.45 * float(max(0, deepen_level - 1))


func river_length_km(lengthen_level: int) -> float:
	return 1.0 + 0.85 * float(max(0, lengthen_level - 1))


func active_village_count(lengthen_level: int) -> int:
	var count := 0
	for unlock_lv in VILLAGE_UNLOCK_LEVELS:
		if lengthen_level >= unlock_lv:
			count += 1
	return count


func classify_shape(curvature: float) -> Dictionary:
	var k := clampf(curvature, 0.0, 1.0)
	if k < CURVATURE_STRAIGHT_THRESHOLD:
		var t := (CURVATURE_STRAIGHT_THRESHOLD - k) / CURVATURE_STRAIGHT_THRESHOLD
		return {
			"kind": "mill",
			"label": "Fast Mill",
			"flow_factor": 1.0 + t * 0.55,
			"silt_factor": 0.75,
			"speed_factor": 1.35 + t * 0.25,
		}
	elif k > CURVATURE_CURVED_THRESHOLD:
		var t := clampf((k - CURVATURE_CURVED_THRESHOLD) / (1.0 - CURVATURE_CURVED_THRESHOLD), 0.0, 1.0)
		return {
			"kind": "farm",
			"label": "Slow Farm",
			"flow_factor": 0.85,
			"silt_factor": 1.0 + t * 0.80,
			"speed_factor": 0.72 - t * 0.14,
		}
	return {
		"kind": "hamlet",
		"label": "Calm Hamlet",
		"flow_factor": 1.10,
		"silt_factor": 1.15,
		"speed_factor": 1.0,
	}


func base_flow_rate(widen_level: int, deepen_level: int, lengthen_level: int) -> float:
	var w := float(max(0, widen_level - 1))
	var d := float(max(0, deepen_level - 1))
	var l := float(max(0, lengthen_level - 1))
	return 1.4 * (1.0 + 0.48 * w) * (1.0 + 0.58 * d) * (1.0 + 0.34 * l)


func safe_capacity(widen_level: int, deepen_level: int) -> float:
	var w := float(max(0, widen_level - 1))
	var d := float(max(0, deepen_level - 1))
	return 4.2 * (1.0 + 0.65 * w + 0.06 * w * w) * (1.0 + 0.70 * d + 0.06 * d * d)


func cycle_multiplier(prestige_count: int, old_riverbed_count: int) -> float:
	var prestige_mult := 1.0 + PRESTIGE_BONUS_PER_CYCLE * float(max(0, prestige_count))
	var bed_mult := 1.0 + OLD_RIVERBED_BONUS_EACH * float(max(0, old_riverbed_count))
	return prestige_mult * bed_mult


func compute_rates(
	widen_level: int,
	deepen_level: int,
	lengthen_level: int,
	villages: Array,
	prestige_count: int,
	old_riverbed_count: int,
	calm_mode: bool,
	ad_boost_active: bool
) -> Dictionary:
	var f_base := base_flow_rate(widen_level, deepen_level, lengthen_level)
	var cap := safe_capacity(widen_level, deepen_level)
	var cyc_mult := cycle_multiplier(prestige_count, old_riverbed_count)
	var ad_mult := AD_BOOST_MULTIPLIER if ad_boost_active else 1.0
	var mood_mult := CALM_FLOW_MULTIPLIER if calm_mode else 1.0

	var sum_flow_factor := 0.0
	var sum_silt_rate := 0.0
	var total_fertile := 0
	var active_count := 0
	var mills := 0
	var farms := 0
	var hamlets := 0

	var l_term := 1.0 + 0.25 * float(max(0, lengthen_level - 1))
	var d_term := 1.0 + 0.14 * float(max(0, deepen_level - 1))

	for v in villages:
		if not bool(v.get("unlocked", false)):
			continue
		active_count += 1
		var kind := str(v.get("kind", "hamlet"))
		if kind == "mill":
			mills += 1
		elif kind == "farm":
			farms += 1
		else:
			hamlets += 1

		var flow_f := float(v.get("flow_factor", 1.0))
		var silt_f := float(v.get("silt_factor", 1.0))
		var fertile := int(v.get("fertile_stacks", 0))
		var health := clampf(float(v.get("health", 1.0)), 0.0, 1.0)

		sum_flow_factor += flow_f
		total_fertile += fertile

		var v_silt := 0.35 * l_term * d_term * silt_f * (1.0 + 0.15 * float(fertile)) * (0.35 + 0.65 * health)
		sum_silt_rate += v_silt

	var shape_flow_mult := 1.0
	if active_count > 0:
		shape_flow_mult = clampf(sum_flow_factor / float(active_count), 0.85, 1.55)

	var fert_flow_mult := 1.0 + 0.04 * float(total_fertile)
	var flow_per_sec := f_base * shape_flow_mult * fert_flow_mult * cyc_mult * ad_mult * mood_mult
	var silt_per_sec := sum_silt_rate * cyc_mult

	# Rushing Lengthen or running many fast straight mills raises crest pressure relative to channel capacity.
	var pressure_flow := f_base * shape_flow_mult * mood_mult
	var flood_ratio := pressure_flow / maxf(0.1, cap)

	return {
		"flow_per_sec": flow_per_sec,
		"flow_per_sec_base_no_ad": f_base * shape_flow_mult * fert_flow_mult * cyc_mult * mood_mult,
		"silt_per_sec": silt_per_sec,
		"safe_capacity": cap,
		"pressure_flow": pressure_flow,
		"flood_ratio": flood_ratio,
		"shape_flow_mult": shape_flow_mult,
		"fert_flow_mult": fert_flow_mult,
		"cycle_mult": cyc_mult,
		"total_fertile": total_fertile,
		"active_count": active_count,
		"mills": mills,
		"farms": farms,
		"hamlets": hamlets,
	}


func flood_meter_delta(flood_ratio: float, delta: float) -> float:
	if flood_ratio > 0.85:
		return 0.045 * (flood_ratio - 0.80) * delta
	return -0.06 * (0.95 - flood_ratio) * delta


func estimate_offline_floods(flood_ratio: float, elapsed_seconds: float) -> int:
	if flood_ratio <= 0.90:
		return 0
	var fill_rate := 0.045 * (flood_ratio - 0.80)
	if fill_rate <= 0.0001:
		return 0
	var period_s := 0.85 / fill_rate
	return clampi(int(floorf(elapsed_seconds / period_s)), 0, 4)


func prestige_starting_flow(prestige_count: int) -> float:
	return 50.0 * float(max(1, prestige_count))


func prestige_starting_silt(prestige_count: int) -> float:
	return 10.0 * float(max(1, prestige_count))
