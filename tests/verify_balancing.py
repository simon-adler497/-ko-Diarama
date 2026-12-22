#!/usr/bin/env python3
"""
Exakter Python-Spiegel von SimulationManager._step_fixed() zum automatisierten
Balancing-, Event-Vorhersage- und Challenge-Test aller Lebensraum-JSONs.
"""

import json
import math
import os
import sys

DATA_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "godot_project", "data")
)
SIM_DT = 0.05


def clamp(v: float, lo: float, hi: float) -> float:
    return max(lo, min(hi, v))


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


class SimMirror:
    def __init__(self, hab: dict, overrides: dict | None = None):
        self.hab = hab
        self.species_list = hab["species"]
        self.species_map = {sp["id"]: sp for sp in self.species_list}
        self.env_cfg = hab["env_factor"]
        self.env_value = float(self.env_cfg.get("initial", 65.0))
        self.nutrient_load = 0.0
        self.water_turbidity = 0.12
        self.pops = {sp["id"]: float(sp["initial"]) for sp in self.species_list}
        self.active_events = []
        self.sim_day = 0.0
        if overrides:
            for k, v in overrides.items():
                if k == "env":
                    self.env_value = float(v)
                elif k == "nutrient_load":
                    self.nutrient_load = float(v)
                elif k in self.pops:
                    self.pops[k] = float(v)

    def trigger_event(self, event_id: str) -> None:
        ev = next((e for e in self.hab["events"] if e["id"] == event_id), None)
        if not ev:
            return
        eff = ev.get("effects", {})
        if "env_delta" in eff:
            self.env_value = clamp(self.env_value + float(eff["env_delta"]), 0.0, 100.0)
        if "nutrient_delta" in eff:
            self.nutrient_load = clamp(self.nutrient_load + float(eff["nutrient_delta"]), 0.0, 100.0)
        for sid, mult in eff.get("pop_multipliers", {}).items():
            if sid in self.pops:
                self.pops[sid] = clamp(self.pops[sid] * float(mult), 0.0, 100.0)
        for sid, delta in eff.get("pop_deltas", {}).items():
            if sid in self.pops:
                sp = self.species_map[sid]
                cap = 100.0 if sp["tier"] == "producer" else float(sp["carrying_capacity"]) * 1.15
                self.pops[sid] = clamp(self.pops[sid] + float(delta), 0.0, cap)
        dur = float(ev.get("duration_days", 14.0))
        if dur > 0.0:
            self.active_events.append({"data": ev, "remaining": dur})

    def step(self, dt: float = SIM_DT) -> None:
        self.sim_day += dt
        growth_mults = {}
        decay_mults = {}
        env_rate_sum = 0.0
        rem = []
        for entry in self.active_events:
            entry["remaining"] -= dt
            eff = entry["data"].get("effects", {})
            env_rate_sum += float(eff.get("env_rate", 0.0))
            if "nutrient_rate" in eff:
                self.nutrient_load = clamp(self.nutrient_load + float(eff["nutrient_rate"]) * dt, 0.0, 100.0)
            for sid, m in eff.get("growth_multipliers", {}).items():
                growth_mults[sid] = growth_mults.get(sid, 1.0) * float(m)
            for sid, m in eff.get("decay_multipliers", {}).items():
                decay_mults[sid] = decay_mults.get(sid, 1.0) * float(m)
            if entry["remaining"] > 0.0:
                rem.append(entry)
        self.active_events = rem

        drift_target = float(self.env_cfg.get("natural_drift_target", 62.0))
        drift_rate = float(self.env_cfg.get("natural_drift_rate", 0.03))
        is_aquatic_o2 = bool(self.env_cfg.get("algal_bloom_o2_mechanic", False))

        if is_aquatic_o2:
            algen = self.pops.get("algen", 30.0)
            wp = self.pops.get("wasserpflanzen", 55.0)
            plant_uptake = 0.55 + 0.55 * (wp / 100.0)
            self.nutrient_load = max(0.0, self.nutrient_load - plant_uptake * dt)
            o2_prod = 0.32 * (wp / 60.0) + 0.16
            bloom_drain = ((algen - 55.0) / 24.0) ** 1.45 * 1.15 if algen > 55.0 else 0.0
            base_dem = 0.22 + 0.08 * (self.nutrient_load / 50.0)
            d_env = (o2_prod - base_dem - bloom_drain) * 2.2 + env_rate_sum
            if algen <= 58.0:
                d_env += (drift_target - self.env_value) * drift_rate
            self.env_value = clamp(self.env_value + d_env * dt, 0.0, 100.0)
            self.water_turbidity = clamp((algen - 18.0) / 72.0, 0.08, 0.96)
        else:
            d_env = (drift_target - self.env_value) * drift_rate + env_rate_sum
            self.env_value = clamp(self.env_value + d_env * dt, 0.0, 100.0)

        env_opt = float(self.env_cfg.get("optimal", 65.0))
        env_min_safe = float(self.env_cfg.get("min_safe", 28.0))
        env_ratio = clamp(self.env_value / max(env_opt, 1.0), 0.05, 1.25)

        deltas = {sp["id"]: 0.0 for sp in self.species_list}

        for sp in self.species_list:
            sid = sp["id"]
            if sp["tier"] != "producer":
                continue
            P = self.pops[sid]
            K = float(sp.get("carrying_capacity", 100.0))
            r = float(sp.get("growth_rate", 0.16)) * growth_mults.get(sid, 1.0)
            sens = float(sp.get("env_sensitivity", 0.7))
            if is_aquatic_o2 and sid == "algen":
                wp_now = self.pops.get("wasserpflanzen", 50.0)
                nutrient_comp = clamp(1.0 - (wp_now / 100.0) * 0.42, 0.45, 1.0) if (self.nutrient_load < 12.0 and P > 40.0) else 1.0
                env_effect = (1.0 + (self.nutrient_load / 32.0) * sens) * nutrient_comp
            elif is_aquatic_o2 and sid == "wasserpflanzen":
                shade = 1.0 - max(0.0, self.water_turbidity - 0.35) * 0.95 * sens
                env_effect = clamp(shade, 0.18, 1.25)
            else:
                env_effect = lerp(1.0, env_ratio, clamp(sens, 0.0, 1.3))
            sup_bonus = 0.0
            for other in self.species_list:
                for sup in other.get("supports", []):
                    if sup["target"] == sid:
                        sup_bonus += float(sup["bonus"]) * (self.pops[other["id"]] / 100.0)
            logistic = (r * env_effect + sup_bonus) * P * (1.0 - P / max(K, 1.0))
            seed = 0.18 * env_effect if (P > 0.4 and env_effect > 0.35) else 0.0
            decay = float(sp.get("decay_rate", 0.015)) * decay_mults.get(sid, 1.0) * P
            if is_aquatic_o2 and sid == "algen" and self.nutrient_load < 10.0 and P > 42.0:
                wp_dom = self.pops.get("wasserpflanzen", 0.0)
                if wp_dom > 55.0:
                    decay += 0.042 * ((wp_dom - 55.0) / 45.0) * P
            deltas[sid] += logistic + seed - decay

        for sp in self.species_list:
            sid = sp["id"]
            if sp["tier"] == "producer":
                continue
            N = self.pops[sid]
            if N <= 0.001:
                continue
            K_N = float(sp.get("carrying_capacity", 60.0))
            decay_base = float(sp.get("decay_rate", 0.06)) * decay_mults.get(sid, 1.0)
            ev_growth = growth_mults.get(sid, 1.0)
            total_gain = 0.0
            for edge in sp.get("eats", []):
                tid = edge["target"]
                F = self.pops.get(tid, 0.0)
                if F <= 0.001:
                    continue
                intake = float(edge["rate"]) * ev_growth * (F / (F + float(edge.get("half_sat", 25.0))))
                total_gain += intake * float(edge.get("gain", 1.0))
                loss_scale = 1.0 if self.species_map[tid]["tier"] == "producer" else 2.25
                deltas[tid] -= intake * N * loss_scale

            env_stress = 0.0
            sens = float(sp.get("env_sensitivity", 0.2))
            if self.env_value < env_min_safe:
                deficit = (env_min_safe - self.env_value) / max(env_min_safe, 1.0)
                if is_aquatic_o2 and sp.get("aquatic_breather", False):
                    env_stress = (deficit ** 1.35) * 0.26 * max(sens, 0.8)
                else:
                    env_stress = deficit * 0.09 * sens
            crowding = 0.014 * (N / max(K_N, 1.0))
            deltas[sid] += N * (total_gain - decay_base - crowding - env_stress)

        for sp in self.species_list:
            sid = sp["id"]
            cap = 100.0 if sp["tier"] == "producer" else float(sp["carrying_capacity"]) * 1.15
            nv = clamp(self.pops[sid] + deltas[sid] * dt, 0.0, cap)
            if nv < 0.35:
                nv = 0.0
            self.pops[sid] = nv

    def run_days(self, days: float) -> None:
        steps = int(round(days / SIM_DT))
        for _ in range(steps):
            self.step(SIM_DT)


