class_name SimulationManager
extends Node

## Hybrid Fixed-Timestep Ökosystem-Simulationskern für alle 4 Lebensräume.
## Berechnet gekoppelte Produzenten-, Konsumenten-, Umweltfaktor- und Event-Dynamiken
## deterministisch im Fixed-Timestep und treibt damit die 3D-Agenten, Diagramme,
## Vorhersage-Stopps und Challenges an.

signal state_updated()
signal history_recorded(point: Dictionary)
signal event_started(event_data: Dictionary)
signal event_ended(event_id: String)
signal prediction_ready(result: Dictionary)
signal challenge_updated(status: Dictionary)
signal challenge_finished(success: bool, reason: String)
signal challenge_quiz_triggered(challenge: Dictionary)
signal micro_feedback(species_id: String, kind: String) # "eat", "breed", "hunt", "warn"
signal ecosystem_alert(title: String, body: String)

const SIM_DT := 0.05                 # 20 Substeps pro Simulationstag
const BASE_DAYS_PER_SEC := 1.25      # 1x = 1.25 Tage/Sekunde (2x = 2.5 Tage/s -> 60 Tage = 24s)
const MAX_HISTORY_POINTS := 2000
const PREDICTION_HORIZON_DAYS := 16.0

var habitat: Dictionary = {}
var species_list: Array = []
var species_map: Dictionary = {}

# Live-Zustand
var populations: Dictionary = {}      # species_id -> float
var prev_populations: Dictionary = {} # für Trendpfeile im Nahrungsnetz
var trends: Dictionary = {}           # species_id -> float (-1..+1)
var species_energy: Dictionary = {}   # species_id -> 0..100
var env_value: float = 65.0
var nutrient_load: float = 0.0        # Speziell für Gewässer-Überdüngung (0..100)
var water_turbidity: float = 0.12     # 0..1 (Grünstich/Trübung im Teich)

var sim_day: float = 0.0
var is_running: bool = false
var speed_multiplier: float = 1.0     # 1.0, 2.0, 4.0

# Forscher-Parameter-Regler (im Entdecker-Modus neutral = 1.0)
var param_growth_mult: float = 1.0
var param_energy_need_mult: float = 1.0
var param_hunt_radius_mult: float = 1.0
var param_env_sensitivity_mult: float = 1.0

# Aktive Events & Cooldowns
var active_events: Array[Dictionary] = [] # {data, remaining_days}
var event_cooldowns: Dictionary = {}      # event_id -> remaining_days
var current_weather: String = "none"

# Verlauf für Live-Liniendiagramm & CSV-Export
var history: Array[Dictionary] = []
var _last_history_day: float = -1.0
var _sim_accum: float = 0.0
var _feedback_accum: float = 0.0
var _pond_tipped_alerted: bool = false
var _recolonize_accum: float = 0.0

# Vorhersage-Stopp
var active_prediction: Dictionary = {} # {event_id, event_name, target_species, guess, start_day, start_value, end_day, prediction_data}
var predictions_total: int = 0
var predictions_correct: int = 0
var prediction_log: Array[Dictionary] = []

# Challenge-Modus
var is_challenge_mode: bool = false
var active_challenge: Dictionary = {}
var challenge_completed: bool = false
var challenge_failed: bool = false
var challenge_quiz_shown: bool = false
var _auto_event_fired: bool = false
var _challenge_stable_days: float = 0.0
var _challenge_rat_peak: float = 0.0
var _challenge_used_events: Dictionary = {}


func load_habitat(habitat_data: Dictionary, _unused_challenge: Dictionary = {}) -> void:
	habitat = habitat_data.duplicate(true)
	species_list = habitat.get("species", [])
	species_map.clear()
	for sp in species_list:
		species_map[sp["id"]] = sp

	is_challenge_mode = false
	active_challenge = {}

	reset_simulation()


