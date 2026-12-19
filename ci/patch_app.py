"""Apply app-level changes after `flutter create`:
- copy the launcher icons into the Android resource folders
- use FlutterFragmentActivity, which the local_auth plugin requires
"""
import glob
import re
import shutil

shutil.copytree("ci/icons", "android/app/src/main/res", dirs_exist_ok=True)
print("launcher icons copied")

sources = glob.glob("android/app/src/main/**/MainActivity.kt", recursive=True) + glob.glob(
    "android/app/src/main/**/MainActivity.java", recursive=True
)
for path in sources:
    with open(path, encoding="utf-8") as f:
        original = f.read()
    patched = original.replace(
        "io.flutter.embedding.android.FlutterActivity",
        "io.flutter.embedding.android.FlutterFragmentActivity",
    )
    patched = re.sub(r"\bFlutterActivity\(\)", "FlutterFragmentActivity()", patched)
    patched = re.sub(r"extends FlutterActivity\b", "extends FlutterFragmentActivity", patched)
    if patched != original:
        with open(path, "w", encoding="utf-8") as f:
            f.write(patched)
        print("patched", path)
