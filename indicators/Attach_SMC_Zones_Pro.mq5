//+------------------------------------------------------------------+
//|                                        Attach_SMC_Zones_Pro.mq5  |
//|  Attache SMC_Zones_Pro sur GOLD-T M15 et EURUSD-T H1.            |
//|  Une seule instance par graphique. Aucun ordre.                   |
//+------------------------------------------------------------------+
#property copyright "SMC Zones Pro"
#property version   "1.10"
#property script_show_inputs

input string InpSym1 = "GOLD-T";          // Symbole 1
input ENUM_TIMEFRAMES InpTF1 = PERIOD_M15; // Timeframe 1
input string InpSym2 = "EURUSD-T";        // Symbole 2
input ENUM_TIMEFRAMES InpTF2 = PERIOD_H1;  // Timeframe 2
input string InpInd  = "SMC_Zones_Pro";   // Nom de l'indicateur

string Resolve(string base)
  {
   string cand[6];
   cand[0]=base;
   cand[1]=base+"-T";
   cand[2]=base+".a";
   cand[3]=base+"m";
   cand[4]=base+".r";
   cand[5]=base+"-";
   for(int i=0;i<6;i++)
      if(SymbolSelect(cand[i],true) && SymbolInfoDouble(cand[i],SYMBOL_BID)>0.0)
         return(cand[i]);
   int total=SymbolsTotal(true);
   for(int i=0;i<total;i++)
     {
      string nm=SymbolName(i,true);
      if(StringFind(nm,base)==0) return(nm);
     }
   return("");
  }

void DelAll(long cid)
  {
   string names[8];
   names[0]=InpInd;
   names[1]="SMC Zones Pro";
   names[2]=InpInd+" (2)";
   names[3]=InpInd+" (3)";
   names[4]=InpInd+" (4)";
   names[5]="SMC Zones Pro (2)";
   names[6]="SMC Zones Pro (3)";
   names[7]="SMC Zones Pro (4)";
   for(int i=0;i<8;i++)
      ChartIndicatorDelete(cid,0,names[i]);
  }

long FindChart(string sym,ENUM_TIMEFRAMES tf)
  {
   for(long c=ChartFirst();c>=0;c=ChartNext(c))
      if(ChartSymbol(c)==sym && ChartPeriod(c)==tf)
         return(c);
   return(0);
  }

void AttachOne(string sym,ENUM_TIMEFRAMES tf,string tpl)
  {
   if(sym=="") { Print("Attach: symbole introuvable"); return; }

   long cid=FindChart(sym,tf);
   if(cid==0) cid=ChartOpen(sym,tf);
   if(cid==0) { Print("Attach: graphique impossible ",sym," err=",GetLastError()); return; }
   ChartSetInteger(cid,CHART_BRING_TO_TOP,true);
   ChartSetInteger(cid,CHART_SHOW_GRID,false);
   ChartSetInteger(cid,CHART_COLOR_BACKGROUND,C'12,14,18');
   Sleep(1500);
   DelAll(cid);

   int h=iCustom(sym,tf,InpInd);
   if(h==INVALID_HANDLE)
     {
      Print("Attach: iCustom ",InpInd," err=",GetLastError());
      return;
     }
   for(int k=0;k<300 && BarsCalculated(h)<=0;k++) Sleep(50);
   if(!ChartIndicatorAdd(cid,0,h))
      Print("Attach: ChartIndicatorAdd err=",GetLastError());
   ChartRedraw(cid);
   Sleep(2000);

   if(!ChartSaveTemplate(cid,tpl))
      Print("Attach: ChartSaveTemplate err=",GetLastError());

   DelAll(cid);
   IndicatorRelease(h);
   Sleep(600);
   if(!ChartApplyTemplate(cid,tpl))
      Print("Attach: ChartApplyTemplate err=",GetLastError());
   ChartNavigate(cid,CHART_END,0);
   ChartRedraw(cid);
   Sleep(800);
   Print("Attach: OK ",sym," ",EnumToString(tf)," cid=",cid);
  }

void OnStart()
  {
   string s1=Resolve(InpSym1);
   string s2=Resolve(InpSym2);
   Print("Attach: symboles resolus -> ",s1," / ",s2);
   AttachOne(s2,InpTF2,"SMCZ_EUR_H1");
   Sleep(1200);
   AttachOne(s1,InpTF1,"SMCZ_XAU_M15");
   Print("Attach: termine");
  }
//+------------------------------------------------------------------+
