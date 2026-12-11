"""Regenerate the reviewed finite needle segments from the source composite."""
import argparse
import csv
import json
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, median_filter

from track_injection import frames_and_times


Y, X = np.mgrid[-92:93, -92:93]


def swept_distance(segments, shift):
    """Minimum distance to any reviewed finite shaft, in the registered grid."""
    x,y=X+shift[0],Y+shift[1]
    dist=np.full(X.shape,np.inf)
    for b,m,tip in zip(segments['intercept_grid'],segments['slope'],segments['x_tip_grid']):
        p=np.clip((x+m*(y-b))/(1+m*m),tip,100)
        dist=np.minimum(dist,np.hypot(x-p,y-b-m*p))
    return dist


def main(p):
    frames, times = frames_and_times(p.source,p.cache)
    with p.track.open(newline='') as f:
        lookup={float(r['time_s']):r for r in csv.DictReader(f) if r['modality']=='SWIR1300'}
    Y,X=np.mgrid[-93:94,-93:94]
    xx=np.arange(38,78)
    B,S=np.meshgrid(np.linspace(-14,8,89),np.linspace(-.42,-.17,51))
    YY=B[...,None]+S[...,None]*xx[None,None,:]
    fits=[]
    for at in np.arange(1,107)/10:
        row=lookup[at]
        i=int(row['frame_0based'])//3
        assert abs(times[i]-at)<1e-8
        x,y=((float(row[f'fixed_onset_{a}_source_px'])-1.5)/4 for a in 'xy')
        patch=map_coordinates(frames[i,:,:,1].astype(float),[Y+y,X+x],order=1)
        def q(py,px):
            return map_coordinates(patch,[py+93,np.broadcast_to(px+93,py.shape)],order=1)
        score=np.median((q(YY-4,xx)+q(YY+4,xx))/2-q(YY,xx),axis=-1)
        k=np.unravel_index(np.argmax(score),score.shape)
        b,s,h=B[k],S[k],score[k]
        pos=np.arange(-2,70,.5); yy=b+s*pos
        ridge=(q(yy-3,pos)+q(yy+3,pos))/2-q(yy,pos)
        nearby=np.convolve(ridge>max(22,h*.29),np.ones(5),mode='same')>=3
        end=np.flatnonzero(nearby&(pos>35))[0]
        off=np.flatnonzero((np.arange(len(pos))<=end)&~nearby)
        tip=pos[off[-1]+1] if len(off) else -2
        fits.append((at,b,s,tip,h))
    a=np.array(fits)
    assert min(a[:,4])>40, 'At least one shaft fit is too weak to carry over without review.'
    a[:,3]=median_filter(a[:,3],size=3,mode='nearest')
    p.out.parent.mkdir(parents=True, exist_ok=True)
    np.savetxt(p.out,a,delimiter=',',header='time_s,intercept_grid,slope,x_tip_grid,shaft_ridge_score',comments='',fmt='%.5f')
    if p.mask_output:
        segments = np.genfromtxt(p.out, delimiter=',', names=True)
        center = json.loads(p.center_provenance.read_text())
        shift = center['registered_shift_xy_from_onset_grid']['SWIR1300']
        mask = swept_distance(segments, shift) <= 4
        p.mask_output.parent.mkdir(parents=True, exist_ok=True)
        Image.fromarray(mask.astype(np.uint8)*255).save(p.mask_output)



if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('source',type=Path)
    parser.add_argument('--track',type=Path,default=Path('formed_center_trajectory.csv'))
    parser.add_argument('--cache',type=Path,default=Path('track_cache'))
    parser.add_argument('--out',type=Path,default=Path('registered_needle_segments.csv'))
    parser.add_argument('--mask-output',type=Path)
    parser.add_argument('--center-provenance',type=Path)
    args = parser.parse_args()
    if args.mask_output and not args.center_provenance:
        parser.error('--mask-output requires --center-provenance')
    main(args)
