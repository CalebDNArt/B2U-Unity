Shader "Hidden/B2U/ObjectID"
{
    Properties { }
    SubShader
    {
        Tags { "RenderType"="Opaque" "RenderPipeline"="UniversalPipeline" }
        ZWrite On
        Cull Back

        Pass
        {
            Name "UniversalForward"
            Tags { "LightMode"="UniversalForward" }

            HLSLPROGRAM
            #pragma target 4.5
            #pragma vertex vert
            #pragma fragment frag

            // Required for SRP Batcher and DOTS Instancing compatibility
            #pragma multi_compile_instancing
            #pragma multi_compile _ DOTS_INSTANCING_ON

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"

            struct Attributes
            {
                float4 positionOS : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                nointerpolation float3 objectIDColor : TEXCOORD0;
                UNITY_VERTEX_INPUT_INSTANCE_ID
                UNITY_VERTEX_OUTPUT_STEREO
            };

            // The SRP Batcher strictly requires this CBUFFER to exist, even if it is completely empty.
            CBUFFER_START(UnityPerMaterial)
            CBUFFER_END

            uint PCGHash(uint x)
            {
                x = x * 747796405u + 2891336453u;
                x = ((x >> ((x >> 28u) + 4u)) ^ x) * 277803737u;
                return (x >> 22u) ^ x;
            }

            uint HashFloat4(uint seed, float4 v)
            {
                // Adding 0.0 normalizes -0.0 to +0.0 before bit-casting
                uint4 bits = asuint(v + 0.0);
                seed = PCGHash(seed ^ bits.x);
                seed = PCGHash(seed ^ bits.y);
                seed = PCGHash(seed ^ bits.z);
                seed = PCGHash(seed ^ bits.w);
                return seed;
            }

            Varyings vert(Attributes input)
            {
                Varyings output = (Varyings)0;

                // Strict DOTS Instancing Boilerplate
                UNITY_SETUP_INSTANCE_ID(input);
                UNITY_TRANSFER_INSTANCE_ID(input, output);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(output);

                output.positionCS = TransformObjectToHClip(input.positionOS.xyz);

                // Hash full 3x4 affine object-to-world matrix (rotation, scale, and pivot)
                float4x4 m = UNITY_MATRIX_M;
                uint h = 0u;
                h = HashFloat4(h, m[0]);
                h = HashFloat4(h, m[1]);
                h = HashFloat4(h, m[2]);

                // Mix in per-renderer RSUV and rendering layer mask when not using DOTS
                #ifndef DOTS_INSTANCING_ON
                h = PCGHash(h ^ unity_RendererUserValue);
                h = PCGHash(h ^ asuint(unity_RenderingLayer.x));
                #endif

                uint r = PCGHash(h);
                uint g = PCGHash(r);
                uint b = PCGHash(g);

                output.objectIDColor = float3(r & 0xFFFFu, g & 0xFFFFu, b & 0xFFFFu) / 65535.0;

                return output;
            }

            half4 frag(Varyings input) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(input);
                return half4(input.objectIDColor, 1.0);
            }
            ENDHLSL
        }
    }
}