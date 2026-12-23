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

# Force compileSdk 36 in generated android/app/build.gradle(.kts)
import glob, re
for f in glob.glob('android/app/build.gradle*'):
    t=open(f).read()
    t=re.sub(r'compileSdk\s*=?\s*flutter\.compileSdkVersion','compileSdk = 36',t)
    t=re.sub(r'compileSdkVersion\s+flutter\.compileSdkVersion','compileSdkVersion 36',t)
    t=re.sub(r'compileSdk\s*=?\s*\d+','compileSdk = 36',t)
    open(f,'w').write(t)

# ---- v2: biometric permission, widget, notification capture ----
s = manifest.read_text()
if "USE_BIOMETRIC" not in s:
    s = re.sub(r"(<manifest[\s\S]*?>\n)", lambda m: m.group(1)+'    <uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n    <uses-permission android:name="android.permission.USE_FINGERPRINT"/>\n', s, count=1)
if "KharchaNotificationListener" not in s:
    s = s.replace("    </application>", """        <service android:name=".KharchaNotificationListener"
            android:label="KharchaBook UPI capture"
            android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE"
            android:exported="true">
            <intent-filter>
                <action android:name="android.service.notification.NotificationListenerService" />
            </intent-filter>
        </service>
        <receiver android:name=".KharchaWidgetProvider" android:exported="true">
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
    # Notification listener: allowlist payment apps, queue raw text locally
    (folder / "KharchaNotificationListener.kt").write_text(f'''package {pkg}
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.content.Context

class KharchaNotificationListener : NotificationListenerService() {{
    private val allowed = setOf(
        "com.google.android.apps.nbu.paisa.user", // Google Pay
        "com.phonepe.app", "com.paytm.business", "net.one97.paytm",
        "in.org.npci.upiapp", "com.bhimupi")
    override fun onNotificationPosted(sbn: StatusBarNotification) {{
        if (sbn.packageName !in allowed) return
        val extras = sbn.notification.extras
        val title = extras.getString("android.title") ?: ""
        val text = extras.getCharSequence("android.text")?.toString() ?: ""
        val big = extras.getCharSequence("android.bigText")?.toString() ?: ""
        val raw = "$title $text $big".trim()
        if (raw.isEmpty()) return
        val prefs = getSharedPreferences("kharcha_capture", Context.MODE_PRIVATE)
        val existing = prefs.getStringSet("queue", emptySet())!!.toMutableSet()
        existing.add(raw)
        prefs.edit().putStringSet("queue", existing).apply()
    }}
}}
''')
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
    # Patch MainActivity: FragmentActivity (local_auth) + capture channel
    code = act.read_text()
    if "kharchabook/capture" not in code:
        code = code.replace("FlutterActivity", "FlutterFragmentActivity")
        code = code.replace("import io.flutter.embedding.android.FlutterFragmentActivity",
            "import io.flutter.embedding.android.FlutterFragmentActivity\n"
            "import io.flutter.embedding.engine.FlutterEngine\n"
            "import io.flutter.plugin.common.MethodChannel\n"
            "import android.content.Intent\n"
            "import android.provider.Settings\n"
            "import android.content.Context\n"
            "import androidx.core.app.NotificationManagerCompat")
        if "FlutterFragmentActivity" not in code:
            code = code.replace("class MainActivity",
                "import io.flutter.embedding.android.FlutterFragmentActivity\n"
                "import io.flutter.embedding.engine.FlutterEngine\n"
                "import io.flutter.plugin.common.MethodChannel\n"
                "import android.content.Intent\n"
                "import android.provider.Settings\n"
                "import android.content.Context\n"
                "import androidx.core.app.NotificationManagerCompat\n\n"
                "class MainActivity")
            code = code.replace(": FlutterActivity()", ": FlutterFragmentActivity()")
        code = code.rstrip()
        if code.endswith("}"):
            code = code[:code.rfind("}")] + '''
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kharchabook/capture")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openNotificationAccess" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(true)
                    }
                    "isAccessGranted" -> result.success(
                        NotificationManagerCompat.getEnabledListenerPackages(this)
                            .contains(packageName))
                    "drainCaptured" -> {
                        val prefs = getSharedPreferences("kharcha_capture", Context.MODE_PRIVATE)
                        val queue = prefs.getStringSet("queue", emptySet())!!.toList()
                        prefs.edit().remove("queue").apply()
                        result.success(queue)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
'''
        act.write_text(code)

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