func reset_simulation() -> void:
	populations.clear()
	prev_populations.clear()
	trends.clear()
	species_energy.clear()
	active_events.clear()
	event_cooldowns.clear()
	history.clear()
	active_prediction.clear()
	prediction_log.clear()
	predictions_total = 0
	predictions_correct = 0

	sim_day = 0.0
	_sim_accum = 0.0
	_last_history_day = -1.0
	_feedback_accum = 0.0
	current_weather = "none"
	nutrient_load = 0.0
	water_turbidity = 0.12
	_pond_tipped_alerted = false
	_recolonize_accum = 0.0

	challenge_completed = false
	challenge_failed = false
	challenge_quiz_shown = false
	_auto_event_fired = false
	_challenge_stable_days = 0.0
	_challenge_rat_peak = 0.0
	_challenge_used_events.clear()

	# Umweltfaktor-Startwert
	var env_cfg: Dictionary = habitat.get("env_factor", {})
	env_value = float(env_cfg.get("initial", 65.0))

	# Arten-Startwerte
	for sp in species_list:
		var sid: String = sp["id"]
		var init_val := float(sp.get("initial", 20.0))
		populations[sid] = init_val
		prev_populations[sid] = init_val
		trends[sid] = 0.0
		species_energy[sid] = 75.0

	# Challenge-Overrides anwenden
	if is_challenge_mode:
		var overrides: Dictionary = active_challenge.get("initial_overrides", {})
		for key in overrides.keys():
			if key == "env":
				env_value = float(overrides[key])
			elif key == "nutrient_load":
				nutrient_load = float(overrides[key])
			elif populations.has(key):
				populations[key] = float(overrides[key])
				prev_populations[key] = float(overrides[key])

	_record_history_point()
	emit_signal("state_updated")
	if is_challenge_mode:
		_emit_challenge_status()


func reset_forscher_params() -> void:
	param_growth_mult = 1.0
	param_energy_need_mult = 1.0
	param_hunt_radius_mult = 1.0
	param_env_sensitivity_mult = 1.0


func _process(delta: float) -> void:
	if not is_running or habitat.is_empty():
		return

	var days_delta := delta * BASE_DAYS_PER_SEC * speed_multiplier
	_sim_accum += minf(days_delta, 0.35) # Cap gegen Tab-Wechsel-Spikes

	var stepped := false
	while _sim_accum >= SIM_DT:
		_sim_accum -= SIM_DT
		_step_fixed(SIM_DT)
		stepped = true

	if stepped:
		emit_signal("state_updated")


