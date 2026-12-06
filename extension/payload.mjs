import {open,readFile} from 'node:fs/promises';
import {extname,join,relative,resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {installRenderer} from './renderer.mjs';
import {installWallpaper} from './wallpaper.mjs';

const WALLPAPER_TYPES=new Map([
  ['.png',{kind:'image',mime:'image/png'}],['.jpg',{kind:'image',mime:'image/jpeg'}],['.jpeg',{kind:'image',mime:'image/jpeg'}],
  ['.webp',{kind:'image',mime:'image/webp'}],['.gif',{kind:'image',mime:'image/gif'}],
  ['.mp4',{kind:'video',mime:'video/mp4'}],['.m4v',{kind:'video',mime:'video/mp4'}],['.webm',{kind:'video',mime:'video/webm'}]
]);
const WALLPAPER_LIMITS={image:30*1024*1024,video:64*1024*1024};
const STARTUP_INTRO_LIMIT=32*1024*1024;
async function loadCustomIntro(root){
  try{
    const file=await open(join(root,'startup-intro.mp4'),'r');
    try{
      const {size}=await file.stat();
      if(size<12||size>STARTUP_INTRO_LIMIT)return null;
      const bytes=Buffer.alloc(size);
      const {bytesRead}=await file.read({buffer:bytes,length:size,position:0});
      if(bytesRead!==size||bytes.toString('ascii',4,8)!=='ftyp')return null;
      const fingerprint=createHash('sha256').update(bytes).digest('hex');
      return {custom:true,bytes:size,fingerprint,data:bytes.toString('base64')};
    }finally{await file.close();}
  }catch{return null;}
}
function numberIn(value,min,max,fallback){const number=Number(value);return Number.isFinite(number)?Math.max(min,Math.min(max,number)):fallback;}
async function loadWallpaper(root,stateRoot=root){
  const css=await readFile(join(root,'wallpaper.css'),'utf8');
  let raw='{}',config={};
  try{raw=await readFile(join(stateRoot,'wallpaper-settings.json'),'utf8');config=JSON.parse(raw);}catch{}
  const base={enabled:false,css,version:createHash('sha256').update(raw).update(css).update(installWallpaper.toString()).digest('hex')};
  if(config.schema!=='codex-startup-wallpaper/1'||config.enabled!==true)return base;
  const name=typeof config.mediaFile==='string'?config.mediaFile.replaceAll('\\','/'):'';
  if(!/^wallpaper-media\/[A-Za-z0-9._/-]+$/.test(name)||name.includes('..'))return {...base,error:'invalid media path'};
  const file=resolve(stateRoot,name),rel=relative(resolve(stateRoot,'wallpaper-media'),file);
  if(!rel||rel.startsWith('..')||resolve(stateRoot,'wallpaper-media',rel)!==file)return {...base,error:'media path is outside wallpaper-media'};
  const type=WALLPAPER_TYPES.get(extname(file).toLowerCase());
  if(!type||config.kind!==type.kind)return {...base,error:'unsupported wallpaper type'};
  try{
    const bytes=await readFile(file);
    if(bytes.length===0||bytes.length>WALLPAPER_LIMITS[type.kind])return {...base,error:'wallpaper exceeds size limit'};
    const sha256=createHash('sha256').update(bytes).digest('hex');
    if(Number(config.expectedSize)!==bytes.length||String(config.sha256).toLowerCase()!==sha256)return {...base,error:'wallpaper integrity check failed'};
    const normalized={enabled:true,kind:type.kind,mime:type.mime,fit:['cover','contain','fill'].includes(config.fit)?config.fit:'cover',
      position:['center center','center top','center bottom','left center','right center'].includes(config.position)?config.position:'center center',
      dim:numberIn(config.dim,0,.85,.36),blur:numberIn(config.blur,0,24,0),playbackRate:numberIn(config.playbackRate,.25,2,1),
      data:bytes.toString('base64'),css};
    normalized.version=createHash('sha256').update(sha256).update(JSON.stringify({...normalized,data:undefined,css:undefined})).update(css).update(installWallpaper.toString()).digest('hex');
    return normalized;
  }catch(error){return {...base,error:String(error?.message||error)};}
}
export async function buildInjection(root,{renderMode=false,images=null,disableMovie=false,wallpaperRoot=root}={}){
  const [html,css,cinematic,settings,contours,contourRenderer,effects,animation,avatar,artwork,wallpaper]=await Promise.all([
    'index.html','style.css','cinematic.css','image-settings.js','assets/contours.js','contour-renderer.js','effects.js','animation.js','assets/avatar.webp','assets/artwork.webp'
  ].map(name=>readFile(join(root,name))).concat(loadWallpaper(root,wallpaperRoot)));
  const sourceHash=createHash('sha256').update(Buffer.concat([html,css,cinematic,settings,contours,contourRenderer,effects,animation,avatar,artwork])).digest('hex');
  let movie=null,movieScript='';
  if(!renderMode&&!disableMovie){
    movie=await loadCustomIntro(root);
    if(!movie){
      try{
        const metadata=JSON.parse(await readFile(join(root,'assets/startup-movie.json'),'utf8'));
        if(metadata.sourceHash===sourceHash){
          const bytes=await readFile(join(root,'assets/startup-movie.mp4'));
          movie={...metadata,data:bytes.toString('base64')};
        }
      }catch{}
    }
    if(movie){
      try{movieScript=await readFile(join(root,'movie-player.js'),'utf8');}
      catch{movie=null;}
    }
  }
  const payload={html:html.toString().replace(/<!doctype[^>]*>/ig,'').replace(/<html[^>]*>|<\/html>/ig,'')
    .replace(/<script\b[^>]*>[\s\S]*?<\/script>/ig,'').replace(/<link\b[^>]*>/ig,'')
    .replace(/<meta\b[^>]*http-equiv[^>]*>/ig,'').replace(/src="assets\/[^"]*"/g,'src=""'),
    css:css.toString()+'\n'+cinematic.toString()+'\nbody.embedded .end-screen{visibility:visible}body.embedded.closing{background:#0c0912}',skin:'',
    artworkHash:createHash('sha256').update(await readFile(join(root,'assets/artwork.png'))).digest('hex'),
    sourceHash,renderMode,images,movie,wallpaper,
    rendererVersion:createHash('sha256').update(installRenderer.toString()).update(installWallpaper.toString()).update(sourceHash).update(movieScript).update(movie?.fingerprint||movie?.themeKey||'').update(String(movie?.bytes||0)).update(String(renderMode)).update(wallpaper.version).digest('hex'),
    assets:{avatar:'data:image/webp;base64,'+avatar.toString('base64'),artwork:'data:image/webp;base64,'+artwork.toString('base64')}};
  const mount=`function(window){const document=window.document,location=window.location,performance=window.performance,indexedDB=window.indexedDB,Image=window.Image,Path2D=window.Path2D,URL=window.URL,module=undefined;const requestAnimationFrame=window.requestAnimationFrame.bind(window),cancelAnimationFrame=window.cancelAnimationFrame.bind(window);document.body.classList.add('presentation');\n${settings}\nif(window.AEMEATH_RENDER_MODE&&window.AEMEATH_RENDER_IMAGES)window.imageSettings.load=async()=>window.AEMEATH_RENDER_IMAGES;\n${movieScript}\n${contours}\n${contourRenderer}\n${effects}\n${animation}\n}`;
  return `(${installRenderer.toString()})(${JSON.stringify(payload)},${mount},${installWallpaper.toString()})`;
}
