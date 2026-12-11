"""Exact-data visual preview of the compact MATLAB layout (not a MATLAB run)."""
from pathlib import Path
import csv, hashlib, json, math, shutil
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.lines import Line2D

OUT=Path(__file__).resolve().parent
SRC=OUT/'condition_summary_reference.csv'
OUT.mkdir(parents=True,exist_ok=True)
expected='af56b2331f0046da774d5e85260e9359499c998a030ad1e97b7f55b7d54d1bbc'
assert hashlib.sha256(SRC.read_bytes()).hexdigest()==expected
names=['iPhone_RGB','Raw_VISNIR_noStretch','Raw_VISNIR_historicalStretch',
       'Raw_SWIR_noStretch','Raw_SWIR_historicalStretch','Encoded_VISNIR_noStretch',
       'Encoded_VISNIR_historicalStretch','Encoded_SWIR_noStretch','Encoded_SWIR_historicalStretch']
rows=[r for r in csv.DictReader(SRC.open()) if r['ReaderID']=='reader01' and r['Metric']=='DeltaE_CIE76']
assert len(rows)==9 and len({r['ConditionName'] for r in rows})==9
lookup={r['ConditionName']:r for r in rows}
rows=[lookup[n] for n in names]
assert all(r['N']=='24' and r['Status']=='complete' and r['CompleteCohort']=='1' and r['PrimaryStatistic']=='mean' for r in rows)
y=[float(r['Mean']) for r in rows]
lo=[float(r['BootstrapMeanCIL']) for r in rows]
hi=[float(r['BootstrapMeanCIU']) for r in rows]
assert all(math.isfinite(v) for v in y+lo+hi)
assert all(l<=m<=h for l,m,h in zip(lo,y,hi))
base=[1,2,3,2,3,4.4,5.4,4.4,5.4]
dodge=[0,-.07,-.07,.07,.07,-.07,-.07,.07,.07]
x=[a+b for a,b in zip(base,dodge)]
purple='#783694';orange='#c56a0c';slate='#53606f';ink='#282828'
plt.rcParams.update({'font.family':'DejaVu Sans','font.size':9,'axes.labelsize':10,
                     'pdf.fonttype':42,'svg.fonttype':'none','axes.edgecolor':ink,
                     'xtick.color':ink,'ytick.color':ink,'text.color':ink})
fig=plt.figure(figsize=(11/2.54,9.1/2.54),facecolor='white')
ax=fig.add_axes([.18,.17,.79,.65])
for inds,color,marker,filled in [([0],slate,'^',False),([3,4],purple,'o',False),
                              ([1,2],orange,'s',False),([7,8],purple,'o',True),
                              ([5,6],orange,'s',True)]:
    ax.errorbar([x[i] for i in inds],[y[i] for i in inds],
                yerr=[[y[i]-lo[i] for i in inds],[hi[i]-y[i] for i in inds]],
                color=color,marker=marker,markersize=6 if marker!='^' else 7,
                markerfacecolor=color if filled else 'white',markeredgecolor=color,
                markeredgewidth=1.3,linewidth=1.3,elinewidth=1.3,capsize=3.5,capthick=1.3,
                linestyle='-' if len(inds)==2 else 'none',zorder=3)
ax.set(xlim=(.5,5.9),ylim=(0,55),xticks=[1,2,3,4.4,5.4],
       xticklabels=['Photo','−','+','−','+'],yticks=range(0,51,10),
       xlabel='Display stretch',ylabel=r'Displayed $\Delta E_{76}$')
ax.grid(axis='y',color='#e5e5e5',linewidth=.8);ax.set_axisbelow(True)
ax.spines[['top','right']].set_visible(False)
for sp in ['left','bottom']:ax.spines[sp].set_linewidth(.85)
ax.tick_params(direction='out',width=.85,length=3,pad=4)
for pos,label in [(2.5,'Unencoded'),(4.9,'Encoded')]:
    ax.text(pos,51,label,ha='center',va='center',fontsize=10)
handles=[Line2D([],[],ls='none',marker=m,ms=s,mec=c,mfc='white',mew=1.3)
         for m,c,s in [('o',purple,6),('s',orange,6),('^',slate,7)]]
ax.legend(handles,['SWIR','VIS/NIR','Photography'],ncol=3,loc='lower center',
          bbox_to_anchor=(.5,1.04),frameon=False,fontsize=8.5,
          handlelength=.9,handletextpad=.4,columnspacing=1.1,borderaxespad=0)
fig.text(.025,.965,'B',ha='left',va='top',weight='bold',fontsize=16)
for ext in ['png','pdf','svg']:
    fig.savefig(OUT/f'Figure_06B_compact_updated.{ext}',dpi=300,facecolor='white')
plt.close(fig)

for i,r in enumerate(rows):
    r.update(PlotX=x[i],PlotGroupX=base[i],PlottedMean=y[i],PlottedCIL=lo[i],PlottedCIU=hi[i],
             PlottedCIType='95% participant-bootstrap interval for condition mean')
with (OUT/'Figure_06B_plot_data.csv').open('w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
# The pinned source table is already beside this script.
manifest=dict(PreviewRenderer='Matplotlib '+matplotlib.__version__,
    NativeMATLABExecution=False,
    SourceRunID='pure_v1_20261205_001438_738e3f5e',
    FreshRunID='pure_v1_20261206_040628_b716861c',
    SourceSHA256=expected,
    SourceRelationship='Nominal reference table reproduced by the reported fresh full-run comparison; MATLAB entrypoint consumes the actual selected locked run.',
    ReaderID='reader01',Timepoint='five_min',Metric='DeltaE_CIE76',N=24,
    EstimateField='Mean',LowerCIField='BootstrapMeanCIL',UpperCIField='BootstrapMeanCIU',
    Conditions=names,ConditionMeanCoordinates=y,
    DataRecomputed=False,InputFigureUsedAs='Layout reference only; original pixels and plotted values were not edited or digitized.')
(OUT/'preview_manifest.json').write_text(json.dumps(manifest,indent=2))
print(json.dumps({'outputs':str(OUT),'means':y,'source_sha256':expected},indent=2))
