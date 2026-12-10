//+------------------------------------------------------------------+
//| HarmonicPlan.mq5 - compagnon harmonique (LECTURE SEULE)          |
//| Detects Gartley/Bat/Butterfly/Crab, draws PRZ + plan              |
//| (entry/SL/TP/lot/RR). N'ENVOIE AUCUN ORDRE.                       |
//+------------------------------------------------------------------+
#property copyright "Companion pedagogique - lecture seule"
#property version   "1.00"
#property indicator_chart_window
#property indicator_buffers 1
#property indicator_plots   0

input group "Motifs"
input bool InpGartley=true;
input bool InpBat=true;
input bool InpButterfly=true;
input bool InpCrab=true;

input group "Detection"
input int    InpPivotStrength=3;
input double InpBcLo=0.35;
input double InpBcHi=0.90;
input int    InpMaxAgeBars=300;

input group "Risque"
input double InpRiskPct=0.5;
input int    InpAtrPeriod=14;

input group "Affichage"
input bool  InpDrawPRZ=true;
input bool  InpDrawLevels=true;
input int   InpPanelX=12;
input int   InpPanelY=18;
input color InpBuyColor=clrLime;
input color InpSellColor=clrTomato;

double DummyBuf[];

int  g_lh=16;
int  g_y0=0;
int  g_blockH=0;
bool g_drawn=false;

string PNAME[4]={"Gartley","Bat","Butterfly","Crab"};
double BLO[4]={0.55,0.382,0.75,0.382};
double BHI[4]={0.68,0.52,0.81,0.68};
double DRA[4]={0.786,0.886,1.27,1.618};
double DTL[4]={0.06,0.06,0.10,0.15};

int OnInit()
{
   SetIndexBuffer(0,DummyBuf,INDICATOR_CALCULATIONS);
   IndicatorSetString(INDICATOR_SHORTNAME,"HarmonicPlan (lecture seule)");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   DelAll();
}

void DelAll()
{
   int t=ObjectsTotal(0,-1,-1);
   for(int i=t-1;i>=0;i--)
   {
      string nm=ObjectName(0,i,-1,-1);
      if(StringFind(nm,"HPC_")==0) ObjectDelete(0,nm);
   }
}

void PLine(string nm,int x,int y,string txt,color c,int fs=9)
{
   if(ObjectFind(0,nm)<0)
   {
      ObjectCreate(0,nm,OBJ_LABEL,0,0,0);
      ObjectSetInteger(0,nm,OBJPROP_CORNER,CORNER_LEFT_UPPER);
      ObjectSetInteger(0,nm,OBJPROP_XDISTANCE,x);
      ObjectSetInteger(0,nm,OBJPROP_YDISTANCE,y);
      ObjectSetInteger(0,nm,OBJPROP_FONTSIZE,fs);
      ObjectSetString(0,nm,OBJPROP_FONT,"Consolas");
      ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
      ObjectSetInteger(0,nm,OBJPROP_HIDDEN,true);
   }
   ObjectSetInteger(0,nm,OBJPROP_ZORDER,10);
   ObjectSetString(0,nm,OBJPROP_TEXT,txt);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,c);
}

//--- opaque background box + bottom-left layout ---
int PanelTop(int nlines)
{
   int hpx=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS);
   int ph=(nlines-1)*g_lh + 4 + 16;      // text block height
   int y0=hpx - (ph + 26);               // margins top/bottom
   if(y0<10) y0=10;
   g_blockH = hpx - y0;
   g_y0=y0;
   g_drawn=true;
   return y0;
}

void DrawBG(int nlines,int y0,int x)
{
   int ph=(nlines-1)*g_lh + 4 + 16 + 12;
   string nm="HPC_BG";
   if(ObjectFind(0,nm)<0) ObjectCreate(0,nm,OBJ_RECTANGLE_LABEL,0,0,0);
   ObjectSetInteger(0,nm,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,nm,OBJPROP_XDISTANCE,x-6);
   ObjectSetInteger(0,nm,OBJPROP_YDISTANCE,y0-6);
   ObjectSetInteger(0,nm,OBJPROP_XSIZE,336);
   ObjectSetInteger(0,nm,OBJPROP_YSIZE,ph);
   ObjectSetInteger(0,nm,OBJPROP_BGCOLOR,C'16,20,28');
   ObjectSetInteger(0,nm,OBJPROP_COLOR,clrDimGray);
   ObjectSetInteger(0,nm,OBJPROP_STYLE,STYLE_SOLID);
   ObjectSetInteger(0,nm,OBJPROP_WIDTH,1);
   ObjectSetInteger(0,nm,OBJPROP_BACK,false);
   ObjectSetInteger(0,nm,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,nm,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,nm,OBJPROP_ZORDER,0);
}

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
{
   if(id==CHARTEVENT_CHART_CHANGE && g_drawn)
   {
      int hpx=(int)ChartGetInteger(0,CHART_HEIGHT_IN_PIXELS);
      int newY0=hpx-g_blockH;
      if(newY0<10) newY0=10;
      int delta=newY0-g_y0;
      if(delta!=0)
      {
         int t=ObjectsTotal(0,-1,-1);
         for(int i=0;i<t;i++)
         {
            string nm=ObjectName(0,i,-1,-1);
            if(StringFind(nm,"HPC_")!=0) continue;
            long ty=ObjectGetInteger(0,nm,OBJPROP_TYPE);
            if(ty==OBJ_LABEL || ty==OBJ_RECTANGLE_LABEL)
            {
               long yd=ObjectGetInteger(0,nm,OBJPROP_YDISTANCE);
               ObjectSetInteger(0,nm,OBJPROP_YDISTANCE,(int)(yd+delta));
            }
         }
         g_y0=newY0;
      }
   }
}

