// Identity-free year-constrained union forest for ASIF sequential matching.
#include <Rcpp.h>
#include <vector>
#include <algorithm>
using namespace Rcpp;

struct PanelForest {
  std::vector<int> parent, size, minimum, years;
  std::vector<unsigned int> mask;
  std::vector<bool> keep;
  PanelForest(IntegerVector y, LogicalVector k) : parent(y.size()+1),
    size(y.size()+1,1), minimum(y.size()+1), years(y.size()+1),
    mask(y.size()+1,0), keep(y.size()+1,false) {
    for(int j=1;j<=y.size();++j) {
      if(y[j-1]<1998 || y[j-1]>2013 || k[j-1]==NA_LOGICAL)
        stop("Invalid year/membership");
      parent[j]=minimum[j]=j;years[j]=y[j-1];keep[j]=k[j-1];
      if(keep[j])mask[j]=1u<<(y[j-1]-1998);
    }
  }
  int find(int x) {
    if(x<=0 || x>=parent.size() || !keep[x])stop("Invalid retained record");
    int r=x;
    while(parent[r]!=r)r=parent[r];
    while(parent[x]!=x){int p=parent[x];parent[x]=r;x=p;}
    return r;
  }
};

// [[Rcpp::export]]
SEXP kl_new_forest(IntegerVector year, LogicalVector keep) {
  if(year.size()!=keep.size())stop("Length mismatch");
  return XPtr<PanelForest>(new PanelForest(year,keep),true);
}

// [[Rcpp::export]]
IntegerVector kl_roots(SEXP ptr,IntegerVector record_id) {
  XPtr<PanelForest> f(ptr);
  IntegerVector out(record_id.size());
  for(int j=0;j<record_id.size();++j)out[j]=f->minimum[f->find(record_id[j])];
  return out;
}

// [[Rcpp::export]]
List kl_link(SEXP ptr,IntegerVector a,IntegerVector b) {
  if(a.size()!=b.size())stop("Edge length mismatch");
  XPtr<PanelForest> f(ptr);
  IntegerVector status(a.size()),overlap(a.size());
  for(int j=0;j<a.size();++j) {
    if(a[j]<=0 || b[j]<=0 || a[j]>=f->years.size() || b[j]>=f->years.size())
      stop("Invalid edge endpoint");
    if(f->years[a[j]]==f->years[b[j]])stop("Same-year proposal");
    int ra=f->find(a[j]),rb=f->find(b[j]);
    if(ra==rb){status[j]=0;continue;}
    unsigned int both=f->mask[ra]&f->mask[rb];
    if(both){status[j]=2;overlap[j]=both;continue;}
    if(f->size[ra]<f->size[rb] ||
      (f->size[ra]==f->size[rb] && f->minimum[ra]>f->minimum[rb]))std::swap(ra,rb);
    f->parent[rb]=ra;f->size[ra]+=f->size[rb];f->mask[ra]|=f->mask[rb];
    f->minimum[ra]=std::min(f->minimum[ra],f->minimum[rb]);status[j]=1;
  }
  return List::create(_["status"]=status,_["overlap_year_mask"]=overlap);
}

// [[Rcpp::export]]
List kl_orient(IntegerVector year,LogicalVector keep,IntegerVector component,
               IntegerVector a,IntegerVector b,IntegerVector stage) {
  int n=year.size(),e=a.size();
  if(keep.size()!=n || component.size()!=n || b.size()!=e || stage.size()!=e)
    stop("Orientation lengths differ");
  std::vector<int> head(n+1,-1),to(2*e),next(2*e),method(2*e),queue;
  queue.reserve(n);
  int pos=0;
  for(int j=0;j<e;++j) {
    for(int side=0;side<2;++side) {
      int u=side?a[j]:b[j],v=side?b[j]:a[j];
      if(u<=0 || u>n || v<=0 || v>n)stop("Invalid edge endpoint");
      to[pos]=v;method[pos]=stage[j];next[pos]=head[u];head[u]=pos++;
    }
  }
  IntegerVector parent(n,-1),steps(n,0),gap(n,0);
  for(int j=1;j<=n;++j)if(keep[j-1] && component[j-1]==j) {
    parent[j-1]=0;queue.push_back(j);
  }
  for(size_t i=0;i<queue.size();++i) {
    int u=queue[i];
    for(int j=head[u];j!=-1;j=next[j]) {
      int v=to[j];
      if(parent[v-1]!=-1)continue;
      if(component[u-1]!=component[v-1])stop("Cross-component forest edge");
      parent[v-1]=u;steps[v-1]=method[j];gap[v-1]=std::abs(year[v-1]-year[u-1]);
      queue.push_back(v);
    }
  }
  for(int j=0;j<n;++j) {
    if(keep[j] && parent[j]<0)stop("Retained node unreachable from root");
    if(!keep[j]){parent[j]=0;steps[j]=0;gap[j]=0;}
  }
  return List::create(_["link_record_id"]=parent,_["link_stage"]=steps,_["link_year_gap"]=gap);
}
