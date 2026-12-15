#!/usr/bin/env python3
# AppScheduler GitHub 发布脚本（修正版）
# 1) 创建仓库（已存在忽略） 2) Git Data API 推源码（以现有 main 为父做快进） 3) Releases 建预发布/复用 4) curl 上传 DMG
import os, sys, json, base64, subprocess, urllib.request, urllib.error

TOKEN = os.environ.get("GITHUB_TOKEN")
if not TOKEN:
    sys.exit("缺少 GITHUB_TOKEN 环境变量")
OWNER = "hwl513782273"
REPO = "AppScheduler"
API = "https://api.github.com"

FILES = [
    "README.md", "LICENSE", "build.sh", "Info.plist", "make_icon.py",
    "AppIcon.png", "AppIcon.icns",
    "Sources/ScheduleStore.swift", "Sources/Scheduler.swift",
    "Sources/AppSchedulerApp.swift", "Sources/ContentView.swift",
    "Sources/open_app.sh", "Tests/main.swift",
]
DMG = "/Users/banqiu/Downloads/workbuddy 项目/定时启动AppScheduler/产物/12-AppScheduler-1.0-beta-universal.dmg"
TAG = "v1.0-beta"
REL_NAME = "AppScheduler v1.0-beta"
REL_BODY = (
    "## 定时启动器 AppScheduler 1.0-beta\n\n"
    "macOS 原生「每日固定时间自动打开指定 App」工具，闹钟式触发。\n\n"
    "### 主要特性\n"
    "- 多条定时规则，各 App 独立每天 时:分\n"
    "- 应用内定时器到点/补触发，稳定可靠\n"
    "- 时间列对齐、显式删除、立即打开测试\n"
    "- 首次添加当天已过的规则不误启动\n"
    "- 开机自启开关（LaunchAgent 打开自身）\n\n"
    "### 使用\n"
    "拖入 `/Applications` 即用；首次打开若被拦截：`xattr -dr com.apple.quarantine /Applications/AppScheduler.app`\n\n"
    "资产命名：`12-AppScheduler-1.0-beta-universal.dmg`（支持最低版本-软件名-版本-架构）"
)

def api(method, path, data=None):
    url = API + path
    body = None
    headers = {
        "Authorization": f"Bearer {TOKEN}",
        "Accept": "application/vnd.github+json",
        "User-Agent": "AppScheduler-Publisher",
        "X-GitHub-Api-Version": "2022-11-28",
    }
    if data is not None:
        body = json.dumps(data).encode("utf-8")
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace").replace(TOKEN, "<token>")
        print(f"HTTP {e.code} {method} {path}\n{raw[:600]}", file=sys.stderr)
        return e.code, {}
    except Exception as e:
        print(f"ERR {method} {path}: {e}", file=sys.stderr)
        return 0, {}

def main():
    # 1) 仓库
    st, _ = api("POST", "/user/repos", {
        "name": REPO,
        "description": "macOS 原生定时启动器：每天固定时间自动打开指定 App（闹钟式触发）。",
        "homepage": f"https://github.com/{OWNER}/{REPO}",
        "private": False, "auto_init": False, "license_template": "mit",
    })
    print(f"[1] 仓库 -> HTTP {st}")

    # 2) blobs
    blobs = {}
    for f in FILES:
        with open(f, "rb") as fh:
            b64 = base64.b64encode(fh.read()).decode("ascii")
        st, js = api("POST", f"/repos/{OWNER}/{REPO}/git/blobs",
                     {"content": b64, "encoding": "base64"})
        if st != 201:
            sys.exit(f"blob 失败: {f}")
        blobs[f] = js["sha"]
        print(f"[2] blob {f} -> {js['sha'][:10]}")

    # 3) tree
    tree = [{"path": f, "mode": "100644", "type": "blob", "sha": blobs[f]} for f in FILES]
    st, js = api("POST", f"/repos/{OWNER}/{REPO}/git/trees", {"tree": tree})
    if st != 201:
        sys.exit("tree 失败")
    tree_sha = js["sha"]
    print(f"[3] tree -> {tree_sha[:10]}")

    # 4) 取现有 main 作为父节点（快进）
    st, js = api("GET", f"/repos/{OWNER}/{REPO}/git/refs/heads/main")
    parents = [js["object"]["sha"]] if st == 200 and "object" in js else []
    print(f"[4] 父提交 -> {parents[0][:10] if parents else '无(初始)'}")

    # 5) commit
    st, js = api("POST", f"/repos/{OWNER}/{REPO}/git/commits",
                 {"message": "Initial commit: AppScheduler 1.0-beta", "tree": tree_sha, "parents": parents})
    if st != 201:
        sys.exit("commit 失败")
    commit_sha = js["sha"]
    print(f"[5] commit -> {commit_sha[:10]}")

    # 6) ref（有父则 PATCH 快进；无则 POST）
    if parents:
        st, _ = api("PATCH", f"/repos/{OWNER}/{REPO}/git/refs/heads/main", {"sha": commit_sha})
        print(f"[6] 快进 main -> {st}")
    else:
        st, _ = api("POST", f"/repos/{OWNER}/{REPO}/git/refs", {"ref": "refs/heads/main", "sha": commit_sha})
        print(f"[6] 创建 main -> {st}")

    # 7) release（新建或复用）
    st, js = api("POST", f"/repos/{OWNER}/{REPO}/releases",
                 {"tag_name": TAG, "name": REL_NAME, "body": REL_BODY, "prerelease": True})
    if st == 201:
        upload_url = js.get("upload_url", "").split("{")[0]
        rel_id = js.get("id")
    elif st == 422:
        st2, js2 = api("GET", f"/repos/{OWNER}/{REPO}/releases/tags/{TAG}")
        upload_url = js2.get("upload_url", "").split("{")[0]
        rel_id = js2.get("id")
        print(f"[7] 复用已存在 release #{rel_id}")
    else:
        sys.exit("release 失败")
    print(f"[7] release #{rel_id}")

    # 8) curl 上传 DMG
    upload_url_full = f"{upload_url}?name={DMG}&label={DMG}"
    env = dict(os.environ, GITHUB_TOKEN=TOKEN)
    cmd = [
        "curl", "-sS", "-m", "180", "-X", "POST",
        "-H", f"Authorization: Bearer {TOKEN}",
        "-H", "Content-Type: application/octet-stream",
        "-H", "Accept: application/vnd.github+json",
        "-H", "X-GitHub-Api-Version: 2022-11-28",
        "--data-binary", f"@{DMG}",
        upload_url_full,
    ]
    print(f"[8] 上传 DMG {DMG} ...")
    r = subprocess.run(cmd, env=env, capture_output=True, text=True)
    if r.returncode == 0 and '"id"' in r.stdout:
        print(f"[8] DMG 上传成功 ({len(open(DMG,'rb').read())} bytes)")
    else:
        print(f"[8] curl 返回码 {r.returncode}")
        print(r.stdout[:400], r.stderr[:400])

    print("\n完成 ✅")
    print(f"仓库: https://github.com/{OWNER}/{REPO}")
    print(f"Release: https://github.com/{OWNER}/{REPO}/releases/tag/{TAG}")

if __name__ == "__main__":
    main()
