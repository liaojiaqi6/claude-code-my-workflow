"""Extract announced citywide annual GDP growth rates from municipal work reports.

The caller supplies a verified programme year. Excerpts use NFKC punctuation and
omit whitespace so line breaks in the source do not change annotation decisions.
"""

import re
import unicodedata


METRIC = re.compile(r"(?:地区|国内|地方|全市)?生产总值|GDP", re.I)
RATE = re.compile(
    r"(?:增速|增幅|增长速度|增长率|增长水平|增长幅度|增长)"
    r"(?:目标|预期|安排|为|达到|保持在|保持|继续保持在|稳定在|控制在|"
    r"不低于|不少于|超过|确保|力争|在|约为|约|达|要|实现|,|:){0,5}"
    r"(?P<x>\d{1,2}(?:\.\d{1,2})?)"
    r"(?P<range>%?[-—–~～至到]+\d{1,2}(?:\.\d{1,2})?)?%"
    r"(?P<suffix>左右|以上|上下|以内|以下)?"
)
# An explicit agenda/indicator introduction. The closing punctuation keeps
# retrospective phrases like '完成了年初确定的主要目标任务' out.
INTRO = re.compile(
    r"(?:目标(?:任务)?|(?:预期|约束性?|经济|建议|主要|计划)?指标|指标安排|发展计划|主要预期|预期要求)"
    r"(?:的?(?:初步)?(?:建议|考虑|安排|确定|预期|计划|要求|设定|拟定|定|提出|分解|概括|调整|分别|初步|主要)){0,5}"
    r"(?:如下|包括|是|为|即)[:,。;]?|(?:预期性?|奋斗|建议|主要|以下)(?:经济|任务)?(?:目标|指标)(?:任务)?[:]"
)
ANNUAL = re.compile(r"今年|本年|全年|年度|这一年|新的一年")
LONG = re.compile(r"(?:未来|今后)(?:的)?(?:[三四五六七八十几]年|一段时期|一个时期|一个阶段)|新一届政府(?:的)?任期|本届政府任期|年均|年平均")
BAD_METRIC_PREFIX = re.compile(r"人均|万元|单位|千元|人平|每人|占|全区|全县|全镇|开发区|园区|工业区|非公有制|民营经济|地方$|(?:农|工|林|牧|渔)业$")
OTHER_INDICATOR = re.compile(r"人均|财政|收入|投资|增加值|工业总产值|人口|消费|能耗|占比|税收|一二三产业|三次产业|分产业|一产|第一产业|二氧化")