void HLine(string nm,double price,color c,ENUM_LINE_STYLE ls=STYLE_DOT,int w=1)
{
   if(ObjectFind(0,nm)<0) ObjectCreate(0,nm,OBJ_HLINE,0,0,price);
   ObjectSetDouble(0,nm,OBJPROP_PRICE,price);
   ObjectSetInteger(0,nm,OBJPROP_COLOR,c);
   ObjectSetInteger(0,nm,OBJPROP_STYLE,ls);
   ObjectSetInteger(0,nm,OBJPROP_WIDTH,w);
   ObjectSetInteger(0,nm,OBJPROP_BACK,false);
}

void ShowNone()
{
   int x=InpPanelX;
   int y=PanelTop(3);
   DrawBG(3,y,x);
   PLine("HPC_N0",x,y,"PLAN HARMONIQUE",clrWhite,10); y+=g_lh+4;
   PLine("HPC_N1",x,y,"Aucun motif (Gartley/Bat/Butterfly/Crab)",clrSilver,9); y+=g_lh;
   PLine("HPC_N2",x,y,"sur la structure recente.",clrSilver,9);
}

double ATRcalc(const int rates_total,const double &high[],const double &low[],const double &close[],int period)
{
   if(rates_total<period+1) return 0;
   double sum=0; int cnt=0;
   for(int i=rates_total-period;i<rates_total;i++)
   {
      double tr=MathMax(high[i]-low[i], MathMax(MathAbs(high[i]-close[i-1]),MathAbs(low[i]-close[i-1])));
      sum+=tr; cnt++;
   }
   return (cnt>0)? sum/cnt : 0;
}