func _step_fixed(dt: float) -> void:
	sim_day += dt

	# 1. Auto-Events in Challenges auslösen
	if is_challenge_mode and not _auto_event_fired and active_challenge.has("auto_event"):
		var ae: Dictionary = active_challenge["auto_event"]
		if sim_day >= float(ae.get("at_day", 5.0)):
			_auto_event_fired = true
			trigger_event(str(ae.get("event_id", "")), true)

	# 2. Cooldowns & aktive Events aktualisieren
	for eid in event_cooldowns.keys():
		event_cooldowns[eid] = maxf(0.0, float(event_cooldowns[eid]) - dt)

	var growth_mults: Dictionary = {}
	var decay_mults: Dictionary = {}
	var env_rate_sum := 0.0
	var weather_now := "none"

	var remaining_events: Array[Dictionary] = []
	for entry in active_events:
		entry["remaining_days"] = float(entry["remaining_days"]) - dt
		var ev: Dictionary = entry["data"]
		var eff: Dictionary = ev.get("effects", {})
		env_rate_sum += float(eff.get("env_rate", 0.0))
		if eff.has("nutrient_rate"):
			nutrient_load = clampf(nutrient_load + float(eff["nutrient_rate"]) * dt, 0.0, 100.0)
		for sid in eff.get("growth_multipliers", {}).keys():
			growth_mults[sid] = float(growth_mults.get(sid, 1.0)) * float(eff["growth_multipliers"][sid])
		for sid in eff.get("decay_multipliers", {}).keys():
			decay_mults[sid] = float(decay_mults.get(sid, 1.0)) * float(eff["decay_multipliers"][sid])
		if str(ev.get("weather", "none")) != "none":
			weather_now = str(ev.get("weather"))

		if float(entry["remaining_days"]) > 0.0:
			remaining_events.append(entry)
		else:
			emit_signal("event_ended", str(ev.get("id", "")))
	active_events = remaining_events
	current_weather = weather_now

	# 3. Umweltfaktor aktualisieren
	var env_cfg: Dictionary = habitat.get("env_factor", {})
	var drift_target := float(env_cfg.get("natural_drift_target", 62.0))
	var drift_rate := float(env_cfg.get("natural_drift_rate", 0.03))
	var is_aquatic_o2 := bool(env_cfg.get("algal_bloom_o2_mechanic", false))

	if is_aquatic_o2:
		# Gewässer-Spezialmechanik: Nährstoffe -> Algenblüte -> Absterben zehrt O2!
		var algen := float(populations.get("algen", 30.0))
		var wasserpflanzen := float(populations.get("wasserpflanzen", 55.0))
		# Nährstoffe bauen sich langsam ab (schneller bei vielen Wasserpflanzen)
		var plant_uptake := 0.55 + 0.55 * (wasserpflanzen / 100.0)
		nutrient_load = maxf(0.0, nutrient_load - plant_uptake * dt)
		# Wasserpflanzen produzieren Sauerstoff, übermäßige Algen (>55%) zehren O2 beim Absterben!
		var o2_production := 0.32 * (wasserpflanzen / 60.0) + 0.16
		var algal_bloom_drain := 0.0
		if algen > 55.0:
			algal_bloom_drain = pow((algen - 55.0) / 24.0, 1.45) * 1.15
		var base_o2_demand := 0.22 + 0.08 * (nutrient_load / 50.0)
		var d_env := (o2_production - base_o2_demand - algal_bloom_drain) * 2.2 + env_rate_sum
		# Sanfte Oberflächen-Diffusion Richtung 74% wenn Algen moderat sind
		if algen <= 58.0:
			d_env += (drift_target - env_value) * drift_rate
		env_value = clampf(env_value + d_env * dt, 0.0, 100.0)
		water_turbidity = clampf((algen - 18.0) / 72.0, 0.08, 0.96)
	else:
		var d_env := (drift_target - env_value) * drift_rate + env_rate_sum
		env_value = clampf(env_value + d_env * dt, 0.0, 100.0)
		water_turbidity = 0.0

	# 4. Gekoppelte Populationsdynamik berechnen
	var env_opt := float(env_cfg.get("optimal", 65.0))
	var env_min_safe := float(env_cfg.get("min_safe", 28.0))
	var env_ratio := clampf(env_value / maxf(env_opt, 1.0), 0.05, 1.25)

	var deltas: Dictionary = {}
	for sp in species_list:
		deltas[sp["id"]] = 0.0

	# 4a) Produzenten-Wachstum & Support-Beziehungen (z.B. Wildblumen -> Gras & Klee)
	for sp in species_list:
		var sid: String = sp["id"]
		if sp.get("tier", "") != "producer":
			continue
		var P := float(populations[sid])
		var K := float(sp.get("carrying_capacity", 100.0))
		var r := float(sp.get("growth_rate", 0.16)) * param_growth_mult * float(growth_mults.get(sid, 1.0))
		var sens := float(sp.get("env_sensitivity", 0.7)) * param_env_sensitivity_mult

		# Umweltwirkung auf Produzenten
		var env_effect := 1.0
		if is_aquatic_o2 and sid == "algen":
			# Algen boomen bei Nährstoff-Überschuss; gesunde Wasserpflanzen begrenzen übermäßige Algen bei wenig Dünger
			var wp_now := float(populations.get("wasserpflanzen", 50.0))
			var nutrient_comp := 1.0
			if nutrient_load < 12.0 and P > 40.0:
				nutrient_comp = clampf(1.0 - (wp_now / 100.0) * 0.42, 0.45, 1.0)
			env_effect = (1.0 + (nutrient_load / 32.0) * sens) * nutrient_comp
		elif is_aquatic_o2 and sid == "wasserpflanzen":
			# Starke Algentrübung nimmt Wasserpflanzen das Licht!
			var shade := 1.0 - maxf(0.0, water_turbidity - 0.35) * 0.95 * sens
			env_effect = clampf(shade, 0.18, 1.25)
		else:
			env_effect = lerpf(1.0, env_ratio, clampf(sens, 0.0, 1.3))

		# Gegenseitige Förderung (z.B. Bestäubung durch Wildblumen)
		var support_bonus := 0.0
		for other in species_list:
			for sup in other.get("supports", []):
				if sup.get("target", "") == sid:
					support_bonus += float(sup.get("bonus", 0.0)) * (float(populations[other["id"]]) / 100.0)

		var logistic := (r * env_effect + support_bonus) * P * (1.0 - P / maxf(K, 1.0))
		# Sehr kleine Samenbank/Sporen, solange Umwelt nicht extrem kollabiert ist & P > 0.5
		var seed_regrow := 0.0
		if P > 0.4 and env_effect > 0.35:
			seed_regrow = 0.18 * env_effect
		var decay := float(sp.get("decay_rate", 0.015)) * float(decay_mults.get(sid, 1.0)) * P
		# Wenn Wasserpflanzen dominieren und wenig Dünger da ist, sinken überschüssige Algen (>42%) wieder ab
		if is_aquatic_o2 and sid == "algen" and nutrient_load < 10.0 and P > 42.0:
			var wp_dom := float(populations.get("wasserpflanzen", 0.0))
			if wp_dom > 55.0:
				decay += 0.042 * ((wp_dom - 55.0) / 45.0) * P

		deltas[sid] = float(deltas[sid]) + logistic + seed_regrow - decay
		species_energy[sid] = clampf(P * (0.7 + 0.3 * clampf(env_effect, 0.2, 1.1)), 0.0, 100.0)

	# 4b) Konsumenten (Primär & Sekundär) — Holling Type II Fress-/Jagdfunktion
	for sp in species_list:
		var sid: String = sp["id"]
		var tier: String = sp.get("tier", "primary")
		if tier == "producer":
			continue

		var N := float(populations[sid])
		if N <= 0.001:
			species_energy[sid] = 0.0
			continue

		var K_N := float(sp.get("carrying_capacity", 60.0))
		var decay_base := float(sp.get("decay_rate", 0.06)) * param_energy_need_mult * float(decay_mults.get(sid, 1.0))
		var hunt_mult := param_hunt_radius_mult if tier == "secondary" else 1.0
		var ev_growth := float(growth_mults.get(sid, 1.0))

		var total_gain_rate := 0.0
		var eats_list: Array = sp.get("eats", [])

		for edge in eats_list:
			var target_id: String = edge["target"]
			var F := float(populations.get(target_id, 0.0))
			if F <= 0.001:
				continue
			var rate := float(edge.get("rate", 0.08)) * hunt_mult * ev_growth
			var half_sat := float(edge.get("half_sat", 25.0))
			var gain := float(edge.get("gain", 1.0))

			# Pro-Individuum-Aufnahme (Holling II)
			var intake := rate * (F / (F + half_sat))
			total_gain_rate += intake * gain

			# Verlust beim gefressenen Knoten
			var target_sp: Dictionary = species_map.get(target_id, {})
			var target_is_producer := str(target_sp.get("tier", "")) == "producer"
			var loss_scale := 1.0 if target_is_producer else 2.25
			var target_loss := intake * N * loss_scale
			deltas[target_id] = float(deltas[target_id]) - target_loss

		# Umweltstress (z.B. O2-Mangel im Teich oder extreme Dürre/Kälte)
		var env_stress := 0.0
		var sens := float(sp.get("env_sensitivity", 0.2)) * param_env_sensitivity_mult
		if env_value < env_min_safe:
			var deficit := (env_min_safe - env_value) / maxf(env_min_safe, 1.0)
			if is_aquatic_o2 and sp.get("aquatic_breather", false):
				# Fische & Hechte ersticken stark bei O2-Mangel ("Umkippen"!)
				env_stress = pow(deficit, 1.35) * 0.26 * maxf(sens, 0.8)
			else:
				env_stress = deficit * 0.09 * sens

		var crowding := 0.014 * (N / maxf(K_N, 1.0))
		var net_rate := total_gain_rate - decay_base - crowding - env_stress
		deltas[sid] = float(deltas[sid]) + N * net_rate

		# Energie-Balken für Steckbrief (0..100%)
		var target_energy := clampf(52.0 + (net_rate / maxf(decay_base, 0.03)) * 42.0 - env_stress * 220.0, 6.0, 100.0)
		species_energy[sid] = lerpf(float(species_energy.get(sid, 70.0)), target_energy, clampf(dt * 1.8, 0.0, 1.0))

	# 5. Deltas integrieren & Grenzwerte anwenden
	for sp in species_list:
		var sid: String = sp["id"]
		var cap := float(sp.get("carrying_capacity", 100.0)) * 1.15
		if sp.get("tier", "") == "producer":
			cap = 100.0
		var new_val := clampf(float(populations[sid]) + float(deltas[sid]) * dt, 0.0, cap)
		# Unter 0.35 bei Tieren bzw. 0.4 bei Pflanzen gilt als ausgestorben (0.0)
		if new_val < 0.35:
			new_val = 0.0
		populations[sid] = new_val

	# 5b. Gewässer: Umkippen-Meldung & sanfte natürliche Wiederbesiedlung nach Rettung
	if is_aquatic_o2:
		var alg_now := float(populations.get("algen", 0.0))
		var wf_now := float(populations.get("wasserfloh", 0.0))
		var rot_now := float(populations.get("rotauge", 0.0))
		var hecht_now := float(populations.get("hecht", 0.0))
		var all_fish_gone := (wf_now < 0.5 and rot_now < 0.5 and hecht_now < 0.5)

		if not _pond_tipped_alerted and (env_value < 28.0 or (all_fish_gone and alg_now > 58.0)):
			_pond_tipped_alerted = true
			emit_signal(
				"ecosystem_alert",
				"Achtung: Der Teich ist umgekippt!",
				"Zu viele Algen haben beim Absterben den Sauerstoff (O2) im Wasser verbraucht. Dadurch finden Wasserflöhe und Fische keine Luft mehr.\n\nVorschlag zur Rettung:\n1. Klicke auf „Belüftung / Frischwasser“ und „Schilf-Ufer anlegen“, um Algen abzubauen und Sauerstoff zurückzubringen.\n2. Sobald O2 wieder über 50 % steigt, kannst du links mit (+) neue Tiere einsetzen – oder sie kehren über Frischwasser langsam von selbst zurück."
			)
		elif _pond_tipped_alerted and env_value > 55.0 and alg_now < 52.0:
			_pond_tipped_alerted = false

		# Sanfte natürliche Wiederbesiedlung bei klarem, sauerstoffreichem Wasser
		if env_value > 52.0 and alg_now < 55.0:
			_recolonize_accum += dt
			if _recolonize_accum >= 4.0:
				_recolonize_accum = 0.0
				if wf_now < 0.5:
					populations["wasserfloh"] = 8.0
				elif rot_now < 0.5:
					populations["rotauge"] = 6.0
				elif hecht_now < 0.5 and rot_now >= 12.0:
					populations["hecht"] = 2.5
		else:
			_recolonize_accum = 0.0

	# 6. Verlauf & Trends alle 1.0 Simulationstage aufzeichnen
	if sim_day - _last_history_day >= 1.0 or _last_history_day < 0.0:
		for sp in species_list:
			var sid: String = sp["id"]
			var prev := float(prev_populations.get(sid, populations[sid]))
			var curr := float(populations[sid])
			var denom := maxf(prev, 4.0)
			trends[sid] = clampf((curr - prev) / denom * 4.5, -1.0, 1.0)
			prev_populations[sid] = curr
		_record_history_point()

	# 7. Dezente Mikro-Feedback-Signale für 3D-Herz-/Jagd-/Warn-Effekte
	_feedback_accum += dt
	if _feedback_accum >= 2.2:
		_feedback_accum = 0.0
		_emit_micro_feedback()

	# 8. Vorhersage-Stopp auswerten
	if not active_prediction.is_empty():
		if sim_day >= float(active_prediction["end_day"]):
			_resolve_prediction()

	# 9. Challenge-Fortschritt prüfen
	if is_challenge_mode and not challenge_completed and not challenge_failed:
		_update_challenge(dt)


