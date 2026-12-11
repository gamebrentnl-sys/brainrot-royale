"""Upload FBX models to Roblox as Model assets via Open Cloud (Assets API).

The API key is NOT read here: the cloud environment adds the x-api-key header for
apis.roblox.com itself (network secret). Locally you can set ROBLOX_API_KEY instead.

Usage: python upload_roblox.py <roblox_user_id> SideTower=../../assets/models/SideTower.fbx ...
Prints name=assetId lines for GameConfig.ImportedModels.AssetIds.
"""
import json, os, sys, time, uuid, urllib.request

API = "https://apis.roblox.com/assets/v1"


def call(method, url, body=None, headers=None):
    req = urllib.request.Request(url, data=body, method=method, headers=headers or {})
    key = os.environ.get("ROBLOX_API_KEY")
    if key:
        req.add_header("x-api-key", key)
    with urllib.request.urlopen(req) as r:
        return json.loads(r.read() or b"{}")


def upload(user_id, name, path):
    meta = {
        "assetType": "Model",
        "displayName": name,
        "description": "Brainrot Royale 3D model",
        "creationContext": {"creator": {"userId": str(user_id)}},
    }
    boundary = uuid.uuid4().hex
    with open(path, "rb") as f:
        data = f.read()
    body = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\nContent-Type: application/json\r\n\r\n".encode()
        + json.dumps(meta).encode()
        + f"\r\n--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{os.path.basename(path)}\"\r\nContent-Type: model/fbx\r\n\r\n".encode()
        + data
        + f"\r\n--{boundary}--\r\n".encode()
    )
    op = call("POST", f"{API}/assets", body, {"Content-Type": f"multipart/form-data; boundary={boundary}"})
    op_id = op.get("operationId") or op["path"].split("/")[-1]
    for _ in range(60):
        res = call("GET", f"{API}/operations/{op_id}")
        if res.get("done"):
            if "error" in res:
                raise RuntimeError(res["error"])
            return res["response"]["assetId"]
        time.sleep(2)
    raise TimeoutError(name)


if __name__ == "__main__":
    uid = sys.argv[1]
    for arg in sys.argv[2:]:
        name, path = arg.split("=", 1)
        print(f"{name}={upload(uid, name, path)}")
