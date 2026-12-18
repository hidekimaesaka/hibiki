Unicode true
Name "Hibiki"
!ifndef OUTPUT
  !define OUTPUT "/src/dist/Hibiki-Setup-x64.exe"
!endif
OutFile "${OUTPUT}"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\Hibiki"
SetCompressor /SOLID lzma
!include "MUI2.nsh"
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "PortugueseBR"
Section "Hibiki"
  SetOutPath "$INSTDIR"
  File /r "${STAGE}/*"
  WriteUninstaller "$INSTDIR\Remover.exe"
  CreateShortcut "$SMPROGRAMS\Hibiki.lnk" "$INSTDIR\Hibiki.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\HibikiPlayer" "DisplayName" "Hibiki"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\HibikiPlayer" "UninstallString" '"$INSTDIR\Remover.exe"'
SectionEnd
Section "Uninstall"
  Delete "$SMPROGRAMS\Hibiki.lnk"
  Delete "$INSTDIR\Hibiki.exe"
  Delete "$INSTDIR\qt.conf"
  Delete "$INSTDIR\*.dll"
  RMDir /r "$INSTDIR\plugins"
  RMDir /r "$INSTDIR\qml"
  RMDir /r "$INSTDIR\licenses"
  Delete "$INSTDIR\Remover.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\HibikiPlayer"
SectionEnd
