"""Install Android-only DAMAR widget, notification channels and entry point."""
from pathlib import Path
import shutil
import xml.etree.ElementTree as ET
src=Path(__file__).resolve().parent/'phone'
main=Path('android/app/src/main')
dest=main/'kotlin/com/damarcr/damarccrr/MainActivity.kt'
if not dest.exists():
    raise SystemExit("Expected Kotlin activity for com.damarcr.damarccrr")
current=dest.read_text()
replacement=(src/'MainActivity.kt').read_text()
if 'FlutterActivity' not in current or ('override fun ' in current and 'com.damarcr.damarccrr/phone' not in current):
    raise SystemExit("Custom Android activity found. Merge the widget with your activity manually.")
manifest=main/'AndroidManifest.xml'
s=manifest.read_text()
if 'android.permission.POST_NOTIFICATIONS' not in s:
    s=s.replace('<application','<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />\n    <application',1)
if '.DamarWidget' not in s:
    s=s.replace('</application>','''    <receiver android:name=".DamarWidget" android:label="DAMAR Control" android:exported="false">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/damar_widget_info" />
        </receiver>
    </application>''',1)
ET.fromstring(s)
if '.DamarWidget' not in s or 'android.permission.POST_NOTIFICATIONS' not in s:
    raise SystemExit("Unexpected AndroidManifest.xml template")
for x in src.rglob('*.xml'):
    ET.parse(x)
shutil.copytree(src/'res',main/'res',dirs_exist_ok=True)
dest.write_text(replacement)
manifest.write_text(s)
print("DAMAR widget installed.")
