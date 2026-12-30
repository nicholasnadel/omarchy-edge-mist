const fs = require("node:fs")
const vm = require("node:vm")
const assert = require("node:assert/strict")
const api = {}
vm.runInNewContext(fs.readFileSync("ui-0.4.0/Preferences.js","utf8"),api)
const p = api.defaults()
assert.equal(p.colors, 0)
const labels = JSON.parse(fs.readFileSync("i18n/en.json","utf8"))
assert.deepEqual(Array.from(api.palettes), ["theme","accent","amber","iridescent","odyssey","stargate","rally","studio79"])
for (const [colors,name] of api.palettes.entries()) {
    assert.ok(labels[name])
    for (const style of [0,1,2,3]) {
        const saved = JSON.parse(JSON.stringify({...p,colors,style}))
        assert.equal(JSON.stringify(api.normalize(saved)), JSON.stringify(saved))
    }
    for (const four of [false,true]) {
        const stops = api.swatches(colors,{},four)
        assert.equal(stops.length, [3,1,3,4,4,4,4,4][colors])
        for (const stop of stops) assert.match(stop, /^#[0-9a-f]{6}$/i)
    }
}
assert.equal(api.swatches(0,{accent:"#010203"},false)[0], "#010203")
assert.equal(api.swatches(0,{magenta:"#ff00ff"},true)[0], "#ff00ff")
for (const colors of [-1,8,2.5,"3",null])
    assert.equal(api.normalize({colors}).colors, p.colors)
assert.deepEqual([0,1,2,3].map(n=>api.displayEdge(p,n)), [1,0,2,3])
for (let edges=0;edges<16;edges++) {
    for (const horizontal of [0,1]) for(const vertical of [0,1]){
        const settings = {...p,edges,horizontal,vertical}
        for(let i=0;i<4;i++) {
            const edge = (i<2?horizontal:vertical)?(i^1):i
            assert.equal(api.displayEdge(settings,i),edge)
            for(const four of [true,false]) {
                assert.equal(api.allowed(settings,i,four,true), !!(edges & (1<<edge)))
                assert.equal(api.allowed(settings,i,four),!!(edges & (1<<edge)) && !(i===2 && four))
            }
        }
    }
}
assert(!api.allowed({...p,active:false},1,false))
assert(!api.allowed({...p,three:false},0,false))
assert(!api.allowed({...p,four:false},3,true))
assert.equal(api.normalize({style:4,colors:7}).style,0)
const bad = '<img src="https://invalid.example/a">'
for (const malformed of [bad,42,null,[],{style:bad,colors:9,strength:NaN,edges:100,natural:"false",active:bad}])
    assert.equal(JSON.stringify(api.normalize(malformed)),JSON.stringify(p))
for(const key of ['EdgeWidget.qml','Mist.qml','ActionCue.qml','EdgeService.qml']) {
    const qml = fs.readFileSync("ui-0.4.0/"+key,'utf8')
    assert(!/tooltipText:\s*(?!tr\.t\()["']?root\./.test(qml))
    assert(!qml.includes('Text.AutoText'))
}
console.log("Settings and edge tests passed")
assert.equal(api.normalize({}).feedback,2)
for (const feedback of [0,1,2,3]) assert.equal(api.normalize({feedback}).feedback,feedback)
assert.equal(api.normalize({feedback:4}).feedback,2)
for(const reversed of [false,true]){
    assert.equal(api.destination(2,0,reversed), reversed ? 3 : 1)
    assert.equal(api.destination(2,1,reversed), reversed ? 1 : 3)
}
for(const [id,side] of [[0,0],[1,0],[2147483647,1],[null,1],[-1,0],[3,3]]) assert.equal(api.destination(id,side,false),0)
assert.equal(api.destination(10,1,false),11)
assert.equal(api.destination(16,0,true),17)
assert.equal(api.destination(16,1,true),15)
const screen = {x:-1440,y:110,width:1440,height:900}
const win = {at:[-1500,122],size:[700,1300],monitor:7,fullscreen:2}
assert.deepEqual({...api.frame(win,7,screen)}, {x:0,y:12,w:640,h:888,full:true,floating:false})
assert.equal(api.frame(win,6,screen),null)
assert.equal(api.frame({...win,floating:true},7,screen).floating,true)
assert.equal(labels.floatWindow,"Float window")
assert.equal(labels.tileWindow,"Tile window")
for (const w of [null,{}, {...win,hidden:true},{...win,at:[25,120]}]) assert.equal(api.frame(w,7,screen),null)
console.log("Window and workspace cue tests passed")
const tile = { x:12, y:38, w:730, h:910, full:false }
const weights = Array.from(api.emphasis(tile,1536,960,true,3))
assert.equal(weights[1],1)
assert.ok(weights[2] > weights[0] && weights[0] === weights[3])
assert.deepEqual(Array.from(api.emphasis({...tile,full:true},1536,960,true,3)),[1,1,1,1])
assert.deepEqual(Array.from(api.emphasis(tile,1536,960,false,0)),[1,0,0,0])
assert.deepEqual(Array.from(api.emphasis({x:100,y:0,w:600,h:600},800,600,true,3)),[1,1,0,0])
console.log("Border emphasis tests passed")
for (const [four,expected] of [
    [false,["switchTo","switchTo","console","menu"]],
    [true,["moveTo","moveTo","floatWindow","expand"]]
]) {
    for (const [edge,key] of expected.entries()) {
        const dest = api.destination(4,edge,true)
        assert.equal(api.hintKey(four,edge,dest,tile,false),key)
        assert.ok(labels[key])
        if (dest) assert.ok(labels[key].includes("%1"))
    }
}
assert.equal(api.hintKey(true,2,0,{floating:true}),"tileWindow")
assert.equal(api.hintKey(true,3,0,{full:true}),"restore")
assert.equal(api.hintKey(false,2,0,null,true),"hideConsole")
assert.equal(api.hintKey(false,1,0,null),"switchSpace")
assert.equal(api.hintKey(true,0,0,null),"move")
assert.equal(api.hintKey(true,2,0,null),"toggleFloat")
assert.equal(api.hintKey(true,3,0,null),"toggleFull")
assert.equal(api.hintKey(false,-1,0,null),"")
for (const start of [0,324,660]) for (const direction of [-1,0,1]) {
    const x = start + api.hintOffset(start,60,186,720,direction,86)
    assert.ok(x>=6 && x+186<=714)
}
console.log("Gesture label tests passed")
