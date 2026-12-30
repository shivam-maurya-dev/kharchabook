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
    s = re.sub(r"(<manifest[\s\S]*?>\n)", lambda m: m.group(1)+perms, s, count=1)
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

# Force compileSdk 37 in generated android/app/build.gradle(.kts)
# (ML Kit / image_picker require API 37; 36 fails the release build)
import glob, re
for f in glob.glob('android/app/build.gradle*'):
    t=open(f).read()
    t=re.sub(r'compileSdk\s*=?\s*flutter\.compileSdkVersion','compileSdk = 37',t)
    t=re.sub(r'compileSdkVersion\s+flutter\.compileSdkVersion','compileSdkVersion 37',t)
    t=re.sub(r'compileSdk\s*=?\s*\d+','compileSdk = 37',t)
    open(f,'w').write(t)

# ---- v2: biometric permission, widget ----
# NOTE: No NotificationListenerService — Play Protect blocks sideloaded
# installs requesting notification access (removed in v2.0.1).
s = manifest.read_text()
if "USE_BIOMETRIC" not in s:
    s = re.sub(r"(<manifest[\s\S]*?>\n)", lambda m: m.group(1)+'    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n    <uses-permission android:name="android.permission.USE_FINGERPRINT"/>\n    <uses-feature android:name="android.hardware.fingerprint" android:required="false"/>\n', s, count=1)
if "KharchaWidgetProvider" not in s:
    s = s.replace("    </application>", """        <receiver android:name=".KharchaWidgetProvider" android:exported="true">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data android:name="android.appwidget.provider"
                android:resource="@xml/kharcha_widget_info" />
        </receiver>
    </application>""")
manifest.write_text(s)

# Find MainActivity to learn package
import glob
acts = glob.glob(str(root / "android/app/src/main/kotlin/**/MainActivity.kt"), recursive=True)
if acts:
    act = pathlib.Path(acts[0])
    pkg = re.search(r"package\s+([\w.]+)", act.read_text()).group(1)
    folder = act.parent
    # Home widget provider (home_widget reads SharedPreferences "HomeWidgetPreferences")
    (folder / "KharchaWidgetProvider.kt").write_text(f'''package {pkg}
import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class KharchaWidgetProvider : HomeWidgetProvider() {{
    override fun onUpdate(context: Context, manager: AppWidgetManager,
                          ids: IntArray, data: android.content.SharedPreferences) {{
        for (id in ids) {{
            val views = RemoteViews(context.packageName, R.layout.kharcha_widget)
            views.setTextViewText(R.id.widget_balance,
                "Balance: " + (data.getString("balance", "₹0") ?: "₹0"))
            views.setTextViewText(R.id.widget_expense,
                "This month: " + (data.getString("month_expense", "₹0") ?: "₹0"))
            manager.updateAppWidget(id, views)
        }}
    }}
}}
''')
    # Patch MainActivity: FragmentActivity (required by local_auth —
    # with plain FlutterActivity the fingerprint prompt never shows).
    code = act.read_text()
    if "FlutterFragmentActivity" not in code:
        code = code.replace(
            "import io.flutter.embedding.android.FlutterActivity",
            "import io.flutter.embedding.android.FlutterFragmentActivity")
        code = code.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
        code = code.replace(": FlutterActivity {", ": FlutterFragmentActivity() {")
        if "FlutterFragmentActivity" not in code:
            code = code.replace(
                "class MainActivity",
                "import io.flutter.embedding.android.FlutterFragmentActivity\n\nclass MainActivity", 1)
            code = code.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
        act.write_text(code)
    if "FlutterFragmentActivity" not in act.read_text():
        print("WARNING: MainActivity is NOT FlutterFragmentActivity — "
              "fingerprint prompt will not show!")
    else:
        print("MainActivity: FlutterFragmentActivity OK (local_auth)")

# Java MainActivity variant (flutter create --no-kotlin)
for java_act in glob.glob(str(root / "android/app/src/main/java/**/MainActivity.java"), recursive=True):
    jp = pathlib.Path(java_act)
    code = jp.read_text()
    if "FlutterFragmentActivity" not in code:
        code = code.replace(
            "import io.flutter.embedding.android.FlutterActivity;",
            "import io.flutter.embedding.android.FlutterFragmentActivity;")
        code = code.replace("extends FlutterActivity", "extends FlutterFragmentActivity")
        jp.write_text(code)
    print("MainActivity.java FlutterFragmentActivity:",
          "FlutterFragmentActivity" in jp.read_text())

