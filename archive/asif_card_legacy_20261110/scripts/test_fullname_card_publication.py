"""Bounded pointer rollback/retry and real-native-log rejection fixtures."""
from pathlib import Path
from tempfile import TemporaryDirectory
import json
from finalize_fullname_card import adopt_navigation,navigation_texts,adopt_with_postchecks,recover_publication_receipt
from seal_fullname_card import OUT,check_native,PASS,check_byte_checker
from asif_panel_final_build import sha,require

def main():
    checker='scripts/verify_fullname_binary.py'
    check_byte_checker(dict(verification_code_sha256={str(Path(checker).resolve()):sha(checker)}))
    for bad in ({},dict(verification_code_sha256={}),
        dict(verification_code_sha256={checker:'stale'})):
        failed=False
        try:check_byte_checker(bad)
        except Exception:failed=True
        require(failed,'Missing/empty/stale binary checker accepted')
    for state in ('malformed_verified','malformed_bad_data','valid_inconsistent'):
        with TemporaryDirectory(prefix='receipt_fixture_',dir=OUT) as folder:
            root=Path(folder);require(root.resolve().is_relative_to(OUT.resolve()),'Fixture escaped workspace')
            finals=[root/'full.dta',root/'analysis.dta']
            for p in finals:p.write_bytes(b'verified complete data')
            verified=dict(passed=True,outputs=[dict(final=str(p),sha256=sha(p)) for p in finals])
            receipt=root/'published.json';receipt.write_bytes(b'{}' if state=='valid_inconsistent' else b'{')
            if state=='malformed_bad_data':finals[0].write_bytes(b'bad final')
            if state=='malformed_verified':
                recover_publication_receipt(root,verified)
                require(json.loads(receipt.read_text())==verified,'Malformed receipt not recovered')
                require(len(list(root.glob('published.malformed.*.json')))==1,'Malformed bytes not preserved')
                recover_publication_receipt(root,verified)
            else:
                before=receipt.read_bytes();failed=False
                try:recover_publication_receipt(root,verified)
                except Exception:failed=True
                require(failed and receipt.read_bytes()==before,'Unsafe malformed receipt recovery accepted')
    import asif_fullname_export as exporter
    for state in ('mixed','all_final','bad_final'):
        with TemporaryDirectory(prefix='dataset_fixture_',dir=OUT) as folder:
            root=Path(folder);require(root.resolve().is_relative_to(OUT.resolve()),'Fixture escaped workspace')
            targets=[root/'full.dta',root/'analysis.dta']
            partials=[root/'full.partial.dta',root/'analysis.partial.dta']
            for p in partials:p.write_bytes(b'verified small stage9 fixture')
            v=dict(passed=True,all_business_bytes_unchanged=True,
                outputs=[dict(sha256=sha(p)) for p in partials])
            (root/'export_verified.json').write_bytes(json.dumps(v).encode())
            (root/'independent_graph_verified.json').write_bytes(json.dumps(dict(passed=True,
                known_examples_passed=True,input_sha256={},
                code_sha256=sha('scripts/verify_fullname_graph.py'))).encode())
            partials[0].replace(targets[0])
            if state=='all_final':partials[1].replace(targets[1])
            if state=='bad_final':targets[0].write_bytes(b'bad existing final')
            original_out,original_load=exporter.OUT,exporter.load
            try:
                exporter.OUT=root;exporter.load=lambda:({},None,None,None,targets,partials)
                if state=='bad_final':
                    failed=False
                    try:exporter.publish()
                    except Exception:failed=True
                    require(failed and targets[0].read_bytes()==b'bad existing final',
                        'Unverified existing ASIF data accepted')
                else:
                    exporter.publish();exporter.publish()
                    require(all(p.exists() for p in targets),'Mixed/final publication retry failed')
            finally:exporter.OUT,exporter.load=original_out,original_load
    for fail in (1,2,3,'receipt1','receipt2'):
        with TemporaryDirectory(prefix='pointer_fixture_',dir=OUT) as folder:
            root=Path(folder);require(root.resolve().is_relative_to(OUT.resolve()),'Fixture escaped workspace')
            targets=[root/f'pointer{i}.txt' for i in range(3)]
            for p in targets:p.write_bytes(b'previous\r\n')
            backups={p:p.read_bytes() for p in targets};receipts=[root/'a.json',root/'b.json']
            texts=['new\nline2\n','new\r\nline2\r\n','中文\n']
            try:adopt_navigation(targets,texts,backups,receipts,{'passed':True},fail)
            except RuntimeError:pass
            else:raise AssertionError('Failure injection did not fail')
            require(all(p.read_bytes()==backups[p] for p in targets),'Rollback mismatch')
            require(all(not p.exists() for p in receipts),'Failed receipt remained published')
            adopt_navigation(targets,texts,backups,receipts,{'passed':True})
            require(all(p.read_bytes()==t.encode('utf-8') for p,t in zip(targets,texts)),'Retry mismatch')
    for case in ('post_adoption_stamp','post_adoption_readback'):
        with TemporaryDirectory(prefix='postcheck_fixture_',dir=OUT) as folder:
            root=Path(folder);require(root.resolve().is_relative_to(OUT.resolve()),'Fixture escaped workspace')
            targets=[root/f'pointer{i}.txt' for i in range(3)]
            for p in targets:p.write_bytes(b'previous\r\n')
            backups={p:p.read_bytes() for p in targets}
            receipts=[root/'a.json',root/'b.json'];texts=['new\n','new\r\n','中文\n']
            def postcheck():
                if case=='post_adoption_readback':targets[0].write_bytes(b'bad readback')
                raise RuntimeError('Injected '+case)
            try:adopt_with_postchecks(targets,texts,backups,receipts,{'passed':True},postcheck)
            except RuntimeError:pass
            else:raise AssertionError('Postcheck injection did not fail')
            require(all(p.read_bytes()==backups[p] for p in targets),'Outer rollback mismatch')
            require(all(not p.exists() for p in receipts),'Outer rollback left success marker')
            def okay():
                require(all(p.read_bytes()==t.encode('utf-8') for p,t in zip(targets,texts)),
                    'Postcheck retry mismatch')
            adopt_with_postchecks(targets,texts,backups,receipts,{'passed':True},okay)
            require(all(p.exists() for p in receipts),'Postcheck clean retry failed')
    sample=PASS+'\n closed on: 9 Nov 2026, 23:20:00\n'
    check_native(sample)
    for bad in ('. display "'+PASS+'"\n closed on: 9 Nov 2026, 23:20:00\n',PASS+'\n',sample+sample):
        failed=False
        try:check_native(bad)
        except Exception:failed=True
        require(failed,'Echo/incomplete/duplicate native success accepted')
    paths=['scripts/test_fullname_card_publication.py','scripts/finalize_fullname_card.py',
        'scripts/seal_fullname_card.py','scripts/finalize_guarded_release.py',
        'scripts/asif_fullname_export.py','scripts/verify_fullname_graph.py',checker]
    (OUT/'publication_fixtures_verified.json').write_bytes(json.dumps(dict(passed=True,
        pointer_failure_positions=5,post_adoption_failure_positions=2,native_cases=4,dataset_states=3,
        binary_checker_cases=4,receipt_recovery_cases=3,
        input_sha256={p:sha(p) for p in paths}),indent=2).encode())
    print('Paired rollback/retry, UTF8 and native-parser fixtures PASSED.')

if __name__=='__main__':main()
