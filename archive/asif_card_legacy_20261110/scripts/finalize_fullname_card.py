"""Adopt the verified name/date ASIF–CARD pair; preserve old pointer bytes."""
from pathlib import Path
import hashlib,json
from asif_panel_final_build import require,sha
from finalize_guarded_release import adopt_navigation,replace_with_retry,recover_publication_receipt
from seal_fullname_card import OUT,read,stamp,physical_path
from asif_fullname_export import publish as publish_panel

def navigation_texts(pair,summary):
    analysis=pair['paired_analysis'];full=pair['paired_full'];guide=f'D:/my-project/{OUT.as_posix()}/README.md'
    spec=read('output/asif_fullname_code_only_20261110/export_spec.json')
    return [f'''Current ASIF analysis — scoped exact full-name continuations, 2026-11-10
D:/my-project/{analysis}

3,954,113 observations; {spec['analysis_histories']:,} histories; 248 variables.
Selection: duplicate_review == 0 only. All original business bytes unchanged.
Full source: D:/my-project/{full}
Years: 1998–2009, 2011–2013; no 2010 file. Key: kl_firm_id year.
Prior name/date IDs: pre_fullname_kl_firm_id. Continuity flags are reference only.
Paired CARD: D:/my-project/{OUT.as_posix()}/firm_registry_links.dta
Guide: {guide}
Earlier datasets/results preserved. Exit regressions have not been rerun.
''',f'''Current ASIF–CARD linkage — fresh exact-full-name-history rematch, 2026-11-10
D:/my-project/{OUT.as_posix()}/firm_registry_links.dta

PAIR ONLY WITH: D:/my-project/{analysis}
Histories: {summary['matched_firms']:,} matched; {summary['ambiguous_firms']:,} ambiguous; {summary['unmatched_firms']:,} unmatched.
Observations: {summary['matched_observations']:,} matched; {summary['ambiguous_observations']:,} ambiguous; {summary['unmatched_observations']:,} unmatched.
Registry dictionary/payloads unchanged: 908929 entities / 920945 supplier IDs.
Complete-source year sharing and protected code claims retained.
Guide: {guide}
Earlier releases and exit results preserved; no regression rerun.
''',f'''* Current paired exact-full-name KL analysis, verified 2026-11-10.
version 16
clear all
set more off
use "D:/my-project/{analysis}", clear
assert _N==3954113 & duplicate_review==0
isid kl_firm_id year
egen byte __nd_tag=tag(kl_firm_id)
count if __nd_tag
assert r(N)=={spec['analysis_histories']}
drop __nd_tag
xtset kl_firm_id year
* Prior identities and continuity/review flags do not add sample exclusions.
* Pair only with output/asif_card_fullname_20261110/firm_registry_links.dta.
''']

def adopt_with_postchecks(targets,texts,backups,receipts,payload,postcheck):
    """Keep original pointers recoverable through every post-adoption assertion."""
    try:
        adopt_navigation(targets,texts,backups,receipts,payload)
        postcheck()
    except BaseException:
        # Withdraw generated success receipts, preserving their exact failed-run
        # contents as diagnostics, then restore all three original pointer bytes.
        errors=[]
        for p in receipts:
            try:
                if p.exists():
                    withdrawn=p.with_name(p.name+'.withdrawn.'+sha(p)[:16])
                    if withdrawn.exists():require(withdrawn.read_bytes()==p.read_bytes(),
                        'Conflicting withdrawn receipt')
                    replace_with_retry(p,withdrawn)
            except BaseException as error:errors.append(error)
        for p in targets:
            try:
                if not p.exists() or p.read_bytes()!=backups[p]:
                    pending=p.with_name(p.name+'.postcheck_rollback.pending')
                    pending.write_bytes(backups[p]);replace_with_retry(pending,p)
            except BaseException as error:errors.append(error)
        require(not errors,'Postcheck rollback failed: '+repr(errors))
        require(all(p.read_bytes()==backups[p] for p in targets),'Postcheck pointer restoration failed')
        require(all(not p.exists() for p in receipts),'Postcheck left a live success receipt')
        raise

def main():
    require(not(OUT/'adopted.json').exists(),'Pair already adopted')
    gates=read(OUT/'delivery_verified.json');require(gates['passed'],'Release gates failed')
    for p,h in gates['artifact_sha256'].items():require(sha(p)==h,'Verified artifact changed: '+p)
    pair=read(OUT/'pairing.json');summary=read(OUT/'summary.json')
    for obj in pair['files']:require(stamp(physical_path(obj))==obj['stamp'],'ASIF file changed')
    targets=[Path(p) for p in pair['navigation']]
    backups={p:Path(pair['navigation'][str(p)]['backup']).read_bytes() for p in targets}
    for p in targets:require(p.read_bytes()==backups[p],'Navigation changed since matching began')
    # Publication is retry-safe for staged/mixed/final files. Dated data may exist
    # after a later pointer rollback; the prior current pair remains recoverable.
    panel_root=Path('output/asif_fullname_code_only_20261110')
    recover_publication_receipt(panel_root,read(panel_root/'export_verified.json'))
    publish_panel()
    texts=navigation_texts(pair,summary)
    require([p.name for p in targets]==['MAIN_ANALYSIS_DATA.txt','CURRENT_ASIF_CARD_LINKAGE.txt',
        'use_analysis_panel.do'],'Unexpected navigation order')
    payload=dict(passed=True,paired_adoption=True,analysis=pair['paired_analysis'],
        card_root=OUT.as_posix(),delivery_sha256=sha(OUT/'delivery_verified.json'),
        current_sha256={str(p):hashlib.sha256(t.encode('utf-8')).hexdigest() for p,t in zip(targets,texts)},
        previous_navigation=pair['navigation'],regressions_rerun=False)
    def postcheck():
        for p,h in payload['current_sha256'].items():require(sha(p)==h,'Adopted pointer readback failed')
        for obj in pair['files']:require(stamp(obj['path'])==obj['stamp'],'ASIF changed during publication')
    adopt_with_postchecks(targets,texts,backups,
        [OUT/'adopted.json',OUT/'navigation_verified.json'],payload,postcheck)
    print('New ASIF and CARD navigation adopted together; prior pair and results preserved.')

if __name__=='__main__':main()
