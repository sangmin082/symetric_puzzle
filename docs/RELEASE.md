# 빌드와 배포 (맥 없이 GitHub Actions로)

## 구성

| 워크플로 | 언제 | 하는 일 |
|---|---|---|
| `iOS` | main·claude/** 푸시와 PR | 엔진 테스트, 서명 없는 앱 빌드 (시크릿 필요 없음) |
| `TestFlight` | Actions 탭에서 Run workflow, 또는 `v*` 태그 푸시 | 번들 ID 등록, 빌드 번호 결정, match 서명, 빌드, 업로드 |

서명은 다른 앱들과 같은 **fastlane match** 저장소(`sangmin082/ios-certificates`)를 씁니다.
- 기존 배포 인증서를 재사용합니다.
- 이 앱(`com.symmetrypuzzle.game`)의 App Store 프로파일은 첫 실행 때 match가 만들어 저장소에 추가합니다.

## 필요한 시크릿 (이 저장소)

| 이름 | 값 |
|---|---|
| `ASC_KEY_ID` | App Store Connect API 키 ID |
| `ASC_ISSUER_ID` | 발급자 ID |
| `ASC_KEY_P8` | `.p8` 파일 내용 전체 (`-----BEGIN PRIVATE KEY-----`부터) |
| `MATCH_PASSWORD` | match 암호 |
| `MATCH_GIT_BASIC_AUTHORIZATION` | `사용자명:토큰`을 base64로 인코딩한 값(`printf 'sangmin082:토큰' \| base64 -w0`). 토큰은 `ios-certificates`에 쓰기 권한 필요. 줄바꿈 섞인 값·원문·토큰 단독도 Fastfile이 정리해서 받음 |

다른 앱 저장소에 넣은 값과 같습니다.

## 앱마다 하는 일

1. Actions 탭 → **TestFlight → Run workflow**를 누릅니다.
2. 처음 실행하면 번들 ID를 자동으로 등록한 뒤 "App Store Connect에 앱을 만들어 주세요"라며 멈춥니다.
   - 애플이 API로 앱 생성을 막아 두어서, 이 단계만 사람이 해야 합니다.
   - 실행 요약(Summary)에 이름, 번들 ID, SKU가 표로 나오므로 그대로 입력하면 됩니다.
3. 다시 **Run workflow**를 누르면 업로드됩니다.
4. TestFlight 앱에서 설치합니다.

빌드 번호는 TestFlight에 있는 가장 큰 번호 + 1로 자동으로 정해집니다.

## Game Center 순위표

앱은 타임어택 기록(단계별 12개)과 서바이벌 기록(1개)을 Game Center 순위표에 올립니다.
순위표 ID는 `SymmetryPuzzle/Engine/GameProgress.swift`의 `Leaderboards`에 있습니다.

1. TestFlight 워크플로로 앱 레코드와 번들 ID가 만들어진 뒤, Actions 탭 → **Game Center setup → Run workflow**.
   `scripts/gamecenter.py`가 App Store Connect에 순위표 13개를 만들고 한국어·영어 이름을 붙입니다(있으면 건너뜀).
   - 이 스크립트는 아직 실제 계정으로 돌려 보지 못했습니다. 실패하면 요약에 나온 오류를 보고,
     App Store Connect › 앱 › Game Center › 순위표에서 아래 값으로 직접 만들어도 됩니다.

   | 순위표 ID | 점수 형식 | 정렬 | 제출 방식 |
   |---|---|---|---|
   | `com.symmetrypuzzle.game.timeattack.01` … `.12` | 경과 시간 – 1/100초 | 낮은 점수가 위 | 최고 점수 |
   | `com.symmetrypuzzle.game.survival` | 정수 | 높은 점수가 위 | 최고 점수 |

2. 번들 ID에 Game Center 기능이 켜져 있어야 합니다(새 번들 ID는 기본으로 켜져 있음).
   TestFlight 서명에서 entitlement 오류가 나면 Certificates, Identifiers & Profiles에서 Game Center를 켜고
   `ios-certificates`의 이 앱 프로파일을 지운 뒤 다시 실행하세요.
3. 출시할 때는 앱 버전 페이지에서 Game Center를 켜고 순위표를 버전에 추가해 함께 심사에 냅니다.
   TestFlight(샌드박스)에서는 순위표를 만든 직후부터 동작합니다.

## TestFlight 테스터

TestFlight 워크플로는 업로드 뒤에 `scripts/testers.py`로 팀의 App Store Connect 사용자 전원을
내부 테스트 그룹 `Internal`(모든 빌드 자동 접근)에 넣습니다. 빌드 없이 테스터만 다시 맞추려면
Actions 탭 → **TestFlight testers → Run workflow**.

## 광고 · 인앱 결제

- 문제마다 첫 힌트는 무료, 다음 힌트부터 광고가 나온다. 광고가 준비되지 않았으면 광고 없이 힌트를 준다.
- AdMob 앱 ID는 `SymmetryPuzzle/Info.plist`의 `GADApplicationIdentifier`, 광고 단위 ID는 `SymmetryPuzzle/Views/Ads.swift`에 있다.
  `Unit.interstitial`에 전면 광고 단위 ID를 넣으면 전면 광고를, 비워 두면 보상형 광고를 쓴다. 디버그 빌드는 구글 시험용 광고만 나온다.
- '광고 제거' 상품(`com.symmetrypuzzle.game.removeads`)은 Actions 탭 → **In-app purchase setup → Run workflow**로 만든다.
  심사용 스크린샷은 App Store Connect에서 직접 올린다. TestFlight에서는 샌드박스 결제로 시험할 수 있다(실제 청구 없음).
- UI 테스트와 스크린샷은 `-disableAds YES`로 광고를 끈다.
