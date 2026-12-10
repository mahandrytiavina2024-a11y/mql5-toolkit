//+------------------------------------------------------------------+
//|                                              SMC_Zones_Pro.mq5   |
//|  Aide visuelle Smart Money Concepts (SMC / ICT).                 |
//|  AFFICHAGE UNIQUEMENT : aucun ordre n'est envoye.                |
//|                                                                  |
//|  - Swings fractals non repaint (SwingLength bougies fermees).    |
//|  - Structure INTERNE + SWING, BOS / CHoCH, tendance par niveau.  |
//|  - Order Blocks, FVG, EQH/EQL, sweeps, Premium/Discount,         |
//|    PDH/PDL/PWH/PWL, killzones.                                   |
//|  - Dashboard a boutons, etat memorise en GlobalVariables.         |
//|  - Alertes popup / push / mail, une seule par evenement.          |
//|                                                                  |
//|  Prefixe unique de tous les objets : "SMCZ_"                     |
//|  Variable globale d'etat : "SMCZP_..."                           |
//+------------------------------------------------------------------+
#property copyright   "SMC Zones Pro"
#property version     "1.10"
#property description "Structure de marche SMC/ICT : swings, BOS/CHoCH, Order Blocks, FVG,"
#property description "liquidite, Premium/Discount, dashboard interactif. Aucun ordre."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

//+------------------------------------------------------------------+
//| ENUMERATIONS                                                     |
//+------------------------------------------------------------------+
enum ENUM_MITIGATION
  {
   MITIG_DELETE = 0,   // 0 - supprimer l'OB
   MITIG_GRAY   = 1,   // 1 - griser et figer
   MITIG_KEEP   = 2    // 2 - conserver tel quel
  };

//+------------------------------------------------------------------+
//| PARAMETRES                                                       |
//+------------------------------------------------------------------+
input group "=== Structure ==="
input bool   InpShowInternal   = true;       // Afficher la structure interne
input bool   InpShowSwing      = true;       // Afficher la structure swing
input int    InpLenInternal    = 5;          // SwingLength interne (bougies)
input int    InpLenSwing       = 25;         // SwingLength swing (bougies)
input int    InpRangeMaxBars   = 500;        // Range Premium/Discount : age max des pivots (barres, 0 = illimite)
input bool   InpUseCloseBreak  = true;       // Cassure sur cloture (sinon meche)
input int    InpMaxBars        = 10000;      // Barres analysees (0 = tout)
input int    InpVisualBars      = 1200;       // Barres dessinees (structure/BOS/EQ)
input bool   InpVerbose        = true;       // Logs de diagnostic

input group "=== Order Blocks ==="
input bool   InpShowOB         = true;       // Afficher les Order Blocks
input bool   InpOBUseBody      = false;      // Zone = corps seulement
input double InpOBMinATR       = 1.5;        // Impulsion mini (x ATR)
input int    InpATRPeriod       = 14;         // Periode de l'ATR
input int    InpOBMax          = 5;          // Max OB par cote
input int    InpOBExtend       = 50;         // Extension max (barres)
input ENUM_MITIGATION InpMitigation = MITIG_GRAY; // Mode mitigation
input color  InpOBBullColor    = C'40,74,120';   // Couleur OB demande
input color  InpOBBearColor    = C'72,74,80';     // Couleur OB offre
input int    InpOBAlpha        = 60;         // Opacite OB (0-255)

input group "=== Fair Value Gaps ==="
input bool   InpShowFVG        = true;       // Afficher les FVG
input double InpFVGMinATR      = 0.3;        // Taille mini du gap (x ATR)
input int    InpFVGMax         = 5;          // Max FVG par cote
input bool   InpFVGShrink      = true;       // Retrecir lors du comblement
input int    InpFVGAlpha       = 45;         // Opacite FVG (0-255)
input color  InpFVGBullColor   = C'28,86,50';    // FVG haussier
input color  InpFVGBearColor   = C'98,42,42';     // FVG baissier

input group "=== Liquidite ==="
input bool   InpShowEQ         = true;       // EQH / EQL
input double InpEQTolATR       = 0.1;        // Tolerance EQH/EQL (x ATR)
input bool   InpShowSweep      = true;       // Liquidity sweeps
input int    InpMaxSweeps      = 40;         // Max sweeps affiches
input bool   InpShowPD         = true;       // Premium / Discount
input bool   InpShowKeys       = true;       // PDH/PDL, PWH/PWL, ouverture
input bool   InpShowKZ         = true;       // Killzones
input int    InpKZDays         = 5;          // Jours de killzones
input double InpKZLondonStart  = 7.0;        // Londres debut (GMT)
input double InpKZLondonDur    = 3.0;        // Londres duree (heures)
input double InpKZNYStart      = 12.0;       // New York debut (GMT)
input double InpKZNYDur        = 3.0;        // New York duree (heures)
input double InpServerGMTOffset= 2.0;        // Decalage serveur / GMT (heures)

input group "=== Affichage / Couleurs ==="
input color  InpStructColor    = C'150,156,168';  // Lignes de structure
input color  InpBOSColor       = clrMediumTurquoise;// BOS
input color  InpCHoCHColor     = clrOrange;         // CHoCH
input color  InpEQColor        = clrGoldenrod;      // EQH / EQL
input color  InpSweepColor     = clrMagenta;        // Sweeps
input color  InpPDColor        = clrSlateGray;      // Premium / Discount
input color  InpKeyColor       = clrLightSkyBlue;   // Niveaux cles
input color  InpKZColor        = C'52,58,70';    // Killzones
input int    InpFontSize       = 8;                 // Taille des textes

input group "=== Dashboard ==="
input bool   InpShowDash       = true;       // Afficher le dashboard
input ENUM_BASE_CORNER InpCorner = CORNER_LEFT_UPPER; // Coin
input int    InpDashX          = 10;         // Marge horizontale
input int    InpDashY          = 22;         // Marge verticale
input bool   InpDarkPanel      = true;       // Theme sombre
input string InpPair1          = "GOLD";     // Bouton 1 (or)
input string InpPair2          = "EURUSD";   // Bouton 2
input string InpPair3          = "GBPUSD";   // Bouton 3
input string InpPair4          = "USDJPY";   // Bouton 4
input string InpPair5          = "AUDUSD";   // Bouton 5

input group "=== Alertes ==="
input bool   InpAlertPopup     = true;       // Alerte popup
input bool   InpAlertPush      = true;       // Notification mobile
input bool   InpAlertMail      = false;      // E-mail
input bool   InpAlertBOS       = true;       // Alerter sur BOS
input bool   InpAlertCHoCH     = true;       // Alerter sur CHoCH
input bool   InpAlertOB        = true;       // Alerter entree dans un OB
input bool   InpAlertFVG       = false;      // Alerter entree dans un FVG
input bool   InpAlertSweep     = true;       // Alerter sur sweep
input bool   InpAlertSwingOnly = true;       // Alerter seulement sur la structure swing

input group "=== Export IA (JSON) ==="
input bool   InpExportJson     = true;       // Exporter l'etat SMC en JSON
input int    InpExportSeconds  = 5;          // Rafraichissement (secondes)
input bool   InpExportCommon   = true;       // Dossier commun (partage demo / reel)

//+------------------------------------------------------------------+
//| GROUPES D'AFFICHAGE                                              |
//+------------------------------------------------------------------+
#define G_INT    0
#define G_SWG    1
#define G_BOS    2
#define G_CHOCH  3
#define G_OB     4
#define G_FVG    5
#define G_EQ     6
#define G_SWP    7
#define G_PD     8
#define G_KEY    9
#define G_KZ     10
#define G_COUNT  11

bool     g_show[G_COUNT];

//+------------------------------------------------------------------+
//| CLASSES                                                          |
//+------------------------------------------------------------------+
class CSwing
  {
public:
   datetime          t;        // heure du swing
   datetime          conf;     // heure de confirmation
   double            p;        // prix
   bool              isHigh;
   int               cls;      // 0=HH 1=HL 2=LH 3=LL
   CSwing() { t=0; conf=0; p=0.0; isHigh=false; cls=-1; }
  };

class CStructure
  {
public:
   int               len;
   bool              internal;
   int               trend;    // 1 haussier, -1 baissier, 0 neutre
   CSwing            sw[];
   CStructure() { len=5; internal=true; trend=0; }
  };

class COrderBlock
  {
public:
   datetime          t;
   datetime          tEnd;
   datetime          mitTime;
   double            top;
   double            bottom;
   bool              bull;
   bool              mitigated;
   string            name;
   COrderBlock() { t=0; tEnd=0; mitTime=0; top=0; bottom=0; bull=false; mitigated=false; name=""; }
  };

class CFVG
  {
public:
   datetime          t;
   datetime          tEnd;
   datetime          fillTime;
   double            top;
   double            bottom;
   bool              bull;
   bool              filled;
   string            name;
   CFVG() { t=0; tEnd=0; fillTime=0; top=0; bottom=0; bull=false; filled=false; name=""; }
  };

//--- journal des evenements pour l'export (structure / liquidite)
struct CBreakInfo
  {
   datetime t;
   datetime tSwing;
   double   level;
   int      type;       // 0 = BOS, 1 = CHoCH
   bool     internal;
  };

struct CSweepInfo
  {
   datetime t;
   double   level;
   bool     isHigh;
  };

struct CEqInfo
  {
   datetime ta;
   datetime tb;
   double   pa;
   double   pb;
   bool     isHigh;
  };

//+------------------------------------------------------------------+
//| VARIABLES GLOBALES                                               |
//+------------------------------------------------------------------+
CStructure        g_int;
CStructure        g_swing;

COrderBlock      *g_ob[];
CFVG             *g_fvg[];

datetime          G_time[];
double            G_open[];
double            G_high[];
double            G_low[];
double            G_close[];
double            g_atr[];

int               g_hATR = INVALID_HANDLE;
int               g_lastRates = 0;
bool              g_built = false;
bool              g_forceRebuild = true;
datetime          g_armed = 0;
uint              g_lastDash = 0;
bool              g_seriesOK = false;
datetime          g_drawFrom = 0;

string            g_alive[];
string            g_prev[];
string            g_sorted[];
string            g_seen[];
string            g_lastAlertKey = "";
uint              g_lastAlertMs = 0;
uint              g_initMs = 0;
uint              g_lastExport = 0;
string            g_exportPath = "";
string            g_lastAlertMsg = "";
datetime          g_lastAlertTime = 0;

CBreakInfo        g_brk[];
CSweepInfo        g_swp[];
CEqInfo           g_eq[];

int               g_dashW = 246;
bool              g_collapsed = false;
long              g_prevForeground = 0;

//+------------------------------------------------------------------+
//| UTILITAIRES                                                      |
//+------------------------------------------------------------------+
string TF()
  {
   return(EnumToString(_Period));
  }

//--- symbole de base du bouton de paire i
string PairBase(int i)
  {
   if(i==0) return(InpPair1);
   if(i==1) return(InpPair2);
   if(i==2) return(InpPair3);
   if(i==3) return(InpPair4);
   return(InpPair5);
  }

