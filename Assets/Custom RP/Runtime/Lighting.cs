using System.Collections;
using System.Collections.Generic;
using Unity.Collections;
using UnityEngine;
using UnityEngine.Rendering;

public class Lighting
{    
    //pipeline
    private CullingResults cullingResults;

    private const string bufferName = "Lighting";

    private CommandBuffer buffer = new CommandBuffer
    {
        name = bufferName
    };
    
    //light
    private const int maxDirLightCount = 4;
    private const int maxOtherLightCount = 64;
    
    static int dirLightColorsId = Shader.PropertyToID("_DirectionalLightColors");
    static int dirLightDirectionsId = Shader.PropertyToID("_DirectionalLightDirections");
    static int dirLightCountId = Shader.PropertyToID("_DirectionalLightCount");

    static int otherLightColorsId = Shader.PropertyToID("_OtherLightColors");
    static int otherLightPositionsId = Shader.PropertyToID("_OtherLightPositions");
    static int otherLightCountId = Shader.PropertyToID("_OtherLightCount");
    static int otherlightDirectionsId = Shader.PropertyToID("_OtherLightDirections");
    static int otherLightSpotAnglesId = Shader.PropertyToID("_OtherLightSpotAngles");
    static int otherLightShadowDataId = Shader.PropertyToID("_OtherLightShadowData");

    
    private static Vector4[]
        dirLightDirections = new Vector4[maxDirLightCount],
        dirLightColors = new Vector4[maxDirLightCount];
    
    
    private static Vector4[]
        otherLightColors = new Vector4[maxOtherLightCount],
        otherLightPositions = new Vector4[maxOtherLightCount],
        otherlightDirections = new Vector4[maxOtherLightCount],
        otherLightSpotAngles = new Vector4[maxOtherLightCount],
        otherLightShadowData = new Vector4[maxOtherLightCount];

    

    //shadow
    private Shadows shadows = new Shadows();

    static int dirLightShadowDataId = Shader.PropertyToID("_DirectionalLightShadowData");
    
    //storage shadow data per light
    Vector4[] dirShadowData = new Vector4[maxDirLightCount];

    
    
    public void Setup(ScriptableRenderContext context,CullingResults results,ShadowSetting shadowSetting)
    {
        this.cullingResults = results;
        
        buffer.BeginSample(bufferName);
        
        //initalize shadow class and valid shadowedLight Array
        shadows.Setup(context,cullingResults,shadowSetting);
        
        //upload lightdata to GPU buffer and Reserve the valid light index in valid shadowedLight Array
        SetupLights(cullingResults);
        
        //render shadow map for valid light 
        shadows.Render();
        
        
        buffer.EndSample(bufferName);
        
        context.ExecuteCommandBuffer(buffer);
        buffer.Clear();
        
    }

    void SetupLights(CullingResults cullingResults)
    {
        NativeArray<VisibleLight> visibleLights = cullingResults.visibleLights;

        //Directional Light
        int dirLightCount = 0,otherLightCount = 0;
        
        
        for (int i = 0; i < visibleLights.Length; i++)
        {
            VisibleLight visibleLight = visibleLights[i];


            switch (visibleLight.lightType)
            {
                case LightType.Directional:
                    if (dirLightCount < maxDirLightCount)
                    {
                        SetupDirectionalLight(dirLightCount++,i,ref visibleLight);
                    }
                    break;
                case LightType.Point:
                    if (otherLightCount < maxOtherLightCount)
                    {
                        SetupPointLight(otherLightCount++,ref visibleLight);

                    }
                    break;
                case LightType.Spot:
                    if (otherLightCount < maxOtherLightCount)
                    {
                        SetupSpotLight(otherLightCount++, ref visibleLight);
                    }
                    break;
                

            }
            
        }

        
        
        
        buffer.SetGlobalInt(dirLightCountId, dirLightCount);
        if (dirLightCount > 0)
        {
            buffer.SetGlobalVectorArray(dirLightColorsId, dirLightColors);
            buffer.SetGlobalVectorArray(dirLightDirectionsId, dirLightDirections);
            buffer.SetGlobalVectorArray(dirLightShadowDataId, dirShadowData);

        }
        
        buffer.SetGlobalInt(otherLightCountId, otherLightCount);
        if (otherLightCount > 0)
        {
            buffer.SetGlobalVectorArray(otherLightColorsId,otherLightColors);
            buffer.SetGlobalVectorArray(otherLightPositionsId, otherLightPositions);
            buffer.SetGlobalVectorArray(otherlightDirectionsId,otherlightDirections);
            buffer.SetGlobalVectorArray(otherLightSpotAnglesId, otherLightSpotAngles);
            buffer.SetGlobalVectorArray(otherLightShadowDataId, otherLightShadowData
            );            
        }
        
        
        
        
        
    }
    
    

     void SetupDirectionalLight(int index,int visibleLightIndex,ref VisibleLight visibleLight)
     {

         dirLightColors[index] = visibleLight.finalColor;
         dirLightDirections[index] = -visibleLight.localToWorldMatrix.GetColumn(2);
         
         dirShadowData[index] = shadows.ReserveDirectionalShadows
             (visibleLight.light,visibleLightIndex);
 
     }


     void SetupPointLight(int index, ref VisibleLight visibleLight)
     {
         
         
         otherLightColors[index] = visibleLight.finalColor;
         Vector4 position = visibleLight.localToWorldMatrix.GetColumn(3);
         position.w = 1f/Mathf.Max(visibleLight.range*visibleLight.range, 0.001f);
         otherLightPositions[index] = position;
         
         //默认值填充
         otherLightSpotAngles[index] = new Vector4(0f, 1f);
         
         Light light = visibleLight.light;
         otherLightShadowData[index] = shadows.ReserveOtherShadows(light, index);
     }



     void SetupSpotLight(int index, ref VisibleLight visibleLight)
     {
         
   
         otherLightColors[index] = visibleLight.finalColor;
         Vector4 position = visibleLight.localToWorldMatrix.GetColumn(3);
         position.w = 1f/Mathf.Max(visibleLight.range*visibleLight.range, 0.001f);
         otherLightPositions[index] = position;
         
         otherlightDirections[index] = -visibleLight.localToWorldMatrix.GetColumn(2);
         
         Light light = visibleLight.light;
         float innerCos = Mathf.Cos(Mathf.Deg2Rad * 0.5f * light.innerSpotAngle);
         float outerCos = Mathf.Cos(Mathf.Deg2Rad * 0.5f * visibleLight.spotAngle);
         float angleRangeInv = 1f / Mathf.Max(innerCos - outerCos, 0.001f);
         otherLightSpotAngles[index] = new Vector4(
             angleRangeInv, -outerCos * angleRangeInv
         );
         
         otherLightShadowData[index] = shadows.ReserveOtherShadows(light, index);

     }



     public void Cleanup()
     {
         shadows.Cleanup();
         
         
     }
     
     
}   
    
