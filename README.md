# IQOS Remote — Ka 版

给 IQOS ILUMA i 做的第三方 iOS 伴侣 App。官方没有的功能，它都有。

![封面](screenshots/1-cover.png)

## 功能

- 充电盒 / 烟杆电量双环显示，断开连接显示上次数据不清屏
- 近7天根数折线图（10根参考虚线）
- 今日目标（1–20根下拉选择），达标自动锁定设备，次日0点自动解锁
- 花费统计：日/周/月/总，烟弹价格按包/条设置
- 口味切换（淡薄荷/浓原味/自定义）、自定义设备名称
- 桌面小组件（小号/中号）、锁屏实时活动 + 灵动岛
- 每周报告推送、低电量提醒、清洁提醒、Siri 快捷指令
- LED亮度、FlexBattery、Pause Mode、FlexPuff、AutoStart、SmartGesture、震动提醒、震动寻机

## 安装（自签）

需要 Mac + Xcode，免费 Apple ID 即可（签名7天有效，过期重新 Command+R）：

1. 克隆本仓库，打开 `IQOSRemote.xcodeproj`
2. File → New → Target → Widget Extension，Product Name 填 `IQOSWidget`，勾选 Include Live Activity，不勾 Configuration App Intent
3. 删除模板生成的 AppIntent / IQOSWidgetControl / IQOSWidgetLiveActivity，把仓库 `IQOSWidget/` 里的两个文件内容分别粘贴进工程同名文件
4. 两个 Target（IQOSRemote / IQOSWidgetExtension）都选你的 Personal Team，Signing & Capabilities 加 App Groups：`group.com.example.iqosremote`
5. Scheme 选 IQOSRemote，Command+R 装到 iPhone

也可以用 AltStore / SideStore 自签安装。

## 说明

- 基于 [Youkou970701/iqos-remote](https://github.com/Youkou970701/iqos-remote) 二次开发，界面与功能重做
- 本项目与 Philip Morris / IQOS 官方无关，仅供个人学习使用
- 少抽一根，多练一组
