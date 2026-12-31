<div align="center">
  <img src="assets/kuroko_hero.jpg" alt="Kuroko — OBS 송출 비노출 macOS 실시간 채팅 HUD" width="100%" />
  <br /><br />
  <h1>Kuroko (黒子)</h1>
  <p><strong>OBS 송출 화면에는 잡히지 않고 스트리머에게만 보이는 macOS 전용 YouTube 실시간 채팅 HUD입니다. <a href="https://github.com/mangowhoiscloud/rikugan">Rikugan</a>의 비노출 패널 아키텍처를 바탕으로, 노출과 비노출을 방송 중에 즉시 전환할 수 있습니다.</strong></p>
  <p>
    <a href="README.md">English</a> | <strong>한국어</strong>
  </p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14.2%2B%20Apple%20Silicon-000000?style=flat-square&logo=apple" alt="macOS 14.2+" />
    <img src="https://img.shields.io/badge/Swift-AppKit%20%2B%20SwiftUI%20%2B%20WebKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift" />
    <img src="https://img.shields.io/badge/OBS%20Stealth-ScreenCaptureKit%20Verified-0EA5E9?style=flat-square" alt="ScreenCaptureKit Verified" />
    <img src="https://img.shields.io/badge/License-MIT-22C55E?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## 개요

가부키 무대에서 **구로코**는 배우 바로 옆에서 소품을 건네지만 관객에게는 보이지 않는 존재로 약속됩니다.

**Kuroko**는 전체 화면 앱과 모든 스페이스 위에 YouTube 실시간 채팅을 띄워 주면서 OBS macOS 화면 캡처나 Zoom, Google Meet 화면 공유에서는 보이지 않도록 차단합니다. 방송 중 채팅창을 시청자에게 잠깐 보여 주고 싶을 때는 버튼 한 번이나 `⌃⌥S`로 재실행 없이 노출과 비노출을 바로 오갈 수 있습니다.

### 실제 유튜브 라이브 중 탄생·시연 영상 (`21:55–23:02`)

Kuroko는 실제 유튜브 라이브 방송을 진행하면서 즉석에서 제작해 바로 시연한 도구입니다. 아래 미리보기를 누르면 [**21:55**](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1315s) 시연 구간부터 바로 재생됩니다.

