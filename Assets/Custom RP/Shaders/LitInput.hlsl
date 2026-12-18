#ifndef CUSTOM_LIT_INPUT_INCLUDE
#define CUSTOM_LIT_INPUT_INCLUDE


TEXTURE2D(_BaseMap);
TEXTURE2D(_EmissionMap);
TEXTURE2D(_MaskMap);

SAMPLER(sampler_BaseMap);


TEXTURE2D(_DetailMap);
SAMPLER(sampler_DetailMap);

TEXTURE2D(_NormalMap);
TEXTURE2D(_DetailNormalMap);

//没有在drawmeshinstanced 的block参数配置覆盖的属性，会使用材质面板的数据
UNITY_INSTANCING_BUFFER_START(UnityPerMaterial)
    
    UNITY_DEFINE_INSTANCED_PROP(float4,_BaseMap_ST)
    UNITY_DEFINE_INSTANCED_PROP(float4,_BaseColor)
    UNITY_DEFINE_INSTANCED_PROP(float,_Cutoff)

    UNITY_DEFINE_INSTANCED_PROP(float,_Metallic)
    UNITY_DEFINE_INSTANCED_PROP(float,_Smoothness)


    UNITY_DEFINE_INSTANCED_PROP(float4,_EmissionColor)


    UNITY_DEFINE_INSTANCED_PROP(float,_FresnelStrength)

    UNITY_DEFINE_INSTANCED_PROP(float,_OcclusionStrength)
    
    UNITY_DEFINE_INSTANCED_PROP(float4,_DetailMap_ST)

    UNITY_DEFINE_INSTANCED_PROP(float,_DetailAlbedo)

    UNITY_DEFINE_INSTANCED_PROP(float,_DetailSmoothness)

    UNITY_DEFINE_INSTANCED_PROP(float,_NormalScale)
    UNITY_DEFINE_INSTANCED_PROP(float,_DetailNormalScale)

UNITY_INSTANCING_BUFFER_END(UnityPerMaterial)


struct InputConfig
{
    float2 baseUV;
    float2 detailUV;
    bool useMask;
    bool useDetail;
};

InputConfig GetInputConfig(float2 baseUV,float2 detailUV = 0.0)
{
    InputConfig config;
    config.baseUV = baseUV;
    config.detailUV = detailUV;
    config.useMask = false;
    config.useDetail = false;
    return config;
    
}

float2 TransformBaseUV(float2 baseUV)
{
    float4 uvST = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_BaseMap_ST);
    float2 uv = baseUV*uvST.xy + uvST.zw;
    return uv;
}

float2 TransformDetailUV(float2 detailUV)
{
    float4 detailST = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_DetailMap_ST);
    return detailUV*detailST.xy + detailST.zw;
}



float4 GetDetail(InputConfig c)
{
    if (c.useDetail)
    {
        float4 map = SAMPLE_TEXTURE2D(_DetailMap,sampler_DetailMap,c.detailUV);
        return map*2.0-1.0;   
    }
    
    return 0.0;
    
}



float4 GetMask(InputConfig c)
{
    if (c.useMask)
    {
        return SAMPLE_TEXTURE2D(_MaskMap,sampler_BaseMap,c.baseUV);
    }
    return 1.0;
}


float4 GetBaseColor(InputConfig c) //默认值，兼容其它不适用c.detailUV的pass
{
    float4 basemap = SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,c.baseUV);
    float4 color = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_BaseColor);
    
    if (c.useDetail)
    {
        //给一个detail强度控制
        float detail = GetDetail(c).r * UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_DetailAlbedo);
        float mask = GetMask(c).b; //使用上之前的MaskMap MODS 的 D对应的b通道应用遮罩。
    
        //利用detail的灰度分布，插值map，让map在亮的地方接近1，暗的地方接近0
        basemap.rgb = lerp(sqrt(basemap.rgb), detail< 0?0.0:1.0,abs(detail)*mask);    
    
        //让lerp过渡更符合人眼，将map近似转换到感知空间再去做线性插值。之后再转换回线性空间参与光照计算。
        basemap.rgb *= basemap.rgb;     
    
    }
    
    return basemap*color;
    
}

float3 GetEmission(InputConfig c)
{
    float4 emissionMap = SAMPLE_TEXTURE2D(_EmissionMap,sampler_BaseMap,c.baseUV);
     float4 emissionColor = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_EmissionColor);
    return emissionColor.rgb*emissionMap.rgb;
}


float GetMetallic(InputConfig c)
{
    float metallic =  UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_Metallic);
    
    metallic *= GetMask(c).r;
    return metallic;
    
}

float GetSmoothness(InputConfig c)
{
    float smoothness =  UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_Smoothness);
    smoothness *= GetMask(c).a;
    
    float mask =  GetMask(c).b;
    
    if (c.useDetail)
    {
        float detail = GetDetail(c).b*UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_DetailSmoothness);
        smoothness = lerp(smoothness, detail < 0?0.0:1.0,abs(detail)*mask);
    }

    
    return smoothness;
}

float GetOcclusion(InputConfig c)
{
    float occlusionStrength = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_OcclusionStrength);
    
    return lerp(1.0,GetMask(c).g,occlusionStrength);
}







float GetCutoff(InputConfig c)
{
    return UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_Cutoff);
}


float GetFresnelStrength(InputConfig c)
{
    return UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_FresnelStrength);
}


float3 GetNormalTS(InputConfig c)
{
    float4 normalMap = SAMPLE_TEXTURE2D(_NormalMap,sampler_BaseMap,c.baseUV);
    float scale = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_NormalScale);
    float3 normalTS = DecodeNormal(normalMap,scale);

    if (c.useDetail)
    {
        float4 detailNormalMap = SAMPLE_TEXTURE2D(_DetailNormalMap,sampler_BaseMap,c.detailUV);
        float detailNormalScale = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_DetailNormalScale);
        float3 detail = DecodeNormal(detailNormalMap,detailNormalScale);
    
        normalTS = BlendNormalRNM(normalTS,detail);
    }

    
    return normalTS;
}

float3 NormalTangentToWorld(float4 tangentWS,float3 normalTS,float3 normalWS)
{
    float3x3 tangentToWorld = CreateTangentToWorld(normalWS,tangentWS.xyz,tangentWS.w);
    
    return TransformTangentToWorld(normalTS,tangentToWorld);
}


#endif