# Widget layout + info xml
res = root / "android/app/src/main/res"
(res / "layout").mkdir(parents=True, exist_ok=True)
(res / "xml").mkdir(parents=True, exist_ok=True)
(res / "layout/kharcha_widget.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="vertical" android:padding="16dp"
    android:background="#0F766E">
    <TextView android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="KharchaBook" android:textColor="#FFFFFF"
        android:textStyle="bold" android:textSize="16sp"/>
    <TextView android:id="@+id/widget_balance"
        android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="Balance: ₹0" android:textColor="#FFFFFF" android:textSize="18sp"/>
    <TextView android:id="@+id/widget_expense"
        android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="This month: ₹0" android:textColor="#E0F2F1" android:textSize="14sp"/>
</LinearLayout>
''')
(res / "xml/kharcha_widget_info.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="180dp" android:minHeight="90dp"
    android:initialLayout="@layout/kharcha_widget"
    android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen" />
''')
print("v2 android patch done")

# R8 dontwarn for unused ML Kit scripts
pro = root / "android/app/proguard-rules.pro"
pro.write_text("-dontwarn com.google.mlkit.vision.text.chinese.**\n-dontwarn com.google.mlkit.vision.text.devanagari.**\n-dontwarn com.google.mlkit.vision.text.japanese.**\n-dontwarn com.google.mlkit.vision.text.korean.**\n")
for name in ("build.gradle.kts","build.gradle"):
    gradle = root / "android/app" / name
    if gradle.exists():
        g=gradle.read_text()
        if "proguard-rules.pro" not in g:
            if name.endswith(".kts"):
                g=g.replace("signingConfig = signingConfigs.getByName(\"debug\")","signingConfig = signingConfigs.getByName(\"debug\")\n            proguardFiles(getDefaultProguardFile(\"proguard-android-optimize.txt\"), \"proguard-rules.pro\")")
            else:
                g=g.replace("signingConfig signingConfigs.debug","signingConfig signingConfigs.debug\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'")
            gradle.write_text(g)
        break

# v2.0.2 startup-crash fix: R8 full-mode can strip plugin/MLKit classes
# referenced only via GeneratedPluginRegistrant/manifest, crashing on launch.
# Disable minify+shrink for release and add broad keep rules as belt & braces.
pro = root / "android/app/proguard-rules.pro"
pro.write_text(pro.read_text() + """
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class es.antonborri.home_widget.** { *; }
-keep class com.shivammaurya.kharchabook.** { *; }
-dontwarn io.flutter.**
-dontwarn com.google.mlkit.**
""")
for name in ("build.gradle.kts", "build.gradle"):
    gradle = root / "android/app" / name
    if gradle.exists():
        g = gradle.read_text()
        if "isMinifyEnabled" not in g and "minifyEnabled" not in g:
            if name.endswith(".kts"):
                if 'getByName("release") {' in g:
                    g = g.replace('getByName("release") {',
                        'getByName("release") {\n            isMinifyEnabled = false\n            isShrinkResources = false', 1)
                else:
                    g = g.replace("release {",
                        "release {\n            isMinifyEnabled = false\n            isShrinkResources = false", 1)
            else:
                g = g.replace("release {",
                    "release {\n            minifyEnabled false\n            shrinkResources false", 1)
            gradle.write_text(g)
        break
print("v2.0.2 crash-fix patch done")


# ---- v2.1 attach-bill: share-intent import + Devanagari OCR model ----
# ACTION_SEND / SEND_MULTIPLE image/* so a GPay/PhonePe/Paytm screenshot
# can be shared straight into KharchaBook (receive_sharing_intent).
s = manifest.read_text()
if "android.intent.action.SEND" not in s:
    filters = """            <intent-filter>
                <action android:name="android.intent.action.SEND" />
                <category android:name="android.intent.category.DEFAULT" />
                <data android:mimeType="image/*" />
            </intent-filter>
            <intent-filter>
                <action android:name="android.intent.action.SEND_MULTIPLE" />
                <category android:name="android.intent.category.DEFAULT" />
                <data android:mimeType="image/*" />
            </intent-filter>
"""
    # Insert inside the MainActivity <activity> (first </activity>).
    s = s.replace("        </activity>", filters + "        </activity>", 1)
    if "android.intent.action.SEND" not in s:  # different indentation
        s = s.replace("</activity>", filters + "</activity>", 1)
    # singleTop so a share while running reuses the activity (plugin docs)
    s = re.sub(r'android:launchMode="[^"]*"', 'android:launchMode="singleTop"', s, count=1)
    manifest.write_text(s)

