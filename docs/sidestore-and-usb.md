# SideStore 源发版 + USB 救援

## SideStore 源（待 IPA 上传后生效）
1. Mac 上在工程目录打包未签名 IPA（先在 Xcode 里确认能正常 Command+R）：
   xcodebuild -project IQOSRemote.xcodeproj -scheme IQOSRemote -configuration Release -destination 'generic/platform=iOS' -archivePath build/StickLog.xcarchive archive CODE_SIGNING_ALLOWED=NO
   mkdir -p build/Payload && cp -R build/StickLog.xcarchive/Products/Applications/*.app build/Payload/ && cd build && zip -r StickLog-1.0.0.ipa Payload
   注意：SideStore 版大概率带不了小组件/灵动岛（App Groups 签名限制），主 app 功能完整。
2. GitHub 仓库 Releases 新建 v1.0.0，上传 StickLog-1.0.0.ipa。
3. 把 IPA 实际字节数填进 apps.json 的 size，再推送 apps.json。
4. SideStore 里添加源：https://raw.githubusercontent.com/wigao934-del/iqos-remote/main/apps.json

## go-iqos USB 救援（Mac）
1. git clone https://github.com/DreamsAreReal/go-iqos && cd go-iqos && go build -o iqosctl ./cmd/iqosctl
2. IQOS 用 USB-C 数据线连 Mac：./iqosctl status（只读：序列号、锁定状态、计数器）
3. 蓝牙解不开锁时才用：./iqosctl unlock（写操作，执行前先 status 确认）
