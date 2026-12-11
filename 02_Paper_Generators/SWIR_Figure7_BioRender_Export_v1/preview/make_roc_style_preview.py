"""Render a C/D style preview from saved approved-reference ROC tables.

No ROC scores, AUCs, confidence intervals, or fits are computed here. The
trapezoid check only verifies that saved coordinates agree with saved AUC.
By default, the two selected source CSVs beside this script are used.
"""
from pathlib import Path
import csv
import hashlib
import json
import argparse
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

HERE=Path(__file__).resolve().parent
PURPLE=np.array([123,50,148])/255
ORANGE=np.array([212,119,16])/255
PHOTO=np.array([109,117,128])/255
COLORS=[PURPLE,np.array([177,82,78])/255,np.array([0,131,115])/255,np.array([36,106,165])/255]
DE_NAMES=['Encoded_SWIR_historicalStretch','Raw_SWIR_historicalStretch','Raw_VISNIR_historicalStretch','iPhone_RGB']
DE_LABELS=['Encoded SWIR','Unencoded SWIR','Unencoded VIS/NIR','Photography']
BD_NAMES=['Raw_SWIR_historicalStretch','Encoded_SWIR_historicalStretch']
BD_METRICS=['BhattacharyyaRGB','BD_R','BD_G','BD_B']
BD_LABELS=['Joint RGB','1200 nm','1300 nm','1600 nm']
KEYS=[('C',c,'DeltaE_CIE76') for c in DE_NAMES]+[('D',c,m) for c in BD_NAMES for m in BD_METRICS]

def read(path):
    with Path(path).open(newline='') as f:return list(csv.DictReader(f))

def save_csv(path,rows):
    with Path(path).open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)

def digest(path):return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def select(curves,summary):
    data=[];curve_sources=[];summary_sources=[]
    for panel,condition,metric in KEYS:
        pred=lambda r:r['ReaderID']=='reader01' and r['ConditionName']==condition and r['Metric']==metric and r['Group']=='All'
        a=[r for r in summary if pred(r)]
        p=sorted([r for r in curves if pred(r)],key=lambda r:int(r['PointOrder']))
        assert len(a)==1 and len(p)>=2
        a=a[0]
        assert a['Status']=='complete' and int(a['NSubjects'])==24 and int(a['NPre'])==24 and int(a['NPost'])==24
        x=np.array([float(r['FPR']) for r in p]);y=np.array([float(r['TPR']) for r in p])
        assert np.isfinite(x).all() and np.isfinite(y).all()
        assert np.all(np.diff(x)>=0) and np.all(np.diff(y)>=0)
        assert [x[0],y[0],x[-1],y[-1]]==[0,0,1,1]
        area=np.sum(np.diff(x)*(y[1:]+y[:-1])/2)
        assert abs(area-float(a['AUC']))<1e-12
        data.append((x,y,float(a['AUC'])))
        curve_sources.extend(p);summary_sources.append(a)
    return data,curve_sources,summary_sources

def axes(fig,left,bottom,width,height,W,H):
    ax=fig.add_axes([left/W,bottom/H,width/W,height/H])
    ax.set(xlim=(-.02,1.02),ylim=(-.02,1.02),xticks=[0,.5,1],yticks=[0,.25,.5,.75,1])
    ax.set_xticklabels(['0','0.5','1']);ax.set_yticklabels(['0','','0.5','','1'])
    ax.set_xlabel('False-positive rate',fontsize=10,fontweight='bold',labelpad=3)
    ax.set_ylabel('Sensitivity',fontsize=10,fontweight='bold',labelpad=3)
    ax.spines[['top','right']].set_visible(False)
    for s in ['left','bottom']:ax.spines[s].set_linewidth(1.0)
    ax.tick_params(labelsize=9.5,width=1.0,length=3,direction='out')
    for tick in ax.get_xticklabels()+ax.get_yticklabels():tick.set_fontweight('bold')
    ax.set_axisbelow(True);ax.grid(axis='y',color=(.83,.85,.87),alpha=.8,lw=.6)
    ax.plot([0,1],[0,1],':',c=(.60,.63,.67),lw=1.0,zorder=1)
    return ax

def legend_axes(fig,rect):
    a=fig.add_axes(rect,xlim=(0,1),ylim=(0,1));a.axis('off');return a

def txt(ax,x,y,label,size=8.6,weight='normal',ha='left'):
    ax.text(x,y,label,ha=ha,va='center',fontsize=size,fontweight=weight,color=(.13,.15,.17))

