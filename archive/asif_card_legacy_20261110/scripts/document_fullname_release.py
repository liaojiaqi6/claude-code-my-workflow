"""Document the exact-full-name ASIF continuation and fresh CARD paired release."""
from pathlib import Path
import json,sys
from asif_panel_final_build import require,sha
from seal_fullname_card import physical_path,stamp
P=Path('output/asif_fullname_code_only_20261110')
C=Path('output/asif_card_fullname_20261110')
def read(p):return json.loads(Path(p).read_text(encoding='utf-8'))
def append_once(path,marker,text):
    p=Path(path)
    if marker not in p.read_text(encoding='utf-8'):
        with p.open('ab') as f:f.write(('\n\n'+text.strip()+'\n').encode('utf-8'))

def main():
    panel=read(P/'summary.json');spec=read(P/'export_spec.json');card=read(C/'summary.json')
    examples=read(C/'delivery_examples.json')
    before=3505369/3954113*100;after=card['matched_observations']/3954113*100
    lines=['# Exact full-name continuations despite code changes, and fresh CARD matching','',
        'Task date: 2026-11-10. This release follows the user instruction for the 27,593 diagnosed code-only histories without final-stage overlapping years. Every original business value and source observation is preserved. No raw input, prior release or exit regression is overwritten.','',
        '## ASIF identity update','',
        f"- Target histories: 27,593. Joined through full-name agreement: {panel['target_histories_merged']:,}.",
        '- Remaining targets: 4,620 have no other retained history with an agreeing full name; 367 are held for complete-source year competition.',
        f"- Accepted merge groups: {panel['approved_groups']:,}; stage 9 forest edges: {panel['old_full_histories']-panel['new_full_histories']:,}.",
        f"- Analysis: `{spec['analysis']}` — 3,954,113 rows / {spec['analysis_histories']:,} histories / 248 variables.",
        f"- Full source: `{spec['full']}` — 3,977,347 rows / {spec['full_histories']:,} histories / 248 variables.",
        '- Previous analysis: 893,556 histories; previous full source: 908,761. Selection remains `duplicate_review == 0` only. Years: 1998–2009, 2011–2013; no 2010 file.', '',
        'Every positive bridge has at least one endpoint among the27,593 targets and exact complete-name agreement on retained historical source records. Standard NFKC/case/whitespace presentation normalization is applied; legal/group/branch words, bracket contents, dots and Chinese numerals are retained. Code changes, founding-date differences, phone/address/geography differences are not new vetoes in this user-authorized full-name pass.', '',
        'All same-name witnesses remain in the competition graph, including overlapping and guard-only pairs. Complete source-year sets include duplicate-excluded rows. Entire competing components are held; guard-only edges may veto a merge but never authorize an out-of-scope union. Initial unadopted screen/preparation is preserved in output/asif_fullname_code_only_initial_20261110; the corrected screen was rerun and new metadata rebuilt before any binary exports.', '',
        'All original undirected forest edges and stages1–8 remain unchanged. New stage9edges are exact source witnesses; canonical IDs remain the minimum original record ID. pre_fullname_kl_firm_id preserves the immediate preceding name/date ID. Older pre_name_date_kl_firm_id keeps its earlier guarded-release meaning. fn_merge_applied marks all members of accepted current groups, including unchanged roots; fn_build identifies this extension. Founding/code diagnostics and history counts are refreshed as metadata only. No flag adds a sample exclusion.', '',
        '## Fresh CARD results','',
        f"- Matched: {card['matched_firms']:,} histories / {card['matched_observations']:,} retained observations.",
        f"- Ambiguous: {card['ambiguous_firms']:,} / {card['ambiguous_observations']:,}.",
        f"- Unmatched: {card['unmatched_firms']:,} / {card['unmatched_observations']:,}.",
        f"- Matched-row coverage: {before:.4f}% → {after:.4f}%.",
        f"- Fixed-record gains: {card['matched_row_gains']:,}; losses: {card['matched_row_losses']:,}; net: {card['matched_row_gains']-card['matched_row_losses']:,}.",
        f"- Rows matched in both releases that change selected registry entity: {card['both_matched_endpoint_changed']:,}.", '',
        'The immediate comparison baseline is output/asif_card_name_date_20261109:735,691matched/37,204ambiguous/120,661unmatched histories; retained rows3,505,369/118,544/330,200. Compare record_id on the unchanged3,954,113-row universe; firm-history counts have different denominators after mergers.', '',
        'All CARD candidates/claims are rebuilt using every retained historical name/code; complete-source codes/years protect compatibility and ownership. Registry dictionary/selected payloads remain frozen at output/asif_card_missing_establishment_20261108:908,929entities/920,945supplierIDs. Global organization-code priority, same-record full-name/code refinement, municipality correction, full-name then cleaned name/location/province/name fallbacks, temporal reuse and competition safeguards remain exactly the preceding policy. No CARD entities are globally unioned merely because an ASIF history was joined.', '',
        'Some joined economic histories can still have multiple legal registry candidates; these remain ambiguous. Usable linkage identifies a registry endpoint, not a confirmed market exit. Shared registry entities require disjoint complete source years and compatible recorded-code sets. Later exit construction must check later presence across shared entities, handle gaps/missing2010 and reapply the existing mover/industry/geography restrictions without freezing.', '',
        '## Files','',
        f"Pair only `{spec['analysis']}` with `{C.as_posix()}/firm_registry_links.dta`. The firm file includes accepted, ambiguous and unmatched histories; firm_year_link_status.dta covers all retained record IDs. Merge m:1 by kl_firm_id or1:1 by record_id respectively; never attach another release’s links by numeric ID alone.", '',
        '- matched_firms.dta, ambiguous_firms.dta, unmatched_firms.dta: separate current outcomes.',
        '- ambiguous_incumbents.dta/unmatched_incumbents.dta: incumbent subsets (any retained2001–2005 observation).',
        '- ambiguous_candidates.dta: candidate-stage proposals with manual fields; proposed payloads are not accepted links.',
        '- lost_match_review.dta/lost_match_summary.dta: independently traced old accepted rows now held.',
        '- record_status_crosswalk.dta/observation_status_changes.dta: fixed-record comparison with immediate pre_fullname ID.',
        '- registry_shared_members.dta, registry_group_pair_checks.dta, registry_source_presence.dta: complete-source sharing evidence.',
        f"- `{P.as_posix()}/target_results.dta`: every targeted history, final continuation result and old/new IDs.",
        f"- `{P.as_posix()}/candidate_pairs.dta`, representative_witnesses.dta/full_name_support.dta, accepted_bridges.dta: complete source proof and scope decisions.",
        f"- `{P.as_posix()}/identity_crosswalk.dta`: all prior full histories and their new IDs, including unchanged histories.", '',
        '## Selected examples','']
    for e in examples:
        lines.append(f"- KL{e['kl_firm_id']}: {e['asif_name_raw_latest']} —{e['status']}; entity{e['entity_id']}, supplier{e['selected_newgcid']}; {e['final_reason']}.")
    lines+=['', '## Verification and reproduction','',
        'Independent Python replay rebuilds the entire raw-name/source-record/pair universe, all scoped and guard-only edges, complete competing groups, every source-ID mapping and forest stage. Original business bytes and sample flags have independent full-file readbacks. Native Stata opens both actual staged ASIF files, validates keys/history counts and every retained CARD row join. All evidence and CARD Stata files have full cell readbacks; unresolved cases are explicit. Policy and rollback/retry fixtures include a competitor spanning both proposed histories, guard-only no-union, substantive-name differences, source-year overlaps, protected claims, stale inputs and post-adoption validation failure.', '',
        'Run in a fresh isolated project copy, preserving old verified inputs:', '',
        '1. R:screen_fullname_code_only.R, test_fullname_code_only.R, apply_fullname_code_only.R.',
        '2. Python:asif_fullname_export.py build. R:export_fullname_evidence.R. Python:verify_fullname_graph.py, verify_fullname_binary.py.',
        '3. R:match_fullname_card.R, verify_fullname_card.R, verify_fullname_card_scope.R, export_fullname_card.R, export_fullname_card_loss.R, test_fullname_card.R, summarize_fullname_card_examples.R.',
        '4. Python:prepare_fullname_card_delivery.py. PowerShell:run_fullname_card_native.ps1. R:seal_fullname_card_gates.R.',
        '5. Python:test_fullname_card_publication.py, document_fullname_release.py guide. Complete bounded review, then seal_fullname_card.py and finalize_fullname_card.py.',
        '6. Python:document_fullname_release.py adopted. Source/evidence R scripts live under scripts/R; Python/PowerShell under scripts/.', '',
        'Native validation uses .partial.dta files whose complete SHA256 values and filesystem identities are bound to their final names. After all gates pass, dated datasets are promoted with exact-byte checks; pointers are adopted as a pair with original-byte backups and post-check rollback. The prior current pair stays recoverable if pointer adoption fails. Publication never overwrites a raw dataset or earlier dated release. Exit regressions remain historical output/exit_KL_20261105 and are not rerun here.']
    guide=('\n'.join(lines)+'\n').encode('utf-8')
    (C/'README.md').write_bytes(guide)
    (P/'README.md').write_bytes(guide)
    if len(sys.argv)>1 and sys.argv[1]=='adopted':
        a=read(C/'adopted.json');gate=read(C/'delivery_verified.json');pair=read(C/'pairing.json')
        for p,h in a['current_sha256'].items():require(sha(p)==h,'Adopted pointer changed')
        for obj in pair['files']:require(stamp(physical_path(obj))==obj['stamp'],'Published ASIF changed')
        marker='Current exact-full-name ASIF/CARD pair (2026-11-10)'
        section=f'''### {marker}

Current analysis `{spec['analysis']}`:3,954,113rows/{spec['analysis_histories']}histories/248vars;
full `{spec['full']}`:3,977,347/{spec['full_histories']}. Targets27,593;22,606joined,
4,620nootherfull-namehistory;367heldcompetition.15,483groups/17,359IDreductions.
All original business bytes, duplicate-only selection and old edges/stages retained.
Current CARD `{C.as_posix()}/firm_registry_links.dta`:matched{card['matched_firms']}/
{card['matched_observations']}rows;ambiguous{card['ambiguous_firms']}/{card['ambiguous_observations']};
unmatched{card['unmatched_firms']}/{card['unmatched_observations']}. Code/date/phone differences
do not veto this scoped ASIF full-name pass; complete source-year competition does.
The CARD policy/dictionary remain unchanged. pre_fullname_kl_firm_id is the immediate
oldID; pre_name_date retains its earlier meaning. Newfn flags are not sample exclusions.
Fixed-record gains{card['matched_row_gains']}/losses{card['matched_row_losses']}; previousnameDate
pair preserved. All independent/full-byte/native/cellreadback gates PASS; review
{gate['quality_score']}/100. Newpair adopted together with exact pointer-byte backups and rollback.
Guide in bothnewoutputfolders. No exit regressions; oldestimates still exit_KL_20261105.
Future exit work must use this pairedID release, shared-entity later presence and
existing mover/industry/geography restrictions. Earlier dated current sections are provenance.
'''
        for p in ['AGENTS.md','MEMORY.md','quality_reports/session_logs/2026-10-24_industry_2002_audit.md']:
            append_once(p,marker,section)
        agents=Path('AGENTS.md')
        agent_lines=agents.read_text(encoding='utf-8').splitlines()
        for i,line in enumerate(agent_lines):
            if line.startswith('| Current ASIF analysis base |'):
                agent_lines[i]=(f"| Current ASIF analysis base | `{spec['analysis']}` | Exact full-name continuations; verified paired release adopted | "
                    f"3,954,113 observations / {spec['analysis_histories']:,} histories / 248 variables; select only `duplicate_review == 0`. "
                    f"Full source: 3,977,347 rows / {spec['full_histories']:,} histories. Pair ONLY with `{C.as_posix()}`. "
                    "Prior releases/raw data preserved; exit regressions have not been rerun. |")
        agents.write_bytes(('\n'.join(agent_lines)+'\n').encode('utf-8'))
        append_once('MEMORY.md','[LEARN:full-name-competition-20261110]',
            '[LEARN:full-name-competition-20261110] Removing overlapping same-name pairs before constructing the competition graph can accept an unsafe partial chain → retain all relevant pairs in the guard graph, including overlapping/guard-only pairs; allow unions only through scoped approved edges. The corrected independent full-universe replay passed before publication.')
        plan=Path('quality_reports/plans/2026-11-10_fullname_code_only_merges.md')
        plan.write_bytes(plan.read_text(encoding='utf-8').replace('Status: in progress. Prior ASIF/CARD releases and all raw values/results preserved.',
            'Status: complete. New exact-full-name ASIF/CARD pair verified and adopted; prior releases/raw data/results preserved.').encode('utf-8'))
        (C/'documentation_verified.json').write_bytes(json.dumps(dict(passed=True,
            guide_sha256=sha(C/'README.md'),adopted_sha256=sha(C/'adopted.json'),
            delivery_sha256=sha(C/'delivery_verified.json')),indent=2).encode())
    print('Full-name paired-release documentation written.')

if __name__=='__main__':main()
