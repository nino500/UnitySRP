#ifndef CUSTOM_LIGHT 
#define CUSTOM_LIGHT



//global custom buffer instead of per material  
#define MAX_DIRECTIONAL_LIGHT_COUNT 4
#define MAX_OTHER_LIGHT_COUNT 64

CBUFFER_START(_CustomLight)
    int _DirectionalLightCount;
    float4 _DirectionalLightColors[MAX_DIRECTIONAL_LIGHT_COUNT];
    float4 _DirectionalLightDirections[MAX_DIRECTIONAL_LIGHT_COUNT];
    float4 _DirectionalLightShadowData[MAX_DIRECTIONAL_LIGHT_COUNT];

    int _OtherLightCount;
    float4 _OtherLightColors[MAX_OTHER_LIGHT_COUNT];
    float4 _OtherLightPositions[MAX_OTHER_LIGHT_COUNT];
    float4 _OtherLightDirections[MAX_OTHER_LIGHT_COUNT];
    float4 _OtherLightSpotAngles[MAX_OTHER_LIGHT_COUNT];
    float4 _OtherLightShadowData[MAX_OTHER_LIGHT_COUNT];



CBUFFER_END




struct Light
{
    float3 color;
    float3 direction;
    float attenuation;
};



float Sqar(float v)
{
    return v*v;
}

//getter
int GetDirectionalLightCount()
{
    return _DirectionalLightCount;
}

int GetOtherLightCount()
{
    return _OtherLightCount;
}


//
DirectionalShadowData GetDirectionalShadowData(int index,ShadowData shadowData)
{
    DirectionalShadowData data;
    data.shadowStrength = _DirectionalLightShadowData[index].x;//*shadowData.strength;
    data.tileIndex = _DirectionalLightShadowData[index].y + shadowData.cascadeIndex;
    data.normalBias = _DirectionalLightShadowData[index].z;
    
    data.shadowMaskChannel =  _DirectionalLightShadowData[index].w;
    
    
    return data;

}



Light GetDirectionalLight(int index,Surface surfaceWS,ShadowData shadowData)
{
    Light light;
    light.color = _DirectionalLightColors[index].rgb;
    light.direction = _DirectionalLightDirections[index].xyz;
    
    
    
    DirectionalShadowData dirShadowData = GetDirectionalShadowData(index,shadowData);
    light.attenuation = GetDirectionalShadowAttenuation(dirShadowData,shadowData,surfaceWS);
    return light;
}





OtherShadowData GetOtherShadowData (int lightIndex) {
    OtherShadowData data;
    data.strength = _OtherLightShadowData[lightIndex].x;
    data.shadowMaskChannel = _OtherLightShadowData[lightIndex].w;
    return data;
}


Light GetOtherLight(int index, Surface surfaceWS,ShadowData shadowData)
{
	
    
    Light light;
    light.color = _OtherLightColors[index].rgb;
    float3 rays = _OtherLightPositions[index].xyz - surfaceWS.positionWS;
    light.direction = normalize(rays);
    
    //point
    float distanceSqar = dot(rays,rays);
    float rangeAttenuation  =  Sqar(saturate(1.0-Sqar(distanceSqar*_OtherLightPositions[index].w)));
    
    //spot
    float4 spotAngles = _OtherLightSpotAngles[index];
    float spotAttenuation = Sqar(
        saturate(dot(_OtherLightDirections[index].xyz, light.direction) *
        spotAngles.x + spotAngles.y)
    );

    //shadowMask
    OtherShadowData otherShadowData = GetOtherShadowData(index);

    float shadowMaskAttenuation = GetOtherShadowAttenuation(otherShadowData,shadowData,surfaceWS);
    
    light.attenuation = shadowMaskAttenuation*spotAttenuation*rangeAttenuation/distanceSqar;
    return light;
}





#endif
