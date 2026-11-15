"""Bounded safety tests; never execute the matching pipeline or real moves."""
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch
import importlib.util,json,subprocess,sys
BASE=Path(__file__).resolve().parents[1];sys.path.insert(0,str(BASE))
from common.paths import ROOT,config
from common.stata import require,sha
import common.paths as paths
import driver

def main():
    c=config();report=ROOT/c['report']
    core=(BASE/'stage2_card/engine.R').read_text(encoding='utf-8')
    section=core.split('# BEGIN UNCHANGED ACCEPTED CORE\n',1)[1].split('# END UNCHANGED ACCEPTED CORE',1)[0]
    evidence=json.loads((report/'source_equivalence.json').read_text(encoding='utf-8'))
    import hashlib
    require(hashlib.sha256(section.encode()).hexdigest()==evidence['extracted_core_sha256'],
            'Extracted matching core changed')
    sources=json.loads((BASE/'stage1_asif/sources.json').read_text(encoding='utf-8'))
    for original,item in sources.items():
        require(sha(ROOT/item['path'])==item['sha256'],'Stage 1 packaged source changed')
        require(sha(paths.resolve(original))==item['sha256'],'Stage 1 source copy differs from provenance')
    for mode in ['stage1','stage2','all']:
        r=subprocess.run([sys.executable,str(BASE/'driver.py'),mode],cwd=ROOT,capture_output=True)
        require(r.returncode!=0 and b'requires separate approval' in r.stderr,
            'Master executed expensive mode without approval')
    for value in ['Data','output/asif_card_fullname_20261110','../outside']:
        try:driver.protected_run_path(value)
        except RuntimeError:pass
        else:raise RuntimeError('Unsafe reproduction path accepted')
    with TemporaryDirectory(prefix='path_fixture_',dir=report) as temp:
        d=Path(temp);require(d.resolve().is_relative_to(report.resolve()),'Fixture escaped workspace')
        (d/'original.txt').write_bytes(b'old');(d/'moved.txt').write_bytes(b'old')
        cfg={'path_map':{'original.txt':'moved.txt'}}
        with patch.object(paths,'ROOT',d),patch.object(paths,'config',return_value=cfg):
            require(paths.resolve('original.txt')==d/'moved.txt','Moved path not preferred')
            require(paths.resolve(str(d/'original.txt'))==d/'moved.txt','Absolute path differs')
            (d/'moved.txt').unlink()
            require(paths.resolve('original.txt')==d/'original.txt','Prearchive path unavailable')
            try:paths.resolve('../outside')
            except (FileNotFoundError,RuntimeError):pass
            else:raise RuntimeError('Unknown escaped path accepted')
            cfg['path_map']['original.txt']='../outside'
            try:paths.resolve('original.txt')
            except RuntimeError:pass
            else:raise RuntimeError('Escaped mapped path accepted')
    spec=importlib.util.spec_from_file_location('cleanup_organizer',BASE/'organize.py')
    org=importlib.util.module_from_spec(spec);spec.loader.exec_module(org)
    for case in ['receipt_failure','changed_second_source']:
      with TemporaryDirectory(prefix='archive_fixture_',dir=report) as temp:
        d=Path(temp);require(d.resolve().is_relative_to(report.resolve()),'Fixture escaped workspace')
        rpt=d/'quality_reports/run';rpt.mkdir(parents=True)
        cfgpath=d/'config/reference.json';cfgpath.parent.mkdir()
        inputs=[]
        for name in ['one.txt','企业资料.json']:
          p=d/name;p.write_bytes('original 内容'.encode('utf-8'));st=p.stat()
          inputs.append(dict(original=name,destination='archive/'+name,size=st.st_size,
            mtime_ns=st.st_mtime_ns,inode=st.st_ino,sha256=sha(p)))
        cfg={'final_full':'Data/final_full.dta','final_analysis':'Data/final_analysis.dta','raw':[]}
        org.write(cfgpath,cfg);org.write(rpt/'inventory.json',{'items':inputs})
        org.write(rpt/'prearchive_verified.json',dict(passed=True,
          inventory_sha256=sha(rpt/'inventory.json'),config_sha256=sha(cfgpath)))
        review=d/'quality_reports/2026-11-10_ASIF_CARD_cleanup_review.md'
        review.write_bytes(('**Score:** 95/100\nOpen Critical/High/Medium: 0\n'+
          '\n'.join([sha(cfgpath),sha(rpt/'inventory.json'),sha(org.__file__)])).encode())
        original_write=org.write
        def failing_write(path,value):
          original_write(path,value)
          if path.name=='archive_verified.json':raise RuntimeError('Injected receipt failure after promotion')
        if case=='changed_second_source':(d/inputs[1]['original']).write_bytes(b'changed')
        with patch.object(org,'ROOT',d),patch.object(org,'REPORT',rpt),patch.object(org,'CONFIG',cfgpath):
          with patch.object(org,'write',failing_write if case=='receipt_failure' else original_write):
            try:org.archive()
            except RuntimeError:pass
            else:raise RuntimeError('Archive failure injection did not fail')
          require((d/'one.txt').read_bytes()=='original 内容'.encode('utf-8'),'Partial archive not rolled back')
          require(not (rpt/'archive_verified.json').exists(),'False archive success receipt remained')
          if case=='receipt_failure':
            require((d/'企业资料.json').is_file(),'Second source not rolled back')
            with patch.object(org,'write',failing_write):
              try:org.archive()
              except RuntimeError:pass
              else:raise RuntimeError('Repeated archive failure did not fail')
            require((d/'one.txt').is_file() and (d/'企业资料.json').is_file(),
              'Repeated receipt failure bypassed rollback')
            require(not (rpt/'archive_verified.json').exists(),'Repeated failure left success')
            require(len(list(rpt.glob('archive_verified.json.withdrawn.*')))==2,
              'Repeated failure diagnostics were not preserved')
            org.archive()
            require((d/'archive/企业资料.json').is_file(),'Chinese-path archive retry failed')
    # Inventory must exclude every original raw input and both accepted ASIF files.
    inv=json.loads((report/'inventory.json').read_text(encoding='utf-8'))
    protected={x['path'] for x in c['raw']}|{c['final_full'],c['final_analysis']}
    require(not protected.intersection(x['original'] for x in inv['items']),'Protected file in archive inventory')
    for item in inv['items']:
        require((ROOT/item['destination']).resolve().is_relative_to(ROOT),'Archive target escaped project')
    result=dict(passed=True,matching_core_identical=True,execution_guards=3,
        unsafe_run_paths_rejected=3,path_resolution_passed=True,protected_inputs_excluded=True,
        archive_rollback_cases=2,chinese_paths_passed=True,
        unchanged_stage1_source_files=len(sources),full_matching_executed=False)
    (report/'fixtures_python.json').write_bytes((json.dumps(result,indent=2)+'\n').encode())
    print('Bounded master, path and unchanged-core fixtures PASSED.')

if __name__=='__main__':main()
