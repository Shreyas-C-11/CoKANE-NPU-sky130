#!/usr/bin/env python3
"""Reject functional changes on the physical qualification branch."""
import argparse,hashlib,json,pathlib
root=pathlib.Path(__file__).resolve().parents[1]
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('--rv32i', action='store_true', help='Verify that enabling x16–x31 is the only functional source change')
rv32i=parser.parse_args().rv32i
d=json.loads((root/'evidence/frozen-prototype.json').read_text())
for name,digest in d['immutable_files_sha256'].items():
    source=(root/name).read_bytes().replace(b'\r\n',b'\n')
    if rv32i and name=='src/soc_core.v':
        assert source.count(b'ENABLE_REGS_16_31(1)')==1
        source=source.replace(b'ENABLE_REGS_16_31(1)',b'ENABLE_REGS_16_31(0)')
    assert hashlib.sha256(source).hexdigest()==digest,name
assert 'tiles: "5x4"' in (root/'info.yaml').read_text()
assert json.loads((root/'src/config.json').read_text())['CLOCK_PERIOD']==50
print('RV32I_ONLY_DELTA' if rv32i else 'FROZEN_PROTOTYPE_INPUTS_MATCH',d['frozen_commit'])
