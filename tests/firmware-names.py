"""tools/firmware-files.txt must have each firmware name of the device tree.

Usage: firmware-names.py LIST DTS
"""

import re
import sys
from pathlib import Path


def enabled_nodes(dts):
    """Yield the properties of each node that is not disabled."""
    stack = []
    for line in map(str.strip, dts.splitlines()):
        if line.endswith("{"):
            stack.append({})
        elif line == "};":
            properties = stack.pop()
            if properties.get("status", '"okay"') in ('"okay"', '"ok"'):
                yield properties
        elif "=" in line and stack:
            key, value = line.rstrip(";").split("=", 1)
            stack[-1][key.strip()] = value.strip()


def main():
    listed = {}
    for line in Path(sys.argv[1]).read_text().splitlines():
        if line and not line.startswith("#"):
            name, user = line.split(" | ")
            listed[name] = "device tree" in user
    wanted = set()
    for properties in enabled_nodes(Path(sys.argv[2]).read_text()):
        compatible = properties.get("compatible", "")
        for name in re.findall(r'"([^"]+)"', properties.get("firmware-name", "")):
            # btqca puts its own directory before the name.
            wanted.add(("qca/" if "wcn7850-bt" in compatible else "") + name)
        if "sm8550-sndcard" in compatible:
            model = properties["model"].strip('"')
            wanted.add(f"qcom/sm8550/{model}-tplg.bin")
    assert wanted, "this program does not understand the device tree"
    if wanted != {name for name, from_tree in listed.items() if from_tree}:
        sys.exit(f"the device tree wants {sorted(wanted)}")
    print(f"{len(wanted)} names of the device tree are in the list")


main()
