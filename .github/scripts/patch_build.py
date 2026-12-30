import os

def patch_kts(p):
    with open(p, 'r', encoding='utf-8') as f:
        s = f.read()

    # 1. Импорты в начало файла (решает Unresolved reference util/io)
    if 'import java.util.Properties' not in s:
        s = 'import java.util.Properties\nimport java.io.FileInputStream\n\n' + s

    # 2. compileSdk = 36 (требование flutter_plugin_android_lifecycle)
    if 'compileSdk = flutter.compileSdkVersion' in s:
        s = s.replace('compileSdk = flutter.compileSdkVersion', 'compileSdk = 36')
    elif 'compileSdk = 36' not in s:
        s = s.replace('android {', 'android {\n    compileSdk = 36', 1)

    # 3. Чтение key.properties перед блоком android {
    if 'val keystoreProperties' not in s:
        ks_block = '''val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

'''
        s = s.replace('android {', ks_block + 'android {', 1)

    # 4. Блок signingConfigs
    if 'signingConfigs {' not in s:
        signing_block = '''    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

'''
        s = s.replace('buildTypes {', signing_block + 'buildTypes {', 1)

    # 5. Подпись release вместо debug
    s = s.replace(
        'signingConfig = signingConfigs.getByName("debug")',
        'signingConfig = signingConfigs.getByName("release")'
    )

    # 6. Desugaring: флаг в compileOptions
    if 'isCoreLibraryDesugaringEnabled' not in s:
        if 'compileOptions {' in s:
            s = s.replace(
                'compileOptions {',
                'compileOptions {\n            isCoreLibraryDesugaringEnabled = true',
                1
            )
        else:
            s = s.replace(
                'android {',
                'android {\n    compileOptions {\n        isCoreLibraryDesugaringEnabled = true\n    }',
                1
            )

    # 7. Зависимость desugar_jdk_libs
    if 'coreLibraryDesugaring' not in s:
        dep = '\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
        if 'dependencies {' in s:
            s = s.replace('dependencies {', 'dependencies {' + dep, 1)
        else:
            s = s + '\ndependencies {' + dep + '}\n'

    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)


def patch_groovy(p):
    with open(p, 'r', encoding='utf-8') as f:
        s = f.read()

    if 'compileSdkVersion flutter.compileSdkVersion' in s:
        s = s.replace('compileSdkVersion flutter.compileSdkVersion', 'compileSdkVersion 36')
    elif 'compileSdkVersion 36' not in s and 'compileSdk 36' not in s:
        s = s.replace('android {', 'android {\n    compileSdkVersion 36', 1)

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

    s = s.replace('signingConfig signingConfigs.debug', 'signingConfig signingConfigs.release')

    if 'coreLibraryDesugaringEnabled' not in s:
        if 'compileOptions {' in s:
            s = s.replace('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true', 1)
        else:
            s = s.replace('android {', 'android {\n    compileOptions {\n        coreLibraryDesugaringEnabled true\n    }', 1)

    if 'coreLibraryDesugaring' not in s:
        dep = "\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n"
        if 'dependencies {' in s:
            s = s.replace('dependencies {', 'dependencies {' + dep, 1)
        else:
            s = s + '\ndependencies {' + dep + '}\n'

    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)


if os.path.exists('android/app/build.gradle.kts'):
    patch_kts('android/app/build.gradle.kts')
elif os.path.exists('android/app/build.gradle'):
    patch_groovy('android/app/build.gradle')
