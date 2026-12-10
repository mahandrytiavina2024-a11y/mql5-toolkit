//+------------------------------------------------------------------+
//|                                   SMC_Zones_Pro_Figures.mq5      |
//|  FIGURES CHARTISTES AUTOMATIQUES. Aucun calcul SMC. Aucun ordre. |
//|                                                                  |
//|  Compagnon de SMC_Zones_Pro : lit le meme export JSON            |
//|    <Common>\Files\SMC_Zones_Pro_<SYMBOLE>_<TF>.json              |
//|  et dessine ce qu'un trader trace a la main :                    |
//|    - lignes de tendance sur les sommets et sur les creux ;        |
//|    - triangle ascendant / descendant / symetrique ;              |
//|    - biseau, canal, elargissement ;                              |
//|    - double sommet / double creux avec ligne de cou.             |
//|                                                                  |
//|  Methode (Trendoscope / pratique institutionnelle) :             |
//|    1. on prend les N derniers pivots CONFIRMES du JSON            |
//|       (pivots fractals, non repeints par construction) ;         |
//|    2. sur chaque cote on ajuste une droite par moindres carres    |
//|       (les sommets pour la droite haute, les creux pour la basse) |
//|       --- une droite qui passe par deux extremes seulement ne     |
//|       decrit jamais le 3e pivot, d'ou l'ajustement ;             |
//|    3. le couloir est valide si la droite haute reste au-dessus    |
//|       des creux et la droite basse sous les sommets ;             |
//|    4. classification par les pentes normalisees en ATR.          |
//|                                                                  |
//|  HONNETETE : l'ecart maximal des pivots a leur droite est affiche |
//|  en ATR dans le bandeau. Les droites sont pleines quand la figure |
//|  est nette, pointillees quand elle est approximative, et la forme |
//|  remplie n'est dessinee que si la figure est nette.               |
//|                                                                  |
//|  AIDE A LA DECISION (visuel seulement, aucun ordre, aucun TP/SL)  |
//|    - fleche pleine : cloture qui casse une droite de la figure ;  |
//|    - point : barre qui vient tester une droite et cloture dedans  |
//|      (zone de reaction, c'est a vous de juger si vous entrez) ;   |
//|    - bandeau : ou se trouve le prix dans le canal, en % et en     |
//|      ATR jusqu'a chaque droite, plus la largeur du canal.         |
//|                                                                  |
//|  Le zigzag repeint sa derniere jambe : ici tout part de pivots    |
//|  deja confirmes, donc un motif valide ne se deplace plus.        |
//|  Prefixe des objets : S5F_                                        |
//+------------------------------------------------------------------+
#property copyright   "SMC Zones Pro"
#property version     "1.12"
#property description "Figures chartistes automatiques (tendance, triangles, biseaux, canaux, doubles)"
#property description "construites sur les pivots confirmes de SMC_Zones_Pro. Lecture seule du JSON."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

#define PFX "S5F_"

//+------------------------------------------------------------------+
//| PARAMETRES                                                       |
//+------------------------------------------------------------------+
input group "=== Source (lecture seule) ==="
input string InpPrefix     = "SMC_Zones_Pro"; // Prefixe des fichiers JSON
input int    InpRefreshMs  = 2000;            // Rafraichissement (ms)
input int    InpMaxAgeSec  = 120;             // Age maximal des donnees (s)

enum ENUM_FITMODE
  {
   FIT_LSQ_ROBUST=0, // Moindres carres + pivot isole ecarte
   FIT_THEIL_SEN=1   // Mediane des pentes (Theil-Sen)
  };

input group "=== Figures ==="
input int    InpPivots     = 5;      // Pivots utilises (4 a 10)
input int    InpMaxDrop    = 1;      // Pivots isoles ecartes par cote (0-2)
input ENUM_FITMODE InpFitMode = FIT_LSQ_ROBUST; // Ajustement des droites
input bool   InpAutoPreset = true;   // Seuils auto selon le timeframe
input bool   InpShowLines  = true;   // Tracer les deux droites
input bool   InpShowShape  = true;   // Remplir la forme (triangle / biseau)
input bool   InpShowChannel= true;   // Canal et elargissement
input bool   InpShowDouble = true;   // Double sommet / double creux
input int    InpExtendBars = 20;     // Extension a droite (barres)
input double InpTolATR     = 0.75;   // Ecart tolere pour une figure nette (x ATR)
input double InpFlatATR    = 0.02;   // Pente consideree plate (x ATR par barre)
input double InpParATR     = 0.01;   // Ecart de pentes = paralleles (x ATR par barre)

input group "=== Aide a la decision (visuel, pas un signal) ==="
input bool   InpShowBreak  = true;   // Marquer les cassures de droite
input double InpBreakATR   = 0.15;   // Depassement mini d'une cassure (x ATR)
input bool   InpShowTouch  = true;   // Marquer les contacts / rebonds
input double InpTouchATR   = 0.20;   // Distance d'un contact a la droite (x ATR)
input bool   InpAlertBreak = true;   // Alerte sur une cassure toute fraiche

