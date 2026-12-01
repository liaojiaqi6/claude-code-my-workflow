"""Identify prospective municipal land-finance and industrial-siting commitments.

The caller verifies the city, programme year and source genre. All offsets are
zero-based half-open offsets in NFKC text with whitespace removed. An annual
target list or a dated work-programme heading establishes where to look.
Closing-address and length checks separately govern coding an observed zero.
"""
import re
import unicodedata
from functools import lru_cache

from code_fiscal_targets import _agenda_blocks
from code_gdp_targets import extract_gdp


END_CALL = re.compile(r"让我们|让全市|各位代表[,!:。]{1,2}(?:新|今|全|我|站|形势|各|面对|使命|任务|当前|蓝图)")
END_WORD = re.compile(r"奋斗|贡献|谱写|新篇章|新局面|新辉煌|新业绩|新胜利|新跨越|新成绩|新成就|美好明天|宏伟目标|再创辉煌|努力工作")
LONG_SECTION = re.compile(r"(?:二|三|四|五)[、.](?:关于)?(?:未来|今后|新一届政府|本届政府任期)(?:五年|的?工作|的?目标)")
RETRO = re.compile(r"截至|已经|完成了|实行了|建立了|加大了|出台了|实现了|初步形成|上年|去年|累计完成|取得了|"
                   r"去年以来|过去[一二三四五六七八九十]年|共(?:出让|收储|收购|征收)|先后(?:出让|拍卖|收储)")
YEARS = re.compile(r"到20\d{2}年|未来[三四五十]年|今后[三四五十]年")
SENTENCE = re.compile(r"[^。;!?！？；]+")
LAND = re.compile(r"土地|地块|用地|地价|供地|储地|熟地|以地生财|以地养城|以地融资")
LAND_ASSET = re.compile(r"(?:城市|政府|国有)土地|土地(?:资产|资本|资源|储备|收储|收益|收入|出让|有偿|经营|市场|开发|招标|拍卖|挂牌)|"
                        r"经营(?:城市)?土地|运[作营](?:城市)?土地|盘活(?:城市|存量|国有)?土地|地块|地价|卖地|以地")
REVENUE = re.compile(r"(?:增加|提高|扩大|提升|做大|做强|挖掘|挖潜|实现|确保|争取|获取|获得|追求|获取更多|盘活)"
                     r"(?:政府的?|经营性|国有|城市|地方|财政|土地|资产|经营|资源|出让|有偿使用|净|级差|经济|最大|增值|性){0,7}(?:收[入益]|回报|效益最大化)|"
                     r"土地(?:出让)?(?:收益|收入)(?:最大化|(?:有突破性)?倍增|突破|达(?:到)?[\d一二三四五六七八九十])|"
                     r"土地(?:经营|出让|有偿使用|批租)?(?:收益|收入|金)[^,]{0,16}(?:财源|资金来源)|"
                     r"(?:开辟|培植|挖掘|拓展|拓宽|壮大)[^。;]{0,35}(?:财源|融资渠道)|以地生财|以地养城|以地融资")
MUNICIPAL_FUNDS = re.compile(r"(?:筹集|筹措|集聚|融通|募集|筹融资|筹资融资|筹资|筹建|增加|补充|充实|积累|提供|保障)"
                            r"(?:更多|城市|城镇|城建|建设|重点项目|基础设施|发展|所需|改造|市政|资金|的|资本){1,6}(?:资金|财力|基金|资本金)|"
                            r"(?:城建|城市建设|城市基础设施建设)(?:资金的)?(?:的)?(?:重要|主要|稳定)?(?:来源|资金来源|融资渠道)|"
                            r"增强(?:政府|城市|城建|公司|投融资平台)?(?:的)?融资(?:功能|能力)|筹资融资")
COLLECT = re.compile(r"(?:加大|增加|提高|加强|强化|加快)[^,。;]{0,10}(?:土地出让金|土地有偿使用收入|土地收益)"
                     r"(?:和地租)?(?:征收|收缴|征缴|入库|征管)|"
                     r"(?:加大|强化|加强)(?:对)?(?:土地出让金|土地有偿使用收入|土地收益)(?:的)?(?:征收|征缴|收缴)")
