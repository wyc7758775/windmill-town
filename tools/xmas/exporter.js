(function(){
function b64(u8){let s='';const C=0x8000;for(let i=0;i<u8.length;i+=C)s+=String.fromCharCode.apply(null,u8.subarray(i,i+C));return btoa(s);}
function f32(a){return b64(new Uint8Array(Float32Array.from(a).buffer));}
function attrArray(a){
  if(a.isInterleavedBufferAttribute){const n=a.count,k=a.itemSize,out=new Float32Array(n*k);
    for(let i=0;i<n;i++){out[i*k]=a.getX(i);if(k>1)out[i*k+1]=a.getY(i);if(k>2)out[i*k+2]=a.getZ(i);if(k>3)out[i*k+3]=a.getW(i);}return out;}
  let arr=a.array;
  if(a.normalized&&!(arr instanceof Float32Array)){const n=arr.length,out=new Float32Array(n);const m=arr instanceof Uint8Array?255:arr instanceof Uint16Array?65535:arr instanceof Int8Array?127:arr instanceof Int16Array?32767:1;for(let i=0;i<n;i++)out[i]=Math.max(-1,arr[i]/m);return out;}
  return Float32Array.from(arr);
}
window.__export=function(){
  const S=window.__scene; S.updateMatrixWorld(true);
  const texIds=new Map(),textures=[],geoIds=new Map(),geoms=[],matIds=new Map(),mats=[],nodes=[];
  function tex(t){
    if(!t)return -1; if(texIds.has(t))return texIds.get(t);
    let url=null,w=0,h=0;const img=t.image;
    try{
      if(img&&(img instanceof HTMLCanvasElement||img instanceof HTMLImageElement||(typeof ImageBitmap!=='undefined'&&img instanceof ImageBitmap)||(typeof OffscreenCanvas!=='undefined'&&img instanceof OffscreenCanvas))){
        w=img.width;h=img.height;const c=document.createElement('canvas');c.width=w;c.height=h;c.getContext('2d').drawImage(img,0,0);url=c.toDataURL('image/png');
      }else if(img&&img.data){
        w=img.width;h=img.height;const d=img.data;const ch=Math.round(d.length/(w*h));const c=document.createElement('canvas');c.width=w;c.height=h;const ctx=c.getContext('2d');const id=ctx.createImageData(w,h);
        const isF=d instanceof Float32Array||d instanceof Uint16Array&&t.type!==1009;let mx=1;if(d instanceof Float32Array){for(let i=0;i<d.length;i++)if(d[i]>mx)mx=d[i];}
        for(let p=0;p<w*h;p++){for(let k=0;k<4;k++){let v=k<ch?d[p*ch+k]:(k===3?(d instanceof Float32Array?1:255):(ch===1?d[p*ch]:0));if(ch===1&&k<3)v=d[p];
          if(d instanceof Float32Array)v=(k===3?v:v/mx)*255;id.data[p*4+k]=Math.max(0,Math.min(255,v));}}
        ctx.putImageData(id,0,0);url=c.toDataURL('image/png');t.__hdrScale=mx;
      }
    }catch(e){url=null;}
    const i=textures.length;textures.push({url,w,h,wrapS:t.wrapS,wrapT:t.wrapT,repeat:[t.repeat.x,t.repeat.y],offset:[t.offset.x,t.offset.y],rotation:t.rotation,flipY:t.flipY,colorSpace:t.colorSpace,hdr:t.__hdrScale||1,mapping:t.mapping,name:t.name});texIds.set(t,i);return i;
  }
  function geo(g){
    if(geoIds.has(g))return geoIds.get(g);
    const o={type:g.type,attrs:{},index:null,groups:g.groups||[]};
    for(const [k,a] of Object.entries(g.attributes)){o.attrs[k]={size:a.itemSize,data:f32(attrArray(a))};}
    if(g.index)o.index=b64(new Uint8Array(Uint32Array.from(g.index.array).buffer));
    const i=geoms.length;geoms.push(o);geoIds.set(g,i);return i;
  }
  function col(c){return c?[c.r,c.g,c.b]:null;}
  function mat(m){
    if(matIds.has(m))return matIds.get(m);
    const o={type:m.type,name:m.name,key:m.customProgramCacheKey?String(m.customProgramCacheKey()):'',color:col(m.color),emissive:col(m.emissive),emissiveIntensity:m.emissiveIntensity,
      roughness:m.roughness,metalness:m.metalness,opacity:m.opacity,transparent:m.transparent,alphaTest:m.alphaTest,side:m.side,vertexColors:m.vertexColors,blending:m.blending,depthWrite:m.depthWrite,
      flatShading:m.flatShading,sheen:m.sheen,sheenColor:col(m.sheenColor),clearcoat:m.clearcoat,transmission:m.transmission,envMapIntensity:m.envMapIntensity,bumpScale:m.bumpScale,
      map:tex(m.map),alphaMap:tex(m.alphaMap),normalMap:tex(m.normalMap),bumpMap:tex(m.bumpMap),roughnessMap:tex(m.roughnessMap),emissiveMap:tex(m.emissiveMap),aoMap:tex(m.aoMap),
      shader:m.isShaderMaterial?{vs:m.vertexShader,fs:m.fragmentShader}:null,hasPatch:!!m.onBeforeCompile&&m.onBeforeCompile.toString().length>20,patch:m.onBeforeCompile?m.onBeforeCompile.toString().slice(0,4000):''};
    if(m.isShaderMaterial){o.uniforms={};for(const [k,u] of Object.entries(m.uniforms||{})){const v=u.value;if(v&&v.isTexture)o.uniforms[k]={tex:tex(v)};else if(typeof v==='number'||typeof v==='boolean')o.uniforms[k]=v;else if(v&&v.isColor)o.uniforms[k]=col(v);else if(v&&v.isVector3)o.uniforms[k]=[v.x,v.y,v.z];else if(v&&v.isVector2)o.uniforms[k]=[v.x,v.y];}}
    const i=mats.length;mats.push(o);matIds.set(m,i);return i;
  }
  const ids=new Map();
  S.traverse(o=>{
    const n={id:nodes.length,parent:o.parent&&ids.has(o.parent)?ids.get(o.parent):-1,name:o.name,type:o.type,matrix:Array.from(o.matrix.elements),visible:o.visible,ud:Object.keys(o.userData||{})};
    ids.set(o,n.id);
    if(o.isMesh||o.isPoints||o.isLine){
      n.geo=geo(o.geometry);n.mat=Array.isArray(o.material)?o.material.map(mat):[mat(o.material)];n.cast=o.castShadow;n.receive=o.receiveShadow;n.renderOrder=o.renderOrder;n.frustumCulled=o.frustumCulled;
      if(o.isInstancedMesh){n.count=o.count;n.inst=f32(o.instanceMatrix.array.slice(0,o.count*16));if(o.instanceColor)n.instColor=f32(o.instanceColor.array.slice(0,o.count*3));}
      if(o.isSkinnedMesh)n.skinned=true;
    }
    nodes.push(n);
  });
  const cam=window.__cam;
  return JSON.stringify({nodes,geoms,mats,textures,camera:cam?{matrix:Array.from(cam.matrixWorld.elements),fov:cam.fov,aspect:cam.aspect,near:cam.near,far:cam.far}:null});
};
})();