input group "=== Affichage ==="
input color  InpLineColor  = C'0,170,180';    // Droites
input color  InpFillColor  = C'0,140,160';    // Remplissage de la forme
input int    InpFillOpacity= 14;              // Opacite du remplissage (5-95 %)
input color  InpBullColor  = C'0,200,210';    // Biais haussier
input color  InpBearColor  = clrOrangeRed;    // Biais baissier
input bool   InpShowPanel  = true;            // Bandeau d'etat

//+------------------------------------------------------------------+
//| ETAT                                                             |
//+------------------------------------------------------------------+
struct SPiv
  {
   datetime t;
   double   p;
   bool     hi;
  };

SPiv     g_piv[];
string   g_sig="";
string   g_pattern="";
double   g_quality=0.0;
int      g_dropped=0;
int      g_used=0;
int      g_total=0;
double   g_tol=0.75;
int      g_keep=5;
// droites retenues pour l'aide a la decision (prix = a + b*(t-t0)/TF)
double   g_au=0.0;
double   g_bu=0.0;
double   g_ad=0.0;
double   g_bd=0.0;
long     g_t0=0;
bool     g_lines=false;
datetime g_alertBrkT=0;

//+------------------------------------------------------------------+
//| JSON minimaliste                                                 |
//+------------------------------------------------------------------+
int JFind(const string &js,const string &key,const int from=0)
  {
   string pat="\""+key+"\"";
   int p=StringFind(js,pat,from);
   if(p<0)
      return -1;
   return StringFind(js,":",p+StringLen(pat));
  }

string JVal(const string &js,const string &key,const int from=0)
  {
   int c=JFind(js,key,from);
   if(c<0)
      return "";
   int len=StringLen(js);
   int i=c+1;
   while(i<len)
     {
      ushort ch=StringGetCharacter(js,i);
      if(ch==' '||ch=='\t'||ch=='\r'||ch=='\n')
         i++;
      else
         break;
     }
   if(i>=len)
      return "";
   if(StringGetCharacter(js,i)=='"')
     {
      int e=StringFind(js,"\"",i+1);
      if(e<0)
         return "";
      return StringSubstr(js,i+1,e-i-1);
     }
   int e2=i;
   while(e2<len)
     {
      ushort ch=StringGetCharacter(js,e2);
      if(ch==','||ch=='}'||ch==']'||ch=='\r'||ch=='\n')
         break;
      e2++;
     }
   string v=StringSubstr(js,i,e2-i);
   StringTrimLeft(v);
   StringTrimRight(v);
   return v;
  }

double JNum(const string &js,const string &key,const double def=0.0,const int from=0)
  {
   string v=JVal(js,key,from);
   if(StringLen(v)==0)
      return def;
   return StringToDouble(v);
  }

bool JObj(const string &js,const string &key,string &out)
  {
   out="";
   int c=JFind(js,key);
   if(c<0)
      return false;
   int s=StringFind(js,"{",c);
   if(s<0)
      return false;
   int len=StringLen(js);
   int depth=0;
   bool inStr=false;
   for(int i=s;i<len;i++)
     {
      ushort ch=StringGetCharacter(js,i);
      if(ch=='"')
        {
         inStr=!inStr;
         continue;
        }
      if(inStr)
         continue;
      if(ch=='{')
         depth++;
      else
         if(ch=='}')
           {
            depth--;
            if(depth==0)
              {
               out=StringSubstr(js,s,i-s+1);
               return true;
              }
           }
     }
   return false;
  }

bool JArr(const string &js,const string &key,string &items[])
  {
   ArrayResize(items,0);
   int c=JFind(js,key);
   if(c<0)
      return false;
   int s=StringFind(js,"[",c);
   if(s<0)
      return false;
   int len=StringLen(js);
   int depth=0;
   int st=-1;
   bool inStr=false;
   for(int i=s;i<len;i++)
     {
      ushort ch=StringGetCharacter(js,i);
      if(ch=='"')
        {
         inStr=!inStr;
         continue;
        }
      if(inStr)
         continue;
      if(ch=='{')
        {
         if(depth==0)
            st=i;
         depth++;
        }
      else
         if(ch=='}')
           {
            depth--;
            if(depth==0 && st>=0)
              {
               int k=ArraySize(items);
               ArrayResize(items,k+1);
               items[k]=StringSubstr(js,st,i-st+1);
               st=-1;
              }
           }
         else
            if(ch==']' && depth==0)
               break;
     }
   return(ArraySize(items)>0);
  }

//+------------------------------------------------------------------+
//| Couleur pre-melangee au fond (MT5 n'a pas d'alpha)               |
//+------------------------------------------------------------------+
color MixToBG(const color fg,int pct)
  {
   int p=(int)MathMax(5,MathMin(95,pct));
   int bg=(int)ChartGetInteger(0,CHART_COLOR_BACKGROUND);
   int f=(int)fg;
   int r1=f&0xFF,  g1=(f>>8)&0xFF,  b1=(f>>16)&0xFF;
   int r2=bg&0xFF, g2=(bg>>8)&0xFF, b2=(bg>>16)&0xFF;
   int r=(r1*p+r2*(100-p))/100;
   int g=(g1*p+g2*(100-p))/100;
   int b=(b1*p+b2*(100-p))/100;
   return((color)(r|(g<<8)|(b<<16)));
  }

