"""
Erzeugt alle 6 Low-Poly-3D-Assets für den Lebensraum GEWÄSSER (Teich):
1. algencluster.glb       - Schwebendes Algen-Cluster
2. wasserpflanzen.glb     - Wasserpest / Unterwasserpflanzen
3. wasserfloh_schwarm.glb - Wasserfloh-Schwarm
4. rotauge.glb            - Kleinfisch / Rotauge (Child-Node: tail)
5. hecht.glb              - Hecht (Child-Node: tail)
6. graureiher.glb         - Graureiher (Child-Nodes: head, tail, wing_left, wing_right)
"""

import math
import os
import sys
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common_helpers import (
    clear_scene,
    make_material,
    create_multi_mat_mesh,
    bm_add_box,
    bm_add_cone,
    bm_add_icosphere,
    export_glb,
)


def build_algencluster() -> None:
    clear_scene()
    m_alg1 = make_material("AlgeHell", "#6BC244", roughness=0.80)
    m_alg2 = make_material("AlgeDunkel", "#3E8F36", roughness=0.82)
    mats = [m_alg1, m_alg2]

    bm = bmesh.new()
    blobs = [
        (0.0, 0.0, 0.14, 0.16, 0),
        (0.16, 0.09, 0.12, 0.11, 1),
        (-0.14, 0.12, 0.13, 0.12, 0),
        (0.09, -0.15, 0.11, 0.10, 1),
        (-0.12, -0.11, 0.12, 0.09, 0),
    ]
    for bx, by, bz, br, mi in blobs:
        bm_add_icosphere(bm, br, 1, (1.25, 1.15, 0.55), (bx, by, bz), mat_idx=mi)

    root = create_multi_mat_mesh("Algencluster", bm, mats)
    export_glb("algencluster.glb", [root], ground=True)


def build_wasserpflanzen() -> None:
    clear_scene()
    m_stem = make_material("WasserpflanzeGruen", "#2F8A4E", roughness=0.84)
    m_leaf = make_material("WasserpflanzeHell", "#4EB368", roughness=0.82)
    mats = [m_stem, m_leaf]

    bm = bmesh.new()
    stems = [
        (0.0, 0.0, 0.78, 5, 4),
        (0.14, 0.10, 0.64, -10, 8),
        (-0.15, 0.06, 0.70, 9, -10),
        (0.04, -0.14, 0.56, -8, -7),
    ]
    for sx, sy, h, rx, ry in stems:
        bm_add_cone(bm, 0.028, 0.012, h, 5, (sx, sy, h * 0.5), (rx, ry, 0), mat_idx=0)
        for level in (0.28, 0.52, 0.74):
            z = h * level
            for side in (-1.0, 1.0):
                bm_add_icosphere(bm, 0.06, 1, (1.4, 0.45, 0.25), (sx + side * 0.06, sy, z), (0, side * 24, 0), mat_idx=1)

    root = create_multi_mat_mesh("Wasserpflanzen", bm, mats)
    export_glb("wasserpflanzen.glb", [root], ground=True)


def build_wasserfloh_schwarm() -> None:
    clear_scene()
    m_body = make_material("Wasserfloh", "#E8B674", roughness=0.76)
    m_eye = make_material("WasserflohAuge", "#261E18", roughness=0.30)
    mats = [m_body, m_eye]

    bm = bmesh.new()
    # 5 kleine schwebende Wasserflöhe als gut erkennbarer Mini-Schwarm
    offsets = [
        (0.0, 0.0, 0.16),
        (0.16, 0.12, 0.24),
        (-0.15, 0.08, 0.12),
        (0.10, -0.14, 0.10),
        (-0.12, -0.12, 0.22),
    ]
    for ox, oy, oz in offsets:
        bm_add_icosphere(bm, 0.055, 1, (0.75, 1.15, 1.05), (ox, oy, oz), mat_idx=0)
        bm_add_icosphere(bm, 0.016, 1, (1, 1, 1), (ox, oy + 0.055, oz + 0.018), mat_idx=1)
        # Kleine Ruderantennen
        for sx in (-1.0, 1.0):
            bm_add_box(bm, (0.05, 0.012, 0.012), (ox + sx * 0.045, oy + 0.02, oz + 0.03), (0, 0, sx * 30), mat_idx=0)

    root = create_multi_mat_mesh("WasserflohSchwarm", bm, mats)
    export_glb("wasserfloh_schwarm.glb", [root], ground=True)


