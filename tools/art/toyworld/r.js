// node r.js scene.js out.png W H N [masks]
const {chromium}=require('playwright'),fs=require('fs'),http=require('http'),path=require('path');
const [,,sc,out,W,H,N,masks]=process.argv;const root='/tmp/nx/www';const port=9000+process.pid%900;
const types={'.html':'text/html','.js':'text/javascript','.glb':'model/gltf-binary','.png':'image/png'};
http.createServer((q,r)=>{const f=path.join(root,decodeURIComponent(q.url.split('?')[0]));fs.readFile(f,(e,b)=>{if(e){r.writeHead(404);r.end();return;}r.writeHead(200,{'Content-Type':types[path.extname(f)]||'application/octet-stream'});r.end(b);});}).listen(port);
(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});const p=await b.newPage();p.setDefaultTimeout(0);
p.on('console',m=>console.log('pg',m.text()));p.on('pageerror',e=>console.log('ERR',e.message));
await p.goto(`http://127.0.0.1:${port}/engine.html`);await p.waitForFunction('window.ready');
const src=(fs.existsSync('/tmp/nx/lib.js')?fs.readFileSync('/tmp/nx/lib.js','utf8'):'')+fs.readFileSync(sc,'utf8');const t=Date.now();
const R=await p.evaluate(([s,w,h,n])=>window.go(s,w,h,n),[src,+W,+H,+N]);fs.writeFileSync(out,Buffer.from(R.im.split(',')[1],'base64'));fs.writeFileSync(out.replace('.png','.json'),JSON.stringify(R.pts));
if(masks){const M=await p.evaluate(([s,w,h])=>window.go(s,w,h,1,'masks'),[src,+W,+H]);M.masks.forEach((m,i)=>fs.writeFileSync(out.replace('.png',`.m${i}.png`),Buffer.from(m.split(',')[1],'base64')));}
console.log(out,(Date.now()-t)/1000+'s');await b.close();process.exit(0);})();
