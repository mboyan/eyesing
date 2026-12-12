//#version 150

#ifdef GL_ES
precision mediump float;
precision mediump int;
#endif

#define PROCESSING_COLOR_SHADER;

// ----------------------
// -      UNIFORMS      -
// ----------------------

uniform vec3      iResolution;           // viewport resolution (in pixels)
uniform float     iTime;                 // shader playback time (in seconds) (replaces iGlobalTime which is now obsolete)
uniform float     iTimeDelta;            // render time (in seconds)
uniform int       iFrame;                // shader playback frame
uniform vec4      iMouse;                // mouse pixel coords. xy: current (if MLB down), zw: click
uniform vec4      iDate;                 // (year, month, day, time in seconds)

uniform sampler2D spinTexture;
uniform sampler2D noiseTexture1;
uniform sampler2D noiseTexture2;
uniform sampler2D paramTextureBeta;
uniform sampler2D paramTextureField;
uniform sampler2D paramTextureInteract;

uniform float beta;
uniform float field;
uniform float interact;
uniform float selDensity;
uniform bool xyModelToggle;
uniform float xyBlend;
uniform float noiseBlend;
uniform bool invert;
uniform bool invertCtrl;
uniform bool quantNoise;

#define PI 3.14159265358979323846

uvec3 pcg3d(uvec3 v) {
    v = v * uvec3(1664525u) + uvec3(1013904223u);
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    v ^= v >> uvec3(16u);
    v.x += v.y * v.z;
    v.y += v.z * v.x;
    v.z += v.x * v.y;
    return v;
}

float hamiltonian(float _s, float _sl, float _sr, float _st, float _sb, float _J, float _h){
	return - _J * (cos(_s - _sl) + cos(_s - _sr) + cos(_s - _st) + cos(_s - _sb)) - _h * cos(_s);
}

void main(){
	vec2 st = gl_FragCoord.xy/iResolution.xy;

	// Modulate with textures
	float betaCtrl = texture2D(paramTextureBeta, vec2(st.x, 1.0 - st.y)).x;
	betaCtrl = mix(betaCtrl, 1.0 - betaCtrl, float(invertCtrl));
	float betaMod = max(0.0, beta + exp(betaCtrl*20. - 10.));
	float fieldCtrl = texture2D(paramTextureField, vec2(st.x, 1.0 - st.y)).y;
	fieldCtrl = mix(fieldCtrl, 1.0 - fieldCtrl, float(invertCtrl));
    float fieldMod = field + fieldCtrl*2. - 1.;
	float interactCtrl = texture2D(paramTextureInteract, vec2(st.x, 1.0 - st.y)).z;
	interactCtrl = mix(interactCtrl, 1.0 - interactCtrl, float(invertCtrl));
    float interactMod = interact + interactCtrl*2. - 1.;

	// Read spin texture
	float modelSelector = float(xyModelToggle);
	float tex = texture2D(spinTexture, st).x;
	float texl = texture2D(spinTexture, st + vec2(-1./iResolution.x, 0.)).x;
	float texr = texture2D(spinTexture, st + vec2(1./iResolution.x, 0.)).x;
	float text = texture2D(spinTexture, st + vec2(0., -1./iResolution.y)).x;
	float texb = texture2D(spinTexture, st + vec2(0., 1./iResolution.y)).x;

	// Quantise if standard Ising model
	float scaleFactor = mix(1, 2, modelSelector) * PI;
	float spin = mix(step(0.5, tex), tex, modelSelector);
	float spinl = mix(step(0.5, texl), texl, modelSelector);
	float spinr = mix(step(0.5, texr), texr, modelSelector);
	float spint = mix(step(0.5, text), text, modelSelector);
	float spinb = mix(step(0.5, texb), texb, modelSelector);

	// Compute new state proposal
	uvec3 rndVal = pcg3d(uvec3(st*iResolution.xy, iTime));
	float rndValUnit = float(rndVal.x ^ rndVal.y ^ rndVal.z) / 4294967295.0;
	float spinProposal = mix(1 - spin, fract(tex + (2.0*rndValUnit - 1.0)*0.1), modelSelector);

	vec3 noiseVis = texture2D(noiseTexture1, st).xyz;

	float sel = step(selDensity, noiseVis.x);
	float hold = hamiltonian(spin * scaleFactor, spinl * scaleFactor, spinr * scaleFactor, spint * scaleFactor, spinb * scaleFactor, interactMod, fieldMod);
	float hnew = hamiltonian(spinProposal * scaleFactor, spinl * scaleFactor, spinr * scaleFactor, spint * scaleFactor, spinb * scaleFactor, interactMod, fieldMod);
	float dH = hnew - hold;

	float pacc = min(exp(-dH * betaMod), 1.0);
	float noise = texture2D(noiseTexture2, st).x;
	float newTex = mix(spin, spinProposal, step(noise, pacc)*sel*xyBlend);

	vec3 newCol = mix(vec3(newTex), mix(noiseVis, step(0.5, noiseVis), quantNoise), noiseBlend);

	// Invert colours
	newCol = mix(newCol, 1.0 - newCol, float(invert));

	// gl_FragColor = vec4(vec3(newTex, pacc, 0.5*dH+0.5), 1.);
	gl_FragColor = vec4(newCol, 1.0);
	// gl_FragColor = vec4(vec3(rndValUnit), 1.0);
	// gl_FragColor = vec4(vec3(step(pacc, noise) * sel), 1.);
	// gl_FragColor = vec4(vec3(sel), 1.);
	// gl_FragColor = vec4(vec3(tex-texl-texr-text-texb), 1.);
}