"""Code explicitly announced, citywide annual fiscal revenue growth rates.

Excerpts preserve the wording after Unicode normalization and whitespace removal.
Compound labels are matched before their components. Tax, per-capita, county,
city-government-only, and multi-year outcomes do not enter citywide series.
"""

import re
import unicodedata
from collections import defaultdict


SERIES_PATTERNS = {
    "general_budget": r"(?:地方级?|全地区)?(?:财政)?一般(?:公共)?预算(?:财政)?收入|地方公共财政预算收入",
    "local_total_fiscal": r"地方财政总收入",
    "local_fiscal": r"地方级?财政收入",
    "total_fiscal": r"全口径一般预算财政收入|(?:一般预算)?(?:全部|全口径|大口径)财政(?:总)?收入|财政(?:大口径|全口径|总)收入",
    "generic_fiscal": r"财政收入",
}
LABEL = re.compile("|".join(f"(?P<{s}>{p})" for s, p in SERIES_PATTERNS.items()))
INTRO = re.compile(
    r"(?:目标(?:任务)?|主要(?:经济)?指标|(?:发展|调控|预期|计划)指标|预期(?:任务)?)"
    r"(?:的?(?:初步|大体|建议|考虑|安排|确定|具体|预期|计划|要求|设定|拟定|"
    r"提出|概括|如下|分别|主要|包括|是|为|有|即)){0,7}[:,。;]"
)
MACRO = re.compile(r"(?:国内|地区)?生[产産]总值|GDP|经济(?:总量|增长)", re.I)
OTHER_GOAL = re.compile(r"投资|消费品|增加值|居民|农民|失业率|人口|进出口|出口|能耗")
LONG_PLAN = re.compile(r"(?:今后|未来|未来的|今后的|在今后|在未来|任期)[三四五十]年|"
                       r"(?:十[一二]?五|本届政府任期|任期内)[”’']?(?:规划|计划)?(?:期间|时期|的?主要|的?奋斗)?$")
MEAN_GROWTH = re.compile(r"年均|年平均|平均每年|年递增|每年(?:均)?增长")
GROWTH = re.compile(
    r"(?P<sign>下降|减少|降低|负增长|增长率?|增幅|增速|增加)(?:速度|幅度)?"
    r"(?:控制在|保持在|达到|达|为|在|不少于|不低于|超过|约为|约|力争|确保|至少|左右|:){0,4}"
    r"(?P<value>-?\d{1,2}(?:\.\d{1,2})?)"
    r"(?P<range>%?[-~—–至到]+\d{1,2}(?:\.\d{1,2})?)?%"
    r"(?P<suffix>左右|以上|上下|以内|以下)?"
)
OTHER_MEASURE = re.compile(r"投资|储蓄|生产总值|增加值|销售|居民|农民|人均|税收|税种|出口|进口|"
                           r"支出|县域|县区|市级|市本级|非税|比重|占比|占|增长率?达标")
NARROW_PREFIX = re.compile(r"(?:人均|市本级|市直|市级|区级|区县|县级|开发区|城区|市区|各县\(市\)|"
                           r"预算内|全口径一般预算|全口径|街道|市区两级|市县级)(?:的)?$")


def _agenda_blocks(text, year):
    """Locate macroeconomic target lists independent of particular fiscal labels."""
    for anchor in INTRO.finditer(text):
        before = text[max(0, anchor.start() - 260):anchor.start()]
        heading = re.split(r"[。;!?]", before)[-1]
        after = text[anchor.end():anchor.end() + 500]
        has_intro_verb = re.search(r"(?:是|为|建议|如下|包括|安排|确定)[。,;:]$", anchor.group())
        if not has_intro_verb and anchor.group()[-1] != ":":
            continue
        if not has_intro_verb and not re.search(
            r"发展|今年|明年|[本全年]度|20\d\d年|主要|奋斗|调控|预期|工作|计划|经济",
            heading[-30:] + anchor.group()
        ):
            continue
        # The GDP indicator normally opens the table. Long-range plans and
        # achievement reviews also contain lists, so check their time language.
        if not MACRO.search(after[:140]) or not OTHER_GOAL.search(after[:420]):
            continue
        if re.search(r"去年|上年(?:初|的主要)|完成了|确定的各项|实现了|完成情况|工作回顾", heading[-60:]):
            continue
        if re.search(r"市区|县城|市本级|市直|中心城区", heading[-24:]):
            continue
        current = list(re.finditer(rf"(?<!到)(?<!至){year}年|今年|明年", heading))
        time_heading = heading[current[-1].end():] if current else heading
        if LONG_PLAN.search(time_heading) or re.search(r"新一届政府|任期内|任期的|五年(?:间|内|期间|奋斗)", time_heading):
            continue
        listed_years = re.findall(r"(?<!到)(?<!至)(20\d\d)年", heading)
        if listed_years and listed_years[-1] != str(year) and "今年" not in heading:
            continue
        if re.search(r"(?:到|力争到|展望)20\d\d年|年均(?:增|递)|年平均(?:增|递)|年递增", after[:190]):
            continue
        if re.search(r"比上年实际完成|上年(?:我市|全市)|过去[一五]年|超额完成|"
                     r"初步(?:测算|统计|核算)|预计完成|完成了|快于全省|首次突破|"
                     r"位居|同比提高|比上年加快|各项目标任务", after[:160]):
            continue
        after = re.split(r"各位代表|重点抓好|重点做好|为(?:实现|完成)(?:以上|上述)|"
                         r"其中[,，]市区|市区主要预期目标|自加压力|工作中力求多干多超|"
                         r"主要奋斗目标[:为]|主要工作目标是|上半年|1[-—至]\d{1,2}月|"
                         r"(?:为此[,，]|具体抓好|围绕上述目标)", after)[0]
        yield anchor.end(), after, (before[-95:] + anchor.group() + after[:70])


