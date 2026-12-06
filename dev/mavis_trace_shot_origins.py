import json, pathlib

ROOT = pathlib.Path(r'C:\Users\D\.minimax\v2\sessions\2026')
MINE = '10-46-49-564'
NEEDLES = ['shoot.py','shoot_open','shoot_grid','shoot_rest','shoot_net','shoot_pdf','capture_studio','drive_canvas','studio-sheets','studio-docs','studio-pdf','docs-docx','pdf-open','planka-13','planka-21','planka_src','sheets-grid','sheets-xlsx','studio-canvas','writer_sample']
per = {}
files = 0
for f in ROOT.rglob('*.jsonl'):
    if MINE in str(f):
        continue
    files += 1
    sd = f.parent.parent if f.parent.name == 'snapshots' else f.parent
    key = str(sd)[-46:]
    rec = per.setdefault(key, {'hits': [], 'dir': str(sd)})
    try:
        with f.open('r', encoding='utf-8', errors='replace') as fh:
            for ln, line in enumerate(fh):
                for n in NEEDLES:
                    if n in line:
                        ts = ''
                        for k in ('timestamp','createdAt','created_at','time','ts'):
                            j = line.find('"%s"' % k)
                            if j >= 0:
                                ts = line[j:j+30]
                                break
                        i = line.find(n)
                        ex = line[max(0,i-50):i+70].replace('\\n',' ').replace('\r',' ')
                        rec['hits'].append((f.name[:26], ln, ts, n, ex))
                        break
    except Exception as e:
        rec['hits'].append(('ERR', 0, '', str(e)[:40], ''))
print('JSONL FILES SCANNED: %d' % files)
print('SESSION DIRS WITH HITS: %d' % len(per))
for k, rec in sorted(per.items(), key=lambda kv: -len(kv[1]['hits'])):
    print('### %s  hits=%d' % (rec['dir'][-70:], len(rec['hits'])))
    for h in rec['hits'][:4]:
        print('    %s line=%s %s needle=%s :: %s' % h)