def draw(out,data):
    plt.rcParams.update({'font.family':'DejaVu Sans','figure.facecolor':'white','savefig.facecolor':'white'})
    # Extra left and vertical room accommodates the wider preview font. The
    # MATLAB artwork uses Arial; this Python preview uses DejaVu Sans.
    W,H=134,118
    f=plt.figure(figsize=(W/25.4,H/25.4))
    a=axes(f,15.2,64,47.8,47.8,W,H)
    b=axes(f,81.2,64,47.8,47.8,W,H)
    f.text(1/W,113/H,'C',fontsize=13,fontweight='bold')
    f.text(67/W,113/H,'D',fontsize=13,fontweight='bold')
    colors=[PURPLE,PURPLE,ORANGE,PHOTO];styles=['-','--','--','-'];width=[2.15,1.95,1.55,1.55]
    for j in [3,2,0,1]:
        x,y,_=data[j];a.plot(x,y,styles[j],c=colors[j],lw=width[j],zorder=2)
    for j in [3,2,1,0]:
        for e in [1,0]:
            x,y,_=data[4+e*4+j]
            b.plot(x,y,['--','-'][e],c=COLORS[j],lw=(2.15-.20*(e==0)) if j==0 else 1.5,zorder=2)
    lc=legend_axes(f,[7/W,16/H,57/W,29/H]);txt(lc,.985,.91,'AUC',8.8,'bold','right')
    for j in range(4):
        y=.70-j*.19
        lc.plot([.015,.125],[y,y],styles[j],c=colors[j],lw=1.8)
        txt(lc,.16,y,DE_LABELS[j]);txt(lc,.985,y,f'{data[j][2]:.3f}',ha='right')
    ld=legend_axes(f,[73/W,12/H,57/W,34/H]);txt(ld,.80,.97,'AUC',8.7,'bold','center')
    txt(ld,.665,.83,'Unencoded',7.9,ha='right');txt(ld,.985,.83,'Encoded',7.9,ha='right')
    ld.plot([.53,.665],[.76,.76],'--',c=(.13,.15,.17),lw=1.25)
    ld.plot([.85,.985],[.76,.76],'-',c=(.13,.15,.17),lw=1.25)
    for j in range(4):
        y=.65-j*.135
        ld.plot([.015,.125],[y,y],'-',c=COLORS[j],lw=1.8)
        txt(ld,.155,y,BD_LABELS[j]);txt(ld,.665,y,f'{data[4+j][2]:.3f}',ha='right');txt(ld,.985,y,f'{data[8+j][2]:.3f}',ha='right')
    txt(ld,.015,.085,'Encoded components: 850 nm minus',6.5)
    txt(ld,.015,.025,'the labeled SWIR wavelength.',6.5)
    f.text(.5,7/H,'STYLE PREVIEW · approved corrected v27 reference · Reader 1 · n = 24',ha='center',fontsize=6.5,color='.30')
    f.text(.5,3/H,'Saved curves and AUCs; the MATLAB exporter uses the selected fresh lock.',ha='center',fontsize=6.3,color='.30')
    f.savefig(out/'Figure7_CD_style_preview.png',dpi=600)
    f.savefig(out/'Figure7_CD_style_preview.pdf')
    plt.close(f)

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument('--curves',default=str(HERE/'roc_curves_selected_source.csv'))
    ap.add_argument('--summary',default=str(HERE/'roc_summary_selected_source.csv'))
    ap.add_argument('--out',default=str(HERE))
    a=ap.parse_args();out=Path(a.out);out.mkdir(parents=True,exist_ok=True)
    data,cr,sm=select(read(a.curves),read(a.summary))
    source_hashes={'CurvesSHA256':digest(a.curves),'SummarySHA256':digest(a.summary)}
    save_csv(out/'roc_curves_selected_source.csv',cr);save_csv(out/'roc_summary_selected_source.csv',sm)
    draw(out,data)
    report={'Purpose':'Figure 7 C/D style preview; not a MATLAB export or new-run result',
      'ReferenceRunID':'pure_v1_20261205_001438_738e3f5e',
      'ReferenceCorrection':'coverage_v27_d7297f05-923b-461e-b6e2-f6355e72727c',
      'ReaderID':'reader01','NSubjects':24,'SeriesCount':12,'SavedCurveRows':len(cr),
      'StatisticsRecomputed':False,'MATLABExecuted':False,'PanelAImagesIncluded':False,
      'OriginalSourceHashes':source_hashes,
      'Files':[{'Name':p.name,'SHA256':digest(p)} for p in [out/'roc_curves_selected_source.csv',out/'roc_summary_selected_source.csv',out/'Figure7_CD_style_preview.png',out/'Figure7_CD_style_preview.pdf',Path(__file__)]]}
    (out/'Figure7_CD_style_preview_provenance.json').write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps({'SeriesCount':len(data),'SavedCurveRows':len(cr),'Output':str(out/'Figure7_CD_style_preview.png')},indent=2))

if __name__=='__main__':main()
