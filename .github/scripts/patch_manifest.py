import os

os.makedirs('android/app/src/main/res/xml', exist_ok=True)
with open('android/app/src/main/res/xml/file_paths.xml', 'w', encoding='utf-8') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<paths>
    <external-path name="external_files" path="."/>
    <cache-path name="cache" path="."/>
</paths>
''')

p = 'android/app/src/main/AndroidManifest.xml'
with open(p, 'r', encoding='utf-8') as f:
    s = f.read()

if 'REQUEST_INSTALL_PACKAGES' not in s:
    s = s.replace('<application', '''    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>
    <application''')

if 'ota_update_provider' not in s:
    provider = '''
    <provider
        android:name="androidx.core.content.FileProvider"
        android:authorities="${applicationId}.ota_update_provider"
        android:exported="false"
        android:grantUriPermissions="true">
        <meta-data
            android:name="android.support.FILE_PROVIDER_PATHS"
            android:resource="@xml/file_paths" />
    </provider>
'''
    s = s.replace('</application>', provider + '\n</application>')

with open(p, 'w', encoding='utf-8') as f:
    f.write(s)
