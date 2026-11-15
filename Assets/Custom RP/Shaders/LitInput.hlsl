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

float4 GetDetail(float2 detailUV)
{
    float4 map = SAMPLE_TEXTURE2D(_DetailMap,sampler_DetailMap,detailUV);
    return map*2.0-1.0;
}


float4 GetMask(float2 baseUV)
{
    return SAMPLE_TEXTURE2D(_MaskMap,sampler_BaseMap,baseUV);
}


float4 GetBaseColor(float2 baseUV,float2 detailUV = 0.0) //默认值，兼容其它不适用detailUV的pass
{
    float4 basemap = SAMPLE_TEXTURE2D(_BaseMap,sampler_BaseMap,baseUV);
    float4 color = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_BaseColor);
    
    //给一个detail强度控制
    float detail = GetDetail(detailUV).r * UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_DetailAlbedo);
    float mask = GetMask(baseUV).b; //使用上之前的MaskMap MODS 的 D对应的b通道应用遮罩。
    
    //利用detail的灰度分布，插值map，让map在亮的地方接近1，暗的地方接近0
    basemap.rgb = lerp(sqrt(basemap.rgb), detail< 0?0.0:1.0,abs(detail)*mask);    
    
    //让lerp过渡更符合人眼，将map近似转换到感知空间再去做线性插值。之后再转换回线性空间参与光照计算。
    basemap.rgb *= basemap.rgb;     
    
    return basemap*color;
    
}

float3 GetEmission(float2 baseUV)
{
    float4 emissionMap = SAMPLE_TEXTURE2D(_EmissionMap,sampler_BaseMap,baseUV);
     float4 emissionColor = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_EmissionColor);
    return emissionColor.rgb*emissionMap.rgb;
}


float GetMetallic(float2 baseUV)
{
    float metallic =  UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_Metallic);
    
    metallic *= GetMask(baseUV).r;
    return metallic;
    
}

float GetSmoothness(float2 baseUV,float2 detailUV = 0.0)
{
    float smoothness =  UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_Smoothness);
    smoothness *= GetMask(baseUV).a;
    
    float mask =  GetMask(baseUV).b;
    float detail = GetDetail(detailUV).b*UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_DetailSmoothness);
    smoothness = lerp(smoothness, detail < 0?0.0:1.0,abs(detail)*mask);
    
    return smoothness;
}

float GetOcclusion(float2 baseUV)
{
    float occlusionStrength = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_OcclusionStrength);
    
    return lerp(1.0,GetMask(baseUV).g,occlusionStrength);
}







float GetCutoff(float2 baseUV)
{
    return UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_Cutoff);
}


float GetFresnelStrength(float2 baseUV)
{
    return UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_FresnelStrength);
}


float3 GetNormalTS(float2 baseUV,float2 detailUV)
{
    float4 normalMap = SAMPLE_TEXTURE2D(_NormalMap,sampler_BaseMap,baseUV);
    float scale = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_NormalScale);
    float3 normalTS = DecodeNormal(normalMap,scale);

    
    float4 detailNormalMap = SAMPLE_TEXTURE2D(_DetailNormalMap,sampler_BaseMap,detailUV);
    float detailNormalScale = UNITY_ACCESS_INSTANCED_PROP(UnityPerMaterial,_DetailNormalScale);
    float3 detail = DecodeNormal(detailNormalMap,detailNormalScale);
    
    normalTS = BlendNormalRNM(normalTS,detail);
    
    return normalTS;
}

float3 NormalTangentToWorld(float4 tangentWS,float3 normalTS,float3 normalWS)
{
    float3x3 tangentToWorld = CreateTangentToWorld(normalWS,tangentWS.xyz,tangentWS.w);
    
    return TransformTangentToWorld(normalTS,tangentToWorld);
}


#endif