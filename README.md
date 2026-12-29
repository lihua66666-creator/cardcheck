# MoonCard (cardcheck)

用 MoonBit 写的 SillyTavern 角色卡校验与体检工具。

角色卡（character card）是 AI 角色扮演社区里流通最广的数据格式之一，
一张卡就是一个 JSON（或嵌在 PNG 里）。但卡在不同工具之间导出、导入时
经常出问题：字段缺失、开场白为空、描述长到吃光上下文、示例对话没用
`{{char}}` / `{{user}}` 占位符改名就崩、标签重复……这些问题往往要等
导入酒馆聊两句才发现。

MoonCard 做的事情很简单：**在导入之前，先给卡做一次体检。**

## 功能（当前版本 v0.3.0）

- 识别卡规格：`chara_card_v2` / `chara_card_v3` / 旧版 v1（字段平铺）
- 校验必填字段：`name`、`description`、`first_mes`（缺失或为空 = error）
- 校验推荐字段：`personality`、`scenario`、`mes_example`（缺失 = warn）
- 检查 `mes_example` 是否使用 `{{char}}` / `{{user}}` 占位符
- 检查 `description` 是否过长（粗估 token 数，提醒把设定挪进世界书）
- 检查标签重复与非字符串标签
- 世界书体检：统计 `character_book` 条目数，警告缺 `keys`、永远触发不了的条目
  （常驻 `constant` 条目豁免）
- 世界书预算检查：常驻条目内容合计超 ~2000 token 时警告（每轮对话都注入），
  单条内容超 ~1000 token 的条目逐条计数警告，建议拆分
- 开场白检查：`first_mes` 只有空白时警告；统计备选开场白总数与可用数，
  空白备选开场白逐条计数警告
- v1 旧版卡转换提示：检测到 v1 时列出转成 chara_card_v2 需要补的字段
  （`creator`、`character_book`、`alternate_greetings` 等）
- token 粗估区分中英文权重：CJK 字符约 1 token/字，拉丁字符约 2 字/token
- 输出体检报告：各字段字符数与粗估 token、标签数、备选开场白数、
  世界书（character_book）条目数、全部校验结论

核心库是纯函数（字符串进、报告出），不依赖文件系统，
因此同一份代码可以在 MoonBit 的 wasm / js / native 三个目标上运行，
也方便写单元测试。

## 快速开始

安装 MoonBit 工具链后：

```bash
moon test        # 运行 13 个单元测试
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
alternate_greetings: 2 (2 usable)
character_book entries: 1 (0 missing keys, 0 constant, 0 over ~1000 tokens)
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
// 粗估 token 数：CJK 约 1 token/字，拉丁约 2 字/token，只用于字段间比较

pub fn lorebook_missing_keys(input : String) -> Int
// 世界书中缺 keys、永远触发不了的条目数（constant 条目豁免）

pub fn lorebook_constant_count(input : String) -> Int
// 常驻（constant）世界书条目数

pub fn lorebook_long_entries(input : String) -> Int
// 内容超过约 1000 token 的世界书条目数

pub fn alternate_greeting_count(input : String) -> Int
// 可用备选开场白数（非空白字符串条目）

pub fn v2_missing_fields(input : String) -> Array[String]
// v1 旧版卡缺失的 v2 字段列表；v2/v3 卡返回空列表
```

## 使用说明

把角色卡 JSON 字符串传给 `inspect_card` 得到体检报告，
或用 `validate_card` 只拿校验结论列表（每条以 `error:` / `warn:` 开头）。
`examples/sample_card.json` 是可直接试的 v2 样例卡，
`moon run cmd/main` 会对内置样例跑一遍完整报告。

## 路线图（本期赛事内）

- [x] v0.1 核心校验库 + 单元测试 + 可运行示例
- [ ] CLI 读取卡文件路径（JSON），批量体检一个文件夹的卡并汇总
- [ ] 解析 PNG 角色卡（读取 tEXt chunk 里的 `chara` / `ccv3` 数据）
- [ ] v1 → v2 格式转换与导出
- [x] 世界书条目体检：缺 keys 条目统计与警告
- [x] 开场白检查与 v1 → v2 缺字段提示
- [x] 世界书条目过长、常驻条目预算检查
- [ ] 发布到 mooncakes.io

## 为什么用 MoonBit

角色卡体检是典型的「解析 + 规则校验」工作：输入结构明确、
规则可枚举、结果可断言。MoonBit 的代数数据类型和模式匹配
让 JSON 结构处理写起来很直白；编译到 wasm 后还能直接嵌进网页工具，
让写卡的人在浏览器里拖拽体检，不用装任何东西——这是后续想做的事。

## 许可证

MIT
