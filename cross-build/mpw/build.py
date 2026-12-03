"""Build and package a Public Address Pascal module with the Windows MPW runner."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
from resources import Resource, apple_double_fork, macbinary, read_fork
from segment import standalone
from instances import validate_name, passive_resources, package_instances

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ROOT / "modules/ported"
ORIGINAL = ROOT / "modules/original"
PASCAL_NAME = re.compile(r"[A-Za-z][A-Za-z0-9]{0,26}")
FINDER_NAME = re.compile(r"[A-Za-z0-9][A-Za-z0-9 ()-]{0,30}")


def companion(unit):
    suffix = ".\u03c0.rsrc.rsrc"
    matches = [p for p in ORIGINAL.glob("*" + suffix)
               if re.sub(r"[^a-z0-9]", "", p.name[:-len(suffix)].lower()) == unit.lower()]
    if len(matches) > 1:
        raise ValueError(f"Ambiguous archived project for {unit}")
    return matches[0] if matches else None


def info_for(unit, source):
    explicit = ROOT / "modules/resources" / (unit + ".xinf")
    if explicit.exists():
        return explicit.read_bytes()
    if companion(unit):
        raise ValueError(f"Missing recovered module metadata: modules/resources/{unit}.xinf")
    keyword = re.search(r"^\{PA keyword: ([A-Za-z0-9?]{1,10})\}$", source, re.M)
    value = (keyword[1] if keyword else unit).upper().encode("ascii")
    if len(value) > 10:
        raise ValueError("Add a {PA keyword: SHORTNAME} line with a unique keyword of 1–10 characters")
    info = bytearray(36)
    info[:4] = b'XXXX'
    events = re.search(r'^\{PA events: ([^}\n]*)\}$', source, re.M)
    names = events[1].split(',') if events else ['XUserActive']
    header = (SOURCES / 'BBSHeaders.pas').read_text(encoding='utf8')
    values = {k.lower(): int(v) for k, v in re.findall(r'^\s*(X\w+)\s*=\s*(\d+);', header, re.M)}
    for name in names:
        event = values.get(name.strip().lower(), 0)
        if not 1 <= event <= 32:
            raise ValueError(f"Unknown BBS event {name.strip()!r}")
        byte, bit = divmod(event - 1, 8)
        info[18 + byte] |= 1 << bit
    info[24] = len(value)
    info[25:25 + len(value)] = value
    return bytes(info)


def run_tool(toolchain, work, command, sources=None):
    result = subprocess.run([str(toolchain / 'mps.exe'), '-c', command], cwd=work,
                            env={**os.environ, 'MPW': str(toolchain / 'mpw')},
                            capture_output=True, encoding='utf8', errors='replace', timeout=180)
    log = result.stdout + result.stderr
    # ToolServer can return zero after a compiler or linker diagnostic.
    if result.returncode or any(line.startswith('###') for line in log.splitlines()):
        if sources:
            messages = []
            for line in log.splitlines():
                if line.startswith('###'):
                    messages.append(line[3:].strip())
                    continue
                location = re.search(r'File "([^"]+)";\s*Line (\d+)', line, re.I)
                if location and messages:
                    filename = location[1].split(':')[-1].lower()
                    path = sources.get(filename)
                    if path:
                        for message in messages:
                            print(f"{path}({location[2]}): error: {message}", file=sys.stderr)
                    messages.clear()
        raise RuntimeError(command + '\n' + log)
    return log


def build(unit, name, out, toolchain):
    if not PASCAL_NAME.fullmatch(unit):
        raise ValueError(f"Invalid module source name {unit!r}")
    path = SOURCES / (unit + ".p")
    source = path.read_text(encoding='utf-8-sig')
    annotation = re.search(r'^\{PA filename: (.+)\}$', source, re.M)
    name = name or (annotation[1] if annotation else unit)
    validate_name(name)
    project = companion(unit)
    template = ROOT / "modules/resources" / (unit + ".rsrc")
    if template.is_file():
        resources = passive_resources(template)
    else:
        resources = read_fork(apple_double_fork(project.read_bytes())) if project else {}
    key = (b'XINF', 0)
    previous = resources.get(key)
    info = previous.data if template.is_file() and previous else info_for(unit, source)
    from instances import validate_info
    validate_info(info)
    resources[key] = Resource(*key, info, previous.name if previous else None,
                              previous.attributes if previous else 0)
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out, prefix='mpw-') as temp:
        work = Path(temp)
        # MPW reads UTF-8 through MPS's MacRoman text translation. Reject
        # characters the target cannot represent before starting ToolServer.
        helpers = []
        sources = {}
        for include in SOURCES.glob("*.inc"):
            shutil.copyfile(include, work / include.name)
            sources[include.name.lower()] = include.resolve()
        for src in [path, *sorted(SOURCES.glob("*.pas"))]:
            text = src.read_text(encoding='utf-8-sig')
            text.encode('mac_roman')
            target = "Module.p" if src == path else src.stem + ".p"
            if target.lower() in sources or (src != path and src.stem.lower() == "entry"):
                raise ValueError(f"Shared unit conflicts with generated build files: {src.name}")
            sources[target.lower()] = src.resolve()
            (work / target).write_text(text, encoding='utf8')
            if src != path and src.stem not in ('BBSHeaders', 'ClassicSDK'):
                if not PASCAL_NAME.fullmatch(src.stem):
                    raise ValueError(f"Invalid shared unit name {src.stem}")
                helpers.append(src.stem)
        shutil.copyfile(Path(__file__).with_name('Entry.a'), work/'Entry.a')
        run_tool(toolchain, work, 'Asm Entry.a -o Entry.o')
        for stem in [*helpers, 'Module']:
            # The far code model also relocates procedure variables used by
            # deferred Toolbox callbacks, such as LoginChain's List Manager hook.
            run_tool(toolchain, work, f'Pascal -noload -model far -mbg off -r -i "{{PInterfaces}}" {stem}.p -o {stem}.o', sources)
            if not (work/(stem+'.o')).is_file():
                raise RuntimeError(f"Pascal produced no object for {stem}")
        objects = ' '.join(stem + '.o' for stem in ['Entry', 'Module', *helpers])
        link = run_tool(toolchain, work, 'Link -w -model far -br 020 -m PAENTRY -l '
                        '-sg Main=PASLIB,SANELIB,SANELib ' + objects + ' "{PLibraries}PasLib.o" '
                        '"{Libraries}Interface.o" "{PLibraries}SANELib.o" "{Libraries}MacRuntime.o" -o Linked')
        code = standalone((work/'Linked.rdump').read_text('utf8'), link)
        code_name = re.search(r'^\{PA code name: ([^}\n]+)\}$', source, re.M)
        resources[b'XTRN', 42] = Resource(b'XTRN', 42, code,
                                          code_name[1].encode('mac_roman') if code_name else None)
        (out/(unit+'.map')).write_text(link, encoding='utf8')
        package_instances(unit, name, out, resources)
    print(f"{name} built ({len(code)} code bytes, {len(resources)} resources)")


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('unit')
    parser.add_argument('--name')
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--toolchain', type=Path, required=True)
    args = parser.parse_args()
    try:
        build(args.unit, args.name, args.out.resolve(), args.toolchain.resolve())
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        parser.exit(1, f"{args.unit}: {error}\n")
