"""Create native Firebase options from the Android google-services.json and set up signing."""
import os, json, pathlib, re, base64, xml.etree.ElementTree as ET
root=pathlib.Path('.')
package='com.cprcontrol.cpr_control'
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
s=re.sub(r'android:label="[^"]*"','android:label="CPR Control"',s,count=1);manifest.write_text(s)
gradle=root/'android/app/build.gradle.kts';s=gradle.read_text();s=s.replace('minSdk = flutter.minSdkVersion','minSdk = 23')
key=os.environ.get('ANDROID_KEYSTORE_BASE64','')
if key:
    for k in ['ANDROID_STORE_PASSWORD','ANDROID_KEY_ALIAS','ANDROID_KEY_PASSWORD']:
        if not os.environ.get(k):raise SystemExit('Missing '+k)
    (root/'android/app/cpr-release.jks').write_bytes(base64.b64decode(key,validate=True))
    code='''    signingConfigs {
        create("cprRelease") {
            storeFile = file("cpr-release.jks")
            storePassword = System.getenv("ANDROID_STORE_PASSWORD")
            keyAlias = System.getenv("ANDROID_KEY_ALIAS")
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
        }
    }
'''
    if 'create("cprRelease")' not in s:
        if 'signingConfig = signingConfigs.getByName("debug")' not in s: raise SystemExit('Unexpected Gradle signing template')
        s=s.replace('    buildTypes {',code+'    buildTypes {',1).replace('signingConfig = signingConfigs.getByName("debug")','signingConfig = signingConfigs.getByName("cprRelease")')
else:
    print('Preview build: generated debug signing. NOT suitable for public release or in-place APK upgrades.')
gradle.write_text(s)
print('Android configuration generated; no credentials printed.')
