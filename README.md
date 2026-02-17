# Translasion

一个运行在 macOS 菜单栏（右上角）的中英互译应用，使用本地 `Ollama` 模型进行翻译。

## 功能

- 菜单栏常驻，点击图标弹出翻译面板
- 自动识别输入语言（中文/英文），自动切换翻译方向
- 输入即翻译（自动防抖）
- 模型下拉选择 + 刷新模型列表
- 本地翻译（`http://127.0.0.1:11434`），不依赖云端 API

## 环境要求

- macOS
- Xcode（用于编译和运行）
- [Ollama](https://ollama.com/) 已安装并可运行

## 快速开始

1. 启动 Ollama 服务：

```bash
ollama serve
```

2. 拉取一个模型（示例）：

```bash
ollama pull qwen2.5:3b
```

3. 打开工程：

- 使用 Xcode 打开 `/Users/slg/gsltools/projects/translasion/translasion.xcodeproj`

4. 运行 App（`Run`）

- 运行后应用会以菜单栏图标形式出现（右上角）
- 点击图标即可打开翻译面板

## 使用说明

- 在输入框输入中文或英文，应用会自动检测语言并翻译
- 可在“模型”下拉中切换本地可用模型
- 点击“刷新模型”可重新读取当前 Ollama 模型列表

## 常见问题

- 提示“无法连接到 Ollama”：
  - 确认 `ollama serve` 正在运行
  - 确认本机可访问 `127.0.0.1:11434`

- 提示“模型不存在”：
  - 先执行 `ollama pull <模型名>`
  - 再回到应用中点击“刷新模型”

## 项目结构

- `/Users/slg/gsltools/projects/translasion/translasion`：App 源码
- `/Users/slg/gsltools/projects/translasion/translasion.xcodeproj`：Xcode 工程
- `/Users/slg/gsltools/projects/translasion/translasionTests`：单元测试
- `/Users/slg/gsltools/projects/translasion/translasionUITests`：UI 测试