//+------------------------------------------------------------------+
//| Outils graphiques                                                |
//+------------------------------------------------------------------+
void Base(const string nm)
  {
   ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,nm,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,nm,OBJPROP_HIDDEN,true);
  }

void Line(const string nm,const datetime t1,const double p1,const datetime t2,const double p2,
          const color c,const int style,const int width)
  {
   if(ObjectFind(0,nm)<0)
      ObjectCreate(0,nm,OBJ_TREND,0,t1,p1,t2,p2);
   ObjectMove(0,nm,0,t1,p1);
   ObjectMove(0,nm,1,t2,p2);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,(long)c);
   ObjectSetInteger(0,nm,OBJPROP_STYLE,style);
   ObjectSetInteger(0,nm,OBJPROP_WIDTH,width);
   ObjectSetInteger(0,nm,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,nm,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(0,nm,OBJPROP_BACK,false);
   Base(nm);
  }

void Tri(const string nm,const datetime t1,const double p1,const datetime t2,const double p2,
         const datetime t3,const double p3,const color c)
  {
   if(ObjectFind(0,nm)<0)
      ObjectCreate(0,nm,OBJ_TRIANGLE,0,t1,p1,t2,p2,t3,p3);
   ObjectMove(0,nm,0,t1,p1);
   ObjectMove(0,nm,1,t2,p2);
   ObjectMove(0,nm,2,t3,p3);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,(long)MixToBG(c,InpFillOpacity));
   ObjectSetInteger(0,nm,OBJPROP_FILL,true);
   ObjectSetInteger(0,nm,OBJPROP_BACK,true);
   Base(nm);
  }

void Text(const string nm,const datetime t,const double p,const string s,const color c,
          const int size,const ENUM_ANCHOR_POINT anc)
  {
   if(ObjectFind(0,nm)<0)
      ObjectCreate(0,nm,OBJ_TEXT,0,t,p);
   ObjectMove(0,nm,0,t,p);
   ObjectSetString(0,nm,OBJPROP_TEXT,s);
   ObjectSetString(0,nm,OBJPROP_FONT,"Arial");
   ObjectSetInteger(0,nm,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,(long)c);
   ObjectSetInteger(0,nm,OBJPROP_ANCHOR,anc);
   ObjectSetInteger(0,nm,OBJPROP_BACK,false);
   Base(nm);
  }

void Label(const string nm,const string s,const color c,const int y)
  {
   if(ObjectFind(0,nm)<0)
      ObjectCreate(0,nm,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,nm,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
   ObjectSetInteger(0,nm,OBJPROP_XDISTANCE,12);
   ObjectSetInteger(0,nm,OBJPROP_YDISTANCE,y);
   ObjectSetString(0,nm,OBJPROP_TEXT,s);
   ObjectSetString(0,nm,OBJPROP_FONT,"Consolas");
   ObjectSetInteger(0,nm,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,(long)c);
   ObjectSetInteger(0,nm,OBJPROP_BACK,false);
   Base(nm);
  }

void Marker(const string nm,const datetime t,const double p,const int code,const color c)
  {
   if(ObjectFind(0,nm)<0)
      ObjectCreate(0,nm,OBJ_ARROW,0,t,p);
   ObjectMove(0,nm,0,t,p);
   ObjectSetInteger(0,nm,OBJPROP_ARROWCODE,code);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,(long)c);
   ObjectSetInteger(0,nm,OBJPROP_WIDTH,1);
   ObjectSetInteger(0,nm,OBJPROP_BACK,false);
   Base(nm);
  }

void Clear()
  {
   int total=ObjectsTotal(0,-1,-1);
   for(int i=total-1;i>=0;i--)
     {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,PFX)==0)
         ObjectDelete(0,nm);
     }
  }

//+------------------------------------------------------------------+
//| Chargement des pivots confirmes du JSON                          |
//+------------------------------------------------------------------+
int LoadPivots(const string &js,const int maxKeep)
  {
   ArrayResize(g_piv,0);
   string sw[];
   if(!JArr(js,"swings_swing",sw))
      return(0);

   int n=ArraySize(sw);
   int from=MathMax(0,n-maxKeep);
   for(int i=from;i<n;i++)
     {
      datetime t=(datetime)StringToTime(JVal(sw[i],"t"));
      double p=JNum(sw[i],"price",0.0);
      string ty=JVal(sw[i],"type");
      if(t<=0 || p<=0.0)
         continue;
      bool hi=(ty=="HH" || ty=="LH");
      if(ty!="HH" && ty!="LH" && ty!="HL" && ty!="LL")
         continue;
      int k=ArraySize(g_piv);
      ArrayResize(g_piv,k+1);
      g_piv[k].t=t;
      g_piv[k].p=p;
      g_piv[k].hi=hi;
     }
   return(ArraySize(g_piv));
  }

