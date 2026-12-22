"""
Erzeugt alle 6 Low-Poly-3D-Assets für den Lebensraum WIESE:
1. gras_klee.glb       - Gras & Klee Büschel
2. wildblumen.glb      - Wildblumen-Cluster (Margerite, Mohn, Kornblume)
3. feldhase.glb        - Feldhase (Child-Nodes: head, tail)
4. feldmaus.glb        - Feldmaus (Child-Nodes: head, tail)
5. fuchs.glb           - Rotfuchs (Child-Nodes: head, tail)
6. maeusebussard.glb   - Mäusebussard (Child-Nodes: wing_left, wing_right, tail, head)

Ausrichtung: Alle Tiere blicken entlang +Y (wird beim glTF-Export zu -Z = Godot Forward).
Unterseite exakt auf Z = 0, Scale = (1, 1, 1), 150-600 Tris pro Tier.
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


def build_gras_klee() -> None:
    clear_scene()
    m_grass1 = make_material("GrasHell", "#69B844", roughness=0.85)
    m_grass2 = make_material("GrasDunkel", "#4E9633", roughness=0.86)
    m_clover = make_material("KleeBlatt", "#468C3B", roughness=0.84)
    m_clover_bloom = make_material("KleeBluete", "#E88BB8", roughness=0.82)

    bm = bmesh.new()
    # Mehrere schräg gefächerte Grashalme
    blades = [
        (0.0, 0.0, 0.42, 6, 4, 0),
        (-0.12, 0.08, 0.36, -16, 12, 1),
        (0.13, 0.05, 0.39, 14, -15, 0),
        (-0.07, -0.11, 0.34, 15, 16, 1),
        (0.09, -0.10, 0.37, -14, -14, 0),
        (0.02, 0.14, 0.32, -18, 4, 1),
        (-0.16, -0.02, 0.28, 8, 22, 0),
        (0.17, -0.02, 0.30, -8, -20, 1),
    ]
    for bx, by, h, rx, ry, mi in blades:
        bm_add_cone(bm, 0.045, 0.008, h, 4, (bx, by, h * 0.48), (rx, ry, 0), mat_idx=mi)

    # Klee-Blätter + 2 rosa Kleeblüten
    for cx, cy in [(-0.14, -0.14), (0.15, 0.13)]:
        bm_add_cone(bm, 0.014, 0.012, 0.20, 4, (cx, cy, 0.10), mat_idx=2)
        for ang in (0, 120, 240):
            rad = math.radians(ang)
            bm_add_icosphere(
                bm, 0.048, 1, (1.0, 1.0, 0.35), (cx + math.cos(rad) * 0.045, cy + math.sin(rad) * 0.045, 0.21), mat_idx=2
            )
        bm_add_icosphere(bm, 0.045, 1, (1.0, 1.0, 0.9), (cx, cy, 0.26), mat_idx=3)

    root = create_multi_mat_mesh("GrasKlee", bm, [m_grass1, m_grass2, m_clover, m_clover_bloom])
    export_glb("gras_klee.glb", [root], ground=True)


def build_wildblumen() -> None:
    clear_scene()
    m_stem = make_material("BlumenStiel", "#4C9338", roughness=0.86)
    m_yellow = make_material("BlumeGelb", "#F4C940", roughness=0.80)
    m_white = make_material("BlumeWeiss", "#F7F4E8", roughness=0.80)
    m_red = make_material("MohnRot", "#E04B3E", roughness=0.80)
    m_blue = make_material("KornblumeBlau", "#487AE0", roughness=0.80)

    bm = bmesh.new()
    flowers = [
        (0.0, 0.0, 0.46, 2, 1, 6, -5),     # Margerite (weiß + gelb)
        (-0.15, 0.11, 0.40, 3, 1, -12, 8), # Mohnblume (rot)
        (0.15, -0.08, 0.42, 4, 1, 10, 10), # Kornblume (blau)
        (-0.08, -0.14, 0.34, 1, 2, 12, -8),# Hahnenfuß (gelb)
        (0.11, 0.14, 0.36, 2, 1, -8, -10), # Kleine Margerite
    ]
    for fx, fy, h, petal_idx, center_idx, rx, ry in flowers:
        bm_add_cone(bm, 0.022, 0.014, h, 5, (fx, fy, h * 0.5), (rx, ry, 0), mat_idx=0)
        # 2 kleine Blätter am Stiel
        bm_add_icosphere(bm, 0.055, 1, (1.5, 0.5, 0.25), (fx + 0.05, fy, h * 0.35), (0, 20, 30), mat_idx=0)
        # Blüte oben
        top_x = fx + math.sin(math.radians(ry)) * h * 0.42
        top_y = fy - math.sin(math.radians(rx)) * h * 0.42
        top_z = h
        for k in range(5):
            ang = math.radians(k * 72)
            bm_add_icosphere(
                bm, 0.052, 1, (1.15, 0.72, 0.30),
                (top_x + math.cos(ang) * 0.058, top_y + math.sin(ang) * 0.058, top_z),
                (0, 0, k * 72), mat_idx=petal_idx,
            )
        bm_add_icosphere(bm, 0.044, 1, (1.0, 1.0, 0.65), (top_x, top_y, top_z + 0.015), mat_idx=center_idx)

    root = create_multi_mat_mesh("Wildblumen", bm, [m_stem, m_yellow, m_white, m_red, m_blue])
    export_glb("wildblumen.glb", [root], ground=True)


def build_feldhase() -> None:
    clear_scene()
    m_fur = make_material("HaseFell", "#B58B61", roughness=0.88)
    m_belly = make_material("HaseBauch", "#E8DCC8", roughness=0.88)
    m_ear_tip = make_material("HaseOhrSpitze", "#4D3B2C", roughness=0.86)
    m_eye = make_material("HaseAuge", "#1F1B18", roughness=0.35)
    m_nose = make_material("HaseNase", "#D98A8A", roughness=0.78)
    mats = [m_fur, m_belly, m_ear_tip, m_eye, m_nose]

    # Körper (Root)
    bm_body = bmesh.new()
    bm_add_icosphere(bm_body, 0.24, 1, (0.85, 1.35, 0.88), (0.0, 0.0, 0.25), mat_idx=0)
    bm_add_icosphere(bm_body, 0.16, 1, (0.82, 1.05, 0.72), (0.0, 0.02, 0.19), mat_idx=1)
    # Kräftige Hinterläufe
    for sx in (-1.0, 1.0):
        bm_add_icosphere(bm_body, 0.12, 1, (0.65, 1.15, 0.95), (sx * 0.15, -0.15, 0.15), mat_idx=0)
        bm_add_box(bm_body, (0.08, 0.22, 0.06), (sx * 0.15, -0.10, 0.03), mat_idx=0)
        # Vorderläufe
        bm_add_box(bm_body, (0.07, 0.09, 0.20), (sx * 0.11, 0.21, 0.10), mat_idx=0)
    body = create_multi_mat_mesh("Feldhase", bm_body, mats)

    # Kopf (Child 'head' am Halsgelenk)
    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.145, 1, (0.88, 1.12, 0.92), (0.0, 0.08, 0.06), mat_idx=0)
    bm_add_icosphere(bm_head, 0.04, 1, (1.0, 0.8, 0.8), (0.0, 0.23, 0.04), mat_idx=4)
    for sx in (-1.0, 1.0):
        bm_add_icosphere(bm_head, 0.026, 1, (1, 1, 1), (sx * 0.10, 0.14, 0.10), mat_idx=3)
        # Lange Feldhasen-Löffel (Ohren)
        bm_add_cone(bm_head, 0.042, 0.022, 0.28, 5, (sx * 0.065, 0.02, 0.27), (-16, sx * 12, 0), mat_idx=0)
        bm_add_cone(bm_head, 0.022, 0.008, 0.08, 5, (sx * 0.095, -0.02, 0.43), (-16, sx * 12, 0), mat_idx=2)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.26, 0.34), parent=body)

    # Puschelschwanz (Child 'tail')
    bm_tail = bmesh.new()
    bm_add_icosphere(bm_tail, 0.085, 1, (0.9, 1.0, 0.9), (0.0, -0.06, 0.02), mat_idx=1)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.30, 0.21), parent=body)

    export_glb("feldhase.glb", [body], ground=True)


def build_feldmaus() -> None:
    clear_scene()
    m_fur = make_material("MausFell", "#8C7662", roughness=0.88)
    m_belly = make_material("MausBauch", "#C9B9A6", roughness=0.88)
    m_pink = make_material("MausRosa", "#D9959A", roughness=0.82)
    m_eye = make_material("MausAuge", "#191716", roughness=0.32)
    mats = [m_fur, m_belly, m_pink, m_eye]

    bm_body = bmesh.new()
    bm_add_icosphere(bm_body, 0.135, 1, (0.85, 1.25, 0.78), (0.0, 0.0, 0.11), mat_idx=0)
    bm_add_icosphere(bm_body, 0.09, 1, (0.8, 1.0, 0.55), (0.0, 0.0, 0.07), mat_idx=1)
    for sx in (-1.0, 1.0):
        for fy in (-0.08, 0.09):
            bm_add_box(bm_body, (0.04, 0.06, 0.04), (sx * 0.075, fy, 0.02), mat_idx=2)
    body = create_multi_mat_mesh("Feldmaus", bm_body, mats)

    bm_head = bmesh.new()
    bm_add_cone(bm_head, 0.085, 0.028, 0.17, 6, (0.0, 0.08, 0.01), (-86, 0, 0), mat_idx=0)
    bm_add_icosphere(bm_head, 0.022, 1, (1, 1, 1), (0.0, 0.17, 0.01), mat_idx=2)
    for sx in (-1.0, 1.0):
        bm_add_icosphere(bm_head, 0.046, 1, (0.9, 0.35, 0.95), (sx * 0.068, 0.01, 0.075), (0, 0, sx * 22), mat_idx=2)
        bm_add_icosphere(bm_head, 0.018, 1, (1, 1, 1), (sx * 0.052, 0.08, 0.035), mat_idx=3)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.14, 0.12), parent=body)

    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.018, 0.008, 0.24, 5, (0.0, -0.12, 0.01), (84, 0, 0), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.15, 0.07), parent=body)

    export_glb("feldmaus.glb", [body], ground=True)


def build_fuchs() -> None:
    clear_scene()
    m_orange = make_material("FuchsOrange", "#D6652A", roughness=0.86)
    m_white = make_material("FuchsWeiss", "#F4EFE6", roughness=0.88)
    m_dark = make_material("FuchsDunkel", "#2E2522", roughness=0.85)
    m_eye = make_material("FuchsAuge", "#1C1816", roughness=0.30)
    mats = [m_orange, m_white, m_dark, m_eye]

    bm_body = bmesh.new()
    # Schlanker Körper + weiße Brust
    bm_add_box(bm_body, (0.28, 0.62, 0.26), (0.0, 0.0, 0.34), mat_idx=0, bevel=0.05)
    bm_add_icosphere(bm_body, 0.15, 1, (0.9, 0.9, 0.85), (0.0, 0.26, 0.32), mat_idx=1)
    # 4 schlanke Beine mit dunklen Pfoten
    for sx in (-1.0, 1.0):
        for ly in (-0.22, 0.22):
            bm_add_box(bm_body, (0.08, 0.09, 0.20), (sx * 0.10, ly, 0.19), mat_idx=0)
            bm_add_box(bm_body, (0.075, 0.095, 0.11), (sx * 0.10, ly, 0.055), mat_idx=2)
    body = create_multi_mat_mesh("Fuchs", bm_body, mats)

    # Kopf mit spitzer Schnauze & Dreiecks-Ohren
    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.155, 1, (1.05, 0.95, 0.88), (0.0, 0.06, 0.07), mat_idx=0)
    # Schnauze (orange oben, weiß Wangen, schwarze Nase)
    bm_add_cone(bm_head, 0.085, 0.030, 0.22, 5, (0.0, 0.22, 0.04), (-88, 0, 0), mat_idx=0)
    bm_add_box(bm_head, (0.14, 0.14, 0.06), (0.0, 0.14, 0.01), mat_idx=1)
    bm_add_icosphere(bm_head, 0.028, 1, (1, 1, 1), (0.0, 0.33, 0.045), mat_idx=2)
    for sx in (-1.0, 1.0):
        bm_add_cone(bm_head, 0.058, 0.010, 0.16, 4, (sx * 0.095, 0.03, 0.21), (6, sx * 12, 0), mat_idx=0)
        bm_add_cone(bm_head, 0.030, 0.008, 0.06, 4, (sx * 0.108, 0.02, 0.27), (6, sx * 12, 0), mat_idx=2)
        bm_add_icosphere(bm_head, 0.024, 1, (1, 1, 1), (sx * 0.085, 0.15, 0.10), mat_idx=3)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.31, 0.42), parent=body)

    # Buschige Lunte mit weißer Spitze
    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.055, 0.115, 0.30, 6, (0.0, -0.15, -0.02), (78, 0, 0), mat_idx=0)
    bm_add_cone(bm_tail, 0.115, 0.025, 0.24, 6, (0.0, -0.41, -0.07), (78, 0, 0), mat_idx=1)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.31, 0.34), parent=body)

    export_glb("fuchs.glb", [body], ground=True)


def build_maeusebussard() -> None:
    clear_scene()
    m_brown = make_material("BussardBraun", "#6E4B32", roughness=0.85)
    m_chest = make_material("BussardBrust", "#C9B08A", roughness=0.86)
    m_wing_tip = make_material("BussardSpitze", "#3F2B1D", roughness=0.85)
    m_beak = make_material("BussardSchnabel", "#E5B235", roughness=0.72)
    m_eye = make_material("BussardAuge", "#1A1817", roughness=0.30)
    mats = [m_brown, m_chest, m_wing_tip, m_beak, m_eye]

    bm_body = bmesh.new()
    bm_add_icosphere(bm_body, 0.17, 1, (0.95, 1.55, 0.78), (0.0, 0.0, 0.18), mat_idx=0)
    bm_add_icosphere(bm_body, 0.13, 1, (0.90, 1.15, 0.65), (0.0, 0.04, 0.13), mat_idx=1)
    # Krallen (unter dem Körper, Bodenkontakt Z = 0)
    for sx in (-1.0, 1.0):
        bm_add_box(bm_body, (0.045, 0.08, 0.07), (sx * 0.06, 0.02, 0.035), mat_idx=3)
    body = create_multi_mat_mesh("Maeusebussard", bm_body, mats)

    # Kopf mit gekrümmtem gelbem Greifvogelschnabel
    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.11, 1, (0.95, 1.05, 0.92), (0.0, 0.06, 0.03), mat_idx=0)
    bm_add_cone(bm_head, 0.042, 0.010, 0.11, 5, (0.0, 0.18, 0.01), (-104, 0, 0), mat_idx=3)
    for sx in (-1.0, 1.0):
        bm_add_icosphere(bm_head, 0.020, 1, (1, 1, 1), (sx * 0.075, 0.10, 0.05), mat_idx=4)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.24, 0.22), parent=body)

    # Linker & Rechter breiter Segelflügel (Pivot exakt an der Schulter!)
    for side_name, sx in (("wing_left", -1.0), ("wing_right", 1.0)):
        bm_w = bmesh.new()
        bm_add_box(bm_w, (0.46, 0.28, 0.045), (sx * 0.23, -0.02, 0.01), (0, sx * -4, 0), mat_idx=0)
        bm_add_box(bm_w, (0.34, 0.20, 0.035), (sx * 0.60, -0.06, 0.02), (0, sx * -8, sx * -8), mat_idx=2)
        create_multi_mat_mesh(side_name, bm_w, mats, location=(sx * 0.13, 0.04, 0.21), parent=body)

    # Gefächerter Schwanz
    bm_tail = bmesh.new()
    bm_add_box(bm_tail, (0.28, 0.26, 0.032), (0.0, -0.14, 0.0), (4, 0, 0), mat_idx=0)
    bm_add_box(bm_tail, (0.30, 0.06, 0.034), (0.0, -0.26, -0.01), (4, 0, 0), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.24, 0.18), parent=body)

    export_glb("maeusebussard.glb", [body], ground=True)


def main() -> None:
    build_gras_klee()
    build_wildblumen()
    build_feldhase()
    build_feldmaus()
    build_fuchs()
    build_maeusebussard()


if __name__ == "__main__":
    main()
