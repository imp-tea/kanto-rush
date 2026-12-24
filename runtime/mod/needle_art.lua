-- Two curved edges meet at each point. Keep the dark rim and bright ridge
-- distinct even on the smallest pins, spaced only eight native pixels apart.
local g=love.graphics
local N={graphite={.16,.16,.17},silver={.91,.91,.92},yellow={1,.83,.24}}
local sizes={
  SPIKE_CANNON={10.5,3},
  PIN_MISSILE={5.5,2.05},
  TWINEEDLE={9,2.25},
}
local quad,metal
function N.draw(name,last,dx,age)
  if not metal then
    quad=g.newMesh({{0,0,0,0},{1,0,1,0},{1,1,1,1},{0,1,0,1}},"fan","static")
    metal=g.newShader([[
      extern vec4 profile; // radii, reflection position, strength of the yellow flash
      vec4 effect(vec4 color, Image tex, vec2 uv, vec2 xy) {
        vec2 p=(2.0*uv-1.0)*(profile.xy+1.0);
        float u=p.x/profile.x;
        float edge=profile.y*(1.0-u*u)-abs(p.y);
        float coverage=smoothstep(-.42,.22,edge);
        float face=smoothstep(.44,1.03,edge);
        float ridge=1.0-smoothstep(-.3,.28,p.y+.48*u);
        float band=u+.095*p.y;
        float shine=1.0-smoothstep(.07,.33,abs(band-profile.z));
        float bevel=1.0-smoothstep(.04,.27,abs(band+.39));
        float light=mix(.49,.99,ridge)-.19*bevel+.55*shine;
        vec3 steel=vec3(min(1.0,light));
        vec3 gold=mix(vec3(.97,.65,.08),vec3(1.0,.93,.32),ridge)+shine*.74;
        vec3 surface=mix(steel,gold,profile.w);
        return vec4(mix(vec3(.14),surface,face),coverage)*color;
      }
    ]])
  end
  local size=sizes[name]
  local scale=last and 1.23 or 1
  local x,y=size[1]*scale,size[2]*scale
  -- Sweep once at release. For the windup, leave the needles silver.
  local sweep=age and age*10-1.1 or -2
  local flash=last and math.max(0,1-sweep*sweep) or 0
  metal:send("profile",{x,y,math.min(sweep,.36),flash})
  local prev=g.getShader()
  g.setShader(metal)
  g.setColor(1,1,1,1)
  -- Keep the lit face on top when the shooter turns around.
  local h=dx<0 and -y-1 or y+1
  g.draw(quad,-x-1,-h,0,2*(x+1),2*h)
  g.setShader(prev)
end
return N