//+------------------------------------------------------------------+
//| Compactage en zigzag alterne                                     |
//|  swings_swing n'est pas alterne : on peut avoir HH puis LH.      |
//|  On fusionne les pivots consecutifs de meme nature en gardant    |
//|  l'extreme (sommet le plus haut / creux le plus bas), puis on    |
//|  ne garde que les <keep> derniers.                               |
//+------------------------------------------------------------------+
void CompactZigzag(const int keep)
  {
   int n=ArraySize(g_piv);
   if(n==0)
      return;

   SPiv out[];
   ArrayResize(out,0);
   for(int i=0;i<n;i++)
     {
      int m=ArraySize(out);
      if(m==0)
        {
         ArrayResize(out,1);
         out[0]=g_piv[i];
         continue;
        }
      if(out[m-1].hi==g_piv[i].hi)
        {
         bool better=g_piv[i].hi?(g_piv[i].p>out[m-1].p):(g_piv[i].p<out[m-1].p);
         if(better)
            out[m-1]=g_piv[i];
        }
      else
        {
         ArrayResize(out,m+1);
         out[m]=g_piv[i];
        }
     }

   int total=ArraySize(out);
   int from=MathMax(0,total-keep);
   ArrayResize(g_piv,0);
   for(int i=from;i<total;i++)
     {
      int k=ArraySize(g_piv);
      ArrayResize(g_piv,k+1);
      g_piv[k]=out[i];
     }
  }

//+------------------------------------------------------------------+
//| DETECTION                                                        |
//+------------------------------------------------------------------+
// Ajustement lineaire (moindres carres) des pivots d'un cote.
//   prix = a + b * (t - t0) / PeriodSeconds()
//   w    = ecart maximal d'un pivot a la droite (en prix)
bool FitSide(const int &idx[],const int cnt,const long t0,
             double &a,double &b,double &w)
  {
   a=0.0;
   b=0.0;
   w=0.0;
   if(cnt<2)
      return(false);
   double per=(double)PeriodSeconds();
   if(per<=0.0)
      return(false);
   double n=(double)cnt,sx=0.0,sy=0.0,sxx=0.0,sxy=0.0;
   for(int k=0;k<cnt;k++)
     {
      double x=(double)((long)g_piv[idx[k]].t-t0)/per;
      double y=g_piv[idx[k]].p;
      sx+=x;
      sy+=y;
      sxx+=x*x;
      sxy+=x*y;
     }
   double den=n*sxx-sx*sx;
   if(MathAbs(den)<1e-12)
      return(false);
   b=(n*sxy-sx*sy)/den;
   a=(sy-b*sx)/n;
   for(int k=0;k<cnt;k++)
     {
      double x=(double)((long)g_piv[idx[k]].t-t0)/per;
      double e=MathAbs(a+b*x-g_piv[idx[k]].p);
      if(e>w)
         w=e;
     }
   return(true);
  }

double FitAt(const double a,const double b,const long t0,const datetime t)
  {
   double per=(double)PeriodSeconds();
   if(per<=0.0)
      return(a);
   return(a+b*(double)((long)t-t0)/per);
  }

// Theil-Sen : pente = mediane des pentes de toutes les paires de pivots,
// ordonnee = mediane des ordonnees. Insensible a un pivot aberrant, et on
// n'ecarte personne : l'ecart affiche reste mesure sur TOUS les pivots.
bool FitSideTS(const int &idx[],const int cnt,const long t0,
               double &a,double &b,double &w)
  {
   a=0.0;
   b=0.0;
   w=0.0;
   if(cnt<2)
      return(false);
   double per=(double)PeriodSeconds();
   if(per<=0.0)
      return(false);

   double sl[];
   ArrayResize(sl,0);
   for(int i=0;i<cnt;i++)
      for(int j=i+1;j<cnt;j++)
        {
         double xi=(double)((long)g_piv[idx[i]].t-t0)/per;
         double xj=(double)((long)g_piv[idx[j]].t-t0)/per;
         double dx=xj-xi;
         if(MathAbs(dx)<1e-9)
            continue;
         int m=ArraySize(sl);
         ArrayResize(sl,m+1);
         sl[m]=(g_piv[idx[j]].p-g_piv[idx[i]].p)/dx;
        }
   int ms=ArraySize(sl);
   if(ms<1)
      return(false);
   ArraySort(sl);
   b=(ms%2==1?sl[ms/2]:0.5*(sl[ms/2-1]+sl[ms/2]));

   double it[];
   ArrayResize(it,cnt);
   for(int i=0;i<cnt;i++)
     {
      double x=(double)((long)g_piv[idx[i]].t-t0)/per;
      it[i]=g_piv[idx[i]].p-b*x;
     }
   ArraySort(it);
   a=(cnt%2==1?it[cnt/2]:0.5*(it[cnt/2-1]+it[cnt/2]));

   for(int i=0;i<cnt;i++)
     {
      double x=(double)((long)g_piv[idx[i]].t-t0)/per;
      double e=MathAbs(a+b*x-g_piv[idx[i]].p);
      if(e>w)
         w=e;
     }
   return(true);
  }