SALE = re.compile(r"土地(?:收购|储备|收储|出让|招拍挂|拍卖|有偿出让|招标|挂牌)|"
                  r"收购储备(?:城市|国有|存量)?土地|收储(?:城市|国有|存量)?土地|经营(?:城市)?土地|"
                  r"经营性(?:用地|土地).{0,10}(?:招标|拍卖|挂牌|招拍挂)|地块(?:挂牌|出让|拍卖)")
PRIVATE_CREDIT = re.compile(r"土地(?:承包|经营权|使用权|房屋产权)(?:抵押|质押)|农民|被征地|集体成员")
SECTOR = re.compile(r"工业(?:建设|招商|投资|产业|发展|项目|企业|园区?|用地|集中区|集聚区|区)|制造业|制造企业|"
                    r"制造项目|生产性(?:企业|项目)|生产企业|(?:高新技术|新兴|主导|装备制造|先进制造|高技术|战略性新兴|新能源|太阳能|电子信息|汽车零部件|机械制造|生物医药|装备|电子)产业|"
                    r"产业(?:投资|园区|集聚区|项目)|标准厂房|外资(?:生产|制造|工业)")
INDUSTRY_ONLY = re.compile(r"工业|制造|生产企业|高新技术企业|标准厂房|装备|太阳能|电子信息|机械|汽车|纺织|化工|冶金|生物医药|企业入园|入园企业|进园企业")
RECRUIT = re.compile(r"招商|引资|(?<!人才)引进(?!人才|技术|设备|先进技术)|引入|吸引|新上|新引|落户|入驻|进驻|落地|"
                     r"(?<!投)入园|(?<![推促])进园|签约项目|项目入区|招引|外商投资项目|承接.{0,10}(?:产业转移|制造业)")
ALLOCATION = re.compile(r"(?:确保|保证|保障|优先|满足|供应|提供|支持|倾斜|安排|储备|预留|盘活|腾出|解决|突破|破解|加快|协调|落实|留足|留出|调剂|分配|开发|供应|增加|配置|控制|供给|让利|优惠|扶持|从优|让地)"
                        r"[^。;]{0,25}(?:土地|用地|地块|地价|供地|熟地)|"
                        r"(?:土地|用地|地块|地价|供地|熟地)[^。;]{0,28}(?:优先|优惠|倾斜|从优|保障|支持|保证|扶持|让利|供给|供应|指标|紧缺|瓶颈|难题|需求|困难|提供|项目用地|低价|用于|向.{0,14}集中)|"
                        r"土地(?:等项目|开发和项目引进)|为.{0,12}(?:供地|让地)|用地难")
GENERIC_INVESTOR = re.compile(r"投资者|投资商|招商项目|招商引资|外商|客商|投资企业")
LIMIT = re.compile(r"招拍挂|最低价|最低标准|投资强度|投入强度|单位面积|产出率|零增地|有偿使用费|禁止|严禁|限供|禁供|不得")
INDUSTRIAL_SUPPLY = re.compile(r"(?:保障|优先|保证|确保|满足|供应|提供|安排|预留|供给|重点|支持|倾斜|留足|留出|供地|用于|开辟|设立|解决|破解)")
LAND_ACTION = re.compile(r"出让(?:工业|产业)?用地|土地(?:开发|收储|储备|征用|平整|价格|优惠)|"
                         r"(?:土地|用地|地价)[^,]{0,18}(?:优先|保障|倾斜|支持|供应|供给|优惠|优先|紧缺|难题|瓶颈|需求)|"
                         r"(?:加快|留足|预留|留出|满足|落实|降低|给予|保障|保证|解决|平整|征用|倾斜|安排|提供|供应|储备|调整|确保|推进|开发|突破|破解)"
                         r"[^,]{0,18}(?:土地|供地|用地|地价|地块)|"
                         r"(?:土地|用地|地价)(?:资源等方面|等方面|、[^,]{0,25})[^,]{0,20}(?:倾斜|优惠|解决|扶持|支持)|"
                         r"(?:工业|产业)(?:用地|集中用地)的?规划建设|土地等项目|低地价|"
                         r"用地直供|工业用地[^。;]{0,12}价格优势|工业用地开发成本补偿|土地资源供给")
