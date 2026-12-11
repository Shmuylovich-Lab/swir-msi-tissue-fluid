"""Track the site in the synchronized SWIR/iPhone injection clip.

Requires ffmpeg, ffprobe, NumPy, and SciPy. Source is read
only. Landmarks and exclusion windows are case-specific visual annotations.
"""
import argparse
import csv
import hashlib
import json
import subprocess
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter
from scipy.signal import fftconvolve


WIDTH, HEIGHT, STEP = 960, 540, 3
PANEL_X = (0, 480)
MODALITIES = ('SWIR1300', 'iPhone')
EARLY_REF = 11.5
LATE_REF = 31.5
# Zero-based coordinates in the 960 x 540 composite. The origin in SWIR is
# the core of early local darkening on the 1.0 s frame (not the puncture).
# Shaft endpoints were digitized on that same synchronized frame, from the
# leading metal tip to where the metal meets the hub, in each view.
ALIGN_TIME = 1.0
SWIR_ONSET = np.array([260., 206.])
HUB = np.array([[363.9, 173.1], [819.9, 160.7]])
TIP = np.array([[274., 198.6], [737.8, 185.8]])
# SWIR dark-core marks during early spread and the matching image landmarks
# in both views (time, SWIR core, hubs, tips). No iPhone brightness fit.
CENTER_MARKS = [
    (ALIGN_TIME, SWIR_ONSET, HUB, TIP),
    (2.0, (265, 210), ((366, 177), (821, 163)), ((279, 200), (740, 187))),
    (3.0, (270, 212), ((371, 177), (824, 165)), ((282, 202), (746, 190))),
    (5.0, (277, 214), ((382, 179), (837, 166)), ((294, 205), (755, 193))),
    (8.7, (281, 211), ((388, 179), (844, 170)), ((301, 205), (764, 195))),
]
PATCHES = (
    ((213, 232, 20), (245, 261, 24), (349, 242, 24), (359, 286, 24),
     (182, 208, 25), (195, 288, 25), (315, 293, 21), (217, 162, 18)),
    ((696, 226, 22), (696, 270, 23), (808, 252, 21), (842, 223, 24),
     (676, 171, 21), (712, 150, 18), (773, 278, 21), (649, 211, 21)),
)
LATE_PATCHES = (
    ((227, 206, 20), (271, 218, 16), (364, 222, 23), (361, 270, 24),
     (196, 185, 23), (192, 274, 22), (322, 270, 22), (230, 153, 18)),
    ((700, 224, 23), (722, 255, 22), (806, 244, 22), (838, 215, 23),
     (673, 168, 22), (716, 142, 20), (775, 266, 21), (651, 209, 21)),
)
# Review these ranges against the 10 Hz source montage before interpretation.
EXCLUSIONS = [(0.0, 0.0, 'opening_black'),
              (19.7, 20.7, 'hand_or_gauze'),
              (25.0, 30.3, 'massage_motion_or_occlusion')]


def run(args, **kw):
    return subprocess.check_output(args, **kw)


def frames_and_times(source, cache):
    cache.mkdir(parents=True, exist_ok=True)
    raw = cache/'sampled.rgb'
    pts=cache/'decoded_timestamps.npy'; stamp=cache/'source_sha256.txt'; sig=sha(source)
    stale=not stamp.exists() or stamp.read_text().strip()!=sig
    if pts.exists() and not stale:
        times=np.load(pts)
    else:
        probe = run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
                     'frame=best_effort_timestamp_time', '-of', 'json', str(source)])
        times=np.array([float(f['best_effort_timestamp_time']) for f in json.loads(probe)['frames']])[::STEP]
        np.save(pts,times)
    if not raw.exists() or stale:
        subprocess.run(['ffmpeg', '-v', 'error', '-threads', '3', '-i', str(source),
                        '-map', '0:v:0', '-vf', "select='not(mod(n,3))',scale=960:540:flags=area,format=rgb24",
                        '-fps_mode', 'passthrough', '-threads:v', '1', '-f', 'rawvideo', '-y', str(raw)], check=True)
    assert raw.stat().st_size == len(times)*HEIGHT*WIDTH*3, 'Decoded frames and timestamps differ.'
    stamp.write_text(sig+'\n')
    return np.memmap(raw, 'u1', 'r', shape=(len(times), HEIGHT, WIDTH, 3)), times


def luma(a):
    a = a.astype(np.float32)/255
    return .2126*a[..., 0]+.7152*a[..., 1]+.0722*a[..., 2]


def feature(y):
    return gaussian_filter(y, .8)-gaussian_filter(y, 4)


def ncc(t, s):
    t=t-t.mean(); z=np.ones(t.shape, np.float32)
    m=fftconvolve(s, z, mode='valid')
    v=fftconvolve(s*s, z, mode='valid')-m*m/t.size
    denom=np.sqrt(np.maximum(v, 1e-9)*np.sum(t*t))
    return fftconvolve(s,t[::-1,::-1],mode='valid')/denom


