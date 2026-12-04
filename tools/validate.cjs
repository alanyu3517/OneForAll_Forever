const fs=require('fs'),assert=require('assert'),path=require('path'),crypto=require('crypto');
const {entries,tokens,host,root}=require('./scan.cjs');
const {lua,lauxlib,lualib,to_luastring,to_jsstring}=require('fengari');
const pack=path.resolve(process.argv[2] || path.join(root,'OneForAll_zhTW'))+'/',previous=path.join(root,'tests/fixtures/1.0.10/');
const read=p=>fs.readFileSync(p,'utf8'),q=JSON.stringify;
const config=JSON.parse(read(path.join(root,'release.config.json')).replace(/^\uFEFF/,''));
const hostToc=read(path.join(host,'OneForAll.toc'));
assert.equal(hostToc.match(/^## Version:\s*(.+)$/m)?.[1].trim(),config.hostVersion,'host version changed: review before releasing');
assert.equal(read(pack+'OneForAll_zhTW.toc').match(/^## Interface:\s*(.+)$/m)?.[1].trim(),config.interface,'pack Interface');
function vm(){const state=lauxlib.luaL_newstate();lualib.luaL_openlibs(state);return {state,run(s){if(lauxlib.luaL_dostring(state,to_luastring(s))!==lua.LUA_OK)throw Error(to_jsstring(lua.lua_tostring(state,-1)));},load(p,t,addon='OneForAll'){this.run(`(function(...)\n${read(p)}\nend)(${q(addon)},${t})`);}};}
const v=vm();let syntax=0;
for(const f of fs.readdirSync(pack).filter(f=>f.endsWith('.lua'))){if(lauxlib.luaL_loadstring(v.state,to_luastring(read(pack+f)))!==lua.LUA_OK)throw Error(f+': '+to_jsstring(lua.lua_tostring(v.state,-1)));lua.lua_pop(v.state,1);syntax++;}
for(const f of ['zhTW.lua','Names_zhTW.lua']){const es=entries(read(pack+f));assert.equal(es.length,new Map(es).size,'duplicate keys '+f);const now=new Map(es);for(const [k,tr]of entries(read(previous+f)))assert.equal(now.get(k),f==='zhTW.lua'&&k==='Needed to enter'?'進入所需':tr,'baseline changed: '+k);}
const zh=new Map(entries(read(pack+'zhTW.lua')));
const sig=s=>(s.replace(/%%/g,'').match(/%[-+#0]*\d*\.?\d*[cdeEfgGiouXxsq]/g)||[]).map(x=>x.at(-1)).join(',');
for(const [k,tr]of zh)assert.equal(sig(k),sig(tr),'format '+k);
v.run('F={LOCALES={}}; P={LOCALES={}}');
for(const lang of ['deDE','frFR','esES','ptBR'])v.load(host+'/Locales/'+lang+'.lua','F');
v.load(pack+'zhTW.lua','P');v.run('local zh=P.LOCALES.zhTW(); for lang,make in pairs(F.LOCALES) do for k in pairs(make()) do assert(zh[k],lang..": "..k) end end');
const scenarios=[['zhTW',null],['zhTW','zhTW'],['enUS','zhTW'],['ruRU','zhTW'],['zhTW','enUS'],['deDE','deDE']];
for(const [client,choice]of scenarios){const x=vm();x.run(`OneForAll={};pack={};OneForAllDB={language=${choice?q(choice):'nil'}}; function GetLocale()return ${q(client)} end
function CreateFrame()return {RegisterEvent=function()end,UnregisterEvent=function()end,SetScript=function(self,event,fn) fire=function()fn(self,'ADDON_LOADED','OneForAll')end end}end
GameTooltip={HookScript=function(self,event,fn)self.hook=fn end};
OneForAll.NewFS=function(owner)return {SetText=function(self,text)self.text=text;return 'kept' end,SetWidth=function(self,w)self.width=w end,SetWordWrap=function()end}end`);
x.load(host+'/Locales/Locale.lua','OneForAll');x.load(host+'/Locales/deDE.lua','OneForAll');x.run('savedL=OneForAll.L; oldName=OneForAll.Name; oldFS=OneForAll.NewFS; fire()');
for(const f of read(pack+'OneForAll_zhTW.toc').split(/\r?\n/).filter(s=>s.endsWith('.lua')))x.load(pack+f,'pack','OneForAll_zhTW');
const active=choice===null||choice==='zhTW';
x.run(`assert(OneForAll.Language()==${q(choice||'zhTW')}); assert(savedL==OneForAll.L); assert(#OneForAll.LANGUAGES==6)`);
if(active){x.run(`assert(savedL.Armory=='裝備');assert(savedL['Hunter Pets']=='寵物');assert(savedL['Quality of Life']=='快捷功能');
local owner={};local f=OneForAll.NewFS(owner);assert(f:SetText('Tools')=='kept');assert(f.text=='工具');f:SetText(nil);assert(f.text==nil);f:SetText(42);assert(f.text==42);f:SetText('中文');assert(f.text=='中文');
local outside={};local tip=GameTooltip;tip.GetOwner=function()return outside end;tip.GetName=function()return 'TestTip' end;tip.NumLines=function()return 1 end;
TestTipTextLeft1={GetText=function()return 'Tools' end,SetText=function(self,s)self.text=s end};tip.hook(tip);assert(TestTipTextLeft1.text==nil);tip.GetOwner=function()return owner end;tip.hook(tip);assert(TestTipTextLeft1.text=='工具');
OneForAll.PET_RARES={{name='Test rare'}}; f:SetText('Test rare  |cffbbbbbbCat|r');assert(f.width==430);
assert(OneForAll.LNum('unknown 17')=='unknown 17');
`);
if(client==='zhTW')x.run(`assert(OneForAll.Name('Edwin VanCleef')=='艾德溫·范克里夫');OneForAll.DUNGEON_MAPS={['Scarlet Monastery: Armory']={map=1}};GetRealZoneText=function()return '血色修道院' end;assert(OneForAll.DungeonName('Scarlet Monastery: Armory')=='血色修道院：軍械庫'); C_Item={GetItemNameByID=function()return '客戶端物品' end};assert(OneForAll.ItemName(1,'fallback')=='客戶端物品');`);
else x.run(`assert(OneForAll.Name('Edwin VanCleef')=='Edwin VanCleef')`);
if(client==='ruRU')x.run(`assert(savedL['a·b']=='a∙b')`);
if(client==='zhTW')x.run(`
OneForAll.DUNGEON_MAPS={['Razorfen Kraul']={map=47}};
GetRealZoneText=function(id)assert(id==47);return '剃刀沼澤' end;
local fs=OneForAll.NewFS({});fs:SetText('Razorfen Kraul');assert(fs.text=='剃刀沼澤');
fs:SetText('Razorfen Kraul (Dungeon)');assert(fs.text=='剃刀沼澤（地下城）');
fs:SetText('Unverified Beast (32 Rare)');assert(fs.text=='Unverified Beast (32 稀有)');
fs:SetText('Blind Hunter  |cff9d9d9d(32 Rare)|r');assert(fs.text=='盲眼獵手  |cff9d9d9d(32 稀有)|r');
assert(OneForAll.Name('Clear the Library')=='清理圖書館');
assert(OneForAll.ZoneName('the Library')=='圖書館');
assert(OneForAll.DungeonName('the Library')=='圖書館');
assert(OneForAll.PlaceText('Scarlet Monastery: Library, Tirisfal Glades'):find('血色修道院：圖書館',1,true)==1);
assert(OneForAll.PlaceText('Behind Arcanist Doan, inside the Library')=='圖書館內，秘法師杜安身後');
fs:SetText('Scarlet Monastery');assert(fs.text=='血色修道院');
fs:SetText("Needed to enter Onyxia's Lair. Each faction earns it at the end of a long quest chain that starts around level 50 (Alliance) or 55 (Horde) and leads through Blackrock Spire.");assert(fs.text:find('進入奧妮克希亞',1,true)==1);
`);
}else{x.run('assert(OneForAll.Name==oldName);assert(OneForAll.NewFS==oldFS);assert(GameTooltip.hook==nil)');}
lua.lua_close(x.state);}
// A future host-native zhTW registration must take precedence.
const native=vm();native.run('OneForAll={LANGUAGES={{key="zhTW"}},L={},NewFS=function()end};pack={};OneForAllDB={language="zhTW"};saved=OneForAll.NewFS');native.load(pack+'LocaleAdapter.lua','pack','OneForAll_zhTW');native.run('assert(OneForAll.NewFS==saved);assert(#OneForAll.LANGUAGES==1)');
const result={host:config.hostVersion,syntaxFiles:syntax,uiKeys:zh.size,nameKeys:entries(read(pack+'Names_zhTW.lua')).length,localeScenarios:scenarios.length,nativePrecedence:true,formatArguments:true,duplicates:0,baselineMappingsPreserved:true,displayAndTooltipScope:true,hostLoaderSHA256:crypto.createHash('sha256').update(read(host+'/Locales/Locale.lua')).digest('hex')};
fs.mkdirSync(path.join(root,'output'),{recursive:true});fs.writeFileSync(path.join(root,'output/validation.json'),JSON.stringify(result,null,2));console.log(result);