# Devanagari text-recognition model for Hindi bills (dual-pass OCR).
# Latin model comes with google_mlkit_text_recognition. Models are
# delivered by Play services on first use; code falls back to Latin.
for name in ("build.gradle.kts", "build.gradle"):
    gradle = root / "android/app" / name
    if gradle.exists():
        g = gradle.read_text()
        if "text-recognition-devanagari" not in g:
            if name.endswith(".kts"):
                g = g.replace("dependencies {",
                    'dependencies {\n    implementation("com.google.mlkit:text-recognition-devanagari:16.0.1")', 1)
            else:
                g = g.replace("dependencies {",
                    "dependencies {\n    implementation 'com.google.mlkit:text-recognition-devanagari:16.0.1'", 1)
            gradle.write_text(g)
        break
print("v2.1 attach-bill patch done (minify stays OFF, no notification listener)")

# ---- v2.11 voice entry: mic permission + recognition service query ----
# Each entry checked independently (v2.11.1): INTERNET must be added
# even if RECORD_AUDIO is already present, otherwise online speech
# recognition fails with a misleading network error.
s = manifest.read_text()
for entry in (
    '<uses-permission android:name="android.permission.RECORD_AUDIO"/>',
    '<uses-permission android:name="android.permission.INTERNET"/>',
    '<uses-feature android:name="android.hardware.microphone" android:required="false"/>',
):
    if entry not in s:
        s = re.sub(r"(<manifest[\s\S]*?>\n)",
                   lambda m, e=entry: m.group(1) + '    ' + e + '\n',
                   s, count=1)
if "android.speech.RecognitionService" not in s:
    queries = """    <queries>
        <intent>
            <action android:name="android.speech.RecognitionService" />
        </intent>
    </queries>
"""
    s = s.replace("    <application", queries + "    <application", 1)
manifest.write_text(s)
print("v2.11 voice-entry patch done")


# ---- v2.13 mega: widget today/safe + Add/Voice buttons, QS tile,
# kharchabook:// deep links, share-text intent ----
# Minify stays OFF and there is still NO notification listener.
s = manifest.read_text()
if 'android:scheme="kharchabook"' not in s:
    deep_link = """            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="kharchabook" />
            </intent-filter>
"""
    s = s.replace("        </activity>", deep_link + "        </activity>", 1)
    if 'android:scheme="kharchabook"' not in s:
        s = s.replace("</activity>", deep_link + "</activity>", 1)
if "text/plain" not in s:
    share_text = """            <intent-filter>
                <action android:name="android.intent.action.SEND" />
                <category android:name="android.intent.category.DEFAULT" />
                <data android:mimeType="text/plain" />
            </intent-filter>
"""
    s = s.replace("        </activity>", share_text + "        </activity>", 1)
    if "text/plain" not in s:
        s = s.replace("</activity>", share_text + "</activity>", 1)
if "KharchaTileService" not in s:
    tile_service = """        <service android:name=".KharchaTileService"
            android:exported="true"
            android:icon="@mipmap/ic_launcher"
            android:label="Add expense"
            android:permission="android.permission.BIND_QUICK_SETTINGS_TILE">
            <intent-filter>
                <action android:name="android.service.quicksettings.action.QS_TILE" />
            </intent-filter>
            <meta-data android:name="android.service.quicksettings.ACTIVE_TILE"
                android:value="false" />
        </service>
    </application>"""
    s = s.replace("    </application>", tile_service, 1)
manifest.write_text(s)

# Widget provider (rewritten each run, like the v2 block above):
# balance / month / today / safe-to-spend, masked when hidden=true,
# plus Add / Voice buttons deep-linking into the app.
acts = glob.glob(str(root / "android/app/src/main/kotlin/**/MainActivity.kt"),
                 recursive=True)
