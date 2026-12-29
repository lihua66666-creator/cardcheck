///|
let sample_v2 : String =
  #|{
  #|  "spec": "chara_card_v2",
  #|  "spec_version": "2.0",
  #|  "data": {
  #|    "name": "Moon",
  #|    "description": "{{char}} is a quiet lighthouse keeper.",
  #|    "personality": "calm, dry humor",
  #|    "scenario": "A lighthouse on a windy night.",
  #|    "first_mes": "You came up all those stairs?",
  #|    "mes_example": "{{user}}: hi\n{{char}}: mind the lamp.",
  #|    "tags": ["slice of life", "lighthouse"],
  #|    "alternate_greetings": ["Storm tonight.", "Tea?"],
  #|    "character_book": { "entries": [{ "keys": ["lamp"] }] }
  #|  }
  #|}

///|
test "detect_spec reads v2 and legacy v1" {
  assert_eq(@cardcheck.detect_spec(sample_v2), "chara_card_v2")
  assert_eq(@cardcheck.detect_spec("{\"name\":\"A\"}"), "v1 (legacy)")
  assert_eq(@cardcheck.detect_spec("not json"), "invalid")
}

///|
test "card_name reads nested data and flat v1" {
  assert_eq(@cardcheck.card_name(sample_v2), Some("Moon"))
  assert_eq(@cardcheck.card_name("{\"name\":\"Flat\"}"), Some("Flat"))
  assert_eq(@cardcheck.card_name("{}"), None)
}

///|
test "a clean v2 card has no findings" {
  assert_eq(@cardcheck.validate_card(sample_v2).length(), 0)
}

///|
test "missing required fields are errors" {
  let issues = @cardcheck.validate_card("{\"name\":\"Only Name\"}")
  let mut errors = 0
  for issue in issues {
    if issue.contains("error:") {
      errors = errors + 1
    }
  }
  // description and first_mes are missing.
  assert_eq(errors, 2)
}

///|
test "invalid JSON is a single error" {
  let issues = @cardcheck.validate_card("{oops")
  assert_eq(issues.length(), 1)
  assert_true(issues[0].contains("not valid JSON"))
}

///|
test "duplicate tags and placeholder-free examples warn" {
  let card = "{\"name\":\"A\",\"description\":\"d\",\"first_mes\":\"hi\"," +
    "\"personality\":\"p\",\"scenario\":\"s\"," +
    "\"mes_example\":\"A: hello\",\"tags\":[\"x\",\"x\"]}"
  let issues = @cardcheck.validate_card(card)
  let mut text = ""
  for issue in issues {
    text = text + issue + "\n"
  }
  assert_true(text.contains("duplicate tag"))
  assert_true(text.contains("placeholders"))
}

///|
test "estimate_tokens is a stable heuristic" {
  assert_eq(@cardcheck.estimate_tokens(""), 0)
  assert_eq(@cardcheck.estimate_tokens("abcd"), 2)
}

///|
test "inspect report mentions name, greetings and lorebook" {
  let report = @cardcheck.inspect_card(sample_v2)
  assert_true(report.contains("name: Moon"))
  assert_true(report.contains("alternate_greetings: 2"))
  assert_true(report.contains("character_book entries: 1"))
  assert_true(report.contains("validation: OK"))
}

///|
test "lorebook entries without keys warn, constant entries exempt" {
  let card = "{\"name\":\"A\",\"description\":\"d\",\"first_mes\":\"hi\"," +
    "\"personality\":\"p\",\"scenario\":\"s\"," +
    "\"mes_example\":\"{{char}}: hi\",\"character_book\":{\"entries\":[" +
    "{\"keys\":[\"lamp\"],\"content\":\"a\"}," +
    "{\"keys\":[],\"content\":\"b\"}," +
    "{\"content\":\"c\"}," +
    "{\"constant\":true,\"content\":\"d\"}]}}"
  assert_eq(@cardcheck.lorebook_missing_keys(card), 2)
  let issues = @cardcheck.validate_card(card)
  let mut text = ""
  for issue in issues {
    text = text + issue + "\n"
  }
  assert_true(text.contains("2 of 4 character_book entries have no keys"))
  let report = @cardcheck.inspect_card(card)
  assert_true(report.contains("character_book entries: 4 (2 missing keys, 1 constant, 0 over ~1000 tokens)"))
  assert_eq(@cardcheck.lorebook_missing_keys(sample_v2), 0)
}

