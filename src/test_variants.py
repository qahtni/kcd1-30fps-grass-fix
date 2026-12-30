#!/usr/bin/env python3
"""Make altered copies of the stock Steam 1.9.8 WHGame.dll that stand for other builds of the game (for test_all.sh).
usage: test_variants.py WHGame.dll OUT_DIR   (python3 with capstone and pefile)
In all of them the import table, the TLS callbacks and the entry point are taken out of the header, so that Windows or Wine can load
the DLL the normal way (the plugins get their "DLL loaded" notification) without running any game code.
  stock/    nothing else changed
  moved/    all code 0x1f0 bytes further on, as in the Epic build (a player's log: grass code at +0x523186, Steam +0x522f96)
  offsets/  moved, and the game's structures and stack frames have other sizes: every offset the patterns leave open is changed
  nograss/  one opcode of the grass loop differs        nowater/  one opcode of the ripple function differs
  badaddr/  the ripple function reads its step time from an address outside the DLL
  twice/    the grass loop is there twice   after/  the code after the grass hook differs   taken/  something else has changed the hook"""
import sys, os, re, struct, pefile, capstone
src, out = sys.argv[1], sys.argv[2]
raw = open(src, 'rb').read(); pe = pefile.PE(data=raw, fast_load=True)
B = pe.OPTIONAL_HEADER.ImageBase; t = [s for s in pe.sections if s.Name.rstrip(b'\0') == b'.text'][0]
T0, TR, TN = B + t.VirtualAddress, t.PointerToRawData, t.SizeOfRawData; T1 = T0 + t.Misc_VirtualSize
o = lambda va: va - T0 + TR
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_64); md.detail = True
gs = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'water/gen_sig.py')).read()
FN = [(0x182086cfc, 0x6f7), (0x180d6f1a5, 0x30)] + [(int(a, 16), int(b, 16)) for a, b in re.findall(r"^    \('\w+',\s*(0x18[0-9a-f]+), (0x[0-9a-f]+)\),", gs, re.M)]
assert len(FN) == 14, len(FN)
GRASS = (0x180522ecd, 0x180522f96 - 0x180522ecd)
def edit(d, rng, f):
    va, n = rng
    for i in md.disasm(bytes(d[o(va):o(va) + n]), va): f(d, i)
SH = 0x1f0
def data_ref(d, i):    # code moves, data stays
    if i.disp_offset and '[rip' in i.op_str:
        p = o(i.address) + i.disp_offset; v = struct.unpack_from('<i', d, p)[0]
        if not T0 <= i.address + i.size + v < T1: struct.pack_into('<i', d, p, v - SH)
def moved(d):
    for r in FN + [GRASS]: edit(d, r, data_ref)
    body = bytes(d[TR:TR + TN]); d[TR:TR + TN] = (b'\xcc' * SH + body)[:TN]
def bump(d, i):        # another struct layout: big offsets +0x40, vtable slots of the engine's own classes +0x20
    if i.disp_offset and i.disp_size == 4 and '[' in i.op_str and not re.search('rip|rsp|rbp', i.op_str):
        call = i.mnemonic in ('call', 'jmp')
        if call and not FN[0][0] <= i.address < FN[0][0] + FN[0][1]: return    # D3D11 interfaces: the same everywhere
        p = o(i.address) + i.disp_offset; struct.pack_into('<i', d, p, struct.unpack_from('<i', d, p)[0] + (0x20 if call else 0x40))
def frame(d, i):       # another stack frame in the grass function
    if i.disp_offset and '[rbp' in i.op_str:
        p = o(i.address) + i.disp_offset
        if i.disp_size == 4: struct.pack_into('<i', d, p, struct.unpack_from('<i', d, p)[0] + 0x30)
        else: d[p] += 8
def offsets(d):
    for r in FN: edit(d, r, bump)
    edit(d, GRASS, frame); moved(d)
def nograss(d): assert d[o(0x180522f50)] is not None; d[o(GRASS[0]) + 12] ^= 0x01
def nowater(d): assert d[o(0x182086cfc) + 0x18e:o(0x182086cfc) + 0x190] == b'\x75\x33'; d[o(0x182086cfc) + 0x18e] = 0x74
def badaddr(d): p = o(0x182086cfc) + 0x190 + 4; assert d[p - 4:p] == b'\xf2\x0f\x10\x05' or d[p - 4] in (0xf2, 0x66), d[p - 4:p].hex(); struct.pack_into('<i', d, p, 0x70000000)
def twice(d): n = GRASS[1] + 44; e = TR + t.Misc_VirtualSize - 64 - n; d[e:e + n] = d[o(GRASS[0]):o(GRASS[0]) + n]
def after(d): d[o(0x180522fa0) + 2] ^= 0x01
def taken(d): d[o(0x180522f96):o(0x180522f96) + 5] = b'\xe9\0\0\0\0'
def stock(d): pass
H = pe.OPTIONAL_HEADER
for e in (H.DATA_DIRECTORY[1], H.DATA_DIRECTORY[9], H.DATA_DIRECTORY[13]): struct.pack_into('<II', EMPTY := bytearray(raw), e.get_file_offset(), 0, 0); raw = bytes(EMPTY)
EMPTY = bytearray(raw); struct.pack_into('<I', EMPTY, H.get_field_absolute_offset('AddressOfEntryPoint'), 0); raw = bytes(EMPTY)
for f in (stock, moved, offsets, nograss, nowater, badaddr, twice, after, taken):
    d = bytearray(raw); f(d); p = os.path.join(out, f.__name__); os.makedirs(p, exist_ok=True); open(os.path.join(p, 'WHGame.dll'), 'wb').write(d)
print('variants in', out)
