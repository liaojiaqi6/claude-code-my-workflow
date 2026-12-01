// Aggregate-only v3 table export. Never reestimates or overwrites older decks.
import fs from 'node:fs';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
const dir='Slides/generated/joint_targets_v3';
const old='Slides/generated/joint_targets_v2';
const hash=f=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
const inherited=JSON.parse(fs.readFileSync(old+'/manifest.json','utf8'));
const protectedHashes={...inherited.protectedHashes};
for(const f of [...fs.readdirSync('Slides').filter(f=>f.startsWith('separating_so2_cod_v2')).map(f=>'Slides/'+f),...fs.readdirSync(old).map(f=>old+'/'+f)])protectedHashes[f]=hash(f);
fs.mkdirSync(dir,{recursive:true});
for(const f of inherited.outputs)fs.copyFileSync(old+'/'+f,dir+'/'+f);
const sources={...inherited.sources}, coefficients=[...inherited.coefficients], rowsAudit=[];
function csv(f){sources[f]=hash(f);const t=fs.readFileSync(f,'utf8').replace(/^\uFEFF/,'');let rows=[],r=[],v='',q=false;for(let i=0;i<t.length;i++){let c=t[i];if(c==='"'){if(q&&t[i+1]==='"'){v+='"';i++;}else q=!q;}else if(c===','&&!q){r.push(v);v='';}else if(c==='\n'&&!q){r.push(v.replace(/\r$/,''));if(r.some(Boolean))rows.push(r);r=[];v='';}else v+=c;}if(v||r.length){r.push(v.replace(/\r$/,''));rows.push(r);}const h=rows.shift();assert(!q);return rows.map(r=>{assert.equal(r.length,h.length,f);return Object.fromEntries(h.map((k,i)=>[k,r[i]]));});}
const one=(a,k)=>{const rr=a.filter(r=>Object.entries(k).every(([key,v])=>r[key]===v));assert.equal(rr.length,1,JSON.stringify(k));return rr[0];};
const n=(x,d=4)=>{assert(Number.isFinite(+x));return (+x).toFixed(d).replace(/^-0\.0000$/,'0.0000');};
const star=p=>+p<.01?'***':+p<.05?'**':+p<.10?'*':'';
const outcomes=['lnemp','lnoutput','lnsales','rprofit','rva'];
const headings=['Regressor','Log emp.','Log output','Log sales','Profit','Value added'];
const early=csv('output/stable_firm_benchmarks/tables/coefficients.csv');
const ladder=csv('output/industry_ladder_joint/tables/coefficients.csv');
const samples=[...csv('output/stable_firm_benchmarks/tables/model_samples.csv'),...csv('output/industry_ladder_joint/tables/model_samples.csv')];
const staticRows=csv('output/four_term_comparison/tables/static_coefficients.csv');
const terms=['so2_S','so2_C','so2_B','cod_S','cod_C','cod_B'];
const four=['so2_S','so2_B','cod_C','cod_B'];
const tl=t=>`$T^{${t.startsWith('so2')?'S':'C'}}\\!\\times ${t.slice(-1)}$`;
const panel=t=>`\\multicolumn{6}{l}{\\textbf{${t}}} \\\\[2pt]`;
const rr=cells=>cells.join(' & ')+' \\\\';
function pair(label,records){
 const co=records.map(r=>{const d=r.outcome.startsWith('ln')?4:1,s=star(r.p_value),display=n(r.estimate,d);coefficients.push({model:r.model_id??r.specification,definition:r.definition,outcome:r.outcome,term:r.term,field:'estimate',estimate:+r.estimate,p:+r.p_value,stars:s,display});return display+(s?`\\sym{${s}}`:'');});
 const se=records.map(r=>`(${n(r.std_error,r.outcome.startsWith('ln')?4:1)})`);
 rowsAudit.push({label,models:records.map(r=>r.model_id),values:records.map(r=>({outcome:r.outcome,term:r.term,estimate:+r.estimate,std_error:+r.std_error,p:+r.p_value}))});
 return rr([label,...co])+'\n'+rr(['',...se]);
}
function table(name,lines,header=headings){fs.writeFileSync(dir+'/'+name,`% Source: saved aggregate CSV exports; see manifest.json for hashes.\n% Labels and estimates share a row. Uncertainty is on the following row.\n% Stars use raw city-clustered p-values, not Holm p-values.\n\\begin{tabular}{lrrrrr}\n\\toprule\n${rr(header)}\n\\midrule\n${lines.join('\n')}\n\\bottomrule\n\\end{tabular}\n`);}
const pick=(def,spec,term)=>outcomes.map(outcome=>one(spec==='Both_targets'||spec.endsWith('_only')?early:ladder,{definition:def,specification:spec,term,outcome}));
const obs=(def,spec)=>rr(['Observations',...outcomes.map(outcome=>Number(one(samples,{definition:def,specification:spec,outcome}).nobs).toLocaleString('en-US'))]);
for(const def of ['I1','I3']){
 for(const model of ['1a','2','3a','3b']){
  const lines=[];
  for(const [i,arm] of ['SO2','COD'].entries()){
   const group=arm==='SO2'?'S':'C',other=arm==='SO2'?'C':'S',own=arm==='SO2'?'d_so2':'d_cod';
   const spec=model==='1a'?arm+'_only':model==='2'?arm+'_drop_'+other:arm+'_exclusive'+(model==='3b'?'_joint':'');
   const sample=model==='1a'?'all groups':model==='2'?`$${group}+B+N$`:`$${group}+N$`;
   lines.push(panel(`Panel ${i?'B':'A'}: ${arm==='SO2'?'SO$_2$':'COD'} arm, ${sample}`));
   for(const term of model==='3b'?['d_so2','d_cod']:[own]){
    const target=term==='d_so2'?'S':'C',industry=(model==='1a'||model==='2')?`(${group}+B)`:group;
    lines.push(pair(`$T^{${target}}\\!\\times ${industry}$`,pick(def,spec,term)));
   }
   lines.push(obs(def,spec));if(i===0)lines.push('\\midrule');
  }
  table(`asif_model_${model}_${def}.tex`,lines);
 }
 table(`asif_model_1b_${def}.tex`,[
  pair('$T^S\\!\\times(S+B)$',pick(def,'Both_targets','d_so2')),
  '\\addlinespace[3pt]',pair('$T^C\\!\\times(C+B)$',pick(def,'Both_targets','d_cod')),
  '\\midrule',obs(def,'Both_targets')]);
 const pooled=[];
 for(const [i,arm] of ['SO2','COD'].entries()){
  const term=arm==='SO2'?'d_so2':'d_cod';
  pooled.push(panel(`Panel ${i?'B':'A'}: ${arm==='SO2'?'SO$_2$':'COD'}`));
  pooled.push(pair('1a: One target',pick(def,arm+'_only',term)));
  pooled.push(pair('1b: Both targets',pick(def,'Both_targets',term)));
  if(!i)pooled.push('\\midrule');
 }
 table(`asif_pooled_${def}.tex`,pooled,['Model',...headings.slice(1)]);
 for(const arm of ['SO2','COD']){
  const group=arm==='SO2'?'S':'C',other=arm==='SO2'?'C':'S',term=arm==='SO2'?'d_so2':'d_cod';
  const specs=[arm+'_only',arm+'_drop_'+other,arm+'_exclusive',arm+'_exclusive_joint'];
  const labels=[`1a: $${group}+B$ vs. $${other}+N$`,`2: $${group}+B$ vs. $N$`,`3a: $${group}$ vs. $N$`,`3b: $${group}$ vs. $N$`];
  table(`asif_ladder_${def}_${arm}.tex`,specs.map((s,i)=>pair(labels[i],pick(def,s,term))),['Model / comparison',...headings.slice(1)]);
 }
 for(const type of ['Six','Four']){
  table(`asif_${type}_${def}.tex`,(type==='Six'?terms:four).map(term=>pair(tl(term),outcomes.map(outcome=>one(staticRows,{dataset:'ASIF',model_type:type,definition:def,outcome,term})))));
  // CESD confidence intervals likewise occupy a separate row below coefficients.
  const file=`cesd_${type}_${def}.tex`;
  let tex=fs.readFileSync(old+'/'+file,'utf8');
  tex=tex.split('\n').flatMap(line=>{
   if(!line.includes('\\shortstack'))return[line];
   const cells=line.replace(/ \\\\$/,'').split(' & '),top=[cells[0]],bottom=[''];
   for(const cell of cells.slice(1)){
    const m=cell.match(/^\\shortstack\{(.+)\\\\\{\}(\[.+\])\}$/);assert(m,cell);top.push(m[1]);bottom.push(m[2]);
   }
   return[rr(top),rr(bottom)];
  }).join('\n');
  fs.writeFileSync(dir+'/'+file,tex);
 }
}
for(const [f,h] of Object.entries(protectedHashes))assert.equal(hash(f),h,`Protected file changed: ${f}`);
const outputs=fs.readdirSync(dir).filter(f=>f.endsWith('.tex')||f.endsWith('.dat'));
const text=outputs.filter(f=>f.endsWith('.tex')).map(f=>fs.readFileSync(dir+'/'+f,'utf8')).join('\n');
// Old ladder cells used five decimals. Their replacements are audited above at
// the new common precision, so do not retain obsolete display-string contracts.
const currentCoefficients=coefficients.filter((c,i)=>i>=inherited.coefficients.length||text.includes(c.display+(c.stars?`\\sym{${c.stars}}`:'')));
fs.writeFileSync(dir+'/manifest.json',JSON.stringify({sources,protectedHashes,coefficients:currentCoefficients,rowsAudit,outputs,stars:inherited.stars,note:'v3 layout revision only. All estimates, samples, raw p-values and Holm families preserved. No regressions rerun.'},null,2));
console.log(JSON.stringify({outputs:outputs.length,coefficient_displays:currentCoefficients.length,aligned_regression_rows:rowsAudit.length,protected_files:Object.keys(protectedHashes).length}));