def build_rotauge() -> None:
    clear_scene()
    m_silver = make_material("RotaugeSilber", "#B8C9D4", roughness=0.72)
    m_back = make_material("RotaugeRuecken", "#56788C", roughness=0.78)
    m_fin = make_material("RotaugeFlosse", "#DE5935", roughness=0.78)
    m_eye = make_material("RotaugeAuge", "#D63A2C", roughness=0.30)
    mats = [m_silver, m_back, m_fin, m_eye]

    bm_body = bmesh.new()
    bm_add_icosphere(bm_body, 0.14, 1, (0.48, 1.65, 0.92), (0.0, 0.0, 0.14), mat_idx=0)
    bm_add_icosphere(bm_body, 0.10, 1, (0.42, 1.30, 0.45), (0.0, 0.0, 0.22), mat_idx=1)
    # Rote Rücken- und Brustflossen
    bm_add_cone(bm_body, 0.065, 0.010, 0.12, 4, (0.0, -0.02, 0.28), (-22, 0, 0), mat_idx=2)
    for sx in (-1.0, 1.0):
        bm_add_box(bm_body, (0.09, 0.07, 0.016), (sx * 0.075, 0.04, 0.10), (0, sx * -25, sx * -20), mat_idx=2)
        bm_add_icosphere(bm_body, 0.022, 1, (1, 1, 1), (sx * 0.052, 0.14, 0.17), mat_idx=3)
    body = create_multi_mat_mesh("Rotauge", bm_body, mats)

    # Schwanzflosse (Child 'tail' zum Schwimm-Wedeln)
    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.018, 0.095, 0.15, 4, (0.0, -0.08, 0.0), (90, 0, 0), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.21, 0.14), parent=body)

    export_glb("rotauge.glb", [body], ground=True)


def build_hecht() -> None:
    clear_scene()
    m_green = make_material("HechtGruen", "#4E7848", roughness=0.78)
    m_belly = make_material("HechtBauch", "#DFE6CC", roughness=0.80)
    m_stripe = make_material("HechtMuster", "#2F4E2E", roughness=0.82)
    m_fin = make_material("HechtFlosse", "#B86E3C", roughness=0.80)
    m_eye = make_material("HechtAuge", "#E8C635", roughness=0.28)
    mats = [m_green, m_belly, m_stripe, m_fin, m_eye]

    bm_body = bmesh.new()
    # Langer torpedoförmiger Raubfisch-Körper
    bm_add_icosphere(bm_body, 0.17, 1, (0.52, 2.55, 0.72), (0.0, 0.0, 0.14), mat_idx=0)
    bm_add_icosphere(bm_body, 0.12, 1, (0.48, 2.05, 0.44), (0.0, 0.0, 0.09), mat_idx=1)
    # Flache lange Hecht-Schnauze
    bm_add_box(bm_body, (0.12, 0.24, 0.08), (0.0, 0.44, 0.13), mat_idx=0, bevel=0.015)
    # Dunkle Rückenstreifen + weit hinten sitzende Rückenflosse
    bm_add_box(bm_body, (0.11, 0.46, 0.04), (0.0, 0.04, 0.25), mat_idx=2)
    bm_add_cone(bm_body, 0.075, 0.012, 0.13, 4, (0.0, -0.28, 0.26), (-25, 0, 0), mat_idx=3)
    for sx in (-1.0, 1.0):
        bm_add_box(bm_body, (0.12, 0.08, 0.018), (sx * 0.095, 0.14, 0.09), (0, sx * -20, sx * -25), mat_idx=3)
        bm_add_icosphere(bm_body, 0.025, 1, (1, 1, 1), (sx * 0.068, 0.31, 0.17), mat_idx=4)
    body = create_multi_mat_mesh("Hecht", bm_body, mats)

    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.024, 0.135, 0.22, 4, (0.0, -0.11, 0.0), (90, 0, 0), mat_idx=3)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.41, 0.14), parent=body)

    export_glb("hecht.glb", [body], ground=True)