EARMARK = re.compile(r"(?:收入|收益|出让金).{0,22}(?:用于|用在|安排用于|提取|安排).{0,16}(?:比例|农业|住房|社保|农田|廉租|农村|农民)|"
                     r"规范土地出让金收支管理|土地出让金.{0,12}收支情况|利用好土地储备资金|"
                     r"不(?:以|再以|一味)?(?:追求|增加|依赖|依靠)(?:土地|卖地)(?:收益|收入)?")


@lru_cache(maxsize=16)
def _year_markers(year):
    cn = "".join("〇一二三四五六七八九"[int(n)] for n in str(year)).replace("〇", "[〇○零O0]")
    date = rf"(?:{year}|{cn})年"
    return re.compile(rf"(?:[一二三四五][、.]|关于|做好|抓好)?(?:{date}|今年|明年)(?:的|全市)?"
                      r"(?:经济(?:和社会|社会)?(?:发展)?(?:的)?(?:目标|任务)|政府工作(?:的)?(?:总体要求|主要任务|总体思路|基本思路|重点|安排)|"
                      r"(?:政府|经济社会)?主要工作(?:任务|安排)|主要任务|工作(?:的)?(?:安排|重点|总体要求|指导思想|主要任务)|重点工作(?:任务|安排)?)")


def _agenda(body, year):
    # A numerical macro target list is the common boundary between review and actions.
    # Prefer it over earlier headings, including introductions to the entire speech.
    lists = [pos for pos, _, _ in _agenda_blocks(body, year) if pos >= min(700, .12*len(body))]
    headings = [m for m in _year_markers(year).finditer(body) if m.start() >= min(650,.13*len(body))
                and not re.search(r"去年|原定|回顾|过去一年|总结",body[max(0,m.start()-9):m.start()]+body[m.end():m.end()+8])]
    if lists:
        pos = lists[-1]
        near = [m for m in headings if pos-1200 < m.start() < pos]
        start = near[-1].start() if near else pos
        anchor = "annual macro target list"
    elif headings:
        start = headings[0].start()
        anchor = "annual work heading"
    else:
        gdp = extract_gdp(body,year)
        if gdp.get("status")!="accepted":
            return 0,0,False,"annual programme boundary unavailable",""
        excerpt = gdp["excerpt"].split(" […] ")[0]
        pos = body.find(excerpt)
        if pos<min(550,.10*len(body)):
            return 0,0,False,"annual programme boundary unavailable",""
        start = pos + len(excerpt)
        anchor = "verified annual GDP target passage"
    end, closing = len(body), False
    for call in reversed(list(END_CALL.finditer(body,start))):
        closing_word = END_WORD.search(body,call.end(),call.end()+350)
        if closing_word and (call.start() > max(start+700, len(body)*.57)):
            stop = re.search(r"[!。?]",body[closing_word.end():closing_word.end()+120])
            end = closing_word.end()+(stop.end() if stop else 0)
            closing = True
            break
    if not closing:
        last = list(END_WORD.finditer(body,max(start,len(body)-360)))
        if last and re.search(r"全面|共同|人民|努力|建设|奋斗",body[max(start,last[-1].start()-130):last[-1].end()]):
            end = last[-1].end()
            closing = True
    horizon = LONG_SECTION.search(body,start+100,end)
    if horizon:
        end = horizon.start()
        closing = False
    if re.search(r"工作报告[\(【]?(?:摘要|摘登|节选)|报告(?:全文)?(?:摘要|摘登)|报告节选",body[:550]):
        return start,end,False,"source labels itself an extract",anchor
    if len(body)<3800 or end-start<1350:
        return start,end,False,"short source or annual agenda",anchor
    if not closing:
        return start,end,False,"annual agenda found; speech ending unverified",anchor
    return start,end,True,"annual agenda and closing located",anchor


