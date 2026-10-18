#!/usr/bin/env python3
"""Check every shipped French entry for broken markup and stale parameters."""

from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]


def read_entries(path):
    entries = {}
    section = ""
    for number, line in enumerate(path.read_text().splitlines(), 1):
        if not line or line.startswith(("#", ";")):
            continue
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
            continue
        key, separator, value = line.partition("=")
        if not separator:
            raise ValueError(f"{path}:{number}: invalid entry")
        identity = section, key
        if identity in entries:
            raise ValueError(f"{path}:{number}: duplicate {section}.{key}")
        entries[identity] = number, value
    return entries


def check_value(value):
    errors = []
    stack = []
    for token in re.finditer(r"\[([^\[\]]*)\]", value):
        tag = token[1]
        if tag.startswith(("font=", "color=")):
            name, argument = tag.split("=", 1)
            if not argument:
                errors.append(f"empty {name}")
            if name == "color" and argument.startswith("#") and not re.fullmatch(
                    r"#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})", argument):
                errors.append(f"invalid color {argument}")
            stack.append(name)
        elif tag in ("/font", "/color", ".font", ".color"):
            if not stack or stack.pop() != tag[1:]:
                errors.append(f"unexpected [{tag}]")
    if stack:
        errors.append(f"unclosed tags: {', '.join(stack)}")
    remainder = re.sub(r"\[[^\[\]]*\]", "", value)
    if "[" in remainder or "]" in remainder:
        errors.append("unmatched square bracket")
    return errors


def main():
    english = {}
    for path in sorted((ROOT / "modfiles/locale/en").glob("*.cfg")):
        english.update(read_entries(path))
    french = {}
    paths = sorted((ROOT / "locale/fr").glob("*.cfg")) + sorted(
        (ROOT / "modfiles/locale/fr").glob("*.cfg"))
    errors = []
    for path in paths:
        for key, (number, value) in read_entries(path).items():
            issues = check_value(value)
            if key in french:
                issues.append("duplicate key across French files")
            french[key] = value
            if key in english:
                expected = set(re.findall(r"__(\d+)__", english[key][1]))
                actual = set(re.findall(r"__(\d+)__", value))
                if expected != actual:
                    issues.append(f"parameters: expected {sorted(expected)}, got {sorted(actual)}")
            errors.extend(f"- {path.relative_to(ROOT)}:{number}, `{'.'.join(key)}`: {issue}"
                          for issue in issues)
    for key in english.keys() - french.keys():
        errors.append(f"- Missing French translation `{'.'.join(key)}`")
    if not french.get(("fp", "add_module")):
        errors.append("- Missing French `fp.add_module` translation")
    print(f"Contrôle exhaustif : {len(french)} entrées françaises dans {len(paths)} fichiers.")
    if errors:
        print("\n" + "\n".join(errors))
        raise SystemExit(1)
    print("Balises, crochets, paramètres et unicité des clés : conformes.")


if __name__ == "__main__":
    main()
