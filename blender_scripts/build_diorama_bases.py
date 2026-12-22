"""
Erzeugt die 4 Low-Poly-Diorama-Sockel (Querschnitt-Inseln inkl. Dekoration):
- base_wiese.glb
- base_wald.glb
- base_stadt.glb
- base_gewaesser.glb

Hinweis: Oberkante der begehbaren Bodenfläche liegt jeweils exakt bei Z = 0.0
(die Erdschichten ragen nach Z < 0), damit alle Tiere & Pflanzen mit Z = 0
direkt sauber auf der Oberfläche stehen!
Beim Gewässer liegt die Wasseroberfläche bei Z = 0.0, der Teichboden bei Z = -1.6
und das umlaufende Ufer auf Z = +0.18.
"""

import math
import os
import random
import sys
import bpy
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


def build_layered_land_block(
    top_hex: str,
    top_rim_hex: str,
    soil_hex: str,
    rock_hex: str,
    size: float = 12.0,
) -> bpy.types.Object:
    """Erstellt einen quadratischen Diorama-Querschnitt mit Oberseite auf Z = 0.0."""
    m_top = make_material("DioramaTop", top_hex, roughness=0.88)
    m_rim = make_material("DioramaRim", top_rim_hex, roughness=0.86)
    m_soil = make_material("DioramaSoil", soil_hex, roughness=0.90)
    m_rock = make_material("DioramaRock", rock_hex, roughness=0.92)

    bm = bmesh.new()
    # Oberste Rasen-/Bodenschicht (Z: -0.22 bis 0.0)
    bm_add_box(bm, (size, size, 0.22), center=(0.0, 0.0, -0.11), mat_idx=0, bevel=0.05)
    # Humus- / Übergangsschicht (Z: -0.82 bis -0.22)
    bm_add_box(bm, (size - 0.16, size - 0.16, 0.60), center=(0.0, 0.0, -0.52), mat_idx=2, bevel=0.04)
    # Tiefere Gesteinsschicht (Z: -1.65 bis -0.82)
    bm_add_box(bm, (size - 0.36, size - 0.36, 0.85), center=(0.0, 0.0, -1.24), mat_idx=3, bevel=0.06)
    # Dezenter Holz-/Rahmensockel ganz unten (Z: -1.90 bis -1.65)
    bm_add_box(bm, (size - 0.20, size - 0.20, 0.26), center=(0.0, 0.0, -1.78), mat_idx=1, bevel=0.04)

    return create_multi_mat_mesh("DioramaBase", bm, [m_top, m_rim, m_soil, m_rock])


def add_lowpoly_tree(
    bm: bmesh.types.BMesh,
    x: float,
    y: float,
    scale: float,
    trunk_idx: int,
    canopy_idx: int,
    conifer: bool = False,
) -> None:
    trunk_h = 1.2 * scale
    bm_add_cone(
        bm,
        radius1=0.14 * scale,
        radius2=0.09 * scale,
        depth=trunk_h,
        segments=6,
        center=(x, y, trunk_h * 0.5),
        mat_idx=trunk_idx,
    )
    if conifer:
        bm_add_cone(bm, 0.72 * scale, 0.05, 1.15 * scale, 6, (x, y, trunk_h + 0.30 * scale), mat_idx=canopy_idx)
        bm_add_cone(bm, 0.56 * scale, 0.03, 0.95 * scale, 6, (x, y, trunk_h + 0.85 * scale), mat_idx=canopy_idx)
        bm_add_cone(bm, 0.38 * scale, 0.02, 0.75 * scale, 6, (x, y, trunk_h + 1.32 * scale), mat_idx=canopy_idx)
    else:
        bm_add_icosphere(bm, 0.72 * scale, 1, (1.1, 1.0, 0.88), (x, y, trunk_h + 0.45 * scale), mat_idx=canopy_idx)
        bm_add_icosphere(
            bm, 0.52 * scale, 1, (1.0, 1.05, 0.9), (x + 0.36 * scale, y - 0.22 * scale, trunk_h + 0.28 * scale), mat_idx=canopy_idx
        )
        bm_add_icosphere(
            bm, 0.48 * scale, 1, (1.0, 1.0, 0.85), (x - 0.32 * scale, y + 0.25 * scale, trunk_h + 0.32 * scale), mat_idx=canopy_idx
        )


