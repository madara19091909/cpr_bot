"""Expand the checked-in authorized image archive before Flutter resolves assets.
The ZIP keeps this update easy to upload from mobile; APK uses local PNG files.
No network, credentials, or external Python packages are needed.
"""
import pathlib, re, shutil, tempfile, zipfile

ROOT=pathlib.Path(__file__).resolve().parents[1]
ASSETS=ROOT/'assets'
PACK=ASSETS/'item_textures.zip'
DEST=ASSETS/'item_textures'
catalog=(ROOT/'lib/item_texture_catalog.dart').read_text()
expected={'LICENSE.txt'}
for kind in ('item','block'):
    match=re.search(r'faithful'+kind.title()+r'Names = <String>\{(.*?)\};',catalog,re.S)
    if match is None:
        raise SystemExit('Missing texture catalog: '+kind)
    expected.update(kind+'/'+n+'.png' for n in re.findall(r"'([a-z0-9_]+)'",match.group(1)))
with zipfile.ZipFile(PACK) as z:
    names=z.namelist()
    if len(names)!=len(expected) or set(names)!=expected:
        raise SystemExit('Texture archive differs from the generated catalog. Use the supplied ZIP and catalog together.')
    if any(i.file_size>1024*1024 for i in z.infolist()) or sum(i.file_size for i in z.infolist())>20*1024*1024:
        raise SystemExit('Unexpected texture archive size.')
    with tempfile.TemporaryDirectory(dir=ASSETS) as temp:
        staged=pathlib.Path(temp)/'item_textures'
        for name in sorted(expected):
            file=staged/name
            file.parent.mkdir(parents=True,exist_ok=True)
            file.write_bytes(z.read(name))
        if DEST.exists():
            shutil.rmtree(DEST)
        staged.rename(DEST)
print(f'Prepared {len(expected)-1} local textures.')
