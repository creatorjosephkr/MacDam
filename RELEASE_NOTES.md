# 맥담 (MacDam) v1.1.0

> **macOS 전용 앱** — 이 릴리즈는 **macOS (14.0 Sonoma 이상)** 전용입니다.

**맥담 (MacDam)**은 **Mac OS의 '맥' + 담다의 '담'**으로, Apple 공식 도구(`softwareupdate`, `createinstallmedia`)를 활용해 안전하고 간편하게 부팅 가능한 macOS 설치 USB를 만드는 무료 오픈소스 앱입니다.

## 첨부 파일

- **`MacDam-1.1.0-macOS-ARM.dmg`** — Apple Silicon Mac (M1 / M2 / M3 / M4 이상)용
- **`MacDam-1.1.0-macOS-intel.dmg`** — Intel Mac용

*(한국어 macOS 환경에서는 앱 이름이 **맥담**으로 표시됩니다.)*

## v1.1.0 변경 사항

- **Apple Developer ID 서명 및 공증(Notarization) 적용**
  - Hardened Runtime(`--options runtime`) 및 타임스탬프 서명 적용
  - `com.apple.security.automation.apple-events` 권한을 명시한 `MacDam.entitlements` 추가
  - ARM / Intel DMG 파일 Apple 공증 및 스테이플링(Stapling) 완료 — Gatekeeper 우회(`xattr -cr`) 없이 바로 실행 가능
- DMG 설치 안내 배경 이미지 및 문서 업데이트

## 설치 방법

1. 사용 중인 Mac 칩에 맞는 DMG 파일을 엽니다.
2. `맥담 (MacDam)` 앱을 `Applications` 폴더로 드래그해 설치한 뒤 실행합니다.
3. 처음 실행 시 **자동화(Terminal)** 및 **외장 볼륨 접근 권한** 요청이 표시되면 **허용**을 선택해 주세요.

## 호환성 안내

- **macOS 27 Golden Gate:** Apple Silicon 전용 (**Intel Mac 미지원**)
- **Intel Mac:** macOS Sequoia(15) 또는 Sonoma(14) 설치 파일 권장

## 라이선스 및 개발자

- 무료 오픈소스 (출처 표기 시 수정·배포 자유)
- 개발자: 크리에이터 요셉 (`creatorjoseph@kakao.com`)
- 블로그: https://blog.naver.com/josephk1010