def build_wiese_base() -> None:
    clear_scene()
    base = build_layered_land_block(
        top_hex="#7DB856",
        top_rim_hex="#5A4632",
        soil_hex="#8B5E3C",
        rock_hex="#6D6A66",
        size=12.0,
    )

    m_hill = make_material("WieseHill", "#84BF5C", roughness=0.88)
    m_path = make_material("WiesePath", "#C9B083", roughness=0.90)
    m_stone = make_material("WieseStone", "#9C9A93", roughness=0.88)
    m_trunk = make_material("WieseTrunk", "#7A5234", roughness=0.88)
    m_canopy = make_material("WieseCanopy", "#5A9B43", roughness=0.85)
    m_fence = make_material("WieseFence", "#A67C52", roughness=0.86)

    bm = bmesh.new()
    # Sanfter niedriger Hügel am Nordwest-Rand
    bm_add_icosphere(bm, 2.2, 2, (1.35, 1.05, 0.24), (-3.5, 3.2, -0.10), mat_idx=0)
    # Kleiner Feldweg-Streifen (nur Deko, ganz flach)
    for px, py, rot in [(-4.8, -3.6, 22), (-3.4, -3.0, 15), (-1.9, -2.7, 6), (-0.4, -2.6, -5)]:
        bm_add_box(bm, (1.35, 0.58, 0.03), center=(px, py, 0.01), rot_deg=(0, 0, rot), mat_idx=1)

    # 2 freundliche Streuobst-/Wiesenbäume am Rand
    add_lowpoly_tree(bm, -4.3, 4.1, 1.15, trunk_idx=3, canopy_idx=4, conifer=False)
    add_lowpoly_tree(bm, 4.4, 3.9, 0.95, trunk_idx=3, canopy_idx=4, conifer=False)

    # Ein paar dekorative Feldsteine am Rand
    for sx, sy, sr in [(-4.8, 1.8, 0.34), (-4.3, 1.5, 0.22), (4.6, -3.8, 0.38), (4.1, -4.2, 0.24)]:
        bm_add_icosphere(bm, sr, 1, (1.2, 0.9, 0.65), (sx, sy, sr * 0.42), mat_idx=2)

    # Kurzer Holzzaun an einer Ecke (typisch Streuwiese)
    for i in range(4):
        fx = 2.6 + i * 0.85
        fy = -4.95
        bm_add_box(bm, (0.09, 0.09, 0.62), center=(fx, fy, 0.31), mat_idx=5)
    bm_add_box(bm, (2.75, 0.05, 0.07), center=(3.88, -4.95, 0.48), mat_idx=5)
    bm_add_box(bm, (2.75, 0.05, 0.07), center=(3.88, -4.95, 0.24), mat_idx=5)

    deco = create_multi_mat_mesh("WieseDeco", bm, [m_hill, m_path, m_stone, m_trunk, m_canopy, m_fence])
    deco.parent = base
    export_glb("base_wiese.glb", [base], ground=False)


def build_wald_base() -> None:
    clear_scene()
    base = build_layered_land_block(
        top_hex="#5A7A42",
        top_rim_hex="#4A3828",
        soil_hex="#6D4B32",
        rock_hex="#5E5D59",
        size=12.0,
    )

    m_moss = make_material("WaldMoss", "#678A47", roughness=0.90)
    m_trunk = make_material("WaldTrunk", "#66462E", roughness=0.89)
    m_pine = make_material("WaldPine", "#2F663B", roughness=0.85)
    m_oak = make_material("WaldOakCanopy", "#4C853C", roughness=0.84)
    m_deadwood = make_material("WaldDeadwood", "#85674A", roughness=0.92)
    m_rock = make_material("WaldRock", "#7D7D78", roughness=0.90)

    bm = bmesh.new()
    # Mooshügel
    bm_add_icosphere(bm, 2.5, 2, (1.2, 1.1, 0.22), (3.6, 3.4, -0.08), mat_idx=0)
    bm_add_icosphere(bm, 1.9, 2, (1.1, 1.2, 0.18), (-3.8, -3.2, -0.08), mat_idx=0)

    # Randbäume (Nadel- & Laubbäume lassen Mitte gut einsehbar!)
    add_lowpoly_tree(bm, -4.6, 4.4, 1.25, trunk_idx=1, canopy_idx=2, conifer=True)
    add_lowpoly_tree(bm, -3.2, 4.8, 1.00, trunk_idx=1, canopy_idx=3, conifer=False)
    add_lowpoly_tree(bm, 4.5, 4.3, 1.30, trunk_idx=1, canopy_idx=2, conifer=True)
    add_lowpoly_tree(bm, 4.8, 2.2, 0.95, trunk_idx=1, canopy_idx=3, conifer=False)
    add_lowpoly_tree(bm, -4.7, -3.8, 1.10, trunk_idx=1, canopy_idx=2, conifer=True)

    # Totholz-Stamm + Baumstumpf (symbolisiert Waldgesundheit / Totholz!)
    bm_add_cone(bm, 0.20, 0.17, 1.85, 7, center=(-2.4, 2.9, 0.16), rot_deg=(0, 86, 28), mat_idx=4)
    bm_add_cone(bm, 0.34, 0.28, 0.42, 7, center=(3.7, -3.9, 0.21), mat_idx=4)

    # Felsgruppe
    for rx, ry, rr in [(3.9, 3.3, 0.55), (4.4, 2.8, 0.38), (-4.2, 1.4, 0.42)]:
        bm_add_icosphere(bm, rr, 1, (1.25, 0.95, 0.72), (rx, ry, rr * 0.45), mat_idx=5)

    deco = create_multi_mat_mesh("WaldDeco", bm, [m_moss, m_trunk, m_pine, m_oak, m_deadwood, m_rock])
    deco.parent = base
    export_glb("base_wald.glb", [base], ground=False)


