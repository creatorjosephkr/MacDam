<img width="1052" height="924" alt="image" src="https://github.com/user-attachments/assets/fab1c2ff-8b38-4c73-92d8-fbd769b466a1" />

<img width="1052" height="924" alt="image" src="https://github.com/user-attachments/assets/83cfc997-2537-4274-8868-5fdc0ebb26a9" />

# 맥담 (MacDam)

> **macOS 전용 앱** — 이 프로그램은 **macOS (14.0 Sonoma 이상)** 전용이며 Windows·Linux에서는 동작하지 않습니다.

**맥담 (MacDam)**은 **Mac OS의 '맥' + 담다의 '담'**이라는 뜻으로, Apple 공식 도구(`softwareupdate`, `createinstallmedia`)를 활용해 누구나 쉽고 안전하게 **부팅 가능한 macOS 설치 USB 디스크**를 제작할 수 있는 네이티브 macOS 앱입니다.

---

## 다운로드 (v1.0.0)

GitHub [Releases](https://github.com/creatorjosephkr/MacDam/releases) 페이지에서 사용 중인 Mac 칩에 맞는 파일을 받으세요.

| 파일명 | 대상 기기 |
| :--- | :--- |
| `MacDam-1.0.0-macOS-ARM.dmg` | Apple Silicon Mac (M1 / M2 / M3 / M4 이상) |
| `MacDam-1.0.0-macOS-intel.dmg` | Intel Mac |

> **참고 (한국어 별명 표시):** macOS 언어 설정이 한국어이면 Finder·Dock에 앱 이름이 **맥담**으로 표시됩니다. (영어 환경에서는 **MacDam**)

---

## 주요 기능

1. **공식 macOS 설치 파일 다운로드 & 직접 선택**
   - Apple 공식 카탈로그에서 전체 설치 패키지(`InstallAssistant.pkg`)를 원하는 저장 폴더(외장 볼륨 포함)로 직접 다운로드
   - 연결된 볼륨별 전체/남은 용량 게이지 표시 및 사전 용량 부족 경고
   - 버전별 원형 배경 아이콘(Golden Gate · Tahoe · Sequoia · Sonoma · Ventura) 및 **설치 됨 / 앱 설치 필요** 상태 구분
2. **안전한 외장 USB 디스크 선택**
   - 내장 디스크·시스템 볼륨·**64GB 이상 대용량 외장 드라이브 자동 제외**
   - 각 디스크별 **안전하게 추출** 버튼 제공 (`sync` → `unmountDisk` → 전체 디스크 `eject` 검증)
3. **실시간 진행 모니터링 & 안내**
   - 5단계 체크리스트, 터미널 원본 진행률(`%`) 1:1 연동, 쓰기 속도(`MB/s`), 예상 남은 시간(ETA), 실시간 용량 게이지
   - 대기 시간 동안 **LED 전광판 배너**로 부팅 방법·권장 용량·개발자 정보 안내
   - 완료 시 **디스크 안전하게 꺼내기** 및 터미널 창 자동 닫힘

---

## 지원 환경 및 주의 사항

- **운영체제:** macOS 14.0 (Sonoma) 이상 (**macOS 전용**)
- **권장 USB 메모리 용량:** **32GB ~ 64GB**
- **macOS 27 Golden Gate 호환성:** **Apple Silicon 전용 (Intel Mac 미지원)** — Intel Mac용 설치 USB는 macOS Sequoia(15) 또는 Sonoma(14) 버전을 권장합니다.
- **부팅 방법**
  - **Apple Silicon (M1 이상):** 전원 버튼을 길게 눌러 *시동 옵션*이 나타나면 설치 USB 선택
  - **Intel Mac:** 전원을 켠 직후 `Option (⌥)` 키를 길게 눌러 부팅 디스크 선택 (T2 칩 탑재 모델은 시동 보안 유틸리티에서 *외부 미디어에서 시동 허용* 필요)

---

## 설치 및 첫 실행 방법 (개발자 미등록 앱)

이 앱은 **Apple Developer Program 미등록 개인 개발자**가 제작한 무료 오픈소스 앱이므로, 공증(Notarization)이 되어 있지 않습니다.  
처음 실행할 때 macOS 보안 경고가 표시되면 아래 방법 중 하나로 허용해 주세요.

### 방법 1 — 시스템 설정에서 허용
1. `MacDam.app`을 `Applications` 폴더로 드래그해 설치합니다.
2. 앱을 한 번 실행해 경고 창을 닫습니다.
3. **시스템 설정 → 개인정보 보호 및 보안** 하단에서 **확인 없이 열기**를 클릭합니다.

### 방법 2 — 터미널 명령어로 격리 속성 제거
```bash
xattr -cr /Applications/MacDam.app
```

---

## 소스코드 빌드

```bash
chmod +x scripts/build-app.sh scripts/build-dmgs.sh
./scripts/build-app.sh        # 현재 Mac 아키텍처용 앱 빌드
./scripts/build-dmgs.sh 1.0.0 # ARM / Intel DMG 동시 생성
```

---

## 개인정보처리방침

**맥담 (MacDam)**은 사용자의 macOS 기기 내부에서만 동작하며, 어떠한 개인정보나 사용 기록도 수집·저장하거나 외부 서버로 전송하지 않습니다.

---

## 라이선스

오픈소스 / 무료 배포 — **출처 표기 시 수정 및 재배포 자유**

---

## 개발자 정보

- **개발자:** 크리에이터 요셉
- **이메일:** creatorjospeh@kakao.com
- **GitHub:** https://github.com/creatorjosephkr/MacDam
- **블로그:** https://blog.naver.com/josephk1010
