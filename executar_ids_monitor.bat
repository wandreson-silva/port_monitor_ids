@echo off

cd %USERPROFILE%\Desktop\RodarPortMonitorr

echo Iniciando IDS Monitor...

powershell -ExecutionPolicy Bypass -NoExit -File port_monitor_ids.ps1