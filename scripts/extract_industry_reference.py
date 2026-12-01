"""Extract the official Beijing GB2002 code/name list without executing Office content."""
from pathlib import Path
import csv
import hashlib
import json
from docx import Document

root = Path(__file__).resolve().parents[1] / 'Data/reference/industry_2002'
source = root / 'gb4754_2002_beijing.docx'
document = Document(source)
records = []
for table_number, table in enumerate(document.tables, 1):
    # Each printed page has two independent vertical code/name blocks.
    for offset in (0, 4):
        for row_number, row in enumerate(table.rows, 1):
            cells = [cell.text.strip() for cell in row.cells]
            for index in (offset, offset + 1, offset + 2):
                code = cells[index]
                if code.isdigit() and len(code) in (2, 3, 4):
                    records.append(dict(code=code, level=len(code), name=cells[offset + 3],
                                        table=table_number, row=row_number))
# The Beijing transcription omits the leaf code beside middle class 132.
# Independently checked in Shanghai's official reproduction, first part, 1320.
records.append(dict(code='1320', level=4, name='饲料加工', table=0, row=0))
assert len({r['code'] for r in records}) == len(records), 'Duplicate codes in reference'
with (root / 'gb2002_official_codes.csv').open('w', newline='', encoding='utf-8-sig') as out:
    writer = csv.DictWriter(out, fieldnames=list(records[0]))
    writer.writeheader()
    writer.writerows(records)
counts = {str(level): sum(r['level'] == level for r in records) for level in (2, 3, 4)}
assert counts == {'2': 95, '3': 396, '4': 913}, counts
metadata = dict(source_url='https://tjj.beijing.gov.cn/zwgkai/tjbz_31390/xyhcyfl_31392/'
               'gmjjxyfl_31675/202002/P020200214641881050983.doc',
               source_sha256=hashlib.sha256((root / 'gb4754_2002_beijing.doc').read_bytes()).hexdigest(),
               extracted_counts=counts,
               supplement_url='https://yjglj.sh.gov.cn/xxgk/xxgkml/zcfg/aqbz/20101105/0037-21558.html',
               note='Code lengths determine levels; Beijing misplaces some cells. '
               '1320 supplied from Shanghai. Code/name list, not the 1994 correspondence.')
(root / 'gb2002_official_codes_metadata.json').write_text(
    json.dumps(metadata, indent=2, ensure_ascii=False), encoding='utf-8')
print(metadata)
