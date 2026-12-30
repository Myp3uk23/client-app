import os

def patch_kts(p):
    with open(p, 'r', encoding='utf-8') as f:
        s = f.read()
    if 'create("release")' not in s:
        block = '''
val keystoreProperties = java.util.Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(java.io.FileInputStream(keystorePropertiesFile))
}

signingConfigs {
    create("release") {
        keyAlias = keystoreProperties["keyAlias"] as String
        keyPassword = keystoreProperties["keyPassword"] as String
        storeFile = file(keystoreProperties["storeFile"] as String)
        storePassword = keystoreProperties["storePassword"] as String
    }
}
'''
        s = s.replace('buildTypes {', block + '\n    buildTypes {', 1)
    s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                  'signingConfig = signingConfigs.getByName("release")')
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)

def patch_groovy(p):
    with open(p, 'r', encoding='utf-8') as f:
        s = f.read()
    if 'signingConfigs {' not in s:
        block = '''
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

signingConfigs {
    release {
        keyAlias keystoreProperties['keyAlias']
        keyPassword keystoreProperties['keyPassword']
        storeFile file(keystoreProperties['storeFile'])
        storePassword keystoreProperties['storePassword']
    }
}
'''
        s = s.replace('buildTypes {', block + '\n    buildTypes {', 1)
    s = s.replace('signingConfig signingConfigs.debug',
                  'signingConfig signingConfigs.release')
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)

if os.path.exists('android/app/build.gradle.kts'):
    patch_kts('android/app/build.gradle.kts')
elif os.path.exists('android/app/build.gradle'):
    patch_groovy('android/app/build.gradle')
