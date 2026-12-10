//+------------------------------------------------------------------+
//|                                 SMC_Zones_Pro_Context.mq5        |
//|  CONTEXTE DE DECISION. Lecture seule du JSON de SMC_Zones_Pro.   |
//|  Aucun ordre. Aucun TP/SL. Aucun signal d'achat ou de vente.     |
//|                                                                  |
//|  Dessine ce qu'un trader SMC trace a la main :                   |
//|    - rectangle de l'Order Block le plus proche ;                 |
//|    - equilibre 50% du dealing range ;                            |
//|    - PDH / PDL / PWH / PWL ;                                     |
//|    - retracement OTE 62-79% de la derniere jambe ;               |
//|    - fleche du prix vers la prochaine zone, distance en ATR ;    |
//|    - bord oppose de l'OB = invalidation du scenario ;            |
//|    - killzones London et New York (contour, desactivees par defaut);|
//|    - vos entrees reelles (historique du compte).                 |
//|                                                                  |
//|  Et une feuille de controle en bas a gauche : biais, emplacement |
//|  premium/discount, OB vierge, FVG frais, structure. C'est a vous |
//|  de juger ; rien n'est decide ici.                               |
//|  Prefixe des objets : S5C_                                       |
//+------------------------------------------------------------------+
#property copyright   "SMC Zones Pro"
#property version     "1.02"
#property description "Contexte SMC : OB proche, EQ 50%, PDH/PDL/PWH/PWL, OTE, killzones (contour), checklist, alertes OB et balayage. Aucun signal."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

#define PFX "S5C_"

//+------------------------------------------------------------------+
//| PARAMETRES                                                       |
//+------------------------------------------------------------------+
input group "=== Source (lecture seule) ==="
input string InpPrefix     = "SMC_Zones_Pro"; // Prefixe des fichiers JSON
input int    InpRefreshMs  = 2000;            // Rafraichissement (ms)
input int    InpMaxAgeSec  = 120;             // Age maximal des donnees (s)
input int    InpExtendBars = 20;              // Extension a droite (barres)

input group "=== Reperes SMC ==="
input bool   InpShowOB     = true;   // Rectangle du plus proche OB
input bool   InpShowEQ     = true;   // Equilibre 50 % du range
input bool   InpShowKeyLv  = true;   // PDH / PDL / PWH / PWL
input bool   InpShowOTE    = true;   // OTE 62-79 % de la derniere jambe
input bool   InpShowTarget = true;   // Fleche vers la prochaine zone
input bool   InpShowInval  = true;   // Invalidation (bord oppose de l'OB)

input group "=== Lecture du contexte ==="
input bool   InpShowCheck  = true;   // Feuille de controle
input bool   InpShowMTF    = true;   // Biais H4 et D1
input bool   InpShowKZ     = false;  // Killzones London / New York (contour)
input bool   InpKZFill     = false;  // Killzones : bandes remplies (masquent le graphe)
input int    InpKZDays     = 3;      // Killzones : nombre de jours affiches
input bool   InpShowTrades = true;   // Vos entrees reelles
input int    InpTradeDays  = 30;     // Historique des trades (jours)

input group "=== Alertes ==="
input bool   InpAlerts     = true;   // Alerte quand le prix entre dans l'OB
input bool   InpSweepAlert = true;   // Alerte quand un balayage de liquidite apparait
input int    InpSweepMaxAgeMin = 240; // Balayage : age maximal pour alerter (min)
input bool   InpPush       = false;  // Notification push (mobile)

input group "=== Affichage ==="
input color  InpDemandCol  = C'0,200,210';   // Demande (achat)
input color  InpSupplyCol  = clrOrangeRed;   // Offre (vente)
input color  InpLvlCol     = clrSilver;      // Niveaux PDH/PDL/PWH/PWL
input color  InpEqCol      = clrGold;        // Equilibre 50 %
input color  InpOteCol     = C'120,120,255'; // OTE 62-79 %
input color  InpKzCol      = C'70,70,95';    // Killzones (contour)
input int    InpFontSize   = 8;              // Taille des textes

input group "=== Panneau (hauteur et position) ==="
input ENUM_BASE_CORNER InpPanelCorner = CORNER_LEFT_LOWER; // Coin du panneau
input int    InpPanelX     = 12;     // Marge horizontale (px)
input int    InpPanelY     = 12;     // Marge verticale (px)
input int    InpPanelRows  = 8;      // Hauteur max (lignes)
input int    InpPanelChars = 46;     // Longueur max d'une ligne (caracteres)
input bool   InpPanelDetail= false;  // Lignes de detail (zone, jambe, killzones)
input int    InpFrozenMin  = 60;     // "Suspendu" seulement si aucune barre depuis (min)

