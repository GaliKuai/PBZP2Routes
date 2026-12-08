'use strict';
const fs=require('fs'),path=require('path'),vm=require('vm'),assert=require('assert/strict');
const root=path.resolve(__dirname,'..'),moduleSource=fs.readFileSync(path.join(root,'Scripts/mod_menu.lua'),'utf8');
const id=moduleSource.match(/local M=\{id="(\w+)"/)[1],source=fs.readFileSync(path.join(root,'ModMenu',id,'main.js'),'utf8');
let descriptor,removed,reminders=[];
const menu={register(d){descriptor=d;return{ok:true};},unregister(s){removed=s;},toast(s){reminders.push(s);}};
const context={exports:{},PBZModsMenu:menu};vm.runInNewContext(source,context);
assert.equal(descriptor.id,id);assert.equal(descriptor.file,id+'.txt');assert.equal(descriptor.store,'mods');
assert.match(descriptor.title,/重启生效/);assert.match(descriptor.description,/重启/);
const rows=descriptor.settings.filter(s=>s.key);assert.equal(rows.length,id==='PBZHeiMoShang'?30:13);
assert.equal(new Set(rows.map(s=>s.key)).size,rows.length);
for(const row of rows){assert.match(row.help,/重启/);if(row.type==='number'){assert.equal(row.slider,false);assert(row.min<=row.default&&row.default<=row.max);assert(row.step>0);}else if(row.type==='choice'){assert(row.options.some(o=>o.value===row.default));}else assert.equal(row.type,'toggle');}
descriptor.onChange();descriptor.onChange();assert.equal(reminders.length,1);assert.match(reminders[0],/重启/);
context.exports.stop();assert.equal(removed,id);
const queue={exports:{}};vm.runInNewContext(source,queue);assert.equal(queue.PBZModsMenu.length,1);
assert.throws(()=>vm.runInNewContext(source,{exports:{},PBZModsMenu:{register(){return{ok:false};}}}),/registration failed/);
process.stdout.write(JSON.stringify(descriptor));
