"""Patch Flutter plugin Gradle files in the pub cache so they build on current Android tooling:
- replace the retired jcenter() repository with mavenCentral()
- add a namespace when the plugin does not declare one
- align Java and Kotlin JVM targets to 17
"""
import glob
import os
import re

root = os.path.join(os.environ["PUB_CACHE"], "hosted")
for gradle in glob.glob(os.path.join(root, "*", "*", "android", "build.gradle")):
    with open(gradle, encoding="utf-8") as f:
        s = f.read()
    original = s

    s = s.replace("jcenter()", "mavenCentral()")

    if not re.search(r"^\s*namespace\s", s, re.M):
        manifest = os.path.join(os.path.dirname(gradle), "src", "main", "AndroidManifest.xml")
        pkg = "com.example.plugin"
        if os.path.exists(manifest):
            with open(manifest, encoding="utf-8") as f:
                m = re.search(r'package="([^"]+)"', f.read())
            if m:
                pkg = m.group(1)
        s = re.sub(r"(android\s*\{)", lambda m: m.group(1) + '\n    namespace "%s"' % pkg, s, count=1)

    if "JavaVersion.VERSION_17" not in s:
        compile_opts = (
            "\n    compileOptions {\n"
            "        sourceCompatibility JavaVersion.VERSION_17\n"
            "        targetCompatibility JavaVersion.VERSION_17\n"
            "    }"
        )
        s = re.sub(r"(android\s*\{)", lambda m: m.group(1) + compile_opts, s, count=1)

    # Newer AndroidX libraries require compileSdk 34+.
    if re.search(r"compileSdk", s):
        s = re.sub(r"compileSdk[^\n]*", "compileSdk 36", s)
    else:
        s = re.sub(r"(android\s*\{)", lambda m: m.group(1) + "\n    compileSdk 36", s, count=1)

    def _target(m):
        # Keep the same style the plugin already uses: quoted string or JvmTarget enum.
        if m.group(1).lstrip().startswith(("'", '"')):
            return 'jvmTarget = "17"'
        return "jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17"

    s = re.sub(r"jvmTarget\s*=\s*([^\n}]*)", _target, s)

    if s != original:
        with open(gradle, "w", encoding="utf-8") as f:
            f.write(s)
        print("patched", gradle)