// Rang (dans idx) du pivot le plus eloigne de la droite ajustee.
int WorstPivot(const int &idx[],const int cnt,const long t0,
               const double a,const double b)
  {
   double per=(double)PeriodSeconds();
   if(per<=0.0)
      return(-1);
   int worst=-1;
   double wmax=-1.0;
   for(int k=0;k<cnt;k++)
     {
      double x=(double)((long)g_piv[idx[k]].t-t0)/per;
      double e=MathAbs(a+b*x-g_piv[idx[k]].p);
      if(e>wmax)
        {
         wmax=e;
         worst=k;
        }
     }
   return(worst);
  }

// Retire idx[pos] en conservant l'ordre des autres pivots.
void DropIndex(int &idx[],const int cnt,const int pos)
  {
   int tmp[];
   ArrayResize(tmp,0);
   for(int k=0;k<cnt;k++)
     {
      if(k==pos)
         continue;
      int m=ArraySize(tmp);
      ArrayResize(tmp,m+1);
      tmp[m]=idx[k];
     }
   int m2=ArraySize(tmp);
   ArrayResize(idx,m2);
   for(int k=0;k<m2;k++)
      idx[k]=tmp[k];
  }

void DrawFigures(const string &js,const double atr,const datetime tr)
  {
   int keep=(int)MathMax(4,MathMin(10,g_keep));
   LoadPivots(js,keep*4+8);
   CompactZigzag(keep);

   int n=ArraySize(g_piv);
   if(n<4 || atr<=0.0)
      return;

   int uh[],dl[];
   ArrayResize(uh,0);
   ArrayResize(dl,0);
   for(int i=0;i<n;i++)
     {
      int k;
      if(g_piv[i].hi)
        {
         k=ArraySize(uh);
         ArrayResize(uh,k+1);
         uh[k]=i;
        }
      else
        {
         k=ArraySize(dl);
         ArrayResize(dl,k+1);
         dl[k]=i;
        }
     }
   if(ArraySize(uh)<2 || ArraySize(dl)<2)
      return;

   long t0=(long)g_piv[0].t;
   double au=0.0,bu=0.0,wu=0.0,ad=0.0,bd=0.0,wd=0.0;
   int usedU=ArraySize(uh),usedD=ArraySize(dl);
   if(InpFitMode==FIT_THEIL_SEN)
     {
      if(!FitSideTS(uh,usedU,t0,au,bu,wu))
         return;
      if(!FitSideTS(dl,usedD,t0,ad,bd,wd))
         return;
     }
   else
     {
      if(!FitSide(uh,usedU,t0,au,bu,wu))
         return;
      if(!FitSide(dl,usedD,t0,ad,bd,wd))
         return;

   // ROBUSTESSE : un pivot isole ne doit pas tirer la droite.
   // On ecarte le pivot le plus deviant tant qu'il reste au moins 2 pivots
   // sur ce cote, que l'ecart depasse InpTolATR et qu'il reste des tirages.
   int maxDrop=(int)MathMax(0,MathMin(2,InpMaxDrop));
   for(int pass=0;pass<maxDrop && usedU>2;pass++)
     {
      if(wu<=g_tol*atr)
         break;
      int worstU=WorstPivot(uh,usedU,t0,au,bu);
      if(worstU<0)
         break;
      DropIndex(uh,usedU,worstU);
      usedU=ArraySize(uh);
      g_dropped++;
      if(!FitSide(uh,usedU,t0,au,bu,wu))
         return;
     }
   for(int pass=0;pass<maxDrop && usedD>2;pass++)
     {
      if(wd<=g_tol*atr)
         break;
      int worstD=WorstPivot(dl,usedD,t0,ad,bd);
      if(worstD<0)
         break;
      DropIndex(dl,usedD,worstD);
      usedD=ArraySize(dl);
      g_dropped++;
      if(!FitSide(dl,usedD,t0,ad,bd,wd))
         return;
     }
     }

   // tracabilite : combien de pivots portent reellement les droites
   g_used=usedU+usedD;
   g_total=n;

   // validation : le couloir ne doit pas etre traversé par les pivots
   for(int i=0;i<n;i++)
     {
      double up=FitAt(au,bu,t0,g_piv[i].t);
      double dn=FitAt(ad,bd,t0,g_piv[i].t);
      if(g_piv[i].hi && dn>g_piv[i].p+0.05*atr)
         return;
      if(!g_piv[i].hi && up<g_piv[i].p-0.05*atr)
         return;
     }
   double gapStart=FitAt(au,bu,t0,g_piv[0].t)-FitAt(ad,bd,t0,g_piv[0].t);
   double gapEnd=FitAt(au,bu,t0,g_piv[n-1].t)-FitAt(ad,bd,t0,g_piv[n-1].t);
   if(gapStart<=0.0 || gapEnd<=0.0)
      return;

   // droites retenues : servent aussi aux reperes visuels et au bandeau
   g_au=au;
   g_bu=bu;
   g_ad=ad;
   g_bd=bd;
   g_t0=t0;
   g_lines=true;

   // classification par les pentes, normalisees en ATR par barre
   double denom=(atr>0.0?atr:1.0);
   double nu=bu/denom;
   double nd=bd/denom;
   double quality=MathMax(wu,wd)/denom;
   double flat=InpFlatATR;

   string name="";
   color  col=InpLineColor;
   bool   filled=false;

   if(nu<-flat && nd>flat)
     {
      name="TRIANGLE SYMETRIQUE";
      filled=true;
      col=InpLineColor;
     }
   else
      if(MathAbs(nu)<=flat && nd>flat)
        {
         name="TRIANGLE ASCENDANT";
         filled=true;
         col=InpBullColor;
        }
      else
         if(nu<-flat && MathAbs(nd)<=flat)
           {
            name="TRIANGLE DESCENDANT";
            filled=true;
            col=InpBearColor;
           }
         else
            if(nu>flat && nd>flat)
              {
               if(nu<nd-InpParATR)
                 {
                  name="BISEAU ASCENDANT";
                  filled=true;
                  col=InpBullColor;
                 }
               else
                  if(MathAbs(nu-nd)<=InpParATR)
                    {
                     name="CANAL ASCENDANT";
                     col=InpBullColor;
                    }
                  else
                    {
                     name="CANAL ELARGI (haussier)";
                     col=InpLineColor;
                    }
              }
            else
               if(nu<-flat && nd<-flat)
                 {
                  if(nu>nd+InpParATR)
                    {
                     name="BISEAU DESCENDANT";
                     filled=true;
                     col=InpBearColor;
                    }
                  else
                     if(MathAbs(nu-nd)<=InpParATR)
                       {
                        name="CANAL DESCENDANT";
                        col=InpBearColor;
                       }
                     else
                       {
                        name="CANAL ELARGI (baissier)";
                        col=InpLineColor;
                       }
                 }
               else
                  if(nu>flat && nd<-flat)
                    {
                     name="ELARGISSEMENT";
                     col=InpLineColor;
                    }

   g_quality=quality;
   if(StringLen(name)==0)
      return;
   if(!InpShowChannel && (StringFind(name,"CANAL")>=0 || StringFind(name,"ELARGISSEMENT")>=0))
      return;

   bool clean=(quality<=g_tol);
   g_pattern=name;

   long tStartL=(long)g_piv[uh[0]].t;
   if((long)g_piv[dl[0]].t<tStartL)
      tStartL=(long)g_piv[dl[0]].t;
   datetime tStart=(datetime)tStartL;
   double upStart=FitAt(au,bu,t0,tStart);
   double dnStart=FitAt(ad,bd,t0,tStart);

   if(InpShowLines)
     {
      int style=(clean?STYLE_SOLID:STYLE_DASH);
      Line(PFX+"UP",tStart,upStart,tr,FitAt(au,bu,t0,tr),col,style,1);
      Line(PFX+"DN",tStart,dnStart,tr,FitAt(ad,bd,t0,tr),col,style,1);
     }

   // forme remplie seulement si la figure est nette et convergente
   if(InpShowShape && filled && clean && MathAbs(bu-bd)>0.0)
     {
      double xApex=(ad-au)/(bu-bd);
      double xStart=(double)(tStartL-t0)/(double)PeriodSeconds();
      if(xApex>xStart && xApex-xStart<400.0)
        {
         datetime tApex=(datetime)(t0+(long)(xApex*(double)PeriodSeconds()));
         Tri(PFX+"FORM",tStart,upStart,tStart,dnStart,tApex,FitAt(au,bu,t0,tApex),col);
        }
     }

   string lbl=name;
   if(!clean)
      lbl+=" (approx.)";
   datetime tLbl=g_piv[n-1].t;
   double pLbl=MathMax(FitAt(au,bu,t0,tLbl),FitAt(ad,bd,t0,tLbl));
   Text(PFX+"NAME",tLbl,pLbl," "+lbl,col,8,ANCHOR_LEFT_LOWER);
  }