def build_stadt_base() -> None:
    clear_scene()
    base = build_layered_land_block(
        top_hex="#9B9E9F",
        top_rim_hex="#474A4D",
        soil_hex="#73665A",
        rock_hex="#595B5E",
        size=12.0,
    )

    m_asphalt = make_material("StadtAsphalt", "#5A5E63", roughness=0.88)
    m_park = make_material("StadtPark", "#7BB55A", roughness=0.86)
    m_wall1 = make_material("StadtWallCream", "#E8DCC8", roughness=0.84)
    m_wall2 = make_material("StadtWallPeach", "#DDB898", roughness=0.84)
    m_wall3 = make_material("StadtWallBlue", "#B8C9D9", roughness=0.84)
    m_roof = make_material("StadtRoof", "#B85C48", roughness=0.82)
    m_win = make_material("StadtWindow", "#5B7D99", roughness=0.35)
    m_bench = make_material("StadtBench", "#8A5E3B", roughness=0.86)

    bm = bmesh.new()
    # Straße quer durch
    bm_add_box(bm, (11.6, 2.3, 0.03), center=(0.0, -1.3, 0.015), mat_idx=0)
    # Grüne Parkfläche in der Mitte/Nord
    bm_add_box(bm, (6.2, 4.6, 0.05), center=(-0.4, 2.4, 0.025), mat_idx=1, bevel=0.04)

    # 3 stilisierte Wohnhäuser am Rand (lassen Innenhof/Park frei sichtbar!)
    houses = [
        (-4.5, 4.3, 2.1, 2.0, 2.4, 2),
        (4.3, 4.2, 2.3, 2.1, 3.0, 3),
        (4.4, -4.2, 2.2, 1.9, 2.2, 4),
    ]
    for hx, hy, w, d, h, w_idx in houses:
        bm_add_box(bm, (w, d, h), center=(hx, hy, h * 0.5), mat_idx=w_idx)
        # Satteldach / Flachdach-Abschluss
        bm_add_cone(bm, max(w, d) * 0.72, 0.08, 0.85, 4, center=(hx, hy, h + 0.42), rot_deg=(0, 0, 45), mat_idx=5)
        # Fenster-Akzente
        for wy in (0.75, 1.55):
            if wy < h - 0.3:
                bm_add_box(bm, (0.38, d + 0.06, 0.42), center=(hx - 0.42, hy, wy), mat_idx=6)
                bm_add_box(bm, (0.38, d + 0.06, 0.42), center=(hx + 0.42, hy, wy), mat_idx=6)

    # Parkbank
    bm_add_box(bm, (1.15, 0.36, 0.10), center=(-0.4, 0.6, 0.28), mat_idx=7)
    bm_add_box(bm, (1.15, 0.08, 0.34), center=(-0.4, 0.76, 0.46), mat_idx=7)
    bm_add_box(bm, (0.09, 0.32, 0.28), center=(-0.86, 0.6, 0.14), mat_idx=0)
    bm_add_box(bm, (0.09, 0.32, 0.28), center=(0.06, 0.6, 0.14), mat_idx=0)

    deco = create_multi_mat_mesh(
        "StadtDeco", bm, [m_asphalt, m_park, m_wall1, m_wall2, m_wall3, m_roof, m_win, m_bench]
    )
    deco.parent = base
    export_glb("base_stadt.glb", [base], ground=False)


