//+------------------------------------------------------------------+
//|                                  SMC_Zones_Pro_Visual.mq5        |
//|  COUCHE D'AFFICHAGE COMPLEMENTAIRE. Aucun calcul SMC. Aucun ordre.|
//|                                                                  |
//|  Source unique de verite : l'export JSON de SMC_Zones_Pro        |
//|    <Common>\Files\SMC_Zones_Pro_<SYMBOLE>_<TF>.json              |
//|                                                                  |
//|  Repartition des roles (verifiee sur SMC_Zones_Pro v1.10) :       |
//|    SMC_Zones_Pro dessine DEJA, et cette couche NE REDESSINE PAS   |
//|    par defaut :                                                   |
//|      SMCZ_PD_PREM / SMCZ_PD_DISC  bandes Premium/Discount (cadre) |
//|      SMCZ_PD_EQ                   equilibre 50 %                  |
//|      SMCZ_EQ_L / SMCZ_EQ_T        EQH / EQL                       |
//|      SMCZ_SWP_*                   prises de liquidite             |
//|      SMCZ_SWII_ / SMCZ_SWIS_      jambes de structure + HH/HL/LH/LL|
//|      SMCZ_OB_* / SMCZ_OB_L_*      Order Blocks remplis + labels   |
//|      SMCZ_KEY_* / SMCZ_KZ_*       niveaux cles, killzones         |
//|                                                                  |
//|  Ce que cette couche ajoute REELLEMENT :                          |
//|    - remplissage des bandes P/D (SMC ne trace que le contour),    |
//|      pre-melange au fond de graphique : MT5 n'a pas d'alpha, un   |
//|      aplat opaque masquerait les bougies. Mode contour possible.  |
//|    - tags BUY / SELL quand le prix est DANS une zone.             |
//|    - bandeau d'etat (age du JSON, biais, compteurs).               |
//|                                                                  |
//|  Regles : rien n'est recalcule, donnee > InpMaxAgeSec = tout      |
//|  efface. Tous les objets portent le prefixe SMCZV_.               |
//+------------------------------------------------------------------+
#property copyright   "SMC Zones Pro"
#property version     "1.10"
#property description "Complement visuel de SMC_Zones_Pro : remplissage des bandes Premium/Discount"
#property description "pre-melange au fond (pas d'alpha en MT5), tags BUY/SELL dans les zones, bandeau d'etat."
#property description "Ne redessine pas ce que SMC_Zones_Pro affiche deja. Lecture seule du JSON."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

#define PFX "SMCZV_"

enum ENUM_BAND_MODE
  {
   BAND_FILL    = 0,   // 0 - Remplissage pre-melange (ne masque pas les bougies)
   BAND_OUTLINE = 1,   // 1 - Contour seul
   BAND_OFF     = 2    // 2 - Aucune bande
  };

//+------------------------------------------------------------------+
//| PARAMETRES                                                       |
//+------------------------------------------------------------------+
input group "=== Source (lecture seule) ==="
input string InpPrefix      = "SMC_Zones_Pro"; // Prefixe des fichiers JSON
input int    InpRefreshMs   = 1000;            // Rafraichissement (ms)
input int    InpMaxAgeSec   = 120;             // Age maximal des donnees (s)
input int    InpExtendBars  = 20;              // Extension a droite (barres, = SMC)
input int    InpLeftBars    = 150;             // Repli si les swings sont absents (barres)

input group "=== Bandes Premium / Discount (complement) ==="
input bool   InpDrawPD      = true;            // Dessiner les bandes P/D
input ENUM_BAND_MODE InpBandMode = BAND_FILL;  // Mode : remplissage / contour / aucune
input int    InpBandOpacity = 20;              // Opacite du remplissage (5-95 %)
input color  InpPremColor   = C'0,150,165';    // Couleur Premium
input color  InpDiscColor   = C'0,150,165';    // Couleur Discount
input color  InpEdgeColor   = C'0,150,165';    // Bornes high / low
input bool   InpShowEdgeTxt = false;           // Etiquettes HIGH / LOW (doublon avec Premium/Discount)
input bool   InpDrawEqLine  = false;           // Ligne EQ 50 % (deja tracee par SMC)

input group "=== Deja dessine par SMC_Zones_Pro (off par defaut) ==="
input bool   InpDupZigzag   = false;           // Jambes de structure + HH/HL/LH/LL
input bool   InpDupEqhEql   = false;           // Lignes EQH / EQL
input bool   InpDupSweeps   = false;           // Prises de liquidite
input color  InpEqhColor    = C'0,170,180';    // Couleur EQH / EQL
input color  InpSweepColor  = clrGoldenrod;    // Couleur des sweeps

