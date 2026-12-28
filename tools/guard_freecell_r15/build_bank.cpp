// Original offline FreeCell bank builder for Beaver Mayhem. No runtime solver.
// Cards are dealt by a uniform Fisher-Yates shuffle, then solved/filtered.
// A certificate is a sequence of the actual game's single-card moves.
#include <algorithm>
#include <array>
#include <cassert>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <iostream>
#include <numeric>
#include <queue>
#include <random>
#include <unordered_set>
#include <vector>
using namespace std;
using u8=uint8_t; using u64=uint64_t;
struct State { u8 col[8][52]{}, len[8]{}, free[4]{}, home[4]{}; }; // cards +1, 0=empty
struct Move {u8 src, index, dst;};
struct Node {State s; int parent; Move m; int depth;};
static int rankof(int c) { return (c-1)%13+1; }
static int suit(int c) { return (c-1)/13; }
static bool follows(int a,int b,int level) {return a&&b&&rankof(a)==rankof(b)+1&&(level==2?suit(a)==suit(b):(suit(a)%2)!=(suit(b)%2));}
static int cells(int level){return level==1?3:4;}
static int homes(const State& s){return accumulate(s.home,s.home+4,0);}
static int top(const State& s,int c){return c<8?(s.len[c]?s.col[c][s.len[c]-1]:0):s.free[c-8];}
static bool canhome(const State&s,int c){return c&&s.home[suit(c)]==rankof(c)-1;}
static State move(const State&s,Move m){State t=s; int c=top(s,m.src); if(m.src<8)--t.len[m.src];else t.free[m.src-8]=0;if(m.dst<8)t.col[m.dst][t.len[m.dst]++]=c;else if(m.dst<12)t.free[m.dst-8]=c;else t.home[m.dst-12]++;return t;}
static u64 mix(u64 a,u64 b){return (a^b)*1099511628211ULL;}
static u64 key(const State&s){u64 a[8];for(int c=0;c<8;c++){u64 h=1469598103934665603ULL;for(int i=0;i<s.len[c];i++)h=mix(h,s.col[c][i]);a[c]=h;}sort(a,a+8);u64 h=0xcbf29ce484222325ULL;for(u64 q:a)h=mix(h,q);array<u8,4> f;copy(s.free,s.free+4,f.begin());sort(f.begin(),f.end());for(auto x:f)h=mix(h,x);for(auto x:s.home)h=mix(h,x);return h;}
static int priority(const State&s,int depth,int level){int pts=homes(s),free=0,empt=0,broken=0,block=0,inversions=0;int home_depth[4]={0,0,0,0};for(int c=0;c<8;c++){if(!s.len[c])empt++;for(int i=0;i<s.len[c];i++){int v=s.col[c][i], r=rankof(v),u=suit(v);if(r==s.home[u]+1)home_depth[u]=s.len[c]-1-i;if(i+1<s.len[c]&&!follows(v,s.col[c][i+1],level))broken++;for(int j=i+1;j<s.len[c];j++)if(suit(s.col[c][j])==u&&rankof(s.col[c][j])>r)inversions++;}}
 for(int x:s.free)if(x==0)free++;for(auto x:home_depth)block+=x;
 return pts*75+empt*20+free*12-broken*7-block*6-inversions*4-depth;}
