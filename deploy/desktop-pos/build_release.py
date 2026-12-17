import argparse, hashlib, json, pathlib, zipfile

parser = argparse.ArgumentParser()
parser.add_argument("--release-dir", required=True)
parser.add_argument("--output", required=True)
parser.add_argument("--version", required=True)
args = parser.parse_args()
source = pathlib.Path(args.release_dir).resolve()
output = pathlib.Path(args.output).resolve()
output.mkdir(parents=True, exist_ok=True)
if not (source / "magique_pos.exe").is_file():
    raise SystemExit("Windows POS executable is missing")
temporary = output / "bundle.tmp"
with zipfile.ZipFile(temporary, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
    for file in sorted(source.rglob("*")):
        if file.is_file() and file.suffix.lower() != ".pdb":
            archive.write(file, file.relative_to(source).as_posix())
with temporary.open("rb") as stream:
    digest = hashlib.file_digest(stream, "sha256").hexdigest()
bundle = output / (digest + ".zip")
temporary.rename(bundle)
manifest = json.dumps({"version": args.version, "sha256": digest}, separators=(",", ":"))
(output / "manifest.json").write_text(manifest, encoding="utf-8")
here = pathlib.Path(__file__).resolve().parent
with zipfile.ZipFile(output / "starter.zip", "w", zipfile.ZIP_DEFLATED) as starter:
    starter.write(here / "launcher.ps1", "launcher.ps1")
    starter.write(here / "Magique Bar.cmd", "Magique Bar.cmd")
    starter.writestr("seed/manifest.json", manifest)
    starter.write(bundle, "seed/" + bundle.name, compress_type=zipfile.ZIP_STORED)
