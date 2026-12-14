# App Store 제출 정보

App Store Connect에 그대로 붙여 넣을 값. 글자 수 제한은 괄호 안.

## 앱 정보

| 항목 | 값 |
|---|---|
| 이름 (30) | 대칭 퍼즐 |
| 부제 (30) | 조각을 맞춰 대칭을 완성하세요 |
| 번들 ID | com.symmetrypuzzle.game |
| SKU | com.symmetrypuzzle.game |
| 기본 언어 | 한국어 |
| 카테고리 | 게임 › 퍼즐 / 보조: 게임 › 보드 |
| 콘텐츠 권한 | 서드파티 콘텐츠를 포함하지 않음 |
| 연령 등급 | 모든 항목 "없음" / "아니요" → 4+ |
| 저작권 | 2026 Sangmin Kang |
| 판매 지역 | 중국 본토를 뺀 모든 지역 |

## URL

공개 저장소의 문서를 그대로 쓴다 (GitHub Pages를 켜지 않아도 열린다). 실제 제출 값은 `store/metadata.json`에 있다.

| 항목 | 값 |
|---|---|
| 지원 URL | https://github.com/sangmin082/symetric_puzzle/blob/main/docs/SUPPORT.md |
| 개인정보 처리방침 URL | https://github.com/sangmin082/symetric_puzzle/blob/main/docs/PRIVACY.md |
| 마케팅 URL | https://sangmin082.github.io/ — AdMob이 이 도메인의 `app-ads.txt`로 앱을 확인한다 |

## 앱 개인정보 보호

AdMob 광고가 들어가므로 "데이터를 수집함"을 고르고 아래처럼 적는다 (모두 "사용자와 연결되지 않음", 추적 용도 아님).

| 데이터 | 용도 |
|---|---|
| 식별자 › 기기 ID | 제3자 광고 |
| 위치 › 대략적인 위치 | 제3자 광고 |
| 사용 데이터 › 광고 데이터, 제품 상호 작용 | 제3자 광고, 분석 |
| 진단 › 성능 데이터, 충돌 데이터 | 앱 기능, 분석 |

## 가격 · 인앱 결제

- 앱 가격: 무료
- 인앱 결제 `com.symmetrypuzzle.game.removeads` (비소모성, "광고 제거") — `In-app purchase setup` 워크플로로 만든다.
  심사용 스크린샷(구매 화면)은 App Store Connect에서 직접 올리고, 첫 심사 때 앱 버전과 함께 제출한다.
- 유료 앱 계약(계약, 세금 및 금융 거래)이 활성 상태여야 상품이 앱에 나타난다.

## 버전 1.0

### 프로모션 텍스트 (170)

```
같은 색 조각을 붙여 대칭인 모양을 만드세요. 두 조각으로 시작해 네 가지 색, 네 조각, 점대칭까지 — 12단계 1,200문제와 시간에 쫓기는 서바이벌 모드가 기다립니다.
```

### 설명 (4000)

```
흩어진 조각을 맞춰 대칭을 완성하는 퍼즐입니다.

판 위에 색깔 조각들이 놓여 있습니다. 같은 색 조각을 모두 붙여 하나의 모양을 만들고, 그 모양이 대칭이면 그 색은 완성. 모든 색을 완성하면 통과입니다. 조각은 끌어서 옮기고, 톡 누르면 돌아갑니다.

규칙은 한 문장이지만 정답은 눈에 잘 보이지 않습니다. 어떤 조각을 어느 쪽으로 돌려 어디에 붙여야 대칭이 될까요?

■ 12단계 · 1,200문제
두 조각으로 시작해 세 조각, 대각선 대칭, 뒤집기, 점대칭, 네 가지 색까지 단계마다 새로운 요소가 더해집니다. 모든 문제는 풀 수 있도록 만들어졌고, 대칭이기만 하면 어떤 모양이든 정답입니다.

■ 두 가지 대칭
거울 대칭(반으로 접으면 포개지는 모양)과 점대칭(반 바퀴 돌려도 같은 모양). 뒤쪽 단계에서는 색마다 목표가 다릅니다.

■ 힌트
막히면 전구를 누르세요. 처음엔 완성 모양을 점선으로 보여 주고, 한 번 더 누르면 조각을 맞춰 줍니다. 힌트 없이 풀면 별 셋.

■ 서바이벌
60초로 시작해 연달아 풉니다. 풀 때마다 시간이 늘어나고, 시간이 다 되면 탈락. 몇 문제까지 살아남을 수 있을까요?

첫 힌트는 무료, 더 보는 힌트에는 짧은 광고가 나옵니다. 광고는 한 번 구매로 없앨 수 있습니다.
```

### 키워드 (100)

```
대칭,퍼즐,도형,조각,블록,테트로미노,두뇌게임,공간지각,논리,선대칭,점대칭,거울,수학,서바이벌,symmetry
```

### 이 버전의 새로운 기능

```
첫 출시입니다.
```

### 스크린샷

- iPhone 6.9" (1320×2868): Actions → **Store screenshots** 실행 후 아티팩트 `store-screenshots` (한국어·영어 각 6장)
- iPad는 지원하지 않으므로 필요 없음

## 영어 (선택: 현지화 추가 › 영어(미국))

| 항목 | 값 |
|---|---|
| 이름 | Symmetry Puzzle |
| 부제 | Make every color symmetric |

프로모션 텍스트:

```
Join same-colored pieces into a symmetric shape. 1,200 puzzles in 12 stages, from two pieces to four colors, plus Time Attack and Survival modes.
```

설명:

```
A puzzle about fitting scattered pieces into symmetric shapes.

Colored pieces lie on a board. Join all the pieces of one color into a single shape; if that shape is symmetric, the color is done. Finish every color to clear the puzzle. Drag a piece to move it, tap it to rotate.

The rule is one sentence, but the answer is rarely obvious. Which piece, turned which way, attached where?

■ 12 stages · 1,200 puzzles
From two pieces to three, then diagonal mirrors, flipping, point symmetry and four colors — every stage adds something new. Every puzzle is solvable, and any symmetric shape counts as an answer.

■ Two kinds of symmetry
Mirror symmetry (the halves match when folded) and point symmetry (it looks the same after a half turn). In later stages each color has its own goal.

■ Hints
Stuck? Tap the light bulb. First you see the finished shape as a dashed outline; tap again and the pieces are placed for you. Solve without hints for three stars.

■ Survival
Start with 60 seconds and solve one puzzle after another. Every solve adds time; when it runs out, you are eliminated. How long can you last?

The first hint is always free; further hints show a short ad. A one-time purchase removes ads.
```

키워드:

```
symmetry,puzzle,shapes,pieces,blocks,polyomino,brain,logic,spatial,mirror,geometry,math,survival
```
