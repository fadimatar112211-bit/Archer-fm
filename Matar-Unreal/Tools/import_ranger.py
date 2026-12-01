"""Import MATAR's existing Ranger GLB into the Unreal Content Browser.

Run from the Unreal Editor Python console or an Editor Utility.
This script uses Unreal's asset import pipeline; it is not an Editor test by itself.
"""
import os
import unreal

PROJECT_DIR = unreal.Paths.project_dir()
SOURCE_GLB = os.path.normpath(os.path.join(
    PROJECT_DIR, "..", "Matar-Unity", "Assets", "Art", "Heroes",
    "Ranger", "ranger_merged_animated.glb"
))
DESTINATION = "/Game/MATAR/Heroes/Ranger/Source"

if not os.path.isfile(SOURCE_GLB):
    raise RuntimeError("Ranger source GLB not found: " + SOURCE_GLB)

task = unreal.AssetImportTask()
task.filename = SOURCE_GLB
task.destination_path = DESTINATION
task.automated = True
task.replace_existing = False
task.save = True

tools = unreal.AssetToolsHelpers.get_asset_tools()
tools.import_asset_tasks([task])

imported = list(task.imported_object_paths or [])
if not imported:
    raise RuntimeError(
        "Unreal did not report imported Ranger assets. Check Interchange glTF "
        "support and the Editor Output Log."
    )

unreal.log("MATAR RANGER IMPORT: imported {} assets".format(len(imported)))
for asset_path in imported:
    unreal.log("MATAR RANGER ASSET: " + asset_path)

unreal.EditorAssetLibrary.sync_browser_to_objects(imported)