//+------------------------------------------------------------------+
//| Doubles sommets / creux issus des egalites de SMC_Zones_Pro      |
//+------------------------------------------------------------------+
void DrawDoubles(const string &js,const double atr,const datetime tr)
  {
   string liq="";
   if(!JObj(js,"liquidity",liq))
      return;
   string eqs[];
   if(!JArr(liq,"eqh_eql",eqs))
      return;
   double tol=MathMax(g_tol*atr,_Point*2);
   int n=ArraySize(eqs);
   int shown=0;
   for(int i=n-1;i>=0 && shown<2;i--)
     {
      string ty=JVal(eqs[i],"type");
      datetime ta=(datetime)StringToTime(JVal(eqs[i],"t"));
      double pa=JNum(eqs[i],"price_a",0.0);
      double pb=JNum(eqs[i],"price_b",0.0);
      if(ta<=0 || pa<=0.0 || pb<=0.0)
         continue;
      if(MathAbs(pa-pb)>tol)
         continue;

      bool top=(ty=="EQH");
      double lvl=(pa+pb)/2.0;
      Line(PFX+"DBL_"+IntegerToString(i),ta,lvl,tr,lvl,top?InpBearColor:InpBullColor,STYLE_DASH,1);
      Text(PFX+"DBLT_"+IntegerToString(i),tr,lvl,
           top?" DOUBLE SOMMET":" DOUBLE CREUX",top?InpBearColor:InpBullColor,7,
           top?ANCHOR_LEFT_LOWER:ANCHOR_LEFT_UPPER);
      shown++;
     }
  }

