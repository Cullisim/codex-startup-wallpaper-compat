// Installed in the official Codex renderer. The function is serialized by
// payload.mjs, so keep it self-contained and free of module-scope references.
export function installWallpaper(payload) {
  const existing=window.__codexWallpaperCompat;
  if(existing?.version===payload?.version)return existing;
  existing?.dispose?.();
  if(!payload?.enabled)return {enabled:false,version:payload?.version||'disabled',dispose(){}};

  let disposed=false,objectURL='',layer=null,style=null,media=null;
  const root=document.documentElement;
  const before={
    wallpaper:root.getAttribute('data-codex-wallpaper'),
    fit:root.style.getPropertyValue('--codex-wallpaper-fit'),
    position:root.style.getPropertyValue('--codex-wallpaper-position'),
    dim:root.style.getPropertyValue('--codex-wallpaper-dim'),
    blur:root.style.getPropertyValue('--codex-wallpaper-blur')
  };
  function restoreProperty(name,value){value?root.style.setProperty(name,value):root.style.removeProperty(name);}
  function decodeBase64(value){
    const binary=atob(value),parts=[],chunk=1024*1024;
    for(let offset=0;offset<binary.length;offset+=chunk){
      const slice=binary.slice(offset,offset+chunk),bytes=new Uint8Array(slice.length);
      for(let i=0;i<slice.length;i++)bytes[i]=slice.charCodeAt(i);
      parts.push(bytes);
    }
    return parts;
  }
  function dispose(){
    if(disposed)return;disposed=true;
    try{media?.pause?.();}catch{}
    layer?.remove();style?.remove();
    if(objectURL)URL.revokeObjectURL(objectURL);
    before.wallpaper===null?root.removeAttribute('data-codex-wallpaper'):root.setAttribute('data-codex-wallpaper',before.wallpaper);
    restoreProperty('--codex-wallpaper-fit',before.fit);
    restoreProperty('--codex-wallpaper-position',before.position);
    restoreProperty('--codex-wallpaper-dim',before.dim);
    restoreProperty('--codex-wallpaper-blur',before.blur);
    if(window.__codexWallpaperCompat?.dispose===dispose)delete window.__codexWallpaperCompat;
  }
  try{
    objectURL=URL.createObjectURL(new Blob(decodeBase64(payload.data),{type:payload.mime}));
    style=document.createElement('style');style.id='codex-wallpaper-compat-style';style.textContent=payload.css;
    (document.head||document.documentElement).appendChild(style);
    layer=document.createElement('div');layer.id='codex-wallpaper-layer';layer.setAttribute('aria-hidden','true');
    media=document.createElement(payload.kind==='video'?'video':'img');
    media.id='codex-wallpaper-media';media.src=objectURL;media.draggable=false;
    if(payload.kind==='video'){
      media.autoplay=true;media.loop=true;media.muted=true;media.defaultMuted=true;media.playsInline=true;media.preload='auto';
      media.playbackRate=payload.playbackRate;
      media.addEventListener('canplay',()=>media.play().catch(()=>{}));
      media.play().catch(()=>{});
    }
    layer.appendChild(media);
    (document.body||document.documentElement).prepend(layer);
    root.style.setProperty('--codex-wallpaper-fit',payload.fit);
    root.style.setProperty('--codex-wallpaper-position',payload.position);
    root.style.setProperty('--codex-wallpaper-dim',String(payload.dim));
    root.style.setProperty('--codex-wallpaper-blur',payload.blur+'px');
    root.setAttribute('data-codex-wallpaper',payload.kind);
    const api={enabled:true,version:payload.version,kind:payload.kind,mime:payload.mime,dispose,status:()=>({enabled:!disposed,kind:payload.kind,playing:payload.kind==='video'?!media.paused:true,readyState:media.readyState||0})};
    window.__codexWallpaperCompat=api;
    return api;
  }catch(error){
    console.error('Codex wallpaper:',error);
    dispose();
    return {enabled:false,version:payload.version,error:String(error?.message||error),dispose(){}};
  }
}