///|
test "blank first_mes and blank alternate greetings warn" {
  let card = "{\"name\":\"A\",\"description\":\"d\",\"first_mes\":\"  \"," +
    "\"personality\":\"p\",\"scenario\":\"s\"," +
    "\"mes_example\":\"{{char}}: hi\"," +
    "\"alternate_greetings\":[\"Hello.\",\"\",\"  \",42]}"
  assert_eq(@cardcheck.alternate_greeting_count(card), 1)
  assert_eq(@cardcheck.alternate_greeting_count(sample_v2), 2)
  let issues = @cardcheck.validate_card(card)
  let mut text = ""
  for issue in issues {
    text = text + issue + "\n"
  }
  assert_true(text.contains("first_mes is only whitespace"))
  assert_true(text.contains("3 of 4 alternate_greetings are blank"))
  let report = @cardcheck.inspect_card(card)
  assert_true(report.contains("alternate_greetings: 4 (1 usable)"))
}

///|
test "v1 cards report which v2 fields a conversion would add" {
  let v1 = "{\"name\":\"Old\",\"description\":\"d\",\"first_mes\":\"hi\"," +
    "\"tags\":[\"x\"]}"
  let missing = @cardcheck.v2_missing_fields(v1)
  assert_true(missing.contains("creator"))
  assert_true(missing.contains("character_book"))
  assert_true(missing.contains("alternate_greetings"))
  // tags already present on this v1 card, so it is not listed.
  assert_false(missing.contains("tags"))
  assert_eq(@cardcheck.v2_missing_fields(sample_v2).length(), 0)
  assert_eq(@cardcheck.v2_missing_fields("not json").length(), 0)
  let report = @cardcheck.inspect_card(v1)
  assert_true(report.contains("v2 fields missing: creator"))
  let issues = @cardcheck.validate_card(v1)
  let mut text = ""
  for issue in issues {
    text = text + issue + "\n"
  }
  assert_true(text.contains("legacy v1 card"))
}

///|
test "estimate_tokens weights CJK denser than Latin" {
  // Pure Latin keeps the old heuristic: 2 chars per token.
  assert_eq(@cardcheck.estimate_tokens("abcdefgh"), 4)
  // CJK: about 1 token per character.
  assert_eq(@cardcheck.estimate_tokens("你好世界"), 4)
  assert_eq(@cardcheck.estimate_tokens("你好"), 2)
  // Mixed text adds both weights: 2 CJK + 4 Latin = 2 + 2 tokens.
  assert_eq(@cardcheck.estimate_tokens("你好abcd"), 4)
  // Kana and hangul count as CJK too.
  assert_eq(@cardcheck.estimate_tokens("こんにちは"), 5)
  assert_eq(@cardcheck.estimate_tokens("안녕"), 2)
}

///|
test "constant and oversized lorebook entries are counted and warned" {
  // Build one constant entry with ~2100 tokens of content and
  // one key-triggered entry just over the 1000-token line.
  let mut big = ""
  for _ in 0..<4200 {
    big = big + "a"
  }
  let mut medium = ""
  for _ in 0..<2200 {
    medium = medium + "b"
  }
  let card = "{\"name\":\"A\",\"description\":\"d\",\"first_mes\":\"hi\"," +
    "\"personality\":\"p\",\"scenario\":\"s\"," +
    "\"mes_example\":\"{{char}}: hi\",\"character_book\":{\"entries\":[" +
    "{\"constant\":true,\"content\":\"" + big + "\"}," +
    "{\"keys\":[\"x\"],\"content\":\"" + medium + "\"}," +
    "{\"keys\":[\"y\"],\"content\":\"short\"}]}}"
  assert_eq(@cardcheck.lorebook_constant_count(card), 1)
  assert_eq(@cardcheck.lorebook_long_entries(card), 2)
  assert_eq(@cardcheck.lorebook_constant_count(sample_v2), 0)
  let issues = @cardcheck.validate_card(card)
  let mut text = ""
  for issue in issues {
    text = text + issue + "\n"
  }
  assert_true(text.contains("constant character_book entries total ~2100 tokens"))
  assert_true(text.contains("2 character_book entries exceed ~1000 tokens"))
  let report = @cardcheck.inspect_card(card)
  assert_true(report.contains("3 (0 missing keys, 1 constant, 2 over ~1000 tokens)"))
}