if acts:
    act = pathlib.Path(acts[0])
    pkg = re.search(r"package\s+([\w.]+)", act.read_text()).group(1)
    folder = act.parent
    provider = '''package __PKG__
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class KharchaWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager,
                          ids: IntArray, data: android.content.SharedPreferences) {
        val hidden = data.getString("hidden", "false") == "true"
        fun amount(key: String): String =
            if (hidden) "₹ ••••" else (data.getString(key, "₹0") ?: "₹0")
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.kharcha_widget)
            views.setTextViewText(R.id.widget_balance,
                "Balance: " + amount("balance"))
            views.setTextViewText(R.id.widget_expense,
                "This month: " + amount("month_expense"))
            views.setTextViewText(R.id.widget_today,
                "Today: " + amount("today_expense"))
            views.setTextViewText(R.id.widget_safe,
                "Safe today: " + amount("safe_to_spend"))
            views.setOnClickPendingIntent(R.id.widget_add,
                deepLink(context, "kharchabook://add", 1))
            views.setOnClickPendingIntent(R.id.widget_voice,
                deepLink(context, "kharchabook://voice", 2))
            manager.updateAppWidget(id, views)
        }
    }

    private fun deepLink(context: Context, uri: String, code: Int): PendingIntent {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uri)).apply {
            setPackage(context.packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        return PendingIntent.getActivity(context, code, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
}
'''
    (folder / "KharchaWidgetProvider.kt").write_text(
        provider.replace("__PKG__", pkg))
    # Quick Settings tile: tap opens Add expense via deep link.
    tile = '''package __PKG__
import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

class KharchaTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        qsTile?.let {
            it.state = Tile.STATE_INACTIVE
            it.label = "Add expense"
            it.updateTile()
        }
    }

    override fun onClick() {
        super.onClick()
        val intent = Intent(Intent.ACTION_VIEW,
            Uri.parse("kharchabook://add")).apply {
            setPackage(packageName)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        if (isLocked) unlockAndRun { launch(intent) } else launch(intent)
    }

    private fun launch(intent: Intent) {
        if (Build.VERSION.SDK_INT >= 34) {
            val pending = PendingIntent.getActivity(this, 3, intent,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE)
            startActivityAndCollapse(pending)
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(intent)
        }
    }
}
'''
    (folder / "KharchaTileService.kt").write_text(tile.replace("__PKG__", pkg))