input group "=== Complement : tags de zone ==="
input bool   InpShowLabels  = true;            // BUY / SELL quand le prix est dans l'OB
input int    InpMaxLabels   = 4;               // Nombre max de tags
input color  InpBuyColor    = C'0,200,210';    // Tag demande
input color  InpSellColor   = clrOrangeRed;    // Tag offre

//+------------------------------------------------------------------+
//| ETAT                                                             |
//+------------------------------------------------------------------+
string   g_sig      = "";        // signature du dernier dessin

//+------------------------------------------------------------------+
//| Outils JSON minimalistes (tolerant, suffisant pour cet export)   |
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

bool JBool(const string &js,const string &key,const bool def=false,const int from=0)
  {
   string v=JVal(js,key,from);
   if(StringLen(v)==0)
      return def;
   return (v=="true");
  }

// Extrait l'objet {...} qui suit la cle.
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

// Extrait le tableau d'objets qui suit la cle.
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
//| Couleurs : MT5 n'a pas de transparence sur les objets graphiques |
//| -> on pre-melange la couleur au fond du graphique.                |
//+------------------------------------------------------------------+
color MixToBG(const color fg,int pct)
  {
   int p=(int)MathMax(0,MathMin(100,pct));
   if(p>=100)
      return(fg);
   int bg=(int)ChartGetInteger(0,CHART_COLOR_BACKGROUND);
   int f=(int)fg;
   int r1=f&0xFF,   g1=(f>>8)&0xFF,  b1=(f>>16)&0xFF;
   int r2=bg&0xFF,  g2=(bg>>8)&0xFF, b2=(bg>>16)&0xFF;
   int r=(r1*p+r2*(100-p))/100;
   int g=(g1*p+g2*(100-p))/100;
   int b=(b1*p+b2*(100-p))/100;
   return((color)(r|(g<<8)|(b<<16)));
  }

//+------------------------------------------------------------------+
//| Outils graphiques                                                |
//+------------------------------------------------------------------+
void ObjBase(const string name)
  {
   ObjectSetInteger(0,name,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,name,OBJPROP_SELECTED,false);
   ObjectSetInteger(0,name,OBJPROP_HIDDEN,true);
  }

// Bande : remplissage pre-melange, contour, ou rien.
void Band(const string name,const datetime t1,const double p1,const datetime t2,const double p2,
          const color clr,const int style,const int width,const int opacity)
  {
   bool fill=(InpBandMode==BAND_FILL);
   color c=fill?MixToBG(clr,opacity):clr;
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_RECTANGLE,0,t1,p1,t2,p2);
   ObjectMove(0,name,0,t1,p1);
   ObjectMove(0,name,1,t2,p2);
   ObjectSetInteger(0,name,OBJPROP_COLOR,(long)c);
   ObjectSetInteger(0,name,OBJPROP_STYLE,style);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(0,name,OBJPROP_FILL,fill);
   ObjectSetInteger(0,name,OBJPROP_BACK,true);
   ObjBase(name);
  }

void Seg(const string name,const datetime t1,const double p1,const datetime t2,const double p2,
         const color clr,const int style,const int width)
  {
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_TREND,0,t1,p1,t2,p2);
   ObjectMove(0,name,0,t1,p1);
   ObjectMove(0,name,1,t2,p2);
   ObjectSetInteger(0,name,OBJPROP_COLOR,(long)clr);
   ObjectSetInteger(0,name,OBJPROP_STYLE,style);
   ObjectSetInteger(0,name,OBJPROP_WIDTH,width);
   ObjectSetInteger(0,name,OBJPROP_RAY_RIGHT,false);
   ObjectSetInteger(0,name,OBJPROP_RAY_LEFT,false);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjBase(name);
  }

void Txt(const string name,const datetime t,const double p,const string s,const color clr,
         const int size,const ENUM_ANCHOR_POINT anchor)
  {
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_TEXT,0,t,p);
   ObjectMove(0,name,0,t,p);
   ObjectSetString(0,name,OBJPROP_TEXT,s);
   ObjectSetString(0,name,OBJPROP_FONT,"Arial");
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,name,OBJPROP_COLOR,(long)clr);
   ObjectSetInteger(0,name,OBJPROP_ANCHOR,anchor);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjBase(name);
  }

void Panel(const string name,const string s,const color clr,const int y)
  {
   if(ObjectFind(0,name)<0)
      ObjectCreate(0,name,OBJ_LABEL,0,0,0);
   ObjectSetInteger(0,name,OBJPROP_CORNER,CORNER_RIGHT_UPPER);
   ObjectSetInteger(0,name,OBJPROP_XDISTANCE,12);
   ObjectSetInteger(0,name,OBJPROP_YDISTANCE,y);
   ObjectSetString(0,name,OBJPROP_TEXT,s);
   ObjectSetString(0,name,OBJPROP_FONT,"Consolas");
   ObjectSetInteger(0,name,OBJPROP_FONTSIZE,8);
   ObjectSetInteger(0,name,OBJPROP_COLOR,(long)clr);
   ObjectSetInteger(0,name,OBJPROP_BACK,false);
   ObjBase(name);
  }