//+------------------------------------------------------------------+
//| Reperes visuels sur les barres : cassures et contacts            |
//+------------------------------------------------------------------+
// Rien n'est predit ici : on ne marque que ce qui est deja cloture.
void DrawEvents(const double atr)
  {
   if(!g_lines || atr<=0.0)
      return;
   int bars=(int)MathMin(90,Bars(_Symbol,_Period)-2);
   if(bars<5)
      return;

   datetime tm[];
   double   hi[],lo[],cl[];
   // index 0 = barre fermee la plus recente (comme sur le graphique)
   ArraySetAsSeries(tm,true);
   ArraySetAsSeries(hi,true);
   ArraySetAsSeries(lo,true);
   ArraySetAsSeries(cl,true);
   if(CopyTime(_Symbol,_Period,1,bars,tm)<=0)
      return;
   if(CopyHigh(_Symbol,_Period,1,bars,hi)<=0)
      return;
   if(CopyLow(_Symbol,_Period,1,bars,lo)<=0)
      return;
   if(CopyClose(_Symbol,_Period,1,bars,cl)<=0)
      return;

   int nbBrkU=0,nbBrkD=0,nbTchU=0,nbTchD=0;
   datetime newestBrk=0;
   int newestDir=0,newestJ=999;
   for(int j=1;j<bars-1;j++)
     {
      double up=FitAt(g_au,g_bu,g_t0,tm[j]);
      double dn=FitAt(g_ad,g_bd,g_t0,tm[j]);
      double upO=FitAt(g_au,g_bu,g_t0,tm[j+1]);
      double dnO=FitAt(g_ad,g_bd,g_t0,tm[j+1]);

      // cassure : la cloture sort de la droite, la barre precedente etait dedans
      if(InpShowBreak)
        {
         if(nbBrkU<3 && cl[j]>up+InpBreakATR*atr && cl[j+1]<=upO)
           {
            if(j<newestJ)
              {
               newestJ=j;
               newestBrk=tm[j];
               newestDir=1;
              }
            Marker(PFX+"BRKU_"+IntegerToString(j),tm[j],lo[j]-0.6*atr,233,InpBullColor);
            if(nbBrkU==0)
               Text(PFX+"BRKUT",tm[j],lo[j]-0.6*atr," cassure haut",InpBullColor,7,ANCHOR_RIGHT_UPPER);
            nbBrkU++;
           }
         if(nbBrkD<3 && cl[j]<dn-InpBreakATR*atr && cl[j+1]>=dnO)
           {
            if(j<newestJ)
              {
               newestJ=j;
               newestBrk=tm[j];
               newestDir=-1;
              }
            Marker(PFX+"BRKD_"+IntegerToString(j),tm[j],hi[j]+0.6*atr,234,InpBearColor);
            if(nbBrkD==0)
               Text(PFX+"BRKDT",tm[j],hi[j]+0.6*atr," cassure bas",InpBearColor,7,ANCHOR_RIGHT_LOWER);
            nbBrkD++;
           }
        }

      // contact : la barre touche la droite et cloture du bon cote
      if(InpShowTouch)
        {
         if(nbTchU<4 && lo[j]<=dn+InpTouchATR*atr && lo[j]>=dn-InpTouchATR*atr && cl[j]>dn)
           {
            Marker(PFX+"TCHU_"+IntegerToString(j),tm[j],lo[j]-0.22*atr,159,InpBullColor);
            nbTchU++;
           }
         if(nbTchD<4 && hi[j]>=up-InpTouchATR*atr && hi[j]<=up+InpTouchATR*atr && cl[j]<up)
           {
            Marker(PFX+"TCHD_"+IntegerToString(j),tm[j],hi[j]+0.22*atr,159,InpBearColor);
            nbTchD++;
           }
        }
     }

   // Une seule alerte, sur une cassure des deux dernieres barres.
   if(InpAlertBreak && newestBrk>0 && newestJ<=2 && newestBrk!=g_alertBrkT)
     {
      g_alertBrkT=newestBrk;
      string msg="SMC "+_Symbol+" "+EnumToString((ENUM_TIMEFRAMES)_Period)+" : cassure "+
                 (newestDir>0?"HAUTE":"BASSE")+" de la droite"+
                 (StringLen(g_pattern)>0?(" ("+g_pattern+")"):"")+" a "+
                 TimeToString(newestBrk,TIME_DATE|TIME_MINUTES)+" - a vous de juger";
      Alert(msg);
     }
  }

