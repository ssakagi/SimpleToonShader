using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEditor;
using Unity.Collections;
using Unity.Jobs;
using System.IO;
using System.Linq;
using Unity.Collections.LowLevel.Unsafe;

public class ModelOutlineImporter : AssetPostprocessor
{
    // 複製モデルBのスムーズ化された法線情報を辞書として収集するJob構造体
    private struct CollectNormalJob : IJobParallelFor
    {
        [ReadOnly] public NativeArray<Vector3> normals, vertrx;
        [NativeDisableContainerSafetyRestriction]
        private NativeArray<UnsafeParallelHashMap<Vector3, Vector3>.ParallelWriter> result; // コンテナの中の辞書に対する競合を解決するためParallelWriterを利用
                                                                                           // (コンテナ自体が抱える参照は書き換えられないからそちらは対応不要)

        public CollectNormalJob(NativeArray<Vector3> normals, NativeArray<Vector3> vertrx, 
            NativeArray<UnsafeParallelHashMap<Vector3, Vector3>.ParallelWriter> result)
        {
            this.normals = normals;
            this.vertrx = vertrx;
            this.result = result;
        }

        // result[0]に頂点と法線のペアを記載していき重複頂点が出現すると別の辞書(result[1])に書き込む...ということを規定冊数まで繰り返す
        // 頂点毎に別スレッドで実行されるがスレッドセーフなので上の挙動が保証される
        void IJobParallelFor.Execute(int index)
        {
            for (var i = 0; i < result.Length + 1; i++)
            {
                if (i == result.Length)
                {
                    Debug.LogError($"重複頂点数({i})が制限を超過しています！");
                    break;
                }

                if (result[i].TryAdd(vertrx[index], normals[index]))
                {
                    break;
                }
            }
        }
    }

    // 複製モデルBのスムーズ化された法線をタンジェント空間に変換して元モデルAの頂点カラーに焼き込むJob構造体
    private struct BakeNormalJob : IJobParallelFor
    {
        [ReadOnly] public NativeArray<Vector3> vertrx, normals;
        [ReadOnly] private NativeArray<Vector4> tangents;
        [NativeDisableContainerSafetyRestriction]
        [ReadOnly] private NativeArray<UnsafeParallelHashMap<Vector3, Vector3>> result;
        [ReadOnly] private bool existColors;
        private NativeArray<Color> colors;

        public BakeNormalJob(NativeArray<Vector3> vertrx, NativeArray<Vector3> normals, NativeArray<Vector4> tangents, 
            NativeArray<UnsafeParallelHashMap<Vector3, Vector3>> result, bool existColors, NativeArray<Color> colors)
        {
            this.vertrx = vertrx;
            this.normals = normals;
            this.tangents = tangents;
            this.result = result;
            this.existColors = existColors;
            this.colors = colors;
        }

        void IJobParallelFor.Execute(int index)
        {
            var smoothedNormals = Vector3.zero;
            foreach (var item in result)
            {
                if (item[vertrx[index]] != Vector3.zero)
                    smoothedNormals += item[vertrx[index]]; // 重複頂点の異なるスムーズ化の結果を平均化
                                                            // (たぶん1重複度単位でスムーズ化してるから3重以上に共有された頂点だと複数のスムーズ法線が記録されている？)
                                                            // (というかそれが重複頂点の正体？)
                else
                    break;
            }
            smoothedNormals = smoothedNormals.normalized;

            var binormal = (Vector3.Cross(normals[index], tangents[index]) * tangents[index].w).normalized;

            // Unityのマトリックスは列優先だからTBN行列は下の形:
            // tbn = | T.x  B.x  N.x  0 |
            //       | T.y  B.y  N.y  0 |
            //       | T.z  B.z  N.z  0 |
            //       |  0    0    0   0 |
            // 基底の取り替えを考えればタンジェント空間「へ」の変換に必要なのはこの逆行列だけどTBN行列は直交基底で構成された直交行列なので逆行列は単に転置行列
            var tbn = new Matrix4x4(
                tangents[index],
                binormal,
                normals[index],
                Vector4.zero);
            tbn = tbn.transpose;

            var bakedNormal = tbn.MultiplyVector(smoothedNormals).normalized;

            var color = new Color
            {
                // bakeNormal.zはrgの値から復元できる(法線マップ同様普通元々の頂点の法線と同じような方向を向いているのでz > 0が仮定できる)ので元の頂点カラーの情報をなるたけ残して詰め込む
                r = (bakedNormal.x * 0.5f) + 0.5f,
                g = (bakedNormal.y * 0.5f) + 0.5f,
                b = existColors ? colors[index].b : 1,
                a = existColors ? colors[index].a : 1
            };

            colors[index] = color;
        }
    }

