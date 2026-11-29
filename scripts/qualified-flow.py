#!/usr/bin/env python3
"""Harden the 5x4 RV32I design and reroute its extracted electrical repairs."""
import json
import os
from pathlib import Path
import subprocess
import sys

from librelane.flows.classic import Classic
from librelane.state import State
from librelane.steps import Step
from librelane.steps.openroad import DetailedRouting, OpenROADStep, RepairDesignPostGRT

ROOT = Path(__file__).resolve().parents[1]


@Step.factory.register()
class RV32IClosure(RepairDesignPostGRT):
    id = 'OpenROAD.RV32IClosure'
    name = 'Repair RV32I extracted slew and fanout'

    def get_script_path(self):
        return str(ROOT / 'scripts/rv32i-postroute.tcl')

    def run(self, state_in, **kwargs):
        return OpenROADStep.run(self, state_in, corners=['max_ss_100C_1v60'], **kwargs)


@Step.factory.register()
class ClosureRouting(DetailedRouting):
    id = 'OpenROAD.ClosureRouting'
    name = 'Route updated RV32I signal nets'


@Step.factory.register()
class FinalSizing(RV32IClosure):
    id = 'OpenROAD.RV32IFinalSizing'
    name = 'Repair remaining extracted transitions'


@Step.factory.register()
class FinalRouting(DetailedRouting):
    id = 'OpenROAD.RV32IFinalRouting'
    name = 'Route final RV32I cell changes'


class RV32IFlow(Classic):
    Steps = Classic.Steps.copy()
    insertion = Steps.index(DetailedRouting) + 1
    Steps[insertion:insertion] = [RV32IClosure, ClosureRouting, FinalSizing, FinalRouting]


if __name__ == '__main__':
    subprocess.run([sys.executable, ROOT/'scripts/check-frozen-prototype.py', '--rv32i'], check=True)
    pdk = Path(os.environ['PDK_ROOT'])
    if not (pdk/'sky130A').is_dir():
        revision = json.loads((ROOT/'evidence/pdk-version.json').read_text())['version']
        pdk = pdk/'ciel/sky130/versions'/revision
    flow = RV32IFlow(sys.argv[1], pdk_root=str(pdk), pdk='sky130A')
    options = {}
    if os.getenv('QUALIFY_FROM_STATE'):
        options['with_initial_state'] = State.loads(Path(os.environ['QUALIFY_FROM_STATE']).read_text())
        options['frm'] = os.environ['QUALIFY_FROM_STEP']
    if os.getenv('QUALIFY_TO'):
        options['to'] = os.environ['QUALIFY_TO']
    flow.start(tag=sys.argv[2], _force_run_dir=sys.argv[3], **options)