//--- resout le nom exact du symbole chez le broker (suffixes -T, .a, m...)
string ResolveSymbol(string base)
  {
   if(base=="") return("");
   if(SymbolSelect(base,true) && SymbolInfoDouble(base,SYMBOL_BID)>0.0)
      return(base);
   string suf[4]={"-T",".a","m",".r"};
   for(int i=0;i<4;i++)
     {
      string c=base+suf[i];
      if(SymbolSelect(c,true) && SymbolInfoDouble(c,SYMBOL_BID)>0.0)
         return(c);
     }
   //--- alias or : GOLD <-> XAUUSD selon le broker
   string alt="";
   if(base=="GOLD")   alt="XAUUSD";
   if(base=="XAUUSD") alt="GOLD";
   if(alt!="")
     {
      if(SymbolSelect(alt,true) && SymbolInfoDouble(alt,SYMBOL_BID)>0.0)
         return(alt);
      for(int i=0;i<4;i++)
        {
         string c=alt+suf[i];
         if(SymbolSelect(c,true) && SymbolInfoDouble(c,SYMBOL_BID)>0.0)
            return(c);
        }
     }
   int total=SymbolsTotal(true);
   for(int i=0;i<total;i++)
     {
      string nm=SymbolName(i,true);
      if(StringFind(nm,base)==0) return(nm);
     }
   return("");
  }

datetime AddBars(datetime t,int n)
  {
   return((datetime)((long)t+(long)n*(long)PeriodSeconds(_Period)));
  }

int BarOf(datetime t)
  {
   int n=ArraySize(G_time);
   if(n<=0) return(-1);
   if(t>=G_time[0]) return(0);
   if(t<=G_time[n-1]) return(n-1);
   int lo=0,hi=n-1;
   while(lo<=hi)
     {
      int mid=(lo+hi)/2;
      if(G_time[mid]==t) return(mid);
      if(G_time[mid]>t) lo=mid+1;
      else              hi=mid-1;
     }
   return(MathMin(lo,n-1));
  }

double AtrAt(int i)
  {
   int n=ArraySize(g_atr);
   if(n<=0) return(0.0);
   if(i<0) i=0;
   if(i>=n) i=n-1;
   double v=g_atr[i];
   if(v<=0.0 && i<ArraySize(G_high))
      v=G_high[i]-G_low[i];
   if(v<=0.0) v=_Point*10.0;
   return(v);
  }

//--- alpha explicite (ARGB) : rend InpOBAlpha / InpFVGAlpha effectifs
uint ZoneColor(color c,int alpha)
  {
   if(alpha<0)   alpha=0;
   if(alpha>255) alpha=255;
   return(ColorToARGB(c,(uchar)alpha));
  }

string SwingLabel(int cls)
  {
   if(cls==0) return("HH");
   if(cls==1) return("HL");
   if(cls==2) return("LH");
   return("LL");
  }

string TrendTxt(int tr)
  {
   if(tr>0) return("Haussier");
   if(tr<0) return("Baissier");
   return("Neutre");
  }

//+------------------------------------------------------------------+
//| JOURNAL D'EVENEMENTS (pour l'export JSON)                        |
//+------------------------------------------------------------------+
void RecordBreak(bool choch,datetime tSwing,double level,datetime tBreak,bool internal)
  {
   int n=ArraySize(g_brk);
   ArrayResize(g_brk,n+1);
   for(int i=n;i>0;i--) g_brk[i]=g_brk[i-1];
   g_brk[0].t=tBreak;
   g_brk[0].tSwing=tSwing;
   g_brk[0].level=level;
   g_brk[0].type=choch?1:0;
   g_brk[0].internal=internal;
   if(n+1>40) ArrayResize(g_brk,40);
  }

void RecordSweep(datetime t,double level,bool isHigh)
  {
   int n=ArraySize(g_swp);
   ArrayResize(g_swp,n+1);
   for(int i=n;i>0;i--) g_swp[i]=g_swp[i-1];
   g_swp[0].t=t;
   g_swp[0].level=level;
   g_swp[0].isHigh=isHigh;
   if(n+1>40) ArrayResize(g_swp,40);
  }

void RecordEq(datetime ta,double pa,datetime tb,double pb,bool isHigh)
  {
   int n=ArraySize(g_eq);
   ArrayResize(g_eq,n+1);
   for(int i=n;i>0;i--) g_eq[i]=g_eq[i-1];
   g_eq[0].ta=ta;
   g_eq[0].tb=tb;
   g_eq[0].pa=pa;
   g_eq[0].pb=pb;
   g_eq[0].isHigh=isHigh;
   if(n+1>20) ArrayResize(g_eq,20);
  }

//+------------------------------------------------------------------+
//| OUTILS GRAPHIQUES                                                |
//+------------------------------------------------------------------+
void SetRectPro(string nm,datetime t1,double p1,datetime t2,double p2,
                color c,int style,int width,bool fill)
  {
   bool isNew=(ObjectFind(0,nm)<0);
   if(isNew)
     {
      ObjectCreate(0,nm,OBJ_RECTANGLE,0,t1,p1,t2,p2);
      ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,nm,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,nm,OBJPROP_BACK,true);
      ObjectSetInteger(0,nm,OBJPROP_COLOR,c);
      ObjectSetInteger(0,nm,OBJPROP_STYLE,style);
      ObjectSetInteger(0,nm,OBJPROP_WIDTH,width);
      ObjectSetInteger(0,nm,OBJPROP_FILL,fill);
     }
   ObjectSetInteger(0,nm,OBJPROP_TIME,0,t1);
   ObjectSetDouble(0,nm,OBJPROP_PRICE,0,p1);
   ObjectSetInteger(0,nm,OBJPROP_TIME,1,t2);
   ObjectSetDouble(0,nm,OBJPROP_PRICE,1,p2);
  }

void SetTrendPro(string nm,datetime t1,double p1,datetime t2,double p2,
                 color c,int style,int width)
  {
   bool isNew=(ObjectFind(0,nm)<0);
   if(isNew)
     {
      ObjectCreate(0,nm,OBJ_TREND,0,t1,p1,t2,p2);
      ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,nm,OBJPROP_HIDDEN,true);
      ObjectSetInteger(0,nm,OBJPROP_BACK,true);
      ObjectSetInteger(0,nm,OBJPROP_COLOR,c);
      ObjectSetInteger(0,nm,OBJPROP_STYLE,style);
      ObjectSetInteger(0,nm,OBJPROP_WIDTH,width);
      ObjectSetInteger(0,nm,OBJPROP_RAY_RIGHT,false);
     }
   ObjectSetInteger(0,nm,OBJPROP_TIME,0,t1);
   ObjectSetDouble(0,nm,OBJPROP_PRICE,0,p1);
   ObjectSetInteger(0,nm,OBJPROP_TIME,1,t2);
   ObjectSetDouble(0,nm,OBJPROP_PRICE,1,p2);
  }

void SetTextPro(string nm,string txt,datetime t,double p,color c,int size,
                ENUM_ANCHOR_POINT anchor)
  {
   bool isNew=(ObjectFind(0,nm)<0);
   if(isNew)
     {
      ObjectCreate(0,nm,OBJ_TEXT,0,t,p);
      ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,nm,OBJPROP_HIDDEN,true);
      ObjectSetString(0,nm,OBJPROP_FONT,"Arial");
      ObjectSetString(0,nm,OBJPROP_TEXT,txt);
      ObjectSetInteger(0,nm,OBJPROP_COLOR,c);
      ObjectSetInteger(0,nm,OBJPROP_FONTSIZE,size);
      ObjectSetInteger(0,nm,OBJPROP_ANCHOR,anchor);
      ObjectSetInteger(0,nm,OBJPROP_ZORDER,0);
      ObjectSetInteger(0,nm,OBJPROP_BACK,true);   // comme avant : texts des zones derriere les bougies
      ObjectSetInteger(0,nm,OBJPROP_TIME,0,t);
      ObjectSetDouble(0,nm,OBJPROP_PRICE,0,p);
      return;
     }
   ObjectSetInteger(0,nm,OBJPROP_TIME,0,t);
   ObjectSetDouble(0,nm,OBJPROP_PRICE,0,p);
  }

void PushAlive(string nm)
  {
   int n=ArraySize(g_alive);
   if(n>0 && g_alive[n-1]==nm) return;
   ArrayResize(g_alive,n+1);
   g_alive[n]=nm;
  }

bool IsAlive(string nm)
  {
   for(int i=0;i<ArraySize(g_alive);i++)
      if(g_alive[i]==nm) return(true);
   return(false);
  }

bool HasAlive(string name)
  {
   int lo=0,hi=ArraySize(g_sorted)-1;
   while(lo<=hi)
     {
      int mid=(lo+hi)/2;
      int cmp=StringCompare(g_sorted[mid],name);
      if(cmp==0) return(true);
      if(cmp<0) lo=mid+1;
      else      hi=mid-1;
     }
   return(false);
  }

//--- supprime les objets crees au rebuild precedent et devenus inutiles
void SyncPurge()
  {
   int n=ArraySize(g_alive);
   ArrayResize(g_sorted,n);
   for(int i=0;i<n;i++)
      g_sorted[i]=g_alive[i];
   ArraySort(g_sorted);

   for(int i=0;i<ArraySize(g_prev);i++)
     {
      string nm=g_prev[i];
      if(!HasAlive(nm))
         ObjectDelete(0,nm);
     }

   ArrayResize(g_prev,n);
   for(int i=0;i<n;i++)
      g_prev[i]=g_alive[i];
  }

bool ShouldShow(string n)
  {
   if(StringFind(n,"SMCZ_UI_")==0) return(true);
   if(StringFind(n,"SMCZ_SWII_")==0) return(g_show[G_INT]);
   if(StringFind(n,"SMCZ_SWIS_")==0) return(g_show[G_SWG]);
   if(StringFind(n,"SMCZ_BOSI_")==0) return(g_show[G_BOS]);
   if(StringFind(n,"SMCZ_BOSS_")==0) return(g_show[G_BOS]);
   if(StringFind(n,"SMCZ_CHOCHI_")==0) return(g_show[G_CHOCH]);
   if(StringFind(n,"SMCZ_CHOCHS_")==0) return(g_show[G_CHOCH]);
   if(StringFind(n,"SMCZ_OB_")==0)   return(g_show[G_OB]);
   if(StringFind(n,"SMCZ_FVG_")==0)  return(g_show[G_FVG]);
   if(StringFind(n,"SMCZ_EQ_")==0)   return(g_show[G_EQ]);
   if(StringFind(n,"SMCZ_SWP_")==0)  return(g_show[G_SWP]);
   if(StringFind(n,"SMCZ_PD_")==0)   return(g_show[G_PD]);
   if(StringFind(n,"SMCZ_KEY_")==0)  return(g_show[G_KEY]);
   if(StringFind(n,"SMCZ_KZ_")==0)   return(g_show[G_KZ]);
   return(true);
  }

void ApplyVisibility()
  {
   for(int i=0;i<ArraySize(g_alive);i++)
     {
      string nm=g_alive[i];
      bool vis=ShouldShow(nm);
      ObjectSetInteger(0,nm,OBJPROP_TIMEFRAMES,vis?OBJ_ALL_PERIODS:OBJ_NO_PERIODS);
     }
  }

//+------------------------------------------------------------------+
//| ALERTES                                                          |
//+------------------------------------------------------------------+
bool AlreadySeen(string key)
  {
   int n=ArraySize(g_seen);
   for(int i=0;i<n;i++)
      if(g_seen[i]==key) return(true);
   if(n>=2000)
     {
      ArrayRemove(g_seen,0,1000);  // fenetre glissante : jamais de doublon par saturation
      n=ArraySize(g_seen);
     }
   ArrayResize(g_seen,n+1);
   g_seen[n]=key;
   return(false);
  }

