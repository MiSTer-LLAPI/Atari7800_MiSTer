#!/usr/bin/env python3
"""Exercise production decoders and the literal Atari7800 top-level input blocks."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]


def harness():
    source = (ROOT / 'Atari7800.sv').read_text()
    start = source.index('//////////////////   LLAPI   ///////////////////')
    end = source.index('////////////////////////////  MEMORY', start)
    keypad_start = source.index('//    Col0  Col1  Col2')
    keypad_end = source.index('wire [7:0] snac_type', keypad_start)
    return '''module atari_input_harness (
input wire CLK_50M, clk_sys, RESET, reset, OSD_STATUS, VSync,
input wire [6:0] USER_IN, output reg [6:0] USER_OUT,
input wire [63:0] status, input wire [3:0] iout,
input wire [15:0] usb_joy0, usb_joy1, usb_joy2, usb_joy3,
input wire [15:0] usb_joya_0, usb_joya_1, usb_joya_2, usb_joya_3,
input wire [10:0] ps2_key, input wire [7:0] PAout
);
''' + source[start:end] + source[keypad_start:keypad_end] + '\nendmodule\n'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    iv = os.environ.get('IVERILOG') or shutil.which('iverilog')
    vv = os.environ.get('VVP') or shutil.which('vvp')
    tcl = shutil.which('tclsh')
    if not iv or not vv or not tcl:
        raise SystemExit('Install Icarus Verilog and Tcl; optionally set IVERILOG and VVP to their executables.')
    sources = [ROOT / 'llapi/rtl/llapi_protocol.sv', ROOT / 'llapi/rtl/llapi_controller_port.sv'] + [ROOT / 'rtl' / (name + '.sv') for name in (
         'llapi_snapshot_cdc', 'atari_llapi_decode', 'atari_llapi_controls', 'atari_llapi_keypad')]
    driver_hash = hashlib.sha256((ROOT / 'llapi/rtl/llapi_protocol.sv').read_bytes()).hexdigest()
    assert driver_hash == 'e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a', 'Enhanced1.2 transport changed'
    qip = (ROOT / 'files.qip').read_text()
    assert 'SYSTEMVERILOG_FILE rtl/llapi.sv' not in qip
    assert 'llapi/rtl/llapi_protocol.sv' in qip and 'llapi/rtl/llapi_controller_port.sv' in qip
    top_source = (ROOT / 'Atari7800.sv').read_text()
    assert 'llapi_controller_port #(.EXTENDED_POLL_ACK(1)) llapi' in top_source
    assert 'llapi_controller_port #(.EXTENDED_POLL_ACK(0)) llapi2' in top_source
    cases = [('tb_atari_profiles', []), ('tb_atari_serial', [])]
    cases += [('tb_snapshot_cdc', [f'-Ptb_snapshot_cdc.WIDTH=112', f'-Ptb_snapshot_cdc.DEST_HALF={half}'])
              for half in (7, 35, 44)]
    cases += [('tb_llapi12_port', [f'-Ptb_llapi12_port.EXTENDED_ACK={ack}']) for ack in (0, 1)]
    receipt = {'source': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
               'driver_version': '1.2', 'driver_sha256': driver_hash,
               'quartus_compiled': False, 'hardware_tested': False, 'cases': [],
               'source_sha256': {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
                                 for p in sources + [ROOT / 'Atari7800.sv', ROOT / 'files.qip',
                                                     ROOT / 'rtl/atari_llapi_cdc.sdc']}}
    with tempfile.TemporaryDirectory(prefix='atari-llapi-') as tmp_name:
        tmp = Path(tmp_name)
        top = tmp / 'atari_input_harness.sv'
        top.write_text(harness())
        for index, (name, parameters) in enumerate(cases):
            exe = tmp / f'{index}.vvp'
            command = [iv, '-g2012', '-s', name, *parameters, '-o', str(exe),
                       *(str(p) for p in sources), str(top),
                       str(ROOT / 'llapi/tests/llapi_test_peer.sv'),
                       str(ROOT / 'llapi/tests' / (name + '.sv'))]
            compile_result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True)
            if compile_result.returncode:
                raise SystemExit(compile_result.stdout + compile_result.stderr)
            result = subprocess.run([vv, str(exe)], cwd=ROOT, text=True, capture_output=True, timeout=180)
            print(result.stdout.strip())
            if result.returncode:
                raise SystemExit(result.stderr or f'{name} failed')
            receipt['cases'].append({'name': name, 'parameters': parameters, 'result': 'PASS', 'log': result.stdout})
    result = subprocess.run([tcl, str(ROOT / 'llapi/tests/test_cdc_constraints.tcl')],
                            cwd=ROOT, text=True, capture_output=True)
    if result.returncode:
        raise SystemExit(result.stdout + result.stderr)
    print(result.stdout.strip())
    receipt['constraint_selection'] = {'result': 'PASS', 'log': result.stdout,
                                       'physical_timing_measured': False}
    receipt['accepted'] = True
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(receipt, indent=2) + '\n')
    print(f"PASS {len(cases)} simulation cases; Quartus and physical checks remain pending.")


if __name__ == '__main__':
    main()
