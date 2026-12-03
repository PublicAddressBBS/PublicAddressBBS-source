@echo off
setlocal
set "QEMU=%ProgramFiles%\qemu\qemu-system-ppc.exe"
if not exist "%QEMU%" (
    echo QEMU PowerPC was not found at "%QEMU%".
    pause
    exit /b 1
)
set "CDROM="
if not "%~1"=="" (
    if not exist "%~f1" (
        echo CD image was not found.
        pause
        exit /b 1
    )
    set CDROM=-cdrom "%~f1"
)
pushd "%~dp0"
"%QEMU%" -name "Mac OS 9.2.1" -nodefaults -machine mac99,via=pmu -accel tcg,tb-size=128 -m 512 -display sdl -device VGA,edid=on -usb -drive if=none,id=macdisk,format=qcow2,file=disk-0.qcow2 -device ide-hd,bus=ide.0,drive=macdisk,bootindex=0 -nic user,model=sungem,hostfwd=tcp:127.0.0.1:2323-10.0.2.15:23,hostfwd=tcp:127.0.0.1:2324-10.0.2.15:24 -rtc base=localtime -monitor none %CDROM%
set "VM_EXIT=%ERRORLEVEL%"
popd
if not "%VM_EXIT%"=="0" pause
exit /b %VM_EXIT%
