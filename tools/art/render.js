const {chromium} = require('playwright'); const fs=require('fs'); const http=require('http'); const path=require('path');
const root='/tmp/render/www';
const types={'.html':'text/html','.js':'text/javascript','.glb':'model/gltf-binary','.png':'image/png'};
const srv=http.createServer((q,r)=>{const f=path.join(root,decodeURIComponent(q.url.split('?')[0]));fs.readFile(f,(e,b)=>{if(e){r.writeHead(404);r.end();return;}r.writeHead(200,{'Content-Type':types[path.extname(f)]||'application/octet-stream'});r.end(b);});}).listen(8765);
(async()=>{
  const jobs=JSON.parse(fs.readFileSync(process.argv[2]));
  const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
  const pg=await b.newPage(); pg.on('console',m=>console.log('page:',m.text()));
  await pg.goto('http://127.0.0.1:8765/render.html'); await pg.waitForFunction('window.ready');
  for(const j of jobs){
    const url=j.parts ? await pg.evaluate(([u,s,y,p])=>window.renderParts(u,s,y,p),[j.parts,j.size||1024,j.yaw??-30,j.pitch??18]) : await pg.evaluate(([u,s,y,p,a,t])=>window.renderModel(u,s,y,p,a,t),[j.model,j.size||1024,j.yaw??-30,j.pitch??18,j.anim??null,j.t??0]);
    fs.writeFileSync(j.out, Buffer.from(url.split(',')[1],'base64')); console.log('ok',j.out);
  }
  await b.close(); srv.close();
})();
