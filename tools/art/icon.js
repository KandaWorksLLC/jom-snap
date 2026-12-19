const {chromium} = require('playwright'); const fs=require('fs'); const http=require('http'); const path=require('path');
const root='/tmp/render/www';
const types={'.html':'text/html','.js':'text/javascript','.glb':'model/gltf-binary','.png':'image/png'};
const srv=http.createServer((q,r)=>{const f=path.join(root,decodeURIComponent(q.url.split('?')[0]));fs.readFile(f,(e,b)=>{if(e){r.writeHead(404);r.end();return;}r.writeHead(200,{'Content-Type':types[path.extname(f)]||'application/octet-stream'});r.end(b);});}).listen(8766);
(async()=>{
  const jobs=JSON.parse(fs.readFileSync(process.argv[2]));
  const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});
  const pg=await b.newPage(); pg.on('console',m=>console.log('page:',m.text())); pg.on('pageerror',e=>console.log('err:',e.message));
  await pg.goto('http://127.0.0.1:8766/icon.html'); await pg.waitForFunction('window.ready');
  for(const j of jobs){
    const url=await pg.evaluate((o)=>window.renderIcon(o), j);
    fs.writeFileSync(j.out, Buffer.from(url.split(',')[1],'base64')); console.log('ok',j.out);
  }
  await b.close(); srv.close();
})();