def _pair(left, right, max_distance):
    return any(max(b.start()-a.end(),a.start()-b.end(),0)<=max_distance for a in left for b in right)


def _classify(sentence):
    lands = list(LAND.finditer(sentence))
    if not lands or RETRO.search(sentence) or YEARS.search(sentence):
        return []
    results=[]
    assets=list(LAND_ASSET.finditer(sentence))
    raises=list(REVENUE.finditer(sentence))
    funds=list(MUNICIPAL_FUNDS.finditer(sentence))
    exclusion = PRIVATE_CREDIT.search(sentence)
    unavailable = bool(exclusion or EARMARK.search(sentence) or re.search(r"不(?:搞|能|得|再|靠|走).{0,5}以地(?:生财|养城|融资)",sentence))
    if not unavailable and (re.search("以地生财|以地养城|以地融资",sentence) or _pair(assets,raises,46)):
        results.append(("revenue","strict","land proceeds or fiscal yield"))
    elif not unavailable and _pair(assets,funds,55):
        results.append(("revenue","strict","land operation to finance public construction"))
    elif not unavailable and COLLECT.search(sentence):
        results.append(("revenue","strict","raise or collect public land consideration"))
    elif SALE.search(sentence) and not re.search("工业用地|住房用地|廉租|安置|耕地|农户|农民|承包地",sentence):
        results.append(("revenue","broad","market sale or land reserve; purpose unstated"))

    alloc=list(ALLOCATION.finditer(sentence))
    sector=list(SECTOR.finditer(sentence))
    recruits=list(RECRUIT.finditer(sentence))
    industry=bool(INDUSTRY_ONLY.search(sentence))
    explicit_action=list(LAND_ACTION.finditer(sentence))
    if not alloc and not explicit_action:
        return results
    if LIMIT.search(sentence) and not re.search("优先|倾斜|优惠|保障|提供成熟|保[证障].{0,10}用地|用地难|直供",sentence):
        return results
    if re.search("农村土地|农业招商|承包经营权|流转土地|土地流转|工业用地转|改变工业用地|以租代征|禁止低价|严禁低价|不得低价",sentence):
        return results
    if sector and industry and _pair(lands,sector,52) and _pair(explicit_action,recruits,50):
        results.append(("industrial","strict","industrial recruitment or siting linked to land"))
    elif industry and _pair(lands,sector,42) and re.search(
            r"为[^,。;]{0,15}(?:新建|新上|新引|即将落户)[^,。;]{0,10}(?:项目|企业)|"
            r"(?:新增|新上|新建)(?:工业|制造业)(?:投资)?项目",sentence):
        results.append(("industrial","strict","land reserved for new industrial projects"))
    elif _pair(lands,sector,40) and INDUSTRIAL_SUPPLY.search(sentence):
        results.append(("industrial","broad","industrial or sector project land support"))
    elif _pair(alloc,list(GENERIC_INVESTOR.finditer(sentence)),48):
        results.append(("industrial","broad","investor land terms; industry unspecified"))
    return results


def extract_land(text, programme_year):
    """Return section eligibility and all sentence matches, including positive-only sources."""
    body=re.sub(r"\s+","",unicodedata.normalize("NFKC",text or ""))
    start,end,ok,why,anchor=_agenda(body,int(programme_year))
    hits=[]
    if end>start:
        for s in SENTENCE.finditer(body,start,end):
            # Overlong punctuation-free OCR spans cannot establish a source linkage.
            if len(s[0])>380:
                continue
            for motive,tier,rule in _classify(s[0]):
                hits.append(dict(motive=motive,tier=tier,rule=rule,excerpt=s[0],start=s.start(),end=s.end()))
    return dict(agenda_ok=ok,reason=why,agenda_start=start,agenda_end=end,agenda_anchor=anchor,hits=hits)
