#!/usr/bin/env python3
"""
Ruft alle Blender-Asset-Skripte nacheinander auf und exportiert sämtliche
Diorama-Sockel (4) sowie alle 24 Arten-Modelle (.glb) nach godot_project/assets/models/.

Aufruf:
  blender --background --python blender_scripts/build_all.py
oder direkt mit Python (ruft Blender als Subprozess auf):
  python blender_scripts/build_all.py
"""

import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = [
    "build_diorama_bases.py",
    "build_wiese.py",
    "build_wald.py",
    "build_stadt.py",
    "build_gewaesser.py",
]


def run_inside_blender() -> None:
    sys.path.insert(0, HERE)
    import build_diorama_bases
    import build_wiese
    import build_wald
    import build_stadt
    import build_gewaesser

    print("=== Baue alle 4 Diorama-Sockel ===")
    build_diorama_bases.build_wiese_base()
    build_diorama_bases.build_wald_base()
    build_diorama_bases.build_stadt_base()
    build_diorama_bases.build_gewaesser_base()

    print("\n=== Baue Lebensraum Wiese (6 Modelle) ===")
    build_wiese.main()

    print("\n=== Baue Lebensraum Wald (6 Modelle) ===")
    build_wald.main()

    print("\n=== Baue Lebensraum Stadt (6 Modelle) ===")
    build_stadt.main()

    print("\n=== Baue Lebensraum Gewässer (6 Modelle) ===")
    build_gewaesser.main()

    print("\nFertig! Alle 28 .glb-Modelle erfolgreich exportiert.")


def run_via_subprocess() -> None:
    candidates = [
        "blender",
        r"C:\Program Files\Blender Foundation\Blender 5.3\blender.exe",
    ]
    blender_exe = next((c for c in candidates if os.path.exists(c)), "blender")
    cmd = [blender_exe, "--background", "--python", os.path.abspath(__file__)]
    subprocess.run(cmd, check=True)


if __name__ == "__main__":
    try:
        import bpy  # noqa: F401
        run_inside_blender()
    except ImportError:
        run_via_subprocess()
