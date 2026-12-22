"""
Erzeugt alle 6 Low-Poly-3D-Assets für den Lebensraum WALD:
1. waldbuesche_farn.glb - Waldbüsche & Farn
2. eiche_eicheln.glb    - Kleine Eiche mit Eicheln am Boden
3. reh.glb              - Reh (Child-Nodes: head, tail)
4. wildschwein.glb      - Wildschwein (Child-Nodes: head, tail)
5. wolf.glb             - Wolf (Child-Nodes: head, tail)
6. luchs.glb            - Luchs (Child-Nodes: head, tail)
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


def build_waldbuesche_farn() -> None:
    clear_scene()
    m_bush = make_material("WaldBusch", "#3F7D3B", roughness=0.86)
    m_fern = make_material("WaldFarn", "#5DA142", roughness=0.85)
    m_berry = make_material("WaldBeere", "#B83B48", roughness=0.78)
    mats = [m_bush, m_fern, m_berry]

    bm = bmesh.new()
    # Busch-Cluster
    bm_add_icosphere(bm, 0.24, 1, (1.15, 1.0, 0.85), (0.0, 0.0, 0.21), mat_idx=0)
    bm_add_icosphere(bm, 0.18, 1, (1.0, 1.05, 0.82), (0.16, -0.09, 0.16), mat_idx=0)
    bm_add_icosphere(bm, 0.17, 1, (1.05, 0.95, 0.80), (-0.15, 0.10, 0.15), mat_idx=0)
    # Farnwedel rundherum
    for k in range(5):
        ang = math.radians(k * 72 + 15)
        fx = math.cos(ang) * 0.22
        fy = math.sin(ang) * 0.22
        bm_add_cone(bm, 0.075, 0.010, 0.36, 4, (fx, fy, 0.16), (math.sin(ang) * 42, -math.cos(ang) * 42, k * 72), mat_idx=1)
    # Kleine rote Waldbeeren
    for bx, by, bz in [(0.11, 0.14, 0.30), (-0.12, -0.10, 0.27), (0.03, -0.18, 0.22)]:
        bm_add_icosphere(bm, 0.032, 1, (1, 1, 1), (bx, by, bz), mat_idx=2)

    root = create_multi_mat_mesh("WaldbuescheFarn", bm, mats)
    export_glb("waldbuesche_farn.glb", [root], ground=True)


def build_eiche_eicheln() -> None:
    clear_scene()
    m_trunk = make_material("EicheStamm", "#6B4A31", roughness=0.90)
    m_leaf = make_material("EicheKrone", "#4E8A38", roughness=0.84)
    m_acorn = make_material("EichelBraun", "#9C6B3B", roughness=0.80)
    m_cap = make_material("EichelKappe", "#5E3F24", roughness=0.88)
    mats = [m_trunk, m_leaf, m_acorn, m_cap]

    bm = bmesh.new()
    # Junge Eiche (kompakt damit sie die Sicht im Diorama nicht blockiert)
    bm_add_cone(bm, 0.10, 0.065, 0.72, 6, (0.0, 0.0, 0.36), mat_idx=0)
    bm_add_icosphere(bm, 0.34, 1, (1.15, 1.05, 0.85), (0.0, 0.0, 0.85), mat_idx=1)
    bm_add_icosphere(bm, 0.24, 1, (1.0, 1.0, 0.82), (0.20, 0.12, 0.75), mat_idx=1)
    bm_add_icosphere(bm, 0.22, 1, (1.0, 1.0, 0.82), (-0.19, -0.11, 0.77), mat_idx=1)
    # 3 deutlich sichtbare Eicheln am Boden
    for ax, ay in [(0.24, 0.14), (-0.22, 0.18), (0.08, -0.26)]:
        bm_add_icosphere(bm, 0.055, 1, (0.85, 0.85, 1.15), (ax, ay, 0.06), (12, 0, 0), mat_idx=2)
        bm_add_icosphere(bm, 0.058, 1, (0.95, 0.95, 0.55), (ax, ay, 0.10), (12, 0, 0), mat_idx=3)

    root = create_multi_mat_mesh("EicheEicheln", bm, mats)
    export_glb("eiche_eicheln.glb", [root], ground=True)


def build_reh() -> None:
    clear_scene()
    m_coat = make_material("RehFell", "#B87A4B", roughness=0.86)
    m_belly = make_material("RehSpiegel", "#F2ECE0", roughness=0.88)
    m_hoof = make_material("RehHuf", "#362B25", roughness=0.84)
    m_antler = make_material("RehGeweih", "#D6C5A7", roughness=0.82)
    m_eye = make_material("RehAuge", "#1C1816", roughness=0.30)
    mats = [m_coat, m_belly, m_hoof, m_antler, m_eye]

    bm_body = bmesh.new()
    bm_add_box(bm_body, (0.28, 0.66, 0.28), (0.0, 0.0, 0.54), mat_idx=0, bevel=0.06)
    # Weißer Spiegel hinten
    bm_add_icosphere(bm_body, 0.12, 1, (1.0, 0.5, 0.9), (0.0, -0.32, 0.52), mat_idx=1)
    # 4 lange, schlanke Beine
    for sx in (-1.0, 1.0):
        for ly in (-0.24, 0.24):
            bm_add_box(bm_body, (0.065, 0.075, 0.36), (sx * 0.10, ly, 0.26), mat_idx=0)
            bm_add_box(bm_body, (0.065, 0.08, 0.09), (sx * 0.10, ly, 0.045), mat_idx=2)
    # Hals
    bm_add_cone(bm_body, 0.11, 0.075, 0.30, 6, (0.0, 0.30, 0.72), (-24, 0, 0), mat_idx=0)
    body = create_multi_mat_mesh("Reh", bm_body, mats)

    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.12, 1, (0.85, 1.25, 0.88), (0.0, 0.08, 0.04), mat_idx=0)
    bm_add_icosphere(bm_head, 0.032, 1, (1, 1, 1), (0.0, 0.22, 0.02), mat_idx=2)
    for sx in (-1.0, 1.0):
        bm_add_cone(bm_head, 0.045, 0.012, 0.16, 4, (sx * 0.095, -0.01, 0.15), (-10, sx * 24, 0), mat_idx=0)
        # Kleines hübsches Rehgeweih
        bm_add_cone(bm_head, 0.016, 0.008, 0.16, 4, (sx * 0.04, 0.02, 0.17), (0, sx * 10, 0), mat_idx=3)
        bm_add_icosphere(bm_head, 0.020, 1, (1, 1, 1), (sx * 0.08, 0.11, 0.07), mat_idx=4)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.36, 0.85), parent=body)

    bm_tail = bmesh.new()
    bm_add_icosphere(bm_tail, 0.055, 1, (0.8, 1.0, 1.0), (0.0, -0.04, 0.0), mat_idx=1)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.34, 0.58), parent=body)

    export_glb("reh.glb", [body], ground=True)


def build_wildschwein() -> None:
    clear_scene()
    m_fur = make_material("SchweinFell", "#5C4A3E", roughness=0.90)
    m_mane = make_material("SchweinBorste", "#3D3129", roughness=0.90)
    m_snout = make_material("SchweinRuessel", "#8C695E", roughness=0.84)
    m_tusk = make_material("SchweinHauer", "#F2EAD8", roughness=0.72)
    m_eye = make_material("SchweinAuge", "#1A1715", roughness=0.30)
    mats = [m_fur, m_mane, m_snout, m_tusk, m_eye]

    bm_body = bmesh.new()
    # Kräftiger, kompakter Körper mit dunklem Borstenkamm
    bm_add_icosphere(bm_body, 0.28, 1, (0.92, 1.38, 0.95), (0.0, 0.0, 0.35), mat_idx=0)
    bm_add_box(bm_body, (0.10, 0.56, 0.10), (0.0, 0.04, 0.58), mat_idx=1)
    for sx in (-1.0, 1.0):
        for ly in (-0.20, 0.20):
            bm_add_box(bm_body, (0.085, 0.095, 0.24), (sx * 0.13, ly, 0.12), mat_idx=1)
    body = create_multi_mat_mesh("Wildschwein", bm_body, mats)

    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.16, 1, (0.95, 1.15, 0.92), (0.0, 0.08, 0.0), mat_idx=0)
    # Rüsselscheibe
    bm_add_cone(bm_head, 0.08, 0.068, 0.14, 6, (0.0, 0.24, -0.04), (-95, 0, 0), mat_idx=2)
    for sx in (-1.0, 1.0):
        # Kleine weiße Hauer
        bm_add_cone(bm_head, 0.022, 0.006, 0.09, 4, (sx * 0.07, 0.22, -0.04), (-20, sx * 35, 0), mat_idx=3)
        bm_add_cone(bm_head, 0.055, 0.015, 0.11, 4, (sx * 0.11, 0.02, 0.14), (0, sx * 22, 0), mat_idx=1)
        bm_add_icosphere(bm_head, 0.022, 1, (1, 1, 1), (sx * 0.10, 0.13, 0.05), mat_idx=4)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.34, 0.36), parent=body)

    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.022, 0.012, 0.18, 5, (0.0, -0.08, -0.04), (65, 0, 0), mat_idx=1)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.35, 0.36), parent=body)

    export_glb("wildschwein.glb", [body], ground=True)


def build_wolf() -> None:
    clear_scene()
    m_grey = make_material("WolfGrau", "#7A7E82", roughness=0.87)
    m_light = make_material("WolfHell", "#D8D6CE", roughness=0.88)
    m_dark = make_material("WolfDunkel", "#45484C", roughness=0.86)
    m_eye = make_material("WolfAuge", "#E0B43B", roughness=0.30)
    mats = [m_grey, m_light, m_dark, m_eye]

    bm_body = bmesh.new()
    bm_add_box(bm_body, (0.30, 0.72, 0.30), (0.0, 0.0, 0.44), mat_idx=0, bevel=0.06)
    # Dunkler Rücken + heller Brustkragen
    bm_add_box(bm_body, (0.24, 0.56, 0.08), (0.0, -0.02, 0.58), mat_idx=2)
    bm_add_icosphere(bm_body, 0.18, 1, (0.95, 0.85, 0.90), (0.0, 0.30, 0.44), mat_idx=1)
    for sx in (-1.0, 1.0):
        for ly in (-0.26, 0.25):
            bm_add_box(bm_body, (0.085, 0.095, 0.34), (sx * 0.11, ly, 0.17), mat_idx=0)
    body = create_multi_mat_mesh("Wolf", bm_body, mats)

    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.165, 1, (1.02, 1.0, 0.92), (0.0, 0.06, 0.05), mat_idx=0)
    bm_add_cone(bm_head, 0.085, 0.035, 0.22, 5, (0.0, 0.23, 0.01), (-88, 0, 0), mat_idx=1)
    bm_add_icosphere(bm_head, 0.028, 1, (1, 1, 1), (0.0, 0.34, 0.02), mat_idx=2)
    for sx in (-1.0, 1.0):
        bm_add_cone(bm_head, 0.055, 0.012, 0.14, 4, (sx * 0.095, 0.02, 0.19), (0, sx * 10, 0), mat_idx=2)
        bm_add_icosphere(bm_head, 0.024, 1, (1, 1, 1), (sx * 0.085, 0.15, 0.09), mat_idx=3)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.36, 0.52), parent=body)

    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.055, 0.10, 0.24, 6, (0.0, -0.12, -0.05), (62, 0, 0), mat_idx=0)
    bm_add_cone(bm_tail, 0.10, 0.03, 0.22, 6, (0.0, -0.32, -0.14), (62, 0, 0), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.35, 0.45), parent=body)

    export_glb("wolf.glb", [body], ground=True)


def build_luchs() -> None:
    clear_scene()
    m_tan = make_material("LuchsOcker", "#CC9258", roughness=0.86)
    m_cream = make_material("LuchsBauch", "#F2E5CF", roughness=0.88)
    m_spot = make_material("LuchsDunkel", "#3A2C22", roughness=0.85)
    m_eye = make_material("LuchsAuge", "#D6A832", roughness=0.30)
    mats = [m_tan, m_cream, m_spot, m_eye]

    bm_body = bmesh.new()
    bm_add_box(bm_body, (0.27, 0.58, 0.28), (0.0, 0.0, 0.42), mat_idx=0, bevel=0.06)
    bm_add_icosphere(bm_body, 0.14, 1, (0.85, 1.15, 0.65), (0.0, 0.0, 0.30), mat_idx=1)
    # Kräftige, hohe Luchsbeine
    for sx in (-1.0, 1.0):
        for ly in (-0.21, 0.21):
            bm_add_box(bm_body, (0.085, 0.095, 0.33), (sx * 0.105, ly, 0.165), mat_idx=0)
            bm_add_box(bm_body, (0.095, 0.11, 0.06), (sx * 0.105, ly + 0.01, 0.03), mat_idx=1)
    body = create_multi_mat_mesh("Luchs", bm_body, mats)

    # Runder Katzenkopf mit typischem Backenbart & schwarzen Pinselohren!
    bm_head = bmesh.new()
    bm_add_icosphere(bm_head, 0.155, 1, (1.12, 0.92, 0.92), (0.0, 0.05, 0.05), mat_idx=0)
    # Backenbart
    for sx in (-1.0, 1.0):
        bm_add_cone(bm_head, 0.06, 0.015, 0.10, 4, (sx * 0.14, 0.06, -0.02), (0, sx * -25, 0), mat_idx=1)
        # Pinselohren (braun + schwarzer Haarpinsel oben!)
        bm_add_cone(bm_head, 0.055, 0.016, 0.14, 4, (sx * 0.095, 0.03, 0.19), (0, sx * 12, 0), mat_idx=0)
        bm_add_cone(bm_head, 0.016, 0.005, 0.08, 4, (sx * 0.108, 0.03, 0.29), (0, sx * 12, 0), mat_idx=2)
        bm_add_icosphere(bm_head, 0.024, 1, (1, 1, 1), (sx * 0.075, 0.15, 0.08), mat_idx=3)
    bm_add_icosphere(bm_head, 0.032, 1, (1, 0.8, 0.8), (0.0, 0.19, 0.03), mat_idx=2)
    create_multi_mat_mesh("head", bm_head, mats, location=(0.0, 0.30, 0.50), parent=body)

    # Typischer kurzer Stummelschwanz mit schwarzer Spitze
    bm_tail = bmesh.new()
    bm_add_cone(bm_tail, 0.048, 0.042, 0.11, 5, (0.0, -0.06, -0.02), (72, 0, 0), mat_idx=0)
    bm_add_icosphere(bm_tail, 0.045, 1, (1, 1, 1), (0.0, -0.12, -0.04), mat_idx=2)
    create_multi_mat_mesh("tail", bm_tail, mats, location=(0.0, -0.30, 0.44), parent=body)

    export_glb("luchs.glb", [body], ground=True)


def main() -> None:
    build_waldbuesche_farn()
    build_eiche_eicheln()
    build_reh()
    build_wildschwein()
    build_wolf()
    build_luchs()


if __name__ == "__main__":
    main()