def build_graureiher() -> None:
    clear_scene()
    m_grey = make_material("ReiherGrau", "#8E9BA8", roughness=0.84)
    m_white = make_material("ReiherWeiss", "#F4F6F8", roughness=0.86)
    m_dark = make_material("ReiherDunkel", "#343D47", roughness=0.85)
    m_beak = make_material("ReiherSchnabel", "#E8B538", roughness=0.74)
    m_eye = make_material("ReiherAuge", "#1D1E20", roughness=0.30)
    mats = [m_grey, m_white, m_dark, m_beak, m_eye]

    bm_body = bmesh.new()
    # Hohe schlanke Stelzbeine
    for sx in (-1.0, 1.0):
        bm_add_box(bm_body, (0.036, 0.038, 0.62), (sx * 0.07, 0.0, 0.31), mat_idx=3)
        bm_add_box(bm_body, (0.08, 0.12, 0.024), (sx * 0.07, 0.03, 0.012), mat_idx=3)
    # Schlanker Körper
    bm_add_icosphere(bm_body, 0.19, 1, (0.82, 1.48, 0.88), (0.0, 0.0, 0.72), (-14, 0, 0), mat_idx=0)
    bm_add_icosphere(bm_body, 0.14, 1, (0.78, 1.05, 0.75), (0.0, 0.06, 0.68), (-14, 0, 0), mat_idx=1)
    body = create_multi_mat_mesh("Graureiher", bm_body, mats)

    # Langer S-Hals + Kopf + spitzer Dolchschnabel (Child 'head')
    bm_head = bmesh.new()
    bm_add_cone(bm_head, 0.062, 0.045, 0.42, 6, (0.0, 0.04, 0.19), (-8, 0, 0), mat_idx=1)
    bm_add_icosphere(bm_head, 0.082, 1, (0.88, 1.15, 0.88), (0.0, 0.09, 0.42), mat_idx=1)
    # Schwarzer Schopf hinten am Kopf
    bm_add_cone(bm_head, 0.025, 0.006, 0.16, 4, (0.0, -0.04, 0.45), (72, 0, 0), mat_idx=2)
    # Spitzer gelber Fischfang-Schnabel
    bm_add_cone(bm_head, 0.032, 0.006, 0.26, 5, (0.0, 0.27, 0.41), (-94, 0, 0), mat_idx=3)
    for sx in (-1.0, 1.0):
        bm_add_icosphere(bm_head, 0.016, 1, (1, 1, 1), (sx * 0.058, 0.13, 0.44), mat_idx=4)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.22, 0.80), parent=body)

    # Angelegte Flügel (leicht klappbar)
    for side_name, sx in (("wing_left", -1.0), ("wing_right", 1.0)):
        bm_w = bmesh.new()
        bm_add_box(bm_w, (0.06, 0.40, 0.18), (sx * 0.03, -0.10, -0.02), (-14, 0, 0), mat_idx=0)
        bm_add_box(bm_w, (0.05, 0.16, 0.12), (sx * 0.03, -0.32, -0.06), (-14, 0, 0), mat_idx=2)
        create_multi_mat_mesh(side_name, bm_w, mats, location=(sx * 0.15, 0.04, 0.74), parent=body)

    bm_tail = bmesh.new()
    bm_add_box(bm_tail, (0.14, 0.18, 0.03), (0.0, -0.09, -0.02), (-18, 0, 0), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.25, 0.65), parent=body)

    export_glb("graureiher.glb", [body], ground=True)


def main() -> None:
    build_algencluster()
    build_wasserpflanzen()
    build_wasserfloh_schwarm()
    build_rotauge()
    build_hecht()
    build_graureiher()


if __name__ == "__main__":
    main()
