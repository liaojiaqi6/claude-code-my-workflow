"""Compare a candidate transcription to independent local OCR of Appendix B.

OCR is evidence for review, not an automatic authority. Unmatched pairs and
unrecognized code-column rows are written explicitly for visual adjudication.
"""
from pathlib import Path
import csv
import json
import re

root = Path(__file__).resolve().parents[1] / 'Data/reference/industry_2002'
out = root / 'validation'
out.mkdir(exist_ok=True)

def read_column(page, view):
    data = json.loads((root / 'ocr' / f'page_{page:03d}_v2_{view}.json').read_text('utf-8-sig'))
    words = sorted((w for w in data['words'] if 400 < w['y'] < 2760),
                   key=lambda w: (w['y'], w['x']))
    rows = []
    for word in words:
        if rows and abs(rows[-1]['y'] - word['y']) < 15:
            rows[-1]['words'].append(word)
        else:
            rows.append(dict(y=word['y'], words=[word]))
    for row in rows:
        row['text'] = ''.join(w['text'] for w in sorted(row['words'], key=lambda w: w['x']))
        row['code'] = int(row['text']) if re.fullmatch(r'\d{2,4}', row['text']) else None
        del row['words']
    return rows

candidate = []
with (root / 'candidate_crosswalk_mirror.csv').open(encoding='utf-8-sig') as handle:
    for row in csv.DictReader(handle):
        if row['GB02'].isdigit() and row['GB94'].isdigit():
            if 1300 <= int(row['GB02']) < 4400 or 1300 <= int(row['GB94']) < 4400:
                candidate.append((int(row['GB94']), int(row['GB02'])))
candidate = sorted(set(candidate))
evidence, bad, page_rows = [], [], []
for page in range(59, 79):
    new = read_column(page, 'new')
    old = read_column(page, 'old')
    for row in new:
        page_rows.append(dict(page=page, column='new', **row))
    for row in old:
        page_rows.append(dict(page=page, column='old', **row))
        predecessors = [r for r in new if r['y'] <= row['y'] + 15]
        if not predecessors:
            bad.append(dict(page=page, old=row['text'], new='', y=row['y']))
            continue
        successor = predecessors[-1]
        if row['code'] is not None and successor['code'] is not None and \
                len(row['text']) == 4 and len(successor['text']) == 4:
            if row['y'] - successor['y'] < 210:
                evidence.append(dict(old_code=row['code'], new_code=successor['code'],
                                     page=page, y=row['y'], new_y=successor['y']))
        else:
            bad.append(dict(page=page, old=row['text'], new=successor['text'], y=row['y']))
pairset = {(r['old_code'], r['new_code']) for r in evidence}
missing = [dict(old_code=a, new_code=b) for a, b in candidate if (a, b) not in pairset]
extra = [r for r in evidence if (r['old_code'], r['new_code']) not in candidate
         and (1300 <= r['old_code'] < 4400 or 1300 <= r['new_code'] < 4400)]
for name, rows in [('ocr_pairs', evidence), ('candidate_unverified', missing),
                   ('ocr_disagreements', extra), ('unrecognized_rows', bad), ('page_rows', page_rows)]:
    with (out / f'{name}.json').open('w', encoding='utf-8') as handle:
        json.dump(rows, handle, ensure_ascii=False, indent=2)
    if rows:
        with (out / f'{name}.csv').open('w', newline='', encoding='utf-8-sig') as handle:
            writer = csv.DictWriter(handle, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)
print(dict(candidate_pairs=len(candidate), independently_read_pairs=len(pairset),
           candidate_unverified=len(missing), disagreements=len(extra), unrecognized=len(bad)))
print('Unverified:', missing)
print('Disagreements:', extra)
