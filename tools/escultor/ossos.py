"""Pose de ligação do esqueleto do jogo (62 ossos, na ordem da pele dos corpos) e a pele por medidas:
cada vértice segue os ossos da região em que está. Assim o corpo novo usa todas as animações."""
import numpy as np
from formas import smooth, F

SIDE = ['Shoulder', 'UpperArm', 'LowerArm', 'Wrist'] + [f'{f}{i}' for f in ('Index', 'Middle', 'Ring', 'Pinky') for i in range(1, 5)] + ['Thumb1', 'Thumb2', 'Thumb3']
NAMES = ['Root', 'Body', 'Hips', 'Abdomen', 'Torso', 'Chest', 'Neck', 'Head'] + [f'{b}.L' for b in SIDE] + [f'{b}.R' for b in SIDE] + [
    'UpperLeg.L', 'LowerLeg.L', 'UpperLeg.R', 'LowerLeg.R', 'Foot.L', 'PT.L', 'Foot.R', 'PT.R']
INDEX = {n: i for i, n in enumerate(NAMES)}

SHOULDER, ELBOW, WRIST = (0.1525, 1.4321, 0.0598), (0.3344, 1.4321, 0.0561), (0.5678, 1.4321, 0.0855)
HIP, KNEE, ANKLE = (0.1206, 0.9642, 0.0451), (0.1206, 0.5332, 0.0874), (0.1206, 0.10, 0.055)
FINGERS = {
    'Index': [(0.7168, 1.4321, 0.1156), (0.7490, 1.4375, 0.1186), (0.7782, 1.4414, 0.1204), (0.802, 1.4445, 0.1215)],
    'Middle': [(0.7194, 1.4419, 0.0886), (0.7596, 1.4457, 0.0885), (0.7999, 1.4481, 0.0886), (0.823, 1.4505, 0.0887)],
    'Ring': [(0.7160, 1.4370, 0.0613), (0.7493, 1.4404, 0.0561), (0.7820, 1.4444, 0.0519), (0.805, 1.447, 0.0487)],
    'Pinky': [(0.7053, 1.4368, 0.0392), (0.7307, 1.4395, 0.0320), (0.7569, 1.4429, 0.0238), (0.776, 1.4455, 0.018)],
}
THUMB = [(0.6000, 1.4290, 0.0950), (0.6479, 1.4090, 0.1460), (0.6722, 1.4034, 0.1662), (0.695, 1.4005, 0.1805)]


def _segment(P, a, b):
    a, b = np.asarray(a, F), np.asarray(b, F)
    ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * ab, axis=1)


def skin(pos, head_only=False):
    n = len(pos)
    W = np.zeros((n, len(NAMES)))
    x, y = np.abs(pos[:, 0]), pos[:, 1]
    M = pos.copy()
    M[:, 0] = x
    left = pos[:, 0] >= 0

    def chain(value, joints):
        """joints: [(osso, começo, meia mistura)]; devolve {osso: peso}, somando 1."""
        out, rest = {}, np.ones(n)
        for bone, at, soft in reversed(joints):
            w = rest * (smooth(at - soft, at + soft, value) if at is not None else 1.0)
            out[bone] = w
            rest = rest - w
        return out
    torso = chain(y, [('Hips', None, 0), ('Abdomen', 1.00, 0.05), ('Torso', 1.16, 0.07), ('Chest', 1.36, 0.07), ('Neck', 1.515, 0.03), ('Head', 1.60, 0.035)])
    if head_only:
        for bone, w in torso.items():
            W[:, INDEX[bone]] += w
        return _pack(W)
    arm = smooth(0.105, 0.195, x) * smooth(1.27, 1.40, y)
    leg = smooth(0.985, 0.865, y)
    collar = smooth(0.04, 0.12, x) * smooth(1.36, 1.43, y) * (1 - smooth(1.50, 1.53, y)) * 0.55
    for bone, w in torso.items():
        W[:, INDEX[bone]] += w * (1 - arm) * (1 - leg) * (1 - collar)
    for side, on in (('L', left), ('R', ~left)):
        at = lambda bone: INDEX[f'{bone}.{side}']
        W[on, at('Shoulder')] += (collar * (1 - arm) * (1 - leg))[on]
        for bone, w in chain(x, [('UpperArm', None, 0), ('LowerArm', ELBOW[0], 0.035), ('Wrist', 0.562, 0.022)]).items():
            W[on, at(bone)] += (w * arm)[on]
        # Dedos: o mais perto, com a mistura no nó de cada junta.
        far = np.stack([_segment(M, pts[0], pts[3]) for pts in FINGERS.values()] + [_segment(M, THUMB[0], THUMB[3])], 1)
        nearest = far.argmin(1)
        for i, (finger, pts) in enumerate(FINGERS.items()):
            mine = on & (nearest == i) & (x > 0.69)
            W[mine] = 0
            for bone, w in chain(x, [('Wrist', None, 0), (f'{finger}2', pts[0][0], 0.012), (f'{finger}3', pts[1][0], 0.006), (f'{finger}4', pts[2][0], 0.006)]).items():
                W[mine, at(bone)] += w[mine]
        mine = on & (nearest == 4) & (x > 0.60) & (far[:, 4] < 0.024)
        along = (M - np.asarray(THUMB[0], F)) @ (np.asarray(THUMB[3], F) - np.asarray(THUMB[0], F)) / np.linalg.norm(np.subtract(THUMB[3], THUMB[0]))
        W[mine] = 0
        for bone, w in chain(along, [('Wrist', None, 0), ('Thumb1', 0.022, 0.018), ('Thumb2', 0.073, 0.010), ('Thumb3', 0.105, 0.008)]).items():
            W[mine, at(bone)] += w[mine]
    side_l = smooth(-0.022, 0.022, pos[:, 0])
    shin = 1 - y
    for side, share in (('L', side_l), ('R', 1 - side_l)):
        for bone, w in chain(shin, [('UpperLeg', None, 0), ('LowerLeg', 1 - KNEE[1], 0.055), ('Foot', 1 - 0.115, 0.03)]).items():
            W[:, INDEX[f'{bone}.{side}']] += w * leg * (1 - arm) * share
    return _pack(W)


def _pack(W):
    best = np.argsort(-W, axis=1)[:, :4]
    w = np.take_along_axis(W, best, 1)
    return NAMES, best, w / np.maximum(w.sum(1, keepdims=True), 1e-9)
