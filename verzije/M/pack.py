from pathlib import Path
import base64, gzip, json, re
web=Path('web')
def b64(b):return base64.b64encode(b).decode('ascii')
config=json.loads(re.search('const GODOT_CONFIG = (.*?);', (web/'index.html').read_text())[1])
config['canvasResizePolicy']=0
config['persistentPaths']=[]
config['focusCanvas']=True
js=(web/'index.js').read_text().replace('return fetch(file).then(function (response) {','return getLocal(file).then(function (response) {')
js=js.replace('if("serviceWorker"in navigator){try{const cb=GodotRuntime.get_func(p_update_cb);','if(location.protocol!=="file:"&&"serviceWorker"in navigator){try{const cb=GodotRuntime.get_func(p_update_cb);')
for s in ['audio.worklet.js','audio.position.worklet.js']:
    js=js.replace('return `${loadPath}.'+s+'`;','return audioFiles["'+s+'"];')
audio={s:(web/('index.'+s)).read_text() for s in ['audio.worklet.js','audio.position.worklet.js']}
files={s:b64(gzip.compress((web/s).read_bytes(),compresslevel=3,mtime=0)) for s in ['index.wasm','index.pck']}
levels=json.loads(Path('proba/localization/bs.json').read_text())
names=[levels[f'journey.sarajevo.{i:02d}.title'] for i in range(1,7)]
steps=json.loads(re.search(r'^const GUIDE_PERCENT := (.+)$',Path('proba/trag.gd').read_text(),re.M)[1])
assert len(steps)==len(names)
html=Path('page.html').read_text().replace('@@STAGES@@',json.dumps(list(zip(names,steps))))
for k,v in {'ICON':b64((web/'index.icon.png').read_bytes()),'FACE':b64(Path('proba/assets/fonts/Fraunces-Variable.ttf').read_bytes()),'UI':b64(Path('proba/assets/fonts/Poppins-Regular.ttf').read_bytes()),'CONFIG':json.dumps(config),'AUDIO':json.dumps(audio),'BUNDLE':json.dumps(files),'GODOT':js.replace('</script','<\\/script')}.items():
    html=html.replace('@@'+k+'@@',v)
import html as escape_html
notices=[Path("Godot.txt"),*sorted(Path("proba/assets/fonts").glob("*-OFL.txt"))]
text="\n\n".join(p.name+"\n"+p.read_text() for p in notices)
html=html.replace("</body></html>",'<template id="licenses"><pre>'+escape_html.escape(text)+'</pre></template></body></html>')
Path("demo.html").write_text(html)
