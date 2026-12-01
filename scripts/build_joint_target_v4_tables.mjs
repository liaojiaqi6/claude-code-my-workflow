// v4 presentation evidence: CESD OLS and all-outcome Six/Four event paths.
import fs from 'node:fs';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
const out='Slides/generated/joint_targets_v4', old='Slides/generated/joint_targets_v3';
const raw=String.raw;
const hash=f=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
const inherited=JSON.parse(fs.readFileSync(old+'/manifest.json','utf8'));
const protectedHashes={...inherited.protectedHashes};
for(const f of [...fs.readdirSync('Slides').filter(f=>f.startsWith('separating_so2_cod_v3')).map(f=>'Slides/'+f),...fs.readdirSync(old).map(f=>old+'/'+f)])protectedHashes[f]=hash(f);
fs.mkdirSync(out,{recursive:true});
for(const f of inherited.outputs)fs.copyFileSync(old+'/'+f,out+'/'+f);
const sources={}, audit=[], chartAudit=[], created=[];
function csv(f){sources[f]=hash(f);const t=fs.readFileSync(f,'utf8').replace(/^\uFEFF/,'');let a=[],r=[],v='',q=false;for(let i=0;i<t.length;i++){const c=t[i];if(c==='"'){if(q&&t[i+1]==='"'){v+='"';i++;}else q=!q;}else if(c===','&&!q){r.push(v);v='';}else if(c==='\n'&&!q){r.push(v.replace(/\r$/,''));if(r.some(Boolean))a.push(r);r=[];v='';}else v+=c;}if(v||r.length){r.push(v.replace(/\r$/,''));a.push(r);}const h=a.shift();return a.map(r=>{assert.equal(r.length,h.length,f);return Object.fromEntries(h.map((k,i)=>[k,r[i]]));});}
const one=(a,k)=>{const r=a.filter(r=>Object.entries(k).every(([key,v])=>r[key]===v));assert.equal(r.length,1,JSON.stringify(k));return r[0];};
const n=(x,d=3)=>{assert(x!==''&&Number.isFinite(+x));return (+x).toFixed(d).replace(/^-0\.000$/,'0.000').replace(/^-0\.0000$/,'0.0000');};
const p=x=>+x<.001?'$<.001$':n(x,3);
const stars=p=>+p<.01?'***':+p<.05?'**':+p<.1?'*':'';
const rr=c=>c.join(' & ')+' \\\\';
function write(f,t){fs.writeFileSync(out+'/'+f,t+'\n');created.push(f);}
const co=csv('output/cesd_ols_presentation/tables/coefficients.csv');
const samples=csv('output/cesd_ols_presentation/tables/model_samples.csv');
const tests=csv('output/cesd_ols_presentation/tables/wald_tests.csv');
const outcomes=csv('output/cesd_ols_presentation/tables/outcome_definitions.csv');
const generation=csv('output/cesd_ols_presentation/tables/generation_audit.csv');
const asif=csv('output/four_term_comparison/tables/coefficients.csv').filter(r=>r.dataset==='ASIF');
const domains={
 emissions_intensity:{label:'Emissions and intensity',short:'Emissions / intensity',outcomes:['ln_cod','ln_so2','ln_cod_intensity','ln_so2_intensity'],headers:['Log COD','Log SO$_2$','Log COD int.','Log SO$_2$ int.']},
 generation_removal:{label:'Generation and removal',short:'Generation / removal',outcomes:['ln_cod_generated','ln_so2_generated','cod_removal_share','so2_removal_share'],headers:['Log COD gen.','Log SO$_2$ gen.','COD removal','SO$_2$ removal']},
 facilities:{label:'Treatment facilities',short:'Facilities',outcomes:['ww_facility','exhaust_facility'],headers:['Wastewater facility','Exhaust facility']}
};
const six=['so2_S','so2_C','so2_B','cod_S','cod_C','cod_B'],four=['so2_S','so2_B','cod_C','cod_B'];
const tl=t=>`$T^{${t.startsWith('so2')?'S':'C'}}\\!\\times ${t.slice(-1)}$`;
const scale=o=>+one(outcomes,{outcome:o}).display_scale;
function row(label,records){
 const values=records.map(r=>{const s=scale(r.outcome),digits=s===1?4:3,st=stars(r.p_value),display=n(+r.estimate*s,digits);audit.push({file:currentFile,definition:r.definition,outcome:r.outcome,specification:r.specification,term:r.term,estimate:+r.estimate,std_error:+r.std_error,p:+r.p_value,scale:s,display,se_display:n(+r.std_error*s,digits),stars:st});return display+(st?`\\sym{${st}}`:'');});
 return rr([label,...values])+'\n'+rr(['',...records.map(r=>`(${n(+r.std_error*scale(r.outcome),scale(r.outcome)===1?4:3)})`)]);
}
let currentFile='';
function table(file,header,body){write(file,`% Source: output/cesd_ols_presentation/tables/; exact values and scaling in manifest.json.\n\\begin{tabular}{l${'r'.repeat(header.length-1)}}\n\\toprule\n${rr(header)}\n\\midrule\n${body.join('\n')}\n\\bottomrule\n\\end{tabular}`);}
function get(def,spec,term,domain){return domains[domain].outcomes.map(outcome=>one(co,{definition:def,specification:spec,outcome,term,dynamic:'FALSE'}));}
function stats(def,spec,domain){return [rr(['Observations',...domains[domain].outcomes.map(outcome=>Number(one(samples,{definition:def,specification:spec,outcome}).nobs).toLocaleString('en-US'))]),rr(['Within $R^2$',...domains[domain].outcomes.map(outcome=>n(one(samples,{definition:def,specification:spec,outcome}).within_r2,4))])];}
function panel(t,domain){return raw`\multicolumn{${domains[domain].outcomes.length+1}}{l}{\textbf{${t}}} \\[1pt]`;}
for(const def of ['I1','I3']){
 for(const domain of Object.keys(domains)){
  const header=['Regressor',...domains[domain].headers];
  for(const m of ['1a','1b','2','3a','3b','4','4R']){
   currentFile=`cesd_ols_${def}_${m}_${domain}.tex`;const lines=[];
   if(m==='4'||m==='4R'){
    const spec=m==='4'?'Full_six':'Full_four';
    for(const t of m==='4'?six:four)lines.push(row(tl(t),get(def,spec,t,domain)));
    lines.push('\\midrule',...stats(def,spec,domain));
   } else if(m==='1b'){
    lines.push(row('$T^S\\!\\times(S+B)$',get(def,'Both_broad','so2_broad',domain)),row('$T^C\\!\\times(C+B)$',get(def,'Both_broad','cod_broad',domain)),'\\midrule',...stats(def,'Both_broad',domain));
   } else {
    for(const [i,arm] of ['SO2','COD'].entries()){
     const g=arm==='SO2'?'S':'C',other=arm==='SO2'?'C':'S',pref=arm==='SO2'?'so2':'cod';
     const spec=m==='1a'?arm+'_broad':m==='2'?arm+'_drop_'+other:arm+'_exclusive'+(m==='3b'?'_joint':'');
     const exposure=(m==='1a'||m==='2')?`(${g}+B)`:g;
     const sample=m==='1a'?'all groups':m==='2'?`$${g}+B+N$`:`$${g}+N$`;
     lines.push(panel(`Panel ${i?'B':'A'}: ${arm==='SO2'?'SO$_2$':'COD'} arm, ${sample}`,domain));
     for(const t of m==='3b'?[`so2_${g}`,`cod_${g}`]:[m==='1a'||m==='2'?pref+'_broad':pref+'_'+g])lines.push(row(`$T^{${t.startsWith('so2')?'S':'C'}}\\!\\times ${exposure}$`,get(def,spec,t,domain)));
     lines.push(...stats(def,spec,domain));if(!i)lines.push('\\midrule');
    }
   }
   table(currentFile,header,lines);
  }
  currentFile=`cesd_ols_${def}_pooled_${domain}.tex`;
  const pooled=[];
  for(const [i,arm] of ['SO2','COD'].entries()){
   const term=arm==='SO2'?'so2_broad':'cod_broad';
   pooled.push(panel(`Panel ${i?'B':'A'}: ${arm==='SO2'?'SO$_2$':'COD'}`,domain),row('1a: One target',get(def,arm+'_broad',term,domain)),row('1b: Both targets',get(def,'Both_broad',term,domain)));
   if(!i)pooled.push('\\midrule');
  }
  table(currentFile,['Model',...domains[domain].headers],pooled);
  for(const arm of ['SO2','COD']){
   currentFile=`cesd_ols_${def}_ladder_${arm}_${domain}.tex`;
   const g=arm==='SO2'?'S':'C',other=arm==='SO2'?'C':'S',pref=arm==='SO2'?'so2':'cod';
   const configs=[['1a',arm+'_broad',pref+'_broad',`$${g}+B$ vs. $${other}+N$`],['2',arm+'_drop_'+other,pref+'_broad',`$${g}+B$ vs. $N$`],['3a',arm+'_exclusive',pref+'_'+g,`$${g}$ vs. $N$`],['3b',arm+'_exclusive_joint',pref+'_'+g,`$${g}$ vs. $N$`]];
   table(currentFile,['Model / comparison',...domains[domain].headers],configs.map(([m,s,t,label])=>row(m+': '+label,get(def,s,t,domain))));
  }
 }
 const ol=o=>one(outcomes,{outcome:o}).label.replaceAll('SO2','SO$_2$');
 table(`cesd_ols_${def}_pre.tex`,['Outcome','4 raw','4 Holm','4 kept raw','4 kept Holm','4R raw','4R Holm'],outcomes.map(o=>rr([ol(o.outcome),...['Six_all_leads','Six_retained_leads','Four_all_leads'].flatMap(test=>{const r=one(tests,{definition:def,outcome:o.outcome,test});return[p(r.p_value),p(r.p_holm)];})])));
 table(`cesd_ols_${def}_restriction.tex`,['Outcome','Static raw','Static Holm','Dynamic raw','Dynamic Holm'],outcomes.map(o=>rr([ol(o.outcome),...['Static_cross_zero','Dynamic_cross_zero'].flatMap(test=>{const r=one(tests,{definition:def,outcome:o.outcome,test});return[p(r.p_value),p(r.p_holm)];})])));
 table(`cesd_ols_${def}_pooledtests.tex`,['Outcome','4 versus 1b raw $p$','Holm $p$'],outcomes.map(o=>{const r=one(tests,{definition:def,outcome:o.outcome,test:'Pooled_restrictions'});return rr([ol(o.outcome),p(r.p_value),p(r.p_holm)]);}));
 table(`cesd_ols_${def}_sample.tex`,['Outcome','Firm-years','Firms','Cities'],outcomes.map(o=>{const r=one(samples,{definition:def,outcome:o.outcome,specification:'Full_six'});return rr([ol(o.outcome),...['nobs','firms','cities'].map(k=>Number(r[k]).toLocaleString('en-US'))]);}));
 const significant=co.filter(r=>r.definition===def&&['Full_six','Full_four'].includes(r.specification)&&+r.p_holm<.05);
 write(`cesd_ols_${def}_summary.json`,JSON.stringify({significant,pre:tests.filter(r=>r.definition===def)},null,2));
}
// One page per outcome, definition and joint model. Axis limits match across
// definitions and fitted Six/Four versions for each target-group/outcome path.
const asifOutcomes=['lnemp','lnoutput','lnsales','rprofit','rva'];
const chartDefs=[];
for(const dataset of ['ASIF','CESD'])for(const outcome of dataset==='ASIF'?asifOutcomes:outcomes.map(o=>o.outcome)){
 const scaling=dataset==='ASIF'?1:scale(outcome);
 for(const path of six){
  const entries=(dataset==='ASIF'?asif:co).filter(r=>r.outcome===outcome&&r.dynamic==='TRUE'&&r.path===path);
  assert(entries.length>=(outcome==='rva'?12:16),`${dataset} ${outcome} ${path}`);
  const low=Math.min(0,...entries.map(r=>+r.conf_low*scaling)),high=Math.max(0,...entries.map(r=>+r.conf_high*scaling)),pad=Math.max((high-low)*.08,1e-5);
  write(`v4_axis_${dataset}_${outcome}_${path}.tex`,raw`\def\eventymin{${low-pad}}\def\eventymax{${high+pad}}`);
 }
 for(const def of ['I1','I3'])for(const type of ['Six','Four']){
  const spec=type==='Six'?'Full_event':'Four_event';
  for(const path of type==='Six'?six:four){
   const selected=(dataset==='ASIF'?asif:co).filter(r=>r.definition===def&&r.outcome===outcome&&r.dynamic==='TRUE'&&r.path===path&&(dataset==='ASIF'?r.model_type===type:r.specification===spec)).sort((a,b)=>+a.year-+b.year);
   assert.equal(selected.length,outcome==='rva'?6:8);
   const points=selected.map(r=>({year:+r.year,b:+r.estimate*scaling,low:(+r.estimate-+r.conf_low)*scaling,high:(+r.conf_high-+r.estimate)*scaling}));
   assert(!points.some(p=>p.year===2005));points.push({year:2005,b:0,low:0,high:0});points.sort((a,b)=>a.year-b.year);
   const file=`v4_event_${dataset}_${def}_${type}_${outcome}_${path}.dat`;
   write(file,'year b low high\n'+points.map(p=>`${p.year} ${p.b} ${p.low} ${p.high}`).join('\n'));
   chartAudit.push({file,dataset,definition:def,model_type:type,outcome,path,scale:scaling,points});
  }
  chartDefs.push({dataset,outcome,definition:def,model_type:type,paths:type==='Six'?six:four});
 }
}
const summary={outcomes,domains,generation,chartDefs};
write('v4_design.json',JSON.stringify(summary,null,2));
for(const [f,h] of Object.entries(protectedHashes))assert.equal(hash(f),h,f);
fs.writeFileSync(out+'/manifest.json',JSON.stringify({sources,protectedHashes,audit,chartAudit,chartDefs,created,inheritedManifest:old+'/manifest.json',note:'OLS v4; shares/facilities scaled to percentage points only for display. 2005 event values normalized to zero.'},null,2));
console.log(JSON.stringify({regression_cells:audit.length,event_paths:chartAudit.length,event_pages:chartDefs.length}));