void ClearAll()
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
//| Nom du fichier JSON attendu pour ce graphique                    |
//+------------------------------------------------------------------+
string JsonName()
  {
   return(InpPrefix+"_"+_Symbol+"_"+EnumToString((ENUM_TIMEFRAMES)_Period)+".json");
  }

//+------------------------------------------------------------------+
//| Debut reel du range : meme regle que SMC_Zones_Pro                |
//|   DrawPremiumDiscount() prend le dernier swing HAUT et le dernier |
//|   swing BAS, puis t0 = min(leurs dates). On retrouve ces deux     |
//|   pivots dans le JSON par leur prix (range.high / range.low).    |
//+------------------------------------------------------------------+
datetime RangeStart(const string &items[],const double hi,const double lo,const datetime fallback)
  {
   int n=ArraySize(items);
   if(n<2 || hi<=lo)
      return(fallback);

   double tol=MathMax((hi-lo)*0.0005,_Point*0.5);
   datetime tH=0,tL=0;
   for(int i=0;i<n;i++)
     {
      datetime t=(datetime)StringToTime(JVal(items[i],"t"));
      double p=JNum(items[i],"price",0.0);
      if(t<=0 || p<=0.0)
         continue;
      if(MathAbs(p-hi)<=tol)
         tH=t;                      // le plus recent gagne (ordre chronologique)
      if(MathAbs(p-lo)<=tol)
         tL=t;
     }

   if(tH<=0 || tL<=0)
      return(fallback);
   return(tH<tL?tH:tL);
  }

//+------------------------------------------------------------------+
//| DESSIN                                                           |
//+------------------------------------------------------------------+
void DrawAll(const string &js,const int age_s,const int n_ob,const int n_fvg)
  {
   int bars=Bars(_Symbol,_Period);
   datetime tr=(datetime)((long)TimeCurrent()+(long)InpExtendBars*PeriodSeconds());
   int left=MathMin(InpLeftBars,MathMax(bars-1,1));
   datetime tl=iTime(_Symbol,_Period,left);
   if(tl<=0)
      tl=(datetime)((long)tr-(long)(InpLeftBars+InpExtendBars)*PeriodSeconds());

   // --- Bandes Premium / Discount : complement (SMC trace le cadre) --
   string robj="";
   if(InpDrawPD && JObj(js,"range",robj))
     {
      double hi=JNum(robj,"high",0.0);
      double lo=JNum(robj,"low",0.0);
      double eq=JNum(robj,"eq",0.0);
      if(hi>lo && eq>lo && eq<hi)
        {
         string swr[];
         datetime t0=tl;
         if(JArr(js,"swings_swing",swr))
            t0=RangeStart(swr,hi,lo,tl);

         if(InpBandMode!=BAND_OFF)
           {
            Band(PFX+"PD_PREM",t0,hi,tr,eq,InpPremColor,STYLE_DOT,1,InpBandOpacity);
            Band(PFX+"PD_DISC",t0,eq,tr,lo,InpDiscColor,STYLE_DOT,1,InpBandOpacity);
           }
         if(InpDrawEqLine)
            Seg(PFX+"PD_EQ",t0,eq,tr,eq,InpEdgeColor,STYLE_DASH,1);
         if(InpShowEdgeTxt)
           {
            Txt(PFX+"PD_HI_T",tr,hi,"HIGH",InpEdgeColor,7,ANCHOR_LEFT);
            Txt(PFX+"PD_LO_T",tr,lo,"LOW",InpEdgeColor,7,ANCHOR_LEFT);
           }
        }
     }

   // --- Doublons volontaires (off par defaut) -----------------------
   string sw[];
   if(InpDupZigzag && JArr(js,"swings_swing",sw))
     {
      int n=ArraySize(sw);
      datetime pt=0;
      double pp=0.0;
      int seg=0;
      for(int i=0;i<n;i++)
        {
         datetime t=(datetime)StringToTime(JVal(sw[i],"t"));
         double p=JNum(sw[i],"price",0.0);
         if(t<=0 || p<=0.0)
            continue;
         if(pt>0 && t>pt)
           {
            Seg(PFX+"ZZ_"+IntegerToString(seg),pt,pp,t,p,InpEdgeColor,STYLE_SOLID,1);
            seg++;
           }
         pt=t;
         pp=p;
        }
     }

   string liq="";
   if(JObj(js,"liquidity",liq))
     {
      if(InpDupEqhEql)
        {
         string eqs[];
         if(JArr(liq,"eqh_eql",eqs))
           {
            int n=ArraySize(eqs);
            for(int i=0;i<n;i++)
              {
               datetime t=(datetime)StringToTime(JVal(eqs[i],"t"));
               double a=JNum(eqs[i],"price_a",0.0);
               if(a<=0.0)
                  continue;
               if(t<=0)
                  t=tl;
               Seg(PFX+"EQ_"+IntegerToString(i),(t>tl?t:tl),a,tr,a,InpEqhColor,STYLE_DOT,1);
              }
           }
        }
      if(InpDupSweeps)
        {
         string swp[];
         if(JArr(liq,"sweeps",swp))
           {
            int n=ArraySize(swp);
            int shown=0;
            for(int i=0;i<n && shown<12;i++)
              {
               datetime t=(datetime)StringToTime(JVal(swp[i],"t"));
               double lv=JNum(swp[i],"level",0.0);
               if(t<=0 || lv<=0.0)
                  continue;
               Txt(PFX+"SWP_"+IntegerToString(i),t,lv,"x",InpSweepColor,9,
                   JVal(swp[i],"side")=="high"?ANCHOR_LOWER:ANCHOR_UPPER);
               shown++;
              }
           }
        }
     }

   // --- Complement : tags BUY / SELL quand le prix est dans l'OB ----
   if(InpShowLabels)
     {
      string ob[];
      if(JArr(js,"order_blocks",ob))
        {
         int n=ArraySize(ob);
         int shown=0;
         for(int i=0;i<n && shown<InpMaxLabels;i++)
           {
            if(!JBool(ob[i],"price_in_zone",false))
               continue;
            double top=JNum(ob[i],"top",0.0);
            double bot=JNum(ob[i],"bottom",0.0);
            if(top<=0.0 || bot<=0.0 || top<=bot)
               continue;
            bool demand=(JVal(ob[i],"dir")=="demand");
            double mid=(top+bot)/2.0;
            Txt(PFX+"TAG_"+IntegerToString(i),tr,mid,demand?"BUY":"SELL",
                demand?InpBuyColor:InpSellColor,10,ANCHOR_RIGHT);
            shown++;
           }
        }
     }

   // --- Bandeau d'etat ---------------------------------------------
   string trend="";
   string tobj="";
   if(JObj(js,"trend",tobj))
      trend=JVal(tobj,"swing_text");
   string st=StringFormat("%s %s  |  JSON %ds  |  %s  |  OB %d  FVG %d",
                          _Symbol,EnumToString((ENUM_TIMEFRAMES)_Period),age_s,
                          (StringLen(trend)>0?trend:"?"),n_ob,n_fvg);
   Panel(PFX+"STATUS",st,(age_s<60?clrMediumTurquoise:clrGoldenrod),14);
   ChartRedraw(0);
  }

