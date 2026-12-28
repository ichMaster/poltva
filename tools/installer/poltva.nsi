; The installer for Windows. tools/make_installers.sh passes VERSION, FROM, the folder with the exported
; game, and TO, the path of the installer.
;
; It needs no administrator: the game goes into the folder of the user. The uninstaller takes away
; only what was put there, and leaves the saved games and the settings, which Godot keeps in
; %APPDATA%\Godot\app_userdata\Poltva.

Unicode true
!include MUI2.nsh
!include FileFunc.nsh
!include LogicLib.nsh
!include WinVer.nsh
!include x64.nsh

!define UNINSTALL_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\Poltva"

Name "Poltva"
OutFile "${TO}"
InstallDir "$LOCALAPPDATA\Programs\Poltva"
InstallDirRegKey HKCU "${UNINSTALL_KEY}" "InstallLocation"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 64
ManifestDPIAware true

VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "Poltva"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "FileDescription" "Poltva"
VIAddVersionKey "CompanyName" "Vitalii Bondarenko"
VIAddVersionKey "LegalCopyright" "© 2026"

!define MUI_ICON "..\icon\icon.ico"
!define MUI_UNICON "..\icon\icon.ico"
!define MUI_ABORTWARNING
!define MUI_COMPONENTSPAGE_NODESC
!define MUI_FINISHPAGE_RUN "$INSTDIR\Poltva.exe"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

; The installer speaks the language of Windows if it is one of these, and otherwise the first.
!insertmacro MUI_LANGUAGE "English"
!insertmacro MUI_LANGUAGE "Ukrainian"

LangString THE_GAME ${LANG_ENGLISH} "The game"
LangString THE_GAME ${LANG_UKRAINIAN} "Гра"
LangString ON_DESKTOP ${LANG_ENGLISH} "Shortcut on the desktop"
LangString ON_DESKTOP ${LANG_UKRAINIAN} "Ярлик на робочому столі"
LangString TOO_OLD ${LANG_ENGLISH} "Poltva needs 64-bit Windows 10 or later."
LangString TOO_OLD ${LANG_UKRAINIAN} "Для «Полтви» потрібна 64-розрядна Windows 10 або новіша."
LangString IS_RUNNING ${LANG_ENGLISH} "Poltva is running. Close the game and try again."
LangString IS_RUNNING ${LANG_UKRAINIAN} "«Полтва» зараз запущена. Закрийте гру і спробуйте ще раз."

; A program that runs cannot be written to.
!macro WAIT_UNTIL_CLOSED
	${If} ${FileExists} "$INSTDIR\Poltva.exe"
		${Do}
			ClearErrors
			FileOpen $0 "$INSTDIR\Poltva.exe" a
			${IfNot} ${Errors}
				FileClose $0
				${ExitDo}
			${EndIf}
			MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "$(IS_RUNNING)" /SD IDCANCEL IDRETRY +2
			Abort
		${Loop}
	${EndIf}
!macroend

Function .onInit
	${IfNot} ${RunningX64}
	${OrIfNot} ${AtLeastWin10}
		MessageBox MB_OK|MB_ICONSTOP "$(TOO_OLD)" /SD IDOK
		Abort
	${EndIf}
FunctionEnd

Section "$(THE_GAME)" GAME
	SectionIn RO
	!insertmacro WAIT_UNTIL_CLOSED
	SetOutPath "$INSTDIR"
	File "${FROM}/Poltva.exe"
	File "${FROM}/Poltva.pck"
	WriteUninstaller "$INSTDIR\Uninstall.exe"
	CreateShortcut "$SMPROGRAMS\Poltva.lnk" "$INSTDIR\Poltva.exe"
	WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayName" "Poltva"
	WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayVersion" "${VERSION}"
	WriteRegStr HKCU "${UNINSTALL_KEY}" "Publisher" "Vitalii Bondarenko"
	WriteRegStr HKCU "${UNINSTALL_KEY}" "DisplayIcon" "$INSTDIR\Poltva.exe"
	WriteRegStr HKCU "${UNINSTALL_KEY}" "InstallLocation" "$INSTDIR"
	WriteRegStr HKCU "${UNINSTALL_KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
	WriteRegStr HKCU "${UNINSTALL_KEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
	WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoModify" 1
	WriteRegDWORD HKCU "${UNINSTALL_KEY}" "NoRepair" 1
	SectionGetSize ${GAME} $0
	WriteRegDWORD HKCU "${UNINSTALL_KEY}" "EstimatedSize" $0
SectionEnd

Section "$(ON_DESKTOP)"
	CreateShortcut "$DESKTOP\Poltva.lnk" "$INSTDIR\Poltva.exe"
SectionEnd

Section "Uninstall"
	!insertmacro WAIT_UNTIL_CLOSED
	Delete "$INSTDIR\Poltva.exe"
	Delete "$INSTDIR\Poltva.pck"
	Delete "$INSTDIR\Uninstall.exe"
	; Only if nothing else lies in it.
	RMDir "$INSTDIR"
	Delete "$SMPROGRAMS\Poltva.lnk"
	Delete "$DESKTOP\Poltva.lnk"
	DeleteRegKey HKCU "${UNINSTALL_KEY}"
SectionEnd