def verify_habitat(hid: str) -> bool:
    path = os.path.join(DATA_DIR, f"{hid}.json")
    with open(path, "r", encoding="utf-8") as f:
        hab = json.load(f)

    print(f"\n=== BALANCING CHECK: {hab['name'].upper()} ({hid}) ===")
    ok = True

    # 1. 240 Tage Gleichgewicht (= 96s auf 2x!)
    sim = SimMirror(hab)
    mins = {k: v for k, v in sim.pops.items()}
    maxs = {k: v for k, v in sim.pops.items()}
    env_min, env_max = sim.env_value, sim.env_value
    for _ in range(240):
        sim.run_days(1.0)
        for k, v in sim.pops.items():
            mins[k] = min(mins[k], v)
            maxs[k] = max(maxs[k], v)
        env_min = min(env_min, sim.env_value)
        env_max = max(env_max, sim.env_value)

    print(f"  240-Tage-Gleichgewicht | Umwelt: {env_min:.1f}% .. {env_max:.1f}% (Ende {sim.env_value:.1f}%)")
    for sp in hab["species"]:
        sid = sp["id"]
        extinct = mins[sid] < 1.0
        if extinct:
            ok = False
        status = "FAIL(AUSGESTORBEN)" if extinct else "OK"
        print(f"    - {sp['name']:18s}: min={mins[sid]:5.1f}  max={maxs[sid]:5.1f}  end={sim.pops[sid]:5.1f}  [{status}]")

    # 2. Event-Vorhersage-Checks (16 Tage nach Event)
    print("  Event-Vorhersagen (nach 16 Tagen):")
    for ev in hab["events"]:
        pred = ev.get("prediction", {})
        if not pred:
            continue
        esim = SimMirror(hab)
        esim.run_days(5.0)
        tid = pred["target_species"]
        v0 = esim.pops[tid]
        esim.trigger_event(ev["id"])
        esim.run_days(16.0)
        v1 = esim.pops[tid]
        rel = (v1 - v0) / max(v0, 5.0)
        actual = "up" if rel >= 0.10 else ("down" if rel <= -0.10 else "same")
        expected = pred["expected_trend"]
        match_str = "OK" if actual == expected else f"MISMATCH (erwartet {expected}, ist {actual})"
        if actual != expected:
            ok = False
        print(f"    - {ev['name']:24s} -> {tid:14s}: {v0:5.1f} -> {v1:5.1f} ({rel*100:+5.1f}%) [{match_str}]")

    # 3. Spezialcheck Gewässer: Überdüngung -> Umkippen ohne Rettung vs. Rettung mit Belüftung + Schilf-Ufer
    if hid == "gewaesser":
        unmit = SimMirror(hab, {"env": 68.0, "algen": 36.0})
        unmit.run_days(4.0)
        unmit.trigger_event("ueberduengung")
        min_o2_unmit = 100.0
        for _ in range(46):
            unmit.run_days(1.0)
            min_o2_unmit = min(min_o2_unmit, unmit.env_value)
        saved = SimMirror(hab, {"env": 68.0, "algen": 36.0})
        saved.run_days(4.0)
        saved.trigger_event("ueberduengung")
        saved.run_days(3.0)
        saved.trigger_event("belueftung")
        saved.trigger_event("schilf_ufer")
        min_o2_saved = 100.0
        for d in range(43):
            saved.run_days(1.0)
            if d == 14:
                saved.trigger_event("belueftung")
            min_o2_saved = min(min_o2_saved, saved.env_value)
        umkippen_ok = (min_o2_unmit < 35.0) and (min_o2_saved > 40.0)
        if not umkippen_ok:
            ok = False
        print(
            f"  Umkippen-Mechanik: ohne Hilfe min O2={min_o2_unmit:.1f}% (<35%), "
            f"mit Rettung min O2={min_o2_saved:.1f}% (>40%) [{'OK' if umkippen_ok else 'FAIL'}]"
        )

        # Test 3b: Kompletter Kollaps (alle Tiere tot, Algen 92%, O2 5%) -> Rettung durch Belüftung + Schilf-Ufer!
        rec = SimMirror(hab, {"env": 5.0, "algen": 92.0, "wasserpflanzen": 45.0, "wasserfloh": 0.0, "rotauge": 0.0, "hecht": 0.0, "nutrient_load": 40.0})
        rec.trigger_event("belueftung")
        rec.trigger_event("schilf_ufer")
        rec.run_days(25.0)
        rec_ok = (rec.env_value > 55.0) and (rec.pops["algen"] < 55.0)
        if not rec_ok:
            ok = False
        print(
            f"  Rettung nach Total-Kollaps: nach 25T O2={rec.env_value:.1f}% (>55%), "
            f"Algen={rec.pops['algen']:.1f}% (<55%) [{'OK' if rec_ok else 'FAIL'}]"
        )

    return ok


def main() -> None:
    targets = sys.argv[1:] if len(sys.argv) > 1 else ["wiese"]
    all_ok = True
    for hid in targets:
        if not verify_habitat(hid):
            all_ok = False
    print("\nGESAMTERGEBNIS:", "ALLE CHECKS BESTANDEN" if all_ok else "ANPASSUNGEN NÖTIG")
    sys.exit(0 if all_ok else 1)


if __name__ == "__main__":
    main()