int OnCalculate(const int rates_total,const int prev_calculated,
                const datetime &time[],const double &open[],const double &high[],
                const double &low[],const double &close[],const long &tick_volume[],
                const long &volume[],const int &spread[])
{
   if(rates_total<60) return 0;

   static datetime lastbar=0;
   if(prev_calculated>0 && time[rates_total-1]==lastbar) return rates_total;
   lastbar=time[rates_total-1];

   int k=InpPivotStrength;
   int n=rates_total-1;               // closed bars: 0 .. n-1
   if(n<2*k+5) return rates_total;

   // ---- fractals (closed bars only) ----
   int fi[]; double fp[]; int ft[];
   ArrayResize(fi,0); ArrayResize(fp,0); ArrayResize(ft,0);
   for(int i=k;i<n-k;i++)
   {
      bool isH=true,isL=true;
      for(int j=1;j<=k;j++)
      {
         if(!(high[i]>=high[i-j] && high[i]>high[i+j])) isH=false;
         if(!(low[i]<=low[i-j] && low[i]<low[i+j]))  isL=false;
      }
      int ty=0;
      if(isH) ty=1; else if(isL) ty=-1;
      if(ty!=0)
      {
         int sz=ArraySize(fi);
         ArrayResize(fi,sz+1); ArrayResize(fp,sz+1); ArrayResize(ft,sz+1);
         fi[sz]=i; fp[sz]=(ty==1? high[i]: low[i]); ft[sz]=ty;
      }
   }
   // ---- alternate H/L ----
   int si[]; double sp[]; int stt[];
   ArrayResize(si,0); ArrayResize(sp,0); ArrayResize(stt,0);
   for(int a=0;a<ArraySize(fi);a++)
   {
      int s=ArraySize(si);
      if(s>0 && stt[s-1]==ft[a])
      {
         bool rep=(ft[a]==1)? (fp[a]>=sp[s-1]) : (fp[a]<=sp[s-1]);
         if(rep){ sp[s-1]=fp[a]; si[s-1]=fi[a]; }
      }
      else
      {
         ArrayResize(si,s+1); ArrayResize(sp,s+1); ArrayResize(stt,s+1);
         si[s]=fi[a]; sp[s]=fp[a]; stt[s]=ft[a];
      }
   }
   int m=ArraySize(si);
   DelAll();
   if(m<4){ ShowNone(); return rates_total; }

   bool pen[4]; pen[0]=InpGartley; pen[1]=InpBat; pen[2]=InpButterfly; pen[3]=InpCrab;

   int bestP=-1; bool bestBull=false; bool bestDone=false; double bestScore=1e18;
   bool found=false;
   int cx=0; int idxD=n-1;
   double xp=0,ap=0,bp=0,cp=0,dp=0;

   // ---- completed candidate: last 5 pivots ----
   if(m>=5)
   {
      int P0=m-5,P1=m-4,P2=m-3,P3=m-2,P4=m-1;
      bool alt=(stt[P0]!=stt[P1] && stt[P1]!=stt[P2] && stt[P2]!=stt[P3] && stt[P3]!=stt[P4]);
      if(alt)
      {
         bool bull=(stt[P0]==-1);
         double X=sp[P0],A=sp[P1],B=sp[P2],C=sp[P3],D=sp[P4];
         double XA=MathAbs(A-X),AB=MathAbs(B-A),BC=MathAbs(C-B);
         if(XA>0 && AB>0)
         {
            double abr=AB/XA, bcr=BC/AB, dr=MathAbs(D-A)/XA;
            for(int p=0;p<4;p++)
            {
               if(!pen[p]) continue;
               if(abr>=BLO[p] && abr<=BHI[p] && bcr>=InpBcLo && bcr<=InpBcHi && MathAbs(dr-DRA[p])<=DTL[p])
               {
                  bool okdir = bull? (D<C && D<B) : (D>C && D>B);
                  double sc=MathAbs(dr-DRA[p]);
                  if(okdir && sc<bestScore)
                  {
                     bestScore=sc; bestP=p; bestBull=bull; bestDone=true;
                     xp=X;ap=A;bp=B;cp=C;dp=D; idxD=si[P4]; cx=si[P3];
                     found=true;
                  }
               }
            }
         }
      }
   }
   // ---- projection candidate: last 4 pivots, project D ----
   if(!found && m>=4)
   {
      int P0=m-4,P1=m-3,P2=m-2,P3=m-1;
      bool alt=(stt[P0]!=stt[P1] && stt[P1]!=stt[P2] && stt[P2]!=stt[P3]);
      if(alt)
      {
         bool bull=(stt[P0]==-1);
         double X=sp[P0],A=sp[P1],B=sp[P2],C=sp[P3];
         double XA=MathAbs(A-X),AB=MathAbs(B-A),BC=MathAbs(C-B);
         if(XA>0 && AB>0)
         {
            double abr=AB/XA,bcr=BC/AB;
            for(int p=0;p<4;p++)
            {
               if(!pen[p]) continue;
               if(abr>=BLO[p]&&abr<=BHI[p]&&bcr>=InpBcLo&&bcr<=InpBcHi)
               {
                  double sgn=(bull? -1.0: 1.0);
                  double Dp=A+sgn*DRA[p]*XA;
                  bool okdir = bull? (Dp<C && Dp<B) : (Dp>C && Dp>B);
                  if(okdir)
                  {
                     double sc=MathAbs(Dp-close[rates_total-1])/XA;
                     if(sc<bestScore)
                     {
                        bestScore=sc; bestP=p; bestBull=bull; bestDone=false;
                        xp=X;ap=A;bp=B;cp=C;dp=Dp; idxD=n-1; cx=si[P3];
                        found=true;
                     }
                  }
               }
            }
         }
      }
   }

   if(!found){ ShowNone(); return rates_total; }

   // ===== plan =====
   double XA=MathAbs(ap-xp);
   double tolXA=0.06*XA;
   double Dc=dp;
   double nearD=Dc-tolXA, farD=Dc+tolXA;
   double atr=ATRcalc(rates_total,high,low,close,InpAtrPeriod);
   double sprP=(double)spread[rates_total-1]*_Point;
   double buf=MathMax(0.15*atr, 3.0*sprP);
   double SL = bestBull? MathMin(xp,dp)-buf : MathMax(xp,dp)+buf;
   double entry=Dc;
   double TP1=entry+0.382*(ap-entry);
   double TP2=entry+0.618*(ap-entry);
   double TP3=ap;
   double slDist=MathAbs(entry-SL);
   double rr=(slDist>0)? MathAbs(TP1-entry)/slDist : 0;

   double bal=AccountInfoDouble(ACCOUNT_BALANCE);
   double riskMoney=bal*InpRiskPct/100.0;
   double tickSize=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   double tickVal=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_VALUE);
   double volMin=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double volStep=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double lossPerLot=(tickSize>0)? (slDist/tickSize)*tickVal : 0;
   double lot=(lossPerLot>0)? riskMoney/lossPerLot : 0;
   if(volStep>0) lot=MathFloor(lot/volStep)*volStep;
   bool fundable=(lot>=volMin && lot>0);

   double price=close[rates_total-1];
   bool priceIn=(price>=nearD && price<=farD);
   int barsSince=(n-1)-idxD;

   string state; color stc;
   bool invalid = bestBull? (price<SL) : (price>SL);
   if(!bestDone)               { state="PROJECTION (D pas atteint)"; stc=clrGold; }
   else if(invalid)            { state="INVALIDE (prix au-dela du SL)"; stc=clrGray; }
   else if(barsSince>InpMaxAgeBars){ state="PERIME"; stc=clrGray; }
   else if(priceIn)            { state="ARME (dans la PRZ)"; stc=clrOrange; }
   else                        { state="D ATTEINT"; stc=clrSilver; }

   color mc = bestBull? InpBuyColor : InpSellColor;

   if(InpDrawPRZ)
   {
      string rn="HPC_PRZ";
      if(ObjectFind(0,rn)<0) ObjectCreate(0,rn,OBJ_RECTANGLE,0,time[cx],farD,time[rates_total-1],nearD);
      ObjectMove(0,rn,0,time[cx],farD);
      ObjectMove(0,rn,1,time[rates_total-1],nearD);
      ObjectSetInteger(0,rn,OBJPROP_COLOR,clrMediumPurple);
      ObjectSetInteger(0,rn,OBJPROP_FILL,true);
      ObjectSetInteger(0,rn,OBJPROP_BACK,true);
   }
   if(InpDrawLevels)
   {
      HLine("HPC_E",entry,mc,STYLE_SOLID,2);
      HLine("HPC_SL",SL,clrRed,STYLE_DOT,1);
      HLine("HPC_T1",TP1,clrTeal,STYLE_DOT,1);
      HLine("HPC_T2",TP2,clrTeal,STYLE_DOT,1);
      HLine("HPC_T3",TP3,clrTeal,STYLE_DOT,1);
   }

   // ===== panel (bottom-left, opaque) =====
   int x=InpPanelX;
   string side=bestBull?"ACHAT":"VENTE";
   int y=PanelTop(13);
   DrawBG(13,y,x);
   PLine("HPC_L0",x,y,"PLAN HARMONIQUE  ("+side+")",clrWhite,10); y+=g_lh+4;
   PLine("HPC_L1",x,y,"Motif : "+PNAME[bestP],mc,9); y+=g_lh;
   PLine("HPC_L2",x,y,"Etat  : "+state,stc,9); y+=g_lh;
   PLine("HPC_L3",x,y,"Entree: "+DoubleToString(entry,_Digits),mc,9); y+=g_lh;
   PLine("HPC_L4",x,y,"SL    : "+DoubleToString(SL,_Digits)+"  ("+DoubleToString(slDist/_Point,0)+" pts)",clrRed,9); y+=g_lh;
   PLine("HPC_L5",x,y,"TP1   : "+DoubleToString(TP1,_Digits)+"  RR "+DoubleToString(rr,2),clrTeal,9); y+=g_lh;
   PLine("HPC_L6",x,y,"TP2   : "+DoubleToString(TP2,_Digits),clrTeal,9); y+=g_lh;
   PLine("HPC_L7",x,y,"TP3=A : "+DoubleToString(TP3,_Digits),clrTeal,9); y+=g_lh;
   string lotTxt = fundable? ("Lot "+DoubleToString(lot,2)+"  (risque "+DoubleToString(riskMoney,2)+"$)") : ("Lot "+DoubleToString(lot,2)+"  NON FINANCABLE");
   PLine("HPC_L8",x,y,lotTxt, fundable? clrLime : clrOrangeRed,9); y+=g_lh;
   PLine("HPC_L9",x,y,"Prix  : "+DoubleToString(price,_Digits)+"  PRZ:"+(priceIn?"OUI":"non"),clrSilver,9); y+=g_lh;
   PLine("HPC_L10",x,y,"Ratios: B/XA "+DoubleToString(MathAbs(bp-ap)/XA,2)+"  D/XA "+DoubleToString(MathAbs(dp-ap)/XA,2),clrSilver,9); y+=g_lh;
   PLine("HPC_L11",x,y,"! Pedagogique - AUCUN ordre envoye",clrGray,8); y+=g_lh;
   PLine("HPC_L12",x,y,"Entree = marche uniquement (trade.py)",clrGray,8);

   return rates_total;
}
//+------------------------------------------------------------------+
