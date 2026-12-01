"""Re-extract six verified city reports from the archived public source editions.

Run from any directory using Python with Beautiful Soup and PyMuPDF. The ledger
records public download URLs and SHA-256 hashes of the archived source files.
"""

import csv
import hashlib
import re
from pathlib import Path

import pymupdf
from bs4 import BeautifulSoup


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / 'output' / 'prefecture_work_reports' / 'recovered'
ZJ = ('https://zjjcmspublic.oss-cn-hangzhou-zwynet-d01-a.internet.cloud.zj.gov.cn/'
      'jcms_files/jcms1/web149/site/attach/0/')
HANGZHOU = [
    # Physical PDF page numbers, including a partial last page.
    (2002, '2002-04-01', 'hangzhou_2002', '1353545e7e404e23826e620663e809bb',
     6, 16, '第一次会议', '设的新局面而努力奋斗！'),
    (2003, '2003-02-20', 'hangzhou_2003_gazette', '54d532a4b2e040c8b8657ee978abb58d',
     4, 13, '第三次会议', '共同创造杭州的美好未来！'),
    (2004, '2004-02-19', 'hangzhou_2004', '80634dde21874a5b8c6dfcd59081bd32',
     6, 17, '第四次会议', '率先基本实现现代化而努力奋斗！'),
]
WEB_REPORTS = [
    ('济南市', '370100', '2002-03-01', 'jinan_2002', '.article-pre',
     'https://shandong-chorography.org/database/d1/section/14/article/2/',
     'Jinan Yearbook 2002, digital transcription on Shandong Chorography (independent mirror)',
     '谢玉堂', '同心同德，努力奋斗！'),
    ('武汉市', '420100', '2002-01-10', 'wuhan_2002', '.article .TRS_Editor > .TRS_Editor',
     'https://www.wuhan.gov.cn/zwgk/xxgk/ghjh/zfgzbg/202003/t20200316_970135.shtml',
     'Wuhan municipal government', '周济', '为中华民族的伟大复兴作出贡献。'),
    ('深圳市', '440300', '2002-03-03', 'shenzhen_2002', '.news_cont_d_wrap',
     'https://www.sz.gov.cn/zfgb/2002/gb261/content/post_5004370.html',
     'Shenzhen municipal government gazette, 2002 issue 12', '于幼军', '党的十六大的胜利召开！'),
]


def relative(path):
    return path.relative_to(ROOT).as_posix() if path else ''


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pdf_paragraphs(body):
    # In the published text layer, paragraphs and headings are indented, while
    # hard-wrapped lines continue the same sentence or column across pages.
    return re.sub(r'\n(?![ \t]{2})', '', body.strip()).replace('\u3000', ' ').strip()


def save_record(city, code, date, text, raw, url, source, ending, speaker, scan=None, pages=''):
    continuous = re.sub(r'\s+', '', text)
    for token in (str(date[:4]) + '年', city[:2], speaker, '各位代表'):
        if token not in continuous[:200]:
            raise ValueError(f'{city} {date}: unexpected opening, missing {token}')
    if not continuous.endswith(ending) or len(continuous) < 5500:
        raise ValueError(f'{city} {date}: check closing or body length')
    dest = OUT / f'{code}_{date[:4]}.txt'
    dest.write_text(text.strip() + '\n', encoding='utf-8', newline='\n')
    return dict(city_name=city, city_code=code, report_year=date[:4], status='verified_full_text',
                source_url=url, text_path=relative(dest), scan_path=relative(scan), raw_path=relative(raw),
                report_date=date, speaker=speaker, source=source, source_pdf_pages=pages,
                text_characters=len(continuous), raw_sha256=sha256(raw), text_sha256=sha256(dest))


def extract_hangzhou(year, date, stem, file_id, first, last, meeting, ending):
    raw = OUT / 'sources' / (stem + '.pdf')
    scan = OUT / f'330100_{year}_speech.pdf'
    with pymupdf.open(raw) as document, pymupdf.open() as excerpt:
        body = []
        for number in range(first, last + 1):
            page = document[number - 1]
            text = page.get_text()
            clip = page.rect
            if number == last:
                # Each issue starts a separate congress resolution on the closing page.
                heading = '杭州市第十届人民代表大会' + meeting
                close, separator, rest = text.partition('\n' + heading)
                if not separator or '决议' not in rest[:150]:
                    raise ValueError(f'{year}: next document boundary changed')
                text = close
                heading_boxes = page.search_for(heading)
                if not heading_boxes:
                    raise ValueError(f'{year}: last-page crop boundary unavailable')
                clip = pymupdf.Rect(0, 0, clip.width, heading_boxes[0].y0 - 2)
            if not text.strip():
                raise ValueError(f'{year}: empty PDF page {number}')
            body.append(text.rstrip('\n'))
            excerpt.new_page(width=clip.width, height=clip.height).show_pdf_page(
                clip, document, number - 1, clip=clip)
        excerpt.save(scan, garbage=4, deflate=True, no_new_id=True)
    text = pdf_paragraphs('\n'.join(body))
    return save_record('杭州市', '330100', date, text, raw, ZJ + file_id + '.pdf',
                       'Hangzhou municipal government gazette, published Chinese text layer',
                       ending, '茅临生', scan, f'{first}–{last} (last page partially included)')


def extract_web(city, code, date, stem, selector, url, source, speaker, ending):
    raw = OUT / 'sources' / (stem + '.html')
    article = BeautifulSoup(raw.read_bytes(), 'html.parser').select_one(selector)
    if article is None:
        raise ValueError(f'{city}: article selector changed')
    if stem == 'jinan_2002':
        main, marker, _ = article.get_text().partition('济南市统计局关于第五次人口普查主要数据公报')
        if not marker:
            raise ValueError('Jinan: appended census boundary changed')
        text = '政府工作报告\n' + '\n'.join(
            ''.join(p.splitlines()).strip() for p in re.split(r'\n\s*\n', main) if p.strip())
    else:
        text = article.get_text('\n', strip=True).replace('\ue004', '')
        if stem == 'wuhan_2002':
            text = '武汉市2002年政府工作报告\n' + text
    return save_record(city, code, date, text, raw, url, source, ending, speaker)


def main():
    records = [extract_hangzhou(*spec) for spec in HANGZHOU]
    records.extend(extract_web(*spec) for spec in WEB_REPORTS)
    manifest = OUT / 'manifest.csv'
    temporary = manifest.with_suffix('.tmp')
    with temporary.open('w', encoding='utf-8-sig', newline='') as dest:
        writer = csv.DictWriter(dest, fieldnames=records[0])
        writer.writeheader()
        writer.writerows(sorted(records, key=lambda row: (row['report_year'], row['city_code'])))
    temporary.replace(manifest)
    print(f'{len(records)} verified full speeches in {manifest}')


if __name__ == '__main__':
    main()