static vector<Move> solve(const State& start,int level,int limit){vector<Node> nodes;nodes.reserve(limit+128);unordered_set<u64> seen;seen.reserve(limit*1.3);priority_queue<pair<int,int>> q;nodes.push_back({start,-1,{},0});seen.insert(key(start));q.emplace(priority(start,0,level),0);
 while(!q.empty()&&(int)nodes.size()<limit){int at=q.top().second;q.pop();Node n=nodes[at];if(homes(n.s)==52){vector<Move> out;while(nodes[at].parent>=0){out.push_back(nodes[at].m);at=nodes[at].parent;}reverse(out.begin(),out.end());return out;}
  int emptycol=-1,emptyfree=-1;for(int c=0;c<8;c++)if(!n.s.len[c]){emptycol=c;break;}for(int c=0;c<cells(level);c++)if(!n.s.free[c]){emptyfree=c+8;break;}
  auto add=[&](int src,int dst){Move m={(u8)src,(u8)(src<8?n.s.len[src]-1:0),(u8)dst};State t=move(n.s,m);u64 h=key(t);if(!seen.insert(h).second)return;nodes.push_back({t,at,m,n.depth+1});q.emplace(priority(t,n.depth+1,level),(int)nodes.size()-1);};
  int safe=-1;for(int src=0;src<8+cells(level);src++){int c=top(n.s,src);if(!canhome(n.s,c))continue;int r=rankof(c);bool yes=level==2||r<=2; if(!yes){yes=true;for(int u=0;u<4;u++)if(u%2!=suit(c)%2&&n.s.home[u]<r-1)yes=false;}if(yes){safe=src;break;}}
  if(safe>=0){add(safe,12+suit(top(n.s,safe)));continue;}
  for(int src=0;src<8+cells(level);src++){int c=top(n.s,src);if(!c)continue;if(canhome(n.s,c))add(src,12+suit(c));for(int dst=0;dst<8;dst++)if(src!=dst&&follows(top(n.s,dst),c,level))add(src,dst);if(emptycol>=0&&!(src<8&&n.s.len[src]==1))add(src,emptycol);if(src<8&&emptyfree>=0)add(src,emptyfree);}
 }
 return {};}
// Count legal opening routes other than temporary cells: if zero, an actual
// first move into a cell is necessary, including multi-card moves,
// independently of any chosen solver.
static int opening_routes(const State&s,int level){int n=0;for(int i=0;i<8;i++){n+=canhome(s,top(s,i));for(int k=s.len[i]-1;k>=0&&s.len[i]-k<=1+cells(level);k--){int c=s.col[i][k];if(k+1<s.len[i]&&!follows(c,s.col[i][k+1],level))break;for(int j=0;j<8;j++)if(i!=j&&follows(top(s,j),c,level))n++;}}return n;}
static pair<int,int> aces(const State&s){int open=0,block=0;for(int i=0;i<8;i++)for(int j=0;j<s.len[i];j++)if(rankof(s.col[i][j])==1){open+=j==s.len[i]-1;block+=s.len[i]-1-j;}return {open,block};}
static bool filter(const State&s,int level){auto [o,b]=aces(s);if(level==0)return o>=1&&b<=10;if(level==1)return o<=1&&b>=10&&b<=20;if(level==2)return o==0&&b>=14&&opening_routes(s,level)==0;return false;}
static int cell_moves(const vector<Move>& p){int n=0;for(auto m:p)if(m.dst>=8&&m.dst<12)n++;return n;}
static int Peak(State s,const vector<Move>& p){int peak=0;for(auto m:p){s=move(s,m);peak=max(peak,(int)count_if(s.free,s.free+4,[](auto x){return x!=0;}));}return peak;}
static int main_impl(int level,int wanted,int limit,uint64_t seed){mt19937_64 rng(seed);int found=0,tries=0,tested=0;for(;found<wanted;tries++){array<int,52>a; iota(a.begin(),a.end(),1);shuffle(a.begin(),a.end(),rng);State s;for(int i=0,k=0;i<8;i++){s.len[i]=i<4?7:6;for(int j=0;j<s.len[i];j++)s.col[i][j]=a[k++];}if(!filter(s,level))continue;tested++;auto p=solve(s,level,limit);if(p.empty())continue;int c=cell_moves(p),peak=Peak(s,p);if(level==0&&(p.size()>100||c<1))continue;if(level==1&&(p.size()<80||p.size()>185||c<5||peak<2))continue;if(level==2&&(p.size()<125||p.size()>220||c<20||peak<4))continue;
 cerr<<"level="<<level<<" found="<<++found<<" tried="<<tries<<" solved="<<tested<<" len="<<p.size()<<" cell="<<c<<" peak="<<peak<<" routes="<<opening_routes(s,level)<<"\n";
 cout<<"[\"";for(int i=0;i<8;i++)for(int j=0;j<s.len[i];j++){int v=s.col[i][j]-1;cout<<"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"[v];}cout<<"\",\"";for(auto m:p){cout<<char('A'+m.src)<<char('A'+m.index)<<char('A'+m.dst);}cout<<"\", "<<c<<", "<<peak<<"],\n";cout.flush();}
 return 0;}
int main(int argc,char**argv){if(argc!=5)return 2;return main_impl(atoi(argv[1]),atoi(argv[2]),atoi(argv[3]),strtoull(argv[4],0,10));}
