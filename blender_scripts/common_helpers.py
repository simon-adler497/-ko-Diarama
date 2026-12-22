"""
Gemeinsame Blender-5.3-Hilfsfunktionen für 'Öko-Diorama 3D: Lebensräume entdecken'.
- Saubere Szene zurücksetzen
- Prozedurale matte Low-Poly-Materialien (sRGB -> Linear, Roughness 0.75-0.90)
- Primitive-Builder auf bmesh-Basis (präzise Gelenk-Pivots für Godot-Child-Animationen)
- Grounding auf Z = 0, Scale = (1, 1, 1)
- glTF/GLB-Export (Y-up, export_apply=True) inkl. Dreiecks-Budget-Ausgabe
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector, Euler

MODELS_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "godot_project", "assets", "models")
)


def clear_scene() -> None:
    """Leert die aktuelle Blender-Szene vollständig."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Sicherstellen, dass eine aktive Collection existiert
    if bpy.context.scene.collection is None:
        col = bpy.data.collections.new("Collection")
        bpy.context.scene.collection.children.link(col)


def srgb_to_linear(c: float) -> float:
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_color: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = hex_color.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, alpha)


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.84,
    metallic: float = 0.0,
    alpha: float = 1.0,
    specular: float = 0.22,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    """Erstellt oder wiederverwendet ein mattes Low-Poly-Material (Blender 5.3 kompatibel)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True

    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")

    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular

    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"

    if emission_hex and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex, 1.0)
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    return mat


def set_flat_shading(obj: bpy.types.Object) -> None:
    if obj.type != "MESH" or obj.data is None:
        return
    mesh = obj.data
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [False] * len(mesh.polygons))
    mesh.update()


def set_smooth_shading(obj: bpy.types.Object) -> None:
    if obj.type != "MESH" or obj.data is None:
        return
    mesh = obj.data
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def create_mesh_obj(
    name: str,
    bm: bmesh.types.BMesh,
    material: bpy.types.Material | None = None,
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
    flat: bool = True,
) -> bpy.types.Object:
    """Erstellt ein Mesh-Objekt aus einem bmesh mit sauberem Pivot bei `location`."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(location)
    obj.scale = (1.0, 1.0, 1.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)

    if material is not None:
        obj.data.materials.append(material)

    if parent is not None:
        obj.parent = parent
        # location ist lokal relativ zum Parent
        obj.location = Vector(location)

    if flat:
        set_flat_shading(obj)
    else:
        set_smooth_shading(obj)

    return obj


def bm_add_box(
    bm: bmesh.types.BMesh,
    size: tuple[float, float, float],
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
    bevel: float = 0.0,
) -> list:
    existing_faces = set(bm.faces)
    sx, sy, sz = size
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((sx, sy, sz, 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = ret["verts"]
    if bevel > 0.0:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    for f in bm.faces:
        if f.is_valid and f not in existing_faces:
            f.material_index = mat_idx
    return verts


def bm_add_icosphere(
    bm: bmesh.types.BMesh,
    radius: float = 0.5,
    subdivisions: int = 1,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> list:
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
    )
    ret = bmesh.ops.create_icosphere(
        bm, subdivisions=subdivisions, radius=radius, matrix=mat
    )
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
    return verts


def bm_add_cone(
    bm: bmesh.types.BMesh,
    radius1: float,
    radius2: float,
    depth: float,
    segments: int = 6,
    center: tuple[float, float, float] = (0.0, 0.0, 0.0),
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
    cap_ends: bool = True,
) -> list:
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(tuple(math.radians(a) for a in rot_deg), "XYZ").to_matrix().to_4x4()
    )
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=mat,
    )
    verts = ret["verts"]
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
    return verts


def create_multi_mat_mesh(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list[bpy.types.Material],
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    parent: bpy.types.Object | None = None,
    flat: bool = True,
) -> bpy.types.Object:
    """Erstellt ein Mesh-Objekt mit mehreren Material-Slots (über face.material_index)."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(location)
    obj.scale = (1.0, 1.0, 1.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)

    for mat in materials:
        obj.data.materials.append(mat)

    if parent is not None:
        obj.parent = parent
        obj.location = Vector(location)

    if flat:
        set_flat_shading(obj)
    else:
        set_smooth_shading(obj)

    return obj


def ground_hierarchy(root_objects: list[bpy.types.Object], target_z: float = 0.0) -> float:
    """Verschiebt alle Root-Objekte in Z so, dass der tiefste Vertex auf target_z liegt."""
    bpy.context.view_layer.update()
    all_objs = []
    for r in root_objects:
        all_objs.append(r)
        all_objs.extend(r.children_recursive)

    min_z = float("inf")
    for obj in all_objs:
        if obj.type != "MESH" or obj.data is None:
            continue
        mw = obj.matrix_world
        for v in obj.data.vertices:
            wz = (mw @ v.co).z
            if wz < min_z:
                min_z = wz

    if min_z == float("inf"):
        return 0.0

    dz = target_z - min_z
    if abs(dz) > 1e-6:
        for r in root_objects:
            # Wenn r ein Mesh ist und keine Kinder mit verschobenen Pivots hat, verschieben wir r.location.z
            r.location.z += dz
    bpy.context.view_layer.update()
    return dz


def count_tris(objects: list[bpy.types.Object]) -> int:
    total = 0
    seen = set()
    for o in objects:
        stack = [o] + list(o.children_recursive)
        for obj in stack:
            if obj.name in seen or obj.type != "MESH" or obj.data is None:
                continue
            seen.add(obj.name)
            obj.data.calc_loop_triangles()
            total += len(obj.data.loop_triangles)
    return total


def export_glb(filename: str, root_objects: list[bpy.types.Object] | None = None, ground: bool = True) -> str:
    """Exportiert die angegebenen Objekte (oder die gesamte Szene) als .glb nach MODELS_DIR."""
    os.makedirs(MODELS_DIR, exist_ok=True)
    out_path = os.path.join(MODELS_DIR, filename)

    if root_objects is None:
        root_objects = [o for o in bpy.context.scene.objects if o.parent is None]

    if ground:
        ground_hierarchy(root_objects, target_z=0.0)

    # Selektion sauber setzen
    bpy.ops.object.select_all(action="DESELECT")
    export_objs = []
    for r in root_objects:
        export_objs.append(r)
        export_objs.extend(r.children_recursive)

    for obj in export_objs:
        obj.select_set(True)
    if export_objs:
        bpy.context.view_layer.objects.active = export_objs[0]

    tris = count_tris(root_objects)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_animations=False,
    )

    size_kb = os.path.getsize(out_path) / 1024.0
    print(f"[glb] {filename:28s} | {tris:4d} Tris | {size_kb:6.1f} KB")
    return out_path