//+------------------------------------------------------------------+
//| Presets par timeframe                                            |
//+------------------------------------------------------------------+
// Calibration faite sur les exports reels : plus le timeframe est grand,
// plus les pivots sont propres. On adapte donc pivots et tolerance.
void ApplyPreset()
  {
   g_tol=InpTolATR;
   g_keep=InpPivots;
   if(!InpAutoPreset)
      return;
   switch((ENUM_TIMEFRAMES)Period())
     {
      case PERIOD_M1:
      case PERIOD_M2:
      case PERIOD_M3:
      case PERIOD_M4:
      case PERIOD_M5:
      case PERIOD_M6:
      case PERIOD_M10:
      case PERIOD_M12:
         g_keep=6;
         g_tol=1.30;
         break;
      case PERIOD_M15:
      case PERIOD_M20:
         g_keep=5;
         g_tol=1.00;
         break;
      case PERIOD_M30:
         g_keep=5;
         g_tol=0.85;
         break;
      case PERIOD_H1:
         g_keep=5;
         g_tol=0.75;
         break;
      case PERIOD_H2:
      case PERIOD_H3:
      case PERIOD_H4:
         g_keep=5;
         g_tol=0.55;
         break;
      default:
         g_keep=4;
         g_tol=0.50;
         break;
     }
  }

//+------------------------------------------------------------------+
//| Boucle                                                           |
//+------------------------------------------------------------------+
void ReadAndDraw(const bool force=false)
  {
   string fn=InpPrefix+"_"+_Symbol+"_"+EnumToString((ENUM_TIMEFRAMES)_Period)+".json";
   int h=FileOpen(fn,FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE)
     {
      if(g_sig!="MISSING" || force)
        {
         Clear();
         Label(PFX+"ST","JSON absent : "+fn,clrOrangeRed,46);
         ChartRedraw(0);
         g_sig="MISSING";
        }
      return;
     }

   string js="";
   while(!FileIsEnding(h))
      js+=FileReadString(h);
   FileClose(h);
   if(StringLen(js)<50)
      return;

   datetime srvT=StringToTime(JVal(js,"server_time"));
   int age=(int)((long)TimeCurrent()-(long)srvT);
   bool stale=(srvT<=0 || age>InpMaxAgeSec);

   string sig=JVal(js,"server_time")+"|"+JVal(js,"last_bar")+"|"+(stale?"S":"F")+"|"+
               IntegerToString(g_keep)+"|"+IntegerToString((int)MathRound(g_tol*100.0));
   if(sig==g_sig && !force)
      return;
   g_sig=sig;

   Clear();
   g_pattern="";
   g_quality=0.0;
   g_dropped=0;
   g_used=0;
   g_total=0;
   g_lines=false;

         if(stale)
     {
      string lb=JVal(js,"last_bar");
      Label(PFX+"ST","MARCHE FERME / DONNEES FIGEES"+
            (StringLen(lb)>0?(" - derniere barre "+lb):""),clrOrangeRed,46);
      ChartRedraw(0);
      return;
     }

   double atr=JNum(js,"atr",0.0);
   ApplyPreset();
   datetime tr=(datetime)((long)TimeCurrent()+(long)InpExtendBars*PeriodSeconds());

   DrawFigures(js,atr,tr);
   DrawEvents(atr);
   if(InpShowDouble)
      DrawDoubles(js,atr,tr);

   if(InpShowPanel)
     {
      string st=_Symbol+" "+EnumToString((ENUM_TIMEFRAMES)_Period)+"  |  ";
      if(StringLen(g_pattern)==0)
         st+="aucune figure exploitable";
      else
        {
         st+=g_pattern+"  |  ecart "+DoubleToString(g_quality,2)+" ATR";
         if(g_dropped>0)
            st+=" sur "+IntegerToString(g_used)+"/"+IntegerToString(g_total)+
                " pivots ("+IntegerToString(g_dropped)+" isole ecarte)";
         else
            st+=(g_quality<=g_tol?" (nette)":" (approximative)");
        }
      // position du prix dans le canal : la ou il y a (ou non) de la place
      if(g_lines && atr>0.0)
        {
         double px=SymbolInfoDouble(_Symbol,SYMBOL_BID);
         double upN=FitAt(g_au,g_bu,g_t0,TimeCurrent());
         double dnN=FitAt(g_ad,g_bd,g_t0,TimeCurrent());
         double wd=upN-dnN;
         if(px>0.0 && wd>0.0)
           {
            int pct=(int)MathRound((px-dnN)/wd*100.0);
            pct=(int)MathMax(0,MathMin(100,pct));
            st+="  |  canal "+IntegerToString(pct)+"% ("+
                DoubleToString((px-dnN)/atr,2)+" ATR du bas / "+
                DoubleToString((upN-px)/atr,2)+" du haut, largeur "+
                DoubleToString(wd/atr,2)+" ATR)";
           }
        }
      st+="  |  ATR "+DoubleToString(atr,_Digits);
      Label(PFX+"ST",st,g_quality<=g_tol?clrSilver:clrKhaki,46);
     }
   ChartRedraw(0);
  }

int OnInit()
  {
   g_sig="";
   g_alertBrkT=0;
   EventSetMillisecondTimer(MathMax(InpRefreshMs,500));
   ReadAndDraw(true);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   Clear();
   ChartRedraw(0);
  }

void OnTimer()
  {
   ReadAndDraw(false);
  }

int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   if(prev_calculated==0)
      ReadAndDraw(true);
   return(rates_total);
  }
//+------------------------------------------------------------------+