func _record_history_point() -> void:
	_last_history_day = sim_day
	var point := {
		"day": sim_day,
		"env": env_value,
		"pops": populations.duplicate(),
	}
	history.append(point)
	if history.size() > MAX_HISTORY_POINTS:
		history.pop_front()
	emit_signal("history_recorded", point)


func _emit_micro_feedback() -> void:
	var env_cfg: Dictionary = habitat.get("env_factor", {})
	var min_safe := float(env_cfg.get("min_safe", 28.0))
	for sp in species_list:
		var sid: String = sp["id"]
		var val := float(populations.get(sid, 0.0))
		if val <= 0.5:
			continue
		var trend_val := float(trends.get(sid, 0.0))
		if env_value < min_safe and (sp.get("aquatic_breather", false) or sp.get("tier", "") == "producer"):
			emit_signal("micro_feedback", sid, "warn")
		elif trend_val > 0.28 and sp.get("tier", "") != "producer":
			emit_signal("micro_feedback", sid, "breed")
		elif sp.get("tier", "") == "secondary" and float(species_energy.get(sid, 60.0)) > 58.0:
			emit_signal("micro_feedback", sid, "hunt")


func can_trigger_event(event_id: String) -> bool:
	if is_challenge_mode:
		var allowed: Array = active_challenge.get("allowed_events", [])
		if not allowed.has(event_id):
			return false
	return float(event_cooldowns.get(event_id, 0.0)) <= 0.01


