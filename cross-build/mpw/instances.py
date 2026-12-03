"""Package configured module instances from one compiled Pascal implementation."""
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from resources import macbinary, read_fork

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / 'modules/resources/instances.json'
FINDER_NAME = re.compile(r'(?=.{1,31}$) ?[A-Za-z0-9][A-Za-z0-9 ()-]*')


def validate_info(info):
    # Preserved production XINF is serialized metadata, not the old SDK's
    # in-memory string[10] record. Text File ships with HIERSHOWTEXT (12).
    # Bound its Pascal string by the actual resource instead of truncating it.
    if len(info) < 36 or 25 + info[24] > len(info):
        raise ValueError('Invalid XINF 0 module information')


def validate_name(name):
    # Module Prefs really has one leading space in the production archive.
    if not FINDER_NAME.fullmatch(name):
        raise ValueError(f'Invalid classic filename {name!r}')


def specifications(unit, name, out):
    validate_name(name)
    result = [{'name': name, 'artifact': out / (unit + '.bin'), 'template': None}]
    manifest = json.loads(MANIFEST.read_text('utf8')) if MANIFEST.exists() else {}
    config = manifest.get(unit, {})
    source = (ROOT / 'modules/ported' / (unit + '.p')).read_text('utf-8-sig')
    version = re.search(r'^\{PA host: ([^}\r\n]+)\}$', source, re.M)
    version = version[1] if version else 'v0.9b9'
    aliases = config.get('instances', []) if config.get('host') == version else []
    for index, instance in enumerate(aliases, 1):
        validate_name(instance['name'])
        resource_root = (ROOT / 'modules/resources').resolve()
        template = (resource_root / instance['resources']).resolve()
        if not template.is_relative_to(resource_root) or not template.is_file():
            raise ValueError(f'Invalid instance resource template: {template}')
        if instance['name'] in [item['name'] for item in result]:
            raise ValueError(f'Duplicate instance name: {instance["name"]}')
        result.append({'name': instance['name'], 'template': template,
                       'artifact': out / f'{unit}.instance-{index}.bin'})
    return result


def passive_resources(path):
    try:
        resources = read_fork(path.read_bytes())
    except (ValueError, OSError) as error:
        raise ValueError(f'Cannot read resource template {path}: {error}') from error
    if any(kind == b'XTRN' for kind, _ in resources):
        raise ValueError(f'{path.name} contains original executable XTRN resources')
    if (b'XINF', 0) not in resources:
        raise ValueError(f'{path.name} lacks module metadata XINF 0')
    return resources


def package_instances(unit, name, out, compiled_resources):
    """Reuse compiled code; preserve each instance's own configuration resources."""
    code = compiled_resources[b'XTRN', 42]
    if any(kind == b'XTRN' and number != 42 for kind, number in compiled_resources):
        raise ValueError('Compiled module unexpectedly contains an archived helper segment')
    for instance in specifications(unit, name, out):
        resources = (passive_resources(instance['template'])
                     if instance['template'] else dict(compiled_resources))
        resources[b'XTRN', 42] = code
        target = instance['artifact']
        temporary = target.with_suffix(target.suffix + '.partial')
        temporary.write_bytes(macbinary(instance['name'], resources))
        temporary.replace(target)


def catalog(host_version):
    # Import lazily: build also uses the packaging functions in this module.
    from build import companion, info_for
    output, names, keywords = [], set(), set()
    for path in sorted((ROOT / 'modules/ported').glob('*.p')):
        source = path.read_text('utf-8-sig')
        version = re.search(r'^\{PA host: ([^}\r\n]+)\}$', source, re.M)
        if (version[1] if version else 'v0.9b9') != host_version:
            continue
        unit = path.stem
        annotation = re.search(r'^\{PA filename: (.+)\}$', source, re.M)
        name = annotation[1] if annotation else unit
        resource = ROOT / 'modules/resources' / (unit + '.rsrc')
        metadata = ROOT / 'modules/resources' / (unit + '.xinf')
        inputs = [path, *([resource] if resource.is_file() else []),
                  *([metadata] if metadata.is_file() else [])]
        project = companion(unit)
        if project:
            inputs.append(project)
        specs = specifications(unit, name, ROOT / 'cross-build/out' / unit.lower())
        inputs += [item['template'] for item in specs if item['template']]
        if MANIFEST.exists():
            inputs.append(MANIFEST)
        for spec in specs:
            template = spec['template'] or (resource if resource.is_file() else None)
            info = passive_resources(template)[b'XINF', 0].data if template else info_for(unit, source)
            validate_info(info)
            keyword = info[25:25 + info[24]].decode('ascii')
            if spec['name'].casefold() in names or (keyword and keyword.casefold() in keywords):
                raise ValueError(f'Duplicate module name or keyword: {spec["name"]} / {keyword}')
            names.add(spec['name'].casefold())
            if keyword:
                keywords.add(keyword.casefold())
            output.append({'unit': unit, 'name': spec['name'], 'buildName': name,
                           'inputs': [str(p) for p in inputs],
                           'artifact': str(spec['artifact'].relative_to(ROOT))})
    return output


if __name__ == '__main__':
    import argparse
    parser = argparse.ArgumentParser()
    parser.add_argument('--host', required=True)
    args = parser.parse_args()
    print(json.dumps(catalog(args.host)))
