---
name: 更新项目 README.md
description: 将默认的 Flutter 模板 README.md 更新为符合当前项目定位、架构与大屏交互目标的极简中文开源文档。
---

# 更新项目 README.md

## 1. 修改了什么

- 重写 [README.md](file:///home/kitasaitamablues/VSCodeProjects/bili_tv/README.md)，替换原 `flutter create` 默认模板内容。
- 按既定风格（纯中文、简洁极简风、无 Mermaid/复杂表格/截图）补充了项目简介、已实现功能、架构与核心设计理念、技术栈、目录结构、本地构建与测试命令及简短合规免责声明。

## 2. 为什么修改

- 原 `README.md` 仍为初始占位模板，无法反映项目当前的大屏 TV 定位、按视频类型统一封装的三类播放器架构与构建方式。

## 3. 验证结果与遗留事项

- 文档目录树与技术栈已对照 `pubspec.yaml`、`lib/core/` 与 `lib/features/` 核实一致。
- 纯文档变更，无需重新编译。
