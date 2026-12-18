"""Create native Firebase options from the Android google-services.json and set up signing."""
import os, json, pathlib, re, base64, hashlib, subprocess, tempfile, xml.etree.ElementTree as ET
root=pathlib.Path('.')
package='com.damarcr.damarccrr'
raw=os.environ.get('FIREBASE_ANDROID_CONFIG','')
if not raw: raise SystemExit('Missing GitHub secret FIREBASE_ANDROID_CONFIG (Android google-services.json)')
doc=json.loads(raw)
project=doc['project_info']
client=next((x for x in doc['client'] if x['client_info'].get('android_client_info',{}).get('package_name')==package),None)
if not client: raise SystemExit('Register Firebase Android package '+package)
url=os.environ.get('FIREBASE_DB_URL') or project.get('firebase_url')
if not url or not url.startswith('https://'): raise SystemExit('Set FIREBASE_DB_URL')
values={'google_app_id':client['client_info']['mobilesdk_app_id'],'google_api_key':client['api_key'][0]['current_key'],'gcm_defaultSenderId':project['project_number'],'project_id':project['project_id'],'firebase_database_url':url}
if project.get('storage_bucket'): values['google_storage_bucket']=project['storage_bucket']
res=ET.Element('resources')
for k,v in values.items(): ET.SubElement(res,'string',name=k,translatable='false').text=v
path=root/'android/app/src/main/res/values/firebase_options.xml';path.parent.mkdir(parents=True,exist_ok=True);ET.ElementTree(res).write(path,encoding='utf-8',xml_declaration=True)
manifest=root/'android/app/src/main/AndroidManifest.xml';s=manifest.read_text()
if 'android.permission.INTERNET' not in s:s=s.replace('<application','<uses-permission android:name="android.permission.INTERNET" />\n    <application',1)
s=re.sub(r'android:label="[^"]*"','android:label="DAMAR Control"',s,count=1);manifest.write_text(s)
gradle=root/'android/app/build.gradle.kts';s=gradle.read_text();s=s.replace('minSdk = flutter.minSdkVersion','minSdk = 23')
# Release must always use a persistent private signing key. Refuse to create
# a debug-signed APK (which would break upgrades across isolated CI runners).
required = ['ANDROID_KEYSTORE_BASE64','ANDROID_STORE_PASSWORD','ANDROID_KEY_ALIAS','ANDROID_KEY_PASSWORD']
missing = [name for name in required if not os.environ.get(name)]
if missing:
    raise SystemExit('Missing signing secrets: ' + ', '.join(missing) + ' — do not create a new key for each build.')
try:
    key = base64.b64decode(''.join(os.environ['ANDROID_KEYSTORE_BASE64'].split()), validate=True)
except ValueError:
    raise SystemExit('ANDROID_KEYSTORE_BASE64 is not valid Base64.')
if not key:
    raise SystemExit('Empty signing keystore.')
if not re.search(r'applicationId\s*=\s*["\']com\.damarcr\.damarccrr["\']', s):
    raise SystemExit('Android applicationId does not match com.damarcr.damarccrr.')
if not re.search(r'versionCode\s*=\s*flutter\.versionCode\b', s):
    raise SystemExit('Android versionCode must use flutter.versionCode from pubspec.yaml.')
store = root/'android/app/damar-release.jks'
store.write_bytes(key)
store.chmod(0o600)
# Check that this is a usable key and record the public certificate fingerprint
# without exposing the keystore or its passwords in Actions logs.
proc = subprocess.run(['keytool','-exportcert','-keystore',str(store),
    '-storepass:env','ANDROID_STORE_PASSWORD','-alias',os.environ['ANDROID_KEY_ALIAS']],
    capture_output=True)
if proc.returncode or not proc.stdout:
    raise SystemExit('Signing keystore, password or alias is invalid.')
# Validate access to the private key, not just the public certificate.
with tempfile.TemporaryDirectory() as tmp:
    check = subprocess.run(['keytool','-certreq','-keystore',str(store),
        '-storepass:env','ANDROID_STORE_PASSWORD','-alias',os.environ['ANDROID_KEY_ALIAS'],
        '-keypass:env','ANDROID_KEY_PASSWORD','-file',str(pathlib.Path(tmp)/'proof.csr')],
        capture_output=True,timeout=30)
    if check.returncode:
        raise SystemExit('Private key password is invalid or the alias has no private key.')
fingerprint = hashlib.sha256(proc.stdout).hexdigest()
expected = os.environ.get('ANDROID_CERT_SHA256','').strip().replace(':','').lower()
if expected and expected != fingerprint:
    raise SystemExit('Signing certificate changed! Restore the previous key or deliberately configure a new certificate.')
(root/'android/app/.damar-signing.sha256').write_text(fingerprint+'\n')
# Migrate the generated signing block from previous DAMAR versions, if present.
# Keep the old secret names so already configured repositories continue working.
s = s.replace('create("cprRelease")','create("damarRelease")')
s = s.replace('getByName("cprRelease")','getByName("damarRelease")')
s = s.replace('file("cpr-release.jks")','file("damar-release.jks")')
code = """    signingConfigs {
        create("damarRelease") {
            storeFile = file("damar-release.jks")
            storePassword = System.getenv("ANDROID_STORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }
"""
if 'create("damarRelease")' not in s:
    if 'signingConfigs {' in s:
        raise SystemExit('Custom signingConfigs found. Configure damarRelease manually; refusing an ambiguous change.')
    if 'signingConfig = signingConfigs.getByName("debug")' not in s:
        raise SystemExit('Unexpected Gradle signing template.')
    s = s.replace('    buildTypes {',code+'    buildTypes {',1)
s = s.replace('signingConfig = signingConfigs.getByName("debug")','signingConfig = signingConfigs.getByName("damarRelease")')
if 'signingConfig = signingConfigs.getByName("damarRelease")' not in s:
    raise SystemExit('Release signing was not installed.')
gradle.write_text(s)
print('Android configuration generated and signing certificate validated; no credentials printed.')
