/// MoonCard / cardcheck: validate and inspect SillyTavern character cards.
///
/// Supported shapes:
/// - chara_card_v2 / chara_card_v3: `{ "spec": ..., "spec_version": ..., "data": { ... } }`
/// - legacy v1: card fields at the top level (`name`, `description`, ...).
///
/// The library is pure string-in / report-out so it runs on every MoonBit
/// target (wasm, js, native) and is easy to test. File / PNG reading lives
/// in the CLI layer planned for the next milestone.

///|
/// True for CJK ideographs, kana, hangul and fullwidth forms.
/// These tokenize far denser than Latin text: roughly one token
/// per character, versus about two Latin characters per token.
fn is_cjk(code : Int32) -> Bool {
  (code >= 0x3400 && code <= 0x4DBF) ||
  (code >= 0x4E00 && code <= 0x9FFF) ||
  (code >= 0x3040 && code <= 0x30FF) ||
  (code >= 0xAC00 && code <= 0xD7AF) ||
  (code >= 0xFF00 && code <= 0xFFEF)
}

///|
/// Rough token estimate for mixed CJK / Latin card text.
/// Heuristic only: CJK characters count about 1 token each,
/// other characters about 1 token per 2 characters. It is meant
/// for comparing fields against each other, not for billing.
pub fn estimate_tokens(text : String) -> Int32 {
  // Work in half-tokens so the weights stay integral:
  // CJK char = 2 half-tokens, other char = 1 half-token.
  let mut half_tokens = 0
  text.iter().each(fn(ch) {
    if is_cjk(ch.to_int()) {
      half_tokens = half_tokens + 2
    } else {
      half_tokens = half_tokens + 1
    }
  })
  (half_tokens + 1) / 2
}

///|
fn as_object(json : @json.Json) -> Map[String, @json.Json]? {
  match json {
    Object(map) => Some(map)
    _ => None
  }
}

///|
fn get_string(map : Map[String, @json.Json], key : String) -> String? {
  match map.get(key) {
    Some(String(s)) => Some(s)
    _ => None
  }
}

///|
fn get_array(map : Map[String, @json.Json], key : String) -> Array[@json.Json] {
  match map.get(key) {
    Some(Array(items)) => items
    _ => []
  }
}

///|
/// The inner `data` object for v2/v3 cards, or the top level for v1 cards.
/// Returns None when the input is not a JSON object at all.
fn card_data(root : Map[String, @json.Json]) -> Map[String, @json.Json] {
  match root.get("data") {
    Some(data_json) =>
      match as_object(data_json) {
        Some(data) => data
        None => root
      }
    None => root
  }
}

///|
/// Lorebook (`character_book`) entries of a card data object.
/// Returns an empty array when the card has no lorebook.
fn lorebook_entries(data : Map[String, @json.Json]) -> Array[@json.Json] {
  match data.get("character_book") {
    Some(book_json) =>
      match as_object(book_json) {
        Some(book) => get_array(book, "entries")
        None => []
      }
    None => []
  }
}

///|
/// An entry can never trigger when it has no usable `keys`:
/// the field is missing, is not an array, or is an empty array.
/// Constant (always-on) entries are exempt: they need no keys.
fn entry_missing_keys(entry : @json.Json) -> Bool {
  match as_object(entry) {
    Some(map) =>
      match map.get("constant") {
        Some(True) => false
        _ => get_array(map, "keys").length() == 0
      }
    None => true
  }
}

///|
/// Count lorebook entries that can never trigger because they
/// have no `keys` (constant entries excluded).
pub fn lorebook_missing_keys(input : String) -> Int32 {
  try {
    match as_object(@json.parse(input)) {
      Some(root) => {
        let mut missing = 0
        for entry in lorebook_entries(card_data(root)) {
          if entry_missing_keys(entry) {
            missing = missing + 1
          }
        }
        missing
      }
      None => 0
    }
  } catch {
    _ => 0
  }
}