def extract_gdp(text, programme_year):
    """Return status, point value, qualifier and a recoverable evidence passage."""
    body = re.sub(r"\s+", "", unicodedata.normalize("NFKC", text or ""))
    matches = []
    for m in METRIC.finditer(body):
        prefix = body[max(0, m.start()-8):m.start()]
        if BAD_METRIC_PREFIX.search(prefix[-5:]):
            continue
        tail = re.split(r"[;。!?]", body[m.end():m.end()+81], 1)[0]
        rate = RATE.search(tail)
        if rate is None:
            continue
        gap = tail[:rate.start()]
        joint_fiscal = re.fullmatch(r"[、和与及](?:地方|大口径|全口径|公共|一般预算|财政|预算|本级|总|收入|及|和|、)+(?:均|都|分别)",gap)
        if (OTHER_INDICATOR.search(gap) and not joint_fiscal) or re.search(r"%|年均|年平均|占|比重", gap):
            continue
        start = m.start()
        end = m.end() + rate.end()
        head = body[max(0,start-400):start]
        intro = next(reversed(list(INTRO.finditer(head))), None)
        if intro and len(head) - intro.end() <= 240:
            lead = head[intro.end():]
            context = re.split("[。;!?]", head[:intro.start()])[-1] + intro.group() + lead
        else:
            direct = re.search(rf"(?:今年|{int(programme_year)}年)[,]?(?:全市|我市)?$",head)
            if not direct or not (re.search(r"力争|确保|目标|计划|要实现|财政.{0,7}收入.{0,6}增长",body[start:start+70])):
                continue
            context, lead = direct.group(), ""
        if re.search(r"回顾|去年|上年我市|去年以来|目标已经|同比增长|季度|上半年|下半年|"
                                      r"今年以来|据统计|前[一二三四五六七八九十0-9]个月|[0-9]+月份|"
                                      r"抓手|完成了|[;。].{0,12}(?:全省|全国)",lead):
            continue
        # Delimit the period qualifier at an agenda boundary. Another time
        # horizon in the preceding section is harmless.
        last_annual = list(re.finditer(rf"(?:今年|{int(programme_year)}年)(?:的)?(?:全市|我市|本市|国民|经济|社会|主要|预期|目标)",context))
        if last_annual:
            context = context[last_annual[-1].start():]
        heading = context.removesuffix(lead) if lead else context
        if re.search(r"(?<!和)市区(?:的|经济|国民|主要|预期)|全区(?:的|经济|国民|主要)|中心城区",heading):
            continue
        annual = re.search(rf"(?<!到){int(programme_year)}年", context) or ANNUAL.search(context)
        period_years = re.findall(r"(20[0-2][0-9])年", context)
        if LONG.search(context) or re.search(r"今后.{0,5}年|(?:未来|今后)几年|任期|"
                                            r"[“‘\"]?(?:十|十一|十二)五[”’\"]?(?:时期|期间|规划期|规划的?主要|规划目标)",context):
            continue
        if re.search(rf"(?:到|至)(?!{int(programme_year)}年)20\d{{2}}年",context):
            continue
        if period_years and str(programme_year) not in period_years and not ANNUAL.search(context):
            continue
        if re.search(rf"年均|年平均|累计|比.{{0,5}}年前|比(?!{int(programme_year)-1}年)20\d\d年", gap):
            continue
        if re.search(r"目标[。;].{0,27}(?:取得|完成了|预计完成|初步核算|初步统计)|(?:圆满|超额|顺利|基本|较好)(?:地)?完成", context):
            continue
        value = float(rate["x"])
        expression = rate.group()
        qualifier = "point"
        if "左右" in expression or "上下" in expression or "约" in expression:
            qualifier = "approximate"
        if re.search(r"以上|不低于|不少于|超过", expression):
            qualifier = "lower bound"
        if re.search(r"以内|以下", expression):
            qualifier = "upper bound"
        stretch_word = re.search(r"(?:力争|争取)", gap + expression) or re.search(r"(?:力争|争取)(?:实现|完成)?(?:全市)?$", prefix)
        if stretch_word:
            qualifier += ", aspirational"
        stretch = re.match(r"[,、]?(?:并)?力争(?:达到|增长|达|实现)?(\d+(?:\.\d+)?)%",body[end:end+25])
        if stretch:
            qualifier += f", separate stretch target {stretch[1]}%"
        review = ""
        if rate["range"]:
            review = "target range"
        if value < 2 or value > 30:
            review = "check printed magnitude"
        evidence = body[max(0,start-max(105,len(context))):min(len(body),end+55)]
        tier = "stretch" if stretch_word or "奋斗目标" in heading else ("expected" if "预期" in heading else "")
        matches.append(dict(value=value, qualifier=qualifier, excerpt=evidence, reason=review, tier=tier,
                            rule="annual cue" if annual else "agenda introduction"))
    if not matches:
        return dict(status="not_found", value=None, excerpt="", qualifier="", reason="no eligible agenda/measure pair")
    first = matches[0]
    if len({m['value'] for m in matches}) > 1:
        if first["tier"] == "expected" and all(m["tier"] == "stretch" for m in matches[1:] if m["value"] != first["value"]):
            first["qualifier"] += ", separate stretch target"
        else:
            first['reason'] = "conflicting agenda values"
        first['excerpt'] = " […] ".join(m['excerpt'] for m in matches)
    first['status'] = "review" if first["reason"] else "accepted"
    if first["status"] == "review":
        first["value"] = None
    return first
