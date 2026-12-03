"""Negative controls: normalization must never conceal restored output errors."""
from pathlib import Path
import importlib.util,json
root=Path(__file__).resolve().parents[2]
spec=importlib.util.spec_from_file_location('replay',root/'cross-build/out/room-recovery/native_mail_replay.py')
r=importlib.util.module_from_spec(spec);spec.loader.exec_module(r)
evidence=root/'.pa-local/prod-restoration/native'
samples=[json.loads((evidence/'prod25-mail-original/mail-reply-save.json').read_text(encoding='utf8'))['output'],
         json.loads((evidence/'prod25-mail-transfer-original/news-read.json').read_text(encoding='utf8'))['output']]
count=0
for original in samples:
 changed=original.replace('9:20:32 PM','10:20:33 PM').replace('9:28:59 PM','10:28:58 PM')
 assert changed!=original
 assert r.compare({'output':original},{'output':changed},True)['equal'];count+=1
 assert not r.compare({'output':original},{'output':changed},False)['equal'];count+=1
 for before,after in [('2026 ','2026 EXTRA '),('2026 ','2026 \x1b[31m'),(': Wed,',':  Wed,'),('PM\r','PM unexpected\r'),('PM\r','PM\x1b[31m\r')]:
  corrupt=changed.replace(before,after)
  assert corrupt!=changed,(before,changed)
  assert not r.compare({'output':original},{'output':corrupt},True)['equal'],(before,after)
  count+=1
for prefix in ('Date \x1b[0;37m: ','Last on\x1b[0;37m: '):
 original=samples[0];corrupt=original.replace(prefix,prefix.replace('37m','31m'))
 assert corrupt!=original
 assert not r.compare({'output':original},{'output':corrupt},True)['equal'];count+=1
original=samples[0];changed=original.replace('Last on\x1b[0;37m: 12/2/26','Last on\x1b[0;37m: 12/3/26')
assert r.compare({'output':original},{'output':changed},True)['equal'];count+=1
report={'passed':count,'checks':'date-only allowed only for new fixture phases; changed ANSI, extra text and spacing rejected; stable baseline strict'}
(evidence/'native-comparison-negative-controls.json').write_text(json.dumps(report,indent=2),encoding='utf8')
print('PASS',count,'native comparison positive/negative controls')