///|
/// True for constant (always-on) lorebook entries. These are
/// injected into every prompt, so too many of them silently
/// eat the context budget before the chat even starts.
fn entry_is_constant(entry : @json.Json) -> Bool {
  match as_object(entry) {
    Some(map) =>
      match map.get("constant") {
        Some(True) => true
        _ => false
      }
    None => false
  }
}

///|
/// Estimated tokens of one lorebook entry's `content`.
fn entry_content_tokens(entry : @json.Json) -> Int32 {
  match as_object(entry) {
    Some(map) =>
      match get_string(map, "content") {
        Some(content) => estimate_tokens(content)
        None => 0
      }
    None => 0
  }
}

///|
/// Count constant (always-on) lorebook entries.
pub fn lorebook_constant_count(input : String) -> Int32 {
  try {
    match as_object(@json.parse(input)) {
      Some(root) => {
        let mut count = 0
        for entry in lorebook_entries(card_data(root)) {
          if entry_is_constant(entry) {
            count = count + 1
          }
        }
        count
      }
      None => 0
    }
  } catch {
    _ => 0
  }
}

///|
/// Count lorebook entries whose content alone is over roughly
/// 1000 tokens. One triggered entry like that can crowd out
/// the actual conversation, so authors usually want to split it.
pub fn lorebook_long_entries(input : String) -> Int32 {
  try {
    match as_object(@json.parse(input)) {
      Some(root) => {
        let mut count = 0
        for entry in lorebook_entries(card_data(root)) {
          if entry_content_tokens(entry) > 1000 {
            count = count + 1
          }
        }
        count
      }
      None => 0
    }
  } catch {
    _ => 0
  }
}

///|
/// True when the text is empty or only whitespace.
fn is_blank(text : String) -> Bool {
  let mut blank = true
  text.iter().each(fn(ch) {
    if ch.to_int() > 32 {
      blank = false
    }
  })
  blank
}

///|
/// Number of usable alternate greetings: string entries that are
/// not blank. Blank or non-string entries do not count.
pub fn alternate_greeting_count(input : String) -> Int32 {
  try {
    match as_object(@json.parse(input)) {
      Some(root) => {
        let mut count = 0
        for greeting in get_array(card_data(root), "alternate_greetings") {
          match greeting {
            String(text) =>
              if !is_blank(text) {
                count = count + 1
              }
            _ => ()
          }
        }
        count
      }
      None => 0
    }
  } catch {
    _ => 0
  }
}

///|
/// Fields chara_card_v2 added on top of the legacy v1 layout.
/// A v1 card converted to v2 should gain these (even if empty).
let v2_extra_fields : Array[String] = [
  "creator", "character_version", "creator_notes", "system_prompt",
  "post_history_instructions", "alternate_greetings", "tags",
  "character_book",
]

///|
/// For a legacy v1 card, the v2 fields it is missing, in a
/// stable order. Empty for v2/v3 cards and invalid input.
pub fn v2_missing_fields(input : String) -> Array[String] {
  try {
    match as_object(@json.parse(input)) {
      Some(root) =>
        match get_string(root, "spec") {
          Some(_) => []
          None => {
            let missing : Array[String] = []
            for field in v2_extra_fields {
              match root.get(field) {
                Some(_) => ()
                None => missing.push(field)
              }
            }
            missing
          }
        }
      None => []
    }
  } catch {
    _ => []
  }
}

///|
/// Join strings with ", " for report lines.
fn join_comma(items : Array[String]) -> String {
  let mut joined = ""
  for i, item in items {
    if i > 0 {
      joined = joined + ", "
    }
    joined = joined + item
  }
  joined
}

///|
/// Detect the card spec: "chara_card_v3", "chara_card_v2", or "v1 (legacy)".
pub fn detect_spec(input : String) -> String {
  try {
    let root = as_object(@json.parse(input))
    match root {
      Some(map) =>
        match get_string(map, "spec") {
          Some(spec) => spec
          None => "v1 (legacy)"
        }
      None => "invalid"
    }
  } catch {
    _ => "invalid"
  }
}

///|
/// Character name, if the card parses and has one.
pub fn card_name(input : String) -> String? {
  try {
    match as_object(@json.parse(input)) {
      Some(root) => get_string(card_data(root), "name")
      None => None
    }
  } catch {
    _ => None
  }
}