def patches(ref, cur, boxes, side, search=37):
    matches=[]
    for x,y,r in boxes:
        x0=max(PANEL_X[side]+1,x-r-search); x1=min(PANEL_X[side]+479,x+r+1+search)
        y0=y-r-search; y1=y+r+1+search
        t=ref[y-r:y+r+1,x-r:x+r+1]; s=cur[y0:y1,x0:x1]
        c=ncc(t,s); iy,ix=np.unravel_index(np.argmax(c),c.shape)
        peak=c[iy,ix]; rest=c.copy()
        rest[max(0,iy-3):iy+4,max(0,ix-3):ix+4]=-np.inf
        dx=x0+ix+r-x; dy=y0+iy+r-y
        if peak<.36 or peak-rest.max()<.035 or max(abs(dx),abs(dy))>=search:
            continue
        # Parabolic peak refinement gives subpixel continuity for small shifts.
        offsets=[]
        for j,i in ((ix,iy),(iy,ix)):
            d=c if len(offsets)==0 else c.T
            q=0.
            if 0<j<d.shape[1]-1:
                ll,cc,rr=d[i,j-1:j+2]; k=ll-2*cc+rr
                if k<0: q=float(np.clip(.5*(ll-rr)/k,-.5,.5))
            offsets.append(q)
        matches.append((x,y,dx+offsets[0],dy+offsets[1],float(peak)))
    return np.array(matches).reshape(-1,5)


def consensus(m, center):
    """Robust local translation. Weight by correlation and landmark proximity."""
    if len(m)<3: return None
    delta=m[:,2:4]; dist=np.linalg.norm(delta[:,None,:]-delta[None,:,:],axis=2)
    w=m[:,4]**2/(25+np.linalg.norm(m[:,:2]-center,axis=1))
    a=dist<=4.5; row=np.argmax(a@w); good=a[row]
    if good.sum()<3: return None
    shift=np.average(delta[good],axis=0,weights=w[good])
    resid=float(np.sqrt(np.average(np.sum((delta[good]-shift)**2,axis=1),weights=w[good])))
    return shift, int(good.sum()), float(np.median(m[good,4])), resid


def transfer_site(swir, hubs, tips):
    swir=np.asarray(swir); hubs=np.asarray(hubs); tips=np.asarray(tips)
    def z(q):return complex(*q)
    transform=(z(tips[1])-z(hubs[1]))/(z(tips[0])-z(hubs[0]))
    vis=z(hubs[1])+transform*(z(swir)-z(hubs[0]))
    sites=np.stack((swir,np.array([vis.real,vis.imag])))
    return sites,dict(hub_xy_grid=hubs.tolist(),tip_xy_grid=tips.tolist(),
                 matched_site_xy_grid=sites.tolist(),scale_phone_per_swir=abs(transform),
                 rotation_degree=np.degrees(np.angle(transform)),
                 hub_to_site_grid_px=np.linalg.norm(sites-hubs,axis=1).tolist(),
                 hub_to_tip_grid_px=np.linalg.norm(tips-hubs,axis=1).tolist(),
                 site_distance_in_shaft_lengths=(np.linalg.norm(sites-hubs,axis=1)/np.linalg.norm(tips-hubs,axis=1)).tolist())


