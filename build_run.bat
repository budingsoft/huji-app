@echo off
set JAVA_HOME=F:\Program Files\Huawei\DevEco Studio\jbr
set DEVECO_SDK_HOME=F:\Program Files\Huawei\DevEco Studio\sdk
set NODE_HOME=F:\Program Files\Huawei\DevEco Studio\tools\node
set PATH=%NODE_HOME%;%JAVA_HOME%\bin;%PATH%
cd /d F:\ClaudeCode\HarmoneyChahu\HuJi
call "F:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.bat" --mode module -p module=entry@default -p product=default assembleHap --no-daemon
