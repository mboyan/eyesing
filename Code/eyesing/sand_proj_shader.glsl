//#version 150

#ifdef GL_ES
precision mediump float;
precision mediump int;
#endif

#define PROCESSING_COLOR_SHADER

// ----------------------
// -      UNIFORMS      -
// ----------------------

uniform vec3      iResolution;           // viewport resolution (in pixels)
uniform float     iTime;                 // shader playback time (in seconds) (replaces iGlobalTime which is now obsolete)
uniform float     iTimeDelta;            // render time (in seconds)
uniform int       iFrame;                // shader playback frame
uniform vec4      iMouse;                // mouse pixel coords. xy: current (if MLB down), zw: click
uniform vec4      iDate;                 // (year, month, day, time in seconds)

uniform sampler2D heightTexture;
uniform sampler2D shadowTexture;
uniform sampler2D noiseTextureSel;
uniform sampler2D noiseTextureDeposit;
uniform sampler2D selDensityTexture;

uniform vec2 windDir;
// uniform float selDensity;
uniform float hopDist;
uniform float maxHops;
uniform bool invertCtrl;

void main(){
	vec2 st = gl_FragCoord.xy/iResolution.xy;

    // Get sand height
    float sandHeight = texture2D(heightTexture, st).x;

    // Select sand grains
    float selDensity = texture2D(selDensityTexture, vec2(st.x, 1.0 - st.y)).x;
    selDensity = mix(selDensity, 1.0 - selDensity, float(invertCtrl));
    selDensity = 1.0 - selDensity;
    float selNoiseSample = texture2D(noiseTextureSel, st).x;
    float sel = step(selDensity, selNoiseSample);
    float sandCovered = 1.0 - step(0.0, -sandHeight);
    sel *= sandCovered;

    float nHopsDeposited = 0.0;
    if (sel > 0.5)
    {
        float shadow = texture2D(shadowTexture, st).x;

        // Determine number of windward hops
        vec2 newPosCandidate;
        vec2 stCandidate;
        float newPosHeight;
        float depositProb;
        float candidateShadow;
        float depositTry = 0.0;
        float depositHit, firstDeposit;
        float deposited = 0.0;
        
        for(int i = 0; i < maxHops; ++i)
        {
            newPosCandidate = gl_FragCoord.xy + (i + 1) * hopDist * windDir;
            stCandidate = newPosCandidate / iResolution.xy;

            // Probe new position
            newPosHeight = texture2D(heightTexture, stCandidate).x;
            
            // Check if candidate in shadow
            candidateShadow = texture2D(shadowTexture, stCandidate).x;

            // Deposition probability: 0.4 (bare) / 0.6 (covered) / 1.0 (in shadow)
            depositProb = mix(mix(0.6, 0.4, step(0.0, -newPosHeight)), 1.0, candidateShadow);
            depositTry = fract(texture2D(noiseTextureDeposit, st).x + texture2D(noiseTextureDeposit, stCandidate).x + 73.3247418*selNoiseSample*selNoiseSample*i);
            depositHit = step(depositTry, depositProb) * (1.0 - step(1.0, newPosHeight)); // zero if candidate has full height
            firstDeposit = (1.0 - deposited) * depositHit;

            // Save number of hops until deposition
            nHopsDeposited = mix(nHopsDeposited, (i + 1) / maxHops, firstDeposit);

            // Update deposited state
            deposited = max(deposited, depositHit);

            if (depositHit > 0.5) {
                nHopsDeposited = float(i + 1) / maxHops;
                break;
            }
        }
    }
    else
    {
        nHopsDeposited = 0;
    }
    

    gl_FragColor = vec4(vec3(nHopsDeposited * sel), 1.0);
}