void FireAlert(string key,string msg)
  {
   if(g_initMs>0 && GetTickCount()-g_initMs<8000) return;  // pas d'alerte a l'attachement
   if(AlreadySeen(key)) return;
   uint now=GetTickCount();
   if(now-g_lastAlertMs<1500 && g_lastAlertKey==key) return;
   g_lastAlertKey=key;
   g_lastAlertMs=now;
   g_lastAlertMsg=msg;
   g_lastAlertTime=TimeCurrent();
   string full="SMC Zones Pro ["+_Symbol+" "+TF()+"] : "+msg;
   if(InpAlertPopup) Alert(full);
   if(InpAlertPush)  SendNotification(full);
   if(InpAlertMail)  SendMail("SMC Zones Pro",full);
  }

//+------------------------------------------------------------------+
//| CHARGEMENT DES SERIES                                            |
//+------------------------------------------------------------------+
bool LoadSeries(const datetime &t_arr[],const double &o_arr[],const double &h_arr[],
                const double &l_arr[],const double &c_arr[],int rates_total)
  {
   int n=rates_total;
   if(InpMaxBars>0 && n>InpMaxBars) n=InpMaxBars;
   if(n<60) return(false);

   ArraySetAsSeries(G_time,true);
   ArraySetAsSeries(G_open,true);
   ArraySetAsSeries(G_high,true);
   ArraySetAsSeries(G_low,true);
   ArraySetAsSeries(G_close,true);
   ArraySetAsSeries(g_atr,true);

   bool ok=true;
   if(CopyTime(_Symbol,_Period,0,n,G_time)!=n)     ok=false;
   if(CopyOpen(_Symbol,_Period,0,n,G_open)!=n)     ok=false;
   if(CopyHigh(_Symbol,_Period,0,n,G_high)!=n)     ok=false;
   if(CopyLow(_Symbol,_Period,0,n,G_low)!=n)       ok=false;
   if(CopyClose(_Symbol,_Period,0,n,G_close)!=n)   ok=false;

   if(!ok)
     {
      if(InpVerbose && !g_seriesOK)
         Print("SMC_Zones_Pro: copie partielle des series (err=",GetLastError(),"), repli OnCalculate");
      ArrayResize(G_time,n);
      ArrayResize(G_open,n);
      ArrayResize(G_high,n);
      ArrayResize(G_low,n);
      ArrayResize(G_close,n);
      //--- tableaux OnCalculate : index 0 = barre la plus ancienne,
      //    G_* sont en mode serie (index 0 = barre courante) -> inversion obligatoire
      for(int i=0;i<n;i++)
        {
         int src=n-1-i;
         G_time[i]=t_arr[src];
         G_open[i]=o_arr[src];
         G_high[i]=h_arr[src];
         G_low[i]=l_arr[src];
         G_close[i]=c_arr[src];
        }
     }
   g_seriesOK=ok;

   ArrayResize(g_atr,n);
   bool atrOK=false;
   if(g_hATR!=INVALID_HANDLE)
     {
      if(CopyBuffer(g_hATR,0,0,n,g_atr)==n) atrOK=true;
     }
   if(!atrOK)
     {
      if(InpVerbose)
         Print("SMC_Zones_Pro: ATR indisponible (err=",GetLastError(),"), calcul local");
      ArraySetAsSeries(g_atr,true);
      ArrayResize(g_atr,n);
      double sum=0.0;
      int lim=MathMin(n,InpATRPeriod);
      for(int i=0;i<n;i++)
        {
         double rng=G_high[i]-G_low[i];
         if(i<lim) { sum+=rng; g_atr[i]=sum/(i+1); }
         else       g_atr[i]=rng;
        }
     }
   return(true);
  }

//+------------------------------------------------------------------+
//| ORDER BLOCKS                                                     |
//+------------------------------------------------------------------+
void ClearOB()
  {
   for(int i=0;i<ArraySize(g_ob);i++)
      delete g_ob[i];
   ArrayResize(g_ob,0);
  }

void RemoveOB(int idx)
  {
   int n=ArraySize(g_ob);
   if(idx<0 || idx>=n) return;
   delete g_ob[idx];
   for(int i=idx;i<n-1;i++)
      g_ob[i]=g_ob[i+1];
   ArrayResize(g_ob,n-1);
  }

int CountOB(bool bull)
  {
   int c=0;
   for(int i=0;i<ArraySize(g_ob);i++)
      if(g_ob[i].bull==bull) c++;
   return(c);
  }

void AddOB(bool bull,datetime t,double top,double bottom)
  {
   if(top<=bottom) return;
   for(int i=0;i<ArraySize(g_ob);i++)
     {
      if(g_ob[i].bull!=bull) continue;
      double hi=MathMin(g_ob[i].top,top);
      double lo=MathMax(g_ob[i].bottom,bottom);
      double ov=hi-lo;
      if(ov>0.0)
        {
         double h1=g_ob[i].top-g_ob[i].bottom;
         double h2=top-bottom;
         double hm=MathMin(h1,h2);
         if(hm>0.0 && ov/hm>0.5)
           {
            RemoveOB(i);
            i--;
           }
        }
     }

   COrderBlock *ob=new COrderBlock();
   ob.t=t;
   ob.top=top;
   ob.bottom=bottom;
   ob.bull=bull;
   ob.tEnd=AddBars(t,InpOBExtend);
   int n=ArraySize(g_ob);
   ArrayResize(g_ob,n+1);
   g_ob[n]=ob;

   while(CountOB(bull)>InpOBMax)
     {
      int oldest=-1;
      datetime best=0;
      for(int i=0;i<ArraySize(g_ob);i++)
        {
         if(g_ob[i].bull!=bull) continue;
         if(oldest<0 || g_ob[i].t<best) { oldest=i; best=g_ob[i].t; }
        }
      if(oldest<0) break;
      RemoveOB(oldest);
     }
  }

void TryCreateOB(bool bull,datetime originTime,datetime breakTime,double breakPrice)
  {
   int bBreak=BarOf(breakTime);
   int bOrigin=BarOf(originTime);
   if(bBreak<2 || bOrigin<0) return;
   int first=MathMin(bOrigin,bBreak-1);
   if(first<=0) return;

   int found=-1;
   for(int b=bBreak-1;b>=first && b>=1;b--)
     {
      bool bear=(G_close[b]<G_open[b]);
      bool bullc=(G_close[b]>G_open[b]);
      if(bull && bear)  { found=b; break; }
      if(!bull && bullc) { found=b; break; }
     }
   if(found<0) return;

   double top,bottom;
   if(InpOBUseBody)
     {
      top   =MathMax(G_open[found],G_close[found]);
      bottom=MathMin(G_open[found],G_close[found]);
     }
   else
     {
      top   =G_high[found];
      bottom=G_low[found];
     }
   if(top<=bottom) return;

   double atr=AtrAt(bBreak);
   double impulse=bull ? (breakPrice-bottom) : (top-breakPrice);
   if(atr>0.0 && impulse<InpOBMinATR*atr) return;

   AddOB(bull,G_time[found],top,bottom);
  }

void FinalizeOB()
  {
   for(int i=0;i<ArraySize(g_ob);i++)
     {
      COrderBlock *ob=g_ob[i];
      if(ob==NULL) continue;
      int b0=BarOf(ob.t);
      ob.mitigated=false;
      ob.mitTime=0;
      if(b0>0)
        {
         for(int b=b0-1;b>=1;b--)
           {
            bool through=ob.bull ? (G_close[b]<ob.bottom) : (G_close[b]>ob.top);
            if(through)
              {
               ob.mitigated=true;
               ob.mitTime=G_time[b];
               break;
              }
           }
        }
      datetime limit=AddBars(ob.t,InpOBExtend);
      if(ob.mitigated && ob.mitTime>0 && ob.mitTime<limit)
         limit=ob.mitTime;
      if(limit>AddBars(G_time[0],2))
         limit=AddBars(G_time[0],2);
      ob.tEnd=limit;
      ob.name="SMCZ_OB_"+(ob.bull?"B_":"S_")+IntegerToString((int)ob.t);
     }
  }

void DrawOBs()
  {
   for(int i=0;i<ArraySize(g_ob);i++)
     {
      COrderBlock *ob=g_ob[i];
      if(ob==NULL) continue;

      bool draw=true;
      color base=ob.bull?InpOBBullColor:InpOBBearColor;
      int alpha=InpOBAlpha;
      if(ob.mitigated)
        {
         if(InpMitigation==MITIG_DELETE)   draw=false;
         else if(InpMitigation==MITIG_GRAY){ base=clrGray; alpha=MathMin(InpOBAlpha,28); }
        }
      if(!draw) continue;

      SetRectPro(ob.name,ob.t,ob.top,ob.tEnd,ob.bottom,
                 ZoneColor(base,alpha),STYLE_SOLID,1,true);
      PushAlive(ob.name);

      string ln="SMCZ_OB_L_"+IntegerToString((int)ob.t);
      string txt=(ob.bull?"OB+ ":"OB- ")+DoubleToString(ob.bull?ob.top:ob.bottom,_Digits);
      double ly=ob.bull?ob.top:ob.bottom;
      SetTextPro(ln,txt,ob.tEnd,ly,
                 ob.mitigated?clrGray:(ob.bull?InpOBBullColor:InpOBBearColor),
                 InpFontSize,ob.bull?ANCHOR_LEFT_LOWER:ANCHOR_LEFT_UPPER);
      PushAlive(ln);
     }
  }

//+------------------------------------------------------------------+
//| FAIR VALUE GAPS                                                  |
//+------------------------------------------------------------------+
void ClearFVG()
  {
   for(int i=0;i<ArraySize(g_fvg);i++)
      delete g_fvg[i];
   ArrayResize(g_fvg,0);
  }

void RemoveFVG(int idx)
  {
   int n=ArraySize(g_fvg);
   if(idx<0 || idx>=n) return;
   delete g_fvg[idx];
   for(int i=idx;i<n-1;i++)
      g_fvg[i]=g_fvg[i+1];
   ArrayResize(g_fvg,n-1);
  }

int CountFVG(bool bull)
  {
   int c=0;
   for(int i=0;i<ArraySize(g_fvg);i++)
      if(g_fvg[i].bull==bull) c++;
   return(c);
  }

void AddFVG(bool bull,datetime t,double top,double bottom)
  {
   if(top<=bottom) return;
   CFVG *g=new CFVG();
   g.t=t;
   g.top=top;
   g.bottom=bottom;
   g.bull=bull;
   int n=ArraySize(g_fvg);
   ArrayResize(g_fvg,n+1);
   g_fvg[n]=g;

   while(CountFVG(bull)>InpFVGMax)
     {
      int oldest=-1;
      datetime best=0;
      for(int i=0;i<ArraySize(g_fvg);i++)
        {
         if(g_fvg[i].bull!=bull) continue;
         if(oldest<0 || g_fvg[i].t<best) { oldest=i; best=g_fvg[i].t; }
        }
      if(oldest<0) break;
      RemoveFVG(oldest);
     }
  }

void DetectFVGs()
  {
   int n=ArraySize(G_time);
   for(int i=n-3;i>=1;i--)
     {
      if(i+2>=n) continue;
      if(G_low[i]>G_high[i+2])
        {
         double gap=G_low[i]-G_high[i+2];
         if(gap>=InpFVGMinATR*AtrAt(i+1))
            AddFVG(true,G_time[i+1],G_low[i],G_high[i+2]);
        }
      if(G_high[i]<G_low[i+2])
        {
         double gap=G_low[i+2]-G_high[i];
         if(gap>=InpFVGMinATR*AtrAt(i+1))
            AddFVG(false,G_time[i+1],G_low[i+2],G_high[i]);
        }
     }
  }

