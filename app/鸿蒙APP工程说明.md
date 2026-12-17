# 01_鸿蒙ArkTS掌上测控APP (OpenHarmony API 9+)

## 概述
基于 OpenHarmony / HarmonyOS 原生 ArkTS 声明式范式开发的移动端掌上测控应用，与云端中枢及 RK2206 空间站测控开发板实时联动。

## 目录结构
- `AppScope/`: 应用级全局资源与配置（`app.json5`）。
- `entry/`: 主模块代码（UI 页面、自定义组件、ViewModel 与网络模型）。
  - `src/main/ets/pages/Index.ets`: 主测控视图（4 大专业航电功能 Tab：空间监测、机构控制、硬件孪生、时序日志）。
  - `src/main/ets/components/`: 舱体孪生卡片、环境传感器矩阵、LCD 镜面孪生、姿态 HUD、控制面板、时序折线图、事件实时流水组件。
  - `src/main/ets/viewmodel/StationViewModel.ets`: 空间站状态机、300ms 极速遥测轮询、越限告警检测、按键状态解析、控制指令下发。
  - `src/main/ets/common/HttpUtil.ets`: 云端 RESTful API 通信封装（遥测拉取、指令下发、告警同步）。
  - `src/main/ets/common/Constants.ets`: 云端地址配置、告警阈值定义、航天赛博配色常量。
  - `build/default/outputs/default/`: 预编译生成的 HAP 安装包目录。
- `build-profile.json5`, `hvigorfile.ts`: Hvigor 构建配置文件。

## 运行与编译
1. 使用 **DevEco Studio 3.1+ / 4.0+** 打开本目录（建议工程路径不包含中文字符）。
2. 云端服务器地址已配置在 `Constants.ets`（`Constants.BASE_URL = 'http://180.76.137.117:8000'`）。
3. 选择 Remote Device 模拟器或连接 OpenHarmony 实体开发板/手机运行即可。
4. 本工程已完成 Release/Debug 预构建，编译生成的免签 HAP 安装包位于：
   `entry/build/default/outputs/default/entry-default-unsigned.hap`
   可通过 `hdc app install entry-default-unsigned.hap` 直接部署安装。
