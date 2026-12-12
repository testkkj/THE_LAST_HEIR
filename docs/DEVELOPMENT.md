# 개발·검증

## 가져오기와 실행

Godot4.7.2에서 루트 project.godot를 가져오고 F5로 실행합니다.
엔진은 저장소에 포함하지 않습니다. 기존에 사용한 Windows 엔진이나 동일 버전을 사용하세요.
루트 main.tscn은 flow.gd를 사용합니다. 새 게임 자료 new_game.dat를 포함해 기본 .dat 자료를 유지하세요.

## 안전한 기본 검사

PowerShell에서 아래처럼 설치된 Godot 콘솔 실행 파일을 지정합니다.

```powershell
.\scripts\verify.ps1 -Godot '설치한 Godot 콘솔 실행 파일의 절대 경로'
```

이 도우미는 별도 임시 APPDATA를 사용하여 verify_flow, verify_interface, verify_complete를 실행합니다.
로그는 임시 폴더에 남기며 실제 사용자 저장을 사용하지 않습니다.

verify_input.gd는 별도 저장 복사본 경로 인자가 필요한 그래픽 GUI 검사입니다.
verify_flow.gd는 인자 없이 기본 경로를 검사하고, 추가 인자로 저장 복사본·첫 개선0/1·builder를 받습니다.
개인 진단 자료는 .local 또는 저장소 밖에 두고 업로드하지 마세요.
verify_memory 등 일부 검사는 res://의 개발용 기본 자료를 다시 생성합니다. 실행 전후 변경 파일을 확인하세요.
capture_*.gd는 화면 확인 도구이며 일부는 경로 인자가 필요합니다. 생성된 루트 PNG는 커밋하지 않습니다.

## 실행 배포

기존에 확인한 로컬 실행 ZIP의 이름은 THE_LAST_HEIR_011.zip입니다. 현재 [v011 GitHub Releases](https://github.com/testkkj/THE_LAST_HEIR/releases/tag/v011)의 공개 자산 이름은 `THE_LAST_HEIR_GITHUB_011.zip`입니다.
프로젝트 소스·에셋·개발 기본 자료·검사·문서가 저장소 추적 대상입니다.
EXE/PCK/ZIP과 .godot, 개인 저장, 로그·스크린샷·구버전 전체는 기본 추적 대상에서 제외합니다.
재패키징은 package_windows.gd를 읽고 진행하세요. 이는 표준 엔진 내보내기와 다른 기존 PCK 묶기 방식입니다.
원본 PNG를 파일로 읽는 구현이 있으므로 검사 로그의 이미지 import 경고와 실제 실행 오류를 구분하고,
최종 EXE/PCK 및 압축 해제 실행도 따로 확인하세요.