def build_gewaesser_base() -> None:
    """Teich-Querschnitt: halbtransparenter Wasserwürfel + sichtbarer Teichboden + Uferrand."""
    clear_scene()
    m_shore = make_material("TeichShore", "#74AD54", roughness=0.88)
    m_sand = make_material("TeichBottomSand", "#C4AF82", roughness=0.92)
    m_soil = make_material("TeichSoil", "#7C5A3D", roughness=0.90)
    m_rock = make_material("TeichRock", "#7D7F7D", roughness=0.88)
    m_rim = make_material("TeichRim", "#4D4032", roughness=0.88)
    m_reed = make_material("TeichReed", "#5C8F40", roughness=0.86)
    m_cattail = make_material("TeichCattail", "#5E3A24", roughness=0.88)

    bm = bmesh.new()
    # Teichboden (Z: -1.85 bis -1.55)
    bm_add_box(bm, (12.0, 12.0, 0.32), center=(0.0, 0.0, -1.71), mat_idx=1)
    bm_add_box(bm, (11.8, 11.8, 0.42), center=(0.0, 0.0, -2.08), mat_idx=2)
    bm_add_box(bm, (12.0, 12.0, 0.22), center=(0.0, 0.0, -2.38), mat_idx=4)

    # Uferstreifen an zwei Seiten (Nord & West), damit die Vorder- und Ostseite
    # einen klaren Aquarium-/Querschnitt-Blick ins Wasser bieten!
    bm_add_box(bm, (12.0, 2.3, 1.85), center=(0.0, 4.85, -0.74), mat_idx=2)
    bm_add_box(bm, (12.0, 2.35, 0.24), center=(0.0, 4.85, 0.16), mat_idx=0, bevel=0.05)

    bm_add_box(bm, (2.2, 9.7, 1.85), center=(-4.9, -1.15, -0.74), mat_idx=2)
    bm_add_box(bm, (2.25, 9.75, 0.24), center=(-4.9, -1.15, 0.16), mat_idx=0, bevel=0.05)

    # Ufer-Steine & Unterwasser-Kiesel
    for sx, sy, sz, sr in [
        (-3.7, 3.6, 0.05, 0.48),
        (-3.2, 3.9, 0.10, 0.32),
        (2.4, 3.7, 0.08, 0.44),
        (1.2, -1.4, -1.46, 0.38),
        (-1.4, -2.5, -1.48, 0.32),
        (3.2, -2.8, -1.46, 0.42),
    ]:
        bm_add_icosphere(bm, sr, 1, (1.25, 0.95, 0.60), (sx, sy, sz), mat_idx=3)

    # Schilf-Büschel am Uferrand
    rng = random.Random(42)
    for rx, ry in [(-3.8, 4.1), (-2.2, 4.0), (0.8, 4.1), (3.4, 4.0), (-4.1, 1.8), (-4.0, -1.6)]:
        for _ in range(4):
            ox = rx + rng.uniform(-0.35, 0.35)
            oy = ry + rng.uniform(-0.28, 0.28)
            h = rng.uniform(0.9, 1.45)
            bm_add_cone(bm, 0.035, 0.012, h, 5, (ox, oy, 0.18 + h * 0.5), (rng.uniform(-7, 7), rng.uniform(-7, 7), 0), mat_idx=5)
        # Rohrkolben-Spitze
        bm_add_cone(bm, 0.055, 0.052, 0.26, 6, (rx, ry, 1.25), mat_idx=6)

    base = create_multi_mat_mesh(
        "DioramaBase", bm, [m_shore, m_sand, m_soil, m_rock, m_rim, m_reed, m_cattail]
    )

    # Separates halbtransparentes Wasservolumen (Name 'WaterVolume' damit Godot es dynamisch trüben/grün färben kann!)
    m_water = make_material("TeichWater", "#4BB8D9", roughness=0.18, alpha=0.42, specular=0.45)
    bm_w = bmesh.new()
    bm_add_box(bm_w, (9.65, 9.55, 1.52), center=(1.12, -1.18, -0.78), mat_idx=0)
    water = create_multi_mat_mesh("WaterVolume", bm_w, [m_water], parent=base)

    export_glb("base_gewaesser.glb", [base], ground=False)


def main() -> None:
    only = None
    if "--" in sys.argv:
        args = sys.argv[sys.argv.index("--") + 1 :]
        if args:
            only = args[0].lower()

    if only in (None, "wiese"):
        build_wiese_base()
    if only in (None, "wald"):
        build_wald_base()
    if only in (None, "stadt"):
        build_stadt_base()
    if only in (None, "gewaesser"):
        build_gewaesser_base()


if __name__ == "__main__":
    main()
