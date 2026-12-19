#!/usr/bin/env python3
"""Measure a fresh process up to actual locomotion. Does not claim a cold kernel page cache or Android FPS."""
import argparse, json, os, pathlib, resource, subprocess, sys, tempfile, time
p = argparse.ArgumentParser()
p.add_argument('project', type=pathlib.Path)
p.add_argument('world', choices=('10','30'))
p.add_argument('output', type=pathlib.Path)
p.add_argument('--engine', default='godot')
args = p.parse_args()
args.project = args.project.resolve()
with tempfile.TemporaryDirectory() as home:
    env = dict(os.environ, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home, XDG_CACHE_HOME=home, WORLD30_ISOLATED_QA='1')
    extra = ['--world10x-background-proof'] if args.world == '10' else ['--world-30x-experiment','--save-proof']
    command = [args.engine, '--headless','--max-fps','30','--path',str(args.project),'--script','res://tests/world30_playable.gd','--','--seed=60',*extra]
    started = time.monotonic()
    t = None
    hwm = rss = None
    errors = []
    with subprocess.Popen(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1) as proc:
        for line in proc.stdout:
            print(line,end='',flush=True)
            if line.startswith('WORLD_PLAYABLE ') and t is None:
                t = round((time.monotonic()-started)*1000)
                status = {x.split(':')[0]: x.split(':')[1].strip().split()[0] for x in pathlib.Path(f'/proc/{proc.pid}/status').read_text().splitlines() if x.startswith(('VmRSS:', 'VmHWM:'))}
                rss, hwm = int(status['VmRSS']), int(status['VmHWM'])
            if line.startswith(('FAIL ', 'SCRIPT ERROR', 'ERROR:')): errors.append(line.strip())
        code=proc.wait()
    report={'generation':args.world, 'engine':subprocess.check_output([args.engine,'--version'],text=True).strip(),'seed':60,
            'measurement':'fresh headless Linux process including engine startup through stick movement; imported resources; OS page cache uncontrolled', 'playable_ms':t,
            'playable_rss_kib':rss, 'playable_peak_rss_kib':hwm, 'exit':code, 'errors':errors}
    args.output.write_text(json.dumps(report,indent=2)+'\n')
    print(json.dumps(report,ensure_ascii=False), flush=True)
    sys.exit(1 if (code or errors or not t or not rss or not hwm) else 0)