void FinalizeFVG()
  {
   for(int k=0;k<ArraySize(g_fvg);k++)
     {
      CFVG *g=g_fvg[k];
      if(g==NULL) continue;
      int b0=BarOf(g.t);
      g.filled=false;
      g.fillTime=0;
      double bot=g.bottom;
      double top=g.top;
      if(b0>0)
        {
         for(int b=b0-1;b>=1;b--)
           {
            if(g.bull)
              {
               if(InpFVGShrink && G_low[b]>bot && G_low[b]<top)
                  bot=G_low[b];
               if(G_low[b]<=g.bottom)
                 {
                  g.filled=true;
                  g.fillTime=G_time[b];
                  break;
                 }
              }
            else
              {
               if(InpFVGShrink && G_high[b]<top && G_high[b]>bot)
                  top=G_high[b];
               if(G_high[b]>=g.top)
                 {
                  g.filled=true;
                  g.fillTime=G_time[b];
                  break;
                 }
              }
           }
        }
      g.bottom=bot;
      g.top=top;
      datetime limit=AddBars(g.t,InpOBExtend);
      if(g.fillTime>0 && g.fillTime<limit) limit=g.fillTime;
      if(limit>AddBars(G_time[0],2)) limit=AddBars(G_time[0],2);
      g.tEnd=limit;
      g.name="SMCZ_FVG_"+(g.bull?"B_":"S_")+IntegerToString((int)g.t);
     }
  }

void DrawFVGs()
  {
   for(int i=0;i<ArraySize(g_fvg);i++)
     {
      CFVG *g=g_fvg[i];
      if(g==NULL) continue;
      color base=g.bull?InpFVGBullColor:InpFVGBearColor;
      int alpha=g.filled?MathMax(8,InpFVGAlpha/3):InpFVGAlpha;
      SetRectPro(g.name,g.t,g.top,g.tEnd,g.bottom,
                 ZoneColor(base,alpha),STYLE_SOLID,1,true);
      PushAlive(g.name);
     }
  }

//+------------------------------------------------------------------+
//| STRUCTURE                                                        |
//+------------------------------------------------------------------+
void DrawSwingMarkers(CStructure &st)
  {
   string pfx=st.internal?"SMCZ_SWII_":"SMCZ_SWIS_";
   int style=st.internal?STYLE_DOT:STYLE_SOLID;
   int n=ArraySize(st.sw);
   int prevH=-1,prevL=-1;

   for(int s=0;s<n;s++)
     {
      if(st.sw[s].isHigh)
        {
         if(prevH>=0 && st.sw[s].t>=g_drawFrom && st.sw[prevH].t>=g_drawFrom)
           {
            string nm=pfx+"LH_"+IntegerToString((int)st.sw[s].t);
            SetTrendPro(nm,st.sw[prevH].t,st.sw[prevH].p,st.sw[s].t,st.sw[s].p,
                        InpStructColor,style,1);
            PushAlive(nm);
           }
         prevH=s;
        }
      else
        {
         if(prevL>=0 && st.sw[s].t>=g_drawFrom && st.sw[prevL].t>=g_drawFrom)
           {
            string nm=pfx+"LL_"+IntegerToString((int)st.sw[s].t);
            SetTrendPro(nm,st.sw[prevL].t,st.sw[prevL].p,st.sw[s].t,st.sw[s].p,
                        InpStructColor,style,1);
            PushAlive(nm);
           }
         prevL=s;
        }
     }

   for(int s=0;s<n;s++)
     {
      if(st.sw[s].t<g_drawFrom) continue;
      string nm=pfx+"T_"+IntegerToString((int)st.sw[s].t);
      double off=AtrAt(BarOf(st.sw[s].t))*0.15;
      double py=st.sw[s].isHigh?st.sw[s].p+off:st.sw[s].p-off;
      SetTextPro(nm,SwingLabel(st.sw[s].cls),st.sw[s].t,py,
                 InpStructColor,MathMax(6,InpFontSize-1),
                 st.sw[s].isHigh?ANCHOR_LOWER:ANCHOR_UPPER);
      PushAlive(nm);
     }
  }

void DrawBreak(CStructure &st,bool choch,datetime tSwing,double price,
               datetime tBreak,double breakPrice)
  {
   if(tBreak<g_drawFrom) return;
   string pfx=st.internal?(choch?"SMCZ_CHOCHI_":"SMCZ_BOSI_")
                          :(choch?"SMCZ_CHOCHS_":"SMCZ_BOSS_");
   int style=st.internal?STYLE_DOT:STYLE_SOLID;
   color col=choch?InpCHoCHColor:InpBOSColor;
   string id=IntegerToString((int)tBreak)+"_"+IntegerToString((int)(price*100.0));
   RecordBreak(choch,tSwing,price,tBreak,st.internal);

   string nm=pfx+"L_"+id;
   SetTrendPro(nm,tSwing,price,tBreak,price,col,style,2);
   PushAlive(nm);

   datetime mid=(datetime)((long)tSwing+((long)tBreak-(long)tSwing)/2);
   double off=AtrAt(BarOf(tBreak))*0.35;
   string tx=pfx+"T_"+id;
   SetTextPro(tx,choch?"CHoCH":"BOS",mid,
              choch?(price+off):(price-off),col,InpFontSize,
              choch?ANCHOR_LOWER:ANCHOR_UPPER);
   PushAlive(tx);

   if(!g_built || tBreak<=g_armed) return;
   if(InpAlertSwingOnly && st.internal) return;
   if(choch)
     {
      if(InpAlertCHoCH)
         FireAlert("CHOCH"+id,"CHoCH "+(st.internal?"interne ":"swing ")
                   +DoubleToString(price,_Digits));
     }
   else
     {
      if(InpAlertBOS)
         FireAlert("BOS"+id,"BOS "+(st.internal?"interne ":"swing ")
                   +DoubleToString(price,_Digits));
     }
  }

void BuildStructure(CStructure &st)
  {
   ArrayResize(st.sw,0);
   st.trend=0;
   int total=ArraySize(G_time);
   int L=st.len;
   if(L<1 || total<L*2+20) return;

   //--- 1) fractales confirmees (bougies fermees)
   for(int i=total-1-L;i>=1+L;i--)
     {
      bool isH=true,isL=true;
      for(int k=1;k<=L;k++)
        {
         if(G_high[i]<=G_high[i-k] || G_high[i]<=G_high[i+k]) isH=false;
         if(G_low[i]>=G_low[i-k]   || G_low[i]>=G_low[i+k])   isL=false;
         if(!isH && !isL) break;
        }
      if(!isH && !isL) continue;

      int idx=ArraySize(st.sw);
      ArrayResize(st.sw,idx+1);
      st.sw[idx].t=G_time[i];
      st.sw[idx].conf=(datetime)((long)G_time[i]+(long)L*(long)PeriodSeconds(_Period));
      st.sw[idx].isHigh=isH;
      st.sw[idx].p=isH?G_high[i]:G_low[i];
      st.sw[idx].cls=-1;
     }

   int nsw=ArraySize(st.sw);
   if(nsw<2) return;

   //--- 2) classification
   double lastH=0.0,lastL=0.0;
   for(int s=0;s<nsw;s++)
     {
      if(st.sw[s].isHigh)
        {
         st.sw[s].cls=(lastH>0.0 && st.sw[s].p>lastH)?0:2;
         lastH=st.sw[s].p;
        }
      else
        {
         st.sw[s].cls=(lastL>0.0 && st.sw[s].p>lastL)?1:3;
         lastL=st.sw[s].p;
        }
     }

   //--- 3) replay des barres fermees
   double   aHP[],aLP[];
   datetime aHT[],aLT[];
   ArrayResize(aHP,nsw); ArrayResize(aHT,nsw);
   ArrayResize(aLP,nsw); ArrayResize(aLT,nsw);
   int nH=0,nL=0;
   int sp=0;
   int lastHighSwing=-1,lastLowSwing=-1;

   for(int b=total-2;b>=1;b--)
     {
      while(sp<nsw && st.sw[sp].conf<=G_time[b])
        {
         if(st.sw[sp].isHigh)
           {
            aHP[nH]=st.sw[sp].p;
            aHT[nH]=st.sw[sp].t;
            lastHighSwing=sp;
            nH++;
           }
         else
           {
            aLP[nL]=st.sw[sp].p;
            aLT[nL]=st.sw[sp].t;
            lastLowSwing=sp;
            nL++;
           }
         sp++;
        }

      double brkUp=InpUseCloseBreak?G_close[b]:G_high[b];
      double brkDn=InpUseCloseBreak?G_close[b]:G_low[b];

      //--- cassure haussiere
      int idxH=-1;
      for(int k=nH-1;k>=0;k--)
         if(brkUp>aHP[k]) { idxH=k; break; }
      if(idxH>=0)
        {
         double lvl=aHP[idxH];
         datetime lt=aHT[idxH];
         bool choch=(st.trend==-1);
         st.trend=1;
         DrawBreak(st,choch,lt,lvl,G_time[b],brkUp);
         if(lastLowSwing>=0 && st.sw[lastLowSwing].t<G_time[b])
            TryCreateOB(true,st.sw[lastLowSwing].t,G_time[b],brkUp);
         //--- compacte : ne garde que les niveaux non casses
         int w=0;
         for(int k=0;k<nH;k++)
            if(aHP[k]>=brkUp)
              {
               aHP[w]=aHP[k];
               aHT[w]=aHT[k];
               w++;
              }
         nH=w;
        }

      //--- cassure baissiere
      int idxL=-1;
      for(int k=nL-1;k>=0;k--)
         if(brkDn<aLP[k]) { idxL=k; break; }
      if(idxL>=0)
        {
         double lvl=aLP[idxL];
         datetime lt=aLT[idxL];
         bool choch=(st.trend==1);
         st.trend=-1;
         DrawBreak(st,choch,lt,lvl,G_time[b],brkDn);
         if(lastHighSwing>=0 && st.sw[lastHighSwing].t<G_time[b])
            TryCreateOB(false,st.sw[lastHighSwing].t,G_time[b],brkDn);
         int w=0;
         for(int k=0;k<nL;k++)
            if(aLP[k]<=brkDn)
              {
               aLP[w]=aLP[k];
               aLT[w]=aLT[k];
               w++;
              }
         nL=w;
        }
     }

   DrawSwingMarkers(st);
  }

