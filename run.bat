@echo off
chcp 65001 >nul
setlocal

REM ============ 环境变量（每台机器只需改这三行）============
set "ANDROID_HOME=D:\androidsdk"
set "ANDROID_SDK_ROOT=D:\androidsdk"
set "JAVA_HOME=D:\jdk21\microsoft-jdk-21.0.12.1-windows-x64\jdk-21.0.12.1+1"
REM =========================================================

set "PUB_HOSTED_URL=https://pub.flutter-io.cn"
set "FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn"
set "PATH=D:\flutter\bin;%ANDROID_HOME%\platform-tools;%ANDROID_HOME%\emulator;%JAVA_HOME%\bin;%PATH%"

REM 关键：清空代理，避免本地调试连接被代理拦截
set "http_proxy="
set "https_proxy="
set "HTTP_PROXY="
set "HTTPS_PROXY="
set "NO_PROXY=localhost,127.0.0.1,::1"
set "no_proxy=localhost,127.0.0.1,::1"

cd /d "%~dp0"

echo [1/3] 检查模拟器/设备...
adb devices
echo.
echo 若上面没有 device 结尾的一行，请先启动模拟器：
echo    D:\androidsdk\emulator\emulator.exe -avd Pixel_5
echo.

echo [2/3] 清理残留调试端口转发...
adb forward --remove-all >nul 2>&1

echo [3/3] 启动应用（首次编译较慢，之后改代码在窗口按 r 热重载，按 q 退出）...
echo.
flutter --no-version-check run %*

echo.
echo ============ 退出码 %errorlevel% ============
pause
