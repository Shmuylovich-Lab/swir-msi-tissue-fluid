"""Scientific STYLE PREVIEW of Figure 6 B/C from saved approved-reference rows.

This script does not calculate statistics, process images, or create Panel A.
The MATLAB exporter uses the user-selected locked run. This Python preview
uses the supplied reference condition_summary.csv and records every source row.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle
from matplotlib.ticker import MultipleLocator

NAMES = [
    'iPhone_RGB', 'Raw_VISNIR_noStretch', 'Raw_VISNIR_historicalStretch',
    'Raw_SWIR_noStretch', 'Raw_SWIR_historicalStretch',
    'Encoded_VISNIR_noStretch', 'Encoded_VISNIR_historicalStretch',
    'Encoded_SWIR_noStretch', 'Encoded_SWIR_historicalStretch',
]
PALETTE = {
    'Photo': [109/255,117/255,128/255],
    'VISNIR': [212/255,119/255,16/255],
    'SWIR': [123/255,50/255,148/255],
    'UnencodedBand': [237/255,244/255,237/255],
    'EncodedBand': [236/255,243/255,250/255],
}
MARKERS={'Photo':'^','VISNIR':'s','SWIR':'o'}
DELTA_X=[0,.89,1.89,1.11,2.11,3.29,4.29,3.51,4.51]
BD_TICKS=[[1.18,2.03,2.88,4.06,5.23],[6.63,7.48,8.33,9.51,10.68]]


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def style(name):
    family='Photo' if name=='iPhone_RGB' else ('SWIR' if '_SWIR_' in name else 'VISNIR')
    return family, name.startswith('Encoded_'), name.endswith('historicalStretch')


def selected_rows(source):
    with source.open(newline='') as f:
        reader=csv.DictReader(f);fields=reader.fieldnames;source_rows=list(reader)
    lookup={}
    for r in source_rows:
        if r['ReaderID']=='reader01':
            key=(r['ConditionName'],r['Metric'])
            assert key not in lookup, 'Duplicate primary-reader source row'
            lookup[key]=r
    results=[]
    def add(panel,name,metric,x,signal):
        r=dict(lookup[(name,metric)])
        assert int(r['N'])==24 and int(r['ExpectedN'])==24 and int(r['MissingN'])==0
        assert r['Status']=='complete' and r['CompleteCohort']=='1'
        fam,encoded,_=style(name)
        stat='mean' if panel=='B' else 'median'
        assert r['PrimaryStatistic']==stat
        estimate_col='Mean' if panel=='B' else 'Median'
        lower_col='BootstrapMeanCIL' if panel=='B' else 'MedianCIL'
        upper_col='BootstrapMeanCIU' if panel=='B' else 'MedianCIU'
        assert float(r['Estimate'])==float(r[estimate_col])
        r.update(Panel=panel,PlotEstimate=r[estimate_col],PlotCIL=r[lower_col],
                 PlotCIU=r[upper_col],X=str(x),Signal=signal,Family=fam,
                 Encoded=str(encoded).lower(),EstimateSourceColumn=estimate_col,
                 CILSourceColumn=lower_col,CIUSourceColumn=upper_col)
        results.append(r)
    for i,name in enumerate(NAMES):
        add('B',name,'DeltaE_CIE76',DELTA_X[i],'DeltaE')
    for name in NAMES:
        fam,encoded,stretched=style(name)
        if fam=='Photo':
            add('C',name,'BhattacharyyaRGB',0,'Photo')
            continue
        ticks=BD_TICKS[int(encoded)]
        dodge=.18 if fam=='SWIR' else -.18
        add('C',name,'BhattacharyyaRGB',ticks[4 if stretched else 3]+dodge,'RGB+' if stretched else 'RGB')
        if not stretched:
            for j,signal in enumerate(['R','G','B']):
                add('C',name,'BD_'+signal,ticks[j]+dodge,signal)
    assert len(results)==30 and sum(r['Panel']=='B' for r in results)==9
    assert sum(r['Panel']=='C' for r in results)==21
    assert len({r['RunID'] for r in results})==1
    return fields,results


def point(ax,row,cap,marker_size):
    x,y,lo,hi=[float(row[k]) for k in ['X','PlotEstimate','PlotCIL','PlotCIU']]
    fam,encoded,_=style(row['ConditionName'])
    color=PALETTE[fam]
    ax.plot([x,x],[lo,hi],color=color,lw=.92,zorder=3)
    for bound in [lo,hi]:
        ax.plot([x-cap,x+cap],[bound,bound],color=color,lw=.92,zorder=3)
    ax.plot(x,y,marker=MARKERS[fam],ms=marker_size,lw=0,mew=1.05,
            mec=color,mfc=color if encoded else 'white',zorder=4)


def bands(ax,cuts):
    lo,hi=ax.get_ylim()
    for j,(name,color) in enumerate([('Unencoded',PALETTE['UnencodedBand']),('Encoded',PALETTE['EncodedBand'])]):
        ax.add_patch(Rectangle((cuts[j],lo),cuts[j+1]-cuts[j],hi-lo,
                               color=color,lw=0,zorder=0))
        ax.text((cuts[j]+cuts[j+1])/2,lo+.93*(hi-lo),name,
                ha='center',va='center',fontsize=8.2,fontweight='bold',
                color=(.16,.20,.24),zorder=5)


def new_axes(fig,box,width,height):
    ax=fig.add_axes([box[0]/width,box[1]/height,box[2]/width,box[3]/height])
    ax.set_facecolor('white')
    ax.spines[['top','right']].set_visible(False)
    for side in ['left','bottom']:
        ax.spines[side].set_linewidth(.8)
        ax.spines[side].set_color('#303030')
    ax.tick_params(axis='both',direction='out',labelsize=8.5,width=.8,length=2.1,pad=2.4,colors='#303030')
    ax.grid(axis='y',color=(.48,.52,.55),alpha=.21,lw=.6,zorder=1)
    ax.set_axisbelow(False)
    return ax


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-csv',required=True,type=Path)
    parser.add_argument('--output-dir',type=Path,default=Path(__file__).resolve().parent)
    args=parser.parse_args()
    source=args.source_csv.resolve();out=args.output_dir.resolve();out.mkdir(parents=True,exist_ok=True)
    fields,rows=selected_rows(source)
    additions=[k for k in rows[0] if k not in fields]
    values=out/'Figure6_BC_style_preview_source_rows.csv'
    with values.open('w',newline='') as f:
        writer=csv.DictWriter(f,fieldnames=fields+additions);writer.writeheader();writer.writerows(rows)
    plt.rcParams.update({'font.family':'DejaVu Sans','font.size':8.5,'pdf.fonttype':42,'svg.fonttype':'none'})
    W,H,offset=180,79,18
    fig=plt.figure(figsize=(W/25.4,H/25.4),facecolor='white')
    b=new_axes(fig,[11.3,16.5+offset,61-13.3,38.5],W,H)
    c=new_axes(fig,[61+13.5,16.5+offset,119-16,38.5],W,H)
    rb=[r for r in rows if r['Panel']=='B'];rc=[r for r in rows if r['Panel']=='C']
    b.set_xlim(-.5,4.9);b.set_ylim(0,1.23*max(float(r['PlotCIU']) for r in rb))
    b.set_xticks([0,1,2,3.4,4.4],['Photo','−','+','−','+'])
    b.yaxis.set_major_locator(MultipleLocator(10))
    b.set_xlabel('Display stretch',fontsize=9,labelpad=4)
    b.set_ylabel(r'Displayed $\Delta E_{76}$',fontsize=10,labelpad=4)
    bands(b,[.5,2.7,4.9])
    for i,j in [(1,2),(3,4),(5,6),(7,8)]:
        family,_,_=style(rb[i]['ConditionName'])
        b.plot([float(rb[k]['X']) for k in [i,j]],[float(rb[k]['PlotEstimate']) for k in [i,j]],
               color=PALETTE[family],lw=1.6,zorder=2)
    for r in rb:point(b,r,.048,5.3)
    top=1.2*max(float(r['PlotCIU']) for r in rc)
    c.set_xlim(-.5,11.2);c.set_ylim(-.033*top,top)
    c.set_xticks([0]+BD_TICKS[0]+BD_TICKS[1],
                 ['Photo','R','G','B','RGB','RGB+','R','G','B','RGB','RGB+'])
    c.yaxis.set_major_locator(MultipleLocator(.5))
    c.set_ylabel('Bhattacharyya distance',fontsize=10,labelpad=4)
    c.set_xlabel('RGB+ = joint RGB after display stretch',fontsize=9,labelpad=4)
    bands(c,[.59,5.93,11.2])
    for family in ['VISNIR','SWIR']:
        for encoded in ['false','true']:
            pair=sorted([r for r in rc if r['Family']==family and r['Encoded']==encoded and r['Signal'] in ['RGB','RGB+']],
                        key=lambda r:float(r['X']))
            assert len(pair)==2
            c.plot([float(r['X']) for r in pair],[float(r['PlotEstimate']) for r in pair],
                   color=PALETTE[family],lw=1.6,zorder=2)
    for r in rc:point(c,r,.072,5.3 if r['Signal'] in ['RGB','RGB+','Photo'] else 4.5)
    fig.text(1/W,(61-5.5+offset)/H,'B',fontweight='bold',fontsize=12,va='bottom')
    fig.text(62/W,(61-5.5+offset)/H,'C',fontweight='bold',fontsize=12,va='bottom')
    # Exact legacy shared key span/columns, shifted only to leave the preview note beneath it.
    key=fig.add_axes([(W-50)/(2*W),(1+offset)/H,50/W,5/H]);key.set_xlim(0,50);key.set_ylim(0,1);key.axis('off')
    for x,family,label in [(2,'SWIR','SWIR'),(18,'VISNIR','VIS/NIR'),(36,'Photo','Photo')]:
        key.plot(x,.5,marker=MARKERS[family],ms=5.3,mec=PALETTE[family],mfc='white',mew=1.05,lw=0)
        key.text(x+2.6,.5,label,fontsize=8.3,va='center')
    run=rb[0]['RunID']
    fig.text(.5,10/H,'STYLE PREVIEW — saved mean ΔE / median BD with participant-bootstrap 95% intervals',
             ha='center',va='center',fontsize=6.2,color='#4A4A4A')
    fig.text(.5,6.2/H,f'Approved reference: {run} · Reader 1 · n = 24',
             ha='center',va='center',fontsize=6.2,color='#4A4A4A')
    fig.text(.5,2.4/H,'The MATLAB exporter uses the selected locked run. No Panel A images or statistics were recomputed here.',
             ha='center',va='center',fontsize=6.2,color='#4A4A4A')
    png=out/'Figure6_BC_style_preview.png'
    fig.savefig(png,dpi=300,facecolor='white')
    plt.close(fig)
    manifest={'Purpose':'Scientific plot style preview only; not MATLAB output and not Panel A',
              'SourceCSV':str(source),'SourceSHA256':sha(source),'ReferenceRunID':run,
              'ReaderID':'reader01','N':24,'BRows':9,'CRows':21,'StatisticsRecomputed':False,
              'PointAndIntervalColumns':{'B':['Mean','BootstrapMeanCIL','BootstrapMeanCIU'],
                                         'C':['Median','MedianCIL','MedianCIU']},
              'PlotRowsCSV':values.name,'PlotRowsSHA256':sha(values),
              'PreviewPNG':png.name,'PreviewSHA256':sha(png),
              'Generator':Path(__file__).name,'GeneratorSHA256':sha(__file__),
              'LegacyStyle':'f56_figure5_style.m / paper16_condition_style.m',
              'Palette':PALETTE,'GeometryMM':{'PanelWidths':[61,119],'PlotHeight':38.5,'TotalWidth':180,'PreviewHeight':79}}
    (out/'Figure6_BC_style_preview_provenance.json').write_text(json.dumps(manifest,indent=2))
    print(json.dumps(manifest,indent=2))


if __name__=='__main__':main()