//+------------------------------------------------------------------+
//| LIQUIDITE : EQH/EQL, sweeps                                      |
//+------------------------------------------------------------------+
void DrawEqualLevels()
  {
   int n=ArraySize(g_swing.sw);
   if(n<3) return;
   for(int s=1;s<n;s++)
     {
      if(g_swing.sw[s].t<g_drawFrom) continue;
      for(int p=s-1;p>=0;p--)
        {
         if(g_swing.sw[p].isHigh!=g_swing.sw[s].isHigh) continue;
         double tol=InpEQTolATR*AtrAt(BarOf(g_swing.sw[s].t));
         double d=MathAbs(g_swing.sw[s].p-g_swing.sw[p].p);
         if(d<=tol)
           {
            string id=IntegerToString((int)g_swing.sw[s].t);
            RecordEq(g_swing.sw[p].t,g_swing.sw[p].p,g_swing.sw[s].t,g_swing.sw[s].p,g_swing.sw[s].isHigh);
            string nm="SMCZ_EQ_L"+id;
            SetTrendPro(nm,g_swing.sw[p].t,g_swing.sw[p].p,
                        g_swing.sw[s].t,g_swing.sw[s].p,InpEQColor,STYLE_DOT,1);
            PushAlive(nm);
            string tx="SMCZ_EQ_T"+id;
            SetTextPro(tx,g_swing.sw[s].isHigh?"EQH":"EQL",
                       g_swing.sw[s].t,g_swing.sw[s].p,InpEQColor,InpFontSize,
                       g_swing.sw[s].isHigh?ANCHOR_LOWER:ANCHOR_UPPER);
            PushAlive(tx);
            break;
           }
        }
     }
  }

void DrawSweeps()
  {
   int n=ArraySize(G_time);
   int ns=ArraySize(g_swing.sw);
   if(n<10 || ns<2) return;

   double   hp[],lp[];
   datetime ht[],lt[];
   bool     hu[],lu[];
   ArrayResize(hp,ns); ArrayResize(ht,ns); ArrayResize(hu,ns);
   ArrayResize(lp,ns); ArrayResize(lt,ns); ArrayResize(lu,ns);
   int nh=0,nl=0,sp=0,count=0;

   for(int b=n-2;b>=1;b--)
     {
      while(sp<ns && g_swing.sw[sp].conf<=G_time[b])
        {
         if(g_swing.sw[sp].isHigh)
           {
            hp[nh]=g_swing.sw[sp].p;
            ht[nh]=g_swing.sw[sp].t;
            hu[nh]=false;
            nh++;
           }
         else
           {
            lp[nl]=g_swing.sw[sp].p;
            lt[nl]=g_swing.sw[sp].t;
            lu[nl]=false;
            nl++;
           }
         sp++;
        }

      for(int k=nh-1;k>=0;k--)
        {
         if(hu[k]) continue;
         if(G_high[b]>hp[k] && G_close[b]<hp[k])
           {
            hu[k]=true;
            if(count<InpMaxSweeps && G_time[b]>=g_drawFrom)
              {
               string id=IntegerToString((int)G_time[b])+"_H";
               RecordSweep(G_time[b],hp[k],true);
               string nm="SMCZ_SWP_"+id;
               SetTextPro(nm,"SWEEP",G_time[b],G_high[b]+AtrAt(b)*0.1,
                          InpSweepColor,InpFontSize,ANCHOR_LOWER);
               PushAlive(nm);
               if(g_built && G_time[b]>=g_armed && InpAlertSweep)
                  FireAlert("SWEEP"+id,"Sweep de liquidite (haut) "+DoubleToString(hp[k],_Digits));
              }
            count++;
            break;
           }
        }

      for(int k=nl-1;k>=0;k--)
        {
         if(lu[k]) continue;
         if(G_low[b]<lp[k] && G_close[b]>lp[k])
           {
            lu[k]=true;
            if(count<InpMaxSweeps && G_time[b]>=g_drawFrom)
              {
               string id=IntegerToString((int)G_time[b])+"_L";
               RecordSweep(G_time[b],lp[k],false);
               string nm="SMCZ_SWP_"+id;
               SetTextPro(nm,"SWEEP",G_time[b],G_low[b]-AtrAt(b)*0.1,
                          InpSweepColor,InpFontSize,ANCHOR_UPPER);
               PushAlive(nm);
               if(g_built && G_time[b]>=g_armed && InpAlertSweep)
                  FireAlert("SWEEP"+id,"Sweep de liquidite (bas) "+DoubleToString(lp[k],_Digits));
              }
            count++;
            break;
           }
        }
     }
  }

void DrawPremiumDiscount()
  {
   int ns=ArraySize(g_swing.sw);
   if(ns<2) return;
   int ih=-1,il=-1;
   for(int s=ns-1;s>=0;s--)
     {
      if(ih<0 && g_swing.sw[s].isHigh) ih=s;
      if(il<0 && !g_swing.sw[s].isHigh) il=s;
      if(ih>=0 && il>=0) break;
     }
   if(ih<0 || il<0) return;
   double hi=g_swing.sw[ih].p;
   double lo=g_swing.sw[il].p;
   if(hi<=lo) return;
   datetime t0=(g_swing.sw[ih].t<g_swing.sw[il].t)?g_swing.sw[ih].t:g_swing.sw[il].t;
   datetime t1=AddBars(G_time[0],20);
   double eq=(hi+lo)/2.0;

   SetRectPro("SMCZ_PD_PREM",t0,hi,t1,eq,InpPDColor,STYLE_DOT,1,false);
   PushAlive("SMCZ_PD_PREM");
   SetRectPro("SMCZ_PD_DISC",t0,eq,t1,lo,InpPDColor,STYLE_DOT,1,false);
   PushAlive("SMCZ_PD_DISC");
   SetTrendPro("SMCZ_PD_EQ",t0,eq,t1,eq,InpPDColor,STYLE_DASH,1);
   PushAlive("SMCZ_PD_EQ");

   SetTextPro("SMCZ_PD_TP","Premium",t1,hi,InpPDColor,InpFontSize,ANCHOR_LEFT_UPPER);
   PushAlive("SMCZ_PD_TP");
   SetTextPro("SMCZ_PD_TD","Discount",t1,lo,InpPDColor,InpFontSize,ANCHOR_LEFT_LOWER);
   PushAlive("SMCZ_PD_TD");
   SetTextPro("SMCZ_PD_TE","EQ 50%",t1,eq,InpPDColor,InpFontSize,ANCHOR_LEFT_LOWER);
   PushAlive("SMCZ_PD_TE");
  }

//+------------------------------------------------------------------+
//| NIVEAUX CLES ET KILLZONES                                        |
//+------------------------------------------------------------------+
void DrawKeyLine(string id,string label,double price,datetime tStart)
  {
   if(price<=0.0) return;
   datetime tEnd=AddBars(G_time[0],20);
   if(tStart<=0) tStart=G_time[ArraySize(G_time)-1];
   string nm="SMCZ_KEY_L"+id;
   SetTrendPro(nm,tStart,price,tEnd,price,InpKeyColor,STYLE_DOT,1);
   PushAlive(nm);
   string tx="SMCZ_KEY_T"+id;
   SetTextPro(tx,label+" "+DoubleToString(price,_Digits),tEnd,price,
              InpKeyColor,InpFontSize,ANCHOR_LEFT_LOWER);
   PushAlive(tx);
  }

void DrawKeyLevels()
  {
   datetime tEnd=AddBars(G_time[0],20);

   double pdh=iHigh(_Symbol,PERIOD_D1,1);
   double pdl=iLow(_Symbol,PERIOD_D1,1);
   datetime pd0=iTime(_Symbol,PERIOD_D1,1);
   if(pdh>0.0) DrawKeyLine("PDH","PDH",pdh,pd0);
   if(pdl>0.0) DrawKeyLine("PDL","PDL",pdl,pd0);

   double pwh=iHigh(_Symbol,PERIOD_W1,1);
   double pwl=iLow(_Symbol,PERIOD_W1,1);
   datetime pw0=iTime(_Symbol,PERIOD_W1,1);
   if(pwh>0.0) DrawKeyLine("PWH","PWH",pwh,pw0);
   if(pwl>0.0) DrawKeyLine("PWL","PWL",pwl,pw0);

   double pdo=iOpen(_Symbol,PERIOD_D1,0);
   datetime pdo0=iTime(_Symbol,PERIOD_D1,0);
   if(pdo>0.0) DrawKeyLine("PDO","Open D",pdo,pdo0);

   if(tEnd<=0) return;
  }

void DrawKZDay(datetime d0,double hi,double lo)
  {
   int dayKey=(int)(d0/86400);
   double sL=(InpKZLondonStart+InpServerGMTOffset)*3600.0;
   double sN=(InpKZNYStart+InpServerGMTOffset)*3600.0;
   datetime a0=(datetime)((long)d0+(long)sL);
   datetime a1=(datetime)((long)a0+(long)(InpKZLondonDur*3600.0));
   datetime b0=(datetime)((long)d0+(long)sN);
   datetime b1=(datetime)((long)b0+(long)(InpKZNYDur*3600.0));

   string n1="SMCZ_KZ_L_"+IntegerToString(dayKey);
   SetRectPro(n1,a0,hi,a1,lo,InpKZColor,STYLE_DOT,1,false);
   PushAlive(n1);
   string n2="SMCZ_KZ_N_"+IntegerToString(dayKey);
   SetRectPro(n2,b0,hi,b1,lo,InpKZColor,STYLE_DOT,1,false);
   PushAlive(n2);
  }

void DrawKillzones()
  {
   int n=ArraySize(G_time);
   if(n<10) return;
   double hi=-DBL_MAX,lo=DBL_MAX;
   for(int i=0;i<n;i++)
     {
      if(G_high[i]>hi) hi=G_high[i];
      if(G_low[i]<lo)  lo=G_low[i];
     }
   if(hi<=lo) return;
   double pad=(hi-lo)*0.08;
   hi+=pad;
   lo-=pad;

   int days=0;
   datetime cur=0;
   for(int i=1;i<n && days<InpKZDays;i++)
     {
      MqlDateTime dt;
      TimeToStruct(G_time[i],dt);
      dt.hour=0; dt.min=0; dt.sec=0;
      datetime d0=StructToTime(dt);
      if(d0==cur) continue;
      cur=d0;
      days++;
      DrawKZDay(d0,hi,lo);
     }
  }

//+------------------------------------------------------------------+
//| DASHBOARD                                                        |
//+------------------------------------------------------------------+
void DashLabel(string nm,string txt,int x,int y,color c,int size)
  {
   if(ObjectFind(0,nm)<0)
     {
      ObjectCreate(0,nm,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,nm,OBJPROP_HIDDEN,true);
      ObjectSetString(0,nm,OBJPROP_FONT,"Arial");
     }
   ObjectSetInteger(0,nm,OBJPROP_CORNER,InpCorner);
   ObjectSetInteger(0,nm,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,nm,OBJPROP_YDISTANCE,y);
   ObjectSetString(0,nm,OBJPROP_TEXT,txt);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,c);
   ObjectSetInteger(0,nm,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,nm,OBJPROP_ZORDER,1001);
  }

void DashButton(string nm,string txt,int x,int y,int w,int h,bool on)
  {
   if(ObjectFind(0,nm)<0)
     {
      ObjectCreate(0,nm,OBJ_BUTTON,0,0,0);
      ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,nm,OBJPROP_HIDDEN,false);
      ObjectSetString(0,nm,OBJPROP_FONT,"Arial");
     }
   ObjectSetInteger(0,nm,OBJPROP_CORNER,InpCorner);
   ObjectSetInteger(0,nm,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,nm,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,nm,OBJPROP_XSIZE,w);
   ObjectSetInteger(0,nm,OBJPROP_YSIZE,h);
   ObjectSetString(0,nm,OBJPROP_TEXT,txt);
   ObjectSetInteger(0,nm,OBJPROP_FONTSIZE,InpFontSize);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(0,nm,OBJPROP_BGCOLOR,ColorToARGB(on?C'28,132,76':C'42,48,60',255));
   ObjectSetInteger(0,nm,OBJPROP_BORDER_COLOR,on?C'130,245,180':C'28,32,42');
   ObjectSetInteger(0,nm,OBJPROP_STATE,false);
   ObjectSetInteger(0,nm,OBJPROP_ZORDER,1001);
  }

