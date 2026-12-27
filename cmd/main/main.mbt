///|
/// Runnable demo: inspect a built-in sample card and print the report.
/// Run with `moon run cmd/main` from the project root.
/// Next milestone: read a card JSON / PNG file path from argv instead.
fn main {
  let sample =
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
  println(@cardcheck.inspect_card(sample))
}
