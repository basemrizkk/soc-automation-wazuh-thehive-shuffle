@echo off
taskkill /F /IM mimikatz.exe >> "C:\Program Files (x86)\ossec-agent\active-response\active-responses.log" 2>&1
exit /b 0
