#!/usr/bin/env python3
"""App Store Connect API로 TestFlight 내부 테스터를 설정한다.

- 앱에 내부 테스트 그룹이 없으면 만든다(모든 빌드에 자동으로 접근).
- 팀의 App Store Connect 사용자 전원을 그 그룹의 테스터로 넣는다.
  이메일을 코드나 로그에 남기지 않도록, 누구를 넣을지는 계정의 사용자 목록에서 읽는다.

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import json
import sys
import urllib.error
import urllib.parse
import urllib.request

from asc import API, call, find_app, summary, token

GROUP_NAME = "Internal"


def attempt(method, path, body):
    """실패해도 멈추지 않는 호출. (성공 여부, 상태 코드, 오류 본문)을 돌려준다."""
    req = urllib.request.Request(API + path, data=json.dumps(body).encode(), method=method)
    req.add_header("Authorization", "Bearer " + token())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as res:
            res.read()
            return True, res.status, ""
    except urllib.error.HTTPError as e:
        return False, e.code, e.read().decode(errors="replace")


def internal_group(app_id):
    groups = call("GET", "/v1/betaGroups", {"filter[app]": app_id, "limit": 200})["data"]
    for group in groups:
        if group["attributes"].get("isInternalGroup"):
            print(f"내부 테스트 그룹 있음: {group['attributes']['name']}")
            return group["id"]
    created = call("POST", "/v1/betaGroups", body={"data": {
        "type": "betaGroups",
        "attributes": {"name": GROUP_NAME, "isInternalGroup": True, "hasAccessToAllBuilds": True},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
    }})
    print(f"내부 테스트 그룹 만듦: {GROUP_NAME}")
    return created["data"]["id"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    args = parser.parse_args()

    app = find_app(args.bundle_id)
    if app is None:
        sys.exit(f"::error::App Store Connect에 {args.bundle_id} 앱이 없습니다.")
    group_id = internal_group(app["id"])

    # 빌드 상태를 보여 준다 — 초대 메일은 처리가 끝난 빌드가 있어야 온다
    builds = call("GET", "/v1/builds", {"filter[app]": app["id"], "sort": "-uploadedDate", "limit": 5,
                                        "include": "buildBetaDetail"})
    details = {d["id"]: d["attributes"] for d in builds.get("included", []) if d["type"] == "buildBetaDetails"}
    lines = []
    for build in builds["data"]:
        attrs = build["attributes"]
        linked = build.get("relationships", {}).get("buildBetaDetail", {}).get("data") or {}
        beta = details.get(linked.get("id"), {})
        lines.append(f"| {attrs.get('version')} | {attrs.get('processingState')} | {attrs.get('expired')} "
                     f"| {attrs.get('usesNonExemptEncryption')} | {beta.get('internalBuildState')} |")
        print("빌드", lines[-1])

    def group_members():
        data = call("GET", f"/v1/betaGroups/{group_id}/betaTesters", {"limit": 200})["data"]
        return {t["id"]: t["attributes"] for t in data}

    users = call("GET", "/v1/users", {"limit": 200})["data"]
    added, failed, invited = 0, 0, 0
    for user in users:
        attrs = user["attributes"]
        email = attrs.get("username")
        if not email:
            continue
        mask = lambda text: text.replace(email, "<email>")[:300]
        # 같은 이메일의 테스터 기록이 앱마다 따로 있을 수 있어, 응답만 믿지 않고 그룹 명단으로 확인한다
        candidates = [t["id"] for t in call("GET", "/v1/betaTesters", {"filter[email]": email, "limit": 200})["data"]]
        member = next((i for i in candidates if i in group_members()), None)
        if member is None:
            for candidate in candidates:
                ok, code, detail = attempt("POST", f"/v1/betaGroups/{group_id}/relationships/betaTesters",
                                           {"data": [{"type": "betaTesters", "id": candidate}]})
                print(f"기존 테스터를 그룹에 넣기: {code} {'' if ok else mask(detail)}")
                if candidate in group_members():
                    member = candidate
                    break
        if member is None:
            ok, code, detail = attempt("POST", "/v1/betaTesters", {"data": {
                "type": "betaTesters",
                "attributes": {"email": email, "firstName": attrs.get("firstName"), "lastName": attrs.get("lastName")},
                "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group_id}]}},
            }})
            print(f"새 테스터로 그룹에 넣기: {code} {'' if ok else mask(detail)}")
            fresh = [t["id"] for t in call("GET", "/v1/betaTesters", {"filter[email]": email, "limit": 200})["data"]]
            members = group_members()
            member = next((i for i in fresh if i in members), None)
        if member is None:
            failed += 1
            print("::warning::테스터를 그룹에 넣지 못했습니다")
            continue
        added += 1
        state = group_members()[member]
        # 초대 메일을 (다시) 보낸다. 이미 수락한 테스터면 애플이 거절하는데, 그건 문제가 아니다.
        sent, icode, idetail = attempt("POST", "/v1/betaTesterInvitations", {"data": {
            "type": "betaTesterInvitations",
            "relationships": {
                "app": {"data": {"type": "apps", "id": app["id"]}},
                "betaTester": {"data": {"type": "betaTesters", "id": member}},
            },
        }})
        invited += 1 if sent else 0
        print(f"테스터 상태 {state.get('state')} / 초대 방식 {state.get('inviteType')} / "
              f"초대 메일 {'보냄' if sent else f'안 보냄 ({icode}): ' + mask(idetail)}")

    summary(f"## TestFlight 내부 테스터\n\n팀 사용자 {len(users)}명 중 {added}명이 '{GROUP_NAME}' 그룹에 있습니다"
            + (f" (실패 {failed}명)." if failed else ".")
            + f"\n\n초대 메일 {invited}통을 보냈습니다. 빌드 처리가 끝나면 TestFlight 앱에 나타납니다.\n\n"
            "| 빌드 | 처리 상태 | 만료 | 암호화 사용 | 내부 테스트 상태 |\n|---|---|---|---|---|\n" + "\n".join(lines))
    if added == 0:
        sys.exit("::error::테스터를 한 명도 넣지 못했습니다.")


if __name__ == "__main__":
    main()
