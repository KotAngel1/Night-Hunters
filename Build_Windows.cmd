@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
title Night Hunters - Windows export 0.11
set "ENGINE="
if exist "%~dp0Godot.exe" set "ENGINE=%~dp0Godot.exe"
if exist "%~dp0Godot_v4.8-stable_win64.exe" set "ENGINE=%~dp0Godot_v4.8-stable_win64.exe"
if /I "%~nx1"=="Godot_v4.8-stable_win64.exe" if exist "%~f1" set "ENGINE=%~f1"
if /I "%~nx1"=="Godot_v4.8-stable_win64_console.exe" if exist "%~f1" set "ENGINE=%~f1"
if not defined ENGINE goto missing
if not exist "%~dp0project.godot" goto failed
set "DEST=%~dp0..\NightHunters_Windows_011"
if not exist "%DEST%" mkdir "%DEST%"
if not exist "%DEST%" goto failed
echo Импорт ресурсов...
"%ENGINE%" --headless --path "%~dp0." --import
if errorlevel 1 goto failed
echo Экспорт Windows x64...
"%ENGINE%" --headless --path "%~dp0." --export-release "Windows Desktop" "%DEST%\NightHunters.exe"
if errorlevel 1 goto failed
if not exist "%DEST%\NightHunters.exe" goto failed
if not exist "%DEST%\NightHunters.pck" goto failed
copy /y "%~dp0assets\Oswald_OFL.txt" "%DEST%\" >nul
copy /y "%~dp0docs\GODOT_LICENSE.txt" "%DEST%\" >nul
copy /y "%~dp0docs\AUDIO_SOURCES.txt" "%DEST%\" >nul
copy /y "%~dp0docs\GODOT_NOTICES.txt" "%DEST%\" >nul
copy /y "%~dp0docs\CONTROLS_RU.txt" "%DEST%\README_RU.txt" >nul
echo Готово. Передавайте папку NightHunters_Windows_011 целиком.
pause
exit /b 0
:missing
echo Перетащите Godot_v4.8-stable_win64.exe на этот файл.
echo Сначала установите шаблоны экспорта Godot 4.8 в самом редакторе.
goto end
:failed
echo Ошибка сборки. Проверьте шаблоны экспорта и версию Godot 4.8.
echo Для подробного журнала перетащите консольную версию Godot на этот файл.
:end
pause
exit /b 1