string TogName(int i)
  {
   switch(i)
     {
      case G_INT:   return("Structure interne");
      case G_SWG:   return("Structure swing");
      case G_BOS:   return("BOS");
      case G_CHOCH: return("CHoCH");
      case G_OB:    return("Order Blocks");
      case G_FVG:   return("FVG");
      case G_EQ:    return("EQH / EQL");
      case G_SWP:   return("Sweeps");
      case G_PD:    return("Premium / Discount");
      case G_KEY:   return("PDH / PDL");
      case G_KZ:    return("Killzones");
     }
   return("?");
  }

void BuildDashboard()
  {
   ObjectsDeleteAll(0,"SMCZ_UI_");
   if(!InpShowDash || StringLen(_Symbol)<1) return;

   int x=InpDashX;
   int y=InpDashY;
   int W=g_dashW;
   color bg=InpDarkPanel?C'52,62,82':C'238,241,245';
   color bd=InpDarkPanel?C'110,160,230':C'150,166,190';
   color fg=InpDarkPanel?clrWhiteSmoke:clrBlack;

   if(ObjectFind(0,"SMCZ_UI_PANEL")<0)
     {
      ObjectCreate(0,"SMCZ_UI_PANEL",OBJ_RECTANGLE_LABEL,0,0,0);
      ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_HIDDEN,true);
     }
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_CORNER,InpCorner);
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_XSIZE,W);
   //--- ColorToARGB(...,255) : sans alpha explicite le panneau laisse voir les bougies
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_BGCOLOR,ColorToARGB(bg,255));
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_BACK,false);
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_COLOR,ColorToARGB(bd,255));
   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_ZORDER,1000);

   int cy=y+4;
   DashLabel("SMCZ_UI_TITLE","SMC ZONES PRO",x+8,cy,fg,MathMax(8,InpFontSize));
   DashButton("SMCZ_UI_MIN",g_collapsed?"+":"-",x+W-26,cy-2,20,16,true);
   cy+=20;

   if(g_collapsed)
     {
      ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_YSIZE,24);
      return;
     }

   for(int i=0;i<G_COUNT;i++)
     {
      DashButton("SMCZ_UI_T"+IntegerToString(i),TogName(i),x+6,cy,W-12,16,g_show[i]);
      cy+=18;
     }

   cy+=4;
   DashLabel("SMCZ_UI_HINFO","INFORMATIONS",x+8,cy,C'150,200,255',MathMax(8,InpFontSize));
   cy+=16;

   string inames[7]={"Tendance interne","Tendance swing","Order Blocks",
                     "FVG","Zone actuelle","OB le plus proche","ATR"};
   for(int i=0;i<7;i++)
     {
      DashLabel("SMCZ_UI_N"+IntegerToString(i),inames[i],x+8,cy,C'170,176,186',InpFontSize);
      DashLabel("SMCZ_UI_V"+IntegerToString(i),"-",x+130,cy,fg,InpFontSize);
      cy+=15;
     }

   //--- barre de bascule de paire (4 boutons)
   cy+=6;
   DashLabel("SMCZ_UI_HP","PAIRES",x+8,cy,C'150,200,255',MathMax(8,InpFontSize));
   cy+=15;
   int bw=(W-14)/5;
   for(int p=0;p<5;p++)
     {
      string base=PairBase(p);
      string sym=ResolveSymbol(base);
      bool act=(sym!="" && sym==_Symbol);
      DashButton("SMCZ_UI_P"+IntegerToString(p),base,
                 x+6+p*(bw+1),cy,bw-1,16,act);
     }
   cy+=21;

   DashLabel("SMCZ_UI_FOOT","Aucun ordre envoye",x+8,cy,C'160,168,182',MathMax(6,InpFontSize-1));
   cy+=18;

   ObjectSetInteger(0,"SMCZ_UI_PANEL",OBJPROP_YSIZE,cy-y+4);
  }

void LoadState()
  {
   g_show[G_INT]  =InpShowInternal;
   g_show[G_SWG]  =InpShowSwing;
   g_show[G_BOS]  =true;
   g_show[G_CHOCH]=true;
   g_show[G_OB]   =InpShowOB;
   g_show[G_FVG]  =InpShowFVG;
   g_show[G_EQ]   =InpShowEQ;
   g_show[G_SWP]  =InpShowSweep;
   g_show[G_PD]   =InpShowPD;
   g_show[G_KEY]  =InpShowKeys;
   g_show[G_KZ]   =InpShowKZ;

   for(int i=0;i<G_COUNT;i++)
     {
      string nm="SMCZPRO_T"+IntegerToString(i);
      if(GlobalVariableCheck(nm))
         g_show[i]=(GlobalVariableGet(nm)>0.5);
     }
   if(GlobalVariableCheck("SMCZPRO_COLLAPSED"))
      g_collapsed=(GlobalVariableGet("SMCZPRO_COLLAPSED")>0.5);
   else
      g_collapsed=false;
  }

void SaveState(int i)
  {
   GlobalVariableSet("SMCZPRO_T"+IntegerToString(i),g_show[i]?1.0:0.0);
  }

//--- un OB chevauche-t-il un FVG encore ouvert ?
bool OBOverlapsFVG(int idx)
  {
   if(idx<0 || idx>=ArraySize(g_ob)) return(false);
   for(int j=0;j<ArraySize(g_fvg);j++)
     {
      if(g_fvg[j].filled) continue;
      double hi=MathMin(g_ob[idx].top,g_fvg[j].top);
      double lo=MathMax(g_ob[idx].bottom,g_fvg[j].bottom);
      if(hi>lo) return(true);
     }
   return(false);
  }

double NearestOBDistance()
  {
   double price=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(price<=0.0) price=G_close[0];
   double best=-1.0;
   for(int i=0;i<ArraySize(g_ob);i++)
     {
      double d=0.0;
      if(price>g_ob[i].top)      d=price-g_ob[i].top;
      else if(price<g_ob[i].bottom) d=g_ob[i].bottom-price;
      if(best<0.0 || d<best) best=d;
     }
   return(best);
  }

string CurrentZone()
  {
   double hi=0.0,lo=0.0;
   RangeHighLow(hi,lo);
   if(hi<=lo || lo<=0.0) return("n/d");
   double eq=(hi+lo)/2.0;
   double price=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(price<=0.0) price=G_close[0];
   double tol=(hi-lo)*0.03;
   if(MathAbs(price-eq)<=tol) return("Equilibrium");
   if(price>eq) return("Premium");
   return("Discount");
  }

void UpdateDashboard()
  {
   if(!InpShowDash) return;
   uint now=GetTickCount();
   if(now-g_lastDash<900) return;
   g_lastDash=now;
   if(ObjectFind(0,"SMCZ_UI_PANEL")<0) BuildDashboard();
   if(g_collapsed) return;

   color pos=C'90,200,130';
   color neg=C'230,120,120';
   int ti=g_int.trend;
   int ts=g_swing.trend;

   ObjectSetString(0,"SMCZ_UI_V0",OBJPROP_TEXT,TrendTxt(ti));
   ObjectSetInteger(0,"SMCZ_UI_V0",OBJPROP_COLOR,ti>0?pos:(ti<0?neg:clrSilver));
   ObjectSetString(0,"SMCZ_UI_V1",OBJPROP_TEXT,TrendTxt(ts));
   ObjectSetInteger(0,"SMCZ_UI_V1",OBJPROP_COLOR,ts>0?pos:(ts<0?neg:clrSilver));
   ObjectSetString(0,"SMCZ_UI_V2",OBJPROP_TEXT,
                   IntegerToString(CountOB(true))+" / "+IntegerToString(CountOB(false)));
   ObjectSetString(0,"SMCZ_UI_V3",OBJPROP_TEXT,
                   IntegerToString(CountFVG(true))+" / "+IntegerToString(CountFVG(false)));
   ObjectSetString(0,"SMCZ_UI_V4",OBJPROP_TEXT,CurrentZone());
   double d=NearestOBDistance();
   ObjectSetString(0,"SMCZ_UI_V5",OBJPROP_TEXT,
                   d<0.0?"n/d":(DoubleToString(d/_Point,0)+" pts"));
   ObjectSetString(0,"SMCZ_UI_V6",OBJPROP_TEXT,
                   DoubleToString(AtrAt(1),_Digits));
  }

void RefreshDashNow()
  {
   g_lastDash=0;
   UpdateDashboard();
  }