- [`21:55`](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1315s) — 방송 도중 만든 비노출 채팅 HUD 첫 공개 및 OBS·스크린샷 비노출 확인
- [`22:27`](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1347s) — 로컬 화면에는 채팅창이 선명하게 보이지만 방송 송출 화면에서는 제외되는 구조 시연
- [`22:57`](https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1377s) — [Rikugan](https://github.com/mangowhoiscloud/rikugan)의 비노출 오버레이 계층에서 파생된 배경 소개

<p align="center">
  <a href="https://www.youtube.com/watch?v=Y6Dv98GTu38&t=1315s">
    <img src="https://i.ytimg.com/vi/Y6Dv98GTu38/maxresdefault.jpg" alt="Kuroko 유튜브 라이브 소개 및 시연 영상 보기 (21:55 시작)" width="92%" />
  </a>
</p>

### OBS 실시간 비노출과 노출 전환 데모 영상

아래 미리보기를 누르면 [`assets/kuroko_demo.mp4`](https://github.com/mangowhoiscloud/kuroko/raw/main/assets/kuroko_demo.mp4) 원본 데모 영상을 볼 수 있습니다. 실제 화면 오른쪽 위에는 채팅 HUD가 떠 있지만 중앙의 OBS 미리보기 화면에는 전혀 잡히지 않으며, 버튼 하나로 노출과 비노출이 즉시 전환됩니다.

<p align="center">
  <a href="https://github.com/mangowhoiscloud/kuroko/raw/main/assets/kuroko_demo.mp4">
    <img src="assets/kuroko_demo_poster.jpg" alt="Kuroko OBS 비노출 실측 데모 영상 보기" width="92%" />
  </a>
</p>

### 플로팅 채팅 HUD 미리보기

<p align="center">
  <img src="assets/kuroko_demo.gif" alt="Kuroko 실시간 채팅 HUD 데모" width="92%" />
</p>

---

## 왜 창을 새로 교체하는 방식으로 전환할까

OBS가 macOS ScreenCaptureKit 스트림으로 화면을 송출하는 도중에 같은 창 안에서 공유 속성만 비노출로 되돌리면, WindowServer가 이전 창 표면을 그대로 유지해 송출 화면에 창이 남는 문제가 생깁니다.

Kuroko는 전환할 때마다 창 수명 주기를 완전히 분리합니다.
1. **기본 비노출 강제**: 시작 시 그림자와 제목이 없는 비활성 패널로 뜨며 창 공유 차단을 강제 검증합니다.
2. **전환 시 창 ID 완전 교체**: 화면 노출에서 비노출로 바꿀 때 기존 창을 즉시 닫고, 같은 위치와 크기에 처음부터 비노출 권한으로 생성된 새 창으로 바꿔 칩니다. 덕분에 활성 OBS 스트림이 다음 프레임에서 즉시 창을 제외합니다.
3. **캡처 유출 실측 검증기 포함**: `VerifyStealth` 도구로 macOS ScreenCaptureKit 기준 픽셀 유출이 0인지 바로 확인할 수 있습니다.

> 참고: macOS 기본 `Shift+Cmd+5` 화면 녹화는 운영체제 내부 권한으로 비노출 속성을 무시하고 물리 화면을 그대로 찍습니다. 실제 송출 환경인 OBS macOS 화면 캡처, Zoom, Meet, Discord와 터미널 `screencapture -v`에서는 비노출이 정확히 적용됩니다.

---

## 주요 기능

- **가벼운 네이티브 macOS 앱**: 순수 Swift로 빌드되며 Electron이나 Python 없이 단독 `.app`으로 동작합니다.
- **라이브 방송 자동 감지**: `--channel` 옵션으로 채널 ID를 한 번만 넘겨 두면 이후 실행에서도 기억해 방송 시작 시 채팅을 자동으로 연결합니다.
- **즉시 노출과 비노출 전환**: 상단 토글 버튼이나 `⌃⌥S`로 전환하며, 파란 테두리는 비노출이고 붉은 테두리는 송출 노출 상태입니다.
- **클릭 통과와 투명도 조절**: 마우스 클릭 통과(`⌃⌥X`), 반투명 전환(`⌃⌥O`), 상단 바 접기, 즉시 숨김(`⌃⌥C`)을 지원합니다.
- **마스킹 리플레이 모드**: 방송을 켜지 않은 상태에서도 익명 처리된 샘플 채팅으로 위치와 OBS 비노출 동작을 바로 점검할 수 있습니다.

---

## 빠른 시작

### 요구 사항
- macOS 14.2 이상
- Xcode Command Line Tools

### 빌드 및 실행

```bash
git clone https://github.com/mangowhoiscloud/kuroko.git
cd kuroko

# Kuroko.app과 VerifyStealth 빌드
bash build.sh

# 본인 YouTube 채널 ID로 실행하면 이후 실행에도 자동 저장됩니다
open -a ./Kuroko.app --args --channel UCxxxxxxxxxxxxxxxxxxxxxx

# 특정 라이브 영상 ID로 바로 연결
open -a ./Kuroko.app --args --video YOUR_VIDEO_ID

# 방송 없이 샘플 마스킹 리플레이로 바로 테스트
open -a ./Kuroko.app --args --replay-demo
```

### OBS 비노출 상태 검증

앱이 비노출 상태로 떠 있을 때 아래 명령으로 확인합니다.

```bash
./.build/VerifyStealth
```

---

## 단축키

| 단축키 | 동작 |
| :--- | :--- |
| `⌃⌥ C` | 채팅 HUD 숨기기 또는 다시 띄우기 |
| `⌃⌥ S` | 화면 비노출과 송출 노출 즉시 전환 |
| `⌃⌥ X` | 마우스 클릭 통과 켜기 또는 끄기 |
| `⌃⌥ O` | 반투명과 진한 배경 전환 |
| `⌃⌥ L` | 라이브 방송 다시 감지 또는 채팅 새로고침 |

---

## 협업 규칙 및 에이전트 관리 문서

- 협업 규칙과 브랜치 전략: [CONTRIBUTING.md](CONTRIBUTING.md)
- 에이전트 공통 지침: [AGENTS.md](AGENTS.md) 및 [CLAUDE.md](CLAUDE.md)
- 프롬프트 플레이북 관리: [prompts/README.md](prompts/README.md)
- 도메인 용어 사전: [CONTEXT.md](CONTEXT.md)
- 보안 정책: [SECURITY.md](SECURITY.md)
- 변경 이력: [CHANGES.md](CHANGES.md)

## 연관 프로젝트

- **[Rikugan (六眼)](https://github.com/mangowhoiscloud/rikugan)** — 화면 공유에 잡히지 않는 macOS 실시간 영어 미팅 HUD

## 라이선스

MIT License. 자세한 내용은 [LICENSE](LICENSE)를 참고하세요.
