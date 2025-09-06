using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.RenderGraphModule;
using UnityEngine.Rendering.Universal;

public class OutlineRendererFeature : ScriptableRendererFeature
{
    [System.Serializable]
    public class Settings
    {
        public RenderPassEvent renderPassEvent = RenderPassEvent.AfterRenderingOpaques;
        public LayerMask layerMask = ~0;
    }

    [SerializeField] private Settings settings = new ();
    private OutlineRenderPass _outlinePass;

    public override void Create()
    {
        _outlinePass = new OutlineRenderPass(settings.renderPassEvent, settings.layerMask);
    }

    public override void AddRenderPasses(ScriptableRenderer renderer, ref RenderingData renderingData)
    {
        renderer.EnqueuePass(_outlinePass);
    }
}

public class OutlineRenderPass : ScriptableRenderPass
{
    private class PassData
    {
        internal TextureHandle ColorHandle;
        internal TextureHandle DepthHandle;
        internal RendererListHandle RendererList;
    }
    
    private readonly FilteringSettings _filteringSettings;
    private readonly ShaderTagId _shaderTag = new ("Outline");

    public OutlineRenderPass(RenderPassEvent renderPassEvent, LayerMask layerMask)
    {
        this.renderPassEvent = renderPassEvent;
        _filteringSettings = new FilteringSettings(RenderQueueRange.opaque, layerMask);
    }

    public override void RecordRenderGraph(RenderGraph renderGraph, ContextContainer frameData)
    {
        var cameraData = frameData.Get<UniversalCameraData>();
        var resourceData = frameData.Get<UniversalResourceData>();
        var renderingData = frameData.Get<UniversalRenderingData>();
        var lightData = frameData.Get<UniversalLightData>();
        
        using (var builder = renderGraph.AddRasterRenderPass<PassData>("Outline Pass", out var passData))
        {
            // builder.UseAllGlobalTextures(true);
            
            // レンダーターゲットを設定
            passData.ColorHandle = resourceData.activeColorTexture; // これPassDataにする必要ある？ <- 複数RenderGraphパスがある場合にターゲットを切り替える必要とかが出てくる
            // builder.UseTexture(passData.ColorHandle);
            builder.SetRenderAttachment(passData.ColorHandle, 0);
            passData.DepthHandle = resourceData.activeDepthTexture;
            builder.SetRenderAttachmentDepth(passData.DepthHandle);

            // レンダリングリストの作成
            var sortFlags = cameraData.defaultOpaqueSortFlags;
            var drawSettings = RenderingUtils.CreateDrawingSettings(_shaderTag, renderingData, cameraData, lightData, sortFlags);
            var param = new RendererListParams(renderingData.cullResults, drawSettings, _filteringSettings);
            passData.RendererList = renderGraph.CreateRendererList(param);
            builder.UseRendererList(passData.RendererList);

            // レンダリング関数
            builder.SetRenderFunc((PassData data, RasterGraphContext context) =>
                ExecutePass(data, context));
        }
    }
    
    private static void ExecutePass(PassData data, RasterGraphContext context)
    {
        context.cmd.DrawRendererList(data.RendererList);
    }
}