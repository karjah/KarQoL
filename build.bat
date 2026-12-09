@echo off
setlocal enabledelayedexpansion

echo ==========================================
echo  WoW Addon Packager
echo ==========================================
echo.

echo [1/6] Locating addon directory and .toc...
set "SRC=%~dp0"
if "%SRC:~-1%"=="\" set "SRC=%SRC:~0,-1%"
for %%I in ("%SRC%") do set "FOLDER=%%~nxI"

set "TOC=!SRC!\!FOLDER!.toc"
if not exist "!TOC!" goto :MissingToc
echo       Found !FOLDER!.toc

echo [2/6] Reading addon title from .toc...
set "ADDON="
for /f "usebackq tokens=1,* delims=:" %%A in (`findstr /I "Title:" "!TOC!"`) do (
    set "ADDON=%%B"
)
if defined ADDON (
    set "ADDON=!ADDON: =!"
    set "ADDON=!ADDON:	=!"
    set "ADDON=!ADDON:|r=!"
    if "!ADDON:~0,2!"=="|c" set "ADDON=!ADDON:~10!"
)
if "!ADDON!"=="" set "ADDON=!FOLDER!"
echo       Addon Name: !ADDON!

echo [3/6] Reading version from .toc...
set "VER="
for /f "usebackq tokens=1,* delims=:" %%A in (`findstr /I "Version:" "!TOC!"`) do (
    set "VER=%%B"
)
if defined VER (
    set "VER=!VER: =!"
    set "VER=!VER:	=!"
    if /I "!VER:~0,1!"=="v" set "VER=!VER:~1!"
)
if "!VER!"=="" (
    echo [ERROR] Could not read ## Version from !FOLDER!.toc
    echo.
    pause
    exit /b 1
)
echo       Detected Version: !VER!

set "DIST=!SRC!\dist"
set "STAGE=!DIST!\!ADDON!"
set "ZIP=!DIST!\!ADDON!-v!VER!.zip"

echo [4/6] Cleaning old build artifacts...
if exist "!STAGE!" (
    echo       Removing old staging folder...
    rmdir /s /q "!STAGE!"
)
if exist "!ZIP!" (
    echo       Removing existing !ADDON!-v!VER!.zip...
    del /f /q "!ZIP!"
)
mkdir "!STAGE!"

echo [5/6] Staging clean addon files...
robocopy "!SRC!" "!STAGE!" /E /NFL /NDL /NJH /NJS ^
    /XD ".git" ".github" ".vscode" ".idea" "dist" ^
    /XF "build.bat" "build.ps1" ".gitignore" ".gitattributes" "*.zip" "logo.png"

if !ERRORLEVEL! GEQ 8 goto :CopyError
echo       Files staged cleanly.

echo [6/6] Compressing into !ADDON!-v!VER!.zip...
tar -a -cf "!ZIP!" -C "!DIST!" "!ADDON!"
if !ERRORLEVEL! NEQ 0 goto :ZipError

echo       Cleaning up temporary staging folder...
rmdir /s /q "!STAGE!"

echo.
echo ==========================================
echo  [DONE] Built: dist\!ADDON!-v!VER!.zip
echo ==========================================
echo.
pause
exit /b 0

:MissingToc
echo [ERROR] Could not find !FOLDER!.toc in !SRC!
echo.
pause
exit /b 1

:CopyError
echo [ERROR] File copy failed with code !ERRORLEVEL!.
echo.
pause
exit /b 1

:ZipError
echo [ERROR] Failed to create zip archive.
echo.
pause
exit /b 1