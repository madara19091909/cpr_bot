"""Verify the release APK has the intended package, build number and certificate."""
import hashlib, os, pathlib, re, subprocess, sys

root=pathlib.Path('.')
apk=root/'build/app/outputs/flutter-apk/app-release.apk'
expected=(root/'android/app/.damar-signing.sha256').read_text().strip().lower()
version=re.search(r'^version:\s*[^\s]+\+(\d+)\s*$', (root/'pubspec.yaml').read_text(), re.M)
if not version or not apk.is_file():
    raise SystemExit('Missing APK or pubspec build number.')
sdk=pathlib.Path(os.environ.get('ANDROID_SDK_ROOT') or os.environ.get('ANDROID_HOME') or '/nonexistent')
def ver(p):
    return tuple(int(n) for n in re.findall(r'\d+',p.name))
tools=sorted((sdk/'build-tools').glob('*'),key=ver,reverse=True)
tool=next((p for p in tools if (p/'apksigner').is_file() and (p/'aapt').is_file()),None)
if tool is None:
    raise SystemExit('Android SDK apksigner/aapt not found.')
def run(*args):
    proc=subprocess.run([str(v) for v in args],capture_output=True,text=True)
    if proc.returncode:
        raise SystemExit('APK verification failed: '+str(args[0]))
    return proc.stdout
output=run(tool/'apksigner','verify','--print-certs',apk)
certs=re.findall(r'Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]+)',output)
if len(certs)!=1 or certs[0].lower()!=expected:
    raise SystemExit('APK signing certificate does not match the configured key.')
badging=run(tool/'aapt','dump','badging',apk)
meta=re.search(r"^package: name='([^']+)' versionCode='([^']+)'",badging,re.M)
if not meta or meta.group(1)!='com.damarcr.damarccrr' or meta.group(2)!=version.group(1):
    raise SystemExit('APK applicationId or versionCode does not match the project.')
info=apk.parent/'APK-SIGNING-SHA256.txt'
info.write_text('Application ID: com.damarcr.damarccrr\n'+
                'Version code: '+version.group(1)+'\n'+
                'Certificate SHA-256: '+expected+'\n'+
                'APK SHA-256: '+hashlib.sha256(apk.read_bytes()).hexdigest()+'\n')
print('Verified release APK: package, version and signing certificate.')
