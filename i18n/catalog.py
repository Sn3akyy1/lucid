#!/usr/bin/env python3
"""Read, import and export Lucid translation catalogs without trusting their shape."""
import argparse
import json
from pathlib import Path
import re
import shutil

MARK = re.compile(r"%[1-9]")


class CatalogError(ValueError):
    def __init__(self, code):
        self.code = code
        super().__init__(code)


def language_code(code):
    if code.lower() == "en" or not re.fullmatch(r"[A-Za-z0-9]+(?:[_-][A-Za-z0-9]+)*", code):
        raise CatalogError("code")
    return code


def load_catalog(path):
    try:
        data = json.loads(Path(path).read_text(encoding="utf-8"))
    except (ValueError, UnicodeError) as exc:
        raise CatalogError("invalid") from exc
    if not isinstance(data, dict) or not isinstance(data.get("_meta"), dict):
        raise CatalogError("invalid")
    meta = data["_meta"]
    if not isinstance(meta.get("name"), str) or not meta["name"].strip():
        raise CatalogError("name")
    if "locale" in meta and not isinstance(meta["locale"], str):
        raise CatalogError("invalid")
    for key, value in data.items():
        if key == "_meta":
            continue
        if isinstance(value, dict):
            if not {"one", "other"}.issubset(value):
                raise CatalogError("invalid")
            values = value.values()
        elif isinstance(value, str):
            values = [value]
        else:
            raise CatalogError("invalid")
        marks = set(MARK.findall(key.split("|", 1)[-1]))
        for text in values:
            if not isinstance(text, str):
                raise CatalogError("invalid")
            if text and set(MARK.findall(text)) != marks:
                raise CatalogError("placeholders")
    return data


def scan_catalogs(directories):
    found = {}
    for index, directory in enumerate(directories):
        for path in sorted(Path(directory).glob("*.json")):
            try:
                code = language_code(path.stem)
                meta = load_catalog(path)["_meta"]
            except (CatalogError, OSError):
                # A broken user override must not hide the valid shipped catalog.
                continue
            found[code] = dict(code=code, name=meta["name"], locale=meta.get("locale", code),
                               path=str(path), user=index > 0)
    return sorted(found.values(), key=lambda value: value["code"])


def import_catalog(source, directory):
    source, directory = Path(source).expanduser(), Path(directory)
    code = language_code(source.stem)
    data = load_catalog(source)
    directory.mkdir(parents=True, exist_ok=True)
    target = directory / (code + ".json")
    if source.resolve() != target.resolve():
        temporary = target.with_suffix(".import-tmp")
        shutil.copyfile(source, temporary)
        temporary.replace(target)
    return data["_meta"]["name"]


def export_catalog(shipped, user, code, directory):
    template = code == "template"
    if not template:
        language_code(code)
    name = "es" if template else code
    path = Path(user) / (name + ".json")
    if template or not path.is_file():
        path = Path(shipped) / (name + ".json")
    data = load_catalog(path)
    if template:
        data = {"_meta": {"name": "", "locale": ""}, **{
            key: {form: "" for form in value} if isinstance(value, dict) else ""
            for key, value in data.items() if key != "_meta"}}
    target = Path(directory) / ("lucid-" + code + ".json")
    target.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return str(target)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=("scan", "import", "export"))
    parser.add_argument("paths", nargs="+")
    args = parser.parse_args()
    if args.operation == "scan":
        print(json.dumps(scan_catalogs(args.paths), ensure_ascii=False))
        return
    try:
        result = import_catalog(*args.paths) if args.operation == "import" else export_catalog(*args.paths)
        print(json.dumps(dict(ok=True, value=result), ensure_ascii=False))
    except (CatalogError, OSError) as exc:
        print(json.dumps(dict(ok=False, error=exc.code if isinstance(exc, CatalogError) else "io")))


if __name__ == "__main__":
    main()
