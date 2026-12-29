# 更新日志

本项目遵循语义化版本。日期为发布日期。

## [0.3.0] - 2026-12-29

### 新增

- 世界书预算检查：常驻（constant）条目内容合计超约 2000 token 时警告，
  单条内容超约 1000 token 的条目计数警告；新增 API
  `lorebook_constant_count` 与 `lorebook_long_entries`
- 体检报告的世界书行附带常驻条目数与超长条目数
- 单元测试从 12 个增至 13 个

## [0.2.0] - 2026-12-27

### 新增

- 世界书体检：统计 `character_book` 条目数，警告缺 `keys`、
  永远触发不了的条目（常驻 `constant` 条目豁免）；
  新增 API `lorebook_missing_keys`
- 开场白检查：`first_mes` 只有空白时警告；统计备选开场白
  总数与可用数，空白备选开场白计数警告；
  新增 API `alternate_greeting_count`
- v1 旧版卡转换提示：检测到 v1 时在报告与校验结论中列出
  转成 chara_card_v2 需要补的字段；新增 API `v2_missing_fields`

### 改进

- token 粗估区分中英文权重：CJK 字符约 1 token/字，
  拉丁字符约 2 字/token，中文卡的估算不再系统性偏低
- 体检报告的备选开场白与世界书行附带可用数 / 缺 keys 数
- 单元测试从 8 个增至 12 个

## [0.1.0] - 2026-12-27

### 新增

- 识别卡规格：`chara_card_v2` / `chara_card_v3` / 旧版 v1
- 校验必填字段（`name`、`description`、`first_mes`）
  与推荐字段（`personality`、`scenario`、`mes_example`）
- 检查 `mes_example` 占位符、过长的 `description`、
  重复与非字符串标签
- 输出人类可读体检报告：字段字符数与粗估 token、标签数、
  备选开场白数、世界书条目数、全部校验结论
- 可运行示例 `moon run cmd/main` 与样例卡
  `examples/sample_card.json`，8 个单元测试
