@echo off
rem mavis device tester - serve any Flutter build in a phone-sized test view.
rem Usage: tools\mavis_device_tester.cmd <flutter project or web folder> [options]
node "%~dp0mavis_device_tester.mjs" %*
