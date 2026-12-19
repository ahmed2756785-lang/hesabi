"""Apply app-level changes after `flutter create`:
- copy the launcher icons into the Android resource folders
- replace the generated MainActivity with ci/android/MainActivity.kt (SMS bridge)
"""
import glob
import shutil
import sys

shutil.copytree("ci/icons", "android/app/src/main/res", dirs_exist_ok=True)
print("launcher icons copied")

generated = glob.glob("android/app/src/main/**/MainActivity.kt", recursive=True)
if not generated:
    sys.exit("MainActivity.kt not found")
with open("ci/android/MainActivity.kt", encoding="utf-8") as f:
    source = f.read()
for path in generated:
    with open(path, "w", encoding="utf-8") as f:
        f.write(source)
    print("replaced", path)