def app_main(args):
    work=args.out; work.mkdir(parents=True,exist_ok=True)
    F,t=frames_and_times(args.source,args.cache)
    early=feature(luma(F[np.argmin(abs(t-EARLY_REF))]))
    late=feature(luma(F[np.argmin(abs(t-LATE_REF))]))
    alignment=feature(luma(F[np.argmin(abs(t-ALIGN_TIME))]))
    early_sites,_=transfer_site(SWIR_ONSET,HUB,TIP)
    centers=[]
    for k in range(2):
        m=patches(early,alignment,PATCHES[k],k)
        guess=early_sites[k]
        # Find the landmark match at the alignment time, then transport the
        # early point back into the 11.5 s reference coordinate system.
        for _ in range(8):
            q=consensus(m,guess); assert q is not None, 'Could not align the 1 s reference.'
            guess=early_sites[k]-q[0]
        centers.append(guess)
    centers=np.stack(centers)
    # Interpolate appearance marks in skin-registered coordinates, then hold
    # the last landmark fixed to skin before and after withdrawal.
    anchors=[]; offsets=[]
    for at,swir,hubs,tips in CENTER_MARKS:
        sites,a=transfer_site(swir,hubs,tips)
        Y=feature(luma(F[np.argmin(abs(t-at))]))
        fixed=[]
        for k in range(2):
            q=consensus(patches(early,Y,PATCHES[k],k),centers[k])
            assert q is not None, f'Could not align the center mark at {at:.1f} s.'
            fixed.append(centers[k]+q[0])
        off=sites-np.array(fixed)
        offsets.append(off)
        anchors.append(dict(time_s=at,**a,offset_from_fixed_onset_grid=off.tolist()))
    offsets=np.stack(offsets)
    key_times=[m[0] for m in CENTER_MARKS]
    print('Registered early dark-core marks:',[a['matched_site_xy_grid'] for a in anchors],flush=True)
    bridge=[]
    for k in range(2):
        m=patches(early,late,PATCHES[k],k,search=60)
        q=consensus(m,centers[k]); assert q is not None, 'Could not align early and late reference frames.'
        bridge.append(q)
        print(MODALITIES[k],'reference shift',q,flush=True)
    rows=[]
    for i,z in enumerate(t):
        status=next((s for lo,hi,s in EXCLUSIONS if lo-1e-6<=z<=hi+1e-6),'tracked')
        Y=None if status!='tracked' else feature(luma(F[i]))
        post=z>30.2
        for k,mod in enumerate(MODALITIES):
            center=centers[k]; ref=early; boxes=PATCHES[k]; ref_time=EARLY_REF
            if post:
                center=center+bridge[k][0]; ref=late; boxes=LATE_PATCHES[k]; ref_time=LATE_REF
            fit=None if Y is None else consensus(patches(ref,Y,boxes,k),center)
            cx=cy=fx=fy=score=resid=np.nan; n=0
            s=status
            if s=='tracked' and fit is None: s='low_tracking_confidence'
            if fit is not None:
                shift,n,score,resid=fit; fx,fy=center+shift
                cx,cy=np.array([fx,fy])+[np.interp(z,key_times,offsets[:,k,j]) for j in range(2)]
            stage='onset_reference' if z<ALIGN_TIME else ('early_visible_core' if z<=key_times[-1] else 'core_site_held_on_skin')
            rows.append(dict(frame_0based=i*STEP,time_s=float(z),modality=mod,status=s,
                             center_definition=stage,center_x_source_px=round(4*cx+1.5,2),center_y_source_px=round(4*cy+1.5,2),
                             center_x_panel_px=round(4*(cx-PANEL_X[k])+1.5,2),center_y_panel_px=round(4*cy+1.5,2),
                             center_x_960=round(cx,3),center_y_540=round(cy,3),
                             fixed_onset_x_source_px=round(4*fx+1.5,2),fixed_onset_y_source_px=round(4*fy+1.5,2),
                             fixed_onset_x_panel_px=round(4*(fx-PANEL_X[k])+1.5,2),fixed_onset_y_panel_px=round(4*fy+1.5,2),
                             anchor_count=n,
                             median_local_correlation=round(score,4),rms_anchor_disagreement_source_px=round(4*resid,2),
                             reference_time_s=ref_time,needle_visible=z<=10.6 and z>0))
    with (work/'site_trajectory.csv').open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0].keys()); w.writeheader(); w.writerows(rows)
    cfg=dict(source=args.source.name,source_sha256=sha(args.source),
             source_resolution=[3840,2160], tracking_grid=[WIDTH,HEIGHT], source_frame_step=STEP,
             reference_times_s=[EARLY_REF,LATE_REF],reference_centers_grid=centers.tolist(),exclusions=EXCLUSIONS,
             cross_view_anchors=anchors,
             bridge=[dict(modality=mod,offset_grid=q[0].tolist(),inlier_anchors=q[1],median_ncc=q[2],spread_grid=q[3])
                     for mod,q in zip(MODALITIES,bridge)],
             coordinates='Zero-based x from left, y from top; panel coordinates start at that panel boundary',
             target='Manually reviewed SWIR dark core during initial wheal spread, mapped to iPhone by a local similarity using shaft endpoints. Interpolated between marks in skin-registered coordinates and held on the skin after 8.7 s. The separate fixed_onset fields hold the 1 s darkening site on the skin throughout.')
    (work/'tracking_metadata.json').write_text(json.dumps(cfg,indent=2)+'\n')
    for mod in MODALITIES:
        subset=[r for r in rows if r['modality']==mod]; valid=[r for r in subset if r['status']=='tracked']
        bad=[r['time_s'] for r in subset if r['status']=='low_tracking_confidence']
        print(mod,len(valid),len(subset),'low confidence times',bad, flush=True)


def sha(path):
    h=hashlib.sha256()
    with path.open('rb') as f:
        for b in iter(lambda:f.read(2**20),b''):h.update(b)
    return h.hexdigest()


if __name__ == '__main__':
    p=argparse.ArgumentParser(); p.add_argument('source',type=Path)
    p.add_argument('--out',type=Path,default=Path('tracked'))
    p.add_argument('--cache',type=Path,default=Path('track_cache'))
    app_main(p.parse_args())
