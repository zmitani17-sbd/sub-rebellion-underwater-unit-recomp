# Reads a Real-ESRGAN .pth checkpoint without PyTorch and saves its weights as .npz, for mk.py and mk2.py.
# usage: python pth2npz.py realesr-general-x4v3.pth w.npz
#        python pth2npz.py realesr-general-wdn-x4v3.pth wdn.npz
import collections, io, pickle, sys, zipfile
import numpy as np


def load(fn):
    z = zipfile.ZipFile(fn)
    root = z.namelist()[0].split('/')[0]

    class Unpickler(pickle.Unpickler):
        def find_class(self, mod, name):
            if name == '_rebuild_tensor_v2':
                return lambda st, off, size, stride, *a: np.lib.stride_tricks.as_strided(
                    st[off:], shape=size, strides=[x * st.itemsize for x in stride]).copy()
            if name == 'OrderedDict':
                return collections.OrderedDict
            if mod.startswith('torch') and name.endswith('Storage'):
                return name
            return super().find_class(mod, name)

        def persistent_load(self, pid):
            kind = {'FloatStorage': np.float32, 'HalfStorage': np.float16}[pid[1]]
            return np.frombuffer(z.read(f'{root}/data/{pid[2]}'), dtype=kind)

    d = Unpickler(io.BytesIO(z.read(f'{root}/data.pkl'))).load()
    return d.get('params', d) if isinstance(d, dict) else d


weights = load(sys.argv[1])
np.savez(sys.argv[2], **{k: np.asarray(v, np.float32) for k, v in weights.items()})
print(len(weights), 'arrays written to', sys.argv[2])
