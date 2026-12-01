// Aggregate-only presentation export. No regressions and no old-output writes.
import fs from 'node:fs';
import crypto from 'node:crypto';
import assert from 'node:assert/strict';
const out='Slides/generated/joint_targets_v2';
fs.mkdirSync(out,{recursive:true});
const sources={}, coefficients=[], outputs=[];
const hash=f=>crypto.createHash('sha256').update(fs.readFileSync(f)).digest('hex');
const existingDeliveries = ['Slides/separating_so2_cod.pdf', 'Slides/separating_so2_cod_source.zip'].filter(file => fs.existsSync(file));
const protectedFiles=['Slides/separating_so2_cod.tex',...existingDeliveries,...fs.readdirSync('Slides/generated/joint_targets').map(f=>'Slides/generated/joint_targets/'+f)];
const protectedHashes=Object.fromEntries(protectedFiles.map(f=>[f,hash(f)]));
function csv(f){sources[f]=hash(f);const t=fs.readFileSync(f,'utf8').replace(/^\uFEFF/,'');let rows=[],r=[],v='',q=false;for(let i=0;i<t.length;i++){let c=t[i];if(c==='"'){if(q&&t[i+1]==='"'){v+='"';i++;}else q=!q;}else if(c===','&&!q){r.push(v);v='';}else if(c==='\n'&&!q){r.push(v.replace(/\r$/,''));if(r.some(Boolean))rows.push(r);r=[];v='';}else v+=c;}if(v||r.length){r.push(v.replace(/\r$/,''));rows.push(r);}const h=rows.shift();assert(!q);return rows.map(r=>{assert.equal(r.length,h.length,f);return Object.fromEntries(h.map((k,i)=>[k,r[i]]));});}
const one=(a,k)=>{const r=a.filter(r=>Object.entries(k).every(([k,v])=>r[k]===v));assert.equal(r.length,1,JSON.stringify(k));return r[0];};
const num=(x,d=3)=>{assert(Number.isFinite(+x));return (+x).toFixed(d).replace(/^-0\.000$/,'0.000');};
const p=x=>+x<.001?'$<0.001$':num(x);
const stars=x=>+x<.01?'***':+x<.05?'**':+x<.10?'*':'';
function coef(r,d=4,field='estimate',pfield='p_value'){const s=stars(r[pfield]);const val=num(r[field],d);coefficients.push({model:r.model_id??r.specification,definition:r.definition,outcome:r.outcome,term:r.term,field,estimate:+r[field],p:+r[pfield],stars:s,display:val});return val+(s?`\\sym{${s}}`:'');}
const stack=(r,d=4)=>`\\shortstack{${coef(r,d)}\\\\(${num(r.std_error,d)})}`;
function write(f,t){fs.writeFileSync(out+'/'+f,t+'\n');outputs.push(f);}
function table(f,h,rows,align){write(f,`% Aggregate evidence: ${Object.keys(sources).join('; ')}\n% Stars use exact raw p-values, not rounded values or Holm values.\n\\begin{tabular}{${align??'l'+'r'.repeat(h.length-1)}}\n\\toprule\n${h.join(' & ')} \\\\\n\\midrule\n${rows.map(r=>r.join(' & ')+' \\\\').join('\n')}\n\\bottomrule\n\\end{tabular}`);}
const st=csv('output/four_term_comparison/tables/static_coefficients.csv');
const pre=csv('output/four_term_comparison/tables/pretrends.csv');
const rest=csv('output/four_term_comparison/tables/restriction.csv');
const broad=csv('output/stable_firm_benchmarks/tables/single_vs_joint.csv');
const ladder=csv('output/industry_ladder_joint/tables/ladder_comparison.csv');
const wald=csv('output/industry_ladder_joint/tables/wald_tests.csv');
const cesd=csv('output/cesd_zero_missing_steps/tables/coefficients.csv');
const outcomes=['lnemp','lnoutput','lnsales','rprofit','rva'];
const ol={lnemp:'Log employment',lnoutput:'Log output',lnsales:'Log sales',rprofit:'Profit',rva:'Value added',cod_tons:'COD',so2_tons:'SO$_2$'};
const terms=['so2_S','so2_C','so2_B','cod_S','cod_C','cod_B'],four=['so2_S','so2_B','cod_C','cod_B'];
const tl=Object.fromEntries(terms.map(t=>[t,`$T^{${t.startsWith('so2')?'S':'C'}}\\!\\times ${t.slice(-1)}$`]));
const modelLabel={Six:'4',Four:'4R'};
for(const definition of ['I1','I3']){
 for(const model_type of ['Six','Four']){
  table(`asif_${model_type}_${definition}.tex`,['Target $\\times$ group','Log emp.','Log output','Log sales','Profit','VA'],(model_type==='Six'?terms:four).map(term=>[tl[term],...outcomes.map(outcome=>stack(one(st,{dataset:'ASIF',model_type,definition,outcome,term}),outcome.startsWith('ln')?4:1))]));
  table(`cesd_${model_type}_${definition}.tex`,['Target $\\times$ group','COD differential (\\%)','SO$_2$ differential (\\%)'],(model_type==='Six'?terms:four).map(term=>[tl[term],...['cod_tons','so2_tons'].map(outcome=>{const r=one(st,{dataset:'CESD',model_type,definition,outcome,term});return `\\shortstack{${coef(r,2,'pct_change')}\\\\{}[${num(100*Math.expm1(+r.conf_low),1)}, ${num(100*Math.expm1(+r.conf_high),1)}]}`;})]));
 }
 for(const term of ['d_so2','d_cod'])table(`asif_broad_${definition}_${term}.tex`,['Outcome','1a coefficient (SE)','1b coefficient (SE)'],outcomes.map(outcome=>{const r=one(broad,{definition,outcome,term}),d=outcome.startsWith('ln')?4:1;return[ol[outcome],...['single','joint'].map(s=>`\\shortstack{${coef(r,d,s+'_estimate',s+'_p')}\\\\(${num(r[s+'_se'],d)})}`)];}));
 for(const arm of ['SO2','COD'])table(`asif_ladder_${definition}_${arm}.tex`,['Model','Industry comparison','Log-sales coefficient','Raw $p$'],['1','2','3','4'].map((stage,i)=>{const r=one(ladder,{definition,arm,outcome:'lnsales',stage});return[['1a','2','3a','3b'][i],(arm==='SO2'?['$S+B$ vs. $C+N$','$S+B$ vs. $N$','$S$ vs. $N$','$S$ vs. $N$, both targets']:['$C+B$ vs. $S+N$','$C+B$ vs. $N$','$C$ vs. $N$','$C$ vs. $N$, both targets'])[i],coef(r,5),p(r.p_value)];}),'llrr');
 table(`asif_cross_${definition}.tex`,['Outcome','Coefficient','SE','Raw $p$','Holm $p$'],['lnoutput','lnsales'].map(outcome=>{const r=one(st,{dataset:'ASIF',definition,outcome,model_type:'Six',term:'so2_C'});return[ol[outcome],coef(r),num(r.std_error,4),p(r.p_value),p(r.p_holm)];}));
 table(`asif_profit_${definition}.tex`,['Model','Group','COD coefficient','SE','Raw $p$','Holm $p$'],['Six','Four'].flatMap(model_type=>['cod_C','cod_B'].map(term=>{const r=one(st,{dataset:'ASIF',definition,outcome:'rprofit',model_type,term});return[modelLabel[model_type],term.slice(-1),coef(r,1),num(r.std_error,1),p(r.p_value),p(r.p_holm)];})));
 table(`pooled_wald_${definition}.tex`,['Outcome','4 versus 1b: joint restriction $p$'],outcomes.map(outcome=>[ol[outcome],p(one(wald,{definition,outcome,test:'broad_two_term_restrictions'}).p_value)]));
 for(const dataset of ['ASIF','CESD']){
  const oo=dataset==='ASIF'?outcomes:['cod_tons','so2_tons'];
  table(`pre_${dataset}_${definition}.tex`,['Outcome','4 raw $p$','4 Holm $p$','4R raw $p$','4R Holm $p$'],oo.map(outcome=>[ol[outcome],...['Six_all_24','Four_all_16'].flatMap(test=>{const r=one(pre,{dataset,definition,outcome,test});return[p(r.p_value),p(r.p_holm)];})]));
  table(`rest_${dataset}_${definition}.tex`,['Outcome','Static raw','Static Holm','Dynamic raw','Dynamic Holm'],oo.map(outcome=>[ol[outcome],...['Static_cross_zero','Dynamic_cross_zero'].flatMap(test=>{const r=one(rest,{dataset,definition,outcome,test});return[p(r.p_value),p(r.p_holm)];})]));
 }
 for(const arm of ['SO2','COD']){
  const own=arm==='SO2'?'so2':'cod', group=arm==='SO2'?'S':'C',other=arm==='SO2'?'C':'S',outcome=arm==='SO2'?'so2_tons':'cod_tons';
  table(`cesd_ladder_${definition}_${arm}.tex`,['Model','Industry comparison','Own-target differential (\\%)','Raw $p$'],[
    ['1a',`${arm}_broad`,`${own}_broad`,`$${group}+B$ vs. $${other}+N$`],
    ['1b','Both_broad',`${own}_broad`,'All groups, both targets'],
    ['2',`${arm}_drop_${other}`,`${own}_broad`,`$${group}+B$ vs. $N$`],
    ['3a',`${arm}_exclusive`,`${own}_${group}`,`$${group}$ vs. $N$`],
    ['3b',`${arm}_exclusive_joint`,`${own}_${group}`,`$${group}$ vs. $N$, both targets`]
  ].map(([m,specification,term,comparison])=>{const r=one(cesd,{definition,outcome,specification,term,dynamic:'FALSE'});return[m,comparison,coef(r,2,'pct_change'),p(r.p_value)];}),'llrr');
 }
 table(`cesd_cross_${definition}.tex`,['Outcome','Sample / model','Cross term','Differential (\\%)','Raw $p$'],[['cod_tons','SO2_exclusive_joint','cod_S','$S+N$, 3b'],['so2_tons','COD_exclusive_joint','so2_C','$C+N$, 3b']].map(([outcome,specification,term,sample])=>{const r=one(cesd,{definition,outcome,specification,term,dynamic:'FALSE'});return[ol[outcome],sample,tl[term],coef(r,2,'pct_change'),p(r.p_value)];}),'lllrr');
 const selected=st.filter(r=>r.dataset==='CESD'&&r.definition===definition&&r.model_type==='Four'&&r.family==='CESD_secondary'&&+r.p_holm<.05);
 table(`cesd_secondary_${definition}.tex`,['Outcome','Term','Coefficient','SE','Raw $p$','Holm $p$'],selected.map(r=>[r.outcome==='ln_cod'?'Log COD':'Log SO$_2$ intensity',tl[r.term],coef(r),num(r.std_error,4),p(r.p_value),p(r.p_holm)]),'llrrrr');
 const rr=one(cesd,{definition,outcome:'cod_tons',specification:'SO2_exclusive_joint',term:'cod_S',dynamic:'FALSE'});
 write(`worked_${definition}.tex`,`% Script 26 SO2_exclusive_joint, cod_tons, cod_S\n\\def\\workedcoef{${num(rr.estimate,5)}}\n\\def\\workedpct{${num(rr.pct_change,2)}}`);
}
// Copy only numeric chart inputs. The original directory is never mutated.
for(const f of fs.readdirSync('Slides/generated/joint_targets').filter(f=>f.endsWith('.dat')||f.endsWith('_axis.tex'))){fs.copyFileSync('Slides/generated/joint_targets/'+f,out+'/'+f);outputs.push(f);sources['Slides/generated/joint_targets/'+f]=hash('Slides/generated/joint_targets/'+f);}
for(const f of protectedFiles)assert.equal(hash(f),protectedHashes[f],`Old output changed: ${f}`);
fs.writeFileSync(out+'/manifest.json',JSON.stringify({sources,protectedHashes,coefficients,outputs,stars:'raw p: * < .10, ** < .05, *** < .01',note:'Original Holm families preserved, including both definitions. No regressions rerun.'},null,2));
console.log(`Wrote ${outputs.length} v2 inputs. Checked ${coefficients.length} coefficient displays. Old files unchanged.`);