def _qualifier(rate, tail):
    if rate["range"]:
        return "range"
    if rate["suffix"] in ("左右", "上下") or "约" in rate.group():
        return "approximate"
    if rate["suffix"] == "以上" or re.search(r"不低于|不少于|超过|至少", tail):
        return "minimum"
    if rate["suffix"] in ("以内", "以下"):
        return "maximum"
    return "point"


def _basis(tail):
    if re.search(r"比(?:上年|去年|年初)[^,;。]{0,8}预算|比预算基[数准]|比上年预算", tail):
        return "prior_budget"
    if re.search(r"同口径|可比口径|可比增长|调整口径|剔除", tail):
        return "comparable_basis"
    return "unspecified_or_last_year"


def _extract_from_block(text, start, block, heading):
    labels = list(LABEL.finditer(block))
    for i, label in enumerate(labels):
        prefix = block[max(0, label.start()-20):label.start()]
        if NARROW_PREFIX.search(prefix):
            continue
        next_start = labels[i+1].start() if i + 1 < len(labels) else len(block)
        # Paired indicators with a shared or respective growth rate.
        companion = None
        if i+1 < len(labels) and re.fullmatch(r"(?:和|及|、|与)", block[label.end():next_start]):
            companion = labels[i+1]
            next_start = labels[i+2].start() if i+2 < len(labels) else len(block)
        elif i and re.fullmatch(r"(?:和|及|、|与)", block[labels[i-1].end():label.start()]):
            continue
        last = companion or label
        tail = re.split(r"[;。!?]", block[last.end():min(next_start, last.end()+75)])[0]
        rate = GROWTH.search(tail)
        if not rate:
            continue
        gap = tail[:rate.start()]
        # Do not cross another quantity, annual average or a different indicator.
        # Monetary levels and their immediately following growth rate are allowed.
        if OTHER_MEASURE.search(gap) or "%" in gap or MEAN_GROWTH.search(gap):
            continue
        if re.search(r"依靠|带动|相当于|与其|中.*?收入|其中|计划完成率", gap):
            continue
        value = float(rate["value"])
        if rate["sign"] in ("下降", "减少", "降低", "负增长"):
            value = -abs(value)
        qualifier = _qualifier(rate, gap + rate.group())
        reason = ""
        if rate["range"]:
            reason = "range without a unique point target"
        if value < -15 or value > 40:
            reason = "extreme growth rate requires source inspection"
        suffix = tail[rate.end():]
        if re.match(r"[^,。;]{0,5}个百分点", suffix):
            continue
        if re.match(r"[,、]?(?:工作目标|计划目标|奋斗目标|必保目标|考核目标)", suffix):
            reason = "multiple target concepts"
        if qualifier == "point" and ("力争" in gap or prefix.endswith("力争")):
            qualifier = "aspirational"
        row = dict(status="review" if reason else "accepted", value=None if reason else value,
                   qualifier=qualifier, reason=reason, basis=_basis(gap),
                   excerpt=text[max(0, start+label.start()-52):start+last.end()+rate.end()+38],
                   heading=heading, series=label.lastgroup, label=label.group())
        if companion:
            second = re.match(r"(?:和|及|、|与)(\d{1,2}(?:\.\d+)?)%(左右|以上)?", suffix)
            if "分别" in gap and second:
                row2 = dict(row, value=float(second[1]), qualifier={"以上":"minimum", "左右":"approximate"}.get(second[2], "point"))
            elif re.search(r"均|各|都|分别", gap):
                row2 = row.copy()
            else:
                continue
            yield row
            yield dict(row2, series=companion.lastgroup, label=companion.group())
        else:
            if "分别" in gap:
                # Example: GDP and general-budget revenue will grow 13% and 17%,
                # respectively. Only the second figure belongs to revenue.
                second = re.match(r"(?:和|及|、|与)(\d{1,2}(?:\.\d+)?)%(左右|以上)?", suffix)
                if not re.search(r"(?:生产总值|GDP)[、和与及]$", prefix, re.I) or not second:
                    continue
                row.update(value=float(second[1]),qualifier={"以上":"minimum","左右":"approximate"}.get(second[2],"point"))
            yield row


def extract_fiscal(text, programme_year):
    """Return one result per fiscal series. Unresolved or missing rates carry None."""
    body = re.sub(r"\s+", "", unicodedata.normalize("NFKC", text or "")).replace("増长", "增长")
    groups = defaultdict(list)
    for start, block, heading in _agenda_blocks(body, programme_year):
        for row in _extract_from_block(body, start, block, heading):
            groups[row["series"]].append(row)
    output = []
    for _, rows in groups.items():
        first = rows[0].copy()
        if len({(r["value"], r["qualifier"], r["basis"]) for r in rows}) > 1:
            first.update(status="review", value=None, reason="conflicting fiscal rates or comparators",
                         excerpt=" […] ".join(dict.fromkeys(r["excerpt"] for r in rows)))
        output.append(first)
    return output or [dict(status="not_found", value=None, series="", qualifier="", basis="", label="",
                           excerpt="", heading="", reason="no eligible fiscal rate in an annual target list")]
