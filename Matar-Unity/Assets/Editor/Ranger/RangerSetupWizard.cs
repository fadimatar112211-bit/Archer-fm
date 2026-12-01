#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEngine;

namespace Matar.EditorTools
{
    /// <summary>
    /// Creates a reusable Ranger prefab and a starter Mecanim controller
    /// after glTFast has imported the source GLB.
    /// </summary>
    public static class RangerSetupWizard
    {
        private const string ModelPath = "Assets/Art/Heroes/Ranger/ranger_merged_animated.glb";
        private const string OutputFolder = "Assets/Prefabs/Heroes";
        private const string ControllerPath = "Assets/Art/Heroes/Ranger/Ranger.controller";
        private const string PrefabPath = OutputFolder + "/Ranger.prefab";

        [MenuItem("MATAR/Ranger/Build Ranger Prefab and Animator")]
        public static void Build()
        {
            GameObject source = AssetDatabase.LoadAssetAtPath<GameObject>(ModelPath);
            if (source == null)
            {
                Debug.LogError("[MATAR Ranger Setup] GLB is not imported yet. Wait for glTFast to finish, then run this command again.");
                return;
            }

            AnimationClip[] clips = AssetDatabase.LoadAllAssetsAtPath(ModelPath)
                .OfType<AnimationClip>()
                .Where(c => c != null && !c.name.StartsWith("__preview__", StringComparison.OrdinalIgnoreCase))
                .ToArray();

            if (clips.Length == 0)
            {
                Debug.LogError("[MATAR Ranger Setup] No animation clips were found in the imported GLB. Check the GLB import settings before creating a prefab.");
                return;
            }

            EnsureFolder("Assets/Prefabs");
            EnsureFolder(OutputFolder);
            AnimatorController controller = BuildController(clips);

            GameObject instance = PrefabUtility.InstantiatePrefab(source) as GameObject;
            if (instance == null) instance = UnityEngine.Object.Instantiate(source);
            instance.name = "Ranger";

            Animator animator = instance.GetComponentInChildren<Animator>(true);
            if (animator == null) animator = instance.AddComponent<Animator>();
            animator.runtimeAnimatorController = controller;
            animator.applyRootMotion = false;

            CharacterController characterController = instance.GetComponent<CharacterController>();
            if (characterController == null) characterController = instance.AddComponent<CharacterController>();
            characterController.height = 1.8f;
            characterController.radius = 0.32f;
            characterController.center = new Vector3(0f, 0.9f, 0f);
            characterController.minMoveDistance = 0f;

            Matar.Gameplay.RangerMotor motor = instance.GetComponent<Matar.Gameplay.RangerMotor>();
            if (motor == null) motor = instance.AddComponent<Matar.Gameplay.RangerMotor>();
            SerializedObject motorData = new SerializedObject(motor);
            motorData.FindProperty("animator").objectReferenceValue = animator;
            motorData.ApplyModifiedPropertiesWithoutUndo();

            PrefabUtility.SaveAsPrefabAsset(instance, PrefabPath);
            UnityEngine.Object.DestroyImmediate(instance);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();

            Debug.Log($"[MATAR Ranger Setup] Prefab created: {PrefabPath}. Clips detected: {clips.Length}. Review scale, capsule fit and animation orientation in the Scene before gameplay use.");
            EditorGUIUtility.PingObject(AssetDatabase.LoadAssetAtPath<GameObject>(PrefabPath));
        }

        private static AnimatorController BuildController(AnimationClip[] clips)
        {
            if (AssetDatabase.LoadAssetAtPath<AnimatorController>(ControllerPath) != null)
                AssetDatabase.DeleteAsset(ControllerPath);
            AnimatorController controller = AnimatorController.CreateAnimatorControllerAtPath(ControllerPath);
            controller.AddParameter("MoveSpeed", AnimatorControllerParameterType.Float);
            foreach (string trigger in new[] { "Attack", "Dodge", "Hit", "Death", "Skill" })
                controller.AddParameter(trigger, AnimatorControllerParameterType.Trigger);

            AnimatorStateMachine machine = controller.layers[0].stateMachine;
            AnimationClip idle = FindClip(clips, "idle");
            AnimationClip walk = FindClip(clips, "walk");
            AnimationClip run = FindClip(clips, "run");
            if (idle == null) idle = clips[0];

            AnimatorState idleState = machine.AddState("Idle");
            idleState.motion = idle;
            machine.defaultState = idleState;

            AnimatorState walkState = walk != null ? machine.AddState("Walk") : null;
            if (walkState != null) walkState.motion = walk;
            AnimatorState runState = run != null ? machine.AddState("Run") : null;
            if (runState != null) runState.motion = run;

            if (walkState != null)
            {
                AddSpeedTransition(idleState, walkState, 0.1f, true);
                AddSpeedTransition(walkState, idleState, 0.1f, false);
            }
            if (runState != null && walkState != null)
            {
                AddSpeedTransition(walkState, runState, 0.65f, true);
                AddSpeedTransition(runState, walkState, 0.65f, false);
            }
            else if (runState != null)
            {
                AddSpeedTransition(idleState, runState, 0.1f, true);
                AddSpeedTransition(runState, idleState, 0.1f, false);
            }

            AddActionState(machine, idleState, clips, "attack", "Attack");
            AddActionState(machine, idleState, clips, "dodge", "Dodge");
            AddActionState(machine, idleState, clips, "hit", "Hit");
            AddActionState(machine, idleState, clips, "death", "Death", false);
            AddActionState(machine, idleState, clips, "skill", "Skill");

            EditorUtility.SetDirty(controller);
            return controller;
        }

        private static void AddActionState(AnimatorStateMachine machine, AnimatorState idle, AnimationClip[] clips, string clipToken, string trigger)
        {
            AnimationClip clip = FindClip(clips, clipToken);
            if (clip == null) return;
            AnimatorState action = machine.AddState(char.ToUpperInvariant(clipToken[0]) + clipToken.Substring(1));
            action.motion = clip;
            AnimatorStateTransition enter = machine.AddAnyStateTransition(action);
            enter.hasExitTime = false;
            enter.duration = 0.08f;
            enter.AddCondition(AnimatorConditionMode.If, 0f, trigger);
            if (trigger == "Death") return;
            AnimatorStateTransition exit = action.AddTransition(idle);
            exit.hasExitTime = true;
            exit.exitTime = 0.95f;
            exit.duration = 0.1f;
        }

        private static void AddSpeedTransition(AnimatorState from, AnimatorState to, float threshold, bool greater)
        {
            AnimatorStateTransition transition = from.AddTransition(to);
            transition.hasExitTime = false;
            transition.duration = 0.12f;
            transition.AddCondition(greater ? AnimatorConditionMode.Greater : AnimatorConditionMode.Less, threshold, "MoveSpeed");
        }

        private static AnimationClip FindClip(AnimationClip[] clips, string token)
        {
            return clips.FirstOrDefault(c => c.name.IndexOf(token, StringComparison.OrdinalIgnoreCase) >= 0);
        }

        private static void EnsureFolder(string path)
        {
            if (AssetDatabase.IsValidFolder(path)) return;
            string parent = System.IO.Path.GetDirectoryName(path)?.Replace('\\', '/');
            string folder = System.IO.Path.GetFileName(path);
            if (!string.IsNullOrEmpty(parent) && !AssetDatabase.IsValidFolder(parent)) EnsureFolder(parent);
            AssetDatabase.CreateFolder(parent, folder);
        }
    }
}
#endif
