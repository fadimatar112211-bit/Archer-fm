"""Import and audit MATAR Ranger in the Unreal Editor using Interchange.

Run this from Unreal Editor's Python console. It does not run in ordinary Python.
"""
import os
import unreal

PROJECT_DIR = unreal.Paths.project_dir()
SOURCE_GLB = os.path.normpath(os.path.join(
    PROJECT_DIR, "..", "Matar-Unity", "Assets", "Art", "Heroes",
    "Ranger", "ranger_merged_animated.glb"
))
DESTINATION = "/Game/MATAR/Heroes/Ranger/Source"
REPORT_PATH = os.path.join(PROJECT_DIR, "Saved", "MATAR_Ranger_Import_Report.txt")

def write_report(lines):
    os.makedirs(os.path.dirname(REPORT_PATH), exist_ok=True)
    with open(REPORT_PATH, "w", encoding="utf-8") as report:
        report.write("\n".join(lines) + "\n")

if not os.path.isfile(SOURCE_GLB):
    raise RuntimeError("Ranger source GLB not found: " + SOURCE_GLB)

task = unreal.AssetImportTask()
task.filename = SOURCE_GLB
task.destination_path = DESTINATION
task.automated = True
task.replace_existing = False
task.save = True

unreal.log("MATAR: starting Interchange import of " + SOURCE_GLB)
unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([task])

imported_paths = list(task.imported_object_paths or [])
lines = [
    "MATAR RANGER UNREAL EDITOR IMPORT AUDIT",
    "Source: " + SOURCE_GLB,
    "Destination: " + DESTINATION,
    "Imported object count: " + str(len(imported_paths)),
]

classes = {}
for asset_path in imported_paths:
    asset = unreal.EditorAssetLibrary.load_asset(asset_path)
    if not asset:
        lines.append("LOAD FAILED: " + asset_path)
        continue
    class_name = asset.get_class().get_name()
    classes[class_name] = classes.get(class_name, 0) + 1
    lines.append("ASSET: " + class_name + " | " + asset_path)

write_report(lines)
unreal.EditorAssetLibrary.sync_browser_to_objects(imported_paths)

skeletal_meshes = classes.get("SkeletalMesh", 0)
skeletons = classes.get("Skeleton", 0)
animation_sequences = classes.get("AnimSequence", 0)

unreal.log("MATAR RANGER AUDIT: SkeletalMesh={}, Skeleton={}, AnimSequence={}".format(
    skeletal_meshes, skeletons, animation_sequences
))

if skeletal_meshes < 1:
    raise RuntimeError(
        "Import did not produce a SkeletalMesh. Check Interchange GLTF pipeline and "
        "Saved/MATAR_Ranger_Import_Report.txt."
    )
if skeletons < 1:
    raise RuntimeError("Import did not produce a Skeleton. Ranger rig import is not verified.")
if animation_sequences < 8:
    raise RuntimeError(
        "Expected at least 8 AnimSequence assets, got {}. Check the import report and "
        "Interchange animation pipeline.".format(animation_sequences)
    )

lines.append("RESULT: PASS — skeletal mesh, skeleton, and 8+ animation sequences imported.")
write_report(lines)
unreal.log("MATAR RANGER EDITOR IMPORT AUDIT: PASS")
