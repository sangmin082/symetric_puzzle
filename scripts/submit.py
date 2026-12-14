#!/usr/bin/env python3
"""App Store Connect API로 심사 제출을 준비하고(선택) 제출한다.

하는 일 — 단계마다 따로 시도하고, 실패한 단계는 요약에 남긴 채 계속한다.
  1. 앱 정보: 카테고리, 콘텐츠 권한, 연령 등급, 이름·부제·개인정보 처리방침 URL
  2. 버전: 설명·키워드·프로모션 텍스트·지원 URL, 저작권, 빌드 연결
  3. 스크린샷(6.9") 올리기
  4. 가격(무료)과 판매 지역
  5. 심사 연락처(같은 계정의 다른 앱 것을 그대로 가져온다)와 심사 메모
  6. Game Center를 버전에 연결
  7. 인앱 결제 심사용 스크린샷
  8. --submit 이면 심사에 제출

API로 할 수 없는 것: 앱 개인정보 보호(수집 데이터) 답변 — App Store Connect 웹에서 직접 한다.
환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import base64
import datetime
import hashlib
import json
import pathlib
import sys
import urllib.error
import urllib.parse
import urllib.request

from asc import API, find_app, summary, token

ROOT = pathlib.Path(__file__).resolve().parent.parent
IAP_ID = "com.symmetrypuzzle.game.removeads"
# 팔지 않는 지역 (중국 본토)
EXCLUDED_TERRITORIES = {"CHN"}
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}
BOOLEAN_RATINGS = {"gambling", "unrestrictedWebAccess", "lootBox", "advertising", "ageAssurance", "healthOrWellnessTopics",
                   "messagingAndChat", "parentalControls", "userGeneratedContent", "seventeenPlus", "socialNetworking"}
SKIP_RATINGS = {"gracRatingClassificationNumber", "kidsAgeBand", "ageRatingOverride", "ageRatingOverrideV2", "koreaAgeRatingOverride", "developerAgeRatingInfoUrl"}
REVIEW_NOTES = (ROOT / "store/review-notes.txt").read_text().strip()


class ApiError(Exception):
    pass


def api(method, path, params=None, body=None):
    url = path if path.startswith("http") else API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token())
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req) as res:
            raw = res.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        try:
            errors = json.loads(detail).get("errors", [])
            detail = "; ".join(f"{x.get('code')}: {x.get('detail')}" for x in errors) or detail
            for x in errors:
                for assoc in (x.get("meta") or {}).get("associatedErrors", {}).values():
                    detail += "".join(f"\n    - {a.get('code')}: {a.get('detail')}" for a in assoc)
        except ValueError:
            pass
        raise ApiError(f"{method} {path.split('?')[0]} → {e.code}: {detail[:1500]}")


def pages(path, params=None):
    params = dict(params or {}, limit=200)
    while path:
        page = api("GET", path, params)
        yield from page.get("data", [])
        path, params = page.get("links", {}).get("next"), None


def ref(kind, ident):
    return {"data": {"type": kind, "id": ident}}


RESULTS = []


def step(label, action):
    try:
        note = action()
        RESULTS.append(f"- ✅ {label}" + (f" — {note}" if note else ""))
    except ApiError as e:
        print(f"[{label}] {e}")
        RESULTS.append(f"- ⚠️ {label} — 실패: `{str(e).splitlines()[0][:300]}`")
    except Exception as e:  # 한 단계의 버그가 나머지를 막지 않게
        print(f"[{label}] {type(e).__name__}: {e}")
        RESULTS.append(f"- ⚠️ {label} — 실패: {type(e).__name__}")


# ---------- 1. 앱 정보

def app_info(app_id):
    infos = api("GET", f"/v1/apps/{app_id}/appInfos")["data"]
    for info in infos:
        state = info["attributes"].get("state") or info["attributes"].get("appStoreState")
        if state not in ("READY_FOR_DISTRIBUTION", "READY_FOR_SALE", "ACCEPTED"):
            return info["id"]
    return infos[0]["id"]


def set_categories(info_id):
    api("PATCH", f"/v1/appInfos/{info_id}", body={"data": {"type": "appInfos", "id": info_id, "relationships": {
        "primaryCategory": ref("appCategories", "GAMES"),
        "primarySubcategoryOne": ref("appCategories", "GAMES_PUZZLE"),
        "primarySubcategoryTwo": ref("appCategories", "GAMES_BOARD"),
    }}})
    return "게임 › 퍼즐, 보드"


def set_content_rights(app_id):
    api("PATCH", f"/v1/apps/{app_id}", body={"data": {"type": "apps", "id": app_id, "attributes": {
        "contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}})


def set_age_rating(info_id):
    current = api("GET", f"/v1/appInfos/{info_id}/ageRatingDeclaration")["data"]
    attributes = {}
    for key in current["attributes"]:
        if key in SKIP_RATINGS:
            continue
        attributes[key] = (key == "advertising") if key in BOOLEAN_RATINGS else "NONE"
    for _ in range(12):
        try:
            api("PATCH", f"/v1/ageRatingDeclarations/{current['id']}", body={"data": {
                "type": "ageRatingDeclarations", "id": current["id"], "attributes": attributes}})
            return "광고 있음, 나머지 없음"
        except ApiError as e:
            # 항목의 형식을 모르면 "NONE" → false → 빼기 순서로 맞춰 본다
            bad = [k for k in attributes if f"'{k}'" in str(e) or f"/{k}" in str(e)]
            if not bad:
                raise
            for k in bad:
                if attributes[k] == "NONE":
                    attributes[k] = False
                else:
                    del attributes[k]
            print("연령 등급에서 고친 항목:", bad)
    raise ApiError("연령 등급 항목을 맞추지 못했습니다")


def set_info_localizations(info_id, meta):
    have = {l["attributes"]["locale"]: l for l in pages(f"/v1/appInfos/{info_id}/appInfoLocalizations")}
    notes = []
    for locale, m in meta.items():
        attributes = {"subtitle": m["subtitle"], "privacyPolicyUrl": m["privacyPolicyUrl"]}
        if locale in have:
            ident = have[locale]["id"]
            api("PATCH", f"/v1/appInfoLocalizations/{ident}", body={"data": {
                "type": "appInfoLocalizations", "id": ident, "attributes": attributes}})
        else:
            ident = None
        # 이름은 다른 개발자가 이미 쓰고 있을 수 있어, 후보를 차례로 시도한다
        chosen = None
        for name in m["names"]:
            try:
                if ident:
                    if have[locale]["attributes"].get("name") != name:
                        api("PATCH", f"/v1/appInfoLocalizations/{ident}", body={"data": {
                            "type": "appInfoLocalizations", "id": ident, "attributes": {"name": name}}})
                else:
                    ident = api("POST", "/v1/appInfoLocalizations", body={"data": {
                        "type": "appInfoLocalizations", "attributes": dict(attributes, locale=locale, name=name),
                        "relationships": {"appInfo": ref("appInfos", info_id)}}})["data"]["id"]
                chosen = name
                break
            except ApiError as e:
                if "DUPLICATE" not in str(e):
                    raise
                print(f"[{locale}] 이미 쓰이는 이름: {name}")
        if chosen is None:
            raise ApiError(f"{locale}: 쓸 수 있는 이름이 없습니다 ({', '.join(m['names'])})")
        notes.append(f"{locale} “{chosen}”")
    return ", ".join(notes)


# ---------- 2. 버전

def editable_version(app_id, version_string):
    """요청한 버전 번호의 버전을 찾고, 없으면 만든다. 고칠 수 있는 다른 버전이 있으면 번호를 바꿔 쓴다."""
    versions = api("GET", f"/v1/apps/{app_id}/appStoreVersions", {"filter[platform]": "IOS", "limit": 20})["data"]
    state_of = lambda v: v["attributes"].get("appVersionState") or v["attributes"].get("appStoreState")
    for v in versions:
        if v["attributes"]["versionString"] == version_string:
            return v["id"], version_string, state_of(v)
    for v in versions:
        if state_of(v) in EDITABLE:
            api("PATCH", f"/v1/appStoreVersions/{v['id']}", body={"data": {
                "type": "appStoreVersions", "id": v["id"], "attributes": {"versionString": version_string}}})
            return v["id"], version_string, state_of(v)
    created = api("POST", "/v1/appStoreVersions", body={"data": {
        "type": "appStoreVersions", "attributes": {"platform": "IOS", "versionString": version_string},
        "relationships": {"app": ref("apps", app_id)}}})["data"]
    return created["id"], version_string, "PREPARE_FOR_SUBMISSION"


def set_version_localizations(version_id, meta, first_version=False):
    have = {l["attributes"]["locale"]: l["id"] for l in pages(f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations")}
    out = {}
    for locale, m in meta.items():
        attributes = {k: m[k] for k in ("description", "keywords", "promotionalText", "supportUrl", "marketingUrl", "whatsNew") if k in m}
        if first_version:
            attributes.pop("whatsNew", None)
        if locale in have:
            api("PATCH", f"/v1/appStoreVersionLocalizations/{have[locale]}", body={"data": {
                "type": "appStoreVersionLocalizations", "id": have[locale], "attributes": attributes}})
            out[locale] = have[locale]
        else:
            out[locale] = api("POST", "/v1/appStoreVersionLocalizations", body={"data": {
                "type": "appStoreVersionLocalizations", "attributes": dict(attributes, locale=locale),
                "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)}}})["data"]["id"]
    return out


def set_version_attributes(version_id, copyright_text):
    api("PATCH", f"/v1/appStoreVersions/{version_id}", body={"data": {
        "type": "appStoreVersions", "id": version_id,
        "attributes": {"copyright": copyright_text, "releaseType": "AFTER_APPROVAL"}}})
    return copyright_text


def attach_build(app_id, version_id, version_string):
    builds = api("GET", "/v1/builds", {"filter[app]": app_id, "filter[preReleaseVersion.version]": version_string,
                                       "filter[processingState]": "VALID", "sort": "-uploadedDate", "limit": 1})["data"]
    if not builds:
        raise ApiError("처리가 끝난 빌드가 없습니다")
    api("PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build", body=ref("builds", builds[0]["id"]))
    return f"빌드 {builds[0]['attributes']['version']}"


# ---------- 3. 스크린샷

def upload_asset(create_path, kind, relationship, owner_kind, owner_id, file):
    data = file.read_bytes()
    created = api("POST", create_path, body={"data": {
        "type": kind, "attributes": {"fileName": file.name.replace(" ", "_"), "fileSize": len(data)},
        "relationships": {relationship: ref(owner_kind, owner_id)}}})["data"]
    for op in created["attributes"]["uploadOperations"]:
        req = urllib.request.Request(op["url"], data=data[op["offset"]:op["offset"] + op["length"]], method=op["method"])
        for h in op.get("requestHeaders", []):
            req.add_header(h["name"], h["value"])
        with urllib.request.urlopen(req) as res:
            res.read()
    api("PATCH", f"{create_path}/{created['id']}", body={"data": {
        "type": kind, "id": created["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    return created["id"]


def upload_screenshots(localization_id, folder):
    files = sorted(p for p in folder.glob("*.png"))
    if not files:
        raise ApiError(f"스크린샷이 없습니다: {folder}")
    sets = {s["attributes"]["screenshotDisplayType"]: s["id"]
            for s in pages(f"/v1/appStoreVersionLocalizations/{localization_id}/appScreenshotSets")}
    set_id = sets.get("APP_IPHONE_67") or api("POST", "/v1/appScreenshotSets", body={"data": {
        "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
        "relationships": {"appStoreVersionLocalization": ref("appStoreVersionLocalizations", localization_id)}}})["data"]["id"]
    for old in list(pages(f"/v1/appScreenshotSets/{set_id}/appScreenshots")):
        api("DELETE", f"/v1/appScreenshots/{old['id']}")
    for f in files:
        upload_asset("/v1/appScreenshots", "appScreenshots", "appScreenshotSet", "appScreenshotSets", set_id, f)
    return f"{len(files)}장"


# ---------- 4. 가격 · 판매 지역

def set_free(app_id):
    try:
        if api("GET", f"/v1/apps/{app_id}/appPriceSchedule/manualPrices", {"limit": 1})["data"]:
            return "이미 정해져 있음"
    except ApiError:
        pass
    point = next((p["id"] for p in pages(f"/v1/apps/{app_id}/appPricePoints", {"filter[territory]": "USA"})
                  if float(p["attributes"]["customerPrice"]) == 0), None)
    if point is None:
        raise ApiError("무료 가격 단계를 찾지 못했습니다")
    api("POST", "/v1/appPriceSchedules", body={
        "data": {"type": "appPriceSchedules", "relationships": {
            "app": ref("apps", app_id), "baseTerritory": ref("territories", "USA"),
            "manualPrices": {"data": [{"type": "appPrices", "id": "${free}"}]}}},
        "included": [{"type": "appPrices", "id": "${free}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": ref("appPricePoints", point)}}]})
    return "무료"


def territory_of(item):
    linked = (item.get("relationships", {}).get("territory", {}).get("data") or {}).get("id")
    if linked:
        return linked
    try:
        raw = item["id"] + "=" * (-len(item["id"]) % 4)
        return json.loads(base64.b64decode(raw)).get("t")
    except (ValueError, AttributeError):
        return None


def set_availability(app_id):
    try:
        current = api("GET", f"/v1/apps/{app_id}/appAvailabilityV2")["data"]["id"]
    except ApiError:
        current = None
    if current is None:
        territories = [t["id"] for t in pages("/v1/territories")]
        api("POST", "/v2/appAvailabilities", body={
            "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True}, "relationships": {
                "app": ref("apps", app_id),
                "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": "${" + t + "}"} for t in territories]}}},
            "included": [{"type": "territoryAvailabilities", "id": "${" + t + "}",
                          "attributes": {"available": t not in EXCLUDED_TERRITORIES},
                          "relationships": {"territory": ref("territories", t)}} for t in territories]})
        return f"{len(territories) - len(EXCLUDED_TERRITORIES)}곳 ({', '.join(sorted(EXCLUDED_TERRITORIES))} 제외)"
    removed, selling = [], 0
    for item in pages(f"/v2/appAvailabilities/{current}/territoryAvailabilities", {"include": "territory"}):
        code = territory_of(item)
        if code in EXCLUDED_TERRITORIES:
            if item["attributes"].get("available"):
                api("PATCH", f"/v1/territoryAvailabilities/{item['id']}", body={"data": {
                    "type": "territoryAvailabilities", "id": item["id"], "attributes": {"available": False}}})
            removed.append(code)
        elif item["attributes"].get("available"):
            selling += 1
    missing = EXCLUDED_TERRITORIES - set(removed)
    if missing:
        raise ApiError(f"판매 지역 목록에서 {', '.join(sorted(missing))}을 찾지 못했습니다")
    return f"{selling}곳 ({', '.join(sorted(removed))} 제외)"


def set_iap_availability(app_id):
    found = [i for i in pages(f"/v1/apps/{app_id}/inAppPurchasesV2", {"filter[productId]": IAP_ID})
             if i["attributes"]["productId"] == IAP_ID]
    if not found:
        raise ApiError("인앱 결제 상품이 없습니다")
    territories = [t["id"] for t in pages("/v1/territories") if t["id"] not in EXCLUDED_TERRITORIES]
    api("POST", "/v1/inAppPurchaseAvailabilities", body={"data": {
        "type": "inAppPurchaseAvailabilities", "attributes": {"availableInNewTerritories": True},
        "relationships": {"inAppPurchase": ref("inAppPurchases", found[0]["id"]),
                          "availableTerritories": {"data": [{"type": "territories", "id": t} for t in territories]}}}})
    return f"{len(territories)}곳"


# ---------- 5. 심사 정보

def set_review_detail(app_id, version_id):
    """연락처는 같은 계정의 다른 앱에 이미 적어 둔 것을 가져온다. 값은 출력하지 않는다."""
    mine = None
    try:
        mine = api("GET", f"/v1/appStoreVersions/{version_id}/appStoreReviewDetail")["data"]
    except ApiError:
        pass
    contact = {}
    keys = ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")
    if mine and all(mine["attributes"].get(k) for k in keys):
        contact = {k: mine["attributes"][k] for k in keys}
    else:
        for other in pages("/v1/apps"):
            if other["id"] == app_id:
                continue
            try:
                for v in api("GET", f"/v1/apps/{other['id']}/appStoreVersions", {"limit": 3})["data"]:
                    d = api("GET", f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail").get("data")
                    if d and all(d["attributes"].get(k) for k in keys):
                        contact = {k: d["attributes"][k] for k in keys}
                        break
            except ApiError:
                continue
            if contact:
                break
    if not contact:
        raise ApiError("다른 앱에서 심사 연락처를 찾지 못했습니다 — App Store Connect에서 직접 입력해 주세요")
    attributes = dict(contact, demoAccountRequired=False, notes=REVIEW_NOTES)
    if mine:
        api("PATCH", f"/v1/appStoreReviewDetails/{mine['id']}", body={"data": {
            "type": "appStoreReviewDetails", "id": mine["id"], "attributes": attributes}})
    else:
        api("POST", "/v1/appStoreReviewDetails", body={"data": {
            "type": "appStoreReviewDetails", "attributes": attributes,
            "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)}}})
    return "다른 앱의 연락처를 사용"


# ---------- 6. Game Center

def attach_game_center(version_id):
    existing = None
    try:
        existing = api("GET", f"/v1/appStoreVersions/{version_id}/gameCenterAppVersion").get("data")
    except ApiError:
        pass
    if not existing:
        existing = api("POST", "/v1/gameCenterAppVersions", body={"data": {
            "type": "gameCenterAppVersions",
            "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)}}})["data"]
    if not existing["attributes"].get("enabled"):
        api("PATCH", f"/v1/gameCenterAppVersions/{existing['id']}", body={"data": {
            "type": "gameCenterAppVersions", "id": existing["id"], "attributes": {"enabled": True}}})
    return "버전에 켬"


# ---------- 7. 인앱 결제

def iap_review_screenshot(app_id, file):
    found = [i for i in pages(f"/v1/apps/{app_id}/inAppPurchasesV2", {"filter[productId]": IAP_ID})
             if i["attributes"]["productId"] == IAP_ID]
    if not found:
        raise ApiError("인앱 결제 상품이 없습니다")
    iap = found[0]
    try:
        if api("GET", f"/v2/inAppPurchases/{iap['id']}/appStoreReviewScreenshot").get("data"):
            return f"이미 있음 (상태 {iap['attributes'].get('state')})"
    except ApiError:
        pass
    if not file.exists():
        raise ApiError(f"파일이 없습니다: {file}")
    upload_asset("/v1/inAppPurchaseAppStoreReviewScreenshots", "inAppPurchaseAppStoreReviewScreenshots",
                 "inAppPurchaseV2", "inAppPurchases", iap["id"], file)
    state = api("GET", f"/v2/inAppPurchases/{iap['id']}")["data"]["attributes"].get("state")
    return f"올림 (상태 {state})"


# ---------- 8. 제출

def submit(app_id, version_id):
    open_ones = [s for s in api("GET", "/v1/reviewSubmissions", {"filter[app]": app_id, "filter[platform]": "IOS",
                                                               "filter[state]": "READY_FOR_REVIEW"})["data"]]
    submission = open_ones[0]["id"] if open_ones else api("POST", "/v1/reviewSubmissions", body={"data": {
        "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
        "relationships": {"app": ref("apps", app_id)}}})["data"]["id"]
    items = api("GET", f"/v1/reviewSubmissions/{submission}/items", {"limit": 50})["data"]
    if not items:
        api("POST", "/v1/reviewSubmissionItems", body={"data": {"type": "reviewSubmissionItems", "relationships": {
            "reviewSubmission": ref("reviewSubmissions", submission),
            "appStoreVersion": ref("appStoreVersions", version_id)}}})
    api("PATCH", f"/v1/reviewSubmissions/{submission}", body={"data": {
        "type": "reviewSubmissions", "id": submission, "attributes": {"submitted": True}}})
    return "심사 대기 중"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--version", default="1.0")
    parser.add_argument("--copyright", required=True)
    parser.add_argument("--submit", action="store_true")
    parser.add_argument("--only-notes", action="store_true", help="심사 메모만 고친다")
    args = parser.parse_args()

    app = find_app(args.bundle_id)
    if not app:
        sys.exit(f"::error::App Store Connect에 {args.bundle_id} 앱이 없습니다")
    app_id = app["id"]
    meta = json.loads((ROOT / "store/metadata.json").read_text())
    info_id = app_info(app_id)
    version_id, version_string, state = editable_version(app_id, args.version)
    summary(f"### 심사 제출 준비 — 버전 {version_string} (`{state}`)")
    if args.only_notes:
        step("심사 연락처·메모", lambda: set_review_detail(app_id, version_id))
        for line in RESULTS:
            summary(line)
        return
    if state not in EDITABLE:
        summary(f"- 버전이 `{state}` 상태라 고칠 수 없습니다.")
        return

    step("카테고리", lambda: set_categories(info_id))
    step("콘텐츠 권한", lambda: set_content_rights(app_id))
    step("연령 등급", lambda: set_age_rating(info_id))
    localizations = {}
    step("설명·키워드", lambda: localizations.update(set_version_localizations(version_id, meta, first_version=version_string == "1.0")) or ", ".join(meta))
    step("이름·부제·개인정보 처리방침 URL", lambda: set_info_localizations(info_id, meta))
    step("저작권", lambda: set_version_attributes(version_id, args.copyright))
    step("빌드 연결", lambda: attach_build(app_id, version_id, version_string))
    for locale, loc_id in localizations.items():
        step(f"스크린샷 {locale}", lambda l=locale, i=loc_id: upload_screenshots(i, ROOT / "store/screenshots" / l))
    step("가격", lambda: set_free(app_id))
    step("판매 지역", lambda: set_availability(app_id))
    step("인앱 결제 판매 지역", lambda: set_iap_availability(app_id))
    step("심사 연락처·메모", lambda: set_review_detail(app_id, version_id))
    step("Game Center", lambda: attach_game_center(version_id))
    step("인앱 결제 심사용 스크린샷", lambda: iap_review_screenshot(app_id, ROOT / "store/iap-review.png"))
    if args.submit:
        step("심사 제출", lambda: submit(app_id, version_id))
    for line in RESULTS:
        summary(line)
    summary("\n직접 해야 하는 것: 앱 개인정보 보호(수집 데이터) 답변 — `docs/APP_STORE.md` 참고")


if __name__ == "__main__":
    main()
