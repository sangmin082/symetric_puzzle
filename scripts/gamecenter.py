#!/usr/bin/env python3
"""App Store Connect API로 Game Center 순위표를 만든다 (이미 있으면 건너뛴다).

- 앱에 Game Center를 켠다(gameCenterDetail이 없으면 만든다).
- 타임어택 순위표 12개(단계별, 1/100초, 짧을수록 위)와 서바이벌 순위표 1개(통과한 문제 수, 많을수록 위)를 만든다.
- 순위표마다 한국어·영어 이름을 붙인다.

순위표 ID는 앱의 Engine/GameProgress.swift `Leaderboards`와 같아야 한다.
환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import sys

from asc import call, find_app, summary

PREFIX = "com.symmetrypuzzle.game"
STAGES = [
    ("첫걸음", "First Steps"), ("두 가지 색", "Two Colors"), ("세 조각", "Three Pieces"), ("대각선", "Diagonals"),
    ("뒤집기", "Flip"), ("세 가지 색", "Three Colors"), ("점대칭", "Point Symmetry"), ("섞인 조건", "Mixed Goals"),
    ("네 조각", "Four Pieces"), ("네 가지 색", "Four Colors"), ("고수", "Expert"), ("마스터", "Master"),
]


def boards():
    out = []
    for i, (ko, en) in enumerate(STAGES, start=1):
        out.append({
            "id": f"{PREFIX}.timeattack.{i:02d}",
            "reference": f"Time Attack {i:02d} {en}",
            "formatter": "ELAPSED_TIME_CENTISECOND",
            "sort": "ASC",
            "names": {"ko": f"타임어택 {i}단계 · {ko}", "en-US": f"Time Attack {i} · {en}"},
        })
    out.append({
        "id": f"{PREFIX}.survival",
        "reference": "Survival",
        "formatter": "INTEGER",
        "sort": "DESC",
        "names": {"ko": "서바이벌", "en-US": "Survival"},
        "suffix": {"ko": ("문제", "문제"), "en-US": (" solved", " solved")},
    })
    return out


def game_center_detail(app_id):
    found = call("GET", f"/v1/apps/{app_id}", {"include": "gameCenterDetail"})
    linked = found["data"].get("relationships", {}).get("gameCenterDetail", {}).get("data")
    if linked:
        return linked["id"]
    created = call("POST", "/v1/gameCenterDetails", body={"data": {
        "type": "gameCenterDetails",
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
    }})
    print("Game Center를 켰습니다")
    return created["data"]["id"]


def existing(detail_id):
    out, path, params = {}, f"/v1/gameCenterDetails/{detail_id}/gameCenterLeaderboards", {"limit": 200}
    page = call("GET", path, params)
    for item in page["data"]:
        out[item["attributes"]["vendorIdentifier"]] = item["id"]
    return out


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    args = parser.parse_args()

    app = find_app(args.bundle_id)
    if app is None:
        sys.exit(f"::error::App Store Connect에 {args.bundle_id} 앱이 없습니다. TestFlight 워크플로를 먼저 실행해 주세요.")

    detail_id = game_center_detail(app["id"])
    have = existing(detail_id)
    made = []
    for board in boards():
        if board["id"] in have:
            print(f"순위표 있음: {board['id']}")
            continue
        created = call("POST", "/v1/gameCenterLeaderboards", body={"data": {
            "type": "gameCenterLeaderboards",
            "attributes": {
                "defaultFormatter": board["formatter"],
                "referenceName": board["reference"],
                "vendorIdentifier": board["id"],
                "submissionType": "BEST_SCORE",
                "scoreSortType": board["sort"],
            },
            "relationships": {"gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": detail_id}}},
        }})
        for locale, name in board["names"].items():
            attributes = {"locale": locale, "name": name}
            if "suffix" in board:
                attributes["formatterSuffixSingular"], attributes["formatterSuffix"] = board["suffix"][locale]
            call("POST", "/v1/gameCenterLeaderboardLocalizations", body={"data": {
                "type": "gameCenterLeaderboardLocalizations",
                "attributes": attributes,
                "relationships": {"gameCenterLeaderboard": {
                    "data": {"type": "gameCenterLeaderboards", "id": created["data"]["id"]}}},
            }})
        made.append(board["id"])
        print(f"순위표 만듦: {board['id']}")

    summary(f"## Game Center 순위표\n\n새로 만든 것 {len(made)}개, 이미 있던 것 {len(have)}개.\n\n"
            "출시할 때는 App Store Connect의 앱 버전 페이지에서 Game Center를 켜고 순위표를 버전에 추가해 함께 심사에 내야 합니다.")


if __name__ == "__main__":
    main()
