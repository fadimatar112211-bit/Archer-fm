using UnityEngine;

namespace Matar.Gameplay
{
    [RequireComponent(typeof(CharacterController))]
    public sealed class RangerMotor : MonoBehaviour
    {
        [SerializeField] private float moveSpeed = 4.5f;
        [SerializeField] private float turnSpeed = 720f;
        [SerializeField] private Transform cameraTransform;
        [SerializeField] private Animator animator;
        [SerializeField] private string moveSpeedParameter = "MoveSpeed";

        private CharacterController controller;
        private static readonly int MoveSpeedHash = Animator.StringToHash("MoveSpeed");
        private Vector2 moveInput;

        private void Awake()
        {
            controller = GetComponent<CharacterController>();
            if (cameraTransform == null && Camera.main != null)
                cameraTransform = Camera.main.transform;
            if (animator == null)
                animator = GetComponentInChildren<Animator>();
        }

        // UI joysticks can call this method with a normalized [-1, 1] vector.
        public void SetMoveInput(Vector2 input) => moveInput = Vector2.ClampMagnitude(input, 1f);

        private void Update()
        {
            Vector3 forward = cameraTransform != null ? cameraTransform.forward : Vector3.forward;
            Vector3 right = cameraTransform != null ? cameraTransform.right : Vector3.right;
            forward.y = 0f;
            right.y = 0f;
            forward.Normalize();
            right.Normalize();

            Vector3 direction = right * moveInput.x + forward * moveInput.y;
            if (direction.sqrMagnitude > 1f) direction.Normalize();

            controller.Move(direction * (moveSpeed * Time.deltaTime));
            if (direction.sqrMagnitude > 0.0001f)
            {
                Quaternion target = Quaternion.LookRotation(direction, Vector3.up);
                transform.rotation = Quaternion.RotateTowards(transform.rotation, target, turnSpeed * Time.deltaTime);
            }

            if (animator != null)
                animator.SetFloat(Animator.StringToHash(moveSpeedParameter), direction.magnitude, 0.1f, Time.deltaTime);
        }
    }
}
