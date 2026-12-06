// Runtime-only appearance layer. No writes to the installed application.
export function installRenderer(payload, mount, installWallpaper) {
  if(window.top!==window)return {installed:false,reason:'child-frame'};
  if(window.__aemeathExtension?.version===payload.rendererVersion)return {installed:true,alreadyActive:true};
  window.__aemeathExtension?.dispose();
  const wallpaper=installWallpaper(payload.wallpaper);
  let frame=null,watchdog=0,finaleTimer=0,observer=null,priorFocus=null,disposed=false;
  let ready=false,completed=false,phase='loading',lastMedia=null;
  function armWatchdog(){
    clearTimeout(watchdog);
    if(frame&&!document.hidden&&phase!=='settings'&&!payload.renderMode)watchdog=setTimeout(()=>{phase='timeout';removeOverlay();},25000);
  }
  function visibility(){armWatchdog();}
  function removeOverlay(){
    clearTimeout(watchdog);clearTimeout(finaleTimer);observer?.disconnect();observer=null;
    frame?.remove();frame=null;
    if(priorFocus?.isConnected)priorFocus.focus();priorFocus=null;
  }
  function dispose(){
    if(disposed)return;disposed=true;removeOverlay();wallpaper?.dispose?.();
    window.removeEventListener('message',message);window.removeEventListener('keydown',keyboard,true);document.removeEventListener('visibilitychange',visibility);
    delete window.__aemeathExtension;
  }
  function show(settings=false){
    if(disposed||frame)return;
    ready=false;completed=false;lastMedia=null;
    priorFocus=document.activeElement;phase=settings?'settings':'loading';
    frame=document.createElement('iframe');frame.id='aemeath-extension-overlay';frame.title='启动动画';
    Object.assign(frame.style,{position:'fixed',inset:'0',width:'100%',height:'100%',border:'0',zIndex:'2147483646',background:'transparent',colorScheme:'dark'});
    const current=frame;
    current.addEventListener('load',()=>{
      if(frame!==current||disposed)return;
      try{
        const win=current.contentWindow,doc=win.document;
        // No inline script, eval, network server, or CSP change is needed.
        doc.documentElement.innerHTML=payload.html;
        const css=doc.createElement('style');css.textContent=payload.css;doc.head.appendChild(css);
        win.AEMEATH_EXTERNAL=true;win.AEMEATH_ASSETS=payload.assets;win.AEMEATH_OPEN_SETTINGS=settings;
        win.AEMEATH_RENDER_MODE=payload.renderMode;win.AEMEATH_RENDER_IMAGES=payload.images;win.AEMEATH_MOVIE=payload.movie;
        // The function is compiled in the parent realm. A closure-bound bridge
        // preserves frame identity without weakening postMessage source checks.
        win.AEMEATH_SEND=data=>message({source:win,data});
        mount(win);current.focus();
      }catch(error){phase='failed';console.error('Aemeath extension:',error.message);removeOverlay();}
    },{once:true});
    current.src='about:blank';document.body.appendChild(current);
    armWatchdog();
  }
  function message(event){
    if(!frame||event.source!==frame.contentWindow||event.data?.type!=='aemeath-boot')return;
    const data=event.data;
    // The animation's artwork preview is independent from the persistent wallpaper.
    if(data.action==='ready'){ready=true;phase=data.preparing?'preparing':'playing';}
    if(data.action==='playing'){phase='playing';}
    if(data.action==='complete'){
      if(phase==='finishing')return;
      const player=frame.contentWindow.startupMovie;
      lastMedia=player?.status();
      if(data.skipped)player?.stop();
      phase='finishing';
      const holdMs=data.skipped||lastMedia?.mode==='custom-video'?0:1200;
      finaleTimer=setTimeout(()=>{completed=true;phase='complete';removeOverlay();},holdMs);
    }
    if(data.action==='assetError'){phase='failed';removeOverlay();}
    if(data.action==='settings-open'){phase='settings';clearTimeout(watchdog);}
    if(data.action==='settings-close'){phase='playing';watchdog=setTimeout(removeOverlay,25000);}
    if(data.action==='restore')dispose();
  }
  function keyboard(event){
    if((event.metaKey||event.ctrlKey)&&event.altKey&&event.code==='KeyB'){event.preventDefault();show(true);}
  }
  window.addEventListener('message',message);window.addEventListener('keydown',keyboard,true);document.addEventListener('visibilitychange',visibility);
  window.__aemeathExtension={version:payload.rendererVersion,dispose,replay:()=>show(),openSettings:()=>show(true),status:()=>({ready,completed,phase,overlay:!!frame,elapsed:frame?.contentWindow?.startupMovie?.status()?.time??frame?.contentDocument?.querySelector('.window')?.dataset.elapsed,media:frame?.contentWindow?.startupMovie?.status()??lastMedia,artworkHash:payload.artworkHash,visibility:document.visibilityState,wallpaper:wallpaper?.status?.()||{enabled:false}})};
  if(document.body)show();
  else{observer=new MutationObserver(()=>{if(document.body){observer.disconnect();observer=null;show();}});observer.observe(document,{childList:true,subtree:true});}
  return {installed:true};
}
