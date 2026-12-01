#if UNITY_EDITOR
using UnityEditor;
using UnityEngine;

namespace Matar.EditorTools
{
    public static class RangerImportAudit
    {
        private const string ModelPath = "Assets/Art/Heroes/Ranger/ranger_merged_animated.glb";

        [MenuItem("MATAR/Ranger/Audit Imported Model")]
        public static void Audit()
        {
            Object[] assets = AssetDatabase.LoadAllAssetsAtPath(ModelPath);
            GameObject model = AssetDatabase.LoadAssetAtPath<GameObject>(ModelPath);
            if (model == null)
            {
                Debug.LogError($"[MATAR Ranger] Model not imported or not found at {ModelPath}. Check Unity's glTF importer/package support.");
                return;
            }

            var renderers = model.GetComponentsInChildren<Renderer>(true);
            var animators = model.GetComponentsInChildren<Animator>(true);
            var clips = System.Array.FindAll(assets, a => a is AnimationClip);
            Bounds bounds = new Bounds(model.transform.position, Vector3.zero);
            bool hasBounds = false;
            foreach (Renderer renderer in renderers)
            {
                if (!hasBounds) { bounds = renderer.bounds; hasBounds = true; }
                else bounds.Encapsulate(renderer.bounds);
            }

            Debug.Log($"[MATAR Ranger Audit] Renderers={renderers.Length}, Animators={animators.Length}, AnimationClips={clips.Length}, Height={(hasBounds ? bounds.size.y : 0f):F3} world units");
            foreach (Object clip in clips) Debug.Log($"[MATAR Ranger Clip] {clip.name}");
            if (renderers.Length == 0) Debug.LogError("[MATAR Ranger] No renderers found.");
            if (clips.Length == 0) Debug.LogWarning("[MATAR Ranger] No animation clips found. Verify importer settings and source GLB.");
            if (animators.Length == 0) Debug.LogWarning("[MATAR Ranger] No Animator component found in imported hierarchy.");
            if (hasBounds && bounds.size.y > 5f) Debug.LogWarning("[MATAR Ranger] Model is unusually tall; check import scale before adjusting the source asset.");
        }
    }
}
#endif
