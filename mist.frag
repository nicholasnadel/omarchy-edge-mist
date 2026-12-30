#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float side;
    float distanceGain;
    float velocityGain;
    float phase;
    float fade;
    vec4 first;
    vec4 middle;
    vec4 last;
    float design;
    float intensity;
    vec2 extent;
    float paletteId;
    float sweep;
    vec4 highlight;
};
float bell(float a) { return exp(-a*a); }
void main() {
    // u along the edge, y inward. Use just the edge strip for the whole effect.
    vec2 q = qt_TexCoord0;
    float u = (side < 2. ? q.y : q.x)*2.-1.;
    float y = side < .5 ? q.x : side < 1.5 ? 1.-q.x : side < 2.5 ? q.y : 1.-q.y;
    float power = min(1., distanceGain*.68 + velocityGain*.54);
    float x = u / (.58+.42*power);
    float taper = max(0., 1.-x*x);
    float spread = (.115 + .32*distanceGain + .21*velocityGain)*(.64+.36*fade);
    float z = y / spread;
    float drift = phase + .36*sin(4.*x + phase);
    vec3 tint;
    if (paletteId == 4.) {
        // Odyssey: a moving white-hot core with cold edges and a red halo.
        float r = abs(x - .18*sin(phase*1.3)*sweep + .09*sin(4.*z+phase));
        tint = mix(last.rgb, middle.rgb, smoothstep(.07,.46,r));
        tint = mix(tint, first.rgb, smoothstep(.43,.68,r));
        tint = mix(tint, highlight.rgb, bell(r/(.055+.08*power)));
    } else if (paletteId == 5.) {
        // Stargate: spectral streaks fan away from a narrow vanishing point.
        float t = (x - .12*sin(phase)*sweep) / (.65 + .65*z);
        float ray = 9.*t + .65*sin(9.*t + phase*sweep) - phase*sweep;
        tint = mix(first.rgb, middle.rgb, .5+.5*cos(ray));
        tint = mix(tint, last.rgb, smoothstep(-.3,.92,sin(ray)));
        tint = mix(tint, highlight.rgb, .84*bell(7.*sin(ray+.2)));
    } else if (paletteId >= 6.) {
        // Hard paint bands with a shallow diagonal, mirrored for four fingers.
        float t = sweep*x + .32*z - .12 + .085*sin(phase);
        float aa = max(fwidth(t),.003);
        bool racing = paletteId == 6.;
        float a = racing ? -.25 : -.37;
        float b = racing ? .13 : -.02;
        float c = racing ? .53 : .31;
        tint = mix(first.rgb, middle.rgb, smoothstep(a-aa,a+aa,t));
        tint = mix(tint, last.rgb, smoothstep(b-aa,b+aa,t));
        tint = mix(tint, highlight.rgb, smoothstep(c-aa,c+aa,t));
    } else if (paletteId == 3.) {
        // Thin-film bands curl across the wave. Four fingers reverse the sweep.
        float angle = 4.3*x + 2.8*z + .85*sin(5.*x - phase + 1.5*z)
                    - sweep*(.92*phase + 1.6*distanceGain);
        vec3 film = .70 + .30*cos(angle + vec3(0., 2.2, 3.9));
        film.b += .17;
        float sheen = bell(3.6*sin(angle + .4*z));
        tint = mix(min(film, vec3(1.)), vec3(1.,.98,.95), sheen*(.22+.28*velocityGain));
    } else {
        float a = .5+.5*sin(x*3.15 - .66*phase);
        tint = mix(first.rgb,last.rgb,a);
        tint = mix(tint,middle.rgb,bell(3.*(a-.46))*.86);
    }
    // Work in surface pixels to keep the lattice equally fine on all edges.
    vec2 px = vec2(u*.5*extent.x, y*extent.y);
    float depth = max(1., spread*extent.y);
    float envelope = 1.-smoothstep(.68,1.,abs(x));
    float wave = .57+.19*sin(7.*x-phase*1.65)+.12*cos(13.*x+phase)
               +.065*sin(21.*x-phase*2.6);
    if(design>.5 && design<1.5) {
        // A shallow projected sheet of points. Stagger rows and advect them
        // along the wave, with the front edge in sharp focus.
        float dots=0.;
        float stepX=extent.x<400.?4.:5.;
        for(int i=0;i<13;i++){
            float k=float(i)/12.;
            float pitch=stepX*(.8+.3*k);
            float lane=px.x/pitch + .46*sin(k*6.+phase*1.5)+float(i)*.45;
            float dx=(fract(lane+.5)-.5)*pitch;
            float at=x-2.*dx/extent.x;
            float ridge=.69+.20*sin(7.*at-3.*k-phase*1.45)+.13*cos(14.*at+2.*k+phase);
            float dy=px.y-1.-k*depth*1.29*ridge*max(0.,1.-at*at);
            float radius=.60+.6*k+.18*sin(floor(lane+.5)*.52+phase+k);
            dots+= (1.-smoothstep(radius-.47,radius+.47,length(vec2(dx,dy))))*(.47+.52*k);
        }
        float aCloud=min(1.,dots)*.91+.045*exp(-z*2.);
        fragColor=vec4(mix(tint,vec3(1.),.15*min(1.,dots)),1.)*
            clamp(aCloud*envelope*fade*(.48+.5*power)*intensity,0.,1.)*qt_Opacity;
        return;
    }
    if(design>1.5 && design<2.5) {
        // Ordered 4x4 Bayer halftone, snapped to physical-looking square cells.
        vec2 cell=floor(px/3.);
        float at=(cell.x+.5)*6./extent.x;
        float reach=depth*max(.1,.69+.22*sin(at*8.-phase*2.)+.16*sin(at*18.+phase))*taper;
        float density=clamp(1.-(cell.y+.5)*3./(reach*1.36+1.),0.,1.);
        const mat4 b=mat4(0.,12.,3.,15.,8.,4.,11.,7.,2.,14.,1.,13.,10.,6.,9.,5.);
        ivec2 c=ivec2(mod(cell,4.));
        float ink=step((b[c.x][c.y]+.5)/16.,density);
        float gap=1.-smoothstep(.36,.49,max(abs(fract(px.x/3.)-.5),abs(fract(px.y/3.)-.5)));
        fragColor=vec4(mix(tint,vec3(1.),density*.20),1.)*
            clamp((ink*(.68+.32*gap)*.89+density*.12)*envelope*fade*(.5+.5*power)*intensity,0.,1.)*qt_Opacity;
        return;
    }
    if(design>2.5) {
        // Swept topographic contours with converging grid lines.
        float ridge=depth*(.34+.95*wave)*taper;
        float h=px.y/(ridge+2.);
        float v=px.x/(11.+h*4.);
        float rows=abs(fract(h*6.5+.5)-.5)*(ridge+2.)/6.5;
        float cols=abs(fract(v+.5)-.5)*(11.+h*4.);
        float grid=max(.54*bell(cols/.65),.86*bell(rows/.8));
        float horizon=bell((px.y-ridge-1.)/1.22);
        float ink=grid*(1.-smoothstep(.90,1.,h))+.94*horizon+.14*exp(-h*1.8);
        fragColor=vec4(mix(tint,vec3(1.),horizon*.37),1.)*
            clamp(ink*envelope*fade*(.50+.48*power)*intensity,0.,1.)*qt_Opacity;
        return;
    }
    float mist = exp(-z*2.7)*taper;
    float silk = 0.;
    for(int i=0;i<3;++i){
        float j=float(i);
        float phi=drift*(.93+j*.14)+2.24*j;
        float p=phi+5.2*x+1.6*sin(3.2*x-phi*.56);
        float ridge=.31+.15*j+.19*sin(p)+.12*cos(2.5*p+3.*x-phase*.6)+.05*sin(14.*x+phi);
        float off=z-ridge*taper*taper;
        float width=.065+.055*(1.+sin(2.7*p+j+z));
        mist += .19*bell(off/width)*taper;
        silk += .13*bell(off/(.013+.18*width))*taper;
    }
    float gleam = exp(-y*58.)*taper;
    float alpha = (.62*mist+silk+.69*gleam)*fade*(.36+.56*power);
    alpha *= (1.-smoothstep(.74,1.,y))*(1.-smoothstep(.78,1.,abs(x)));
    vec3 color = mix(tint,vec3(.98,1.,1.),min(.78,1.45*silk+.57*gleam));
    fragColor = vec4(color,1.)*min(.92,alpha*intensity)*qt_Opacity;
}
