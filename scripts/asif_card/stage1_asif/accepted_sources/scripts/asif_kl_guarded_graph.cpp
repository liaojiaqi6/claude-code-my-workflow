// Guarded, identity-free ASIF record forest. Every union checks complete components.
#include <Rcpp.h>
#include <vector>
#include <algorithm>
#include <unordered_map>
#include <unordered_set>
using namespace Rcpp;

struct GGEdge {int a,b,stage,event,certificate,phase;};
struct GGHold {int a,b,stage,reason,root_a,root_b,overlap,code_a,code_b,date_a,date_b,certificate;
 int round=0,network=0;};
struct GGStat {int stage,round,year_a,year_b,accepted,held,nonunique;};

struct GuardedForest {
  int n;
  std::vector<int> parent,size,minimum,code,date,code_parent;
  std::vector<unsigned int> mask;
  IntegerVector year,full_name,short_name,phone,address,county,founding;
  std::vector<GGEdge> accepted;
  std::vector<GGHold> held;
  GuardedForest(IntegerVector y,IntegerVector c,IntegerVector fd,IntegerVector fn,
                IntegerVector sn,IntegerVector ph,IntegerVector ad,IntegerVector co):
    n(y.size()),parent(n+1),size(n+1,1),minimum(n+1),code(n+1),date(n+1),mask(n+1),
    year(y),full_name(fn),short_name(sn),phone(ph),address(ad),county(co),founding(fd) {
    int maxcode=0;
    for(int i=1;i<=n;++i) {
      if(y[i-1]<1998 || y[i-1]>2013 || c[i-1]<0 || fd[i-1]<0)
        stop("Invalid guarded source row");
      parent[i]=minimum[i]=i;code[i]=c[i-1];date[i]=fd[i-1];
      mask[i]=1u<<(y[i-1]-1998);maxcode=std::max(maxcode,c[i-1]);
    }
    code_parent.resize(maxcode+1);
    for(int i=0;i<=maxcode;++i)code_parent[i]=i;
  }
  int find(int i) {
    if(i<1||i>n)stop("Forest source index outside bounds");
    int r=i;while(parent[r]!=r)r=parent[r];
    while(parent[i]!=i){int j=parent[i];parent[i]=r;i=j;}return r;
  }
  int codefind(int i) {
    if(!i)return 0;int r=i;while(code_parent[r]!=r)r=code_parent[r];
    while(code_parent[i]!=i){int j=code_parent[i];code_parent[i]=r;i=j;}return r;
  }
  bool equal_positive(const IntegerVector& x,int a,int b) {
    return x[a-1]>0 && x[a-1]==x[b-1];
  }
  bool supporting(int a,int b,int stage) {
    if(stage<=2 || stage==6 || stage==7)return true;
    bool name=equal_positive(full_name,a,b)||equal_positive(short_name,a,b);
    bool ph=equal_positive(phone,a,b),ad=equal_positive(address,a,b);
    bool fd=equal_positive(founding,a,b);
    bool place=county[a-1]==0||county[b-1]==0||county[a-1]==county[b-1];
    bool corroborated=(ph&&fd&&place)||(ad&&fd);
    if(stage==3)return corroborated;
    if(stage==4)return name&&corroborated;
    return ph&&name&&(fd||ad);
  }
  int link(int a,int b,int stage,int certificate,int phase,bool authorize_codes=false) {
    int ra=find(a),rb=find(b);if(ra==rb)return 0;
    unsigned int overlap=mask[ra]&mask[rb];
    int ca=codefind(code[ra]),cb=codefind(code[rb]),reason=0;
    if(overlap)reason=2;
    else if(ca&&cb&&ca!=cb&&!authorize_codes)reason=3;
    else if(stage>=3&&stage<=5 &&
      (date[ra]<0||date[rb]<0||(date[ra]>0&&date[rb]>0&&date[ra]!=date[rb])))reason=4;
    else if(!supporting(a,b,stage))reason=5;
    if(reason) {
      held.push_back({a,b,stage,reason,minimum[ra],minimum[rb],(int)overlap,
        ca,cb,date[ra],date[rb],certificate});return reason;
    }
    if(authorize_codes && ca&&cb&&ca!=cb) {
      int lo=std::min(ca,cb),hi=std::max(ca,cb);code_parent[hi]=lo;ca=cb=lo;
    }
    if(size[ra]<size[rb]||(size[ra]==size[rb]&&minimum[ra]>minimum[rb]))std::swap(ra,rb);
    int newcode=codefind(code[ra]);if(!newcode)newcode=codefind(code[rb]);
    int newdate=date[ra];
    if(newdate==0)newdate=date[rb];
    else if(date[rb]<0 || (date[rb]>0&&newdate!=date[rb]))newdate=-1;
    parent[rb]=ra;size[ra]+=size[rb];mask[ra]|=mask[rb];
    minimum[ra]=std::min(minimum[ra],minimum[rb]);code[ra]=newcode;date[ra]=newdate;
    accepted.push_back({a,b,stage,(int)accepted.size()+1,certificate,phase});return 1;
  }
};

