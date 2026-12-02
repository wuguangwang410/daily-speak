@echo off
chcp 65001 >nul
setlocal

REM 用于"调试连接总失败"时的备用方案：只编译安装并启动，不连调试服务
set "ANDROID_HOME=D:\androidsdk"
set "ANDROID_SDK_ROOT=D:\androidsdk"
set "JAVA_HOME=D:\jdk21\microsoft-jdk-21.0.12.1-windows-x64\jdk-21.0.12.1+1"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"
set "FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn"
set "PATH=D:\flutter\bin;%ANDROID_HOME%\platform-tools;%ANDROID_HOME%\emulator;%JAVA_HOME%\bin;%PATH%"
set "NO_PROXY=localhost,127.0.0.1"
set "no_proxy=localhost,127.0.0.1"

cd /d "%~dp0"

echo [1/3] 编译 debug APK...
call flutter --no-version-check build apk --debug
if errorlevel 1 (
  echo 编译失败，请把上面的红字发我。
  pause
  exit /b 1
)

echo.
echo [2/3] 安装到设备...
adb install -r "build\app\outputs\flutter-apk\app-debug.apk"
if errorlevel 1 (
  echo 安装失败：确认模拟器已启动、adb devices 能看到设备。
  pause
  exit /b 1
)

echo.
echo [3/3] 启动应用...
adb shell am start -n com.aispeechmaster.ai_speech_master/.MainActivity

echo.
echo 完成。应用已在模拟器中打开（无热重载，改代码需重新运行本脚本）。
pause
