# MoonCard (cardcheck)

用 MoonBit 写的 SillyTavern 角色卡校验与体检工具。

角色卡（character card）是 AI 角色扮演社区里流通最广的数据格式之一，
一张卡就是一个 JSON（或嵌在 PNG 里）。但卡在不同工具之间导出、导入时
经常出问题：字段缺失、开场白为空、描述长到吃光上下文、示例对话没用
`{{char}}` / `{{user}}` 占位符改名就崩、标签重复……这些问题往往要等
导入酒馆聊两句才发现。

MoonCard 做的事情很简单：**在导入之前，先给卡做一次体检。**

## 功能（当前版本 v0.1.0）

- 识别卡规格：`chara_card_v2` / `chara_card_v3` / 旧版 v1（字段平铺）
- 校验必填字段：`name`、`description`、`first_mes`（缺失或为空 = error）
- 校验推荐字段：`personality`、`scenario`、`mes_example`（缺失 = warn）
- 检查 `mes_example` 是否使用 `{{char}}` / `{{user}}` 占位符
- 检查 `description` 是否过长（粗估 token 数，提醒把设定挪进世界书）
- 检查标签重复与非字符串标签
- 输出体检报告：各字段字符数与粗估 token、标签数、备选开场白数、
  世界书（character_book）条目数、全部校验结论

核心库是纯函数（字符串进、报告出），不依赖文件系统，
因此同一份代码可以在 MoonBit 的 wasm / js / native 三个目标上运行，
也方便写单元测试。

## 快速开始

安装 MoonBit 工具链后：

```bash
moon test        # 运行 8 个单元测试
moon run cmd/main  # 运行示例：体检一张内置的样例卡
```

示例输出：

```text
spec: chara_card_v2
name: Moon
description: 38 chars, ~19 tokens
personality: 15 chars, ~8 tokens
scenario: 30 chars, ~15 tokens
first_mes: 29 chars, ~15 tokens
mes_example: 37 chars, ~19 tokens
system_prompt: (missing)
post_history_instructions: (missing)
tags: 2
alternate_greetings: 2
character_book entries: 1
validation: OK, no findings
```

`examples/sample_card.json` 是一张可直接拿来试的 v2 样例卡。

## API

```moonbit
pub fn detect_spec(input : String) -> String
// "chara_card_v2" / "chara_card_v3" / "v1 (legacy)" / "invalid"

pub fn card_name(input : String) -> String?
// 角色名，解析失败或缺失时为 None

pub fn validate_card(input : String) -> Array[String]
// 校验结论列表，每条以 "error:" 或 "warn:" 开头；空列表 = 干净的卡

pub fn inspect_card(input : String) -> String
// 人类可读的体检报告

pub fn estimate_tokens(text : String) -> Int
// 粗估 token 数（约 2 个 UTF-16 代码单元 / token），只用于字段间比较
```

## 路线图（本期赛事内）

- [x] v0.1 核心校验库 + 单元测试 + 可运行示例
- [ ] CLI 读取卡文件路径（JSON），批量体检一个文件夹的卡并汇总
- [ ] 解析 PNG 角色卡（读取 tEXt chunk 里的 `chara` / `ccv3` 数据）
- [ ] v1 → v2 格式转换与导出
- [ ] 世界书条目体检：关键词为空、条目过长、常驻条目过多
- [ ] 发布到 mooncakes.io

## 为什么用 MoonBit

角色卡体检是典型的「解析 + 规则校验」工作：输入结构明确、
规则可枚举、结果可断言。MoonBit 的代数数据类型和模式匹配
让 JSON 结构处理写起来很直白；编译到 wasm 后还能直接嵌进网页工具，
让写卡的人在浏览器里拖拽体检，不用装任何东西——这是后续想做的事。

## 许可证

MIT
