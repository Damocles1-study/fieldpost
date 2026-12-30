#!/usr/bin/env python3
"""Recover the 48 pairs of local images + original catalogue from a matching APK, offline HTML or Mac app.
Reads the bundle as files, or the HTML as bytes. Does not execute either edition.
"""
import zipfile, argparse, base64, hashlib, json, os, re, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT.parent / 'Assets'
INDEX = Path(__file__).with_name('assets.json')
CAT = 'Catalog.json'
ENTRY = re.compile(rb'<script type="application/octet-stream" id="([pa])-([a-zA-Z0-9_-]+)">')
HEADER = b'<script id="catalogue" type="application/json">'

def manifest():
    table = json.loads(INDEX.read_bytes())
    for name, (size, digest) in table.items():
        if name != CAT and not re.fullmatch(r'(Art|Preview)/[A-Za-z0-9_-]+\.webp', name):
            raise ValueError('Bad filename in manifest.')
        if size <= 0 or not re.fullmatch(r'[a-f0-9]{64}', digest):
            raise ValueError('Bad checksum in manifest.')
    if len(table) != 97 or CAT not in table:
        raise ValueError('Need the original assets.json.')
    return table

def tracks(path):
    if not path.is_file() or path.stat().st_size > 160 * 1024**2:
        raise ValueError('Select the offline .html that came with this release.')
    data = path.read_bytes()
    start = data.index(HEADER) + len(HEADER)
    rest = data.index(b'</script>', start)
    original = json.loads(data[start:rest])
    yield CAT, (json.dumps(original, ensure_ascii=False, separators=(',', ':')) + '\n').encode('utf8')
    for tag in ENTRY.finditer(data, rest):
        folder = 'Art/' if tag[1] == b'a' else 'Preview/'
        name = folder + tag[2].decode('ascii') + '.webp'
        end = data.index(b'</script>', tag.end())
        yield name, base64.b64decode(data[tag.end():end], validate=True)

def package(path, table):
    with zipfile.ZipFile(path, 'r') as z:
        for name, (length, _) in table.items():
            entry = z.getinfo('assets/' + name)
            if entry.file_size != length:
                raise ValueError('Wrong size: ' + name)
            yield name, z.read(entry)

def original(folder, table):
    for name in table:
        yield name, (folder / name).read_bytes()

def edition(explicit):
    if explicit:
        return explicit.expanduser().absolute()
    for folder in dict.fromkeys([ROOT.parent, ROOT, Path.cwd()]):
        for name in ('寄景.apk', 'Fieldpost.apk', '寄景.html', '寄景.app', 'Fieldpost.app'):
            p = folder / name
            if p.exists():
                return p
    raise FileNotFoundError('Place 寄景.apk beside the unpacked source or supply a path.')

def check_entry(name, data, table):
    if name not in table or [len(data), hashlib.sha256(data).hexdigest()] != table[name]:
        raise ValueError('Does not match this edition: ' + name)

def restore(path, table):
    if DEST.is_symlink() or any((DEST / k).is_symlink() for k in ('Art', 'Preview')):
        raise ValueError('Asset destination cannot be a link.')
    if path.suffix == '.apk':
        stream = package(path, table)
    elif path.suffix == '.app':
        stream = original(path / 'Contents' / 'Resources', table)
    elif path.suffix == '.html':
        stream = tracks(path)
    else:
        raise ValueError('Supply a .apk, .app or .html file.')
    with tempfile.TemporaryDirectory(dir=ROOT, prefix='.proof-') as tmp:
        temp = Path(tmp)
        for folder in ('Art', 'Preview'):
            (temp / folder).mkdir()
        todo, seen = [], set()
        # Validate the complete source and any previously recovered assets before installing.
        for name, data in stream:
            check_entry(name, data, table)
            if name in seen:
                raise ValueError('Duplicate entry: ' + name)
            seen.add(name)
            final = DEST / name
            if final.is_symlink():
                raise FileExistsError(final)
            if final.exists():
                if final.read_bytes() != data:
                    raise FileExistsError('Keeping your edited copy: ' + str(final))
            else:
                (temp / name).write_bytes(data)
                todo.append(name)
        if seen != table.keys():
            raise ValueError('Missing resources: ' + ', '.join(sorted(table.keys() - seen)))
        for name in todo:
            final = DEST / name
            final.parent.mkdir(parents=True, exist_ok=True)
            # Same filesystem. Atomic no-clobber even if a second copy of this tool ran.
            os.link(temp / name, final)
        print(path.name, '·', len(todo), 'installed,', len(seen) - len(todo), 'unchanged.')

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('edition', type=Path, nargs='?', help='Path to 寄景.apk, 寄景.html or 寄景.app')
    parser.add_argument('--verify', action='store_true', help='Only inspect already recovered files.')
    args = parser.parse_args()
    table = manifest()
    if not args.verify:
        restore(edition(args.edition), table)
    for name, data in original(DEST, table):
        check_entry(name, data, table)
    print('97/97 files match the original SHA-256 values.')

if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, zipfile.BadZipFile) as exc:
        sys.exit(str(exc))