// Validate complete certificate/approved networks before taking any of their edges.
IntegerVector guarded_bundles(GuardedForest& f,IntegerVector a,IntegerVector b,
                             IntegerVector ids,int stage,int phase,bool authorize_codes) {
  int m=a.size();IntegerVector status(m);
  std::unordered_map<int,int> pos;std::vector<int> roots;
  auto add=[&](int r){if(!pos.count(r)){pos[r]=roots.size();roots.push_back(r);}};
  for(int i=0;i<m;++i){add(f.find(a[i]));add(f.find(b[i]));}
  std::vector<int> parent(roots.size());for(size_t i=0;i<roots.size();++i)parent[i]=i;
  auto find=[&](int i){while(parent[i]!=i)i=parent[i];return i;};
  for(int i=0;i<m;++i){int x=find(pos[f.find(a[i])]),y=find(pos[f.find(b[i])]);parent[y]=x;}
  std::vector<int> edge_group(m);
  for(int i=0;i<m;++i)edge_group[i]=find(pos.at(f.find(a[i])));
  std::vector<unsigned int> masks(roots.size(),0);
  std::vector<int> codes(roots.size(),0),bad(roots.size(),0);
  for(size_t i=0;i<roots.size();++i) {
    int group=find(i),r=roots[i],c=f.codefind(f.code[r]);
    if(masks[group]&f.mask[r])bad[group]=2;
    masks[group]|=f.mask[r];
    if(!authorize_codes&&c&&codes[group]&&c!=codes[group]&&bad[group]!=2)bad[group]=3;
    if(c)codes[group]=c;
  }
  for(int i=0;i<m;++i) {
    int ra=f.find(a[i]),rb=f.find(b[i]);
    if(ra==rb){status[i]=0;continue;}
    int reason=bad[edge_group[i]];
    if(reason) {
      status[i]=reason;
      f.held.push_back({a[i],b[i],stage,reason,f.minimum[ra],f.minimum[rb],
        (int)(f.mask[ra]&f.mask[rb]),f.codefind(f.code[ra]),f.codefind(f.code[rb]),
        f.date[ra],f.date[rb],ids[i]});
      f.held.back().network=f.minimum[roots[edge_group[i]]];
    } else status[i]=f.link(a[i],b[i],stage,ids[i],phase,authorize_codes);
  }
  return status;
}

