import os, resource, subprocess, sys
p=subprocess.Popen(sys.argv[2:], start_new_session=True)
try:
    code=p.wait(timeout=240)
except subprocess.TimeoutExpired:
    os.killpg(p.pid, 9); p.wait()
    code=124
with open(sys.argv[1], 'w') as f:
    print("Maximum resident set size (kbytes):",resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss,file=f)
    print("Exit status:",code,file=f)
sys.exit(code if code >= 0 else 128-code)
