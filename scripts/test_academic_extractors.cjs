// Offline contract checks for the JS bridge; no university account or network.
const fs = require('node:fs');
const vm = require('node:vm');
const assert = require('node:assert/strict');
const path = require('node:path');
const script = name => fs.readFileSync(path.join(__dirname,'../MyCHU/Resources',name+'.js'),'utf8');
const cell = (text,rowSpan=1,colSpan=1) => ({innerText:text,rowSpan,colSpan});
const table = {rows:[
  {cells:[cell('课程名称',2),cell('成绩',1,2)]},
  {cells:[cell('平时'),cell('最终')]},
  {cells:[cell('数据结构'),cell('90'),cell('95')]}
]};
const document = {querySelectorAll: selector => selector==='table' ? [table] : []};
const tables = JSON.parse(vm.runInNewContext(script('AcademicTables'),{document}));
assert.deepEqual(tables[0],[['课程名称','成绩','成绩'],['课程名称','平时','最终'],['数据结构','90','95']]);
const snapshot = {activities:[[{courseName:'数学',vaildWeeks:'011'}]]};
const context = {table0:snapshot,unitCount:11,document:{getElementsByTagName:()=>[]}};
context.window = {...context,$:()=>{}};
const result = JSON.parse(vm.runInNewContext(script('EAMSSnapshot'),context));
assert.equal(result.unitCount,11);
assert.equal(result.activities[0][0].courseName,'数学');
assert.deepEqual(result.marshalContents,[]);
const missing = {window:{$:()=>{}},document:{getElementsByTagName:()=>[]}};
assert.equal(vm.runInNewContext(script('EAMSSnapshot'),missing),null);
let clicked=0;
const menu = {getAttribute:()=>'/eams/courseTableForStd.action',click:()=>clicked++};
const openContext={window:{},document:{querySelectorAll:()=>[menu]}};
assert.equal(vm.runInNewContext(script('EAMSOpen'),openContext),true);
assert.equal(vm.runInNewContext(script('EAMSOpen'),openContext),true);
assert.equal(clicked,1);
for(const name of ['EAMSGuard','EAMSReady','EAMSSemesters']) new vm.Script(script(name));
console.log('PASS: rowspan/colspan alignment, EAMS snapshot, missing snapshot, menu idempotency, script syntax');
// Reproduce same-host login forms, rate-limit pages and asynchronous EAMS query.
function pageState(text,password=false) {
  return JSON.parse(vm.runInNewContext(script('AcademicPageState'),{document:{
    body:{innerText:text},readyState:'complete',
    querySelectorAll:()=>password ? [{getClientRects:()=>[{}]}] : [],querySelector:()=>null
  }}));
}
assert.equal(pageState('统一身份认证',true).authentication,true);
assert.equal(pageState('不要过快点击').risk,true);
assert.equal(pageState('HTTP Status 500').serverError,true);
assert.equal(pageState('暂无考试安排').empty,true);
const kind={value:'class'}, target={value:'old'};
let completion;
const queryContext={URLSearchParams, window:{}, document:{
  querySelector:s=>s==='#courseTableType'?kind:target,
  getElementsByTagName:()=>[]
}, table0:{activities:[['stale']]}, jQuery:()=>({off(){return this},on(_event,fn){completion=fn;return this}}),
 searchTable(){queryContext.table0={activities:[[{courseName:'新课表'}]]};}
};
assert.equal(vm.runInNewContext('('+script('EAMSQuery')+')("202601")',queryContext),true);
assert.equal(kind.value,'std');assert.equal(target.value,'202601');
assert.equal(vm.runInNewContext(script('EAMSTableReady'),queryContext),false);
completion(null,null,{url:'/eams/courseTableForStd!courseTable.action',data:'setting.kind=class'});
assert.equal(vm.runInNewContext(script('EAMSTableReady'),queryContext),false);
completion(null,null,{url:'/eams/courseTableForStd!courseTable.action',data:'setting.kind=std'});
assert.equal(vm.runInNewContext(script('EAMSTableReady'),queryContext),true);
console.log('PASS: same-host authentication, risk/server/empty pages, semester query and matching AJAX completion');

// Late replies from a different semester must not unlock an older snapshot.
vm.runInNewContext('('+script('EAMSQuery')+')(' + JSON.stringify('202601') + ')',queryContext);
completion(null,{status:200},{url:'/eams/courseTableForStd!courseTable.action',data:'setting.kind=stdWrong&semester.id=202601'});
assert.equal(vm.runInNewContext(script('EAMSTableReady'),queryContext),false);
completion(null,{status:200},{url:'/eams/courseTableForStd!courseTable.action',data:'setting.kind=std&semester.id=202501'});
assert.equal(vm.runInNewContext(script('EAMSTableReady'),queryContext),false);
completion(null,{status:503},{url:'/eams/courseTableForStd!courseTable.action',data:'setting.kind=std&semester.id=202601'});
assert.match(queryContext.window.__mychuScheduleQueryError,/503/);
assert.equal(vm.runInNewContext(script('EAMSTableReady'),queryContext),false);
vm.runInNewContext('('+script('EAMSQuery')+')(' + JSON.stringify('202601') + ')',queryContext);
completion(null,{status:200},{url:'/eams/courseTableForStd!courseTable.action',data:{'setting.kind':'std','semester.id':'202601'}});
assert.equal(vm.runInNewContext(script('EAMSTableReady'),queryContext),true);
for (const href of ['courseTableForStd.action','/eams/courseTableForStd.action?x=1']) {
  let visits=0;
  const ctx={window:{},document:{querySelectorAll:()=>[{getAttribute:()=>href,click:()=>visits++}]}};
  assert.equal(vm.runInNewContext(script('EAMSOpen'),ctx),true);
  assert.equal(visits,1);
}
console.log('PASS: stale semester rejection, HTTP failure preservation, successful retry, relative menu URLs');
