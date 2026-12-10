#!/usr/bin/env python3
"""Localizable.xcstrings를 만든다. 화면 문구(한국어)와 영어 번역을 여기서 관리한다.

    python3 tools/strings.py          # SymmetryPuzzle/Localizable.xcstrings 를 다시 쓴다
    python3 tools/strings.py --check  # 코드에 있는데 여기 없는 문구가 있으면 실패

Swift의 "\\(값)"은 키에서 %lld(정수)로 바뀐다.
"""
import json, re, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
STRINGS = {
    # 홈
    "대칭 퍼즐": "Symmetry Puzzle",
    "조각을 맞춰 대칭을 완성하세요": "Fit the pieces into a symmetric shape",
    "푼 문제": "Solved",
    "모은 별": "Stars",
    "서바이벌 최고": "Survival best",
    "시작하기": "Start",
    "이어하기": "Continue",
    "문제 %lld": "Puzzle %lld",
    "단계 선택": "Stages",
    "12단계 · 1,200문제": "12 stages · 1,200 puzzles",
    "서바이벌": "Survival",
    "시간 안에 풀지 못하면 탈락": "Beat the clock or you're out",
    "놀이 방법": "How to play",
    # 단계
    "%lld단계": "Stage %lld",
    "앞 단계에서 %lld문제를 풀면 열립니다": "Solve %lld puzzles in the previous stage to unlock",
    "잠긴 문제": "Locked puzzle",
    "뒤로": "Back",
    "첫걸음": "First Steps",
    "두 조각을 붙여 대칭 만들기": "Join two pieces into a symmetric shape",
    "같은 색 조각을 끌어다 붙여 대칭인 모양을 만드세요. 조각을 톡 누르면 돌아갑니다.":
        "Drag pieces of the same color together to make a symmetric shape. Tap a piece to rotate it.",
    "두 가지 색": "Two Colors",
    "색마다 따로 대칭 만들기": "One symmetric shape per color",
    "색마다 대칭인 모양을 하나씩 만드세요. 다른 색끼리는 닿아도 괜찮습니다.":
        "Make one symmetric shape for each color. Different colors may touch.",
    "세 조각": "Three Pieces",
    "조각 셋으로 모양 하나": "Three pieces, one shape",
    "세 조각을 모두 써서 대칭인 모양 하나를 만드세요.": "Use all three pieces to make a single symmetric shape.",
    "대각선": "Diagonals",
    "비스듬히 누운 대칭축": "The mirror line can be slanted",
    "대칭축이 대각선일 수도 있습니다.": "The mirror line may run diagonally.",
    "뒤집기": "Flip",
    "거울에 비친 조각": "Pieces seen in a mirror",
    "조각을 고르고 '뒤집기'를 누르면 좌우가 바뀝니다.": "Select a piece and press Flip to mirror it.",
    "세 가지 색": "Three Colors",
    "세 색을 한 판에": "Three colors on one board",
    "세 색이 모두 대칭이 되어야 합니다.": "All three colors must be symmetric.",
    "점대칭": "Point symmetry",
    "반 바퀴 돌려도 같은 모양": "Looks the same after a half turn",
    "이번에는 점대칭! 반 바퀴 돌려도 똑같은 모양을 만드세요.":
        "Now point symmetry: make a shape that looks the same after a half turn.",
    "섞인 조건": "Mixed Goals",
    "거울 대칭과 점대칭이 함께": "Mirror and point symmetry together",
    "색마다 목표가 다릅니다. 위쪽 표시를 확인하세요.": "Each color has its own goal. Check the markers at the top.",
    "네 조각": "Four Pieces",
    "조각 넷으로 모양 하나": "Four pieces, one shape",
    "네 조각을 모두 써야 합니다.": "You must use all four pieces.",
    "네 가지 색": "Four Colors",
    "네 색을 한 판에": "Four colors on one board",
    "네 색이 모두 대칭이 되어야 합니다.": "All four colors must be symmetric.",
    "고수": "Expert",
    "세 색, 세 조각씩": "Three colors, three pieces each",
    "큰 조각부터 자리를 잡아 보세요.": "Try placing the biggest pieces first.",
    "마스터": "Master",
    "모든 것을 한 판에": "Everything on one board",
    "마지막 단계입니다. 행운을 빕니다!": "The final stage. Good luck!",
    # 게임 화면
    "다시 시작": "Restart",
    "힌트": "Hint",
    "돌리기": "Rotate",
    "점선 모양에 맞춰 조각을 놓아 보세요. 힌트를 한 번 더 누르면 맞춰 드립니다.":
        "Fill the dashed outline with the pieces. Press Hint again and they will be placed for you.",
    "완성!": "Solved!",
    "힌트 없이 풀었어요": "Solved without hints",
    "힌트를 쓰지 않으면 별 셋을 받을 수 있어요": "Solve it without hints to earn three stars",
    "다음 문제": "Next puzzle",
    "모든 문제를 풀었습니다!": "You solved every puzzle!",
    "다시 풀기": "Play again",
    "목록으로": "Back to list",
    "조각 %lld": "Piece %lld",
    "끌어서 옮기고, 두 번 눌러 돌립니다": "Drag to move, double-tap to rotate",
    "거울 대칭": "Mirror symmetry",
    "완성": "Done",
    "미완성": "Not done",
    # 서바이벌
    "%lld문제 통과": "%lld solved",
    "힌트는 없습니다. 풀 때마다 시간이 늘어납니다.": "No hints. Every solve adds time.",
    "탈락": "Eliminated",
    "최고 기록!": "New best!",
    "최고 기록 %lld문제": "Best: %lld solved",
    "다시 도전": "Try again",
    "그만하기": "Quit",
    # 타임어택 · 순위표
    "타임어택": "Time Attack",
    "열 문제 기록 도전 · 순위표": "Ten puzzles against the clock",
    "%lld문제를 힌트 없이 가장 빨리": "%lld puzzles, no hints, as fast as you can",
    "순위표": "Leaderboards",
    "순위표 보기": "Leaderboard",
    "기록 없음": "No record yet",
    "최고 기록": "Best",
    "기록": "Time",
    "타임어택 %lld / %lld": "Time Attack %lld / %lld",
    "힌트는 없습니다. 열 문제를 모두 풀 때까지 시계가 돕니다.": "No hints. The clock runs until all ten puzzles are solved.",
    "Game Center에 로그인해 주세요": "Sign in to Game Center",
    "확인": "OK",
    "설정 앱 › Game Center에서 로그인하면 기록이 순위표에 올라갑니다.":
        "Sign in under Settings › Game Center to post your records to the leaderboards.",
    "타임어택은 한 단계에서 뽑은 열 문제를 힌트 없이 푸는 데 걸린 시간을 잽니다. Game Center에 로그인하면 기록이 순위표에 올라갑니다.":
        "Time Attack times how long you take to solve ten puzzles from one stage without hints. Sign in to Game Center to post your records to the leaderboards.",
    # 광고 · 인앱 결제
    "힌트 더 보기": "More hints",
    "광고 보고 힌트 받기": "Watch an ad for a hint",
    "광고 제거": "Remove Ads",
    "취소": "Cancel",
    "첫 힌트는 무료이고, 다음 힌트부터는 짧은 광고가 나옵니다.": "The first hint is free. Further hints come after a short ad.",
    "한 번 구매하면 광고 없이 힌트를 바로 볼 수 있습니다.": "Buy once and get every hint instantly, with no ads.",
    "광고가 제거되었습니다": "Ads removed",
    "상품 정보를 불러오는 중…": "Loading…",
    "구매 복원": "Restore Purchase",
    "구매를 마치지 못했습니다": "Purchase didn't go through",
    "잠시 뒤 다시 시도해 주세요.": "Please try again in a moment.",
    # 놀이 방법
    "닫기": "Close",
    "같은 색 조각을 모두 붙여, 대칭인 모양 하나를 만드세요.":
        "Join all the pieces of one color into a single symmetric shape.",
    "조각은 끌어서 옮기고, 톡 누르면 돌아갑니다. '뒤집기'가 있는 단계에서는 조각을 고른 뒤 뒤집을 수도 있습니다.":
        "Drag a piece to move it and tap it to rotate. In stages with Flip, you can also select a piece and mirror it.",
    "색이 여러 개면 색마다 따로 대칭을 만듭니다. 모든 색을 완성하면 통과!":
        "With several colors, each color needs its own symmetric shape. Finish every color to clear the puzzle!",
    "위쪽 표시가 색마다의 목표입니다.": "The markers at the top show the goal for each color.",
    "거울 대칭 — 반으로 접으면 딱 포개지는 모양. 축은 가로·세로·대각선 모두 됩니다.":
        "Mirror symmetry — the two halves match when folded. The fold may be horizontal, vertical or diagonal.",
    "점대칭 — 반 바퀴 돌려도 똑같은 모양.": "Point symmetry — it looks the same after a half turn.",
    "막히면 전구를 누르세요. 처음엔 완성 모양을 점선으로 보여 주고, 한 번 더 누르면 조각을 맞춰 줍니다. 힌트를 쓰면 별이 줄어듭니다.":
        "Stuck? Tap the light bulb. First it shows the finished shape as a dashed outline; tap again and the pieces are placed for you. Hints cost stars.",
    "서바이벌은 시간 싸움입니다. 풀 때마다 시간이 늘어나고, 시간이 다 되면 탈락합니다.":
        "Survival is a race against the clock. Every solve adds time; when it runs out, you are eliminated.",
}


