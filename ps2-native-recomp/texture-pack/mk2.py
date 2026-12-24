# Real-ESRGAN general x4v3 as ONNX, with its weak-denoise twin mixed in (Real-ESRGAN's own "denoise strength": s * x4v3 + (1 - s) * wdn)
import sys, numpy as np, onnx
from onnx import helper as h, numpy_helper as nh, TensorProto as T
s = float(sys.argv[1]); out = sys.argv[2]
a = np.load('w.npz'); b = np.load('wdn.npz'); n = []; init = []
def C(name, arr): init.append(nh.from_array(arr.astype(np.float32), name)); return name
cur = 'x'
for k in sorted({int(k.split('.')[1]) for k in a.files}):
    W = lambda key: s * a[key] + (1 - s) * b[key]
    if f'body.{k}.bias' in a.files:
        o = f'c{k}'; n.append(h.make_node('Conv', [cur, C(f'w{k}', W(f'body.{k}.weight')), C(f'b{k}', W(f'body.{k}.bias'))], [o], pads=[1, 1, 1, 1])); cur = o
    else:
        o = f'p{k}'; n.append(h.make_node('PRelu', [cur, C(f's{k}', W(f'body.{k}.weight').reshape(-1, 1, 1))], [o])); cur = o
n.append(h.make_node('DepthToSpace', [cur], ['ps'], blocksize=4, mode='CRD'))
n.append(h.make_node('Resize', ['x', '', C('sc', np.array([1, 1, 4, 4], np.float32))], ['up'], mode='nearest'))
n.append(h.make_node('Add', ['ps', 'up'], ['y']))
g = h.make_graph(n, 'srvgg', [h.make_tensor_value_info('x', T.FLOAT, [1, 3, None, None])], [h.make_tensor_value_info('y', T.FLOAT, [1, 3, None, None])], init)
m = h.make_model(g, opset_imports=[h.make_opsetid('', 13)]); m.ir_version = 8; onnx.save(m, out)