    // 複製モデルB(@@@hoge_ol.fbx)のインポートで実行
    private void OnPreprocessModel()
    {
        if (!assetPath.Contains("@@@"))
            return;
        
        // ModelImporterはモデルそのものではなくモデルのインポートの挙動を司る設定オブジェクト(この設定に従いインポートで勝手にスムーズ化される)
        var model = assetImporter as ModelImporter;
        model.importNormals = ModelImporterNormals.Calculate;
        model.normalCalculationMode = ModelImporterNormalCalculationMode.AngleWeighted;
        model.normalSmoothingAngle = 180.0f;
        model.importAnimation = false;
        model.materialImportMode = ModelImporterMaterialImportMode.None;
        
    }
    
    // 元モデルA(hoge_ol.fbx)のインポートと再インポート(手動)で実行
    private void OnPostprocessModel(GameObject g)
    {
        if (!g.name.Contains("_ol") || g.name.Contains("@@@"))
            return;

        var model = assetImporter as ModelImporter;

        var src = model.assetPath;
        var dst = Path.GetDirectoryName(src) + "/@@@" + Path.GetFileName(src);
        
        if (!File.Exists(Application.dataPath + "/" + dst[7..]))
        {
            AssetDatabase.CopyAsset(src, dst);
            AssetDatabase.ImportAsset(dst);
        }
        else
        {
            var go = AssetDatabase.LoadAssetAtPath<GameObject>(dst);

            Dictionary<string, Mesh> originalMesh = GetMesh(g), smoothedMesh = GetMesh(go);

            foreach (var (key, value) in originalMesh)
            {
                value.colors = ComputeSmoothedNormalByJob(smoothedMesh[key], value);
            }

            AssetDatabase.DeleteAsset(dst);

        }

    }
    private static Dictionary<string, Mesh> GetMesh(GameObject go)
    {
        var dic = go.GetComponentsInChildren<MeshFilter>()
            .ToDictionary(item => item.name, item => item.sharedMesh);
        if (dic.Count == 0)
            foreach (var item in go.GetComponentsInChildren<SkinnedMeshRenderer>())
                dic.Add(item.name, item.sharedMesh);
        return dic;
    }

    private static Color[] ComputeSmoothedNormalByJob(Mesh smoothedMesh, Mesh originalMesh, int maxOverlapvertices = 10)
    {
        int svc = smoothedMesh.vertexCount, ovc = originalMesh.vertexCount;
        
        // CollectNormalJob Data
        NativeArray<Vector3> normals = new(smoothedMesh.normals, Allocator.Persistent),
            vertrx = new(smoothedMesh.vertices, Allocator.Persistent);
        var result = new NativeArray<UnsafeParallelHashMap<Vector3, Vector3>>(maxOverlapvertices, Allocator.Persistent);
        var resultParallel = new NativeArray<UnsafeParallelHashMap<Vector3, Vector3>.ParallelWriter>(result.Length, Allocator.Persistent);
        
        // NormalBakeJob Data
        NativeArray<Vector3> normalsO = new (originalMesh.normals, Allocator.Persistent),
            vertrxO = new (originalMesh.vertices, Allocator.Persistent);
        var tangents = new NativeArray<Vector4>(originalMesh.tangents, Allocator.Persistent);
        var colors = new NativeArray<Color>(ovc, Allocator.Persistent);

        for (var i = 0; i < result.Length; i++)
        {
            result[i] = new UnsafeParallelHashMap<Vector3, Vector3>(svc, Allocator.Persistent); // 読み取り専用配列の中身を初期化
            resultParallel[i] = result[i].AsParallelWriter(); // 書き込み専用配列として中身を設定
                                                              // これらが同じ参照を持つのでcollectNormalJobの結果がresultParallel -> result -> normalBakeJobへと流れていく
        }
        var existColors = originalMesh.colors.Length == ovc;
        if (existColors)
            colors.CopyFrom(originalMesh.colors);

        var collectNormalJob = new CollectNormalJob(normals, vertrx, resultParallel);
        var normalBakeJob = new BakeNormalJob(vertrxO, normalsO, tangents, result, existColors, colors);

        // collectNormalJobの完了を待ってnormalBakeJobを開始
        normalBakeJob.Schedule(ovc, 100, collectNormalJob.Schedule(svc, 100)).Complete();

        var resultColors = new Color[colors.Length];
        colors.CopyTo(resultColors);

        normals.Dispose();
        vertrx.Dispose();
        result.Dispose();
        resultParallel.Dispose();
        normalsO.Dispose();
        vertrxO.Dispose();
        tangents.Dispose();
        colors.Dispose();

        return resultColors;
    }
}
