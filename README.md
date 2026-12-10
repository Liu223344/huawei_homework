# 校园作业待办

一个面向学生的 HarmonyOS Stage 应用。按课程、截止时间和优先级管理作业，支持把实验报告、课程项目和复习计划拆成可勾选的子步骤。

## 构建和运行

使用 DevEco Studio 打开本目录，选择 `entry` 和可用设备，然后运行。项目的兼容和目标版本均为 HarmonyOS 6.0.0（API 20）。课程要求使用 API 20 构建时，请使用内置 API 20 SDK 的 DevEco Studio 6.0.0。真机调试需要在 DevEco Studio 配置自己的调试签名。

也可以用随 DevEco Studio 提供的 Hvigor 运行 `hvigorw assembleHap --no-daemon`。如从终端运行，将 Studio 自带的 Node.js 目录加入 PATH，并将 `DEVECO_SDK_HOME` 指向对应 SDK 目录。

## 模块结构

- `pages` 提供待办首页、作业详情、编辑表单和模板库。
- `model` 定义作业、子步骤和模板，并处理截止时间分组与排序。
- `data` 负责作业和子步骤的 RDB 存储。
- `service` 负责 HTTPS 模板请求、结构校验和 Preferences 缓存。
- `templates/catalog.json` 是在线目录。修改模板后递增 `version`，随包目录位于 `entry/src/main/resources/rawfile/catalog.json`。

## 验收步骤

1. 打开模板库，确认加载状态结束后显示「在线模板」和版本号。
2. 套用实验报告模板，补充课程与截止日期并保存。返回首页后打开作业，勾选一个子步骤。
3. 结束应用进程并重新进入，确认作业和子步骤仍在。
4. 标记完成，在「已完成」列表打开，并验证恢复待办和删除。
5. 网络不可用时刷新模板库，确认显示缓存或内置模板，并有可点击的重试入口。恢复联网后重试。