// [[Rcpp::export]]
List guarded_asif_match(IntegerVector year,IntegerVector code,IntegerVector founding,
                        IntegerVector full_name,IntegerVector short_name,IntegerVector phone,
                        IntegerVector address,IntegerVector county,List stage_keys,
                        IntegerVector cert_a,IntegerVector cert_b,IntegerVector cert_ids,
                        IntegerVector prior_a,IntegerVector prior_b,IntegerVector prior_ids,
                        int maximum_stage=5) {
  int n=year.size();
  if(code.size()!=n||founding.size()!=n||full_name.size()!=n||short_name.size()!=n||
     phone.size()!=n||address.size()!=n||county.size()!=n||stage_keys.size()!=5)
    stop("Guarded input dimensions differ");
  if(maximum_stage<1||maximum_stage>5 || cert_a.size()!=cert_b.size() ||
     cert_a.size()!=cert_ids.size() || prior_a.size()!=prior_b.size() ||
     prior_a.size()!=prior_ids.size())stop("Invalid guarded proposal dimensions");
  for(auto v: {code,founding,full_name,short_name,phone,address,county})
    for(int x:v)if(x==NA_INTEGER||x<0)stop("Missing or negative guarded key");
  for(auto v: {cert_a,cert_b,prior_a,prior_b})
    for(int x:v)if(x<1||x>n)stop("Guarded proposal endpoint outside source");
  GuardedForest f(year,code,founding,full_name,short_name,phone,address,county);
  std::vector<GGStat> stats;
  IntegerVector cert_status(cert_a.size());
  bool certificates_applied=false;
  for(int stage=1;stage<=maximum_stage;++stage) {
    IntegerVector key=stage_keys[stage-1];
    if(key.size()!=n)stop("Stage-key dimensions differ");
    for(int x:key)if(x==NA_INTEGER||x<0)stop("Invalid stage key");
    std::vector<std::vector<int>> by_year(16);
    for(int i=1;i<=n;++i)if(key[i-1]>0)by_year[year[i-1]-1998].push_back(i);
    for(auto& rows:by_year)std::sort(rows.begin(),rows.end(),[&](int a,int b){
      return key[a-1]<key[b-1]||(key[a-1]==key[b-1]&&a<b);});
    std::unordered_set<unsigned long long> blocked;
    for(int round=1;;++round) {
      int round_accepted=0;
      std::vector<std::pair<int,int>> all_proposed;
      for(int gap=1;gap<=15;++gap)for(int yl=0;yl+gap<16;++yl) {
        int yr=yl+gap;if(by_year[yl].empty()||by_year[yr].empty())continue;
        const auto& aa=by_year[yl];const auto& bb=by_year[yr];
        size_t ia=0,ib=0;std::vector<std::pair<int,int>> proposed;
        int nonunique=0,accepted=0,held=0;
        unsigned int both=(1u<<yl)|(1u<<yr);
        while(ia<aa.size()&&ib<bb.size()) {
          int ka=key[aa[ia]-1],kb=key[bb[ib]-1];
          if(ka<kb){while(ia<aa.size()&&key[aa[ia]-1]==ka)++ia;continue;}
          if(kb<ka){while(ib<bb.size()&&key[bb[ib]-1]==kb)++ib;continue;}
          int na=0,nb=0,a=0,b=0;
          while(ia<aa.size()&&key[aa[ia]-1]==ka) {
            int r=aa[ia++];if((f.mask[f.find(r)]&both)!=both){++na;a=r;}
          }
          while(ib<bb.size()&&key[bb[ib]-1]==kb) {
            int r=bb[ib++];if((f.mask[f.find(r)]&both)!=both){++nb;b=r;}
          }
          if(na==1&&nb==1)proposed.push_back({a,b});
          else if(na&&nb)++nonunique;
        }
        all_proposed.insert(all_proposed.end(),proposed.begin(),proposed.end());
        stats.push_back({stage,round,yl+1998,yr+1998,0,0,nonunique});
      }
      // Screen every same-stage proposal before committing any of that strength.
      std::sort(all_proposed.begin(),all_proposed.end());
      all_proposed.erase(std::unique(all_proposed.begin(),all_proposed.end()),all_proposed.end());
      std::vector<std::pair<int,int>> eligible;
      std::unordered_map<int,int> position;std::vector<int> roots;
      auto addroot=[&](int r){if(!position.count(r)){position[r]=roots.size();roots.push_back(r);}};
      int stage_held=0;
      for(const auto& pr:all_proposed) {
          unsigned long long signature=((unsigned long long)pr.first<<32)|(unsigned int)pr.second;
          if(blocked.count(signature))continue;
          int ra=f.find(pr.first),rb=f.find(pr.second);if(ra==rb)continue;
          int ca=f.codefind(f.code[ra]),cb=f.codefind(f.code[rb]),reason=0;
          int overlap=f.mask[ra]&f.mask[rb];
          if(overlap)reason=2;
          else if(ca&&cb&&ca!=cb)reason=3;
          else if(stage>=3&&(f.date[ra]<0||f.date[rb]<0||
            (f.date[ra]>0&&f.date[rb]>0&&f.date[ra]!=f.date[rb])))reason=4;
          else if(!f.supporting(pr.first,pr.second,stage))reason=5;
          if(reason) {
            f.held.push_back({pr.first,pr.second,stage,reason,f.minimum[ra],f.minimum[rb],
              overlap,ca,cb,f.date[ra],f.date[rb],0});
            f.held.back().round=round;
            blocked.insert(signature);++stage_held;
          } else {eligible.push_back(pr);addroot(ra);addroot(rb);}
      }
      std::vector<int> net(roots.size());for(size_t i=0;i<roots.size();++i)net[i]=i;
      auto nf=[&](int i){while(net[i]!=i)i=net[i];return i;};
      for(auto pr:eligible){int a=nf(position.at(f.find(pr.first))),b=nf(position.at(f.find(pr.second)));net[b]=a;}
      std::vector<unsigned int> nm(roots.size(),0);std::vector<int> nc(roots.size(),0),nd(roots.size(),0),bad(roots.size(),0);
      for(size_t i=0;i<roots.size();++i){int g=nf(i),r=roots[i],c=f.codefind(f.code[r]),d=f.date[r];
        if(nm[g]&f.mask[r])bad[g]=1;nm[g]|=f.mask[r];
        if(c&&nc[g]&&c!=nc[g])bad[g]=1;if(c)nc[g]=c;
        if(stage>=3&&(d<0||(d>0&&nd[g]>0&&d!=nd[g])))bad[g]=1;if(d)nd[g]=d;
      }
      std::vector<int> eg;for(auto pr:eligible)eg.push_back(nf(position.at(f.find(pr.first))));
      for(size_t i=0;i<eligible.size();++i){auto pr=eligible[i];
        if(bad[eg[i]]) {
          int ra=f.find(pr.first),rb=f.find(pr.second);
          f.held.push_back({pr.first,pr.second,stage,6,f.minimum[ra],f.minimum[rb],
            (int)(f.mask[ra]&f.mask[rb]),f.codefind(f.code[ra]),f.codefind(f.code[rb]),f.date[ra],f.date[rb],0});
          f.held.back().round=round;f.held.back().network=f.minimum[roots[eg[i]]];
          blocked.insert(((unsigned long long)pr.first<<32)|(unsigned int)pr.second);++stage_held;
        } else {int z=f.link(pr.first,pr.second,stage,0,stage);if(z==1)++round_accepted;
          else if(z>1)stop("Pre-screened same-strength network unexpectedly failed");}
        }
      stats.push_back({stage,round,0,0,round_accepted,stage_held,0});
      Rcout<<"Guarded stage "<<stage<<", pass "<<round<<": "<<round_accepted<<" accepted links.\n";
      Rcpp::checkUserInterrupt();
      if(!round_accepted) {
        if(stage==1&&!certificates_applied) {
          cert_status=guarded_bundles(f,cert_a,cert_b,cert_ids,7,1,true);
          certificates_applied=true;
          Rcout<<"Raw registry continuity certificates assessed: "<<cert_a.size()<<".\n";
          continue; // Exhaust newly enabled strong-code matches before full names.
        }
        break;
      }
    }
  }
  IntegerVector prior_status=guarded_bundles(f,prior_a,prior_b,prior_ids,6,6,false);
  IntegerVector component(n),final_code(n),final_date(n);
  for(int i=1;i<=n;++i){int r=f.find(i);component[i-1]=f.minimum[r];
    final_code[i-1]=f.codefind(f.code[r]);final_date[i-1]=f.date[r];}
  int ne=f.accepted.size(),nh=f.held.size(),ns=stats.size();
  IntegerVector ea(ne),eb(ne),es(ne),eo(ne),ec(ne),ep(ne);
  for(int i=0;i<ne;++i){const auto& z=f.accepted[i];ea[i]=z.a;eb[i]=z.b;es[i]=z.stage;
    eo[i]=z.event;ec[i]=z.certificate;ep[i]=z.phase;}
  IntegerVector ha(nh),hb(nh),hs(nh),hr(nh),hra(nh),hrb(nh),hm(nh),hca(nh),hcb(nh),
    hda(nh),hdb(nh),hc(nh),hround(nh),hnetwork(nh);
  for(int i=0;i<nh;++i){const auto& z=f.held[i];ha[i]=z.a;hb[i]=z.b;hs[i]=z.stage;
    hr[i]=z.reason;hra[i]=z.root_a;hrb[i]=z.root_b;hm[i]=z.overlap;
    hca[i]=z.code_a;hcb[i]=z.code_b;hda[i]=z.date_a;hdb[i]=z.date_b;hc[i]=z.certificate;
    hround[i]=z.round;hnetwork[i]=z.network;}
  IntegerVector ss(ns),sr(ns),sya(ns),syb(ns),sa(ns),sh(ns),su(ns);
  for(int i=0;i<ns;++i){const auto& z=stats[i];ss[i]=z.stage;sr[i]=z.round;
    sya[i]=z.year_a;syb[i]=z.year_b;sa[i]=z.accepted;sh[i]=z.held;su[i]=z.nonunique;}
  return List::create(_["component"]=component,_["code_class"]=final_code,
    _["founding_profile"]=final_date,_["certificate_status"]=cert_status,
    _["approved_pair_status"]=prior_status,
    _["edges"]=DataFrame::create(_["a"]=ea,_["b"]=eb,_["stage"]=es,
      _["event_order"]=eo,_["certificate_id"]=ec,_["priority_phase"]=ep),
    _["held"]=DataFrame::create(_["a"]=ha,_["b"]=hb,_["stage"]=hs,
      _["reason_code"]=hr,_["component_a"]=hra,_["component_b"]=hrb,
      _["overlap_mask"]=hm,_["code_class_a"]=hca,_["code_class_b"]=hcb,
      _["founding_a"]=hda,_["founding_b"]=hdb,_["certificate_id"]=hc,
      _["proposal_round"]=hround,_["network_id"]=hnetwork),
    _["stage_counts"]=DataFrame::create(_["stage"]=ss,_["round"]=sr,
      _["year_a"]=sya,_["year_b"]=syb,_["accepted"]=sa,_["held"]=sh,_["nonunique_keys"]=su));
}
