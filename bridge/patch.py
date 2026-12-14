"""Patch your own original ZIP, keeping original copyright and UUIDs. Python 3."""
import argparse, pathlib, zipfile, json, re
p=argparse.ArgumentParser();p.add_argument('source');p.add_argument('output');p.add_argument('--config',required=True,help='Local CPRBridgeConfig.js');a=p.parse_args()
base=pathlib.Path(__file__).resolve().parent
config=pathlib.Path(a.config).read_text(encoding='utf-8')
if 'REPLACE_ME' in config: raise SystemExit('Complete bridge config first')
with zipfile.ZipFile(a.source) as src:
 names=src.namelist(); idx=next((n for n in names if n.endswith('scripts/index.js') and n.startswith('TelegramBP/')),None)
 if idx is None: raise SystemExit('Expected original TelegramBP/scripts/index.js')
 prefix=idx[:-len('index.js')]; new={prefix+'CPRBridge.js':(base/'CPRBridge.js').read_bytes(),prefix+'CPRBridgeConfig.js':config.encode()}
 with zipfile.ZipFile(a.output,'w',zipfile.ZIP_DEFLATED) as dst:
  for n in names:
   if n in new: continue
   content=src.read(n)
   if n==idx:
    text=content.decode('utf-8'); imp='import "./CPRBridge.js"'
    if imp not in text:text=imp+'\n'+text
    content=text.encode()
   dst.writestr(n,content)
  for n,content in new.items():dst.writestr(n,content)
print('Created private server pack:',a.output)
