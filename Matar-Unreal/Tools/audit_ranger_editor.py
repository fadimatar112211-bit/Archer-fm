"""Run inside Unreal Editor's Python console after import_ranger.py."""
import os
import re
import unreal

DESTINATION = "/Game/MATAR/Heroes/Ranger/Source"
REPORT_PATH = os.path.join(unreal.Paths.project_dir(), "Saved", "MATAR_Ranger_Editor_Audit.txt")
EXPECTED = ("idle", "walk", "run", "attack", "dodge", "hit", "death", "skill")

paths = unreal.EditorAssetLibrary.list_assets(DESTINATION, recursive=True, include_folder=False)
loaded = [unreal.EditorAssetLibrary.load_asset(path) for path in paths]
loaded = [asset for asset in loaded if asset]
meshes = [a for a in loaded if a.get_class().get_name() == "SkeletalMesh"]
skeletons = [a for a in loaded if a.get_class().get_name() == "Skeleton"]
sequences = [a for a in loaded if a.get_class().get_name() == "AnimSequence"]

lines = [
    "MATAR RANGER EDITOR AUDIT",
    "Destination: " + DESTINATION,
    "Skeletal meshes: " + str(len(meshes)),
    "Skeleton assets: " + str(len(skeletons)),
    "Animation sequences: " + str(len(sequences)),
]
errors = []
if not meshes:
    errors.append("No SkeletalMesh imported.")
if not skeletons:
    errors.append("No Skeleton imported.")

def clip_match(asset_name, clip):
    return re.search(r"(^|[^a-z])" + re.escape(clip) + r"($|[^a-z])", asset_name.lower()) is not None

for clip in EXPECTED:
    matches = [a for a in sequences if clip_match(a.get_name(), clip)]
    lines.append("CLIP " + clip + ": " + (", ".join(a.get_path_name() for a in matches) if matches else "MISSING"))
    if not matches:
        errors.append("Missing AnimSequence for " + clip)

if meshes and sequences:
    try:
        mesh_skeleton = meshes[0].get_editor_property("skeleton")
        if not mesh_skeleton:
            errors.append("SkeletalMesh has no assigned Skeleton.")
        else:
            lines.append("MESH SKELETON: " + mesh_skeleton.get_path_name())
            for sequence in sequences:
                sequence_skeleton = sequence.get_editor_property("skeleton")
                if not sequence_skeleton:
                    errors.append("Animation has no Skeleton: " + sequence.get_path_name())
                elif sequence_skeleton.get_path_name() != mesh_skeleton.get_path_name():
                    errors.append("Skeleton mismatch: " + sequence.get_path_name())
    except Exception as exc:
        errors.append("Could not inspect Skeleton links: " + str(exc))

for sequence in sequences:
    try:
        length = float(sequence.get_editor_property("sequence_length"))
        lines.append("ANIMATION " + sequence.get_name() + " | seconds=" + str(round(length, 3)))
        if length <= 0:
            errors.append("Animation has invalid duration: " + sequence.get_path_name())
    except Exception as exc:
        errors.append("Could not inspect animation duration for " + sequence.get_path_name() + ": " + str(exc))

lines.append("RESULT: " + ("FAIL" if errors else "PASS"))
lines.extend("ERROR: " + error for error in errors)
os.makedirs(os.path.dirname(REPORT_PATH), exist_ok=True)
with open(REPORT_PATH, "w", encoding="utf-8") as report:
    report.write("\n".join(lines) + "\n")
for line in lines:
    unreal.log(line)
if errors:
    raise RuntimeError("Ranger Editor audit failed. See Saved/MATAR_Ranger_Editor_Audit.txt")
