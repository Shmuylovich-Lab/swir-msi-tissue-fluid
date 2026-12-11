"""Audit new SAM masks without treating old masks as new inference evidence."""
from pathlib import Path
import argparse
import csv
import hashlib
import io
import json
import re
import zipfile

import numpy as np
from scipy.io import loadmat, whosmat
from scipy.ndimage import label

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--new", type=Path, required=True, help="Path to v2_Run.zip")
parser.add_argument("--old", type=Path, required=True, help="Previous SAM_Model ZIP")
parser.add_argument("--human", type=Path, required=True, help="Human cohort results ZIP used for the audit")
parser.add_argument("--output", type=Path, required=True, help="Directory for audit CSVs and JSON")
args = parser.parse_args()
NEW, OLD, HUMAN, OUT = args.new, args.old, args.human, args.output
SUBJECTS = [f'subj_{i:02d}' for i in range(7, 31)]
MODELS = ['sam_v2_one_click_box', 'medsam_one_click_box']
CONDITIONS = ['raw', 'encoded']
RX = re.compile(r'^v2_Run/(sam_v2_one_click_box|medsam_one_click_box)_run_v2/(subj_\d{2})_(raw|encoded)_SWIR\.mat$')


def sha(data):
    return hashlib.sha256(data).hexdigest()


def logical_hash(a):
    # Match swir.hash_array for a MATLAB logical matrix on the same grid.
    header = f'logical|{a.shape[0]},{a.shape[1]}|little-endian|'.encode()
    return sha(header + np.asarray(a, dtype=np.uint8).tobytes(order='F'))


def dice(a, b):
    d = int(a.sum()) + int(b.sum())
    return 2 * np.count_nonzero(a & b) / d if d else np.nan


def iou(a, b):
    d = np.count_nonzero(a | b)
    return np.count_nonzero(a & b) / d if d else np.nan


def save_csv(name, rows):
    with (OUT / name).open('w', newline='') as f:
        w = csv.DictWriter(f, list(rows[0]))
        w.writeheader()
        w.writerows(rows)


OUT.mkdir(parents=True, exist_ok=True)
inventory, changes = [], []
mask_cache = {}
with zipfile.ZipFile(NEW) as zn, zipfile.ZipFile(OLD) as zo:
    all_names = zn.namelist()
    mats = sorted(n for n in all_names if n.startswith('v2_Run/') and n.endswith('.mat'))
    invalid_names = [n for n in mats if not RX.fullmatch(n)]
    assert not invalid_names, invalid_names
    identities = []
    for name in mats:
        model, subject, cond = RX.fullmatch(name).groups()
        identities.append((model, subject, cond))
        raw = zn.read(name)
        data = loadmat(io.BytesIO(raw), mat_dtype=True)
        matclasses = {var: cls for var, shape, cls in whosmat(io.BytesIO(raw))}
        fields = sorted(k for k in data if not k.startswith('__'))
        assert fields == ['background_mask', 'roi_mask'], (name, fields)
        lesion, bg = data['roi_mask'], data['background_mask']
        assert lesion.shape == bg.shape == (601, 601), (name, lesion.shape, bg.shape)
        assert np.isin(lesion, [0, 1]).all() and np.isin(bg, [0, 1]).all(), name
        l, b = lesion.astype(bool), bg.astype(bool)
        assert l.any() and b.any(), f'Empty mask: {name}'
        assert not (l & b).any(), f'Mask overlap: {name}'
        method = f'{model}_{cond}'
        border = np.concatenate([b[0, :], b[-1, :], b[:, 0], b[:, -1]])
        inventory.append(dict(Subject=subject, Method=method, ModelFolder=model,
            InputCondition=cond, ArchiveMember=name, FileSHA256=sha(raw),
            MATFields='|'.join(fields), Height=601, Width=601,
            LesionClass=matclasses['roi_mask'], BackgroundClass=matclasses['background_mask'],
            LesionPixels=int(l.sum()), BackgroundPixels=int(b.sum()),
            MaskOverlapPixels=int((l & b).sum()),
            LesionComponents8=int(label(l, np.ones((3, 3)))[1]),
            BackgroundComponents8=int(label(b, np.ones((3, 3)))[1]),
            BackgroundTouchesBorder=bool(border.any()),
            LogicalLesionSHA256=logical_hash(l), LogicalBackgroundSHA256=logical_hash(b),
            SourceImageIdentityEmbedded=False, PromptIdentityEmbedded=False,
            ModelCheckpointIdentityEmbedded=False, AuditStatus='valid_binary_nonempty_disjoint'))
        mask_cache[(model, subject, cond)] = (l, b)
        old_name = f'SAM_Model/{model}/{subject}_{cond}_SWIR.mat'
        assert old_name in zo.namelist(), old_name
        old_bytes = zo.read(old_name)
        old = loadmat(io.BytesIO(old_bytes))
        ol, ob = old['roi_mask'].astype(bool), old['background_mask'].astype(bool)
        assert ol.shape == ob.shape == l.shape
        changes.append(dict(Subject=subject, Method=method, InputCondition=cond,
            ComparisonReference='old_model_mask_same_subject_and_configuration',
            OldArchiveMember=old_name, NewArchiveMember=name,
            OldFileSHA256=sha(old_bytes), NewFileSHA256=sha(raw),
            LesionIdentical=bool(np.array_equal(l, ol)), BackgroundIdentical=bool(np.array_equal(b, ob)),
            LesionChangedPixels=int(np.count_nonzero(l ^ ol)),
            BackgroundChangedPixels=int(np.count_nonzero(b ^ ob)),
            OldLesionPixels=int(ol.sum()), NewLesionPixels=int(l.sum()),
            OldBackgroundPixels=int(ob.sum()), NewBackgroundPixels=int(b.sum()),
            LesionDiceOldVsNew=float(dice(l, ol)), BackgroundDiceOldVsNew=float(dice(b, ob)),
            LesionIoUOldVsNew=float(iou(l, ol)), BackgroundIoUOldVsNew=float(iou(b, ob))))
    expected = {(model, subject, cond) for model in MODELS for subject in SUBJECTS for cond in CONDITIONS}
    assert len(identities) == 96 and len(set(identities)) == 96
    assert set(identities) == expected
    nonmask = [n for n in all_names if n.startswith('v2_Run/') and not n.endswith(('/', '.mat'))]
    assert not nonmask