func get_event_cooldown(event_id: String) -> float:
	return maxf(0.0, float(event_cooldowns.get(event_id, 0.0)))


func trigger_event(event_id: String, bypass_restrictions: bool = false) -> bool:
	var ev := HabitatData.get_event_by_id(habitat, event_id)
	if ev.is_empty():
		return false
	if not bypass_restrictions and not can_trigger_event(event_id):
		return false

	var eff: Dictionary = ev.get("effects", {})
	if eff.has("env_delta"):
		env_value = clampf(env_value + float(eff["env_delta"]), 0.0, 100.0)
	if eff.has("nutrient_delta"):
		nutrient_load = clampf(nutrient_load + float(eff["nutrient_delta"]), 0.0, 100.0)
	for sid in eff.get("pop_multipliers", {}).keys():
		if populations.has(sid):
			populations[sid] = clampf(float(populations[sid]) * float(eff["pop_multipliers"][sid]), 0.0, 100.0)
	for sid in eff.get("pop_deltas", {}).keys():
		if populations.has(sid):
			var sp: Dictionary = species_map.get(sid, {})
			var cap := 100.0 if sp.get("tier", "") == "producer" else float(sp.get("carrying_capacity", 80.0)) * 1.15
			populations[sid] = clampf(float(populations[sid]) + float(eff["pop_deltas"][sid]), 0.0, cap)

	var dur := float(ev.get("duration_days", 14.0))
	if dur > 0.0:
		active_events.append({ "data": ev, "remaining_days": dur })
	event_cooldowns[event_id] = float(ev.get("cooldown_days", 12.0))
	_challenge_used_events[event_id] = int(_challenge_used_events.get(event_id, 0)) + 1

	if str(ev.get("weather", "none")) != "none":
		current_weather = str(ev.get("weather"))

	emit_signal("event_started", ev)
	emit_signal("state_updated")
	return true


