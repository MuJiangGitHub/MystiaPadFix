# MystiaPadFix — 东方夜雀食堂 macOS 手柄映射修复

简体中文 | [English](README.md)

这是一个针对 Steam 版《东方夜雀食堂》（Touhou Mystia's Izakaya，App ID `1584090`）的非官方 macOS 手柄兼容性补丁。

如果你的 Xbox 布局蓝牙手柄在 Steam 和网页测试中完全正常，但进入游戏后 Y 变成 X、LB 变成 Y、肩键与中央功能键错位，甚至部分按键无响应，本项目可能解决你的问题。它并非简单地交换游戏键位，而是在游戏运行时修正 Unity 的输入布局。

**状态：v0.1 已在一台真实 Mac 上验证按键恢复正常，并已验证从 Steam 直接启动。** 并非通用手柄驱动。

## 适用范围

| 项目 | 已测试环境 |
| --- | --- |
| 游戏 | Steam macOS 版，Intel x86_64，通过 Rosetta 运行 |
| 引擎 | Unity 2021.3.28f1 |
| 输入系统 | Unity Input System 1.3.0（游戏元数据指示） |
| 系统 | Apple Silicon M5，macOS 27.3 RC（测试者报告） |
| 手柄 | 飞智冰原狼 4（型号未独立核实），Xbox 蓝牙模式 |
| HID | Xbox Wireless Controller，VID `045e`，PID `02e0`，16 字节输入报告 |

不保证其他手柄、固件、连接方式、游戏版本或其他游戏适用。V0.1 覆盖的是整个匹配的 Unity 布局，尚未精确限定 VID/PID 或报告长度。因此不要在本来就正常的手柄上使用，测试时建议断开其他手柄。

## 安装和首次启动

1. 退出游戏，保持 Steam 运行，使用 Xbox 蓝牙模式连接手柄。首次测试建议禁用此游戏的 Steam Input。
2. 如果没有 Apple 命令行开发工具，在终端执行 `xcode-select --install`，完成安装后再继续。
3. 下载仓库里的 `mystia-pad-fix.sh`，执行：

   ```bash
   bash ~/Downloads/mystia-pad-fix.sh
   ```

   如果下载到了其他目录，请替换路径。脚本默认使用 Steam 标准安装目录；非默认 Steam 库需修改脚本的 `ROOT` 变量。
4. 游戏启动后正常使用手柄，测试 ABXY、肩键、中央键、摇杆和扳机。补丁首次尝试调度于启动约 10 秒后。实际效果优先于日志：已测试的环境中，只有加载日志、没有后续成功日志，按键依然恢复正常。

脚本在 `~/mystia-pad-fix/` 生成 C 源码、x86_64 动态库和启动日志，不要求 sudo、关闭 SIP、修改游戏签名或替换游戏文件。

## 直接从 Steam 启动（推荐）

首次测试正常后，完全退出游戏。打开 Steam → 库 → 右键东方夜雀食堂 → 属性 → 通用 → 启动选项，粘贴以下单行参数：

```bash
/bin/zsh -c "open --env DYLD_INSERT_LIBRARIES=/Users/YOUR_MAC_USERNAME/mystia-pad-fix/libMystiaPadFix.dylib:$STEAM_DYLD_INSERT_LIBRARIES -nW %command% --args"
```

将 `YOUR_MAC_USERNAME` 替换为自己的 Mac 短用户名。也可在终端执行 `echo "$HOME/mystia-pad-fix/libMystiaPadFix.dylib"` 获取完整路径，然后替换对应部分。示例假定路径没有空格或 Shell 特殊字符。

此后直接在 Steam 点击「开始游戏」，不需要重复编译或手动运行脚本。该方式已在原测试环境验证；其他 macOS 或 Steam 版本可能不同。如果启动失败，清空启动选项，改用脚本启动。

仅构建、不启动游戏：

```bash
bash ~/Downloads/mystia-pad-fix.sh --build-only
```

## 故障原理

实测手柄发送包含 Report ID 的 16 字节蓝牙 HID 报告。数字按键连续占用 Byte 14–15 的 bit 0–9，而 Unity Input System 1.3.0 中的 `XboxOneGampadMacOSWireless`（原始类名确实如此拼写）使用另一套按键位，并可通过设备名称匹配到该手柄。

| 实体按键 | 实测 bit | Unity 预期 bit |
| --- | ---: | ---: |
| A | 0 | 0 |
| B | 1 | 1 |
| X | 2 | 3 |
| Y | 3 | 4 |
| LB | 4 | 6 |
| RB | 5 | 7 |
| View / Back | 6 | 16 |
| Menu / Start | 7 | 11 |
| L3 | 8 | 13 |
| R3 | 9 | 14 |

以上 bit 从 Byte 14 开始计数。这能解释实测的 Y→X、LB→Y 等错位，以及中央功能键被识别为肩键的现象。并非表中所有潜在异常都经过逐项游戏内确认。

补丁通过 `DYLD_INSERT_LIBRARIES` 加载自行编译的动态库，利用 IL2CPP 导出函数访问 Unity Input System，在确认 `Gamepad.current` 为目标类型后调用 `RegisterLayoutOverride`，覆盖八个数字按键位置，保留摇杆、扳机、十字键及 A/B 的原有布局。

游戏原文件和存档不被直接修改。原测试环境中已观察到映射恢复正常，但未捕获运行时成功日志，因此不能声称每个运行时调用均经过独立验证。

## 排查与卸载

- 编译失败：检查命令行开发工具是否安装、游戏是否为 Intel 架构。
- 映射仍错误：确认 Xbox 蓝牙模式、HID 标识和报告长度；不要混用其他手柄。
- 没有后续日志：先测试实际按键。脚本启动时可检查 `~/mystia-pad-fix/run.log`。反馈问题前请删除日志里的个人路径、Steam ID 和存档信息。
- 游戏更新或崩溃：停止使用补丁，恢复原始启动方式。暂未验证其他版本，也不保证成就、Steam 叠加界面和云存档的表现。
- 卸载：退出游戏，**清空 Steam 启动选项**，再删除 `~/mystia-pad-fix/` 和下载的脚本即可。不需要替换或恢复游戏文件。

## 参考资料与许可

技术参考见[英文 README](README.md#references)。项目采用 [MIT 许可证](LICENSE)，不分发游戏二进制文件、素材、存档或 Unity 源代码。非游戏、Unity、Valve、微软或飞智官方项目。请自行承担使用风险。

---

## 作者的话

这个项目是我用 ChatGPT 的 Chat 模式和 GPT 唠了 **不到两个小时** 得出的结果。

全程我只负责运行 GPT 提供的命令，并适当补充自己的设备信息和测试结果。没想到在短短不到两个小时的时间里，就完美解决了这个问题，而且我觉得这个解决方案基本上是一劳永逸的。

一个普通人，能够借助 AI，通过自己的操作解决一款游戏的小 Bug，即使这个 Bug 很小，在以前 AI 尚未发展起来的时候，对我而言也是不可想象的。更别提这期间还分析了一大堆我自己都看不懂的东西🤣

总之，AI 时代真的方便了很多人，也让更多普通人有机会亲身体验科技带来的便利，甚至能够解决以前自己根本无从下手的问题。

这也是我决定将这个项目开源的原因之一。希望它能够帮助到其他遇到相同问题的玩家。