summaries = []
for model in MODELS:
    for cond in CONDITIONS:
        method = f'{model}_{cond}'
        rows = [r for r in changes if r['Method'] == method]
        inv = [r for r in inventory if r['Method'] == method]
        summaries.append(dict(Method=method, NSubjects=len(rows),
            LesionIdenticalCount=sum(r['LesionIdentical'] for r in rows),
            BackgroundIdenticalCount=sum(r['BackgroundIdentical'] for r in rows),
            BothMasksIdenticalCount=sum(r['LesionIdentical'] and r['BackgroundIdentical'] for r in rows),
            MedianLesionDiceOldVsNew=float(np.median([r['LesionDiceOldVsNew'] for r in rows])),
            MinLesionDiceOldVsNew=float(min(r['LesionDiceOldVsNew'] for r in rows)),
            MedianBackgroundDiceOldVsNew=float(np.median([r['BackgroundDiceOldVsNew'] for r in rows])),
            MinBackgroundDiceOldVsNew=float(min(r['BackgroundDiceOldVsNew'] for r in rows)),
            MedianLesionPixels=float(np.median([r['LesionPixels'] for r in inv])),
            MinLesionPixels=min(r['LesionPixels'] for r in inv),
            MaxLesionPixels=max(r['LesionPixels'] for r in inv),
            MedianBackgroundPixels=float(np.median([r['BackgroundPixels'] for r in inv])),
            MinBackgroundPixels=min(r['BackgroundPixels'] for r in inv),
            MaxBackgroundPixels=max(r['BackgroundPixels'] for r in inv)))

within = []
for model in MODELS:
    for subject in SUBJECTS:
        l0, b0 = mask_cache[(model, subject, 'raw')]
        l1, b1 = mask_cache[(model, subject, 'encoded')]
        within.append(dict(Subject=subject, ModelFolder=model,
            ComparisonReference='new_raw_vs_new_encoded_same_subject_and_model',
            LesionDiceRawVsEncoded=dice(l0, l1), BackgroundDiceRawVsEncoded=dice(b0, b1),
            LesionIdentical=bool(np.array_equal(l0,l1)), BackgroundIdentical=bool(np.array_equal(b0,b1))))

with zipfile.ZipFile(HUMAN) as z:
    human_mats = [n for n in z.namelist() if n.endswith('.mat')]
    assert all(n.endswith('/before/run.mat') for n in human_mats), human_mats

save_csv('mask_inventory_v2.csv', inventory)
save_csv('old_vs_new_model_masks.csv', changes)
save_csv('old_vs_new_model_mask_summary.csv', summaries)
save_csv('new_raw_vs_encoded_model_masks.csv', within)
report = dict(Archive=str(NEW), ArchiveSHA256=sha(NEW.read_bytes()), ArchiveBytes=NEW.stat().st_size,
    SourceRunAsSuppliedByUser='v2_Run; linkage to corrected image run supplied by user, not embedded in mask files',
    ExpectedSubjects=SUBJECTS, ExpectedMethods=[f'{m}_{c}' for m in MODELS for c in CONDITIONS],
    NModelFiles=96, MasksPerFile=2, MaskShape=[601,601],
    MATMaskClasses=sorted({r['LesionClass'] for r in inventory} | {r['BackgroundClass'] for r in inventory}),
    BinaryMasksAll=True, NonemptyMasksAll=True, WhealBackgroundDisjointAll=True,
    NoDuplicateSubjectMethodKeys=True, Complete24By4Grid=True,
    MATFieldsAll=['background_mask','roi_mask'],
    ExtraFileTypesInPayload=[], MacOSResourceForksIgnored=True,
    EmbeddedSourceImageHashes=False, EmbeddedPrompts=False, EmbeddedModelWeightHashes=False,
    EmbeddedInferenceSettings=False,
    LocalHumanReferenceBundle=str(HUMAN), LocalHumanReferenceMATMembers=human_mats,
    HumanReader1MaskArraysAvailableLocally=False,
    FullPrecisionCurrentRGBImagesAvailableLocally=False,
    ComputableNow=['Model mask validity and coverage counts','Old/new mask comparisons','New raw/encoded mask comparisons'],
    NeedsLocalProject=['New mask Dice vs current Reader 1: import current Q masks',
        'Five-minute DeltaE/BD and SWIR-photo gain: load current P final SWIR and photography arrays',
        'ITA regressions and SAM sensitivity conclusions: compute scores first'],
    ImportantInterpretation='Old/new model-mask Dice is not Dice vs Reader1 and must not be used for Figure S11C.',
    OldArchive=str(OLD), OldArchiveSHA256=sha(OLD.read_bytes()), OldVsNewSummary=summaries)
(OUT/'mask_audit_v2.json').write_text(json.dumps(report,indent=2)+'\n')
print(json.dumps({'Complete24By4Grid':True,'NModelFiles':96,'OldVsNewSummary':summaries},indent=2))