func adjust_species(species_id: String, delta_amount: float) -> void:
	if is_challenge_mode or not populations.has(species_id):
		return
	var sp: Dictionary = species_map.get(species_id, {})
	var cap := 100.0 if sp.get("tier", "") == "producer" else float(sp.get("carrying_capacity", 80.0)) * 1.15
	populations[species_id] = clampf(float(populations[species_id]) + delta_amount, 0.0, cap)
	emit_signal("state_updated")


func set_env_value(new_val: float) -> void:
	if is_challenge_mode:
		return
	env_value = clampf(new_val, 0.0, 100.0)
	emit_signal("state_updated")


func start_prediction(event_data: Dictionary, guess: String) -> void:
	var pred: Dictionary = event_data.get("prediction", {})
	if pred.is_empty():
		return
	var target_id: String = str(pred.get("target_species", ""))
	active_prediction = {
		"event_id": str(event_data.get("id", "")),
		"event_name": str(event_data.get("name", "")),
		"target_species": target_id,
		"guess": guess, # "up", "down", "same"
		"start_day": sim_day,
		"end_day": sim_day + PREDICTION_HORIZON_DAYS,
		"start_value": float(populations.get(target_id, 0.0)),
		"prediction_data": pred,
	}


func _resolve_prediction() -> void:
	var pred := active_prediction.duplicate(true)
	active_prediction.clear()

	var target_id: String = pred["target_species"]
	var start_val := float(pred["start_value"])
	var end_val := float(populations.get(target_id, 0.0))
	var rel_change := (end_val - start_val) / maxf(start_val, 5.0)

	var actual_trend := "same"
	if rel_change >= 0.10:
		actual_trend = "up"
	elif rel_change <= -0.10:
		actual_trend = "down"

	var guess: String = pred["guess"]
	var expected: String = str(pred["prediction_data"].get("expected_trend", actual_trend))
	# Fair: zählt als Treffer, wenn Vermutung mit tatsächlicher Entwicklung (oder biologischer Kernrichtung) übereinstimmt
	var matched := (guess == actual_trend)
	predictions_total += 1
	if matched:
		predictions_correct += 1

	var result := {
		"event_name": pred["event_name"],
		"target_species": target_id,
		"guess": guess,
		"actual_trend": actual_trend,
		"expected_trend": expected,
		"start_value": start_val,
		"end_value": end_val,
		"matched": matched,
		"prediction_data": pred["prediction_data"],
	}
	prediction_log.append(result)
	emit_signal("prediction_ready", result)