# Widget layout with today/safe lines and Add / Voice buttons.
res = root / "android/app/src/main/res"
(res / "layout").mkdir(parents=True, exist_ok=True)
(res / "layout/kharcha_widget.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="vertical" android:padding="16dp"
    android:background="#0F766E">
    <TextView android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="KharchaBook" android:textColor="#FFFFFF"
        android:textStyle="bold" android:textSize="16sp"/>
    <TextView android:id="@+id/widget_balance"
        android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="Balance: ₹0" android:textColor="#FFFFFF" android:textSize="18sp"/>
    <TextView android:id="@+id/widget_expense"
        android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="This month: ₹0" android:textColor="#E0F2F1" android:textSize="14sp"/>
    <TextView android:id="@+id/widget_today"
        android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="Today: ₹0" android:textColor="#E0F2F1" android:textSize="14sp"/>
    <TextView android:id="@+id/widget_safe"
        android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="Safe today: ₹0" android:textColor="#E0F2F1" android:textSize="14sp"/>
    <LinearLayout android:layout_width="match_parent"
        android:layout_height="wrap_content" android:orientation="horizontal"
        android:layout_marginTop="8dp">
        <Button android:id="@+id/widget_add"
            android:layout_width="0dp" android:layout_height="wrap_content"
            android:layout_weight="1" android:text="+ Add"
            android:textColor="#0F766E" android:background="#FFFFFF"/>
        <Button android:id="@+id/widget_voice"
            android:layout_width="0dp" android:layout_height="wrap_content"
            android:layout_weight="1" android:layout_marginStart="8dp"
            android:text="Voice"
            android:textColor="#0F766E" android:background="#FFFFFF"/>
    </LinearLayout>
</LinearLayout>
''')
print("v2.13 mega patch done (minify stays OFF, no notification listener)")

# ---- compileSdk 37 for ALL subprojects (plugin fix) ----
# flutter_native_splash (and other older plugins) ship compileSdk 31 in
# their own android/build.gradle, but their dependencies / AAR metadata
# require compileSdk 34+, failing ":flutter_native_splash:..." in CI
# Build APK even though android/app is already 37. Force every Android
# subproject (app + plugins) to 37 from the generated root gradle file.
# This runs in CI after `flutter create .` (Patch Android step), so the
# generated android/ folder is present. Reflection is used in the KTS
# variant because AGP extension classes are not on the root script
# classpath. Idempotent via marker.
#
# Do NOT use a bare subprojects { afterEvaluate { ... } }: the
# flutter-generated root script contains
#   subprojects { evaluationDependsOn(":app") }
# so :app is ALREADY evaluated by the time this appended block runs,
# and afterEvaluate on it throws "Cannot run Project.afterEvaluate
# when the project is already evaluated". Instead:
#   * plugins.withId fires immediately if the Android plugin is
#     already applied (the already-evaluated :app) and otherwise when
#     the plugin is applied;
#   * afterEvaluate is registered ONLY when state.executed is false
#     (plugin projects not evaluated yet), so it runs after their own
#     android { compileSdk = 31 } block and 37 sticks;
#   * gradle.projectsEvaluated re-asserts 37 on every subproject as a
#     final safety net before task execution.
_MARKER = "KHARCHA_FORCE_COMPILE_SDK_37_V2"
_OLD_MARKER = "KHARCHA_FORCE_COMPILE_SDK_37"
for _name in ("build.gradle.kts", "build.gradle"):
    _root_gradle = root / "android" / _name
    if not _root_gradle.exists():
        continue
    _g = _root_gradle.read_text()
    if _MARKER in _g:
        print("compileSdk 37 subprojects override already present")
        break
    # Strip the old broken bare-afterEvaluate block if a previous run
    # appended it (its closing brace is at column 0, inner ones are
    # indented), then append the fixed block below.
    if _OLD_MARKER in _g:
        _g = re.sub(r"\n// " + _OLD_MARKER + r"\nsubprojects \{.*?\n\}\n",
                    "\n", _g, count=1, flags=re.S)
        print("removed old afterEvaluate compileSdk block from android/" + _name)
    if _name.endswith(".kts"):
        _g += """
// KHARCHA_FORCE_COMPILE_SDK_37_V2
fun kharchaForceCompileSdk37(project: Project) {
    val androidExt = project.extensions.findByName("android") ?: return
    val setter = androidExt.javaClass.methods.firstOrNull {
        it.name == "setCompileSdk" && it.parameterTypes.size == 1
    }
    if (setter != null) {
        setter.invoke(androidExt, 37)
    } else {
        val versionSetter = androidExt.javaClass.methods.firstOrNull {
            it.name == "setCompileSdkVersion" &&
                it.parameterTypes.size == 1 &&
                it.parameterTypes[0] == String::class.java
        }
        versionSetter?.invoke(androidExt, "android-37")
    }
}
subprojects {
    val kharchaProject = this
    plugins.withId("com.android.application") {
        if (kharchaProject.state.executed) {
            kharchaForceCompileSdk37(kharchaProject)
        }
    }
    plugins.withId("com.android.library") {
        if (kharchaProject.state.executed) {
            kharchaForceCompileSdk37(kharchaProject)
        }
    }
    if (state.executed) {
        kharchaForceCompileSdk37(kharchaProject)
    } else {
        afterEvaluate { kharchaForceCompileSdk37(kharchaProject) }
    }
}
gradle.projectsEvaluated {
    gradle.rootProject.subprojects { kharchaForceCompileSdk37(this) }
}
"""
    else:
        _g += """
// KHARCHA_FORCE_COMPILE_SDK_37_V2
def kharchaForceCompileSdk37 = { project ->
    if (project.hasProperty('android')) {
        project.android {
            compileSdk 37
        }
    }
}
subprojects { project ->
    project.plugins.withId('com.android.application') {
        if (project.state.executed) {
            kharchaForceCompileSdk37(project)
        }
    }
    project.plugins.withId('com.android.library') {
        if (project.state.executed) {
            kharchaForceCompileSdk37(project)
        }
    }
    if (project.state.executed) {
        kharchaForceCompileSdk37(project)
    } else {
        project.afterEvaluate { kharchaForceCompileSdk37(project) }
    }
}
gradle.projectsEvaluated {
    gradle.rootProject.subprojects { project ->
        kharchaForceCompileSdk37(project)
    }
}
"""
    _root_gradle.write_text(_g)
    print("compileSdk 37 forced for app + plugin subprojects in android/" + _name)
    break
else:
    print("WARNING: no android/build.gradle(.kts) found for compileSdk override")

# Also re-assert app compileSdk with root-based paths (cwd-independent;
# the earlier block used a relative glob).
for _app_gradle in (root / "android/app/build.gradle.kts",
                    root / "android/app/build.gradle"):
    if _app_gradle.exists():
        _t = _app_gradle.read_text()
        _t = re.sub(r'compileSdk\s*=?\s*flutter\.compileSdkVersion',
                    'compileSdk = 37', _t)
        _t = re.sub(r'compileSdkVersion\s+flutter\.compileSdkVersion',
                    'compileSdkVersion 37', _t)
        _t = re.sub(r'(?<!\w)compileSdk\s*=?\s*\d+', 'compileSdk = 37', _t)
        _app_gradle.write_text(_t)
        print("app compileSdk = 37 confirmed in " + _app_gradle.name)

# ---- v2.18.2 real app restart (UI style Restart button) ----
# MainActivity registers the kharchabook/app_restart method channel.
# restartApp queues a fresh launch intent (makeRestartActivityTask
# clears the task, so the app reopens on Home / PIN gate), finishes
# this activity and exits the process: the app actually closes and
# auto-reopens. The generated MainActivity has no custom code beyond
# the FlutterFragmentActivity base (local_auth), so it is rewritten
# deterministically each run; idempotent.
acts = glob.glob(str(root / "android/app/src/main/kotlin/**/MainActivity.kt"),
                 recursive=True)
if acts:
    act = pathlib.Path(acts[0])
    pkg = re.search(r"package\s+([\w.]+)", act.read_text()).group(1)
    kotlin_main = '''package __PKG__

import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.system.exitProcess

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger,
            "kharchabook/app_restart").setMethodCallHandler { call, result ->
            if (call.method == "restartApp") {
                val launch = packageManager.getLaunchIntentForPackage(packageName)
                val component = launch?.component
                if (component == null) {
                    result.error("NO_LAUNCH_INTENT",
                        "No launch intent for $packageName", null)
                } else {
                    // Queue the relaunch first (system holds it, so it
                    // survives the process exit), then close for real.
                    val restart = Intent.makeRestartActivityTask(component)
                    startActivity(restart)
                    finishAffinity()
                    result.success(true)
                    exitProcess(0)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
'''
    act.write_text(kotlin_main.replace("__PKG__", pkg))
    print("MainActivity: FlutterFragmentActivity + app_restart channel OK")

# Java MainActivity variant (flutter create --no-kotlin): same channel.
for java_act in glob.glob(
        str(root / "android/app/src/main/java/**/MainActivity.java"),
        recursive=True):
    jp = pathlib.Path(java_act)
    pkg = re.search(r"package\s+([\w.]+);", jp.read_text()).group(1)
    java_main = '''package __PKG__;

import android.content.ComponentName;
import android.content.Intent;
import androidx.annotation.NonNull;
import io.flutter.embedding.android.FlutterFragmentActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterFragmentActivity {
    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine flutterEngine) {
        super.configureFlutterEngine(flutterEngine);
        new MethodChannel(flutterEngine.getDartExecutor().getBinaryMessenger(),
                "kharchabook/app_restart").setMethodCallHandler((call, result) -> {
            if (call.method.equals("restartApp")) {
                Intent launch =
                    getPackageManager().getLaunchIntentForPackage(getPackageName());
                ComponentName component = launch == null ? null : launch.getComponent();
                if (component == null) {
                    result.error("NO_LAUNCH_INTENT",
                        "No launch intent for " + getPackageName(), null);
                } else {
                    startActivity(Intent.makeRestartActivityTask(component));
                    finishAffinity();
                    result.success(true);
                    System.exit(0);
                }
            } else {
                result.notImplemented();
            }
        });
    }
}
'''
    jp.write_text(java_main.replace("__PKG__", pkg))
    print("MainActivity.java: FlutterFragmentActivity + app_restart channel OK")
print("v2.18.2 real-restart patch done")

# ---- v2.20 permanent release signing ----
# Release builds sign with the permanent upload keystore described
# by android/key.properties (created in CI from GitHub secrets;
# the keystore itself is never in the repo). Same key every build
# = new APK installs over the old app, data stays. If
# key.properties is missing the Gradle build FAILS instead of
# falling back to a fresh debug key (which forced uninstall +
# data loss on every update). Idempotent via marker.
_SIGN_MARKER = "KHARCHA_RELEASE_SIGNING"
for _name in ("build.gradle.kts", "build.gradle"):
    _gradle = root / "android/app" / _name
    if not _gradle.exists():
        continue
    _g = _gradle.read_text()
    if _SIGN_MARKER in _g:
        # Repair the pre-fix KTS header if a previous run wrote it:
        # `java.util.Properties` / `java.io.FileInputStream` do not
        # resolve in Gradle Kotlin DSL (the generated `java` project
        # extension accessor shadows the java package), so proper
        # top-of-file imports + unqualified names are required.
        if _name.endswith(".kts") and "java.util.Properties()" in _g:
            _g = _g.replace("java.util.Properties()", "Properties()")
            _g = _g.replace("java.io.FileInputStream(", "FileInputStream(")
            if "import java.util.Properties" not in _g:
                _g = ("import java.io.FileInputStream\n"
                      "import java.util.Properties\n\n") + _g
            _gradle.write_text(_g)
            print("release signing KTS imports repaired in " + _name)
        else:
            print("release signing already patched in " + _name)
        break
    if _name.endswith(".kts"):
        # Imports must be at the very top of the Kotlin script
        # (before the plugins block); unqualified Properties /
        # FileInputStream are used because fully-qualified
        # java.* names fail in Gradle KTS (see repair note above).
        if "import java.util.Properties" not in _g:
            _g = ("import java.io.FileInputStream\n"
                  "import java.util.Properties\n\n") + _g
        _header = """
// KHARCHA_RELEASE_SIGNING
val keystorePropertiesFile = rootProject.file("key.properties")
if (!keystorePropertiesFile.exists()) {
    throw GradleException(
        "android/key.properties missing - release signing secrets " +
        "required. Refusing to build a debug-signed APK.")
}
val keystoreProperties = Properties()
keystoreProperties.load(FileInputStream(keystorePropertiesFile))

"""
        # Insert before the android { block.
        _g = _g.replace("\nandroid {", "\n" + _header + "android {", 1)
        _signing_configs = """
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
            storeType = "PKCS12"
        }
    }
"""
        _g = _g.replace("\n    buildTypes {",
                        _signing_configs + "    buildTypes {", 1)
        _g = _g.replace(
            'signingConfig = signingConfigs.getByName("debug")',
            'signingConfig = signingConfigs.getByName("release")')
    else:
        _header = """
// KHARCHA_RELEASE_SIGNING
def keystorePropertiesFile = rootProject.file("key.properties")
if (!keystorePropertiesFile.exists()) {
    throw new org.gradle.api.GradleException(
        "android/key.properties missing - release signing secrets " +
        "required. Refusing to build a debug-signed APK.")
}
def keystoreProperties = new Properties()
keystoreProperties.load(new FileInputStream(keystorePropertiesFile))

"""
        _g = _g.replace("\nandroid {", "\n" + _header + "android {", 1)
        _signing_configs = """
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile file(keystoreProperties['storeFile'])
            storePassword keystoreProperties['storePassword']
            storeType 'PKCS12'
        }
    }
"""
        _g = _g.replace("\n    buildTypes {",
                        _signing_configs + "    buildTypes {", 1)
        _g = _g.replace("signingConfig signingConfigs.debug",
                        "signingConfig signingConfigs.release")
    _gradle.write_text(_g)
    print("release signing patched in " + _name +
          " (key.properties required, no debug fallback)")
    break
else:
    print("WARNING: no android/app/build.gradle(.kts) for release signing")