///|
/// Validate a character card JSON string.
///
/// Returns a list of findings. Each finding starts with either
/// "error:" (the card will likely fail to import or play badly) or
/// "warn:" (works, but worth fixing). An empty list means a clean card.
pub fn validate_card(input : String) -> Array[String] {
  let issues : Array[String] = []
  let root = as_object(@json.parse(input)) catch {
    _ => {
      issues.push("error: input is not valid JSON")
      return issues
    }
  }
  let root = match root {
    Some(map) => map
    None => {
      issues.push("error: top level is not a JSON object")
      return issues
    }
  }
  // Spec check: v2/v3 must carry a data object.
  match get_string(root, "spec") {
    Some(spec) =>
      if spec != "chara_card_v2" && spec != "chara_card_v3" {
        issues.push("warn: unknown spec \"" + spec + "\"")
      }
    None => {
      // Legacy v1: hint what a v2 conversion would need to add.
      let missing : Array[String] = []
      for field in v2_extra_fields {
        match root.get(field) {
          Some(_) => ()
          None => missing.push(field)
        }
      }
      if missing.length() > 0 {
        issues.push(
          "warn: legacy v1 card; converting to chara_card_v2 would add: " +
          join_comma(missing),
        )
      }
    }
  }
  let data = card_data(root)
  // Required text fields.
  let required = ["name", "description", "first_mes"]
  for field in required {
    match get_string(data, field) {
      Some(text) =>
        if text.length() == 0 {
          issues.push("error: required field \"" + field + "\" is empty")
        }
      None => issues.push("error: missing required field \"" + field + "\"")
    }
  }
  // Recommended text fields.
  let recommended = ["personality", "scenario", "mes_example"]
  for field in recommended {
    match get_string(data, field) {
      Some(text) =>
        if text.length() == 0 {
          issues.push("warn: recommended field \"" + field + "\" is empty")
        }
      None => issues.push("warn: missing recommended field \"" + field + "\"")
    }
  }
  // Placeholder hygiene: examples should use {{char}} / {{user}} so the
  // card still works after renaming.
  match get_string(data, "mes_example") {
    Some(example) =>
      if example.length() > 0 &&
        !example.contains("{{char}}") &&
        !example.contains("{{user}}") {
        issues.push(
          "warn: mes_example uses no {{char}} / {{user}} placeholders",
        )
      }
    None => ()
  }
  // Oversized description eats context on every reply.
  match get_string(data, "description") {
    Some(description) =>
      if estimate_tokens(description) > 2000 {
        issues.push(
          "warn: description is very long (~" +
          estimate_tokens(description).to_string() +
          " tokens); consider moving lore into character_book",
        )
      }
    None => ()
  }
  // Duplicate tags.
  let tags = get_array(data, "tags")
  let seen : Map[String, Bool] = Map([])
  for tag in tags {
    match tag {
      String(name) =>
        if seen.get(name) is Some(_) {
          issues.push("warn: duplicate tag \"" + name + "\"")
        } else {
          seen[name] = true
        }
      _ => issues.push("warn: non-string entry in tags")
    }
  }
  // Lorebook entries without keys can never trigger (constant
  // always-on entries are exempt).
  let entries = lorebook_entries(data)
  let mut missing_keys = 0
  for entry in entries {
    if entry_missing_keys(entry) {
      missing_keys = missing_keys + 1
    }
  }
  if missing_keys > 0 {
    issues.push(
      "warn: " +
      missing_keys.to_string() +
      " of " +
      entries.length().to_string() +
      " character_book entries have no keys and will never trigger",
    )
  }
  // Constant entries ride along in every prompt: warn when
  // their combined content alone passes ~2000 tokens, and
  // when any single entry is huge enough to crowd out chat.
  let mut constant_tokens = 0
  let mut long_entries = 0
  for entry in entries {
    if entry_is_constant(entry) {
      constant_tokens = constant_tokens + entry_content_tokens(entry)
    }
    if entry_content_tokens(entry) > 1000 {
      long_entries = long_entries + 1
    }
  }
  if constant_tokens > 2000 {
    issues.push(
      "warn: constant character_book entries total ~" +
      constant_tokens.to_string() +
      " tokens injected into every prompt; consider key-triggering some",
    )
  }
  if long_entries > 0 {
    issues.push(
      "warn: " +
      long_entries.to_string() +
      " character_book entries exceed ~1000 tokens each; consider splitting them",
    )
  }
  // Greeting check: a blank first_mes opens with silence, and
  // blank alternate greetings are dead options in the picker.
  match get_string(data, "first_mes") {
    Some(text) =>
      if text.length() > 0 && is_blank(text) {
        issues.push("warn: first_mes is only whitespace")
      }
    None => ()
  }
  let greetings = get_array(data, "alternate_greetings")
  let mut blank_greetings = 0
  for greeting in greetings {
    match greeting {
      String(text) =>
        if is_blank(text) {
          blank_greetings = blank_greetings + 1
        }
      _ => blank_greetings = blank_greetings + 1
    }
  }
  if blank_greetings > 0 {
    issues.push(
      "warn: " +
      blank_greetings.to_string() +
      " of " +
      greetings.length().to_string() +
      " alternate_greetings are blank",
    )
  }
  issues
}