func _update_challenge(dt: float) -> void:
	var goal_type: String = str(active_challenge.get("goal_type", "survive_days"))
	var target_days := float(active_challenge.get("target_days", 60.0))
	var min_sp := float(active_challenge.get("min_species", 1.0))

	# Prüfe Aussterben (außer Arten, die per Override auf 0 gestartet sind)
	var overrides: Dictionary = active_challenge.get("initial_overrides", {})
	if min_sp > 0.0:
		for sp in species_list:
			var sid: String = sp["id"]
			if overrides.has(sid) and float(overrides[sid]) <= 0.0:
				continue
			if float(populations.get(sid, 0.0)) < min_sp:
				challenge_failed = true
				is_running = false
				emit_signal("challenge_finished", false, "%s ist leider ausgestorben." % sp["name"])
				_emit_challenge_status()
				return

	# Umwelt-Untergrenze (z.B. Gewässer O2 > 40% ab Tag 10 oder durchgehend)
	if active_challenge.has("min_env"):
		var min_env := float(active_challenge["min_env"])
		var grace_day := float(active_challenge.get("min_env_grace_day", 0.0))
		if sim_day >= grace_day and env_value < min_env:
			challenge_failed = true
			is_running = false
			var env_name := str(habitat.get("env_factor", {}).get("name_entdecker", "Umweltfaktor"))
			emit_signal("challenge_finished", false, "%s ist unter %d %% gefallen!" % [env_name, int(min_env)])
			_emit_challenge_status()
			return

	# Max-Bestand-Grenzen (z.B. Stadtfest ohne Rattenexplosion)
	if active_challenge.has("max_species_limits"):
		var limits: Dictionary = active_challenge["max_species_limits"]
		for sid in limits.keys():
			if float(populations.get(sid, 0.0)) > float(limits[sid]):
				challenge_failed = true
				is_running = false
				var sp_name := str(species_map.get(sid, {}).get("name", sid))
				emit_signal("challenge_finished", false, "Zu viele %s (über %d)!" % [sp_name, int(limits[sid])])
				_emit_challenge_status()
				return

	match goal_type:
		"survive_days", "survive_event":
			# Optional: Erforderliches Ereignis muss ausgelöst worden sein (z.B. Pocket-Park anlegen)
			var req_ev := str(active_challenge.get("required_event", ""))
			if req_ev.is_empty() or int(_challenge_used_events.get(req_ev, 0)) > 0:
				_challenge_stable_days += dt
			if _challenge_stable_days >= target_days:
				challenge_completed = true
				is_running = false
				emit_signal("challenge_finished", true, "Aufgabe erfolgreich gemeistert!")
		"regulate_species":
			var target_sp := str(active_challenge.get("regulate_target_species", ""))
			var max_val := float(active_challenge.get("regulate_max_value", 25.0))
			if float(populations.get(target_sp, 999.0)) <= max_val:
				_challenge_stable_days += dt
			else:
				_challenge_stable_days = maxf(0.0, _challenge_stable_days - dt * 0.5)
			if _challenge_stable_days >= target_days:
				challenge_completed = true
				is_running = false
				emit_signal("challenge_finished", true, "Bestand nachhaltig und natürlich reguliert!")
		"observe_and_answer":
			var req_ev2 := str(active_challenge.get("required_event", ""))
			if req_ev2.is_empty() or int(_challenge_used_events.get(req_ev2, 0)) > 0:
				_challenge_stable_days += dt
			if _challenge_stable_days >= target_days and not challenge_quiz_shown:
				challenge_quiz_shown = true
				is_running = false
				emit_signal("challenge_quiz_triggered", active_challenge)

	_emit_challenge_status()


