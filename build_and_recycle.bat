@echo off
echo ===================================================
echo   回收 dmsapi 應用程式集區
echo ===================================================
%systemroot%\system32\inetsrv\appcmd.exe recycle apppool /apppool.name:"dmsapi"
if %errorlevel% neq 0 (
    echo [錯誤] 回收 dmsapi 失敗，請確認該 AppPool 存在，並且使用管理員權限執行此指令碼。
) else (
    echo [成功] dmsapi 已成功回收。
)

echo.
echo ===================================================
echo   編譯 dmsapi 專案
echo ===================================================
REM 自動尋找並載入最新的 Delphi 環境變數
set "RSVARS="
if exist "C:\Program Files (x86)\Embarcadero\Studio\23.0\bin\rsvars.bat" set "RSVARS=C:\Program Files (x86)\Embarcadero\Studio\23.0\bin\rsvars.bat"
if exist "C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat" set "RSVARS=C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\rsvars.bat"
if exist "C:\Program Files (x86)\Embarcadero\Studio\20.0\bin\rsvars.bat" set "RSVARS=C:\Program Files (x86)\Embarcadero\Studio\20.0\bin\rsvars.bat"

if not defined RSVARS (
    echo [錯誤] 找不到 Delphi 的 rsvars.bat，請檢查您的安裝路徑。
    pause
    exit /b 1
)

call "%RSVARS%"

REM 執行 MSBuild 編譯專案
msbuild "dmsapi.dproj" /t:Build /p:Config=Release /p:Platform=Win64

if %errorlevel% neq 0 (
    echo [錯誤] 編譯失敗！
    pause
    exit /b 1
) else (
    echo [成功] 編譯完成！
)
pause
