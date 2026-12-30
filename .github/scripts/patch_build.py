import os

def patch_kts(p):
    with open(p, 'r', encoding='utf-8') as f:
        s = f.read()
    
    # 1. Подпись (как было)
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

    # 2. Desugaring: добавляем compileOptions, если его нет
    if 'compileOptions {' not in s:
        # Вставляем блок compileOptions внутрь блока android { ... }
        # Ищем "android {" и добавляем после него
        s = s.replace('android {', '''android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }
    kotlinOptions {
        jvmTarget = "1.8"
    }
''', 1)
    else:
        # Если compileOptions уже есть, просто добавляем внутрь
        if 'isCoreLibraryDesugaringEnabled' not in s:
            s = s.replace('compileOptions {', '''compileOptions {
        isCoreLibraryDesugaringEnabled = true''', 1)
        if 'jvmTarget' not in s:
            s = s.replace('compileOptions {', '''compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_1_8
        targetCompatibility = JavaVersion.VERSION_1_8
    }
    kotlinOptions {
        jvmTarget = "1.8"''', 1)
    
    # 3. Добавляем зависимость desugar_jdk_libs
    if 'coreLibraryDesugaring' not in s:
        s = s.replace('dependencies {', '''dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")''', 1)
    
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
    
    if 'coreLibraryDesugaringEnabled' not in s:
        if 'compileOptions {' in s:
            s = s.replace('compileOptions {', '''compileOptions {
        coreLibraryDesugaringEnabled true''', 1)
        else:
            s = s.replace('android {', '''android {
    compileOptions {
        coreLibraryDesugaringEnabled true
        sourceCompatibility JavaVersion.VERSION_1_8
        targetCompatibility JavaVersion.VERSION_1_8
    }
''', 1)
    
    if 'coreLibraryDesugaring' not in s:
        s = s.replace('dependencies {', '''dependencies {
    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4' ''', 1)
    
    with open(p, 'w', encoding='utf-8') as f:
        f.write(s)

if os.path.exists('android/app/build.gradle.kts'):
    patch_kts('android/app/build.gradle.kts')
elif os.path.exists('android/app/build.gradle'):
    patch_groovy('android/app/build.gradle')
