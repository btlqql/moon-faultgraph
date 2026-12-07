"""Validate Open-PSA MEF with the frozen upstream schema and Jing."""

import argparse
from hashlib import sha256
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from tempfile import NamedTemporaryFile, TemporaryDirectory
from urllib.request import Request, urlopen
from xml.parsers import expat
from zipfile import ZipFile


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_CACHE = ROOT / "_build" / "mef-standard"
SCHEMA_COMMIT = "703be9127ef79fb91779cb4517aff2240995e2c4"
SCHEMA_VERSION = "2.0.d-120-g703be91"
SCHEMA_URL = f"https://codeload.github.com/open-psa/mef/zip/{SCHEMA_COMMIT}"
SCHEMA_SHA = "f7fcbf84777870e94dfbf3cefffb679df8715a70ab2772b14cda8cdafc2e47d5"
JING_VERSION = "20241231"
JING_PATH = f"org/relaxng/jing/{JING_VERSION}/jing-{JING_VERSION}.jar"
JING_SHA = "ea5e9026244d977e607d8b52212d6871498ece51939f9c49d0e7a77aad91133a"
XML_LIMIT = 16_000_000


def verified_asset(cache, name, urls, digest, max_bytes):
    """Return the pinned archive contents, validating even an existing cache."""
    path = cache / name
    if path.is_file() and path.stat().st_size <= max_bytes:
        data = path.read_bytes()
        if sha256(data).hexdigest() == digest:
            return data
    errors = []
    for url in urls:
        try:
            data = download_asset(url, max_bytes)
            if len(data) > max_bytes or sha256(data).hexdigest() != digest:
                raise ValueError("download does not match the pinned SHA-256")
        except (OSError, ValueError) as error:
            errors.append(f"{url}: {error}")
            continue
        with NamedTemporaryFile(dir=cache, delete=False) as temporary:
            temporary.write(data)
        try:
            os.replace(temporary.name, path)
        finally:
            Path(temporary.name).unlink(missing_ok=True)
        return data
    raise ValueError("could not obtain the pinned dependency: " + "; ".join(errors))


def download_asset(url, max_bytes):
    request = Request(url, headers={"User-Agent": "MoonFaultGraph MEF validation"})
    try:
        with urlopen(request, timeout=12) as response:
            return response.read(max_bytes + 1)
    except OSError as primary:
        # curl can negotiate TLS on hosts where Python's TLS route is interrupted.
        try:
            result = subprocess.run(
                ["curl", "-fsSL", "--max-time", "20", "--max-filesize", str(max_bytes), url],
                capture_output=True, timeout=25,
            )
        except (OSError, subprocess.SubprocessError):
            raise primary
        if result.returncode:
            raise primary
        return result.stdout


def input_snapshot(source):
    """Copy the bytes Jing and MoonBit will both see, rejecting DTDs up front."""
    with source.open("rb") as file:
        data = file.read(XML_LIMIT + 1)
    if len(data) > XML_LIMIT:
        raise ValueError(f"{source}: XML is larger than {XML_LIMIT} bytes")

    def reject_doctype(*_args):
        raise ValueError(f"{source}: XML document type declarations are outside the input contract")

    parser = expat.ParserCreate()
    parser.StartDoctypeDeclHandler = reject_doctype
    try:
        parser.Parse(data, True)
    except expat.ExpatError as error:
        raise ValueError(f"{source}: {error}") from error
    return data


def validation(workspace, cache, inputs):
    """Validate `(original_path, snapshot_path)` pairs against upstream mef.rnc."""
    schema_archive = verified_asset(
        cache, f"open-psa-mef-{SCHEMA_COMMIT}.zip", [SCHEMA_URL], SCHEMA_SHA, 8_000_000,
    )
    jar = verified_asset(
        cache, f"jing-{JING_VERSION}.jar",
        [f"https://repo.maven.apache.org/maven2/{JING_PATH}",
         f"https://maven.aliyun.com/repository/central/{JING_PATH}"],
        JING_SHA, 2_000_000,
    )
    schema = workspace / "schema"
    schema.mkdir()
    prefix = f"mef-{SCHEMA_COMMIT}/mef/schema/"
    with ZipFile(io.BytesIO(schema_archive)) as archive:
        for member in archive.namelist():
            if not member.startswith(prefix):
                continue
            name = member.removeprefix(prefix)
            if re.fullmatch(r"[a-z_]+\.rnc", name):
                (schema / name).write_bytes(archive.read(member))
    jing_path = workspace / "jing.jar"
    jing_path.write_bytes(jar)
    command = ["java", f"-Djava.io.tmpdir={workspace}", "-jar", str(jing_path), "-c", str(schema / "mef.rnc")]
    results = []
    for original, snapshot in inputs:
        result = subprocess.run(
            [*command, str(snapshot)], capture_output=True, timeout=30,
            encoding="utf-8", errors="replace",
        )
        message = (result.stdout + result.stderr).strip().replace(str(snapshot), str(original))
        results.append({
            "path": str(original),
            "sha256": sha256(snapshot.read_bytes()).hexdigest(),
            "valid": result.returncode == 0,
            "diagnostics": message,
        })
    return {
        "standard": "Open-PSA MEF",
        "version": SCHEMA_VERSION,
        "schema_commit": SCHEMA_COMMIT,
        "schema": "mef/schema/mef.rnc",
        "schema_archive_sha256": SCHEMA_SHA,
        "jing_version": JING_VERSION,
        "valid": all(item["valid"] for item in results),
        "documents": results,
    }


def validate_documents(sources, cache):
    cache = cache.resolve()
    cache.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="verify-", dir=cache) as directory:
        workspace = Path(directory)
        return validation(workspace, cache, snapshot_inputs(workspace, sources))


def snapshot_inputs(workspace, sources):
    inputs = []
    for index, source in enumerate(sources):
        snapshot = workspace / f"input-{index}.xml"
        snapshot.write_bytes(input_snapshot(source))
        inputs.append((source, snapshot))
    return inputs


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("documents", type=Path, nargs="+")
    parser.add_argument("--cache-dir", type=Path, default=DEFAULT_CACHE)
    args = parser.parse_args()
    try:
        report = validate_documents(args.documents, args.cache_dir)
    except (OSError, ValueError, subprocess.SubprocessError) as error:
        print(json.dumps({"valid": False, "diagnostics": str(error)}, ensure_ascii=True))
        return 1
    print(json.dumps(report, indent=2, ensure_ascii=True))
    return 0 if report["valid"] else 1


if __name__ == "__main__":
    sys.exit(main())
