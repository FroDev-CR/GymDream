import fs from 'node:fs';
import path from 'node:path';
import {Readable} from 'node:stream';
import {pipeline} from 'node:stream/promises';
import {inflateRawSync} from 'node:zlib';

const root=path.resolve(import.meta.dirname,'..');
const dir=path.join(root,'.tools');
fs.mkdirSync(dir,{recursive:true});
const base='https://github.com/godotengine/godot/releases/download/4.7.2-stable/';
async function download(name){
 const dest=path.join(dir,name);
 if(fs.existsSync(dest))return;
 const response=await fetch(base+name);
 if(!response.ok)throw new Error('Download '+response.status);
 await pipeline(Readable.fromWeb(response.body),fs.createWriteStream(dest));
 console.log('Downloaded '+name);
}
async function webTemplate(){
 if(fs.existsSync(path.join(dir,'web_nothreads_release.zip')))return;
 const url=base+'Godot_v4.7.2-stable_export_templates.tpz';
 const head=await fetch(url,{method:'HEAD'});
 if(!head.ok)throw new Error('Template HEAD '+head.status);
 const resolved=head.url;
 async function range(start,end){
   const r=await fetch(resolved,{headers:{Range:`bytes=${start}-${end??''}`}});
   if(r.status!==206)throw new Error('Server did not accept partial download: '+r.status);
   return Buffer.from(await r.arrayBuffer());
 }
 const size=Number(head.headers.get('content-length'));
 const tail=await range(size-65536,size-1);
 let eocd=-1;
 for(let i=tail.length-22;i>=0;i--){if(tail.readUInt32LE(i)===0x06054b50){eocd=i;break;}}
 if(eocd<0)throw new Error('Missing ZIP directory');
 const length=tail.readUInt32LE(eocd+12),offset=tail.readUInt32LE(eocd+16);
 const central=await range(offset,offset+length-1);
 for(let p=0;p<central.length;){
  if(central.readUInt32LE(p)!==0x02014b50)break;
  const method=central.readUInt16LE(p+10),packed=central.readUInt32LE(p+20),n=central.readUInt16LE(p+28),extra=central.readUInt16LE(p+30),comment=central.readUInt16LE(p+32),local=central.readUInt32LE(p+42);
  const name=central.toString('utf8',p+46,p+46+n);
  if(name.endsWith('/web_release.zip')||name.endsWith('/web_nothreads_release.zip')){
   const header=await range(local,local+29);
   const dataOffset=local+30+header.readUInt16LE(26)+header.readUInt16LE(28);
   const data=await range(dataOffset,dataOffset+packed-1);
   const uncompressed=method===8?inflateRawSync(data):data;
   fs.writeFileSync(path.join(dir,path.basename(name)),uncompressed);
   console.log('Extracted '+name+' ('+uncompressed.length+' bytes)');
  }
  p+=46+n+extra+comment;
 }
}
await Promise.all([download('Godot_v4.7.2-stable_win64.exe.zip'),webTemplate()]);