//+------------------------------------------------------------------+
//| LECTURE + decisions d'affichage                                  |
//+------------------------------------------------------------------+
void ReadAndDraw(const bool force=false)
  {
   string fn=JsonName();
   int h=FileOpen(fn,FILE_READ|FILE_TXT|FILE_ANSI|FILE_COMMON);
   if(h==INVALID_HANDLE)
     {
      if(g_sig!="MISSING" || force)
        {
         ClearAll();
         Panel(PFX+"STATUS","JSON absent : "+fn,clrOrangeRed,14);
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

   string srv=JVal(js,"server_time");
   datetime srvT=StringToTime(srv);
   int age_s=(int)((long)TimeCurrent()-(long)srvT);
   bool stale=(srvT<=0 || age_s>InpMaxAgeSec);

   string sig=JVal(js,"server_time")+"|"+JVal(js,"last_bar")+"|"+IntegerToString(StringLen(js))+"|"+(stale?"S":"F");
   if(sig==g_sig && !force)
      return;
   g_sig=sig;

   ClearAll();

   if(stale)
     {
      string msg="DONNEES PERIMEES";
      if(srvT>0)
         msg+=StringFormat(" (%ds)",age_s);
      msg+=" - SMC_Zones_Pro ne publie plus : rien n'est dessine.";
      Panel(PFX+"STATUS",msg,clrOrangeRed,14);
      ChartRedraw(0);
      return;
     }

   string ob[],fvg[];
   int n_ob=JArr(js,"order_blocks",ob)?ArraySize(ob):0;
   int n_fvg=JArr(js,"fvg",fvg)?ArraySize(fvg):0;
   DrawAll(js,age_s,n_ob,n_fvg);
  }

//+------------------------------------------------------------------+
//| CYCLE DE VIE                                                     |
//+------------------------------------------------------------------+
int OnInit()
  {
   g_sig="";
   EventSetMillisecondTimer(MathMax(InpRefreshMs,250));
   ReadAndDraw(true);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ClearAll();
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