///|
/// Human-readable inspection report: spec, name, per-field sizes,
/// alternate greetings, lorebook entries, and validation findings.
pub fn inspect_card(input : String) -> String {
  let lines : Array[String] = []
  lines.push("spec: " + detect_spec(input))
  match card_name(input) {
    Some(name) => lines.push("name: " + name)
    None => lines.push("name: (missing)")
  }
  let v2_missing = v2_missing_fields(input)
  if v2_missing.length() > 0 {
    lines.push("v2 fields missing: " + join_comma(v2_missing))
  }
  try {
    match as_object(@json.parse(input)) {
      Some(root) => {
        let data = card_data(root)
        let fields = [
          "description", "personality", "scenario", "first_mes", "mes_example", "system_prompt",
          "post_history_instructions",
        ]
        for field in fields {
          match get_string(data, field) {
            Some(text) =>
              lines.push(
                field +
                ": " +
                text.length().to_string() +
                " chars, ~" +
                estimate_tokens(text).to_string() +
                " tokens",
              )
            None => lines.push(field + ": (missing)")
          }
        }
        lines.push("tags: " + get_array(data, "tags").length().to_string())
        let greetings = get_array(data, "alternate_greetings")
        let mut usable_greetings = 0
        for greeting in greetings {
          match greeting {
            String(text) =>
              if !is_blank(text) {
                usable_greetings = usable_greetings + 1
              }
            _ => ()
          }
        }
        lines.push(
          "alternate_greetings: " +
          greetings.length().to_string() +
          " (" +
          usable_greetings.to_string() +
          " usable)",
        )
        let entries = lorebook_entries(data)
        let mut missing_keys = 0
        let mut constant_count = 0
        let mut long_count = 0
        for entry in entries {
          if entry_missing_keys(entry) {
            missing_keys = missing_keys + 1
          }
          if entry_is_constant(entry) {
            constant_count = constant_count + 1
          }
          if entry_content_tokens(entry) > 1000 {
            long_count = long_count + 1
          }
        }
        lines.push(
          "character_book entries: " +
          entries.length().to_string() +
          " (" +
          missing_keys.to_string() +
          " missing keys, " +
          constant_count.to_string() +
          " constant, " +
          long_count.to_string() +
          " over ~1000 tokens)",
        )
      }
      None => lines.push("error: top level is not a JSON object")
    }
  } catch {
    _ => lines.push("error: input is not valid JSON")
  }
  let issues = validate_card(input)
  if issues.length() == 0 {
    lines.push("validation: OK, no findings")
  } else {
    lines.push("validation findings:")
    for issue in issues {
      lines.push("  - " + issue)
    }
  }
  let mut report = ""
  for i, line in lines {
    if i > 0 {
      report = report + "\n"
    }
    report = report + line
  }
  report
}
