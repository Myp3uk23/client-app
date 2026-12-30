import os

os.makedirs('android/app/src/main/res/xml', exist_ok=True)

# 1. Правильный filepaths.xml для ota_update
with open('android/app/src/main/res/xml/filepaths.xml', 'w', encoding='utf-8') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <files-path name="internal_apk_storage" path="ota_update/"/>
</paths>
''')

p = 'android/app/src/main/AndroidManifest.xml'
with open(p, 'r', encoding='utf-8') as f:
    s = f.read()

# 2. Разрешения
if 'REQUEST_INSTALL_PACKAGES' not in s:
    s = s.replace('<application', '''    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>
    <application''')

# 3. Удаляем старый неправильный провайдер, если он был добавлен ранее
if 'androidx.core.content.FileProvider' in s:
    import re
    s = re.sub(r'\s*<provider[\s\S]*?androidx\.core\.content\.FileProvider[\s\S]*?</provider>', '', s)

# 4. Добавляем правильный провайдер ota_update
if 'sk.fourq.otaupdate.OtaUpdateFileProvider' not in s:
    provider = '''
    <provider
        android:name="sk.fourq.otaupdate.OtaUpdateFileProvider"
        android:authorities="${applicationId}.ota_update_provider"
        android:exported="false"
        android:grantUriPermissions="true">
        <meta-data
            android:name="android.support.FILE_PROVIDER_PATHS"
            android:resource="@xml/filepaths" />
    </provider>
'''
    s = s.replace('</application>', provider + '\n</application>')

with open(p, 'w', encoding='utf-8') as f:
    f.write(s)
