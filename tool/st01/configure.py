"""Add the isolated Godot host to Flutter's generated Android project."""
from pathlib import Path

app = Path("android/app")
manifest = app / "src/main/AndroidManifest.xml"
xml = manifest.read_text()
if 'android:name=".BattleActivity"' not in xml:
    if 'android:name=".MainActivity"' not in xml or "</application>" not in xml:
        raise ValueError("Unexpected Flutter Android manifest")
    xml = xml.replace('android:name=".MainActivity"', 'android:name=".LevelActivity"')
    manifest.write_text(xml.replace("</application>", '''    <activity
            android:name=".BattleActivity"
            android:exported="false"
            android:process=":st01"
            android:screenOrientation="sensorLandscape"
            android:configChanges="orientation|keyboardHidden|screenSize|smallestScreenSize|screenLayout|density|uiMode|keyboard|navigation|locale|layoutDirection|fontScale"
            android:theme="@android:style/Theme.Material.NoActionBar.Fullscreen" />
    </application>'''))

gradle = app / "build.gradle.kts"
source = gradle.read_text()
if "// ST01 host" not in source:
    gradle.write_text(source + '''
// ST01 host
android {
    buildTypes.getByName("release").proguardFiles("godot.pro")
}
dependencies {
    implementation("org.godotengine:godot:4.5.1.stable")
    implementation("androidx.fragment:fragment:1.8.6")
}
''')