//+------------------------------------------------------------------+
//| ETAT                                                             |
//+------------------------------------------------------------------+
double   g_atr=0.0, g_bid=0.0, g_pt=0.01;
int      g_digits=2;
bool     g_hasState=false;
bool     g_stale=false;
bool     g_closed=false;
bool     g_offSession=false;
bool     g_noTick=false;
int      g_ageSec=0;
datetime g_srvT=0, g_lastBar=0;

bool     g_hasRange=false;
double   g_rHi=0.0, g_rLo=0.0, g_rEq=0.0, g_rPos=0.0;
string   g_zone="";

int      g_trend=0;
string   g_trendTxt="";
bool     g_aligned=false;

bool     g_hasOB=false;
string   g_obDir="";
double   g_obTop=0.0, g_obBot=0.0, g_obDist=0.0;
datetime g_obT=0;

bool     g_freshFvg=false;
double   g_fvgTop=0.0, g_fvgBot=0.0;
string   g_fvgDir="";

int      g_lastBrkDir=0;
string   g_lastBrkType="";
datetime g_lastBrkT=0;

double   g_pdh=0.0, g_pdl=0.0, g_pwh=0.0, g_pwl=0.0;

bool     g_hasLeg=false;
double   g_legA=0.0, g_legB=0.0;
datetime g_legTA=0, g_legTB=0;

bool     g_hasSweep=false;
string   g_sweepSide="";
double   g_sweepLevel=0.0;
datetime g_sweepT=0;

int      g_kz1a=7, g_kz1b=10, g_kz2a=12, g_kz2b=15;

int      g_mtfH4=0, g_mtfD1=0;

string   g_sig="";
string   g_alertKey="";
string   g_sweepKey="";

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
//| Couleur pre-melangee au fond                                     |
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

void HLine(const string nm,const datetime t1,const datetime t2,const double p,
           const color c,const int style)
  {
   Line(nm,t1,p,t2,p,c,style,1);
  }

void Rect(const string nm,const datetime t1,const double p1,const datetime t2,const double p2,
          const color c,const int style,const bool fill)
  {
   if(ObjectFind(0,nm)<0)
      ObjectCreate(0,nm,OBJ_RECTANGLE,0,t1,p1,t2,p2);
   ObjectMove(0,nm,0,t1,p1);
   ObjectMove(0,nm,1,t2,p2);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,(long)c);
   ObjectSetInteger(0,nm,OBJPROP_STYLE,style);
   ObjectSetInteger(0,nm,OBJPROP_WIDTH,1);
   ObjectSetInteger(0,nm,OBJPROP_FILL,fill);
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

// Texte du panneau : hauteur plafonnee et longueur de ligne bornee, pour ne
// jamais recouvrir l'echelle des prix ni les boutons du terminal.
void Tag(const string nm,const string s,const color c,const int row)
  {
   int maxRows=(int)MathMax(3,MathMin(14,InpPanelRows));
   if(row<0 || row>=maxRows)
      return;
   int rh=MathMax(10,InpFontSize+6);
   string txt=s;
   int maxCh=(int)MathMax(12,MathMin(120,InpPanelChars));
   if(StringLen(txt)>maxCh)
      txt=StringSubstr(txt,0,maxCh-1)+".";
   if(ObjectFind(0,nm)<0)
      ObjectCreate(0,nm,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,nm,OBJPROP_CORNER,InpPanelCorner);
   ObjectSetInteger(0,nm,OBJPROP_XDISTANCE,MathMax(2,InpPanelX));
   ObjectSetInteger(0,nm,OBJPROP_YDISTANCE,MathMax(2,InpPanelY)+row*rh);
   ObjectSetString(0,nm,OBJPROP_TEXT,txt);
   ObjectSetString(0,nm,OBJPROP_FONT,"Consolas");
   ObjectSetInteger(0,nm,OBJPROP_FONTSIZE,InpFontSize);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,(long)c);
   ObjectSetInteger(0,nm,OBJPROP_BACK,false);
   Base(nm);
  }

string DurText(const long secs)
  {
   if(secs<0)
      return "-";
   long m=(long)(secs/60);
   if(m<60)
      return IntegerToString((int)m)+" min";
   long h=(long)(m/60);
   m=(long)(m%60);
   return IntegerToString((int)h)+"h"+StringFormat("%02d",(int)m);
  }

