@echo off
setlocal
rem ------------------------------------------------------------------
rem  Builds build\InsideTheBox.exe - a standalone game, no Godot needed
rem  to play it. First run downloads the official Godot 4.7.2 export
rem  templates [about 1.3 GB, github.com/godotengine/godot releases].
rem ------------------------------------------------------------------
set "GODOT=%USERPROFILE%\Desktop\Godot_v4.7.2\Godot_v4.7.2-stable_win64_console.exe"
set "TPL=%APPDATA%\Godot\export_templates\4.7.2.stable"
set "PROJ=%~dp0."
set "URL=https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
set "TMPZ=%TEMP%\godot_4.7.2_templates.tpz"
set "TMPX=%TEMP%\godot_4.7.2_templates"

if exist "%TPL%\windows_release_x86_64.exe" goto build
echo Downloading Godot 4.7.2 export templates, about 1.3 GB, only once...
curl.exe -L --fail -o "%TMPZ%" "%URL%"
if errorlevel 1 goto fail_download
if exist "%TMPX%" rmdir /s /q "%TMPX%"
mkdir "%TMPX%"
echo Unpacking templates...
tar -xf "%TMPZ%" -C "%TMPX%"
if errorlevel 1 goto fail_download
if not exist "%TPL%" mkdir "%TPL%"
xcopy "%TMPX%\templates\*" "%TPL%\" /E /I /Y /Q
rmdir /s /q "%TMPX%"
del "%TMPZ%"
if not exist "%TPL%\windows_release_x86_64.exe" goto fail_download

:build
rem The preset uses a slimmed engine in templates\ - fall back to the official one if it is missing.
if not exist "%PROJ%\templates" mkdir "%PROJ%\templates"
if not exist "%PROJ%\templates\.gdignore" type nul > "%PROJ%\templates\.gdignore"
if not exist "%PROJ%\templates\windows_slim_release_x86_64.exe" copy /Y "%TPL%\windows_release_x86_64.exe" "%PROJ%\templates\windows_slim_release_x86_64.exe" > nul
if not exist "%PROJ%\build" mkdir "%PROJ%\build"
rem Keep Godot from importing the built exe as a project file.
if not exist "%PROJ%\build\.gdignore" type nul > "%PROJ%\build\.gdignore"
echo Importing assets...
"%GODOT%" --headless --path "%PROJ%" --import
echo Exporting...
"%GODOT%" --headless --path "%PROJ%" --export-release "Windows Desktop" "%PROJ%\build\InsideTheBox.exe"
if not exist "%PROJ%\build\InsideTheBox.exe" goto fail_export
echo.
echo Done: build\InsideTheBox.exe - copy just this one file anywhere to play.
explorer "%PROJ%\build"
goto end

:fail_download
echo Could not download or unpack the export templates. Check the internet connection and run again.
goto end

:fail_export
echo Export failed - see the messages above.

:end
pause
