@echo off
rem Runs the game. Imports new or changed assets first (fast when nothing changed).
set GODOT="%USERPROFILE%\Desktop\Godot_v4.7.2\Godot_v4.7.2-stable_win64.exe"
%GODOT% --headless --path "%~dp0." --import
%GODOT% --path "%~dp0."
