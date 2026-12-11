"""Fit and transfer the fixed formed-wheal center used by Figure 2 and S6."""
import argparse
import csv
import json
from pathlib import Path

import numpy as np
from scipy.ndimage import map_coordinates
from scipy.optimize import least_squares

from track_injection import frames_and_times, sha


def within(t, interval):
    return (interval[0]-1e-8 <= t) & (t <= interval[1]+1e-8)


def center(row):
    prefix = 'measurement' if 'measurement_x_source_px' in row else 'fixed_onset'
    return tuple((float(row[f'{prefix}_{ax}_source_px'])-1.5)/4 for ax in 'xy')


def write_csv(path, rows):
    with path.open('w',newline='') as f:
        w=csv.DictWriter(f, list(rows[0]))
        w.writeheader()
        w.writerows({k:(f'{v:.7g}' if isinstance(v,(float,np.floating)) else v) for k,v in r.items()} for r in rows)


def fit_center(F, track, interval):
    """Dark Gaussian over inclined background in a stabilized SWIR patch."""
    Y,X = np.mgrid[-56:57,-57:64]
    sites = []
    for row in track:
        if row['modality']!='SWIR1300' or row['status']!='tracked' or not within(float(row['time_s']),interval):
            continue
        i = int(row['frame_0based'])//3
        cx,cy = center(row)
        patch = F[i,120:290,180:370] @ np.array([.2126,.7152,.0722])
        sites.append(map_coordinates(patch,[Y+cy-120,X+cx-180],order=1))
    assert len(sites)>=5
    image = np.median(sites,axis=0)
    def model(p):
        b,sx,sy,a,x,y,wx,wy=p
        return b+sx*X+sy*Y+a*np.exp(-.5*((X-x)**2/wx**2+(Y-y)**2/wy**2))
    result = least_squares(lambda p:(model(p)-image).ravel(),
                           [np.median(image),0,0,-60,18,4,24,24],
                           bounds=([51,-2,-2,-130,-10,-30,9,9],[255,2,2,-5,45,35,50,50]),
                           loss='soft_l1',f_scale=4)
    assert result.success
    return result.x[4:6], result.x, len(sites)


def shifted_track(track, offset):
    result=[]
    for row in track:
        x,y = np.array(center(row)) + offset[row['modality']]
        panel_x = x-(480 if row['modality']=='iPhone' else 0)
        result.append(dict(row,measurement_x_source_px=4*x+1.5,measurement_y_source_px=4*y+1.5,
                           measurement_x_panel_px=4*panel_x+1.5,measurement_y_panel_px=4*y+1.5))
    return result


def main(args):
    cfg=json.loads(args.config.read_text())
    meta=json.loads(args.tracking_metadata.read_text())
    assert sha(args.source)==meta['source_sha256'], 'Source hash differs from tracked video.'
    with args.track.open(newline='') as f:
        track=list(csv.DictReader(f))
    F,_=frames_and_times(args.source,args.cache)
    swir,pars,n=fit_center(F,track,cfg['formed_center_fit_s'])
    at=cfg['cross_view_mapping_s']
    key=[r for r in track if abs(float(r['time_s'])-at)<1e-8]
    anchor=next(x for x in meta['cross_view_anchors'] if abs(x['time_s']-at)<1e-8)
    H,T=([complex(*v) for v in anchor[col]] for col in ('hub_xy_grid','tip_xy_grid'))
    z=complex(*(np.array(center(key[0]))+swir))
    P=H[1]+(T[1]-H[1])/(T[0]-H[0])*(z-H[0])
    offsets={'SWIR1300':swir,'iPhone':np.array([P.real,P.imag])-np.array(center(key[1]))}
    new=shifted_track(track,offsets)
    args.out.mkdir(parents=True,exist_ok=True)
    write_csv(args.out/'formed_center_trajectory.csv',new)
    (args.out/'center_provenance.json').write_text(json.dumps(dict(
         fit_window_s=cfg['formed_center_fit_s'],n_clean_fit_frames=n,
         model='robust negative elliptical Gaussian on an affine background, fit to the registered median SWIR image',
         fit_parameters=pars.tolist(),transfer_anchor=anchor,
         registered_shift_xy_from_onset_grid={k:v.tolist() for k,v in offsets.items()}),indent=2)+'\n')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('source',type=Path)
    for field,default in (('track','site_trajectory.csv'),('config','measurement_config.json'),
                          ('tracking-metadata','tracking_metadata.json'),('cache','track_cache'),('out','results')):
        parser.add_argument('--'+field,type=Path,default=Path(default))
    main(parser.parse_args())
