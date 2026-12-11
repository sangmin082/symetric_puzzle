#!/usr/bin/env python3
"""App Store Connect API로 '광고 제거' 인앱 결제 상품을 만든다 (이미 있으면 건너뛴다).

- 비소모성 상품 com.symmetrypuzzle.game.removeads 를 만든다.
- 한국어·영어 이름과 설명을 붙인다.
- 한국 기준 가격을 정한다(다른 나라는 Apple이 자동 환산).
- 모든 나라에서 팔도록 한다.

심사용 스크린샷은 API로 올리지 않는다 — App Store Connect에서 직접 올린다.
상품 ID는 앱의 Views/Store.swift `Store.removeAdsID`와 같아야 한다.
환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import sys

from asc import call, find_app, summary

PRODUCT_ID = "com.symmetrypuzzle.game.removeads"
NAMES = {
    "ko": ("광고 제거", "광고 없이 힌트를 바로 볼 수 있습니다."),
    "en-US": ("Remove Ads", "Get every hint instantly, with no ads."),
}


def attempt(label, action):
    """한 단계가 실패해도 나머지는 계속한다."""
    try:
        action()
        return True
    except SystemExit as e:
        print(f"{label} 실패: {e}")
        summary(f"- ⚠️ {label}: 실패 — App Store Connect에서 직접 설정해 주세요")
        return False


def ensure_product(app_id):
    found = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2", {"filter[productId]": PRODUCT_ID, "limit": 200})["data"]
    for item in found:
        if item["attributes"]["productId"] == PRODUCT_ID:
            print(f"상품 있음: {PRODUCT_ID} ({item['attributes'].get('state')})")
            return item["id"]
    created = call("POST", "/v2/inAppPurchases", body={"data": {
        "type": "inAppPurchases",
        "attributes": {"name": "Remove Ads", "productId": PRODUCT_ID, "inAppPurchaseType": "NON_CONSUMABLE",
                       "reviewNote": "Removes the ad shown before extra hints. Open any puzzle, tap the light bulb twice, "
                                     "then choose Remove Ads."},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
    }})
    print(f"상품을 만들었습니다: {PRODUCT_ID}")
    return created["data"]["id"]


def ensure_localizations(iap_id):
    have = {l["attributes"]["locale"] for l in
            call("GET", f"/v2/inAppPurchases/{iap_id}/inAppPurchaseLocalizations", {"limit": 200})["data"]}
    for locale, (name, description) in NAMES.items():
        if locale in have:
            continue
        call("POST", "/v1/inAppPurchaseLocalizations", body={"data": {
            "type": "inAppPurchaseLocalizations",
            "attributes": {"locale": locale, "name": name, "description": description},
            "relationships": {"inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap_id}}},
        }})
        print(f"이름·설명 추가: {locale}")


def set_price(iap_id, territory, price):
    path, params, point = f"/v2/inAppPurchases/{iap_id}/pricePoints", {"filter[territory]": territory, "limit": 200}, None
    while path and point is None:
        page = call("GET", path, params)
        for p in page["data"]:
            if float(p["attributes"]["customerPrice"]) == float(price):
                point = p["id"]
                break
        nxt = page.get("links", {}).get("next")
        path, params = ("/" + nxt.split("appstoreconnect.apple.com/", 1)[1] if nxt else None), None
    if point is None:
        sys.exit(f"{territory}에 {price} 가격 단계가 없습니다")
    ref = {"type": "inAppPurchases", "id": iap_id}
    call("POST", "/v1/inAppPurchasePriceSchedules", body={
        "data": {"type": "inAppPurchasePriceSchedules", "relationships": {
            "inAppPurchase": {"data": ref},
            "baseTerritory": {"data": {"type": "territories", "id": territory}},
            "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${price}"}]},
        }},
        "included": [{"type": "inAppPurchasePrices", "id": "${price}", "attributes": {"startDate": None}, "relationships": {
            "inAppPurchaseV2": {"data": ref},
            "inAppPurchasePricePoint": {"data": {"type": "inAppPurchasePricePoints", "id": point}},
        }}],
    })
    print(f"가격: {territory} {price}")


def set_availability(iap_id):
    territories, path, params = [], "/v1/territories", {"limit": 200}
    while path:
        page = call("GET", path, params)
        territories += [{"type": "territories", "id": t["id"]} for t in page["data"] if t["id"] != "CHN"]  # 중국 본토 제외
        nxt = page.get("links", {}).get("next")
        path, params = ("/" + nxt.split("appstoreconnect.apple.com/", 1)[1] if nxt else None), None
    call("POST", "/v1/inAppPurchaseAvailabilities", body={"data": {
        "type": "inAppPurchaseAvailabilities",
        "attributes": {"availableInNewTerritories": True},
        "relationships": {"inAppPurchase": {"data": {"type": "inAppPurchases", "id": iap_id}},
                          "availableTerritories": {"data": territories}},
    }})
    print(f"판매 지역: {len(territories)}곳")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--territory", default="KOR")
    parser.add_argument("--price", default="2200")
    args = parser.parse_args()

    app = find_app(args.bundle_id)
    if not app:
        sys.exit(f"::error::App Store Connect에 {args.bundle_id} 앱이 없습니다")
    iap_id = ensure_product(app["id"])
    summary(f"### 인앱 결제 `{PRODUCT_ID}`")
    attempt("이름·설명", lambda: ensure_localizations(iap_id))
    attempt("가격", lambda: set_price(iap_id, args.territory, args.price))
    attempt("판매 지역", lambda: set_availability(iap_id))
    state = call("GET", f"/v2/inAppPurchases/{iap_id}")["data"]["attributes"].get("state")
    summary(f"- 상태: `{state}`")
    summary("- 남은 일: App Store Connect에서 심사용 스크린샷을 올리고, 앱 버전과 함께 심사에 제출")


if __name__ == "__main__":
    main()
