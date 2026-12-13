"""Baixa e extrai uma imagem pública do Docker Hub (linux/amd64) sem precisar do Docker.
Uso: python3 -I scripts/pull_image.py library/swift 6.2-noble /tmp/drivelab-swift"""
import json, os, sys, tarfile, time, urllib.error, urllib.request

repo, tag, out = sys.argv[1], sys.argv[2], sys.argv[3]
token = json.load(urllib.request.urlopen(
    f"https://auth.docker.io/token?service=registry.docker.io&scope=repository:{repo}:pull"))["token"]


def get(path, accept):
    request = urllib.request.Request(f"https://registry-1.docker.io/v2/{repo}/{path}",
                                     headers={"Authorization": f"Bearer {token}", "Accept": accept})
    for attempt in range(10):
        try:
            return urllib.request.urlopen(request)
        except urllib.error.HTTPError as error:
            if error.code != 429:
                raise
            time.sleep(10 * (attempt + 1))
    raise SystemExit("Docker Hub continua limitando (HTTP 429). Tente mais tarde.")


index = json.load(get(f"manifests/{tag}", "application/vnd.oci.image.index.v1+json,"
                                          "application/vnd.docker.distribution.manifest.list.v2+json"))
manifest = index
if "manifests" in index:
    digest = next(m["digest"] for m in index["manifests"]
                  if m.get("platform", {}).get("architecture") == "amd64" and m["platform"].get("os") == "linux")
    manifest = json.load(get(f"manifests/{digest}", "application/vnd.oci.image.manifest.v1+json,"
                                                    "application/vnd.docker.distribution.manifest.v2+json"))
os.makedirs(out, exist_ok=True)
for layer in manifest["layers"]:
    print("camada", layer["digest"][:19], layer["size"] // 1048576, "MB", flush=True)
    with get(f"blobs/{layer['digest']}", "*/*") as stream, tarfile.open(fileobj=stream, mode="r|*") as archive:
        for member in archive:
            if os.path.basename(member.name).startswith(".wh."):
                continue
            try:
                archive.extract(member, out, filter="tar")
            except Exception:
                pass  # links especiais que o filtro recusa não afetam o compilador
print("pronto")