//+------------------------------------------------------------------+
//| PRIX : alerte d'entree dans un OB / FVG                          |
//+------------------------------------------------------------------+
void CheckPriceAlerts()
  {
   if(!g_built) return;
   double price=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(price<=0.0) return;

   if(InpAlertOB)
     {
      for(int i=0;i<ArraySize(g_ob);i++)
        {
         if(g_ob[i].mitigated) continue;
         if(price<=g_ob[i].top && price>=g_ob[i].bottom)
           {
            string k="OBIN"+IntegerToString((int)g_ob[i].t);
            string extra=OBOverlapsFVG(i)?" + FVG":"";
            FireAlert(k,"Prix dans l'OB "+(g_ob[i].bull?"demande ":"offre ")
                      +DoubleToString(g_ob[i].bull?g_ob[i].top:g_ob[i].bottom,_Digits)
                      +extra+" | "+CurrentZone());
           }
        }
     }

   if(InpAlertFVG)
     {
      for(int i=0;i<ArraySize(g_fvg);i++)
        {
         if(g_fvg[i].filled) continue;
         if(price<=g_fvg[i].top && price>=g_fvg[i].bottom)
           {
            string k="FVGIN"+IntegerToString((int)g_fvg[i].t);
            FireAlert(k,"Prix dans un FVG "+(g_fvg[i].bull?"haussier":"baissier"));
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| EXPORT JSON (lecture machine pour les IA)                        |
//+------------------------------------------------------------------+
string Dj(double v)
  {
   return(DoubleToString(v,_Digits));
  }

int g_rangeAgeHi=0;
int g_rangeAgeLo=0;

void RangeHighLow(double &hi,double &lo)
  {
   hi=0.0;
   lo=0.0;
   g_rangeAgeHi=0;
   g_rangeAgeLo=0;
   int ns=ArraySize(g_swing.sw);
   int lim=InpRangeMaxBars;
   if(lim<=0) lim=1000000;

   int ih=-1,il=-1;
   for(int s=ns-1;s>=0;s--)
     {
      int age=BarOf(g_swing.sw[s].t);
      if(age>lim) break;
      if(ih<0 && g_swing.sw[s].isHigh) ih=s;
      if(il<0 && !g_swing.sw[s].isHigh) il=s;
      if(ih>=0 && il>=0) break;
     }

   if(ih>=0) { hi=g_swing.sw[ih].p; g_rangeAgeHi=BarOf(g_swing.sw[ih].t); }
   if(il>=0) { lo=g_swing.sw[il].p; g_rangeAgeLo=BarOf(g_swing.sw[il].t); }

   if(hi>0.0 && lo>0.0 && hi>lo) return;

   //--- repli : extremes des N dernieres bougies (range toujours exploitable)
   int n=ArraySize(G_high);
   if(n<20) return;
   int bars=MathMin(lim,n-1);
   if(bars<10) bars=MathMin(10,n-1);
   hi=G_high[0];
   lo=G_low[0];
   for(int b=1;b<=bars;b++)
     {
      if(G_high[b]>hi) hi=G_high[b];
      if(G_low[b]<lo)  lo=G_low[b];
     }
   g_rangeAgeHi=bars;
   g_rangeAgeLo=bars;
  }

int OBScore(int i)
  {
   if(i<0 || i>=ArraySize(g_ob)) return(0);
   int sc=50;
   if(!g_ob[i].mitigated) sc+=20;
   if(OBOverlapsFVG(i))   sc+=15;
   string z=CurrentZone();
   if(g_ob[i].bull && z=="Discount") sc+=10;
   if(!g_ob[i].bull && z=="Premium") sc+=10;
   int b0=BarOf(g_ob[i].t);
   if(b0>InpOBExtend) sc-=10;
   if(g_ob[i].mitigated) sc-=20;

   //--- penalite de distance : une zone vierge mais hors de portee ne vaut rien
   double price=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(price<=0.0) price=G_close[0];
   double edge=g_ob[i].bull?g_ob[i].top:g_ob[i].bottom;
   double atr=AtrAt(1);
   if(atr<=0.0) atr=_Point;
   double datr=MathAbs(price-edge)/atr;
   if(datr>3.0)      sc-=25;
   else if(datr>1.5) sc-=15;
   else if(datr>1.0) sc-=8;

   if(sc<0)   sc=0;
   if(sc>100) sc=100;
   return(sc);
  }

double FVGFillPct(int i)
  {
   if(i<0 || i>=ArraySize(g_fvg)) return(0.0);
   CFVG *g=g_fvg[i];
   if(g.filled) return(100.0);
   double h=g.top-g.bottom;
   if(h<=0.0) return(0.0);
   int b0=BarOf(g.t);
   double ext=0.0;
   for(int b=b0-1;b>=1;b--)
     {
      double d=g.bull?(g.bottom-G_low[b]):(G_high[b]-g.top);
      if(d>ext) ext=d;
     }
   double pct=ext/h*100.0;
   if(pct<0.0)   pct=0.0;
   if(pct>100.0) pct=100.0;
   return(pct);
  }

void ExportState()
  {
   int n=ArraySize(G_time);
   if(n<10) return;

   double bid=SymbolInfoDouble(_Symbol,SYMBOL_BID);
   if(bid<=0.0) bid=G_close[0];
   double ask=SymbolInfoDouble(_Symbol,SYMBOL_ASK);
   if(ask<=0.0) ask=bid;
   double atr=AtrAt(1);
   double hi=0.0,lo=0.0;
   RangeHighLow(hi,lo);
   double eq=(hi>lo)?((hi+lo)/2.0):0.0;
   double pos=(hi>lo)?((bid-lo)/(hi-lo)):0.5;
   string zone=CurrentZone();

   string s="{ \"indicator\":\"SMC_Zones_Pro\", \"version\":\"1.10\",";
   s+="\"symbol\":\""+_Symbol+"\", \"timeframe\":\""+TF()+"\", \"tf_seconds\":"+IntegerToString(PeriodSeconds(_Period))+",";
   s+="\"server_time\":\""+TimeToString(TimeCurrent(),TIME_DATE|TIME_SECONDS)+"\",";
   s+="\"last_bar\":\""+TimeToString(G_time[0],TIME_DATE|TIME_SECONDS)+"\",\"bars_loaded\":"+IntegerToString(n)+",";
   s+="\"bid\":"+Dj(bid)+", \"ask\":"+Dj(ask)+", \"spread_points\":"+IntegerToString((int)SymbolInfoInteger(_Symbol,SYMBOL_SPREAD))+",";
   s+="\"digits\":"+IntegerToString(_Digits)+", \"point\":"+DoubleToString(_Point,_Digits+1)+",";
   s+="\"atr\":"+Dj(atr)+", \"atr_points\":"+IntegerToString((int)MathRound(atr/_Point))+",";

   //--- tendance
   s+="\"trend\":{\"internal\":"+IntegerToString(g_int.trend)
     +",\"swing\":"+IntegerToString(g_swing.trend)
     +",\"internal_text\":\""+TrendTxt(g_int.trend)+"\""
     +",\"swing_text\":\""+TrendTxt(g_swing.trend)+"\""
     +",\"aligned\":"+((g_int.trend==g_swing.trend && g_int.trend!=0)?"true":"false")+"},";

   //--- range swing courant
   int rangeAge=MathMax(g_rangeAgeHi,g_rangeAgeLo);
   s+="\"range\":{\"high\":"+Dj(hi)+",\"low\":"+Dj(lo)+",\"eq\":"+Dj(eq)
     +",\"zone\":\""+zone+"\",\"position_0_1\":"+DoubleToString(pos,3)
     +",\"age_bars\":"+IntegerToString(rangeAge)
     +",\"max_bars\":"+IntegerToString(InpRangeMaxBars)+"},";

   //--- swings
   s+="\"swings_swing\":[";
   int from=MathMax(0,ArraySize(g_swing.sw)-10);
   for(int i=from;i<ArraySize(g_swing.sw);i++)
     {
      if(i>from) s+=",";
      s+="{\"t\":\""+TimeToString(g_swing.sw[i].t,TIME_DATE|TIME_MINUTES)+"\",\"price\":"+Dj(g_swing.sw[i].p)
        +",\"type\":\""+SwingLabel(g_swing.sw[i].cls)+"\"}";
     }
   s+="],";

   s+="\"swings_internal\":[";
   from=MathMax(0,ArraySize(g_int.sw)-8);
   for(int i=from;i<ArraySize(g_int.sw);i++)
     {
      if(i>from) s+=",";
      s+="{\"t\":\""+TimeToString(g_int.sw[i].t,TIME_DATE|TIME_MINUTES)+"\",\"price\":"+Dj(g_int.sw[i].p)
        +",\"type\":\""+SwingLabel(g_int.sw[i].cls)+"\"}";
     }
   s+="],";

   //--- BOS / CHoCH recents
   s+="\"breaks\":[";
   from=0;
   int cntb=MathMin(12,ArraySize(g_brk));
   for(int i=from;i<cntb;i++)
     {
      if(i>from) s+=",";
      s+="{\"type\":\""+(g_brk[i].type==1?"CHoCH":"BOS")+"\",\"level\":"+Dj(g_brk[i].level)
        +",\"break_time\":\""+TimeToString(g_brk[i].t,TIME_DATE|TIME_MINUTES)+"\""
        +",\"swing_time\":\""+TimeToString(g_brk[i].tSwing,TIME_DATE|TIME_MINUTES)+"\""
        +",\"structure\":\""+(g_brk[i].internal?"internal":"swing")+"\"}";
     }
   s+="],";

   //--- order blocks
   s+="\"order_blocks\":[";
   for(int i=0;i<ArraySize(g_ob);i++)
     {
      if(i>0) s+=",";
      double edge=g_ob[i].bull?g_ob[i].top:g_ob[i].bottom;
      double dist=MathAbs(bid-edge)/_Point;
      bool inZone=(bid<=g_ob[i].top && bid>=g_ob[i].bottom);
      s+="{\"dir\":\""+(g_ob[i].bull?"demand":"supply")+"\""
        +",\"top\":"+Dj(g_ob[i].top)+",\"bottom\":"+Dj(g_ob[i].bottom)
        +",\"t\":\""+TimeToString(g_ob[i].t,TIME_DATE|TIME_MINUTES)+"\""
        +",\"age_bars\":"+IntegerToString(BarOf(g_ob[i].t))
        +",\"mitigated\":"+((g_ob[i].mitigated)?"true":"false")
        +",\"overlaps_fvg\":"+(OBOverlapsFVG(i)?"true":"false")
        +",\"price_in_zone\":"+(inZone?"true":"false")
        +",\"distance_points\":"+IntegerToString((int)MathRound(dist))
        +",\"score\":"+IntegerToString(OBScore(i))+"}";
     }
   s+="],";

   //--- order block exploitable le plus proche (par distance, pas par score)
   int obNear=-1;
   double obNearD=1e18;
   for(int i=0;i<ArraySize(g_ob);i++)
     {
      if(g_ob[i].mitigated) continue;
      double e0=g_ob[i].bull?g_ob[i].top:g_ob[i].bottom;
      double d0=MathAbs(bid-e0);
      if(d0<obNearD) { obNearD=d0; obNear=i; }
     }
   if(obNear>=0)
     {
      s+="\"nearest_ob\":{\"dir\":\""+(g_ob[obNear].bull?"demand":"supply")+"\""
        +",\"top\":"+Dj(g_ob[obNear].top)+",\"bottom\":"+Dj(g_ob[obNear].bottom)
        +",\"distance_points\":"+IntegerToString((int)MathRound(obNearD/_Point))
        +",\"distance_atr\":"+DoubleToString(obNearD/MathMax(AtrAt(1),_Point),2)
        +",\"in_zone\":"+((bid<=g_ob[obNear].top && bid>=g_ob[obNear].bottom)?"true":"false")
        +",\"score\":"+IntegerToString(OBScore(obNear))+"},";
     }

   //--- FVG
   s+="\"fvg\":[";
   for(int i=0;i<ArraySize(g_fvg);i++)
     {
      if(i>0) s+=",";
      double edge=g_fvg[i].bull?g_fvg[i].bottom:g_fvg[i].top;
      double dist=MathAbs(bid-edge)/_Point;
      bool inZone=(bid<=g_fvg[i].top && bid>=g_fvg[i].bottom);
      s+="{\"dir\":\""+(g_fvg[i].bull?"bullish":"bearish")+"\""
        +",\"top\":"+Dj(g_fvg[i].top)+",\"bottom\":"+Dj(g_fvg[i].bottom)
        +",\"t\":\""+TimeToString(g_fvg[i].t,TIME_DATE|TIME_MINUTES)+"\""
        +",\"age_bars\":"+IntegerToString(BarOf(g_fvg[i].t))
        +",\"filled\":"+(g_fvg[i].filled?"true":"false")
        +",\"fill_pct\":"+IntegerToString((int)MathRound(FVGFillPct(i)))
        +",\"price_in_zone\":"+(inZone?"true":"false")
        +",\"distance_points\":"+IntegerToString((int)MathRound(dist))+"}";
     }
   s+="],";

   //--- liquidite
   s+="\"liquidity\":{\"eqh_eql\":[";
   from=0;
   int cnte=MathMin(10,ArraySize(g_eq));
   for(int i=from;i<cnte;i++)
     {
      if(i>from) s+=",";
      s+="{\"type\":\""+(g_eq[i].isHigh?"EQH":"EQL")+"\",\"price_a\":"+Dj(g_eq[i].pa)
        +",\"price_b\":"+Dj(g_eq[i].pb)
        +",\"t\":\""+TimeToString(g_eq[i].tb,TIME_DATE|TIME_MINUTES)+"\"}";
     }
   s+="],\"sweeps\":[";
   from=0;
   int cnts=MathMin(10,ArraySize(g_swp));
   for(int i=from;i<cnts;i++)
     {
      if(i>from) s+=",";
      s+="{\"side\":\""+(g_swp[i].isHigh?"high":"low")+"\",\"level\":"+Dj(g_swp[i].level)
        +",\"t\":\""+TimeToString(g_swp[i].t,TIME_DATE|TIME_MINUTES)+"\"}";
     }
   s+="]},";

   //--- niveaux cles
   double pdh=iHigh(_Symbol,PERIOD_D1,1),pdl=iLow(_Symbol,PERIOD_D1,1);
   double pwh=iHigh(_Symbol,PERIOD_W1,1),pwl=iLow(_Symbol,PERIOD_W1,1);
   double pdo=iOpen(_Symbol,PERIOD_D1,0);
   s+="\"key_levels\":{\"pdh\":"+Dj(pdh>0.0?pdh:0.0)+",\"pdl\":"+Dj(pdl>0.0?pdl:0.0)
     +",\"pwh\":"+Dj(pwh>0.0?pwh:0.0)+",\"pwl\":"+Dj(pwl>0.0?pwl:0.0)
     +",\"day_open\":"+Dj(pdo>0.0?pdo:0.0)+"},";

   //--- configuration active (l'IA connait les seuils utilises)
   s+="\"config\":{\"len_internal\":"+IntegerToString(InpLenInternal)
     +",\"len_swing\":"+IntegerToString(InpLenSwing)
     +",\"break_on_close\":"+(InpUseCloseBreak?"true":"false")
     +",\"ob_min_atr\":"+DoubleToString(InpOBMinATR,2)
     +",\"ob_max_per_side\":"+IntegerToString(InpOBMax)
     +",\"ob_extend_bars\":"+IntegerToString(InpOBExtend)
     +",\"fvg_min_atr\":"+DoubleToString(InpFVGMinATR,2)
     +",\"eq_tol_atr\":"+DoubleToString(InpEQTolATR,2)
     +",\"visual_bars\":"+IntegerToString(InpVisualBars)
     +",\"server_gmt_offset\":"+DoubleToString(InpServerGMTOffset,1)
     +"},";
   s+="\"kz_london\":["+DoubleToString(InpKZLondonStart,1)+","+DoubleToString(InpKZLondonStart+InpKZLondonDur,1)+"],";
   s+="\"kz_newyork\":["+DoubleToString(InpKZNYStart,1)+","+DoubleToString(InpKZNYStart+InpKZNYDur,1)+"],";
   s+="\"pairs\":[\""+InpPair1+"\",\""+InpPair2+"\",\""+InpPair3+"\",\""+InpPair4+"\",\""+InpPair5+"\"]";


   //--- derniere alerte
   s+=",\"last_alert\":{\"key\":\""+g_lastAlertKey+"\",\"message\":\""+g_lastAlertMsg+"\",\"t\":\"";
   s+=(g_lastAlertTime>0?TimeToString(g_lastAlertTime,TIME_DATE|TIME_SECONDS):"")+"\"}";
   s+="}";

   string fname="SMC_Zones_Pro_"+_Symbol+"_"+TF()+".json";
   string tmp="SMC_Zones_Pro_"+_Symbol+"_"+TF()+".tmp";
   int flags=FILE_WRITE|FILE_TXT|FILE_ANSI;
   if(InpExportCommon) flags|=FILE_COMMON;
   int h=FileOpen(tmp,flags);
   if(h==INVALID_HANDLE)
     {
      if(InpVerbose) Print("SMC_Zones_Pro: export JSON impossible, err=",GetLastError());
      return;
     }
   FileWriteString(h,s);
   FileClose(h);
   if(InpExportCommon)
      FileMove(tmp,FILE_COMMON,fname,FILE_COMMON|FILE_REWRITE);
   else
      FileMove(tmp,0,fname,FILE_REWRITE);

   g_lastExport=GetTickCount();
   if(g_exportPath!=fname)
     {
      g_exportPath=fname;
      if(InpVerbose)
         Print("SMC_Zones_Pro: export JSON -> ",(InpExportCommon?"Common\\Files\\":"Files\\"),fname);
     }
  }

//+------------------------------------------------------------------+
//| REBUILD COMPLET DU MODELE                                        |
//+------------------------------------------------------------------+
void PurgeAll()
  {
   SyncPurge();
  }

void RebuildAll()
  {
   int nbars=ArraySize(G_time);
   int vidx=(InpVisualBars>0 && nbars>InpVisualBars)?(nbars-InpVisualBars):(nbars-1);
   if(vidx<1) vidx=1;
   g_drawFrom=G_time[MathMin(vidx,nbars-1)];

   ArrayResize(g_alive,0);
   ArrayResize(g_brk,0);
   ArrayResize(g_swp,0);
   ArrayResize(g_eq,0);
   ClearOB();
   ClearFVG();

   uint t0=GetTickCount();
   BuildStructure(g_int);
   uint t1=GetTickCount();
   BuildStructure(g_swing);
   uint t2=GetTickCount();

   DetectFVGs();
   FinalizeOB();
   FinalizeFVG();
   uint t3=GetTickCount();

   DrawOBs();
   DrawFVGs();
   DrawEqualLevels();
   DrawSweeps();
   DrawPremiumDiscount();
   DrawKeyLevels();
   DrawKillzones();
   uint t4=GetTickCount();

   PurgeAll();
   ApplyVisibility();   // reimpose l'etat des boutons a chaque recalcul
   uint t5=GetTickCount();
   ChartRedraw();
   ExportState();

   if(!g_built && InpVerbose)
      Print("PERF ms | interne=",(int)(t1-t0)," swing=",(int)(t2-t1),
            " zones=",(int)(t3-t2)," dessin=",(int)(t4-t3),
            " purge=",(int)(t5-t4)," total=",(int)(t5-t0),
            " objets=",ObjectsTotal(0,-1,-1));
  }

//+------------------------------------------------------------------+
//| INIT / DEINIT                                                    |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_hATR=iATR(_Symbol,_Period,InpATRPeriod);
   if(g_hATR==INVALID_HANDLE)
      Print("SMC_Zones_Pro: iATR non cree, err=",GetLastError());

   ObjectsDeleteAll(0,"SMCZ_");
   //--- zones (OBJPROP_BACK=true) restent derriere les bougies, dashboard au premier plan
    ChartGetInteger(0,CHART_FOREGROUND,0,g_prevForeground);
    ChartSetInteger(0,CHART_FOREGROUND,false);
   ArrayResize(g_ob,0);
   ArrayResize(g_fvg,0);
   ArrayResize(g_seen,0);
   ArrayResize(g_alive,0);
   ArrayResize(g_prev,0);
   ArrayResize(g_sorted,0);

   g_int.len=InpLenInternal;
   g_int.internal=true;
   g_swing.len=InpLenSwing;
   g_swing.internal=false;

   g_built=false;
   g_forceRebuild=true;
   g_lastRates=0;
   g_armed=TimeCurrent();
   g_initMs=GetTickCount();
   g_dashW=246;

   LoadState();
   BuildDashboard();
   ApplyVisibility();
   EventSetTimer(1);

   Print("SMC_Zones_Pro initialise sur ",_Symbol," ",TF(),
         " | interne=",InpLenInternal," swing=",InpLenSwing,
         " | barres max=",InpMaxBars);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0,"SMCZ_");
   ChartSetInteger(0,CHART_FOREGROUND,g_prevForeground!=0);
   ClearOB();
   ClearFVG();
   if(g_hATR!=INVALID_HANDLE)
      IndicatorRelease(g_hATR);
   ChartRedraw();
   if(InpVerbose)
      Print("SMC_Zones_Pro retire (raison ",reason,"), objets nettoyes");
  }

//+------------------------------------------------------------------+
//| CALCUL                                                           |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,const int prev_calculated,
                const datetime &t_arr[],const double &o_arr[],const double &h_arr[],
                const double &l_arr[],const double &c_arr[],const long &tick_volume[],
                const long &volume[],const int &spread[])
  {
   if(rates_total<60) return(0);

   bool needRebuild=false;
   if(prev_calculated==0 || g_forceRebuild) needRebuild=true;
   if(rates_total>g_lastRates && g_lastRates>0) needRebuild=true;

   if(needRebuild)
     {
      uint t0=GetTickCount();
      if(LoadSeries(t_arr,o_arr,h_arr,l_arr,c_arr,rates_total))
        {
         RebuildAll();
         g_lastRates=rates_total;
         g_forceRebuild=false;
         UpdateDashboard();
         if(!g_built)
           {
            g_built=true;
            if(ArraySize(G_time)>1) g_armed=G_time[1];   // pas d'alerte sur l'historique
            Print("SMC_Zones_Pro: 1er calcul ",ArraySize(G_time)," barres en ",
                  (int)(GetTickCount()-t0)," ms | OB=",ArraySize(g_ob),
                  " FVG=",ArraySize(g_fvg),
                  " swings interne=",ArraySize(g_int.sw),
                  " swing=",ArraySize(g_swing.sw));
           }
         else if(InpVerbose)
            Print("SMC_Zones_Pro: nouvelle barre, recalcul en ",
                  (int)(GetTickCount()-t0)," ms");
        }
     }
   else
      g_lastRates=rates_total;

   return(rates_total);
  }

//+------------------------------------------------------------------+
//| TIMER : dashboard + alertes de prix                              |
//+------------------------------------------------------------------+
void OnTimer()
  {
   UpdateDashboard();
   CheckPriceAlerts();
   if(InpExportJson && GetTickCount()-g_lastExport>=(uint)(MathMax(1,InpExportSeconds)*1000))
      ExportState();
  }

//+------------------------------------------------------------------+
//| CLICS DASHBOARD                                                  |
//+------------------------------------------------------------------+
void OnChartEvent(const int id,const long &lp,const double &dp,const string &sp)
  {
   if(id!=CHARTEVENT_OBJECT_CLICK) return;
   if(StringFind(sp,"SMCZ_UI_")!=0) return;

   ObjectSetInteger(0,sp,OBJPROP_STATE,false);
   bool isMin=(sp=="SMCZ_UI_MIN");
   bool isTog=(StringFind(sp,"SMCZ_UI_T")==0);
   bool isPair=(StringFind(sp,"SMCZ_UI_P")==0 && StringFind(sp,"SMCZ_UI_PANEL")<0);
   if(!isMin && !isTog && !isPair) return;

   if(isPair)
     {
      int idx=(int)StringToInteger(StringSubstr(sp,StringLen("SMCZ_UI_P")));
      if(idx<0 || idx>4) return;
      string base=PairBase(idx);
      string sym=ResolveSymbol(base);
      if(sym=="")
        {
         Print("SMC_Zones_Pro: symbole introuvable ",base);
         return;
        }
      if(sym==_Symbol) return;
      ResetLastError();
      if(!ChartSetSymbolPeriod(0,sym,PERIOD_CURRENT))
         Print("SMC_Zones_Pro: bascule ",sym," impossible, err=",GetLastError());
      ChartRedraw();
      return;
     }

   if(sp=="SMCZ_UI_MIN")
     {
      g_collapsed=!g_collapsed;
      GlobalVariableSet("SMCZPRO_COLLAPSED",g_collapsed?1.0:0.0);
      BuildDashboard();
      ChartRedraw();
      return;
     }

   if(StringFind(sp,"SMCZ_UI_T")==0)
     {
      string si=StringSubstr(sp,StringLen("SMCZ_UI_T"));
      if(StringLen(si)<1) return;          // ignore SMCZ_UI_TITLE
      int i=(int)StringToInteger(si);
      if(i<0 || i>=G_COUNT) return;
      g_show[i]=!g_show[i];
      SaveState(i);
      ApplyVisibility();
      BuildDashboard();      // reconstruit le panneau : etat et couleurs toujours justes
      RefreshDashNow();
      ChartRedraw();
     }
  }
//+------------------------------------------------------------------+
