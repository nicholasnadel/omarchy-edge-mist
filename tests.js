const fs = require("node:fs")
const vm = require("node:vm")
const assert = require("node:assert/strict")
const api = {}
vm.runInNewContext(fs.readFileSync("ui-0.2.3/Preferences.js","utf8"),api)
const p = api.defaults()
assert.equal(p.colors, 0)
for (const colors of [0,1,2,3])
    assert.equal(api.normalize({...p,colors}).colors, colors)
for (const colors of [-1,4,2.5,"3",null])
    assert.equal(api.normalize({colors}).colors, p.colors)
assert.deepEqual([0,1,2,3].map(n=>api.displayEdge(p,n)), [1,0,2,3])
for (let edges=0;edges<16;edges++) {
    for (const horizontal of [0,1]) for(const vertical of [0,1]){
        const settings = {...p,edges,horizontal,vertical}
        for(let i=0;i<4;i++) {
            const edge = (i<2?horizontal:vertical)?(i^1):i
            assert.equal(api.displayEdge(settings,i),edge)
            for(const four of [true,false]) {
                assert.equal(api.allowed(settings,i,four),!!(edges & (1<<edge)) && !(i===2 && four))
            }
        }
    }
}
assert(!api.allowed({...p,active:false},1,false))
assert(!api.allowed({...p,three:false},0,false))
assert(!api.allowed({...p,four:false},3,true))
const bad = '<img src="https://invalid.example/a">'
for (const malformed of [bad,42,null,[],{style:bad,colors:9,strength:NaN,edges:100,natural:"false",active:bad}])
    assert.equal(JSON.stringify(api.normalize(malformed)),JSON.stringify(p))
for(const key of ['EdgeWidget.qml','Mist.qml','EdgeService.qml']) {
    const qml = fs.readFileSync("ui-0.2.3/"+key,'utf8')
    assert(!/tooltipText:\s*(?!tr\.t\()["']?root\./.test(qml))
    assert(!qml.includes('Text.AutoText'))
}
console.log("Settings and edge tests passed")