func complete_challenge_quiz(correct: bool) -> void:
	if not is_challenge_mode or challenge_completed:
		return
	if correct:
		challenge_completed = true
		emit_signal("challenge_finished", true, "Klasse ausgewertet und Aufgabe gelöst!")
		_emit_challenge_status()


func _emit_challenge_status() -> void:
	var target_days := maxf(1.0, float(active_challenge.get("target_days", 60.0)))
	var progress := clampf(_challenge_stable_days / target_days, 0.0, 1.0)
	emit_signal("challenge_updated", {
		"title": str(active_challenge.get("title", "")),
		"progress": progress,
		"current_days": _challenge_stable_days,
		"target_days": target_days,
		"completed": challenge_completed,
		"failed": challenge_failed,
		"required_event": str(active_challenge.get("required_event", "")),
		"required_event_done": int(_challenge_used_events.get(str(active_challenge.get("required_event", "")), 0)) > 0,
	})


func build_csv_export() -> String:
	var headers := ["Tag", str(habitat.get("env_factor", {}).get("name_forscher", "Umweltfaktor"))]
	var ids: Array[String] = []
	for sp in species_list:
		ids.append(str(sp["id"]))
		headers.append(str(sp["name"]))
	var lines: Array[String] = [";".join(headers)]
	for pt in history:
		var row: Array[String] = ["%.1f" % float(pt["day"]), "%.1f" % float(pt["env"])]
		var pops: Dictionary = pt["pops"]
		for sid in ids:
			row.append("%.1f" % float(pops.get(sid, 0.0)))
		lines.append(";".join(row))
	return "\n".join(lines) + "\n"
