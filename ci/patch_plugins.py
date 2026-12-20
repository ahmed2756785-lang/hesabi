"""Patch Flutter plugin Gradle files in the pub cache so they build on current Android tooling:
- replace the retired jcenter() repository with mavenCentral()
- add a namespace when the plugin does not declare one
- set Java source/target compatibility to 17 everywhere
- set the Kotlin JVM target to 17: the string "17" inside kotlinOptions,
  the JvmTarget enum inside compilerOptions
- raise compileSdk to 36
"""
import glob
import os
import re

JAVA = "JavaVersion.VERSION_17"


def patch(s):
    s = s.replace("jcenter()", "mavenCentral()")

    if not re.search(r"^\s*namespace\s", s, re.M):
        pkg = "com.example.plugin"
        m = re.search(r'package="([^"]+)"', s)
        if m:
            pkg = m.group(1)
        s = re.sub(r"(android\s*\{)", lambda m: m.group(1) + '\n    namespace "%s"' % pkg, s, count=1)

    s = re.sub(
        r"((?:source|target)Compatibility)(\s*=?\s*)(JavaVersion\.VERSION_\w+|['\"][\d.]+['\"])",
        lambda m: m.group(1) + m.group(2) + JAVA,
        s,
    )
    if "sourceCompatibility" not in s:
        compile_opts = (
            "\n    compileOptions {\n"
            "        sourceCompatibility %s\n"
            "        targetCompatibility %s\n"
            "    }" % (JAVA, JAVA)
        )
        s = re.sub(r"(android\s*\{)", lambda m: m.group(1) + compile_opts, s, count=1)

    lines = s.split("\n")
    for i, line in enumerate(lines):
        if "jvmTarget" not in line:
            continue
        # The block that owns this line: look at everything before the assignment.
        head = "\n".join(lines[:i] + [line[: line.index("jvmTarget")]])
        in_compiler = head.rfind("compilerOptions") > head.rfind("kotlinOptions")
        value = (
            "jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17"
            if in_compiler
            else 'jvmTarget = "17"'
        )
        lines[i] = re.sub(r"jvmTarget\s*=[^}\n]*", value, line, count=1)
    s = "\n".join(lines)
    s = re.sub(r"(JvmTarget\.)JVM_(?!17\b)\w+", r"\1JVM_17", s)

    # Newer AndroidX libraries require compileSdk 34+.
    if re.search(r"compileSdk", s):
        s = re.sub(r"compileSdk[^\n]*", "compileSdk 36", s)
    else:
        s = re.sub(r"(android\s*\{)", lambda m: m.group(1) + "\n    compileSdk 36", s, count=1)
    return s


if __name__ == "__main__":
    root = os.path.join(os.environ["PUB_CACHE"], "hosted")
    for gradle in glob.glob(os.path.join(root, "*", "*", "android", "build.gradle")):
        with open(gradle, encoding="utf-8") as f:
            original = f.read()
        s = patch(original)
        if s != original:
            with open(gradle, "w", encoding="utf-8") as f:
                f.write(s)
            print("patched", gradle)
