"""
Erzeugt alle 6 Low-Poly-3D-Assets für den Lebensraum STADT:
1. parkgruen.glb            - Parkgrün & Samenbeet
2. muelltonne_essensreste.glb - Mülltonne & Essensreste
3. stadttaube.glb           - Stadttaube (Child-Nodes: head, tail, wing_left, wing_right)
4. wanderratte.glb          - Wanderratte (Child-Nodes: head, tail)
5. wanderfalke.glb          - Wanderfalke (Child-Nodes: head, tail, wing_left, wing_right)
6. steinmarder.glb          - Steinmarder (Child-Nodes: head, tail)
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


def build_parkgruen() -> None:
    clear_scene()
    m_planter = make_material("BeetStein", "#A69E92", roughness=0.88)
    m_shrub = make_material("ParkStrauch", "#5BA84A", roughness=0.84)
    m_bloom = make_material("ParkBluete", "#F2C641", roughness=0.80)
    m_seed = make_material("ParkSamen", "#D9A86C", roughness=0.86)
    mats = [m_planter, m_shrub, m_bloom, m_seed]

    bm = bmesh.new()
    bm_add_box(bm, (0.56, 0.56, 0.14), (0.0, 0.0, 0.07), mat_idx=0, bevel=0.02)
    bm_add_icosphere(bm, 0.22, 1, (1.1, 1.0, 0.9), (0.0, 0.0, 0.28), mat_idx=1)
    bm_add_icosphere(bm, 0.16, 1, (1.0, 1.0, 0.85), (0.16, 0.10, 0.24), mat_idx=1)
    bm_add_icosphere(bm, 0.15, 1, (1.0, 1.0, 0.85), (-0.15, -0.10, 0.23), mat_idx=1)
    for fx, fy, fz in [(0.08, 0.14, 0.42), (-0.12, 0.05, 0.36), (0.14, -0.09, 0.34)]:
        bm_add_icosphere(bm, 0.048, 1, (1, 1, 0.7), (fx, fy, fz), mat_idx=2)
    for sx, sy in [(0.34, 0.12), (-0.32, -0.14), (0.28, -0.22)]:
        bm_add_icosphere(bm, 0.032, 1, (1.2, 0.8, 0.6), (sx, sy, 0.025), mat_idx=3)

    root = create_multi_mat_mesh("Parkgruen", bm, mats)
    export_glb("parkgruen.glb", [root], ground=True)


def build_muelltonne_essensreste() -> None:
    clear_scene()
    m_bin = make_material("MuelltonneGruen", "#3A5F47", roughness=0.82)
    m_lid = make_material("MuellDeckel", "#2D4235", roughness=0.80)
    m_bag = make_material("MuellBeutel", "#4E5966", roughness=0.78)
    m_bread = make_material("EssensrestBrot", "#D69E56", roughness=0.86)
    m_apple = make_material("EssensrestApfel", "#D4483B", roughness=0.78)
    mats = [m_bin, m_lid, m_bag, m_bread, m_apple]

    bm = bmesh.new()
    # Stilisierte Mülltonne (leicht schräger Deckel)
    bm_add_box(bm, (0.34, 0.34, 0.48), (0.0, 0.0, 0.24), mat_idx=0, bevel=0.02)
    bm_add_box(bm, (0.38, 0.38, 0.07), (0.0, -0.02, 0.52), (14, 0, 0), mat_idx=1, bevel=0.015)
    # Kleiner Müllsack + Essensreste daneben
    bm_add_icosphere(bm, 0.13, 1, (1.05, 1.0, 0.85), (0.28, 0.08, 0.11), mat_idx=2)
    bm_add_box(bm, (0.13, 0.08, 0.05), (-0.25, 0.16, 0.025), (0, 0, 22), mat_idx=3)
    bm_add_icosphere(bm, 0.045, 1, (1, 1, 1), (-0.22, -0.16, 0.045), mat_idx=4)

    root = create_multi_mat_mesh("MuelltonneEssensreste", bm, mats)
    export_glb("muelltonne_essensreste.glb", [root], ground=True)


def build_stadttaube() -> None:
    clear_scene()
    m_grey = make_material("TaubeGrau", "#8C96A0", roughness=0.84)
    m_neck = make_material("TaubeHals", "#4B7D6E", roughness=0.76)
    m_dark = make_material("TaubeFluegel", "#4B525A", roughness=0.85)
    m_feet = make_material("TaubeFuss", "#D67A72", roughness=0.82)
    m_eye = make_material("TaubeAuge", "#E88B2E", roughness=0.30)
    mats = [m_grey, m_neck, m_dark, m_feet, m_eye]

    bm_body = bmesh.new()
    bm_add_icosphere(bm_body, 0.15, 1, (0.85, 1.32, 0.88), (0.0, 0.0, 0.18), mat_idx=0)
    bm_add_cone(bm_body, 0.09, 0.065, 0.12, 6, (0.0, 0.13, 0.25), (-18, 0, 0), mat_idx=1)
    for sx in (-1.0, 1.0):
        bm_add_box(bm_body, (0.03, 0.07, 0.09), (sx * 0.055, 0.0, 0.045), mat_idx=3)
    body = create_multi_mat_mesh("Stadttaube", bm_body, mats)

    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.075, 1, (0.95, 1.05, 0.95), (0.0, 0.03, 0.04), mat_idx=1)
    bm_add_cone(bm_head, 0.025, 0.008, 0.08, 5, (0.0, 0.12, 0.03), (-90, 0, 0), mat_idx=2)
    for sx in (-1.0, 1.0):
        bm_add_icosphere(bm_head, 0.015, 1, (1, 1, 1), (sx * 0.055, 0.06, 0.05), mat_idx=4)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.17, 0.30), parent=body)

    for side_name, sx in (("wing_left", -1.0), ("wing_right", 1.0)):
        bm_w = bmesh.new()
        bm_add_box(bm_w, (0.24, 0.18, 0.032), (sx * 0.12, -0.02, 0.0), (0, sx * -6, 0), mat_idx=0)
        bm_add_box(bm_w, (0.14, 0.14, 0.026), (sx * 0.28, -0.05, 0.01), (0, sx * -10, 0), mat_idx=2)
        create_multi_mat_mesh(side_name, bm_w, mats, location=(sx * 0.11, 0.02, 0.21), parent=body)

    bm_tail = bmesh.new()
    bm_add_box(bm_tail, (0.16, 0.18, 0.025), (0.0, -0.10, 0.0), (8, 0, 0), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.18, 0.17), parent=body)

    export_glb("stadttaube.glb", [body], ground=True)


def build_wanderratte() -> None:
    clear_scene()
    m_fur = make_material("RatteFell", "#6B625C", roughness=0.88)
    m_belly = make_material("RatteBauch", "#A89E94", roughness=0.88)
    m_pink = make_material("RatteRosa", "#CFA0A4", roughness=0.82)
    m_eye = make_material("RatteAuge", "#171616", roughness=0.30)
    mats = [m_fur, m_belly, m_pink, m_eye]

    bm_body = bmesh.new()
    bm_add_icosphere(bm_body, 0.16, 1, (0.85, 1.38, 0.80), (0.0, 0.0, 0.13), mat_idx=0)
    bm_add_icosphere(bm_body, 0.11, 1, (0.80, 1.10, 0.55), (0.0, 0.0, 0.09), mat_idx=1)
    for sx in (-1.0, 1.0):
        for fy in (-0.11, 0.12):
            bm_add_box(bm_body, (0.045, 0.07, 0.05), (sx * 0.085, fy, 0.025), mat_idx=2)
    body = create_multi_mat_mesh("Wanderratte", bm_body, mats)

    bm_head = bmesh.new()
    bm_add_cone(bm_head, 0.095, 0.028, 0.22, 6, (0.0, 0.10, 0.01), (-86, 0, 0), mat_idx=0)
    bm_add_icosphere(bm_head, 0.024, 1, (1, 1, 1), (0.0, 0.21, 0.01), mat_idx=2)
    for sx in (-1.0, 1.0):
        bm_add_icosphere(bm_head, 0.042, 1, (0.85, 0.35, 0.90), (sx * 0.072, 0.01, 0.08), (0, 0, sx * 20), mat_idx=2)
        bm_add_icosphere(bm_head, 0.018, 1, (1, 1, 1), (sx * 0.058, 0.10, 0.04), mat_idx=3)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.19, 0.14), parent=body)

    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.024, 0.008, 0.34, 5, (0.0, -0.17, 0.0), (86, 0, 0), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.20, 0.09), parent=body)

    export_glb("wanderratte.glb", [body], ground=True)


def build_wanderfalke() -> None:
    clear_scene()
    m_slate = make_material("FalkeSchiefer", "#4D5E70", roughness=0.84)
    m_chest = make_material("FalkeBrust", "#EFE9DC", roughness=0.86)
    m_mask = make_material("FalkeMaske", "#262C33", roughness=0.84)
    m_beak = make_material("FalkeGelb", "#E6B532", roughness=0.72)
    mats = [m_slate, m_chest, m_mask, m_beak]

    bm_body = bmesh.new()
    bm_add_icosphere(bm_body, 0.15, 1, (0.88, 1.62, 0.78), (0.0, 0.0, 0.17), mat_idx=0)
    bm_add_icosphere(bm_body, 0.12, 1, (0.85, 1.25, 0.65), (0.0, 0.04, 0.12), mat_idx=1)
    for sx in (-1.0, 1.0):
        bm_add_box(bm_body, (0.04, 0.07, 0.06), (sx * 0.05, 0.02, 0.03), mat_idx=3)
    body = create_multi_mat_mesh("Wanderfalke", bm_body, mats)

    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.095, 1, (0.95, 1.05, 0.92), (0.0, 0.05, 0.03), mat_idx=2)
    bm_add_cone(bm_head, 0.036, 0.009, 0.09, 5, (0.0, 0.15, 0.01), (-105, 0, 0), mat_idx=3)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.22, 0.20), parent=body)

    # Schmale, pfeilförmige schnelle Falkenflügel
    for side_name, sx in (("wing_left", -1.0), ("wing_right", 1.0)):
        bm_w = bmesh.new()
        bm_add_box(bm_w, (0.42, 0.20, 0.036), (sx * 0.20, -0.04, 0.01), (0, sx * -4, sx * -14), mat_idx=0)
        bm_add_cone(bm_w, 0.095, 0.015, 0.34, 4, (sx * 0.52, -0.14, 0.02), (0, sx * 90, sx * -22), mat_idx=2)
        create_multi_mat_mesh(side_name, bm_w, mats, location=(sx * 0.11, 0.04, 0.19), parent=body)

    bm_tail = bmesh.new()
    bm_add_box(bm_tail, (0.19, 0.28, 0.026), (0.0, -0.14, 0.0), (4, 0, 0), mat_idx=0)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.23, 0.17), parent=body)

    export_glb("wanderfalke.glb", [body], ground=True)


def build_steinmarder() -> None:
    clear_scene()
    m_brown = make_material("MarderBraun", "#634632", roughness=0.86)
    m_dark = make_material("MarderDunkel", "#3A281D", roughness=0.86)
    m_bib = make_material("MarderKehlfleck", "#F5F0E4", roughness=0.88)
    m_nose = make_material("MarderNase", "#C88A8A", roughness=0.80)
    m_eye = make_material("MarderAuge", "#1B1715", roughness=0.30)
    mats = [m_brown, m_dark, m_bib, m_nose, m_eye]

    bm_body = bmesh.new()
    # Schlanker, gestreckter Marder-Körper
    bm_add_box(bm_body, (0.21, 0.62, 0.19), (0.0, 0.0, 0.22), mat_idx=0, bevel=0.05)
    # Charakteristischer weißer Kehlfleck (bis zu den Vorderbeinen gegabelt!)
    bm_add_icosphere(bm_body, 0.11, 1, (0.85, 0.95, 0.78), (0.0, 0.24, 0.19), mat_idx=2)
    # Kurze dunkle Beine
    for sx in (-1.0, 1.0):
        for ly in (-0.21, 0.21):
            bm_add_box(bm_body, (0.062, 0.072, 0.15), (sx * 0.075, ly, 0.075), mat_idx=1)
    body = create_multi_mat_mesh("Steinmarder", bm_body, mats)

    # Schmaler Kopf mit runden Ohren & spitzer Schnauze
    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.115, 1, (0.95, 1.05, 0.85), (0.0, 0.05, 0.03), mat_idx=0)
    bm_add_cone(bm_head, 0.068, 0.025, 0.16, 5, (0.0, 0.17, 0.01), (-88, 0, 0), mat_idx=0)
    bm_add_icosphere(bm_head, 0.022, 1, (1, 1, 1), (0.0, 0.25, 0.015), mat_idx=3)
    for sx in (-1.0, 1.0):
        # Runde Marder-Ohren mit hellem Rand
        bm_add_icosphere(bm_head, 0.042, 1, (0.85, 0.45, 0.92), (sx * 0.082, 0.01, 0.11), (0, 0, sx * 15), mat_idx=0)
        bm_add_icosphere(bm_head, 0.020, 1, (1, 1, 1), (sx * 0.065, 0.12, 0.05), mat_idx=4)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.30, 0.27), parent=body)

    # Langer, buschiger dunkelbrauner Schwanz
    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.045, 0.075, 0.24, 6, (0.0, -0.12, 0.01), (82, 0, 0), mat_idx=1)
    bm_add_cone(bm_tail, 0.075, 0.024, 0.22, 6, (0.0, -0.34, 0.02), (82, 0, 0), mat_idx=1)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.30, 0.22), parent=body)

    export_glb("steinmarder.glb", [body], ground=True)


def main() -> None:
    build_parkgruen()
    build_muelltonne_essensreste()
    build_stadttaube()
    build_wanderratte()
    build_wanderfalke()
    build_steinmarder()


if __name__ == "__main__":
    main()
