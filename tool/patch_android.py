"""Patch the flutter-create-generated android/ folder for notifications.

Adds POST_NOTIFICATIONS + boot receiver (flutter_local_notifications)
and core library desugaring. Safe to run repeatedly; no-op if already
patched or if android/ is missing.
"""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent
manifest = root / "android/app/src/main/AndroidManifest.xml"
if not manifest.exists():
    print("android/ not generated yet, skipping patch")
    sys.exit(0)

s = manifest.read_text()
if "POST_NOTIFICATIONS" not in s:
    perms = (
        '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
        '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n'
    )
    s = re.sub(r"(<manifest[^>]*>\n)", r"\1" + perms, s, count=1)
if "ScheduledNotificationReceiver" not in s:
    receivers = """        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""
    s = s.replace("    </application>", receivers + "    </application>")
manifest.write_text(s)

for name in ("build.gradle.kts", "build.gradle"):
    gradle = root / "android/app" / name
    if not gradle.exists():
        continue
    g = gradle.read_text()
    if "coreLibraryDesugaring" in g:
        break
    if name.endswith(".kts"):
        g = g.replace(
            "compileOptions {",
            "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
            1,
        )
        if "dependencies {" in g:
            g = g.replace(
                "dependencies {",
                'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")',
                1,
            )
        else:
            g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")\n}\n'
    else:
        g = g.replace(
            "compileOptions {",
            "compileOptions {\n        coreLibraryDesugaringEnabled true",
            1,
        )
        if "dependencies {" in g:
            g = g.replace(
                "dependencies {",
                "dependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.0.4'",
                1,
            )
        else:
            g += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.0.4'\n}\n"
    gradle.write_text(g)
    break
print("android patch done")

# Force compileSdk 36 in generated android/app/build.gradle(.kts)
import glob, re
for f in glob.glob('android/app/build.gradle*'):
    t=open(f).read()
    t=re.sub(r'compileSdk\s*=?\s*flutter\.compileSdkVersion','compileSdk = 36',t)
    t=re.sub(r'compileSdkVersion\s+flutter\.compileSdkVersion','compileSdkVersion 36',t)
    t=re.sub(r'compileSdk\s*=?\s*\d+','compileSdk = 36',t)
    open(f,'w').write(t)
