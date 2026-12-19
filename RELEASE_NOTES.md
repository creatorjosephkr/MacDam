# 맥담 (MacDam) v1.0.0

> **macOS 전용 앱** — 이 릴리즈는 **macOS (14.0 Sonoma 이상)** 전용입니다.

**맥담 (MacDam)**은 **Mac OS의 '맥' + 담다의 '담'**으로, Apple 공식 도구(`softwareupdate`, `createinstallmedia`)를 활용해 안전하고 간편하게 부팅 가능한 macOS 설치 USB를 만드는 무료 오픈소스 앱입니다.

## 첨부 파일

- **`MacDam-1.0.0-macOS-ARM.dmg`** — Apple Silicon Mac (M1 / M2 / M3 / M4 이상)용
- **`MacDam-1.0.0-macOS-intel.dmg`** — Intel Mac용

*(한국어 macOS 환경에서는 앱 이름이 **맥담**으로 표시됩니다.)*

## 주요 기능

- Apple 공식 macOS 설치 패키지(`InstallAssistant.pkg`) 직접 다운로드 및 저장 폴더(외장 볼륨 포함) 지정
- 연결된 볼륨별 전체/남은 용량 표시 및 설치 전 용량 부족 안내
- 내장/시스템 디스크 및 64GB 이상 대용량 드라이브 자동 제외 안전 설계
- 5단계 체크리스트, 터미널 진행률 1:1 연동, 쓰기 속도·ETA·실시간 용량 게이지
- 제작 중 LED 전광판 안내 배너(부팅 방법, 권장 용량 `32GB ~ 64GB`, 최신 OS 정보)
- 완료 후 안전한 디스크 추출 검증 및 터미널 창 자동 닫힘

## 호환성 안내

- **macOS 27 Golden Gate:** Apple Silicon 전용 (**Intel Mac 미지원**)
- **Intel Mac:** macOS Sequoia(15) 또는 Sonoma(14) 설치 파일 권장

## 처음 실행 시 보안 경고 해결 (개발자 미등록 앱)

Apple Developer 미등록 앱이므로 처음 실행 시 실행이 거부될 수 있습니다.

1. `맥담` 앱을 `Applications` 폴더로 드래그해 설치한 뒤 한 번 실행합니다.
2. **시스템 설정 → 개인정보 보호 및 보안 → 확인 없이 열기**를 클릭합니다.
3. 또는 터미널에서 아래 명령어를 실행합니다:
   ```bash
   xattr -cr /Applications/MacDam.app
   ```

## 라이선스 및 개발자

- 무료 오픈소스 (출처 표기 시 수정·배포 자유)
- 개발자: 크리에이터 요셉 (`creatorjospeh@kakao.com`)
- 블로그: https://blog.naver.com/josephk1010