def keys_in_code():
    found = set()
    for path in (ROOT / "SymmetryPuzzle").rglob("*.swift"):
        if "Engine" in path.parts:
            continue
        for line in path.read_text().splitlines():
            code = line.split("//")[0]
            for lit in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
                if re.search(r"[가-힣]", lit):
                    found.add(re.sub(r"\\\((?:[^()]|\([^()]*\))*\)", "%lld", lit))
    return found


def main():
    used = keys_in_code()
    missing = sorted(used - STRINGS.keys())
    unused = sorted(STRINGS.keys() - used)
    for k in missing:
        print("번역 없음:", k, file=sys.stderr)
    for k in unused:
        print("코드에 없음:", k, file=sys.stderr)
    if "--check" in sys.argv:
        sys.exit(1 if missing or unused else 0)
    catalog = {"sourceLanguage": "ko", "strings": {}, "version": "1.0"}
    for ko in sorted(STRINGS):
        catalog["strings"][ko] = {"localizations": {
            "en": {"stringUnit": {"state": "translated", "value": STRINGS[ko]}},
            "ko": {"stringUnit": {"state": "translated", "value": ko}},
        }}
    out = ROOT / "SymmetryPuzzle" / "Localizable.xcstrings"
    out.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")
    print(f"{len(STRINGS)}개 문구 → {out.relative_to(ROOT)}")
    sys.exit(1 if missing else 0)


if __name__ == "__main__":
    main()
