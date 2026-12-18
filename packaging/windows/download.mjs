// Fetch a self-contained Qt/FFmpeg Windows SDK, with hashes from the MSYS2 repository.
import {execFileSync,execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {createHash} from 'node:crypto';
import {createReadStream, existsSync, mkdirSync} from 'node:fs';
import {resolve} from 'node:path';
const run=promisify(execFile);
const dir=resolve(process.argv[2]);
const url='https://repo.msys2.org/mingw/ucrt64/';
mkdirSync(dir,{recursive:true});
const prefix="mingw-w64-ucrt-x86_64-";
const db=dir+'/ucrt64.db';
if(!existsSync(db)) await run('curl',['-fsSL','--retry','3',url+'ucrt64.db','-o',db]);
const archive=execFileSync('tar',['-xOf',db],{maxBuffer:128*1024*1024,encoding:'utf8'});
const pkgs=new Map();
for(const s of archive.split('%FILENAME%\n').slice(1)){
  const field=name=>(s.split('%'+name+'%\n')[1]||'').split('\n\n')[0].trim();
  pkgs.set(field('NAME'), {name:s.split('\n')[0],hash:field('SHA256SUM'),
    size:Number(field('CSIZE')),deps:field('DEPENDS').split('\n').map(d=>d.split(/[<>=]/)[0])});
}
const picked=new Set();
function add(key){
  if(picked.has(key)||!pkgs.has(key))return;
  picked.add(key);
  for(const item of pkgs.get(key).deps) add(item);
}
for(const root of ['qt6-base','qt6-declarative','qt6-multimedia','qt6-svg','qt6-imageformats','taglib','ffmpeg','sqlite','gcc-libs']){
  if(!pkgs.has(prefix+root))throw new Error(root);
  add(prefix+root);
}
const jobs=Array.from(picked,k=>pkgs.get(k));
console.log(jobs.length,'packages, MB:',Math.round(jobs.reduce((v,p)=>v+p.size,0)/1e6));
if(process.argv.includes('--list')) process.exit(0);
async function worker(){
  while(jobs.length){
    const pkg=jobs.pop();
    if(!/^[\w+~.-]+\.pkg\.tar\.zst$/.test(pkg.name)) throw Error(pkg.name);
    const path=dir+'/'+pkg.name;
    async function valid(){
      if(!existsSync(path))return false;
      const hash=createHash('sha256');
      for await(const chunk of createReadStream(path))hash.update(chunk);
      return hash.digest('hex')===pkg.hash;
    }
    if(!await valid()) {
      await run('curl',['-fsSL','--retry','4',url+pkg.name,'-o',path]);
      if(!await valid())throw Error('Invalid checksum '+pkg.name);
    }
    await run('tar',['-xf',path,'-C',dir,'--no-same-owner','--no-same-permissions','--exclude=.*']);
  }
}
await Promise.all(Array.from({length:5},worker));
