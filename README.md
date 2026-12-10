# 대칭 퍼즐 — iOS

같은 색 조각을 맞춰 대칭인 모양을 만드는 퍼즐. SwiftUI로 만든 네이티브 iOS 게임.

- Bundle ID: `com.symmetrypuzzle.game`
- 한국어/영어 · 힌트 광고(AdMob)와 광고 제거 인앱 결제(StoreKit 2)
- **12단계 · 1,200문제** + 타임어택 · 서바이벌 모드, Game Center 순위표

## 게임 규칙

- 판 위에 색깔 조각들이 흩어져 있다. 조각은 끌어서 옮기고, 톡 눌러 90° 돌린다(뒤쪽 단계는 뒤집기도 가능)
- **같은 색 조각을 모두 변끼리 붙여 하나의 모양**을 만들고, 그 모양이 **대칭**이면 그 색은 완성
- 모든 색을 완성하면 통과. 다른 색끼리는 닿아도 되지만 겹치면 안 된다
- 목표는 색마다 다르다: **거울 대칭**(가로·세로·대각선 축) 또는 **점대칭**(반 바퀴 돌려도 같은 모양)

## 단계

| 단계 | 이름 | 내용 |
|---|---|---|
| 1 | 첫걸음 | 한 색, 두 조각. 처음엔 옮기기만, 곧 돌려야 한다 |
| 2 | 두 가지 색 | 색마다 따로 대칭 |
| 3 | 세 조각 | 조각 셋으로 모양 하나 |
| 4 | 대각선 | 대칭축이 대각선 |
| 5 | 뒤집기 | 뒤집지 않으면 풀 수 없는 조각 등장 |
| 6 | 세 가지 색 | 세 색을 한 판에 |
| 7 | 점대칭 | 새 목표: 반 바퀴 돌려도 같은 모양 |
| 8 | 섞인 조건 | 색마다 거울 대칭/점대칭이 다르다 |
| 9 | 네 조각 | 조각 넷으로 모양 하나 |
| 10 | 네 가지 색 | 네 색을 한 판에 |
| 11 | 고수 | 세 색, 세 조각씩 |
| 12 | 마스터 | 네 색, 2~4조각, 섞인 조건 |

단계마다 100문제. 앞 단계에서 20문제를 풀면 다음 단계가 열리고, 단계 안에서는 안 푼 문제가 3개까지 열려 있어
한 문제에 막혀도 다른 문제로 넘어갈 수 있다. 힌트(1: 완성 모양을 점선으로, 2: 조각을 맞춰 줌)를 쓰면 별이 줄어든다.

**서바이벌**: 60초로 시작해 연달아 푼다. 풀 때마다 시간이 늘고(조각이 많을수록 더), 두 문제마다 한 단계씩 어려워진다.
시간이 다 되면 탈락.

**타임어택**: 한 단계를 난이도 순 열 구간으로 나눠 구간마다 한 문제씩 뽑고, 힌트 없이 모두 푸는 데 걸린 시간을 잰다.

**Game Center**: 타임어택 기록(단계별 순위표 12개, 1/100초)과 서바이벌 기록(1개)을 순위표에 올린다.
로그인하지 않아도 기록은 기기에 남고, 로그인하면 최고 기록이 올라간다. 순위표 만들기는 [docs/RELEASE.md](./docs/RELEASE.md).

## 앱 구성

```
SymmetryPuzzle/
  App/      SymmetryPuzzleApp.swift
  Engine/   Geometry(칸·대칭 판정) Level(문제 형식) Puzzle(조각 이동·회전·판정·힌트)
            GameProgress(별·잠금 규칙·서바이벌 규칙) LevelData(생성된 1,200문제)
  Views/    HomeView / ChapterListView / GameScreen / TimeAttackScreen / SurvivalScreen / GameCenter / PlayArea / BoardView / HowToPlayView / Theme …
Tests/SymmetryCoreTests/   엔진 단위 테스트 (Package.swift)
tools/generate.mjs         문제 생성기 (Node) → Engine/LevelData.swift
tools/strings.py           화면 문구(한국어·영어) → Localizable.xcstrings
```

### 문제는 어떻게 만드나

`node tools/generate.mjs` — 시드가 고정이라 항상 같은 1,200문제가 나온다.

1. 대칭인 모양을 먼저 만든다 (축이 칸 가운데/칸 사이/대각선, 점대칭은 중심이 칸/변/꼭짓점)
2. 이어진 조각 2~4개로 자른다
3. 첫 조각을 고정하고 나머지를 붙이는 모든 방법을 세어, 그중 대칭이 되는 비율로 난이도를 매긴다
   (아무렇게나 붙여도 되는 문제는 뒤쪽 단계에서 버린다)
4. 조각을 돌리고(뒤집고) 서로 닿지 않게 판에 흩어 놓는다. 정답 배치도 함께 저장한다

그래서 모든 문제는 반드시 풀리고, `swift test`가 1,200문제 전부에 대해 "시작 상태는 미완성, 저장된 정답은 풀이,
힌트만 눌러도 풀림"을 확인한다. 정답은 하나가 아니다 — 대칭이기만 하면 어떤 모양이든 인정된다.

## 빌드

로컬(Mac): `SymmetryPuzzle.xcodeproj`를 Xcode 26+로 열고 실행.
엔진 테스트는 Mac 없이도 가능: `swift test` (리눅스 Swift 툴체인 OK).

CI (GitHub Actions):

- `.github/workflows/ios.yml` — push/PR 시 엔진 테스트 + 서명 없이 컴파일 검증
- `.github/workflows/ui-tests.yml` — 시뮬레이터에서 실제로 조각을 끌어 풀어 보고 스크린샷을 아티팩트로 남김
- `.github/workflows/store-screenshots.yml` — App Store용 6.9" 스크린샷
- `.github/workflows/testflight.yml` — Actions 탭 Run workflow 또는 `v*` 태그 푸시 시 TestFlight 업로드
  (다른 앱들과 같은 방식: `scripts/asc.py`가 번들 ID 등록·빌드 번호 결정, fastlane match 서명)

시크릿과 첫 배포 절차는 [docs/RELEASE.md](./docs/RELEASE.md) 참고.