// Vrai si le symbole n'a aucune session de cotation en ce moment.
// On interroge les sessions du jour : une simple pause de ticks ne rend
// donc jamais le marche "ferme".
bool SessionOpenNow()
  {
   datetime now=(datetime)TimeTradeServer();
   if(now<=0)
      now=(datetime)TimeLocal();
   MqlDateTime dt;
   TimeToStruct(now,dt);
   ENUM_DAY_OF_WEEK dow=(ENUM_DAY_OF_WEEK)dt.day_of_week;
   long nowSec=(long)dt.hour*3600+(long)dt.min*60+(long)dt.sec;
   datetime sb=0,se=0;
   bool anySession=false;
   for(uint i=0;i<24;i++)
     {
      if(!SymbolInfoSessionTrade(_Symbol,dow,i,sb,se))
         break;
      anySession=true;
      long s=(long)sb%86400;
      long e=(long)se%86400;
      if(e<=0)
         e=86400;
      if(e<s)
         e=86400;
      if(nowSec>=s && nowSec<e)
         return true;
     }
   if(anySession)
      return false;
   // Pas d'information de session : on ne conclut jamais "ferme" en semaine.
   return(dow==SATURDAY || dow==SUNDAY);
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
//| Lecture du JSON                                                  |
//+------------------------------------------------------------------+
string ReadFileText(const string fn)
  {
   int h=FileOpen(fn,FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE)
      return "";
   string js="";
   while(!FileIsEnding(h))
      js+=FileReadString(h);
   FileClose(h);
   return js;
  }

int ReadTrendSwing(const string fn)
  {
   string js=ReadFileText(fn);
   if(StringLen(js)<50)
      return 0;
   string tr="";
   if(!JObj(js,"trend",tr))
      return 0;
   return((int)JNum(tr,"swing",0.0));
  }

void ResetState()
  {
   g_hasState=false;
   g_hasRange=false;
   g_rHi=0.0;
   g_rLo=0.0;
   g_rEq=0.0;
   g_rPos=0.0;
   g_zone="";
   g_trend=0;
   g_trendTxt="";
   g_aligned=false;
   g_hasOB=false;
   g_obDir="";
   g_obTop=0.0;
   g_obBot=0.0;
   g_obDist=0.0;
   g_obT=0;
   g_freshFvg=false;
   g_lastBrkDir=0;
   g_lastBrkType="";
   g_lastBrkT=0;
   g_pdh=0.0;
   g_pdl=0.0;
   g_pwh=0.0;
   g_pwl=0.0;
   g_hasLeg=false;
   g_hasSweep=false;
   g_sweepSide="";
   g_sweepLevel=0.0;
   g_sweepT=0;
  }

void ParseState(const string &js)
  {
   ResetState();
   g_atr=JNum(js,"atr",0.0);
   g_bid=JNum(js,"bid",0.0);
   g_pt=JNum(js,"point",_Point);
   g_digits=(int)JNum(js,"digits",_Digits);
   if(g_pt<=0.0)
      g_pt=_Point;
   g_srvT=(datetime)StringToTime(JVal(js,"server_time"));
   g_lastBar=(datetime)StringToTime(JVal(js,"last_bar"));

   string tr="";
   if(JObj(js,"trend",tr))
     {
      g_trend=(int)JNum(tr,"swing",0.0);
      g_trendTxt=JVal(tr,"swing_text");
      g_aligned=(JVal(tr,"aligned")=="true");
     }

   string rng="";
   if(JObj(js,"range",rng))
     {
      g_rHi=JNum(rng,"high",0.0);
      g_rLo=JNum(rng,"low",0.0);
      g_rEq=JNum(rng,"eq",0.0);
      g_rPos=JNum(rng,"position_0_1",0.0);
      g_zone=JVal(rng,"zone");
      g_hasRange=(g_rHi>0.0 && g_rLo>0.0 && g_rHi>g_rLo);
     }

   // Order blocks : on garde le plus proche non mitige (sinon le plus proche)
   string obs[];
   if(JArr(js,"order_blocks",obs))
     {
      int iFresh=-1, iAny=-1;
      double dFresh=1e18, dAny=1e18;
      int n=ArraySize(obs);
      for(int i=0;i<n;i++)
        {
         double top=JNum(obs[i],"top",0.0);
         double bot=JNum(obs[i],"bottom",0.0);
         if(top<=0.0 || bot<=0.0 || top<=bot)
            continue;
         double dist=0.0;
         if(g_bid>top)
            dist=g_bid-top;
         else
            if(g_bid<bot)
               dist=bot-g_bid;
         if(dist<dAny)
           {
            dAny=dist;
            iAny=i;
           }
         bool mit=(JVal(obs[i],"mitigated")=="true");
         if(!mit && dist<dFresh)
           {
            dFresh=dist;
            iFresh=i;
           }
        }
      int best=(iFresh>=0?iFresh:iAny);
      if(best>=0)
        {
         g_hasOB=true;
         g_obDir=JVal(obs[best],"dir");
         g_obTop=JNum(obs[best],"top",0.0);
         g_obBot=JNum(obs[best],"bottom",0.0);
         g_obT=(datetime)StringToTime(JVal(obs[best],"t"));
         double bd=(iFresh>=0?dFresh:dAny);
         g_obDist=(g_atr>0.0?bd/g_atr:0.0);
        }
     }

   // FVG le plus proche non rempli
   string fv[];
   if(JArr(js,"fvg",fv))
     {
      double bd=1e18;
      int n=ArraySize(fv);
      for(int i=0;i<n;i++)
        {
         bool filled=(JVal(fv[i],"filled")=="true");
         double fp=JNum(fv[i],"fill_pct",0.0);
         if(filled || fp>=50.0)
            continue;
         double top=JNum(fv[i],"top",0.0);
         double bot=JNum(fv[i],"bottom",0.0);
         if(top<=0.0 || bot<=0.0 || top<=bot)
            continue;
         double dist=(g_bid>top?(g_bid-top):(g_bid<bot?bot-g_bid:0.0));
         if(dist<bd)
           {
            bd=dist;
            g_freshFvg=true;
            g_fvgTop=top;
            g_fvgBot=bot;
            g_fvgDir=JVal(fv[i],"dir");
           }
        }
     }

   // Derniere cassure de structure
   string br[];
   if(JArr(js,"breaks",br))
     {
      int n=ArraySize(br);
      if(n>0)
        {
         g_lastBrkType=JVal(br[n-1],"type");
         double lvl=JNum(br[n-1],"level",0.0);
         g_lastBrkT=(datetime)StringToTime(JVal(br[n-1],"break_time"));
         g_lastBrkDir=(lvl>0.0 && lvl<g_bid)?1:-1;
        }
     }

   // Balayage de liquidite le plus recent (liquidity.sweeps)
   string swp[];
   if(JArr(js,"sweeps",swp))
     {
      int ns=ArraySize(swp);
      datetime swT=0;
      int si=-1;
      for(int i=0;i<ns;i++)
        {
         datetime t=(datetime)StringToTime(JVal(swp[i],"t"));
         if(t>swT)
           {
            swT=t;
            si=i;
           }
        }
      if(si>=0)
        {
         g_sweepSide=JVal(swp[si],"side");
         g_sweepLevel=JNum(swp[si],"level",0.0);
         g_sweepT=swT;
         g_hasSweep=(g_sweepLevel>0.0 && g_sweepT>0);
        }
     }

   string kl="";
   if(JObj(js,"key_levels",kl))
     {
      g_pdh=JNum(kl,"pdh",0.0);
      g_pdl=JNum(kl,"pdl",0.0);
      g_pwh=JNum(kl,"pwh",0.0);
      g_pwl=JNum(kl,"pwl",0.0);
     }

   // Derniere jambe (deux pivots alternes)
   string sw[];
   if(JArr(js,"swings_swing",sw))
     {
      int n=ArraySize(sw);
      if(n>=2)
        {
         int bi=n-1;
         string tb=JVal(sw[bi],"type");
         bool hiB=(tb=="HH"||tb=="LH");
         int ai=-1;
         for(int i=bi-1;i>=0;i--)
           {
            string ta=JVal(sw[i],"type");
            bool hiA=(ta=="HH"||ta=="LH");
            if(hiA!=hiB)
              {
               ai=i;
               break;
              }
           }
         if(ai>=0)
           {
            g_legA=JNum(sw[ai],"price",0.0);
            g_legTA=(datetime)StringToTime(JVal(sw[ai],"t"));
            g_legB=JNum(sw[bi],"price",0.0);
            g_legTB=(datetime)StringToTime(JVal(sw[bi],"t"));
            g_hasLeg=(g_legA>0.0 && g_legB>0.0 && g_legTA>0 && g_legTB>0);
           }
        }
     }

   // Killzones lues dans la config du JSON
   string kz[];
   if(JArr(js,"kz_london",kz))
     {
      if(ArraySize(kz)>=2)
        {
         g_kz1a=(int)JNum(kz[0],"number",7.0);
         g_kz1b=(int)JNum(kz[1],"number",10.0);
        }
     }
   if(JArr(js,"kz_newyork",kz))
     {
      if(ArraySize(kz)>=2)
        {
         g_kz2a=(int)JNum(kz[0],"number",12.0);
         g_kz2b=(int)JNum(kz[1],"number",15.0);
        }
     }

   g_hasState=true;
  }

//+------------------------------------------------------------------+
//| Dessin des reperes                                               |
//+------------------------------------------------------------------+
void DrawOB(const datetime tr)
  {
   if(!g_hasOB || g_obTop<=g_obBot)
      return;
   bool demand=(g_obDir=="demand");
   color c=(demand?InpDemandCol:InpSupplyCol);
   datetime t0=(g_obT>0?g_obT:(datetime)((long)g_lastBar-40*PeriodSeconds()));
   Rect(PFX+"OB",t0,g_obTop,tr,g_obBot,c,STYLE_SOLID,false);
   Text(PFX+"OBT",tr,g_obTop,
        " "+(demand?"DEMANDE ":"OFFRE ")+DoubleToString(g_obBot,g_digits)+
        "-"+DoubleToString(g_obTop,g_digits)+
        "  ("+DoubleToString(g_obDist,2)+" ATR)",c,InpFontSize,ANCHOR_LEFT_LOWER);

   if(InpShowInval)
     {
      double inval=(demand?g_obBot:g_obTop);
      HLine(PFX+"INV",t0,tr,inval,c,STYLE_DOT);
      Text(PFX+"INVT",tr,inval," invalidation "+DoubleToString(inval,g_digits),
           c,InpFontSize-1,(demand?ANCHOR_LEFT_LOWER:ANCHOR_LEFT_UPPER));
     }

   if(InpShowTarget && g_bid>0.0)
     {
      double mid=(g_obTop+g_obBot)/2.0;
      Line(PFX+"TGT",(datetime)TimeCurrent(),g_bid,tr,mid,c,STYLE_DOT,1);
      Text(PFX+"TGTT",tr,mid," "+DoubleToString(g_obDist,2)+" ATR",
           c,InpFontSize-1,ANCHOR_LEFT_UPPER);
     }
  }

void DrawLevels(const datetime tr)
  {
   datetime t0=(datetime)((long)g_lastBar-60*PeriodSeconds());
   if(InpShowEQ && g_hasRange && g_rEq>0.0)
     {
      HLine(PFX+"EQ",t0,tr,g_rEq,InpEqCol,STYLE_DASHDOT);
      Text(PFX+"EQT",tr,g_rEq," EQ 50% ("+g_zone+")",InpEqCol,InpFontSize-1,ANCHOR_LEFT_LOWER);
     }
   if(!InpShowKeyLv)
      return;
   if(g_pdh>0.0)
     {
      HLine(PFX+"PDH",t0,tr,g_pdh,InpLvlCol,STYLE_DOT);
      Text(PFX+"PDHT",tr,g_pdh," PDH",InpLvlCol,InpFontSize-1,ANCHOR_LEFT_UPPER);
     }
   if(g_pdl>0.0)
     {
      HLine(PFX+"PDL",t0,tr,g_pdl,InpLvlCol,STYLE_DOT);
      Text(PFX+"PDLT",tr,g_pdl," PDL",InpLvlCol,InpFontSize-1,ANCHOR_LEFT_LOWER);
     }
   if(g_pwh>0.0)
     {
      HLine(PFX+"PWH",t0,tr,g_pwh,InpLvlCol,STYLE_DASH);
      Text(PFX+"PWHT",tr,g_pwh," PWH",InpLvlCol,InpFontSize-1,ANCHOR_LEFT_UPPER);
     }
   if(g_pwl>0.0)
     {
      HLine(PFX+"PWL",t0,tr,g_pwl,InpLvlCol,STYLE_DASH);
      Text(PFX+"PWLT",tr,g_pwl," PWL",InpLvlCol,InpFontSize-1,ANCHOR_LEFT_LOWER);
     }
  }

void DrawOTE(const datetime tr)
  {
   if(!InpShowOTE || !g_hasLeg)
      return;
   double l62=g_legB+(g_legA-g_legB)*0.62;
   double l79=g_legB+(g_legA-g_legB)*0.79;
   double top=MathMax(l62,l79);
   double bot=MathMin(l62,l79);
   datetime t0=g_legTB;
   Rect(PFX+"OTE",t0,top,tr,bot,MixToBG(InpOteCol,20),STYLE_SOLID,true);
   HLine(PFX+"OTE62",t0,tr,l62,InpOteCol,STYLE_DOT);
   HLine(PFX+"OTE79",t0,tr,l79,InpOteCol,STYLE_DOT);
   Text(PFX+"OTET",tr,top," OTE 62-79%",InpOteCol,InpFontSize-1,ANCHOR_LEFT_LOWER);
  }

void DrawKZones()
  {
   if(!InpShowKZ)
      return;
   int days=(int)MathMax(1,MathMin(20,InpKZDays));
   color bc=(InpKZFill?MixToBG(InpKzCol,45):InpKzCol);
   int   stl=(InpKZFill?STYLE_SOLID:STYLE_DOT);
   for(int i=0;i<days;i++)
     {
      datetime d0=iTime(_Symbol,PERIOD_D1,i);
      if(d0<=0)
         continue;
      MqlDateTime dt;
      TimeToStruct(d0,dt);
      if(dt.day_of_week==0 || dt.day_of_week==6) // pas de bande le week-end
         continue;
      double hi=iHigh(_Symbol,PERIOD_D1,i);
      double lo=iLow(_Symbol,PERIOD_D1,i);
      if(hi<=0.0 || lo<=0.0)
         continue;
      datetime a1=d0+(datetime)(g_kz1a*3600);
      datetime b1=d0+(datetime)(g_kz1b*3600);
      datetime a2=d0+(datetime)(g_kz2a*3600);
      datetime b2=d0+(datetime)(g_kz2b*3600);
      // Contour seul : la bande marque l'heure sans masquer le graphique.
      Rect(PFX+"KZ1_"+IntegerToString(i),a1,hi,b1,lo,bc,stl,InpKZFill);
      Rect(PFX+"KZ2_"+IntegerToString(i),a2,hi,b2,lo,bc,stl,InpKZFill);
     }
  }

void DrawTrades(const datetime tr)
  {
   if(!InpShowTrades)
      return;
   int days=(int)MathMax(1,MathMin(365,InpTradeDays));
   datetime from=(datetime)((long)TimeCurrent()-(long)days*86400);
   if(!HistorySelect(from,TimeCurrent()))
      return;
   int total=HistoryDealsTotal();
   int shown=0;
   for(int i=total-1;i>=0 && shown<40;i--)
     {
      ulong tk=HistoryDealGetTicket(i);
      if(tk==0)
         continue;
      if(HistoryDealGetInteger(tk,DEAL_ENTRY)!=DEAL_ENTRY_IN)
         continue;
      if(HistoryDealGetString(tk,DEAL_SYMBOL)!=_Symbol)
         continue;
      long ty=HistoryDealGetInteger(tk,DEAL_TYPE);
      if(ty!=DEAL_TYPE_BUY && ty!=DEAL_TYPE_SELL)
         continue;
      datetime t=(datetime)HistoryDealGetInteger(tk,DEAL_TIME);
      double p=HistoryDealGetDouble(tk,DEAL_PRICE);
      double vol=HistoryDealGetDouble(tk,DEAL_VOLUME);
      if(t<=0 || p<=0.0)
         continue;
      bool buy=(ty==DEAL_TYPE_BUY);
      color c=(buy?InpDemandCol:InpSupplyCol);
      Marker(PFX+"TRD_"+IntegerToString((int)tk),t,p,buy?233:234,c);
      Text(PFX+"TRDT_"+IntegerToString((int)tk),t,p,
           (buy?" achat ":" vente ")+DoubleToString(vol,2)+" @ "+DoubleToString(p,g_digits),
           c,InpFontSize-2,(buy?ANCHOR_LEFT_LOWER:ANCHOR_LEFT_UPPER));
      shown++;
     }
  }

//+------------------------------------------------------------------+
//| Feuille de controle                                              |
//+------------------------------------------------------------------+
void Dot(const string nm,const int row,const string label,const bool ok,const string detail)
  {
   string box=(ok?"[ok] ":"[  ] ");
   color  c=(ok?clrMediumSeaGreen:clrGray);
   Tag(nm,box+label+" : "+detail,c,row);
  }

void DrawPanel()
  {
   int row=0;
   string tf=EnumToString((ENUM_TIMEFRAMES)_Period);
   StringReplace(tf,"PERIOD_","");
   string st=_Symbol+" "+tf+" | ";
   if(g_offSession)
      st+="HORS SESSION";
   else
      if(g_noTick)
         st+="SUSPENDU "+DurText((long)TimeTradeServer()-(long)g_lastBar);
      else
         st+="ouvert";
   if(g_lastBar>0)
      st+=" | barre "+TimeToString(g_lastBar,TIME_DATE|TIME_MINUTES);
   Tag(PFX+"P0",st,(g_closed?clrGray:clrSilver),row++);

   if(g_stale && !g_closed && g_ageSec>=0)
      Tag(PFX+"PS","JSON age de "+DurText(g_ageSec),clrKhaki,row++);

   if(InpShowMTF)
     {
      string h4=(g_mtfH4>0?"HAUSSIER":(g_mtfH4<0?"BAISSIER":"neutre"));
      string d1=(g_mtfD1>0?"HAUSSIER":(g_mtfD1<0?"BAISSIER":"neutre"));
      Tag(PFX+"P1","contexte  H4 "+h4+"  |  D1 "+d1,
          (g_mtfH4==g_mtfD1 && g_mtfH4!=0)?clrSilver:clrKhaki,row++);
     }

   if(!InpShowCheck)
      return;

   int dir=(g_aligned?g_trend:0);
   Dot(PFX+"C1",row++,"1 biais aligne",g_aligned,
       (g_trendTxt==""?"-":g_trendTxt));

   bool goodPlace=false;
   string place="-";
   if(g_hasRange)
     {
      if(dir>0)
         goodPlace=(g_rPos<0.5);
      else
         if(dir<0)
            goodPlace=(g_rPos>0.5);
      else
         goodPlace=(g_rPos<0.15 || g_rPos>0.85);
      place=(g_zone==""?"-":g_zone)+" "+DoubleToString(g_rPos*100.0,0)+"%";
     }
   Dot(PFX+"C2",row++,"2 emplacement",goodPlace,place);

   Dot(PFX+"C3",row++,"3 OB vierge",g_hasOB,
       (g_hasOB?((g_obDir=="demand"?"demande ":"offre ")+DoubleToString(g_obDist,2)+" ATR"):"aucun"));

   Dot(PFX+"C4",row++,"4 FVG frais",g_freshFvg,
       (g_freshFvg?((g_fvgDir=="bullish"?"haussier ":"baissier ")+
                    DoubleToString(g_fvgBot,g_digits)+"-"+DoubleToString(g_fvgTop,g_digits)):"aucun"));

   bool brkOk=false;
   string brk="-";
   if(StringLen(g_lastBrkType)>0)
     {
      brkOk=(g_lastBrkDir==g_trend && g_lastBrkDir!=0);
      brk=g_lastBrkType+(g_lastBrkDir>0?" haussier ":" baissier ")+
          TimeToString(g_lastBrkT,TIME_DATE|TIME_MINUTES);
     }
   Dot(PFX+"C5",row++,"5 structure",brkOk,brk);

   if(!InpPanelDetail)
      return;

   if(g_hasOB)
      Tag(PFX+"P7","zone "+(g_obDir=="demand"?"demande ":"offre ")+
          DoubleToString(g_obBot,g_digits)+"-"+DoubleToString(g_obTop,g_digits)+
          " ("+DoubleToString(g_obDist,2)+" ATR)",
          (g_obDir=="demand"?InpDemandCol:InpSupplyCol),row++);

   if(g_hasLeg)
      Tag(PFX+"P8","jambe "+DoubleToString(g_legA,g_digits)+" -> "+DoubleToString(g_legB,g_digits)+
          " | OTE "+DoubleToString(g_legB+(g_legA-g_legB)*0.62,g_digits)+
          "/"+DoubleToString(g_legB+(g_legA-g_legB)*0.79,g_digits),InpOteCol,row++);

   if(InpShowKZ)
      Tag(PFX+"P9","KZ serveur L "+IntegerToString(g_kz1a)+"h-"+IntegerToString(g_kz1b)+
          "h | NY "+IntegerToString(g_kz2a)+"h-"+IntegerToString(g_kz2b)+"h",clrDimGray,row++);
  }

//+------------------------------------------------------------------+
//| Alertes                                                          |
//+------------------------------------------------------------------+
void CheckAlerts()
  {
   if(!InpAlerts || !g_hasOB || g_bid<=0.0)
      return;
   if(g_bid>g_obTop || g_bid<g_obBot)
      return;
   string key=g_obDir+"|"+DoubleToString(g_obTop,2)+"|"+DoubleToString(g_obBot,2)+
              "|"+TimeToString(g_obT,TIME_DATE);
   if(key==g_alertKey)
      return;
   g_alertKey=key;
   string msg="SMC "+_Symbol+" "+EnumToString((ENUM_TIMEFRAMES)_Period)+" : prix dans l'OB "+
              (g_obDir=="demand"?"demande ":"offre ")+
              DoubleToString(g_obBot,g_digits)+"-"+DoubleToString(g_obTop,g_digits)+
              " - a vous de juger";
   Alert(msg);
   if(InpPush)
      SendNotification(msg);
  }

// Un balayage est un fait, pas un signal : on previent seulement pour que
// vous alliez regarder ce que le prix vient de prendre.
void CheckSweepAlert()
  {
   if(!InpSweepAlert || !g_hasSweep || g_sweepLevel<=0.0)
      return;
   string key=g_sweepSide+"|"+DoubleToString(g_sweepLevel,g_digits)+"|"+
              TimeToString(g_sweepT,TIME_DATE|TIME_MINUTES);
   if(key==g_sweepKey)
      return;
   bool first=(StringLen(g_sweepKey)==0);
   g_sweepKey=key;
   if(first)
      return;                     // premier chargement : pas de reveil
   datetime ref=(g_srvT>0?g_srvT:TimeTradeServer());
   long age=((long)ref-(long)g_sweepT);
   if(age>(long)InpSweepMaxAgeMin*60)
      return;                     // balayage deja ancien : rien a regarder
   string msg="SMC "+_Symbol+" "+EnumToString((ENUM_TIMEFRAMES)_Period)+
              " : balayage de liquidite "+
              (g_sweepSide=="high"?"au-dessus de ":"en dessous de ")+
              DoubleToString(g_sweepLevel,g_digits)+
              " ("+TimeToString(g_sweepT,TIME_MINUTES)+") - a vous de regarder";
   Alert(msg);
   if(InpPush)
      SendNotification(msg);
  }

//+------------------------------------------------------------------+
//| Boucle                                                           |
//+------------------------------------------------------------------+
void ReadAndDraw(const bool force=false)
  {
   string fn=InpPrefix+"_"+_Symbol+"_"+EnumToString((ENUM_TIMEFRAMES)_Period)+".json";
   string js=ReadFileText(fn);
   if(StringLen(js)<50)
     {
      if(g_sig!="MISSING" || force)
        {
         Clear();
         Tag(PFX+"P0","JSON absent : "+fn,clrOrangeRed,0);
         ChartRedraw(0);
         g_sig="MISSING";
        }
      return;
     }

   datetime srvT=(datetime)StringToTime(JVal(js,"server_time"));
   int age=(int)((long)TimeTradeServer()-(long)srvT);
   g_ageSec=MathMax(0,age);
   g_stale=(srvT<=0 || age>InpMaxAgeSec);

   string sig=JVal(js,"server_time")+"|"+JVal(js,"last_bar");
   bool newBar=(sig!=g_sig);
   if(!newBar && !force)
     {
      CheckAlerts();
      CheckSweepAlert();
      return;
     }
   g_sig=sig;

   Clear();
   ParseState(js);

   g_closed=false;
   // "Ferme" = aucune session de cotation en ce moment, ou plus aucune barre
   // depuis InpFrozenMin minutes (week-end, jour ferie). Une simple pause de
   // ticks ne suffit pas.
   g_offSession=!SessionOpenNow();
   long gap=((long)TimeTradeServer()-(long)g_lastBar);
   g_noTick=(g_lastBar>0 && gap>MathMax((long)InpFrozenMin*60,(long)8*PeriodSeconds()));
   g_closed=(g_offSession || g_noTick);

   if(InpShowMTF)
     {
      g_mtfH4=ReadTrendSwing(InpPrefix+"_"+_Symbol+"_PERIOD_H4.json");
      g_mtfD1=ReadTrendSwing(InpPrefix+"_"+_Symbol+"_PERIOD_D1.json");
     }

   datetime tr=(datetime)((long)TimeCurrent()+(long)InpExtendBars*PeriodSeconds());

   DrawKZones();
   DrawLevels(tr);
   DrawOTE(tr);
   DrawOB(tr);
   DrawTrades(tr);
   DrawPanel();
   CheckAlerts();
   CheckSweepAlert();
   ChartRedraw(0);
  }

int OnInit()
  {
   g_sig="";
   g_alertKey="";
   g_sweepKey="";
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
