"""Validation-first matching master. Expensive matching requires an explicit flag."""
from pathlib import Path
import argparse,json,os,shutil,subprocess,sys
from datetime import datetime
from common.paths import ROOT,config,resolve
from common.stata import require,sha

def run(command,cwd=ROOT):
    print('Running '+str(command[1]),flush=True)
    subprocess.run([str(x) for x in command],cwd=cwd,check=True)

def steps():
    return json.loads((ROOT/'scripts/asif_card/stage1_asif/steps.json').read_text(encoding='utf-8'))

def protected_run_path(value):
    base=(ROOT/'output/asif_card_reproduction').resolve()
    target=(ROOT/value).resolve() if value else base/datetime.now().strftime('%Y%m%d_%H%M%S_%f')
    require(base.is_relative_to(ROOT) and target.is_relative_to(ROOT) and
        target.is_relative_to(base) and target!=base,'Run directory must be a new child of output/asif_card_reproduction')
    for name in (config()['card'],config()['stage1']):
        require(not target.is_relative_to((ROOT/name).resolve()),'Accepted release output is immutable')
    require(not target.exists(),'Run directory already exists')
    return target

def materialize(work,c):
    """Read-only input links; code/navigation copies; never link fresh output paths."""
    spec=steps();skip=tuple(x+'/' for x in spec['fresh_outputs']);excluded=set(spec['generated_data'])
    inventory=json.loads((ROOT/c['report']/'inventory.json').read_text(encoding='utf-8'))
    files={x['original']:resolve(x['original']) for x in inventory['items']}
    # Needed scientific code is shipped live, not dependent solely on an ignored
    # archive. Bytes/historical relative names remain exactly the accepted ones.
    sources=json.loads((ROOT/'scripts/asif_card/stage1_asif/sources.json').read_text(encoding='utf-8'))
    for original,item in sources.items():
        source=ROOT/item['path'];require(sha(source)==item['sha256'],'Packaged Stage 1 source changed')
        files[original]=source
    # Common helpers remain live because other research scripts use them.
    for p in (ROOT/'scripts').rglob('*'):
        if p.is_file() and 'asif_card' not in p.relative_to(ROOT/'scripts').parts:
            files.setdefault(p.relative_to(ROOT).as_posix(),p)
    for raw in c['raw']:files[raw['path']]=ROOT/raw['path']
    for path in ['Data/MAIN_ANALYSIS_DATA.txt','Data/CURRENT_ASIF_CARD_LINKAGE.txt',
                 'scripts/Stata/asif_analysis/use_analysis_panel.do']:
        files[path]=ROOT/path
    work.mkdir(parents=True)
    for original,p in files.items():
        if original in excluded or original.startswith(skip):continue
        if any(x in Path(original).parts for x in ['__pycache__','cpp_cache','orient_cpp_cache','orient_cache']):continue
        target=work/original;require(target.resolve().is_relative_to(work),'Materialization escaped run directory')
        target.parent.mkdir(parents=True,exist_ok=True)
        if original.startswith('scripts/') or p.stat().st_size < 2<<20:
            shutil.copy2(p,target)
        else:
            # Only frozen predecessor inputs are linked. All generated target
            # directories and final output names were excluded above.
            os.link(p,target)
    for command in spec['steps']:
        require((work/command[1]).is_file(),'Stage 1 producer missing: '+command[1])
    return work

def execute_stage1(target,rscript,c):
    work=materialize(target/'stage1_workspace',c);executions=[]
    for command in steps()['steps']:
        exe=sys.executable if command[0]=='python' else rscript
        script=work/command[1];digest=sha(script)
        run([exe,*command[1:]],cwd=work)
        require(sha(script)==digest,'Executed producer changed')
        executions.append(dict(command=command,code_sha256=digest))
        (target/'stage1_execution_progress.json').write_bytes(json.dumps(executions,indent=2).encode())
    for path,digest in c['dataset_sha256'].items():
        require(sha(work/path)==digest,'Stage 1 differs from accepted data: '+path)
    (target/'stage1_verified.json').write_bytes(json.dumps(dict(passed=True,
        scope='approved-checkpoint-reproduction',steps=executions,
        exact_accepted_data_sha256=c['dataset_sha256']),indent=2).encode())
    return work/'output/asif_fullname_code_only_20261110/panel_index.rds'

def main():
    p=argparse.ArgumentParser();p.add_argument('mode',choices=['validate','plan','stage1','stage2','all'])
    p.add_argument('--rscript',default='C:/Program Files/R/R-4.5.2/bin/x64/Rscript.exe')
    p.add_argument('--phase',choices=['before','after'],default='after')
    p.add_argument('--hash-data',action='store_true');p.add_argument('--execute-matching',action='store_true')
    p.add_argument('--run-directory');p.add_argument('--panel-index');a=p.parse_args();c=config()
    if a.mode=='plan':
        print(json.dumps(dict(stage1=steps(),stage2='One consolidated unchanged accepted CARD engine',
             execution_requires='separate approval and --execute-matching',full_matching_executed=False),indent=2))
        return
    if a.mode=='validate':
        run([a.rscript,ROOT/'scripts/asif_card/verify/relationships.R',ROOT,a.phase])
        cmd=[sys.executable,ROOT/'scripts/asif_card/verify/validate.py','--phase',a.phase]
        if a.hash_data:cmd.append('--hash-data')
        run(cmd);return
    require(a.execute_matching,'Matching requires separate approval and --execute-matching')
    target=protected_run_path(a.run_directory);target.mkdir(parents=True)
    index=Path(a.panel_index).resolve() if a.panel_index else ROOT/c['stage1']/'panel_index.rds'
    if a.mode in ('stage1','all'):index=execute_stage1(target,a.rscript,c)
    if a.mode in ('stage2','all'):
        old=os.environ.get('ASIF_CARD_EXECUTE_MATCHING');os.environ['ASIF_CARD_EXECUTE_MATCHING']='YES'
        try:run([a.rscript,ROOT/'scripts/asif_card/stage2_card/run.R',ROOT,index,target/'stage2'])
        finally:
            if old is None:os.environ.pop('ASIF_CARD_EXECUTE_MATCHING',None)
            else:os.environ['ASIF_CARD_EXECUTE_MATCHING']=old
    print('Reproduction results are isolated; production navigation is unchanged.')

if __name__=='__main__':main()
