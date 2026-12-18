#ifndef CUSTOM_UN_LIT_INPUT_INCLUDE
#define CUSTOM_UN_LIT_INPUT_INCLUDE


TEXTURE2D(_BaseMap);
SAMPLER(sampler_BaseMap);

//没有在drawmeshinstanced 的block参数配置覆盖的属性，会使用材质面板的数据
UNITY_INSTANCING_BUFFER_START(UnityPerMaterial)
    
    UNITY_DEFINE_INSTANCED_PROP(float4,_BaseMap_ST)
    UNITY_DEFINE_INSTANCED_PROP(float4,_BaseColor)
    UNITY_DEFINE_INSTANCED_PROP(float,_Cutoff)



UNITY_INSTANCING_BUFFER_END(UnityPerMaterial)


struct InputConfig
{
    float2 baseUV;
    float2 detailUV;
};

InputConfig GetInputConfig(float2 baseUV,float2 detailUV = 0.0)
{
    InputConfig config;
    config.baseUV = baseUV;
    config.detailUV = detailUV;
    return config;
    
}



float2 TransformBaseUV(float2 baseUV)
{
    float4 uvST = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_BaseMap_ST);
    float2 uv = baseUV*uvST.xy + uvST.zw;
    return uv;
}

float4 GetBaseColor(InputConfig c)
{
    float4 basemap = SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,c.baseUV);
    float4 color = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_BaseColor);
    return basemap*color;
    
}

float3 GetEmission(InputConfig c)
{
    return GetBaseColor(c).rgb;
}



float GetMetallic(InputConfig c)
{
    return 0.0;
    
}

float GetSmoothness(InputConfig c)
{
    return 0.0;
}

float GetCutoff(InputConfig c)
{
    return UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_Cutoff);
}

#endif