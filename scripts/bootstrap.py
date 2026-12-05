"""Generate the platform shells using the installed Flutter SDK; preserve app source."""
import pathlib, shutil, subprocess, tempfile, xml.etree.ElementTree as ET, plistlib
root=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as td:
    app=pathlib.Path(td)/"qr_anything"
    subprocess.run(["flutter.bat" if shutil.which("flutter.bat") else "flutter","create","--no-pub","--project-name","qr_anything","--org","com.qranywhere","--platforms","android,ios,windows",str(app)],check=True)
    for name in ("android","ios","windows"):
        if not (root/name).exists():
            shutil.copytree(app/name,root/name)
android=root/"android/app/src/main/AndroidManifest.xml"
ns="http://schemas.android.com/apk/res/android"
ET.register_namespace("android",ns)
tree=ET.parse(android); manifest=tree.getroot()
for p in list(manifest.findall("uses-permission")):
    if p.get("{"+ns+"}name") in ("android.permission.INTERNET","android.permission.RECORD_AUDIO"):manifest.remove(p)
if not any(p.get("{"+ns+"}name")=="android.permission.CAMERA" for p in manifest.findall("uses-permission")):
    ET.SubElement(manifest,"uses-permission",{"{"+ns+"}name":"android.permission.CAMERA"})
app=manifest.find("application")
app.set("{"+ns+"}label","QR Anything")
app.set("{"+ns+"}allowBackup","false")
tree.write(android,encoding="utf-8",xml_declaration=True)
ios=root/"ios/Runner/Info.plist"
with ios.open("rb") as f: data=plistlib.load(f)
data.update({"CFBundleDisplayName":"QR Anything","NSCameraUsageDescription":"Scan QR codes and barcodes on your device.","NSPhotoLibraryUsageDescription":"Select images to decode locally."})
with ios.open("wb") as f:plistlib.dump(data,f)
# Minimum SDK for secure storage and camera dependencies.
gradle=root/"android/app/build.gradle.kts"
if gradle.exists():
    s=gradle.read_text().replace("minSdk = flutter.minSdkVersion","minSdk = 24")
    gradle.write_text(s)
