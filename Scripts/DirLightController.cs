using UnityEngine;

public class DirLightController : MonoBehaviour
{ 
    void Update()
    {
        transform.Rotate(0, 20f * Time.deltaTime, 0);
    }
}
