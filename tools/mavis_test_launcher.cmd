@echo off
rem One command: lists the targets, then launches the app on the one you name.
rem   mavis_test_launcher.cmd list
rem   mavis_test_launcher.cmd screens
rem   mavis_test_launcher.cmd run chrome --screen market --size phone
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0mavis_test_launcher.ps1" %*
