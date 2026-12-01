using System;
using System.IO;
using System.Linq;
using System.Text;
using UnityEditor;
using UnityEngine;

namespace Matar.Editor
{
    /// <summary>
    /// Headless CI audit. Unity imports the GLB through glTFast before this method runs.
    /// Writes a machine-readable report and fails the job when required model data is absent.
    /// </summary>
    public static class RangerCiAudit
    {
        private const string ModelPath = "Assets/Art/Heroes/Ranger/ranger_merged_animated.glb";
        private const string ReportPath = "Artifacts/ranger-import-audit.txt";

        public static void Run()
        {
            Directory.CreateDirectory("Artifacts");
            var report = new StringBuilder();
            report.AppendLine("MATAR RANGER IMPORT AUDIT");
            report.AppendLine("Unity: " + Application.unityVersion);
            report.AppendLine("Model: " + ModelPath);

            var model = AssetDatabase.LoadAssetAtPath<GameObject>(ModelPath);
            if (model == null)
            {
                report.AppendLine("FAIL: GLB did not import as a GameObject.");
                File.WriteAllText(ReportPath, report.ToString());
                throw new Exception("Ranger GLB import failed. See " + ReportPath);
            }

            var renderers = model.GetComponentsInChildren<Renderer>(true);
            var animators = model.GetComponentsInChildren<Animator>(true);
            var clips = AssetDatabase.LoadAllAssetsAtPath(ModelPath)
                .OfType<AnimationClip>()
                .Where(c => !c.name.StartsWith("__preview__", StringComparison.OrdinalIgnoreCase))
                .ToArray();

            report.AppendLine("Renderers: " + renderers.Length);
            report.AppendLine("Animators: " + animators.Length);
            report.AppendLine("Animation clips: " + clips.Length);
            foreach (var clip in clips)
                report.AppendLine("CLIP: " + clip.name + " | length=" + clip.length.ToString("F2") + "s");

            var bounds = new Bounds(model.transform.position, Vector3.zero);
            foreach (var renderer in renderers)
                bounds.Encapsulate(renderer.bounds);

            report.AppendLine("World bounds size: " + bounds.size);
            report.AppendLine("Approx height: " + bounds.size.y.ToString("F3"));
            report.AppendLine("Skinned meshes: " + model.GetComponentsInChildren<SkinnedMeshRenderer>(true).Length);

            var ok = renderers.Length > 0 && animators.Length > 0 && clips.Length > 0;
            report.AppendLine(ok ? "RESULT: PASS (structural import only; not visual approval)" :
                "RESULT: FAIL (missing renderer, animator, or animation clips)");
            File.WriteAllText(ReportPath, report.ToString());

            if (!ok)
                throw new Exception("Ranger structural import audit failed. See " + ReportPath);

            Debug.Log(report.ToString());
        }
    }
}
